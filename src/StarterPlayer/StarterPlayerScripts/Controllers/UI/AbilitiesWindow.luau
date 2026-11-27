--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/UI/AbilitiesWindow.luau
-- Ventana desplegable "Habilidades" [G]: muestra habilidades disponibles y permite equiparlas
-- en la barra numerica [1..5] para seleccionarlas y lanzarlas con Click Izquierdo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilitiesData = require(Shared:WaitForChild("Config"):WaitForChild("AbilitiesData"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local UIPrimitives = require(script.Parent:WaitForChild("UIPrimitives"))

local AbilitiesWindow = {}
AbilitiesWindow.__index = AbilitiesWindow

type AbilityCardVisual = {
	ability: Types.AbilityDef,
	frame: Frame,
	stroke: UIStroke,
	actionBtn: TextButton,
	slotBadge: TextLabel,
}

export type AbilitiesWindowObject = typeof(setmetatable({} :: {
	_frame: Frame,
	_cards: { AbilityCardVisual },
}, AbilitiesWindow))

local function findEquippedSlot(player: Player, abilityId: string): number?
	for i = 1, AbilitiesData.MaxSlots do
		if player:GetAttribute("AbilitySlot_" .. tostring(i)) == abilityId then
			return i
		end
	end
	return nil
end

function AbilitiesWindow.new(
	parent: ScreenGui,
	onEquip: (string) -> (),
	onUnequip: (string) -> (),
	onClose: () -> ()
): AbilitiesWindowObject
	local win = Instance.new("Frame")
	win.Name = "AbilitiesWindow"
	win.Size = UDim2.fromOffset(396, 332)
	win.Position = UDim2.fromOffset(164, 186)
	win.BackgroundColor3 = Color3.fromRGB(13, 17, 27)
	win.BackgroundTransparency = 0.08
	win.BorderSizePixel = 0
	win.Active = true
	win.Visible = false
	win.Parent = parent
	UIPrimitives.AddCorner(win, 14)
	UIPrimitives.AddStroke(win, Color3.fromRGB(58, 198, 255), 1.6, 0.25)

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -56, 0, 28)
	header.Position = UDim2.fromOffset(14, 10)
	header.BackgroundTransparency = 1
	header.Text = "⋮⋮ HABILIDADES ESPECIALES"
	header.TextColor3 = Color3.fromRGB(96, 220, 255)
	header.Font = Enum.Font.GothamBlack
	header.TextSize = 13
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Parent = win
	UIPrimitives.MakeDraggable(win, header, "AbilitiesWindow")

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

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, -28, 0, 28)
	sub.Position = UDim2.fromOffset(14, 36)
	sub.BackgroundTransparency = 1
	sub.Text = "Equipá una habilidad en tu barra [1-5], seleccionala con el número y mantené Click Izquierdo para cargarla."
	sub.TextColor3 = Color3.fromRGB(164, 182, 212)
	sub.Font = Enum.Font.GothamMedium
	sub.TextSize = 10
	sub.TextWrapped = true
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.Parent = win

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -20, 1, -78)
	scroll.Position = UDim2.fromOffset(10, 68)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.Parent = win

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.Padding = UDim.new(0, 8)
	layout.Parent = scroll

	local cards: { AbilityCardVisual } = {}
	for _, ability in ipairs(AbilitiesData.List) do
		local card = Instance.new("Frame")
		card.Name = "Ability_" .. ability.Id
		card.Size = UDim2.new(1, -8, 0, 96)
		card.BackgroundColor3 = Color3.fromRGB(20, 27, 42)
		card.BorderSizePixel = 0
		card.Parent = scroll
		UIPrimitives.AddCorner(card, 10)
		local stroke = UIPrimitives.AddStroke(card, ability.PrimaryColor, 1.4, 0.45)

		local bar = Instance.new("Frame")
		bar.Size = UDim2.new(0, 5, 1, -12)
		bar.Position = UDim2.fromOffset(6, 6)
		bar.BackgroundColor3 = ability.PrimaryColor
		bar.BorderSizePixel = 0
		bar.Parent = card
		UIPrimitives.AddCorner(bar, 3)

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, -126, 0, 20)
		title.Position = UDim2.fromOffset(18, 6)
		title.BackgroundTransparency = 1
		title.Text = string.upper(ability.Name)
		title.TextColor3 = ability.PrimaryColor
		title.Font = Enum.Font.GothamBlack
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Parent = card

		local slotBadge = Instance.new("TextLabel")
		slotBadge.Size = UDim2.new(1, -126, 0, 14)
		slotBadge.Position = UDim2.fromOffset(18, 25)
		slotBadge.BackgroundTransparency = 1
		slotBadge.Text = ability.Tag .. string.format(" • CD %.1fs • Daño x%.1f–x%.1f", ability.Cooldown, ability.MinDamageMult, ability.MaxDamageMult)
		slotBadge.TextColor3 = Color3.fromRGB(165, 215, 255)
		slotBadge.Font = Enum.Font.GothamBold
		slotBadge.TextSize = 10
		slotBadge.TextXAlignment = Enum.TextXAlignment.Left
		slotBadge.Parent = card

		local desc = Instance.new("TextLabel")
		desc.Size = UDim2.new(1, -126, 0, 44)
		desc.Position = UDim2.fromOffset(18, 43)
		desc.BackgroundTransparency = 1
		desc.Text = ability.Description
		desc.TextColor3 = Color3.fromRGB(192, 206, 228)
		desc.Font = Enum.Font.GothamMedium
		desc.TextSize = 10
		desc.TextWrapped = true
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextYAlignment = Enum.TextYAlignment.Top
		desc.Parent = card

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromOffset(96, 38)
		btn.Position = UDim2.new(1, -104, 0.5, -19)
		btn.BackgroundColor3 = ability.PrimaryColor
		btn.Text = "Equipar"
		btn.TextColor3 = Color3.fromRGB(12, 16, 26)
		btn.Font = Enum.Font.GothamBlack
		btn.TextSize = 11
		btn.Parent = card
		UIPrimitives.AddCorner(btn, 8)

		local capId = ability.Id
		btn.MouseButton1Click:Connect(function()
			local mode = btn:GetAttribute("Mode")
			if mode == "Equip" then
				onEquip(capId)
			elseif mode == "Unequip" then
				onUnequip(capId)
			end
		end)

		table.insert(cards, {
			ability = ability,
			frame = card,
			stroke = stroke,
			actionBtn = btn,
			slotBadge = slotBadge,
		})
	end

	return setmetatable({
		_frame = win,
		_cards = cards,
	}, AbilitiesWindow)
