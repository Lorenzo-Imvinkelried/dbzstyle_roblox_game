--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/UI/FormsWindow.luau
-- Ventana "Formas" [K] con ScrollingFrame, filtros por Tier (1..10), filtro Desbloqueadas
-- y boton rapido "Equipar Mejor" para navegar comodamente las 100 transformaciones.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FormsData = require(Shared:WaitForChild("Config"):WaitForChild("FormsData"))
local UIPrimitives = require(script.Parent:WaitForChild("UIPrimitives"))
local FormCardBuilder = require(script.Parent:WaitForChild("FormCardBuilder"))

local FormsWindow = {}
FormsWindow.__index = FormsWindow

type FilterKey = "All" | "Unlocked" | number

type TabVisual = {
	key: FilterKey,
	btn: TextButton,
	stroke: UIStroke,
}

export type FormsWindowObject = typeof(setmetatable({} :: {
	_frame: Frame,
	_scroll: ScrollingFrame,
	_countLabel: TextLabel,
	_cards: { FormCardBuilder.FormCardVisual },
	_tabs: { TabVisual },
	_activeFilter: FilterKey,
	_lastPoder: number,
}, FormsWindow))

function FormsWindow.new(
	parent: ScreenGui,
	onEquip: (string) -> (),
	onToggleTransform: () -> (),
	onClose: () -> ()
): FormsWindowObject
	local win = Instance.new("Frame")
	win.Name = "FormsWindow"
	win.Size = UDim2.fromOffset(442, 458)
	win.Position = UDim2.fromOffset(164, 152)
	win.BackgroundColor3 = Color3.fromRGB(13, 17, 27)
	win.BackgroundTransparency = 0.08
	win.BorderSizePixel = 0
	win.Active = true
	win.Visible = false
	win.Parent = parent
	UIPrimitives.AddCorner(win, 14)
	UIPrimitives.AddStroke(win, Color3.fromRGB(255, 206, 64), 1.6, 0.25)

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -172, 0, 28)
	header.Position = UDim2.fromOffset(14, 10)
	header.BackgroundTransparency = 1
	header.Text = "⋮⋮ FORMAS (100 FASES)"
	header.TextColor3 = Color3.fromRGB(255, 224, 96)
	header.Font = Enum.Font.GothamBlack
	header.TextSize = 13
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Parent = win
	UIPrimitives.MakeDraggable(win, header, "FormsWindow")

	local bestBtn = Instance.new("TextButton")
	bestBtn.Size = UDim2.fromOffset(106, 26)
	bestBtn.Position = UDim2.new(1, -148, 0, 10)
	bestBtn.BackgroundColor3 = Color3.fromRGB(255, 196, 46)
	bestBtn.Text = "★ Mejor Forma"
	bestBtn.TextColor3 = Color3.fromRGB(16, 18, 28)
	bestBtn.Font = Enum.Font.GothamBlack
	bestBtn.TextSize = 11
	bestBtn.Parent = win
	UIPrimitives.AddCorner(bestBtn, 7)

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

	local countLabel = Instance.new("TextLabel")
	countLabel.Size = UDim2.new(1, -28, 0, 16)
	countLabel.Position = UDim2.fromOffset(14, 38)
	countLabel.BackgroundTransparency = 1
	countLabel.Text = "Desbloqueadas: 1 / 100 • Equipá y activá con [T]"
	countLabel.TextColor3 = Color3.fromRGB(156, 174, 204)
	countLabel.Font = Enum.Font.GothamMedium
	countLabel.TextSize = 11
	countLabel.TextXAlignment = Enum.TextXAlignment.Left
	countLabel.Parent = win

	-- Barra horizontal de filtros (Todas, Desbl., T1..T10)
	local tabScroll = Instance.new("ScrollingFrame")
	tabScroll.Name = "TierTabs"
	tabScroll.Size = UDim2.new(1, -24, 0, 32)
	tabScroll.Position = UDim2.fromOffset(12, 58)
	tabScroll.BackgroundTransparency = 1
	tabScroll.BorderSizePixel = 0
	tabScroll.ScrollBarThickness = 3
	tabScroll.ScrollingDirection = Enum.ScrollingDirection.X
	tabScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	tabScroll.CanvasSize = UDim2.fromOffset(0, 0)
	tabScroll.Parent = win

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = tabScroll

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "FormsScroll"
	scroll.Size = UDim2.new(1, -20, 1, -106)
	scroll.Position = UDim2.fromOffset(10, 96)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Color3.fromRGB(110, 134, 175)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.Parent = win

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Vertical
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 6)
	listLayout.Parent = scroll

	local cards: { FormCardBuilder.FormCardVisual } = {}
	for _, form in ipairs(FormsData.List) do
		table.insert(cards, FormCardBuilder.CreateCard(scroll, form, onEquip, onToggleTransform))
	end

	local self = setmetatable({
		_frame = win,
		_scroll = scroll,
		_countLabel = countLabel,
		_cards = cards,
		_tabs = {} :: { TabVisual },
		_activeFilter = "All" :: FilterKey,
		_lastPoder = 0,
	}, FormsWindow)

	local filterDefs: { { key: FilterKey, label: string, width: number } } = {
		{ key = "All", label = "Todas", width = 54 },
		{ key = "Unlocked", label = "Desbl.", width = 54 },
	}
	for _, tierMeta in ipairs(FormsData.Tiers) do
		table.insert(filterDefs, {
			key = tierMeta.Tier,
			label = "T" .. tostring(tierMeta.Tier),
			width = 36,
		})
	end

	for _, fdef in ipairs(filterDefs) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromOffset(fdef.width, 24)
		btn.BackgroundColor3 = Color3.fromRGB(24, 30, 48)
		btn.Text = fdef.label
		btn.TextColor3 = Color3.fromRGB(190, 204, 228)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.Parent = tabScroll
		UIPrimitives.AddCorner(btn, 6)
		local st = UIPrimitives.AddStroke(btn, Color3.fromRGB(70, 92, 130), 1.1, 0.5)

		local key = fdef.key
		btn.MouseButton1Click:Connect(function()
			self:SetFilter(key)
		end)
		table.insert(self._tabs, { key = key, btn = btn, stroke = st })
	end

	bestBtn.MouseButton1Click:Connect(function()
		local poder = (LocalPlayer:GetAttribute("Poder") :: number?) or 0
		local best = FormsData.GetBestUnlocked(poder)
		onEquip(best.Id)
	end)

	self:SetFilter("All")
	return self
