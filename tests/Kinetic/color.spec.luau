--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages["jest-globals"])

local Kinetic = require(ReplicatedStorage.Kinetic)

local describe = JestGlobals.describe
local test = JestGlobals.test
local expect = JestGlobals.expect
local afterEach = JestGlobals.afterEach

local color = Kinetic.internal.color

local function toOklab(c: Color3): (number, number, number)
	local out = {}
	color.decompose(c, "oklab", out, 0)
	return out[1], out[2], out[3]
end

describe("espacios de color", function()
	--[[
		Valores de referencia del articulo original de Björn Ottosson,
		"A perceptual color space for image processing" (oklab). Si la matriz de
		conversion se toca, estos numeros lo delatan.
	]]
	describe("oklab contra la referencia de Ottosson", function()
		test.each({
			{ "blanco", Color3.new(1, 1, 1), 1.0, 0.0, 0.0 },
			{ "rojo", Color3.new(1, 0, 0), 0.6280, 0.2249, 0.1258 },
			{ "verde", Color3.new(0, 1, 0), 0.8664, -0.2339, 0.1795 },
			{ "azul", Color3.new(0, 0, 1), 0.4520, -0.0324, -0.3115 },
		})("%s", function(_name, input, expectedL, expectedA, expectedB)
			local L, a, b = toOklab(input)

			expect(L).toBeCloseTo(expectedL, 3)
			expect(a).toBeCloseTo(expectedA, 3)
			expect(b).toBeCloseTo(expectedB, 3)
		end)

		test("el negro es el origen", function()
			local L, a, b = toOklab(Color3.new(0, 0, 0))

			expect(L).toBeCloseTo(0, 6)
			expect(a).toBeCloseTo(0, 6)
			expect(b).toBeCloseTo(0, 6)
		end)

		test("los grises tienen croma cero", function()
			for _, level in { 0.25, 0.5, 0.75 } do
				local _, a, b = toOklab(Color3.new(level, level, level))
				expect(a).toBeCloseTo(0, 5)
				expect(b).toBeCloseTo(0, 5)
			end
		end)
	end)

	describe("ida y vuelta", function()
		test.each({ "srgb", "linear", "oklab" })("%s reconstruye el color original", function(space)
			local samples = {
				Color3.new(0, 0, 0),
				Color3.new(1, 1, 1),
				Color3.new(0.25, 0.5, 0.75),
				Color3.new(1, 0, 0),
				Color3.fromRGB(18, 52, 86),
			}

			for _, original in samples do
				local scalars = {}
				color.decompose(original, space :: any, scalars, 0)
				local restored = color.compose(scalars, 0, space :: any)

				expect(restored.R).toBeCloseTo(original.R, 4)
				expect(restored.G).toBeCloseTo(original.G, 4)
				expect(restored.B).toBeCloseTo(original.B, 4)
			end
		end)
	end)

	describe("comportamiento al interpolar", function()
		afterEach(function()
			Kinetic.setColorSpace("linear")
		end)

		local function midpoint(space: string): Color3
			Kinetic.setColorSpace(space :: any)
			local source = Kinetic.value(0)
			local mapped = source:map({ 0, 1 }, { Color3.new(1, 0, 0), Color3.new(0, 1, 0) })
			source:set(0.5)
			return mapped:get() :: Color3
		end

		--[[
			La razon de que el default sea RGB lineal: interpolar en sRGB oscurece el
			punto medio entre dos colores saturados.
		]]
		test("sRGB oscurece el punto medio; lineal y oklab no", function()
			local function luminance(c: Color3): number
				return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
			end

			local srgb = luminance(midpoint("srgb"))
			local linear = luminance(midpoint("linear"))
			local oklab = luminance(midpoint("oklab"))

			expect(linear).toBeGreaterThan(srgb)
			expect(oklab).toBeGreaterThan(srgb)
		end)

		test("todos los espacios respetan los extremos", function()
			for _, space in { "srgb", "linear", "oklab" } do
				Kinetic.setColorSpace(space :: any)

				local source = Kinetic.value(0)
				local mapped = source:map({ 0, 1 }, { Color3.new(1, 0, 0), Color3.new(0, 0, 1) })

				source:set(0)
				local start = mapped:get() :: Color3
				expect(start.R).toBeCloseTo(1, 3)

				source:set(1)
				local finish = mapped:get() :: Color3
				expect(finish.B).toBeCloseTo(1, 3)
			end
		end)
	end)
end)
