--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages["jest-globals"])

local Kinetic = require(ReplicatedStorage.Kinetic)
local support = require(script.Parent.support)

local describe = JestGlobals.describe
local test = JestGlobals.test
local expect = JestGlobals.expect

describe("to como funcion", function()
	test("ejecuta los pasos que el script pide", function()
		local ctrl = Kinetic.controller({ from = { a = 0 } })
		local visited = {}

		ctrl:onChange(function(values)
			table.insert(visited, values.a)
		end)

		local done = false
		ctrl:start({
			config = Kinetic.config.stiff,
			to = function(next)
				next({ a = 40 })
				next({ a = 90 })
			end,
		}):andThen(function()
			done = true
		end)

		support.tickReal(2.0)

		local reached40 = false
		for _, value in visited do
			if math.abs(value - 40) < 1 then
				reached40 = true
			end
		end

		expect(reached40).toBe(true)
		expect(ctrl:get().a).toBeCloseTo(90, 2)
		expect(done).toBe(true)
	end)

	test("next devuelve el resultado del paso", function()
		local ctrl = Kinetic.controller({ from = { a = 0 } })
		local result

		ctrl:start({
			config = Kinetic.config.stiff,
			to = function(next)
				result = next({ a = 10 })
			end,
		})
		support.tickReal(1.2)

		expect(result).never.toBeNil()
		expect(result.finished).toBe(true)
	end)

	test("el script puede decidir sobre la marcha", function()
		local ctrl = Kinetic.controller({ from = { a = 0 } })
		local tomoElAtajo = false

		ctrl:start({
			config = Kinetic.config.stiff,
			to = function(next)
				next({ a = 10 })
				if ctrl:get().a > 5 then
					tomoElAtajo = true
					return
				end
				next({ a = 999 })
			end,
		})
		support.tickReal(1.2)

		expect(tomoElAtajo).toBe(true)
		expect(ctrl:get().a).toBeCloseTo(10, 2)
	end)

	test("cancel aborta el script", function()
		local ctrl = Kinetic.controller({ from = { a = 0 } })
		local llegoAlSegundo = false

		ctrl:start({
			config = Kinetic.config.stiff,
			to = function(next, cancel)
				next({ a = 10 })
				cancel()
				llegoAlSegundo = true
			end,
		})
		support.tickReal(1.2)

		expect(llegoAlSegundo).toBe(true)
		expect(ctrl:get().a).toBeCloseTo(10, 2)
	end)

	--[[
		Un `start` posterior debe cortar el script en el siguiente `next`: si no, una
		animacion ya reemplazada seguiria dando ordenes al controller.
	]]
	test("un start posterior aborta el script en el siguiente next", function()
		local ctrl = Kinetic.controller({ from = { a = 0 } })
		local pasosEjecutados = 0

		ctrl:start({
			config = Kinetic.config.slow,
			to = function(next)
				pasosEjecutados += 1
				next({ a = 10 })
				pasosEjecutados += 1
				next({ a = 20 })
				pasosEjecutados += 1
				next({ a = 30 })
			end,
		})

		support.step(3)
		ctrl:start({ a = 99, immediate = true })
		support.tickReal(0.5)

		expect(pasosEjecutados).toBeLessThan(3)
		expect(ctrl:get().a).toBe(99)
	end)

	test("la Completion se marca cancelada si lo reemplazan", function()
		local ctrl = Kinetic.controller({ from = { a = 0 } })
		local result

		ctrl:start({
			config = Kinetic.config.slow,
			to = function(next)
				next({ a = 10 })
				next({ a = 20 })
			end,
		}):andThen(function(r)
			result = r
		end)

		support.step(3)
		ctrl:start({ a = 5, immediate = true })
		support.tickReal(0.5)

		expect(result).never.toBeNil()
		expect(result.cancelled).toBe(true)
	end)

	test("un error del script no se traga en silencio", function()
		local ctrl = Kinetic.controller({ from = { a = 0 } })
		local result

		ctrl:start({
			to = function()
				error("fallo a proposito")
			end,
		}):andThen(function(r)
			result = r
		end)

		support.tickReal(0.3)

		expect(result).never.toBeNil()
		expect(result.cancelled).toBe(true)
	end)
end)