end

function AbilitiesWindow:SetVisible(visible: boolean)
	self._frame.Visible = visible
end

function AbilitiesWindow:Refresh(player: Player)
	local poder = (player:GetAttribute("Poder") :: number?) or 0
	for _, entry in ipairs(self._cards) do
		local ab = entry.ability
		local unlocked = poder >= ab.MinPower
		local eqSlot = findEquippedSlot(player, ab.Id)

		if not unlocked then
			entry.stroke.Transparency = 0.75
			entry.actionBtn.BackgroundColor3 = Color3.fromRGB(34, 40, 56)
			entry.actionBtn.TextColor3 = Color3.fromRGB(145, 155, 178)
			entry.actionBtn.Text = "Poder " .. MathUtils.FormatNumber(ab.MinPower)
			entry.actionBtn:SetAttribute("Mode", "Locked")
		elseif eqSlot then
			entry.stroke.Transparency = 0
			entry.stroke.Thickness = 2.2
			entry.actionBtn.BackgroundColor3 = Color3.fromRGB(56, 214, 134)
			entry.actionBtn.TextColor3 = Color3.fromRGB(12, 20, 16)
			entry.actionBtn.Text = string.format("Slot [%d] • Quitar", eqSlot)
			entry.actionBtn:SetAttribute("Mode", "Unequip")
		else
			entry.stroke.Transparency = 0.45
			entry.stroke.Thickness = 1.4
			entry.actionBtn.BackgroundColor3 = ab.PrimaryColor
			entry.actionBtn.TextColor3 = Color3.fromRGB(12, 18, 28)
			entry.actionBtn.Text = "Equipar"
			entry.actionBtn:SetAttribute("Mode", "Equip")
		end
	end
end

return AbilitiesWindow
