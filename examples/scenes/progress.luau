--!strict
--[[
	Barra de progreso con valores derivados.

	Un solo resorte mueve tres cosas: el ancho de la barra, su color y el texto del
	porcentaje. Las interpolaciones no tienen fisica propia ni se registran en el
	frame loop; se recalculan cuando la fuente cambia.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kinetic = require(ReplicatedStorage.Kinetic)

return function(parent: Instance)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.fromOffset(420, 120)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Parent = parent

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, 0, 0, 28)
	track.Position = UDim2.fromScale(0, 0.5)
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.BackgroundColor3 = Color3.fromRGB(38, 42, 52)
	track.Parent = holder
	Instance.new("UICorner").Parent = track

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(220, 64, 64)
	fill.BorderSizePixel = 0
	fill.Parent = track
	Instance.new("UICorner").Parent = fill

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, 28)
	label.Position = UDim2.new(0, 0, 0, 0)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 16
	label.Text = "0%"
	label.Parent = holder

	local progress = Kinetic.value(0, { tension = 120, friction = 22 })

	-- Tres derivados de la misma fuente. Ninguno cuesta un resorte propio.
	local width = progress:map(function(value)
		return UDim2.fromScale(value, 1)
	end)
	local tint = progress:map({ 0, 0.5, 1 }, {
		Color3.fromRGB(220, 64, 64),
		Color3.fromRGB(230, 190, 60),
		Color3.fromRGB(72, 200, 110),
	})
	local percent = progress:map(function(value)
		return math.round(value * 100)
	end)

	progress:onChange(function()
		fill.Size = width:get() :: UDim2
		fill.BackgroundColor3 = tint:get() :: Color3
		label.Text = string.format("%d%%", percent:get() :: number)
	end)

	local running = true
	task.spawn(function()
		while running do
			progress:start(math.random())
			task.wait(1.6)
		end
	end)

	return function()
		running = false
		progress:destroy()
		holder:Destroy()
	end
end