end

function FormsWindow:_applyFilterVisibility()
	for _, tab in ipairs(self._tabs) do
		local active = (tab.key == self._activeFilter)
		tab.btn.BackgroundColor3 = if active then Color3.fromRGB(255, 202, 56) else Color3.fromRGB(24, 30, 48)
		tab.btn.TextColor3 = if active then Color3.fromRGB(14, 18, 28) else Color3.fromRGB(190, 204, 228)
		tab.stroke.Transparency = if active then 0 else 0.55
	end

	for _, entry in ipairs(self._cards) do
		if self._activeFilter == "All" then
			entry.frame.Visible = true
		elseif self._activeFilter == "Unlocked" then
			entry.frame.Visible = (self._lastPoder >= entry.form.MinPower)
		else
			entry.frame.Visible = (entry.form.Tier == self._activeFilter)
		end
	end
end

function FormsWindow:SetFilter(filterKey: FilterKey)
	self._activeFilter = filterKey
	self._scroll.CanvasPosition = Vector2.zero
	self:_applyFilterVisibility()
end

function FormsWindow:SetVisible(visible: boolean)
	self._frame.Visible = visible
end

function FormsWindow:Refresh(player: Player)
	local poder = (player:GetAttribute("Poder") :: number?) or 0
	local equippedId = (player:GetAttribute("FormaEquipada") :: string?) or FormsData.DefaultFormId
	local activeId = (player:GetAttribute("FormaActiva") :: string?) or ""
	self._lastPoder = poder

	local unlockedCount = 0
	for _, entry in ipairs(self._cards) do
		if FormCardBuilder.RefreshCard(entry, poder, equippedId, activeId) then
			unlockedCount += 1
		end
	end

	self._countLabel.Text = string.format("Desbloqueadas: %d / %d • Equipá y activá con [T]", unlockedCount, #self._cards)
	if self._activeFilter == "Unlocked" then
		self:_applyFilterVisibility()
	end
end

return FormsWindow
