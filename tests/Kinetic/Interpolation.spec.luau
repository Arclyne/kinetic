--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages["jest-globals"])

local Kinetic = require(ReplicatedStorage.Kinetic)
local support = require(script.Parent.support)

local describe = JestGlobals.describe
local test = JestGlobals.test
local expect = JestGlobals.expect

describe("Interpolation", function()
	describe("por funcion", function()
		test("aplica la funcion al valor de la fuente", function()
			local source = Kinetic.value(0)
			local degrees = source:map(function(value)
				return value * 360
			end)

			source:set(0.5)
			expect(degrees:get()).toBe(180)
		end)

		test("se puede encadenar", function()
			local source = Kinetic.value(1)
			local doubled = source:map(function(v)
				return v * 2
			end)
			local plusTen = doubled:map(function(v)
				return v + 10
			end)

			source:set(5)
			expect(plusTen:get()).toBe(20)
		end)
	end)

	describe("por rango", function()
		test("interpola entre los puntos del rango", function()
			local source = Kinetic.value(0)
			local mapped = source:map({ 0, 1 }, { 0, 100 })

			source:set(0.25)
			expect(mapped:get()).toBeCloseTo(25, 6)
		end)

		test("elige el tramo correcto con varios puntos", function()
			local source = Kinetic.value(0)
			local mapped = source:map({ 0, 0.5, 1 }, { 0, 10, 1000 })

			source:set(0.5)
			expect(mapped:get()).toBeCloseTo(10, 6)

			source:set(0.75)
			expect(mapped:get()).toBeCloseTo(505, 6)
		end)

		test("admite salidas de tipos compuestos", function()
			local source = Kinetic.value(0)
			local mapped = source:map({ 0, 1 }, { UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.5) })

			source:set(0.5)
			expect(mapped:get()).toBe(UDim2.fromScale(0.5, 0.25))
		end)

		test("rechaza una fuente no numerica", function()
			local source = Kinetic.value(UDim2.new())
			local mapped = source:map({ 0, 1 }, { 0, 100 })

			expect(function()
				mapped:get()
			end).toThrow()
		end)

		test("exige que range y output midan lo mismo", function()
			local source = Kinetic.value(0)

			expect(function()
				source:map({ 0, 0.5, 1 }, { 0, 100 })
			end).toThrow()
		end)
	end)

	describe("extrapolacion", function()
		test("clamp sujeta al extremo", function()
			local source = Kinetic.value(0)
			local mapped = source:map({ 0, 1 }, { 0, 100 }, "clamp")

			source:set(2)
			expect(mapped:get()).toBe(100)

			source:set(-1)
			expect(mapped:get()).toBe(0)
		end)

		test("extend sigue la recta fuera del rango", function()
			local source = Kinetic.value(0)
			local mapped = source:map({ 0, 1 }, { 0, 100 }, "extend")

			source:set(2)
			expect(mapped:get()).toBeCloseTo(200, 6)
		end)

		test("identity devuelve la entrada sin tocar", function()
			local source = Kinetic.value(0)
			local mapped = source:map({ 0, 1 }, { 0, 100 }, "identity")

			source:set(7)
			expect(mapped:get()).toBe(7)
		end)
	end)

	describe("propagacion", function()
		test("reemite mientras la fuente se anima", function()
			local source = Kinetic.value(0)
			local mapped = source:map(function(v)
				return v * 2
			end)

			local samples = {}
			mapped:onChange(function(value)
				table.insert(samples, value)
			end)

			source:start(50)
			support.settle(source)

			expect(#samples).toBeGreaterThan(5)
			expect(samples[#samples]).toBeCloseTo(100, 2)
		end)

		test("destroy la desengancha de la fuente", function()
			local source = Kinetic.value(0)
			local mapped = source:map(function(v)
				return v * 2
			end)

			local samples = {}
			mapped:onChange(function(value)
				table.insert(samples, value)
			end)

			source:start(50)
			support.step(3)
			local seen = #samples

			mapped:destroy()
			support.step(10)

			expect(#samples).toBe(seen)
		end)
	end)

	describe("desde un Controller", function()
		test("map deriva de una clave concreta", function()
			local ctrl = Kinetic.controller({ from = { progress = 0 } })
			local percent = ctrl:map("progress", function(v)
				return math.floor(v * 100)
			end)

			ctrl:set({ progress = 0.42 })
			expect(percent:get()).toBe(42)
		end)

		test("falla si la clave no existe", function()
			local ctrl = Kinetic.controller({ from = { a = 0 } })

			expect(function()
				ctrl:map("inexistente", function(v)
					return v
				end)
			end).toThrow()
		end)
	end)
end)
