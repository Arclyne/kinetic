--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages["jest-globals"])

local Kinetic = require(ReplicatedStorage.Kinetic)

local describe = JestGlobals.describe
local test = JestGlobals.test
local expect = JestGlobals.expect
local afterEach = JestGlobals.afterEach

local Animatable = Kinetic.internal.Animatable

describe("Animatable", function()
	describe("descomposicion", function()
		--[[
			El contrato del que depende todo el motor: aplanar y reconstruir debe
			devolver el mismo valor. Si un adaptador lo incumple, la animacion
			deriva en silencio.
		]]
		test.each({
			{ "number", 42 },
			{ "boolean", true },
			{ "UDim", UDim.new(0.5, 20) },
			{ "UDim2", UDim2.new(0.5, 20, 0.25, -10) },
			{ "Vector2", Vector2.new(3, 4) },
			{ "Vector3", Vector3.new(3, 4, 5) },
			{ "Rect", Rect.new(1, 2, 3, 4) },
			{ "NumberRange", NumberRange.new(2, 8) },
		})("%s sobrevive a decompose/compose", function(typeName, value)
			local scalars = Animatable.decompose(value)
			expect(Animatable.compose(typeName, scalars)).toBe(value)
		end)

		test("Color3 sobrevive al viaje de ida y vuelta", function()
			local original = Color3.new(0.25, 0.5, 0.75)
			local scalars = Animatable.decompose(original)
			local restored = Animatable.compose("Color3", scalars) :: Color3

			expect(restored.R).toBeCloseTo(original.R, 5)
			expect(restored.G).toBeCloseTo(original.G, 5)
			expect(restored.B).toBeCloseTo(original.B, 5)
		end)

		test("cada tipo declara la aridad que realmente ocupa", function()
			expect(#Animatable.decompose(UDim2.new())).toBe(4)
			expect(#Animatable.decompose(Vector3.zero)).toBe(3)
			expect(#Animatable.decompose(UDim.new())).toBe(2)
			expect(#Animatable.decompose(0)).toBe(1)
		end)
	end)

	describe("registro", function()
		test("isAnimatable distingue lo que sabe animar", function()
			expect(Animatable.isAnimatable(0)).toBe(true)
			expect(Animatable.isAnimatable(UDim2.new())).toBe(true)
			expect(Animatable.isAnimatable("texto")).toBe(false)
			expect(Animatable.isAnimatable(CFrame.new())).toBe(false)
		end)

		test("un tipo desconocido falla con un mensaje util", function()
			expect(function()
				Animatable.decompose("texto")
			end).toThrow()
		end)
	end)

	describe("espacios de color", function()
		afterEach(function()
			Kinetic.setColorSpace("linear")
		end)

		--[[
			Interpolar en sRGB oscurece el punto medio entre dos colores saturados.
			Es la razon de que el default sea RGB lineal.
		]]
		test("el punto medio en lineal es mas claro que en sRGB", function()
			local function midpoint(space): number
				Kinetic.setColorSpace(space)
				local source = Kinetic.value(0)
				local mapped = source:map({ 0, 1 }, { Color3.new(1, 0, 0), Color3.new(0, 1, 0) })
				source:set(0.5)
				return (mapped:get() :: Color3).G
			end

			expect(midpoint("linear")).toBeGreaterThan(midpoint("srgb"))
		end)

		test("oklab tambien completa el recorrido", function()
			Kinetic.setColorSpace("oklab")

			local value = Kinetic.value(Color3.new(1, 0, 0))
			value:start(Color3.new(0, 0, 1))
			for _ = 1, 600 do
				if value:isIdle() then
					break
				end
				Kinetic.internal.FrameLoop.stepManually(1 / 60)
			end

			local final = value:get() :: Color3
			expect(final.B).toBeCloseTo(1, 2)
			expect(final.R).toBeCloseTo(0, 2)
		end)
	end)
end)
