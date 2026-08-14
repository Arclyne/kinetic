--!strict
--[[
	Lista con entradas y salidas animadas.

	Muestra `Kinetic.transition`: al quitar un elemento, su instancia sigue viva
	hasta que termina la animacion de salida y solo entonces se destruye. Anadir y
	quitar rapido no rompe nada, porque el diff es por clave.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kinetic = require(ReplicatedStorage.Kinetic)

local PALETTE = {
	Color3.fromRGB(64, 120, 255),
	Color3.fromRGB(72, 200, 110),
	Color3.fromRGB(230, 190, 60),
	Color3.fromRGB(220, 96, 160),
}

return function(parent: Instance)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.fromOffset(320, 420)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Parent = parent

	local listing = Instance.new("Frame")
	listing.Size = UDim2.new(1, 0, 1, -48)
	listing.BackgroundTransparency = 1
	listing.Parent = holder

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = listing

	local nextId = 0
	local items: { { id: number, color: Color3 } } = {}

	local transition = Kinetic.transition({
		key = function(item)
			return item.id
		end,
		parent = listing,
		config = Kinetic.config.gentle,
		trail = 0.03,

		create = function(item)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 48)
			row.BackgroundColor3 = item.color
			row.BorderSizePixel = 0
			Instance.new("UICorner").Parent = row

			local text = Instance.new("TextLabel")
			text.Size = UDim2.fromScale(1, 1)
			text.BackgroundTransparency = 1
			text.TextColor3 = Color3.new(1, 1, 1)
			text.Font = Enum.Font.GothamMedium
			text.TextSize = 16
			text.Text = "Elemento " .. item.id
			text.Parent = row

			return row
		end,

		--[[
			`render` en vez de escribir propiedades directamente porque queremos
			derivar dos propiedades (posicion y transparencia del texto) de los
			mismos valores animados.
		]]
		render = function(instance, values)
			local frame = instance :: Frame
			frame.Position = UDim2.fromOffset(values.offsetX :: number, 0)
			frame.BackgroundTransparency = values.alpha :: number

			local text = frame:FindFirstChildOfClass("TextLabel")
			if text then
				text.TextTransparency = values.alpha :: number
			end
		end,

		from = { offsetX = -320, alpha = 1 },
		enter = { offsetX = 0, alpha = 0 },
		leave = { offsetX = 320, alpha = 1 },
	})

	local function refresh()
		transition:update(items)
	end

	local function makeButton(text: string, x: number, onClick: () -> ())
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(0.5, -4, 0, 40)
		button.Position = UDim2.new(x, x == 0 and 0 or 4, 1, -40)
		button.BackgroundColor3 = Color3.fromRGB(48, 52, 62)
		button.TextColor3 = Color3.new(1, 1, 1)
		button.Font = Enum.Font.GothamMedium
		button.TextSize = 16
		button.Text = text
		button.Parent = holder
		Instance.new("UICorner").Parent = button
		button.MouseButton1Click:Connect(onClick)
		return button
	end

	makeButton("Anadir", 0, function()
		nextId += 1
		table.insert(items, {
			id = nextId,
			color = PALETTE[(nextId - 1) % #PALETTE + 1],
		})
		refresh()
	end)

	makeButton("Quitar", 0.5, function()
		if #items == 0 then
			return
		end
		table.remove(items, math.random(#items))
		refresh()
	end)

	for _ = 1, 4 do
		nextId += 1
		table.insert(items, { id = nextId, color = PALETTE[(nextId - 1) % #PALETTE + 1] })
	end
	refresh()

	return function()
		transition:destroy()
		holder:Destroy()
	end
end
