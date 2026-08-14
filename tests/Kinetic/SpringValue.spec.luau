--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages["jest-globals"])

local Kinetic = require(ReplicatedStorage.Kinetic)
local support = require(script.Parent.support)

local describe = JestGlobals.describe
local test = JestGlobals.test
local expect = JestGlobals.expect

describe("SpringValue", function()
	describe("integrador de resorte", function()
		test("converge exactamente al destino", function()
			local value = Kinetic.value(0)
			value:start(100)
			support.settle(value)

			expect(value:get()).toBe(100)
			expect(value:isIdle()).toBe(true)
		end)

		test("no se mueve si ya esta en el destino", function()
			local value = Kinetic.value(50)
			value:start(50)

			expect(value:isIdle()).toBe(true)
		end)

		test("un resorte sin tension nunca podria llegar, asi que se rinde", function()
			local value = Kinetic.value(0, { tension = 0 })
			value:start(100)
			support.step(5)

			expect(value:isIdle()).toBe(true)
		end)

		--[[
			El paso fijo con acumulador es la razon de ser del diseno: el sobrante
			de cada frame se guarda en vez de repartir el delta en pasos variables.
			Si esto se rompe, las animaciones se sienten distintas segun la maquina.
		]]
		test("produce el mismo recorrido a 30, 60 y 240 FPS", function()
			local function positionAfter(fps: number, seconds: number): number
				local value = Kinetic.value(0)
				value:start(100)
				support.step(math.floor(seconds * fps), 1 / fps)
				return value:get() :: number
			end

			local at30 = positionAfter(30, 0.5)
			local at60 = positionAfter(60, 0.5)
			local at240 = positionAfter(240, 0.5)

			expect(at30).toBeCloseTo(at240, 9)
			expect(at60).toBeCloseTo(at240, 9)
		end)
	end)

	describe("presets", function()
		test("wobbly sobrepasa el destino", function()
			local value = Kinetic.value(0, Kinetic.config.wobbly)
			local samples = support.record(value)
			value:start(100)
			support.settle(value)

			expect(support.peak(samples :: any)).toBeGreaterThan(115)
			expect(value:get()).toBe(100)
		end)

		-- default esta practicamente en amortiguacion critica (zeta ~ 0.997),
		-- igual que en react-spring: no debe rebotar de forma perceptible.
		test("default no sobrepasa de forma perceptible", function()
			local value = Kinetic.value(0)
			local samples = support.record(value)
			value:start(100)
			support.settle(value)

			expect(support.peak(samples :: any)).toBeLessThanOrEqual(100.5)
		end)
	end)

	describe("config", function()
		test("clamp termina en seco, sin sobrepasar", function()
			local value = Kinetic.value(0, { tension = 180, friction = 12, clamp = true })
			local samples = support.record(value)
			value:start(100)
			support.settle(value)

			expect(support.peak(samples :: any)).toBeLessThanOrEqual(100)
			expect(value:get()).toBe(100)
		end)

		test("round cuantiza la salida pero no el estado interno", function()
			local value = Kinetic.value(0, { round = 10 })
			local samples = support.record(value)
			value:start(100)
			support.settle(value)

			for _, sample in samples do
				expect((sample :: number) % 10).toBe(0)
			end
			-- Si el redondeo se realimentara al integrador, se atascaria antes de llegar.
			expect(value:get()).toBe(100)
		end)

		test("frequency deriva tension y friction", function()
			local value = Kinetic.value(0, { frequency = 0.5, damping = 1 })
			value:start(100)
			support.settle(value)

			expect(value:get()).toBe(100)
		end)
	end)

	describe("camino por duracion", function()
		test("un easing lineal esta a la mitad en la mitad del tiempo", function()
			local value = Kinetic.value(0, { duration = 1, easing = Kinetic.easings.linear })
			value:start(100)
			support.step(30)

			expect(value:get()).toBeCloseTo(50, 2)
		end)

		test("termina exactamente en el destino", function()
			local value = Kinetic.value(0, { duration = 0.25 })
			value:start(100)
			support.settle(value)

			expect(value:get()).toBe(100)
			expect(value:isIdle()).toBe(true)
		end)
	end)

	describe("interrupciones", function()
		--[[
			Es la diferencia principal entre un resorte y un tween: redirigir a
			mitad de vuelo continua desde la velocidad que llevaba, sin saltar.
		]]
		test("redirigir en vuelo conserva la velocidad", function()
			local value = Kinetic.value(0, Kinetic.config.wobbly)
			value:start(100)
			support.step(8)

			local before = value:getVelocity()
			expect(before).never.toBe(0)

			value:start(0)

			expect(value:getVelocity()).toBeCloseTo(before, 9)
		end)

		test("reset vuelve al origen y descarta la velocidad", function()
			local value = Kinetic.value(0)
			value:start(100)
			support.step(10)

			value:start(100, { from = 0, reset = true })

			expect(value:get()).toBe(0)
			expect(value:getVelocity()).toBe(0)
		end)

		test("stop deja el valor donde este y cancela la Completion", function()
			local value = Kinetic.value(0)
			local completion = value:start(100)
			support.step(5)

			local mid = value:get()
			value:stop()

			expect(value:get()).toBe(mid)
			expect(value:isIdle()).toBe(true)
			expect(completion:isSettled()).toBe(true)
		end)
	end)

	describe("comandos", function()
		test("set salta sin animar", function()
			local value = Kinetic.value(0)
			value:set(42)

			expect(value:get()).toBe(42)
			expect(value:isIdle()).toBe(true)
		end)

		test("immediate llega al destino sin frames intermedios", function()
			local value = Kinetic.value(0)
			value:start(100, { immediate = true })

			expect(value:get()).toBe(100)
			expect(value:isIdle()).toBe(true)
		end)

		test("pause congela y resume continua con la misma velocidad", function()
			local value = Kinetic.value(0, Kinetic.config.wobbly)
			value:start(100)
			support.step(8)

			local position = value:get()
			local velocity = value:getVelocity()

			value:pause()
			support.step(10)

			expect(value:get()).toBe(position)
			expect(value:isPaused()).toBe(true)

			value:resume()

			expect(value:getVelocity()).toBeCloseTo(velocity, 9)
		end)

		test("retarget mueve el objetivo sin tocar la velocidad", function()
			local value = Kinetic.value(0)
			value:start(100)
			support.step(6)

			local velocity = value:getVelocity()
			value:retarget(50)

			expect(value:getVelocity()).toBe(velocity)

			support.settle(value)
			expect(value:get()).toBe(50)
		end)
	end)

	describe("tipos", function()
		test("anima UDim2 componente a componente", function()
			local value = Kinetic.value(UDim2.fromScale(0, 0))
			value:start(UDim2.new(1, 20, 0.5, -10))
			support.settle(value)

			expect(value:get()).toBe(UDim2.new(1, 20, 0.5, -10))
		end)

		test("anima Color3", function()
			local value = Kinetic.value(Color3.new(1, 0, 0))
			value:start(Color3.new(0, 0, 1))
			support.settle(value)

			local final = value:get() :: Color3
			expect(final.R).toBeCloseTo(0, 3)
			expect(final.B).toBeCloseTo(1, 3)
		end)

		test("boolean es discreto: salta sin interpolar", function()
			local value = Kinetic.value(false)
			value:start(true)

			expect(value:get()).toBe(true)
			expect(value:isIdle()).toBe(true)
		end)

		test("rechaza un destino de otro tipo", function()
			local value = Kinetic.value(0)

			expect(function()
				value:start(UDim2.new() :: any)
			end).toThrow()
		end)
	end)

	describe("ciclo de vida", function()
		test("destroy da de baja el valor y desconecta sus listeners", function()
			local value = Kinetic.value(0)
			local samples = support.record(value)
			value:start(100)
			support.step(3)

			local seen = #samples
			value:destroy()
			support.step(10)

			expect(#samples).toBe(seen)
			expect(value:isIdle()).toBe(true)
		end)
	end)
end)
