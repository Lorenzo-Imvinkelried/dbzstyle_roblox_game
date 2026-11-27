--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/UI/MenuDock.luau
-- Barra lateral ordenada de botones de menu: Stats [J], Formas [K] y Controles [H].

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local FormsData = require(Shared:WaitForChild("Config"):WaitForChild("FormsData"))
local UIPrimitives = require(script.Parent:WaitForChild("UIPrimitives"))

local MenuDock = {}
MenuDock.__index = MenuDock

export type MenuId = "Stats" | "Forms" | "Abilities" | "Controls"

type DockButton = {
	id: MenuId,
	button: TextButton,
	stroke: UIStroke,
	accent: Frame,
	baseColor: Color3,
}

export type MenuDockObject = typeof(setmetatable({} :: {
	_buttons: { [MenuId]: DockButton },
	_activeMenu: MenuId?,
}, MenuDock))

function MenuDock.new(parent: ScreenGui, onSelect: (MenuId) -> ()): MenuDockObject
	local dock = Instance.new("Frame")
	dock.Name = "MenuDock"
	dock.Size = UDim2.fromOffset(142, 198)
	dock.Position = UDim2.fromOffset(18, 186)
	dock.BackgroundTransparency = 1
	dock.Parent = parent

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.Padding = UDim.new(0, 8)
	layout.Parent = dock

	local defs: { { id: MenuId, label: string, hotkey: string, color: Color3 } } = {
		{ id = "Stats", label = "STATS", hotkey = "J", color = GameConfig.Stats.Agilidad.Color },
		{ id = "Forms", label = "FORMAS", hotkey = "K", color = GameConfig.Colors.SuperGold },
		{ id = "Abilities", label = "HABILIDADES", hotkey = "G", color = Color3.fromRGB(56, 196, 255) },
		{ id = "Controls", label = "CONTROLES", hotkey = "H", color = Color3.fromRGB(185, 200, 232) },
	}

	local buttons: { [MenuId]: DockButton } = {}
	for _, def in ipairs(defs) do
		local btn = Instance.new("TextButton")
		btn.Name = "Btn_" .. def.id
		btn.Size = UDim2.fromOffset(142, 42)
		btn.BackgroundColor3 = Color3.fromRGB(14, 19, 31)
		btn.BackgroundTransparency = 0.12
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.Parent = dock
		UIPrimitives.AddCorner(btn, 10)
		local stroke = UIPrimitives.AddStroke(btn, def.color, 1.4, 0.45)

		local accent = Instance.new("Frame")
		accent.Size = UDim2.new(0, 4, 1, -12)
		accent.Position = UDim2.fromOffset(6, 6)
		accent.BackgroundColor3 = def.color
		accent.BorderSizePixel = 0
		accent.Parent = btn
		UIPrimitives.AddCorner(accent, 3)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -48, 1, 0)
		lbl.Position = UDim2.fromOffset(16, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = def.label
		lbl.TextColor3 = Color3.fromRGB(238, 244, 255)
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = btn

		local keyTag = Instance.new("TextLabel")
		keyTag.Size = UDim2.fromOffset(24, 22)
		keyTag.Position = UDim2.new(1, -30, 0.5, -11)
		keyTag.BackgroundColor3 = Color3.fromRGB(24, 32, 50)
		keyTag.Text = def.hotkey
		keyTag.TextColor3 = def.color
		keyTag.Font = Enum.Font.GothamBlack
		keyTag.TextSize = 11
		keyTag.Parent = btn
		UIPrimitives.AddCorner(keyTag, 6)

		btn.MouseButton1Click:Connect(function()
			onSelect(def.id)
		end)

		buttons[def.id] = {
			id = def.id,
			button = btn,
			stroke = stroke,
			accent = accent,
			baseColor = def.color,
		}
	end

	return setmetatable({
		_buttons = buttons,
		_activeMenu = nil :: MenuId?,
	}, MenuDock)
end

function MenuDock:SetActive(menuId: MenuId?)
	self._activeMenu = menuId
	for id, entry in pairs(self._buttons) do
		local selected = (id == menuId)
		entry.button.BackgroundColor3 = if selected then Color3.fromRGB(30, 42, 68) else Color3.fromRGB(14, 19, 31)
		entry.stroke.Thickness = if selected then 2.4 else 1.4
		entry.stroke.Transparency = if selected then 0 else 0.45
	end
end

function MenuDock:UpdateFormColor(player: Player)
	local eqId = player:GetAttribute("FormaEquipada")
	local form = FormsData.Get(if typeof(eqId) == "string" then eqId else nil)
	local entry = self._buttons.Forms
	if entry then
		entry.baseColor = form.PrimaryColor
		entry.stroke.Color = form.PrimaryColor
		entry.accent.BackgroundColor3 = form.PrimaryColor
	end
end

function MenuDock:FlashStatsButton()
	local entry = self._buttons.Stats
	if not entry or self._activeMenu == "Stats" then
		return
	end
	entry.stroke.Thickness = 2.6
	entry.stroke.Transparency = 0
	TweenService:Create(entry.stroke, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Thickness = 1.4,
		Transparency = 0.45,
	}):Play()
end

return MenuDock
