--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages["jest-globals"])

local Kinetic = require(ReplicatedStorage.Kinetic)
local support = require(script.Parent.support)

local describe = JestGlobals.describe
local test = JestGlobals.test
local expect = JestGlobals.expect
local afterEach = JestGlobals.afterEach

local FOLDER_NAME = "KineticDebug"

describe("telemetria de depuracion", function()
	afterEach(function()
		Kinetic.setDebugEnabled(false)
	end)

	test("apagada por defecto y sin carpeta", function()
		expect(Kinetic.isDebugEnabled()).toBe(false)
		expect(ReplicatedStorage:FindFirstChild(FOLDER_NAME)).toBeNil()
	end)

	test("al activarla crea la carpeta con sus atributos", function()
		Kinetic.setDebugEnabled(true)

		local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		expect(folder).never.toBeNil()
		expect(folder:GetAttribute("ActiveNodes")).never.toBeNil()
		expect(folder:GetAttribute("FrameMs")).never.toBeNil()
		expect(folder:GetAttribute("PeakMs")).never.toBeNil()
	end)

	test("al apagarla se lleva la carpeta", function()
		Kinetic.setDebugEnabled(true)
		Kinetic.setDebugEnabled(false)

		expect(Kinetic.isDebugEnabled()).toBe(false)
		expect(ReplicatedStorage:FindFirstChild(FOLDER_NAME)).toBeNil()
	end)

	test("activarla dos veces no duplica la carpeta", function()
		Kinetic.setDebugEnabled(true)
		Kinetic.setDebugEnabled(true)

		local found = 0
		for _, child in ReplicatedStorage:GetChildren() do
			if child.Name == FOLDER_NAME then
				found += 1
			end
		end
		expect(found).toBe(1)
	end)

	test("getStats cuenta los nodos activos", function()
		local before = Kinetic.getStats().activeNodes

		local value = Kinetic.value(0, { tension = 20 })
		value:start(100)
		support.step(1)

		expect(Kinetic.getStats().activeNodes).toBe(before + 1)

		value:destroy()
		expect(Kinetic.getStats().activeNodes).toBe(before)
	end)

	test("getStats funciona con la telemetria apagada", function()
		local stats = Kinetic.getStats()

		expect(type(stats.activeNodes)).toBe("number")
		expect(type(stats.frameMs)).toBe("number")
		expect(type(stats.peakMs)).toBe("number")
	end)
end)
