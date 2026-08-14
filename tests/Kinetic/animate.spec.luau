--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages["jest-globals"])

local Kinetic = require(ReplicatedStorage.Kinetic)
local support = require(script.Parent.support)

local describe = JestGlobals.describe
local test = JestGlobals.test
local expect = JestGlobals.expect

local FrameLoop = Kinetic.internal.FrameLoop

describe("Kinetic.animate", function()
	describe("propiedades", function()
		test("escribe la propiedad hasta el destino", function()
			local frame = Instance.new("Frame")
			frame.Position = UDim2.fromScale(0, 0)

			local api = Kinetic.animate(frame, {
				Position = UDim2.fromScale(0.5, 0.5),
				config = Kinetic.config.stiff,
			})
			support.settle(api)

			expect(frame.Position).toBe(UDim2.fromScale(0.5, 0.5))
		end)

		test("anima varias propiedades a la vez", function()
			local frame = Instance.new("Frame")
			frame.BackgroundTransparency = 0

			local api = Kinetic.animate(frame, {
				Position = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				config = Kinetic.config.stiff,
			})
			support.settle(api)

			expect(frame.Position).toBe(UDim2.fromScale(1, 1))
			expect(frame.BackgroundTransparency).toBe(1)
		end)

		-- El `from` implicito es lo que hace ergonomica la API vanilla: el estado
		-- inicial ya esta en el objeto, no hay que declararlo.
		test("toma el from del valor actual de la propiedad", function()
			local frame = Instance.new("Frame")
			frame.BackgroundTransparency = 0.25

			local api = Kinetic.animate(frame, { BackgroundTransparency = 1 })

			expect(api:get().BackgroundTransparency).toBe(0.25)
		end)

		test("un from explicito gana sobre el valor actual", function()
			local frame = Instance.new("Frame")
			frame.BackgroundTransparency = 0.25

			local api = Kinetic.animate(frame, {
				from = { BackgroundTransparency = 0 },
				BackgroundTransparency = 1,
			})

			expect(api:get().BackgroundTransparency).toBe(0)
		end)
	end)

	describe("atributos", function()
		test("el prefijo @ escribe un atributo", function()
			local part = Instance.new("Part")
			part:SetAttribute("Glow", 0)

			local api = Kinetic.animate(part, { ["@Glow"] = 10, config = Kinetic.config.stiff })
			support.settle(api)

			expect(part:GetAttribute("Glow")).toBe(10)
		end)

		test("un atributo sin definir necesita from explicito", function()
			local part = Instance.new("Part")

			expect(function()
				Kinetic.animate(part, { ["@NoExiste"] = 1 })
			end).toThrow()
		end)
	end)

	describe("errores", function()
		test("rechaza una propiedad inexistente", function()
			local frame = Instance.new("Frame")

			expect(function()
				Kinetic.animate(frame, { NoExisteEstaProp = 1 })
			end).toThrow()
		end)

		test("rechaza una propiedad de tipo no animable", function()
			local frame = Instance.new("Frame")

			expect(function()
				Kinetic.animate(frame, { Name = "otro" :: any })
			end).toThrow()
		end)
	end)

	describe("ciclo de vida", function()
		--[[
			La fuga caracteristica de este tipo de biblioteca: se destruye la
			instancia y el resorte sigue corriendo, escribiendo en un huerfano.
		]]
		test("se auto-destruye cuando la instancia se destruye", function()
			local baseline = FrameLoop.count()

			local frame = Instance.new("Frame")
			frame.Parent = workspace

			local api = Kinetic.animate(frame, {
				BackgroundTransparency = 1,
				config = { tension = 20 },
			})
			support.step(1)

			expect(FrameLoop.count()).toBe(baseline + 1)

			frame:Destroy()
			task.wait()

			expect(FrameLoop.count()).toBe(baseline)
			expect(api:isIdle()).toBe(true)
		end)
	end)
end)
