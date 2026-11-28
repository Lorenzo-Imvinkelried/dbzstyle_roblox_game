--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/UI/FormCardBuilder.luau
-- Construye y actualiza cada tarjeta individual dentro de la ventana de 100 Formas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local UIPrimitives = require(script.Parent:WaitForChild("UIPrimitives"))

local FormCardBuilder = {}

export type FormCardVisual = {
	form: Types.FormDef,
	frame: Frame,
	stroke: UIStroke,
	actionBtn: TextButton,
}

function FormCardBuilder.CreateCard(
	parent: Instance,
	form: Types.FormDef,
	onEquip: (string) -> (),
	onToggleTransform: () -> ()
): FormCardVisual
	local card = Instance.new("Frame")
	card.Name = string.format("Form_%03d_%s", form.Index, form.Id)
	card.LayoutOrder = form.Index
	card.Size = UDim2.new(1, -8, 0, 68)
	card.BackgroundColor3 = Color3.fromRGB(21, 27, 42)
	card.BorderSizePixel = 0
	card.Parent = parent
	UIPrimitives.AddCorner(card, 10)
	local stroke = UIPrimitives.AddStroke(card, form.PrimaryColor, 1.3, 0.55)

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 5, 1, -12)
	bar.Position = UDim2.fromOffset(6, 6)
	bar.BackgroundColor3 = form.PrimaryColor
	bar.BorderSizePixel = 0
	bar.Parent = card
	UIPrimitives.AddCorner(bar, 3)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -124, 0, 20)
	title.Position = UDim2.fromOffset(18, 5)
	title.BackgroundTransparency = 1
	title.Text = string.format("#%d  %s", form.Index, string.upper(form.Name))
	title.TextColor3 = MathUtils.LiftTextColor(form.PrimaryColor, 0.78)
	title.TextStrokeTransparency = 0.35
	title.TextStrokeColor3 = Color3.fromRGB(8, 10, 16)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 13
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = card

	local desc = Instance.new("TextLabel")
	desc.Size = UDim2.new(1, -124, 0, 14)
	desc.Position = UDim2.fromOffset(18, 25)
	desc.BackgroundTransparency = 1
	desc.Text = form.Description
	desc.TextColor3 = Color3.fromRGB(184, 198, 222)
	desc.Font = Enum.Font.GothamMedium
	desc.TextSize = 10
	desc.TextTruncate = Enum.TextTruncate.AtEnd
	desc.TextXAlignment = Enum.TextXAlignment.Left
	desc.Parent = card

	local statsLine = Instance.new("TextLabel")
	statsLine.Size = UDim2.new(1, -124, 0, 16)
	statsLine.Position = UDim2.fromOffset(18, 45)
	statsLine.BackgroundTransparency = 1
	statsLine.Text = string.format(
		"%s Todo • %s Train • +%d Vel • -%.1f%%/s Ki",
		MathUtils.FormatMult(form.DamageMult),
		MathUtils.FormatMult(form.StatMult),
		form.SpeedBonus,
		form.KiDrainPct * 100
	)
	statsLine.TextColor3 = Color3.fromRGB(148, 174, 210)
	statsLine.Font = Enum.Font.GothamBold
	statsLine.TextSize = 10
	statsLine.TextTruncate = Enum.TextTruncate.AtEnd
	statsLine.TextXAlignment = Enum.TextXAlignment.Left
	statsLine.Parent = card

	local actionBtn = Instance.new("TextButton")
	actionBtn.Size = UDim2.fromOffset(96, 34)
	actionBtn.Position = UDim2.new(1, -104, 0.5, -17)
	actionBtn.BackgroundColor3 = form.PrimaryColor
	actionBtn.Text = "Equipar"
	actionBtn.TextColor3 = Color3.fromRGB(14, 18, 28)
	actionBtn.Font = Enum.Font.GothamBlack
	actionBtn.TextSize = 11
	actionBtn.Parent = card
	UIPrimitives.AddCorner(actionBtn, 8)

	actionBtn.MouseButton1Click:Connect(function()
		local mode = actionBtn:GetAttribute("Mode")
		if mode == "Toggle" then
			onToggleTransform()
		elseif mode == "Equip" then
			onEquip(form.Id)
		end
	end)

	return {
		form = form,
		frame = card,
		stroke = stroke,
		actionBtn = actionBtn,
	}
end

function FormCardBuilder.RefreshCard(entry: FormCardVisual, poder: number, equippedId: string, activeId: string): boolean
	local form = entry.form
	local unlocked = poder >= form.MinPower
	local isEquipped = (equippedId == form.Id)
	local isActive = (activeId == form.Id)

	if not unlocked then
		entry.stroke.Transparency = 0.78
		entry.stroke.Thickness = 1.1
		entry.frame.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
		entry.actionBtn.BackgroundColor3 = Color3.fromRGB(34, 40, 56)
		entry.actionBtn.TextColor3 = Color3.fromRGB(145, 155, 178)
		entry.actionBtn.Text = "Poder " .. MathUtils.FormatNumber(form.MinPower)
		entry.actionBtn:SetAttribute("Mode", "Locked")
	elseif isActive then
		entry.stroke.Transparency = 0
		entry.stroke.Thickness = 2.4
		entry.frame.BackgroundColor3 = Color3.fromRGB(28, 38, 60)
		entry.actionBtn.BackgroundColor3 = Color3.fromRGB(48, 224, 130)
		entry.actionBtn.TextColor3 = Color3.fromRGB(12, 22, 18)
		entry.actionBtn.Text = "ACTIVA (T)"
		entry.actionBtn:SetAttribute("Mode", "Toggle")
	elseif isEquipped then
		entry.stroke.Transparency = 0.1
		entry.stroke.Thickness = 2.0
		entry.frame.BackgroundColor3 = Color3.fromRGB(25, 33, 52)
		entry.actionBtn.BackgroundColor3 = form.PrimaryColor
		entry.actionBtn.TextColor3 = UIPrimitives.ContrastTextColor(form.PrimaryColor)
		entry.actionBtn.Text = "Activar (T)"
		entry.actionBtn:SetAttribute("Mode", "Toggle")
	else
		entry.stroke.Transparency = 0.55
		entry.stroke.Thickness = 1.3
		entry.frame.BackgroundColor3 = Color3.fromRGB(21, 27, 42)
		entry.actionBtn.BackgroundColor3 = Color3.fromRGB(44, 58, 88)
		entry.actionBtn.TextColor3 = Color3.fromRGB(235, 242, 255)
		entry.actionBtn.Text = "Equipar"
		entry.actionBtn:SetAttribute("Mode", "Equip")
	end

	return unlocked
end

return FormCardBuilder
