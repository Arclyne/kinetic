--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages["jest-globals"])

local Kinetic = require(ReplicatedStorage.Kinetic)
local support = require(script.Parent.support)

local describe = JestGlobals.describe
local test = JestGlobals.test
local expect = JestGlobals.expect

describe("Controller", function()
	describe("emision", function()
		--[[
			Escribir cuatro propiedades de un Frame debe costar un evento por frame,
			no cuatro. Es la razon de que sea el Controller, y no cada SpringValue,
			lo que se registra en el frame loop.
		]]
		test("emite una sola vez por frame, no una por clave", function()
			local ctrl = Kinetic.controller({
				from = { a = 0, b = 0, c = UDim2.new() },
			})

			local emits = 0
			ctrl:onChange(function()
				emits += 1
			end)

			ctrl:start({ a = 100, b = 50, c = UDim2.fromScale(1, 1) })
			local frames = support.settle(ctrl)

			expect(emits).toBeGreaterThan(0)
			expect(emits).toBeLessThanOrEqual(frames)
		end)

		test("entrega todas las claves en cada emision", function()
			local ctrl = Kinetic.controller({ from = { a = 0, b = 0 } })

			local last
			ctrl:onChange(function(values)
				last = { a = values.a, b = values.b }
			end)

			ctrl:start({ a = 10, b = 20 })
			support.settle(ctrl)

			expect(last.a).toBe(10)
			expect(last.b).toBe(20)
		end)
	end)

	describe("props", function()
		test("config declarada al construir persiste entre starts", function()
			local ctrl = Kinetic.controller({
				from = { a = 0 },
				config = { tension = 180, friction = 12 },
			})

			local samples = {}
			ctrl:onChange(function(values)
				table.insert(samples, values.a)
			end)

			ctrl:start({ a = 100 })
			support.settle(ctrl)

			-- Sin la config heredada seria `default`, que no sobrepasa.
			expect(support.peak(samples :: any)).toBeGreaterThan(115)
		end)

		--[[
			REGRESION: `from` se guardaba como default de construccion, asi que cada
			`start` posterior volvia a saltar al valor inicial antes de animar. Eso
			rompia las cadenas de pasos y enmascaraba la guardia de `loop`.
		]]
		test("from de construccion NO se re-aplica en starts posteriores", function()
			local ctrl = Kinetic.controller({ from = { a = 0 } })

			ctrl:start({ a = 100, immediate = true })
			expect(ctrl:get().a).toBe(100)

			ctrl:start({ a = 110 })

			-- Debe arrancar desde 100, no volver a 0.
			expect(ctrl:get().a).toBe(100)
		end)

		test("immediate salta sin animar", function()
			local ctrl = Kinetic.controller({ from = { a = 0 } })
			ctrl:start({ a = 50, immediate = true })

			expect(ctrl:get().a).toBe(50)
			expect(ctrl:isIdle()).toBe(true)
		end)

		test("reverse intercambia from y to", function()
			local ctrl = Kinetic.controller({ from = { a = 0 } })
			ctrl:start({ from = { a = 0 }, a = 100, reverse = true, immediate = true })

			expect(ctrl:get().a).toBe(0)
		end)

		test("cancel detiene las claves en vuelo", function()
			local ctrl = Kinetic.controller({ from = { a = 0, b = 0 } })
			ctrl:start({ a = 100, b = 100 })
			support.step(5)

			ctrl:start({ cancel = "a" })

			expect(ctrl:isIdle()).toBe(false)
			support.settle(ctrl)
			expect(ctrl:get().b).toBe(100)
		end)

		test("config por funcion se resuelve por clave", function()
			local seen = {}
			local ctrl = Kinetic.controller({ from = { rapida = 0, lenta = 0 } })

			ctrl:start({
				rapida = 100,
				lenta = 100,
				config = function(key)
					table.insert(seen, key)
					return if key == "rapida" then { tension = 400 } else { tension = 60 }
				end,
			})
			support.step(10)

			expect(#seen).toBe(2)
			expect(ctrl:get().rapida).toBeGreaterThan(ctrl:get().lenta)
		end)
	end)

	describe("comandos", function()
		test("stop sin argumentos detiene todas las claves", function()
			local ctrl = Kinetic.controller({ from = { a = 0, b = 0 } })
			ctrl:start({ a = 100, b = 100 })
			support.step(5)

			ctrl:stop()

			expect(ctrl:isIdle()).toBe(true)
		end)

		test("set salta y cancela lo que hubiera en vuelo", function()
			local ctrl = Kinetic.controller({ from = { a = 0 } })
			ctrl:start({ a = 100 })
			support.step(5)

			ctrl:set({ a = 7 })

			expect(ctrl:get().a).toBe(7)
			expect(ctrl:isIdle()).toBe(true)
		end)

		test("update encola para el siguiente start sin argumentos", function()
			local ctrl = Kinetic.controller({ from = { a = 0 } })
			ctrl:update({ a = 30, immediate = true })

			expect(ctrl:get().a).toBe(0)

			ctrl:start()

			expect(ctrl:get().a).toBe(30)
		end)

		test("velocity informa en unidades por segundo", function()
			local ctrl = Kinetic.controller({ from = { a = 0 } })
			ctrl:start({ a = 100 })
			support.step(5)

			expect(ctrl:velocity("a")).toBeGreaterThan(0)
			expect(ctrl:velocity("inexistente")).toBe(0)
		end)

		test("pause y resume afectan a todas las claves", function()
			local ctrl = Kinetic.controller({ from = { a = 0, b = 0 } })
			ctrl:start({ a = 100, b = 100 })
			support.step(5)

			local snapshot = { a = ctrl:get().a, b = ctrl:get().b }
			ctrl:pause()
			support.step(10)

			expect(ctrl:get().a).toBe(snapshot.a)
			expect(ctrl:get().b).toBe(snapshot.b)

			ctrl:resume()
			support.settle(ctrl)

			expect(ctrl:get().a).toBe(100)
		end)

		test("destroy deja el controller inerte", function()
			local ctrl = Kinetic.controller({ from = { a = 0 } })
			ctrl:destroy()

			local completion = ctrl:start({ a = 100 })

			expect(completion:isSettled()).toBe(true)
			expect(ctrl:isIdle()).toBe(true)
		end)
	end)

	describe("cadenas asincronas", function()
		--[[
			REGRESION: `task.spawn` corre de forma sincrona, asi que los callbacks de
			una Completion se ejecutaban dentro de `advance` y re-activaban un resorte
			que el `stillActive` ya calculado daba de baja acto seguido. La cadena se
			quedaba clavada en el primer paso.
		]]
		test("to como arreglo recorre todos los pasos", function()
			local ctrl = Kinetic.controller({ from = { a = 0 } })
			local samples = {}
			ctrl:onChange(function(values)
				table.insert(samples, values.a)
			end)

			local done = false
			ctrl:start({
				to = { { a = 50 }, { a = 10 }, { a = 80 } },
				config = Kinetic.config.stiff,
			}):andThen(function()
				done = true
			end)

			support.tickReal(2.5)

			local hit50, hit10 = false, false
			for _, sample in samples do
				if math.abs(sample - 50) < 1 then
					hit50 = true
				end
				if math.abs(sample - 10) < 1 then
					hit10 = true
				end
			end

			expect(hit50).toBe(true)
			expect(hit10).toBe(true)
			expect(ctrl:get().a).toBeCloseTo(80, 2)
			expect(done).toBe(true)
		end)
	end)

	describe("loop", function()
		--[[
			`loop = true` sobre una animacion que ya esta en su destino no avanza
			nada, asi que sin guardia giraria para siempre dentro de un frame y
			congelaria el juego.
		]]
		test("loop sin reset se detiene en vez de colgarse", function()
			local ctrl = Kinetic.controller({ from = { a = 0 } })
			local start = os.clock()

			ctrl:start({ a = 100, loop = true, config = Kinetic.config.stiff })
			support.tickReal(1.0)

			expect(os.clock() - start).toBeLessThan(5)
			expect(ctrl:get().a).toBeCloseTo(100, 2)
		end)

		test("loop con reset repite el recorrido", function()
			local ctrl = Kinetic.controller({ from = { a = 0 } })
			local restarts = 0
			ctrl:onChange(function(values)
				if values.a < 5 then
					restarts += 1
				end
			end)

			ctrl:start({
				a = 100,
				loop = { reset = true },
				config = { tension = 400, friction = 30 },
			})
			support.tickReal(1.5)

			expect(restarts).toBeGreaterThan(1)
		end)
	end)

	describe("delay", function()
		test("espera antes de arrancar", function()
			local ctrl = Kinetic.controller({ from = { a = 0 } })
			ctrl:start({ a = 100, delay = 0.25, config = Kinetic.config.stiff })

			support.tickReal(0.12)
			expect(ctrl:get().a).toBe(0)

			support.tickReal(0.7)
			expect(ctrl:get().a).toBeCloseTo(100, 2)
		end)
	end)
end)
