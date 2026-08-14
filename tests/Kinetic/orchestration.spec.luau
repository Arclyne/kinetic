--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages["jest-globals"])

local Kinetic = require(ReplicatedStorage.Kinetic)
local support = require(script.Parent.support)

local describe = JestGlobals.describe
local test = JestGlobals.test
local expect = JestGlobals.expect

describe("orquestacion", function()
	describe("trail", function()
		test("crea tantos controllers como se le piden", function()
			local chain = Kinetic.trail(4, { from = { y = 0 }, y = 100 })
			expect(#chain).toBe(4)
		end)

		--[[
			El desfase de `trail` emerge de la fisica, no de un retraso fijo: cada
			elemento persigue la posicion *actual* del anterior, asi que a mitad de
			camino la cadena esta necesariamente escalonada.
		]]
		test("se escalona: cada elemento va por detras del anterior", function()
			local chain = Kinetic.trail(4, {
				from = { y = 0 },
				y = 100,
				config = Kinetic.config.stiff,
			})

			chain[1]:start({ y = 100 })
			support.step(6)

			expect(chain[1]:get().y).toBeGreaterThan(chain[2]:get().y)
			expect(chain[2]:get().y).toBeGreaterThan(chain[3]:get().y)
			expect(chain[3]:get().y).toBeGreaterThanOrEqual(chain[4]:get().y)
		end)

		test("todos acaban en el destino", function()
			local chain = Kinetic.trail(4, {
				from = { y = 0 },
				y = 100,
				config = Kinetic.config.stiff,
			})

			chain[1]:start({ y = 100 })
			support.step(600)

			for _, ctrl in chain do
				expect(ctrl:get().y).toBeCloseTo(100, 1)
			end
		end)

		test("exige un count de al menos 1", function()
			expect(function()
				Kinetic.trail(0, { y = 1 })
			end).toThrow()
		end)
	end)

	describe("sequence", function()
		test("ejecuta los pasos en orden y resuelve al final", function()
			local first = Kinetic.controller({ from = { v = 0 } })
			local second = Kinetic.controller({ from = { v = 0 } })

			local order = {}
			local done = false

			Kinetic.sequence({
				function()
					table.insert(order, "primero")
					return first:start({ v = 10, config = Kinetic.config.stiff })
				end,
				function()
					table.insert(order, "segundo")
					return second:start({ v = 10, config = Kinetic.config.stiff })
				end,
			}):andThen(function()
				done = true
			end)

			support.tickReal(2.0)

			expect(order[1]).toBe("primero")
			expect(order[2]).toBe("segundo")
			expect(done).toBe(true)
		end)

		test("no arranca un paso antes de que le toque", function()
			local ctrl = Kinetic.controller({ from = { v = 0 } })
			local secondStarted = false

			Kinetic.sequence({
				function()
					return ctrl:start({ v = 10, config = Kinetic.config.slow })
				end,
				function()
					secondStarted = true
					return ctrl:start({ v = 20 })
				end,
			})

			support.step(2)
			expect(secondStarted).toBe(false)
		end)
	end)

	describe("parallel", function()
		test("espera a que todas terminen", function()
			local first = Kinetic.controller({ from = { v = 0 } })
			local second = Kinetic.controller({ from = { v = 0 } })
			local done = false

			Kinetic.parallel({
				first:start({ v = 5, config = Kinetic.config.stiff }),
				second:start({ v = 5, config = Kinetic.config.stiff }),
			}):andThen(function()
				done = true
			end)

			support.tickReal(1.5)

			expect(done).toBe(true)
			expect(first:get().v).toBeCloseTo(5, 2)
			expect(second:get().v).toBeCloseTo(5, 2)
		end)

		test("una lista vacia resuelve de inmediato", function()
			local completion = Kinetic.parallel({})
			expect(completion:isSettled()).toBe(true)
		end)

		test("se marca cancelada si alguna lo fue", function()
			local ctrl = Kinetic.controller({ from = { v = 0 } })
			local result
			local completion = ctrl:start({ v = 100, config = Kinetic.config.slow })

			Kinetic.parallel({ completion }):andThen(function(r)
				result = r
			end)

			support.step(3)
			ctrl:stop()
			support.tickReal(0.1)

			expect(result).never.toBeNil()
			expect(result.cancelled).toBe(true)
		end)
	end)

	describe("transition", function()
		test("todavia no esta implementada", function()
			expect(function()
				Kinetic.transition({} :: any)
			end).toThrow()
		end)
	end)
end)
