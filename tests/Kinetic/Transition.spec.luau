--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages["jest-globals"])

local Kinetic = require(ReplicatedStorage.Kinetic)
local support = require(script.Parent.support)

local describe = JestGlobals.describe
local test = JestGlobals.test
local expect = JestGlobals.expect

local function item(id: string)
	return { id = id }
end

local function newTransition(overrides: any?)
	local props: any = {
		key = function(it)
			return it.id
		end,
		create = function()
			return Instance.new("Frame")
		end,
		from = { BackgroundTransparency = 1 },
		enter = { BackgroundTransparency = 0 },
		leave = { BackgroundTransparency = 1 },
		config = Kinetic.config.stiff,
	}
	for key, value in overrides or {} do
		props[key] = value
	end
	return Kinetic.transition(props)
end

describe("Transition", function()
	describe("entrada", function()
		test("crea una instancia por elemento", function()
			local t = newTransition()
			t:update({ item("a"), item("b") })

			expect(t:count()).toBe(2)
			expect(#t:getInstances()).toBe(2)
		end)

		test("arranca desde from y llega a enter", function()
			local t = newTransition()
			t:update({ item("a") })

			local instance = t:getInstances()[1] :: Frame
			expect(instance.BackgroundTransparency).toBe(1)

			support.step(200)
			expect(instance.BackgroundTransparency).toBeCloseTo(0, 3)
		end)

		test("no vuelve a crear los que ya estaban", function()
			local t = newTransition()
			t:update({ item("a") })
			local first = t:getInstances()[1]

			t:update({ item("a"), item("b") })

			expect(t:count()).toBe(2)
			expect(t:getInstances()[1]).toBe(first)
		end)

		--[[
			El diff es por clave, no por indice: reordenar no puede leerse como que
			todo salio y todo volvio a entrar.
		]]
		test("reordenar no recrea nada", function()
			local t = newTransition()
			local a, b = item("a"), item("b")
			t:update({ a, b })

			local instances = t:getInstances()
			local instanceA, instanceB = instances[1], instances[2]

			t:update({ b, a })

			expect(t:count()).toBe(2)
			local after = t:getInstances()
			expect(table.find(after, instanceA)).never.toBeNil()
			expect(table.find(after, instanceB)).never.toBeNil()
		end)

		test("render sustituye la escritura de propiedades", function()
			local seen = {}
			local t = newTransition({
				from = { alpha = 1 },
				enter = { alpha = 0 },
				leave = { alpha = 1 },
				render = function(instance, values)
					seen[instance] = values.alpha
				end,
			})

			t:update({ item("a") })
			support.step(5)

			local instance = t:getInstances()[1]
			expect(seen[instance]).never.toBeNil()
		end)
	end)

	describe("salida", function()
		--[[
			El motivo de existir de esta pieza: la instancia no puede desaparecer
			antes de que se vea su animacion de salida.
		]]
		test("no destruye la instancia hasta terminar la salida", function()
			local t = newTransition()
			t:update({ item("a") })
			support.step(200)

			local instance = t:getInstances()[1]
			t:update({})

			-- Sigue viva, animando la salida.
			expect(t:count()).toBe(1)
			expect(instance.Parent).toBe(nil)

			support.step(400)
			task.wait()

			expect(t:count()).toBe(0)
		end)

		-- Sin `leave` no hay nada que esperar, asi que la destruccion es inmediata.
		-- Se construye a mano porque `leave = nil` en un literal no borraria el default.
		test("sin leave, se destruye de inmediato", function()
			local t = Kinetic.transition({
				key = function(it)
					return it.id
				end,
				create = function()
					return Instance.new("Frame")
				end,
				from = { BackgroundTransparency = 1 },
				enter = { BackgroundTransparency = 0 },
				config = Kinetic.config.stiff,
			})

			t:update({ item("a") })
			support.step(50)

			t:update({})

			expect(t:count()).toBe(0)
		end)

		test("volver mientras sale cancela la salida", function()
			local t = newTransition()
			t:update({ item("a") })
			support.step(200)

			local instance = t:getInstances()[1]

			t:update({})
			support.step(3)

			-- Vuelve antes de que termine de salir.
			t:update({ item("a") })
			support.step(400)
			task.wait()

			expect(t:count()).toBe(1)
			expect(t:getInstances()[1]).toBe(instance)
			expect((instance :: Frame).BackgroundTransparency).toBeCloseTo(0, 3)
		end)
	end)

	describe("actualizacion", function()
		test("update aplica sus props a los que siguen", function()
			local t = newTransition({ update = { BackgroundTransparency = 0.5 } })
			t:update({ item("a") })
			support.step(200)

			t:update({ item("a") })
			support.step(200)

			local instance = t:getInstances()[1] :: Frame
			expect(instance.BackgroundTransparency).toBeCloseTo(0.5, 3)
		end)
	end)

	describe("acceso", function()
		test("getController devuelve el controller por clave", function()
			local t = newTransition()
			t:update({ item("a") })

			expect(t:getController("a")).never.toBeNil()
			expect(t:getController("noexiste")).toBeNil()
		end)
	end)

	describe("ciclo de vida", function()
		test("destroy borra todo sin animar", function()
			local t = newTransition()
			t:update({ item("a"), item("b") })

			local instances = t:getInstances()
			t:destroy()

			expect(t:count()).toBe(0)
			for _, instance in instances do
				expect(instance.Parent).toBe(nil)
			end
		end)

		test("update despues de destroy no hace nada", function()
			local t = newTransition()
			t:destroy()
			t:update({ item("a") })

			expect(t:count()).toBe(0)
		end)

		test("exige key y create", function()
			expect(function()
				Kinetic.transition({} :: any)
			end).toThrow()
		end)
	end)
end)
