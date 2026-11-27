--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/UI/StatsPanel.luau
-- Ventana desplegable de Estadisticas [J]: 5 stats, bonos derivados y multiplicador total.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local FormsData = require(Shared:WaitForChild("Config"):WaitForChild("FormsData"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local UIPrimitives = require(script.Parent:WaitForChild("UIPrimitives"))

local StatsPanel = {}
StatsPanel.__index = StatsPanel

type StatRow = {
	valLabel: TextLabel,
	subLabel: TextLabel,
	stroke: UIStroke,
}

export type StatsPanelObject = typeof(setmetatable({} :: {
	_frame: Frame,
	_rows: { [string]: StatRow },
	_multFooter: TextLabel,
}, StatsPanel))

function StatsPanel.new(parent: ScreenGui, onClose: () -> ()): StatsPanelObject
	local panel = Instance.new("Frame")
	panel.Name = "StatsPanel"
	panel.Size = UDim2.fromOffset(296, 304)
	panel.Position = UDim2.fromOffset(164, 186)
	panel.BackgroundColor3 = Color3.fromRGB(13, 17, 27)
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	panel.Active = true
	panel.Visible = false
	panel.Parent = parent
	UIPrimitives.AddCorner(panel, 14)
	UIPrimitives.AddStroke(panel, GameConfig.Stats.Agilidad.Color, 1.5, 0.3)

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -56, 0, 28)
	header.Position = UDim2.fromOffset(14, 10)
	header.BackgroundTransparency = 1
	header.Text = "⋮⋮ ESTADÍSTICAS DE GUERRERO"
	header.TextColor3 = Color3.fromRGB(215, 232, 255)
	header.Font = Enum.Font.GothamBlack
	header.TextSize = 12
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Parent = panel
	UIPrimitives.MakeDraggable(panel, header, "StatsPanel")

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(26, 26)
	closeBtn.Position = UDim2.new(1, -36, 0, 10)
	closeBtn.BackgroundColor3 = Color3.fromRGB(34, 40, 58)
	closeBtn.Text = "✕"
	closeBtn.TextColor3 = Color3.fromRGB(220, 230, 248)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 13
	closeBtn.Parent = panel
	UIPrimitives.AddCorner(closeBtn, 7)
	closeBtn.MouseButton1Click:Connect(onClose)

	local rows: { [string]: StatRow } = {}
	for idx, statKey in ipairs(GameConfig.StatsOrder) do
		local meta = GameConfig.Stats[statKey]
		local row = Instance.new("Frame")
		row.Name = "Row_" .. statKey
		row.Size = UDim2.new(1, -24, 0, 40)
		row.Position = UDim2.fromOffset(12, 46 + (idx - 1) * 44)
		row.BackgroundColor3 = Color3.fromRGB(22, 27, 42)
		row.BackgroundTransparency = 0.06
		row.BorderSizePixel = 0
		row.Parent = panel
		UIPrimitives.AddCorner(row, 8)
		local rowStroke = UIPrimitives.AddStroke(row, meta.Color, 1.2, 0.65)

		local accent = Instance.new("Frame")
		accent.Size = UDim2.new(0, 5, 1, -10)
		accent.Position = UDim2.fromOffset(6, 5)
		accent.BackgroundColor3 = meta.Color
		accent.BorderSizePixel = 0
		accent.Parent = row
		UIPrimitives.AddCorner(accent, 3)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.fromOffset(125, 18)
		nameLbl.Position = UDim2.fromOffset(18, 4)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text = string.upper(meta.Label)
		nameLbl.TextColor3 = Color3.new(1, 1, 1)
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 13
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Parent = row

		local subLbl = Instance.new("TextLabel")
		subLbl.Size = UDim2.fromOffset(175, 15)
		subLbl.Position = UDim2.fromOffset(18, 21)
		subLbl.BackgroundTransparency = 1
		subLbl.Text = meta.KeybindText
		subLbl.TextColor3 = Color3.fromRGB(152, 168, 195)
		subLbl.Font = Enum.Font.GothamMedium
		subLbl.TextSize = 10
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.Parent = row

		local valLbl = Instance.new("TextLabel")
		valLbl.Size = UDim2.fromOffset(78, 32)
		valLbl.Position = UDim2.new(1, -86, 0, 4)
		valLbl.BackgroundTransparency = 1
		valLbl.Text = "1"
		valLbl.TextColor3 = meta.Color
		valLbl.Font = Enum.Font.FredokaOne
		valLbl.TextSize = 24
		valLbl.TextXAlignment = Enum.TextXAlignment.Right
		valLbl.Parent = row

		rows[statKey] = {
			valLabel = valLbl,
			subLabel = subLbl,
			stroke = rowStroke,
		}
	end

	local multFooter = Instance.new("TextLabel")
	multFooter.Size = UDim2.new(1, -24, 0, 26)
	multFooter.Position = UDim2.new(0, 12, 1, -34)
	multFooter.BackgroundColor3 = Color3.fromRGB(20, 28, 46)
	multFooter.Text = "Multiplicador activo: x1.0"
	multFooter.TextColor3 = GameConfig.Colors.SuperGold
	multFooter.Font = Enum.Font.GothamBold
	multFooter.TextSize = 11
	multFooter.Parent = panel
	UIPrimitives.AddCorner(multFooter, 7)

	return setmetatable({
		_frame = panel,
		_rows = rows,
		_multFooter = multFooter,
	}, StatsPanel)
end

function StatsPanel:SetVisible(visible: boolean)
	self._frame.Visible = visible
end

function StatsPanel:Refresh(player: Player)
	local init = GameConfig.InitialStats
	local sc = GameConfig.Scaling

	local baseAtq = (player:GetAttribute("Ataque") :: number?) or init.Ataque
	local baseDef = (player:GetAttribute("Defensa") :: number?) or init.Defensa
	local baseAgi = (player:GetAttribute("Agilidad") :: number?) or init.Agilidad
	local baseVit = (player:GetAttribute("Vitalidad") :: number?) or init.Vitalidad
	local baseKi = (player:GetAttribute("Ki") :: number?) or init.Ki

	local activeId = player:GetAttribute("FormaActiva")
	local activeForm = if typeof(activeId) == "string" and activeId ~= "" then FormsData.ById[activeId] else nil
	local combatMult = if activeForm then activeForm.DamageMult else 1.0

	local atq = math.floor(baseAtq * combatMult + 0.5)
	local def = math.floor(baseDef * combatMult + 0.5)
	local agi = math.floor(baseAgi * combatMult + 0.5)
	local vit = math.floor(baseVit * combatMult + 0.5)
	local ki = math.floor(baseKi * combatMult + 0.5)

	self._rows.Ataque.valLabel.Text = MathUtils.FormatNumber(atq)
	self._rows.Ataque.subLabel.Text = string.format("Click/F • Daño %s", MathUtils.FormatNumber(math.floor(sc.BasePunchDamage * combatMult + atq * sc.DamagePerAttack)))

	self._rows.Defensa.valLabel.Text = MathUtils.FormatNumber(def)
	self._rows.Defensa.subLabel.Text = string.format("Mant. Q • Mitig. %d%%", MathUtils.ComputeDamageMitigation(def))

	self._rows.Agilidad.valLabel.Text = MathUtils.FormatNumber(agi)
	local formSpd = if activeForm then activeForm.SpeedBonus else 0
	local spd = math.min(sc.MaxWalkSpeed + formSpd, math.floor(sc.BaseWalkSpeed + agi * sc.WalkSpeedPerAgility + formSpd))
	local atkSpd = MathUtils.ComputeAttackSpeedMult(agi)
	self._rows.Agilidad.subLabel.Text = string.format("Vel. %d • Golpe/Ki x%.2f", spd, atkSpd)

	self._rows.Vitalidad.valLabel.Text = MathUtils.FormatNumber(vit)
	self._rows.Vitalidad.subLabel.Text = string.format("Mant. R • HP Max %s", MathUtils.FormatNumber(sc.BaseMaxHealth + math.floor(vit * sc.HealthPerVitality)))

	self._rows.Ki.valLabel.Text = MathUtils.FormatNumber(ki)
	self._rows.Ki.subLabel.Text = string.format("C / X • Ki Max %s", MathUtils.FormatNumber(sc.BaseMaxKi + math.floor(ki * sc.KiPerStat)))

	local trainMult = if activeForm then activeForm.StatMult else 1.0
	if player:GetAttribute("EnZonaGravedad") == true then
		trainMult *= GameConfig.Multipliers.GravityZoneBonus
	end
	self._multFooter.Text = string.format(
		"Stats %s • Entrenamiento %s",
		MathUtils.FormatMult(combatMult),
		MathUtils.FormatMult(trainMult)
	)
end

function StatsPanel:Pulse(statKey: string)
	local info = self._rows[statKey]
	if not info then
		return
	end
	info.stroke.Transparency = 0
	info.stroke.Thickness = 2.6
	TweenService:Create(info.stroke, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 0.65,
		Thickness = 1.2,
	}):Play()

	info.valLabel.TextSize = 28
	TweenService:Create(info.valLabel, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		TextSize = 24,
	}):Play()
end

return StatsPanel
