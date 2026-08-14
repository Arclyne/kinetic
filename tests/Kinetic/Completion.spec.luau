--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages["jest-globals"])

local Kinetic = require(ReplicatedStorage.Kinetic)
local support = require(script.Parent.support)

local describe = JestGlobals.describe
local test = JestGlobals.test
local expect = JestGlobals.expect

describe("Completion", function()
	test("resuelve como terminada al llegar al reposo", function()
		local value = Kinetic.value(0)
		local result
		value:start(100):andThen(function(r)
			result = r
		end)

		support.settle(value)
		task.wait()

		expect(result).never.toBeNil()
		expect(result.finished).toBe(true)
		expect(result.cancelled).toBe(false)
		expect(result.value).toBe(100)
	end)

	test("resuelve como cancelada si la interrumpen", function()
		local value = Kinetic.value(0)
		local result
		value:start(100):andThen(function(r)
			result = r
		end)

		support.step(3)
		value:stop()
		task.wait()

		expect(result).never.toBeNil()
		expect(result.cancelled).toBe(true)
		expect(result.finished).toBe(false)
	end)

	test("una animacion nueva cancela la anterior", function()
		local value = Kinetic.value(0)
		local first
		value:start(100):andThen(function(r)
			first = r
		end)

		support.step(3)
		value:start(50)
		task.wait()

		expect(first).never.toBeNil()
		expect(first.cancelled).toBe(true)
	end)

	test("andThen sobre una ya resuelta se ejecuta igualmente", function()
		local value = Kinetic.value(0)
		local completion = value:start(0, { immediate = true })

		expect(completion:isSettled()).toBe(true)

		local called = false
		completion:andThen(function()
			called = true
		end)
		task.wait()

		expect(called).toBe(true)
	end)

	test("await bloquea hasta que termina", function()
		local value = Kinetic.value(0)
		local completion = value:start(100, { config = Kinetic.config.stiff })

		local awaited = false
		task.spawn(function()
			completion:await()
			awaited = true
		end)

		support.step(2)
		expect(awaited).toBe(false)

		support.settle(value)
		task.wait()

		expect(awaited).toBe(true)
	end)

	test("cancel detiene la animacion asociada", function()
		local value = Kinetic.value(0)
		local completion = value:start(100)
		support.step(3)

		completion:cancel()

		expect(value:isIdle()).toBe(true)
		expect(completion:isSettled()).toBe(true)
	end)
end)
