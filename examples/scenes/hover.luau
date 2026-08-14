--!strict
--[[
	Hover y click sobre un boton.

	El caso mas comun y el que mejor muestra por que un resorte gana a un tween:
	mover el raton dentro y fuera rapido no produce saltos, porque cada `start`
	continua desde la velocidad que llevaba.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kinetic = require(ReplicatedStorage.Kinetic)

local BASE_SIZE = UDim2.fromOffset(220, 64)
local HOVER_SIZE = UDim2.fromOffset(248, 72)
local PRESSED_SIZE = UDim2.fromOffset(206, 60)

return function(parent: Instance)
	local button = Instance.new("TextButton")
	button.Size = BASE_SIZE
	button.Position = UDim2.fromScale(0.5, 0.5)
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.BackgroundColor3 = Color3.fromRGB(64, 120, 255)
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Font = Enum.Font.GothamMedium
	button.TextSize = 18
	button.Text = "Pasa el raton por encima"
	button.AutoButtonColor = false
	button.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = button

	local api = Kinetic.animate(button, {
		Size = BASE_SIZE,
		BackgroundColor3 = Color3.fromRGB(64, 120, 255),
		config = Kinetic.config.wobbly,
	})

	local hovering = false

	button.MouseEnter:Connect(function()
		hovering = true
		api:start({ Size = HOVER_SIZE, BackgroundColor3 = Color3.fromRGB(96, 148, 255) })
	end)

	button.MouseLeave:Connect(function()
		hovering = false
		api:start({ Size = BASE_SIZE, BackgroundColor3 = Color3.fromRGB(64, 120, 255) })
	end)

	button.MouseButton1Down:Connect(function()
		-- `stiff` para que el hundido responda al instante; el rebote se lo deja al soltar.
		api:start({ Size = PRESSED_SIZE, config = Kinetic.config.stiff })
	end)

	button.MouseButton1Up:Connect(function()
		api:start({
			Size = if hovering then HOVER_SIZE else BASE_SIZE,
			config = Kinetic.config.wobbly,
		})
	end)

	return function()
		api:destroy()
		button:Destroy()
	end
end
