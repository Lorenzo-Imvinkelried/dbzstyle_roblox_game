--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/UI/AbilityHotbar.luau
-- Barra inferior numerica [1..5] para Habilidades equipadas + barra compacta de carga de Kamehameha.
-- Reemplaza la vieja barra de acciones basicas (que quedan documentadas en Controles [H]).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilitiesData = require(Shared:WaitForChild("Config"):WaitForChild("AbilitiesData"))
local UIPrimitives = require(script.Parent:WaitForChild("UIPrimitives"))
local AbilityAimCamera = require(script.Parent.Parent:WaitForChild("Input"):WaitForChild("AbilityAimCamera"))

local AbilityHotbar = {}
AbilityHotbar.__index = AbilityHotbar

type SlotVisual = {
	slotIndex: number,
	button: TextButton,
	stroke: UIStroke,
	keyLabel: TextLabel,
	nameLabel: TextLabel,
	tagLabel: TextLabel,
	cdOverlay: Frame,
}

export type AbilityHotbarObject = typeof(setmetatable({} :: {
	_slots: { SlotVisual },
	_chargeWrap: Frame,
	_chargeFill: Frame,
	_chargeLabel: TextLabel,
}, AbilityHotbar))

function AbilityHotbar.new(parent: ScreenGui, onSelectSlot: (number) -> ()): AbilityHotbarObject
	-- Barra compacta de carga de habilidad (solo visible mientras mantenes Click cargando)
	local chargeWrap = Instance.new("Frame")
	chargeWrap.Name = "AbilityChargeBar"
	chargeWrap.Size = UDim2.fromOffset(316, 24)
	chargeWrap.AnchorPoint = Vector2.new(0.5, 1)
	chargeWrap.Position = UDim2.new(0.5, 0, 1, -96)
	chargeWrap.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
	chargeWrap.BackgroundTransparency = 0.12
	chargeWrap.BorderSizePixel = 0
	chargeWrap.Visible = false
	chargeWrap.Parent = parent
	UIPrimitives.AddCorner(chargeWrap, 8)
	UIPrimitives.AddStroke(chargeWrap, Color3.fromRGB(68, 210, 255), 1.6, 0.1)

	local chargeFill = Instance.new("Frame")
	chargeFill.Size = UDim2.fromScale(0, 1)
	chargeFill.BackgroundColor3 = Color3.fromRGB(48, 198, 255)
	chargeFill.BorderSizePixel = 0
	chargeFill.Parent = chargeWrap
	UIPrimitives.AddCorner(chargeFill, 8)

	local chargeLabel = Instance.new("TextLabel")
	chargeLabel.Size = UDim2.fromScale(1, 1)
	chargeLabel.BackgroundTransparency = 1
	chargeLabel.Text = "CARGANDO KAMEHAMEHA... 0%"
	chargeLabel.TextColor3 = Color3.new(1, 1, 1)
	chargeLabel.Font = Enum.Font.GothamBlack
	chargeLabel.TextSize = 11
	chargeLabel.TextStrokeTransparency = 0.25
	chargeLabel.ZIndex = 2
	chargeLabel.Parent = chargeWrap

	-- Barra numerica de Habilidades [1]..[5]
	local hotbar = Instance.new("Frame")
	hotbar.Name = "AbilityHotbar"
	hotbar.Size = UDim2.fromOffset(456, 70)
	hotbar.AnchorPoint = Vector2.new(0.5, 1)
	hotbar.Position = UDim2.new(0.5, 0, 1, -16)
	hotbar.BackgroundColor3 = Color3.fromRGB(13, 17, 27)
	hotbar.BackgroundTransparency = 0.20
	hotbar.BorderSizePixel = 0
	hotbar.Parent = parent
	UIPrimitives.AddCorner(hotbar, 13)
	UIPrimitives.AddStroke(hotbar, Color3.fromRGB(58, 76, 114), 1.5, 0.30)

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = hotbar

	local slots: { SlotVisual } = {}
	for i = 1, AbilitiesData.MaxSlots do
		local btn = Instance.new("TextButton")
		btn.Name = "AbilitySlot_" .. tostring(i)
		btn.Size = UDim2.fromOffset(82, 56)
		btn.BackgroundColor3 = Color3.fromRGB(20, 25, 38)
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.ClipsDescendants = true
		btn.Parent = hotbar
		UIPrimitives.AddCorner(btn, 9)
		local stroke = UIPrimitives.AddStroke(btn, Color3.fromRGB(58, 72, 102), 1.3, 0.55)

		local keyLbl = Instance.new("TextLabel")
		keyLbl.Size = UDim2.fromOffset(18, 16)
		keyLbl.Position = UDim2.fromOffset(4, 4)
		keyLbl.BackgroundColor3 = Color3.fromRGB(12, 15, 24)
		keyLbl.Text = tostring(i)
		keyLbl.TextColor3 = Color3.fromRGB(190, 206, 232)
		keyLbl.Font = Enum.Font.GothamBlack
		keyLbl.TextSize = 10
		keyLbl.Parent = btn
		UIPrimitives.AddCorner(keyLbl, 4)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -8, 0, 18)
		nameLbl.Position = UDim2.fromOffset(4, 22)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text = "Vacío"
		nameLbl.TextColor3 = Color3.fromRGB(110, 124, 150)
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 10
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.Parent = btn

		local tagLbl = Instance.new("TextLabel")
		tagLbl.Size = UDim2.new(1, -8, 0, 13)
		tagLbl.Position = UDim2.fromOffset(4, 40)
		tagLbl.BackgroundTransparency = 1
		tagLbl.Text = ""
		tagLbl.TextColor3 = Color3.fromRGB(120, 195, 255)
		tagLbl.Font = Enum.Font.GothamBlack
		tagLbl.TextSize = 9
		tagLbl.TextTruncate = Enum.TextTruncate.AtEnd
		tagLbl.Parent = btn

		local cdOverlay = Instance.new("Frame")
		cdOverlay.Size = UDim2.fromScale(1, 0)
		cdOverlay.AnchorPoint = Vector2.new(0, 1)
		cdOverlay.Position = UDim2.fromScale(0, 1)
		cdOverlay.BackgroundColor3 = Color3.fromRGB(8, 10, 18)
		cdOverlay.BackgroundTransparency = 0.35
		cdOverlay.BorderSizePixel = 0
		cdOverlay.ZIndex = 3
		cdOverlay.Parent = btn

		local slotIdx = i
		btn.MouseButton1Click:Connect(function()
			onSelectSlot(slotIdx)
		end)

		table.insert(slots, {
			slotIndex = i,
			button = btn,
			stroke = stroke,
			keyLabel = keyLbl,
			nameLabel = nameLbl,
			tagLabel = tagLbl,
			cdOverlay = cdOverlay,
		})
	end

	return setmetatable({
		_slots = slots,
		_chargeWrap = chargeWrap,
		_chargeFill = chargeFill,
		_chargeLabel = chargeLabel,
	}, AbilityHotbar)
