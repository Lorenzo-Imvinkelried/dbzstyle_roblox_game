--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/UIController.luau
-- Orquestador del HUD DBZ ordenado: PowerCard, MenuDock, ventanas desplegables exclusivas
-- (Stats [J], Formas [K], Habilidades [G], Controles [H]) y barra numerica de Habilidades [1-5].

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local AbilitiesData = require(Shared:WaitForChild("Config"):WaitForChild("AbilitiesData"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local UIFolder = script.Parent:WaitForChild("UI")
local PowerCard = require(UIFolder:WaitForChild("PowerCard"))
local MenuDock = require(UIFolder:WaitForChild("MenuDock"))
local StatsPanel = require(UIFolder:WaitForChild("StatsPanel"))
local FormsWindow = require(UIFolder:WaitForChild("FormsWindow"))
local AbilitiesWindow = require(UIFolder:WaitForChild("AbilitiesWindow"))
local ControlsWindow = require(UIFolder:WaitForChild("ControlsWindow"))
local AbilityHotbar = require(UIFolder:WaitForChild("AbilityHotbar"))

local UIController = {}

local _controllers: Types.ControllerRegistry
local _janitor = Janitor.new()

local _powerCard: PowerCard.PowerCardObject
local _menuDock: MenuDock.MenuDockObject
local _statsPanel: StatsPanel.StatsPanelObject
local _formsWindow: FormsWindow.FormsWindowObject
local _abilitiesWindow: AbilitiesWindow.AbilitiesWindowObject
local _controlsWindow: ControlsWindow.ControlsWindowObject
local _hotbar: AbilityHotbar.AbilityHotbarObject

local _openMenu: MenuDock.MenuId? = nil

function UIController:_setOpenMenu(menuId: MenuDock.MenuId?)
	local prev = _openMenu
	if _openMenu == menuId then
		_openMenu = nil
	else
		_openMenu = menuId
	end
	if prev ~= _openMenu and _controllers and _controllers.SoundController then
		_controllers.SoundController:PlayUI("UiClick", if _openMenu then 1.08 else 0.90)
	end
	_menuDock:SetActive(_openMenu)
	_statsPanel:SetVisible(_openMenu == "Stats")
	_formsWindow:SetVisible(_openMenu == "Forms")
	_abilitiesWindow:SetVisible(_openMenu == "Abilities")
	_controlsWindow:SetVisible(_openMenu == "Controls")
end

function UIController:_refreshAll()
	_powerCard:UpdateHeader(LocalPlayer)
	_menuDock:UpdateFormColor(LocalPlayer)
	_statsPanel:Refresh(LocalPlayer)
	_formsWindow:Refresh(LocalPlayer)
	_abilitiesWindow:Refresh(LocalPlayer)
end

function UIController:Init(controllers: Types.ControllerRegistry)
	_controllers = controllers

	-- Oculta la mochila nativa vacia de Roblox para que nuestra barra [1-5] quede limpia
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)

	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local old = playerGui:FindFirstChild("DBZ_TrainingHUD")
	if old then
		old:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "DBZ_TrainingHUD"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui
	_janitor:Add(screenGui)

	local function closeAll()
		self:_setOpenMenu(nil)
	end

	_powerCard = PowerCard.new(screenGui)
	_menuDock = MenuDock.new(screenGui, function(menuId)
		self:_setOpenMenu(menuId)
	end)
	_statsPanel = StatsPanel.new(screenGui, closeAll)
	_formsWindow = FormsWindow.new(
		screenGui,
		function(formId: string)
			_controllers.SoundController:PlayUI("UiClick", 1.14)
			_controllers.InputController:SelectForm(formId)
		end,
		function()
			_controllers.InputController:ToggleSuper()
		end,
		closeAll
	)
	_abilitiesWindow = AbilitiesWindow.new(
		screenGui,
		function(abilityId: string)
			_controllers.SoundController:PlayUI("UiClick", 1.14)
			_controllers.InputController:EquipAbility(abilityId)
		end,
		function(abilityId: string)
			_controllers.SoundController:PlayUI("UiClick", 0.88)
			_controllers.InputController:UnequipAbility(abilityId)
		end,
		closeAll
	)
	_controlsWindow = ControlsWindow.new(screenGui, closeAll)
	_hotbar = AbilityHotbar.new(screenGui, function(slotIdx: number)
		_controllers.InputController:ToggleAbilitySlot(slotIdx)
	end)
end

function UIController:Start()
	for _, statKey in ipairs(GameConfig.StatsOrder) do
		_janitor:Add(LocalPlayer:GetAttributeChangedSignal(statKey):Connect(function()
			self:_refreshAll()
			_statsPanel:Pulse(statKey)
			_menuDock:FlashStatsButton()
		end))
	end

	local watchedAttrs = { "Poder", "PoderEfectivo", "Rango", "SuperActivo", "FormaEquipada", "FormaActiva", "EnZonaGravedad", "SelectedAbilitySlot" }
	for i = 1, AbilitiesData.MaxSlots do
		table.insert(watchedAttrs, "AbilitySlot_" .. tostring(i))
	end
	for _, attr in ipairs(watchedAttrs) do
		_janitor:Add(LocalPlayer:GetAttributeChangedSignal(attr):Connect(function()
			self:_refreshAll()
		end))
	end

	_janitor:Add(UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
		if gp then
			return
		end
		if input.KeyCode == Enum.KeyCode.J then
			self:_setOpenMenu("Stats")
		elseif input.KeyCode == Enum.KeyCode.K then
			self:_setOpenMenu("Forms")
		elseif input.KeyCode == Enum.KeyCode.G then
			self:_setOpenMenu("Abilities")
		elseif input.KeyCode == Enum.KeyCode.H then
			self:_setOpenMenu("Controls")
		end
	end))

	self:_refreshAll()

	_janitor:Add(RunService.RenderStepped:Connect(function()
		_powerCard:UpdateBars(LocalPlayer)
		_hotbar:Update(LocalPlayer)
	end))
end

return UIController
