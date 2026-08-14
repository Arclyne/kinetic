--!strict
--[[
	Benchmark reproducible del frame loop.

	Mide ms/frame contra numero de resortes **activos**, que es la variable que
	importa: Kinetic no cuesta nada cuando nada se mueve. Los resultados de
	`docs/DESIGN.md` seccion 3.7 salieron de aqui.

	Se mide sin escribir en instancias a proposito: lo que se quiere aislar es el
	coste del integrador, no el de `Instance.__newindex`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kinetic = require(ReplicatedStorage.Kinetic)

local FrameLoop = Kinetic.internal.FrameLoop

local WARMUP_FRAMES = 5
local SAMPLE_FRAMES = 60
local FRAME = 1 / 60

type Case = {
	label: string,
	count: number,
	make: (progress: number) -> any,
}

local CASES: { Case } = {
	{
		label = "number (1 escalar)",
		count = 10,
		make = function(x)
			return x
		end,
	},
	{
		label = "number (1 escalar)",
		count = 100,
		make = function(x)
			return x
		end,
	},
	{
		label = "number (1 escalar)",
		count = 1000,
		make = function(x)
			return x
		end,
	},
	{
		label = "UDim2 (4 escalares)",
		count = 250,
		make = function(x)
			return UDim2.fromOffset(x, x)
		end,
	},
	{
		label = "UDim2 (4 escalares)",
		count = 1000,
		make = function(x)
			return UDim2.fromOffset(x, x)
		end,
	},
	{
		label = "Color3 (3 escalares)",
		count = 500,
		make = function(x)
			return Color3.new(x / 1000, 0, 1 - x / 1000)
		end,
	},
}

type Result = {
	label: string,
	count: number,
	median: number,
	mean: number,
	p95: number,
}

local function runCase(case: Case): Result
	local springs = table.create(case.count)
	for index = 1, case.count do
		-- `gentle` tarda lo suficiente en asentarse como para seguir activo durante
		-- toda la medicion; si se asentaran a mitad, el coste medido caeria solo.
		local spring = Kinetic.value(case.make(0), { tension = 120, friction = 14 })
		spring:start(case.make(1000))
		springs[index] = spring
	end

	for _ = 1, WARMUP_FRAMES do
		FrameLoop.stepManually(FRAME)
	end

	local samples = table.create(SAMPLE_FRAMES)
	for _ = 1, SAMPLE_FRAMES do
		local started = os.clock()
		FrameLoop.stepManually(FRAME)
		table.insert(samples, (os.clock() - started) * 1000)
	end

	for _, spring in springs do
		spring:destroy()
	end

	table.sort(samples)
	local total = 0
	for _, sample in samples do
		total += sample
	end

	return {
		label = case.label,
		count = case.count,
		median = samples[math.ceil(#samples / 2)],
		mean = total / #samples,
		p95 = samples[math.ceil(#samples * 0.95)],
	}
end

--- Corre el benchmark y devuelve las filas, ademas de imprimirlas.
local function run(): { Result }
	local results = {}

	print("== Kinetic: coste del frame loop ==")
	print(string.format("%-24s %7s %10s %10s %10s", "caso", "activos", "mediana", "media", "p95"))

	for _, case in CASES do
		local result = runCase(case)
		table.insert(results, result)
		print(
			string.format(
				"%-24s %7d %9.3fms %9.3fms %9.3fms",
				result.label,
				result.count,
				result.median,
				result.mean,
				result.p95
			)
		)
	end

	print("(medido sin escribir en instancias: aisla el integrador)")
	return results
end

return function(parent: Instance)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromOffset(460, 120)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundColor3 = Color3.fromRGB(30, 33, 40)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.Code
	label.TextSize = 14
	label.Text = "Midiendo..."
	label.Parent = parent
	Instance.new("UICorner").Parent = label

	task.defer(function()
		local results = run()
		local lines = { "Resultados en el Output.", "" }
		for _, result in results do
			table.insert(lines, string.format("%s x%d -> %.3f ms", result.label, result.count, result.median))
		end
		label.Text = table.concat(lines, "\n")
	end)

	return function()
		label:Destroy()
	end
end