end

function AbilityHotbar:Update(player: Player)
	local now = os.clock()
	local selectedSlot = (player:GetAttribute("SelectedAbilitySlot") :: number?) or 0

	for _, slot in ipairs(self._slots) do
		local abilityId = player:GetAttribute("AbilitySlot_" .. tostring(slot.slotIndex))
		local ability = if typeof(abilityId) == "string" and abilityId ~= "" then AbilitiesData.Get(abilityId) else nil
		local isSelected = (selectedSlot == slot.slotIndex) and ability ~= nil

		if ability then
			slot.nameLabel.Text = ability.ShortName
			slot.nameLabel.TextColor3 = Color3.new(1, 1, 1)
			slot.tagLabel.Text = if isSelected then "CLICK IZQ." else "LISTA"
			slot.tagLabel.TextColor3 = ability.PrimaryColor
			slot.stroke.Color = ability.PrimaryColor
			if isSelected then
				slot.button.BackgroundColor3 = Color3.fromRGB(30, 48, 76)
				slot.stroke.Thickness = 2.6
				slot.stroke.Transparency = 0
			else
				slot.button.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
				slot.stroke.Thickness = 1.4
				slot.stroke.Transparency = 0.4
			end

			local cdEnd = (player:GetAttribute("CD_Ability_" .. ability.Id) :: number?) or 0
			local frac = math.clamp(math.max(0, cdEnd - now) / math.max(ability.Cooldown, 0.1), 0, 1)
			slot.cdOverlay.Size = UDim2.fromScale(1, frac)
		else
			slot.nameLabel.Text = "Vacío"
			slot.nameLabel.TextColor3 = Color3.fromRGB(98, 112, 138)
			slot.tagLabel.Text = ""
			slot.button.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
			slot.stroke.Color = Color3.fromRGB(54, 66, 94)
			slot.stroke.Thickness = 1.2
			slot.stroke.Transparency = 0.65
			slot.cdOverlay.Size = UDim2.fromScale(1, 0)
		end
	end

	local chargeFrac = AbilityAimCamera.GetChargeFraction()
	if chargeFrac > 0.001 then
		self._chargeWrap.Visible = true
		self._chargeFill.Size = UDim2.fromScale(chargeFrac, 1)
		local pct = math.floor(chargeFrac * 100 + 0.5)
		local camTag = if AbilityAimCamera.IsFreeCursorMode() then "Cursor Libre [V]" else "Cámara Lock [V]"
		self._chargeLabel.Text = if pct >= 100
			then ("¡MÁXIMO! (SOLTÁ) • " .. camTag)
			else string.format("KAMEHAMEHA %d%% • %s", pct, camTag)
		self._chargeFill.BackgroundColor3 = if pct >= 100 then Color3.fromRGB(165, 242, 255) else Color3.fromRGB(48, 198, 255)
	else
		self._chargeWrap.Visible = false
	end
end

return AbilityHotbar
