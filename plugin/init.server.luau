--!strict
--[[
	Inspector de resortes activos.

	Un plugin de Studio corre en un contexto de script distinto al del juego: no
	comparte memoria ni cache de `require` con Kinetic, asi que no puede leer sus
	tablas internas. Lo que si comparte es el DataModel, y por ahi es por donde
	entra: el juego publica atributos en `ReplicatedStorage.KineticDebug` cuando se
	llama a `Kinetic.setDebugEnabled(true)`, y este plugin los lee.

	Sin esa llamada el plugin muestra instrucciones en vez de datos, que es
	preferible a un panel en blanco que parece roto.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "KineticDebug"
local POLL_INTERVAL = 0.2

local toolbar = plugin:CreateToolbar("Kinetic")
local button = toolbar:CreateButton(
	"Inspector",
	"Resortes activos y coste por frame",
	"rbxasset://textures/ui/GuiImagePlaceholder.png"
)
--[[
	`CreateDockWidgetPluginGui` figura como deprecada en el dump de la API, pero
	Roblox no ha publicado reemplazo: sigue siendo la unica forma de crear un panel
	acoplable desde un plugin. Se silencia aqui, y no en `selene.toml`, para que el
	aviso vuelva a saltar en cuanto exista alternativa.
]]
-- selene: allow(deprecated)
local widget = plugin:CreateDockWidgetPluginGui(
	"KineticInspector",
	DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 260, 200, 220, 160)
)
widget.Title = "Kinetic — Inspector"

local root = Instance.new("Frame")
root.Size = UDim2.fromScale(1, 1)
root.BackgroundColor3 = Color3.fromRGB(30, 33, 40)
root.BorderSizePixel = 0
root.Parent = widget

local padding = Instance.new("UIPadding")
for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
	(padding :: any)[side] = UDim.new(0, 12)
end
padding.Parent = root

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = root

local function makeLabel(order: number, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, size + 8)
	label.BackgroundTransparency = 1
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.TextWrapped = true
	label.Font = Enum.Font.Code
	label.TextSize = size
	label.LayoutOrder = order
	label.Text = ""
	label.Parent = root
	return label
end

local statusLabel = makeLabel(1, 13, Color3.fromRGB(150, 156, 170))
local nodesLabel = makeLabel(2, 24, Color3.fromRGB(235, 238, 245))
local frameLabel = makeLabel(3, 14, Color3.fromRGB(190, 196, 210))
local peakLabel = makeLabel(4, 14, Color3.fromRGB(190, 196, 210))
local hintLabel = makeLabel(5, 12, Color3.fromRGB(120, 126, 140))
hintLabel.Size = UDim2.new(1, 0, 0, 64)

local function showIdle(message: string)
	statusLabel.Text = message
	nodesLabel.Text = "—"
	frameLabel.Text = ""
	peakLabel.Text = ""
	hintLabel.Text = "Activalo desde el juego:\nKinetic.setDebugEnabled(true)"
end

local function refresh()
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		showIdle(if RunService:IsRunning() then "Telemetria apagada" else "Sin sesion en marcha")
		return
	end

	local updatedAt = folder:GetAttribute("UpdatedAt") :: number?
	local nodes = folder:GetAttribute("ActiveNodes") :: number?
	local frameMs = folder:GetAttribute("FrameMs") :: number?
	local peakMs = folder:GetAttribute("PeakMs") :: number?

	if updatedAt == nil or nodes == nil then
		showIdle("Telemetria incompleta")
		return
	end

	statusLabel.Text = "Resortes activos"
	nodesLabel.Text = string.format("%d", nodes)
	frameLabel.Text = string.format("frame   %.3f ms", frameMs or 0)
	peakLabel.Text = string.format("pico    %.3f ms", peakMs or 0)

	--[[
		El presupuesto de 0.5 ms sale de `docs/DESIGN.md` seccion 3.7. Pasarse no es
		un error, pero conviene verlo.
	]]
	frameLabel.TextColor3 = if (frameMs or 0) > 0.5 then Color3.fromRGB(235, 180, 90) else Color3.fromRGB(190, 196, 210)

	hintLabel.Text = if nodes == 0 then "Nada moviendose: Kinetic no cuesta\nnada cuando el set esta vacio." else ""
end

local polling: thread? = nil

local function setActive(active: boolean)
	button:SetActive(active)
	widget.Enabled = active

	if not active then
		if polling then
			task.cancel(polling :: thread)
			polling = nil
		end
		return
	end

	if polling then
		return
	end
	polling = task.spawn(function()
		while true do
			refresh()
			task.wait(POLL_INTERVAL)
		end
	end)
end

button.Click:Connect(function()
	setActive(not widget.Enabled)
end)

widget:GetPropertyChangedSignal("Enabled"):Connect(function()
	setActive(widget.Enabled)
end)

if widget.Enabled then
	setActive(true)
else
	showIdle("Inspector detenido")
end
