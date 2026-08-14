--!strict
--[[
	Selector de escenas para el place de desarrollo (`dev.project.json`).

	Cada escena es un modulo que recibe un contenedor y devuelve una funcion de
	limpieza. Solo hay una escena viva a la vez.
]]

local Players = game:GetService("Players")

local scenes = script.Parent:WaitForChild("scenes")

local ORDER = { "hover", "progress", "list", "drag", "benchmark" }

local gui = Instance.new("ScreenGui")
gui.Name = "KineticExamples"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local background = Instance.new("Frame")
background.Size = UDim2.fromScale(1, 1)
background.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
background.BorderSizePixel = 0
background.Parent = gui

local stage = Instance.new("Frame")
stage.Size = UDim2.new(1, 0, 1, -56)
stage.Position = UDim2.fromOffset(0, 56)
stage.BackgroundTransparency = 1
stage.Parent = background

local bar = Instance.new("Frame")
bar.Size = UDim2.new(1, 0, 0, 56)
bar.BackgroundColor3 = Color3.fromRGB(30, 33, 40)
bar.BorderSizePixel = 0
bar.Parent = background

local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.Padding = UDim.new(0, 8)
layout.VerticalAlignment = Enum.VerticalAlignment.Center
layout.Parent = bar

local padding = Instance.new("UIPadding")
padding.PaddingLeft = UDim.new(0, 12)
padding.Parent = bar

local cleanup: (() -> ())? = nil
local buttons: { [string]: TextButton } = {}
local currentName: string? = nil

local function show(name: string)
	if cleanup then
		cleanup()
		cleanup = nil
	end
	for otherName, button in buttons do
		button.BackgroundColor3 = if otherName == name then Color3.fromRGB(64, 120, 255) else Color3.fromRGB(48, 52, 62)
	end

	currentName = name
	local scene = require(scenes:FindFirstChild(name)) :: (parent: Instance) -> (() -> ())?
	cleanup = scene(stage)
end

for _, name in ORDER do
	local module = scenes:FindFirstChild(name)
	if not module then
		continue
	end

	local button = Instance.new("TextButton")
	button.Size = UDim2.fromOffset(120, 36)
	button.BackgroundColor3 = Color3.fromRGB(48, 52, 62)
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Font = Enum.Font.GothamMedium
	button.TextSize = 15
	button.Text = name
	button.Parent = bar
	Instance.new("UICorner").Parent = button

	buttons[name] = button
	button.MouseButton1Click:Connect(function()
		if currentName ~= name then
			show(name)
		end
	end)
end

show(ORDER[1])
