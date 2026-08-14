--!strict
--[[
	Arrastrar con inercia.

	Mientras arrastras se usa `set`, que escribe sin animar y sigue al raton al
	instante. Al soltar, se lanza un resorte hacia el centro con la velocidad que
	traia el gesto: por eso la carta sale disparada si la sueltas en movimiento.

	Es el caso que mejor justifica la biblioteca. Con un tween habria que calcular
	a mano una duracion en funcion de la velocidad, y aun asi el arranque se notaria.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Kinetic = require(ReplicatedStorage.Kinetic)

return function(parent: Instance)
	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(160, 200)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = Color3.fromRGB(64, 120, 255)
	card.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = card

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 16
	label.Text = "Arrastrame\ny sueltame"
	label.Parent = card

	local home = Vector2.new(0, 0)
	local offset = Kinetic.value(home, { tension = 200, friction = 18 })

	offset:onChange(function(value)
		local v = value :: Vector2
		card.Position = UDim2.new(0.5, v.X, 0.5, v.Y)
	end)

	local dragging = false
	local grabOffset = Vector2.zero
	local lastPosition = Vector2.zero
	local lastTime = os.clock()
	local velocity = Vector2.zero

	card.InputBegan:Connect(function(input)
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		dragging = true
		offset:stop()

		local current = offset:get() :: Vector2
		grabOffset = current - Vector2.new(input.Position.X, input.Position.Y)
		lastPosition = current
		lastTime = os.clock()
		velocity = Vector2.zero
	end)

	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		local target = Vector2.new(input.Position.X, input.Position.Y) + grabOffset

		--[[
			Velocidad instantanea del gesto, en unidades por segundo. Es lo que luego
			se le entrega al resorte para que el impulso continue.
		]]
		local now = os.clock()
		local dt = math.max(now - lastTime, 1 / 240)
		velocity = (target - lastPosition) / dt
		lastPosition = target
		lastTime = now

		-- Durante el arrastre no hay fisica: la carta debe seguir al dedo exactamente.
		offset:set(target)
	end)

	UserInputService.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		dragging = false

		offset:start(home, {
			config = {
				tension = 200,
				friction = 18,
				-- La velocidad del gesto entra tal cual en el resorte.
				velocity = { velocity.X, velocity.Y },
			},
		})
	end)

	return function()
		offset:destroy()
		card:Destroy()
	end
end
