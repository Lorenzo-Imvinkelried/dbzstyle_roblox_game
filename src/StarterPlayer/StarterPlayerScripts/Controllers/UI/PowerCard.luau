--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/UI/PowerCard.luau
-- Componente superior izquierdo: Nivel de Poder, Rango, badge de Forma activa/equipada y barras HP/Ki.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local FormsData = require(Shared:WaitForChild("Config"):WaitForChild("FormsData"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local UIPrimitives = require(script.Parent:WaitForChild("UIPrimitives"))

local PowerCard = {}
PowerCard.__index = PowerCard

export type PowerCardObject = typeof(setmetatable({} :: {
	_powerTitle: TextLabel,
	_powerValue: TextLabel,
	_rankBadge: TextLabel,
	_rankStroke: UIStroke,
	_topStroke: UIStroke,
	_formPill: TextLabel,
	_formPillStroke: UIStroke,
	_gravPill: TextLabel,
	_hpFill: Frame,
	_hpLabel: TextLabel,
	_kiFill: Frame,
	_kiLabel: TextLabel,
}, PowerCard))

function PowerCard.new(parent: ScreenGui): PowerCardObject
	local topCard = Instance.new("Frame")
	topCard.Name = "PowerCard"
	topCard.Size = UDim2.fromOffset(310, 128)
	topCard.Position = UDim2.fromOffset(18, 16)
	topCard.BackgroundColor3 = Color3.fromRGB(13, 17, 27)
	topCard.BackgroundTransparency = 0.14
	topCard.BorderSizePixel = 0
	topCard.Parent = parent
	UIPrimitives.AddCorner(topCard, 12)
	local topStroke = UIPrimitives.AddStroke(topCard, Color3.fromRGB(70, 165, 255), 1.8, 0.25)

	local powerTitle = Instance.new("TextLabel")
	powerTitle.Size = UDim2.fromOffset(172, 18)
	powerTitle.Position = UDim2.fromOffset(14, 10)
	powerTitle.BackgroundTransparency = 1
	powerTitle.Text = "NIVEL DE PODER"
	powerTitle.TextColor3 = Color3.fromRGB(165, 185, 215)
	powerTitle.Font = Enum.Font.GothamBold
	powerTitle.TextSize = 10
	powerTitle.TextTruncate = Enum.TextTruncate.AtEnd
	powerTitle.TextXAlignment = Enum.TextXAlignment.Left
	powerTitle.Parent = topCard

	local powerValue = Instance.new("TextLabel")
	powerValue.Size = UDim2.fromOffset(170, 32)
	powerValue.Position = UDim2.fromOffset(14, 24)
	powerValue.BackgroundTransparency = 1
	powerValue.Text = "10"
	powerValue.TextColor3 = GameConfig.Colors.SuperGold
	powerValue.TextStrokeTransparency = 0.25
	powerValue.TextStrokeColor3 = Color3.fromRGB(8, 10, 16)
	powerValue.Font = Enum.Font.FredokaOne
	powerValue.TextSize = 30
	powerValue.TextXAlignment = Enum.TextXAlignment.Left
	powerValue.Parent = topCard

	local rankBadge = Instance.new("TextLabel")
	rankBadge.Size = UDim2.fromOffset(115, 24)
	rankBadge.Position = UDim2.new(1, -127, 0, 14)
	rankBadge.BackgroundColor3 = Color3.fromRGB(28, 36, 56)
	rankBadge.Text = "APRENDIZ"
	rankBadge.TextColor3 = Color3.fromRGB(190, 225, 255)
	rankBadge.TextStrokeTransparency = 0.35
	rankBadge.TextStrokeColor3 = Color3.fromRGB(8, 10, 16)
	rankBadge.Font = Enum.Font.GothamBlack
	rankBadge.TextSize = 11
	rankBadge.Parent = topCard
	UIPrimitives.AddCorner(rankBadge, 7)
	local rankStroke = UIPrimitives.AddStroke(rankBadge, Color3.fromRGB(95, 185, 255), 1.2, 0.3)

	local bonusRow = Instance.new("Frame")
	bonusRow.Size = UDim2.fromOffset(358, 26)
	bonusRow.Position = UDim2.fromOffset(18, 150)
	bonusRow.BackgroundTransparency = 1
	bonusRow.Parent = parent

	local bonusLayout = Instance.new("UIListLayout")
	bonusLayout.FillDirection = Enum.FillDirection.Horizontal
	bonusLayout.Padding = UDim.new(0, 8)
	bonusLayout.Parent = bonusRow

	local formPill = Instance.new("TextLabel")
	formPill.Size = UDim2.fromOffset(196, 26)
	formPill.BackgroundColor3 = Color3.fromRGB(14, 18, 30)
	formPill.BackgroundTransparency = 0.08
	formPill.Text = "FORMA: KAIO-KEN"
	formPill.TextColor3 = Color3.fromRGB(246, 250, 255)
	formPill.TextStrokeTransparency = 0.25
	formPill.TextStrokeColor3 = Color3.fromRGB(8, 10, 16)
	formPill.Font = Enum.Font.GothamBlack
	formPill.TextSize = 11
	formPill.TextTruncate = Enum.TextTruncate.AtEnd
	formPill.Parent = bonusRow
	UIPrimitives.AddCorner(formPill, 7)
	local formPillStroke = UIPrimitives.AddStroke(formPill, GameConfig.Colors.SuperGold, 1.6, 0.25)

	local gravPill = Instance.new("TextLabel")
	gravPill.Size = UDim2.fromOffset(152, 24)
	gravPill.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
	gravPill.BackgroundTransparency = 0.1
	gravPill.Text = "GRAVEDAD x10 (+50%)"
	gravPill.TextColor3 = Color3.fromRGB(88, 195, 255)
	gravPill.Font = Enum.Font.GothamBlack
	gravPill.TextSize = 11
	gravPill.Visible = false
	gravPill.Parent = bonusRow
	UIPrimitives.AddCorner(gravPill, 7)
	UIPrimitives.AddStroke(gravPill, Color3.fromRGB(88, 195, 255), 1.5, 0.1)

	local hpFill, hpLabel = UIPrimitives.MakeBar(topCard, 64, "VIDA: 100 / 100", Color3.fromRGB(82, 222, 108))
	local kiFill, kiLabel = UIPrimitives.MakeBar(topCard, 94, "KI: 100 / 105", GameConfig.Colors.KiCyan)

	return setmetatable({
		_powerTitle = powerTitle,
		_powerValue = powerValue,
		_rankBadge = rankBadge,
		_rankStroke = rankStroke,
		_topStroke = topStroke,
		_formPill = formPill,
		_formPillStroke = formPillStroke,
		_gravPill = gravPill,
		_hpFill = hpFill,
		_hpLabel = hpLabel,
		_kiFill = kiFill,
		_kiLabel = kiLabel,
	}, PowerCard)
end

function PowerCard:UpdateHeader(player: Player)
	local poderBase = (player:GetAttribute("Poder") :: number?) or 10
	local poderEff = (player:GetAttribute("PoderEfectivo") :: number?) or poderBase
	local rango = (player:GetAttribute("Rango") :: string?) or GameConfig.Ranks[1].Name
	local _, rankColor = MathUtils.GetRank(poderBase)

	local activeId = player:GetAttribute("FormaActiva")
	local equippedId = player:GetAttribute("FormaEquipada")
	local activeForm = if typeof(activeId) == "string" and activeId ~= "" then FormsData.ById[activeId] else nil
	local equippedForm = FormsData.Get(if typeof(equippedId) == "string" then equippedId else nil)

	self._powerValue.Text = MathUtils.FormatNumber(poderEff)
	self._powerValue.TextColor3 = if activeForm
		then MathUtils.LiftTextColor(activeForm.PrimaryColor, 0.74)
		else GameConfig.Colors.SuperGold
	self._powerTitle.Text = if activeForm
		then ("PODER TOTAL • BASE " .. MathUtils.FormatNumber(poderBase))
		else "NIVEL DE PODER"
	self._rankBadge.Text = string.upper(rango)
	self._rankBadge.TextColor3 = MathUtils.LiftTextColor(rankColor, 0.72)
	self._rankStroke.Color = rankColor

	if activeForm then
		self._formPill.Text = string.format("★ %s (%s)", string.upper(activeForm.ShortName), MathUtils.FormatMult(activeForm.DamageMult))
		self._formPill.TextColor3 = MathUtils.LiftTextColor(activeForm.PrimaryColor, 0.82)
		self._formPillStroke.Color = activeForm.PrimaryColor
		self._formPillStroke.Transparency = 0
		self._topStroke.Color = activeForm.PrimaryColor
		self._kiFill.BackgroundColor3 = activeForm.PrimaryColor
	else
		self._formPill.Text = "FORMA: " .. string.upper(equippedForm.ShortName)
		self._formPill.TextColor3 = Color3.fromRGB(234, 242, 255)
		self._formPillStroke.Color = equippedForm.PrimaryColor
		self._formPillStroke.Transparency = 0.45
		self._topStroke.Color = Color3.fromRGB(70, 165, 255)
		self._kiFill.BackgroundColor3 = GameConfig.Colors.KiCyan
	end

	self._gravPill.Visible = player:GetAttribute("EnZonaGravedad") == true
end

function PowerCard:UpdateBars(player: Player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.MaxHealth > 0 then
		local ratio = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
		self._hpFill.Size = UDim2.fromScale(ratio, 1)
		self._hpLabel.Text = string.format("VIDA: %s / %s", MathUtils.FormatNumber(math.ceil(hum.Health)), MathUtils.FormatNumber(math.ceil(hum.MaxHealth)))
	end

	local kiCur = (player:GetAttribute("KiActual") :: number?) or 0
	local kiMax = math.max((player:GetAttribute("KiMax") :: number?) or GameConfig.Scaling.BaseMaxKi, 1)
	self._kiFill.Size = UDim2.fromScale(math.clamp(kiCur / kiMax, 0, 1), 1)
	self._kiLabel.Text = string.format("KI: %s / %s", MathUtils.FormatNumber(math.floor(kiCur + 0.5)), MathUtils.FormatNumber(math.floor(kiMax + 0.5)))
end

return PowerCard
