--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/UI/ControlsWindow.luau
-- Ventana ordenada de Controles y Guia del Mapa (abrible desde el boton Controles o tecla H).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GameConfig"))
local UIPrimitives = require(script.Parent:WaitForChild("UIPrimitives"))

local ControlsWindow = {}
ControlsWindow.__index = ControlsWindow

export type ControlsWindowObject = typeof(setmetatable({} :: {
	_frame: Frame,
}, ControlsWindow))

function ControlsWindow.new(parent: ScreenGui, onClose: () -> ()): ControlsWindowObject
	local win = Instance.new("Frame")
	win.Name = "ControlsWindow"
	win.Size = UDim2.fromOffset(358, 408)
	win.Position = UDim2.fromOffset(170, 166)
	win.BackgroundColor3 = Color3.fromRGB(13, 17, 27)
	win.BackgroundTransparency = 0.08
	win.BorderSizePixel = 0
	win.Active = true
	win.Visible = false
	win.Parent = parent
	UIPrimitives.AddCorner(win, 14)
	UIPrimitives.AddStroke(win, GameConfig.Colors.KiCyan, 1.5, 0.3)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -56, 0, 28)
	title.Position = UDim2.fromOffset(14, 10)
	title.BackgroundTransparency = 1
	title.Text = "⋮⋮ CONTROLES Y MAPA"
	title.TextColor3 = GameConfig.Colors.KiCyan
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 13
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = win
	UIPrimitives.MakeDraggable(win, title, "ControlsWindow")

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(26, 26)
	closeBtn.Position = UDim2.new(1, -36, 0, 10)
	closeBtn.BackgroundColor3 = Color3.fromRGB(34, 40, 58)
	closeBtn.Text = "✕"
	closeBtn.TextColor3 = Color3.fromRGB(220, 230, 248)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 13
	closeBtn.Parent = win
	UIPrimitives.AddCorner(closeBtn, 7)
	closeBtn.MouseButton1Click:Connect(onClose)

	local entries = {
		{ key = "Click / F", desc = "Combo 4 golpes hacia cursor (rompe árboles/rocas)", col = GameConfig.Stats.Ataque.Color },
		{ key = "1 - 5", desc = "Seleccionar Habilidad equipada (mant. Click Izq.)", col = Color3.fromRGB(58, 198, 255) },
		{ key = "V", desc = "Alternar cámara Lock / Cursor Libre en Kamehameha", col = Color3.fromRGB(110, 245, 195) },
		{ key = "Q (Mant.)", desc = "Guardia Férrea con escudo (+DEF / bloquea daño)", col = GameConfig.Stats.Defensa.Color },
		{ key = "E", desc = "Dash Zanzoken con clones (+AGI / Velocidad)", col = GameConfig.Stats.Agilidad.Color },
		{ key = "2x Esp.", desc = "Volar libre 3D (Espacio sube / Ctrl baja)", col = Color3.fromRGB(130, 228, 255) },
		{ key = "R (Mant.)", desc = "Flexiones de Gravedad (+VIT / HP Máx)", col = GameConfig.Stats.Vitalidad.Color },
		{ key = "C (Mant.)", desc = "Cargar Ki (+KI • aura y viento escalan con Poder)", col = GameConfig.Colors.KiCyan },
		{ key = "X", desc = "Onda de Ki hacia el cursor (cráter y destrucción)", col = GameConfig.Stats.Ki.Color },
		{ key = "T", desc = "Transformar / destransformar Forma equipada", col = GameConfig.Colors.SuperGold },
		{ key = "J / K / G / H", desc = "Stats, Formas, Habilidades y Controles", col = Color3.fromRGB(185, 200, 228) },
	}

	for i, item in ipairs(entries) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -24, 0, 26)
		row.Position = UDim2.fromOffset(12, 46 + (i - 1) * 29)
		row.BackgroundColor3 = Color3.fromRGB(21, 27, 42)
		row.BorderSizePixel = 0
		row.Parent = win
		UIPrimitives.AddCorner(row, 6)

		local kBadge = Instance.new("TextLabel")
		kBadge.Size = UDim2.fromOffset(68, 20)
		kBadge.Position = UDim2.fromOffset(4, 3)
		kBadge.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
		kBadge.Text = item.key
		kBadge.TextColor3 = item.col
		kBadge.Font = Enum.Font.GothamBlack
		kBadge.TextSize = 10
		kBadge.Parent = row
		UIPrimitives.AddCorner(kBadge, 5)

		local desc = Instance.new("TextLabel")
		desc.Size = UDim2.new(1, -80, 1, 0)
		desc.Position = UDim2.fromOffset(78, 0)
		desc.BackgroundTransparency = 1
		desc.Text = item.desc
		desc.TextColor3 = Color3.fromRGB(220, 230, 246)
		desc.Font = Enum.Font.GothamMedium
		desc.TextSize = 10
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextTruncate = Enum.TextTruncate.AtEnd
		desc.Parent = row
	end

	local tip = Instance.new("TextLabel")
	tip.Size = UDim2.new(1, -24, 0, 28)
	tip.Position = UDim2.new(0, 12, 1, -34)
	tip.BackgroundColor3 = Color3.fromRGB(19, 32, 54)
	tip.Text = "Tip: Entrená en el círculo azul (Gravedad x10) para +50% STATS!"
	tip.TextColor3 = Color3.fromRGB(125, 215, 255)
	tip.Font = Enum.Font.GothamBold
	tip.TextSize = 10
	tip.Parent = win
	UIPrimitives.AddCorner(tip, 7)

	return setmetatable({ _frame = win }, ControlsWindow)
end

function ControlsWindow:SetVisible(visible: boolean)
	self._frame.Visible = visible
end

return ControlsWindow
