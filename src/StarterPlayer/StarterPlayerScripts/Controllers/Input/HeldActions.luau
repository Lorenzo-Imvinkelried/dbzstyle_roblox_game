--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/Input/HeldActions.luau
-- Maneja acciones mantenidas del cliente (Guardia [Q], Flexiones [R], Cargar Ki [C])
-- y sus loops de ticks limpiados con Janitor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local HeldActions = {}

local _holdingGuard = false
local _holdingPushup = false
local _holdingKiCharge = false

local function getLocalPowerScale(): number
	local poder = (LocalPlayer:GetAttribute("Poder") :: number?) or 10
	return MathUtils.ComputePowerScale(poder)
end

local function startLoop(
	janitor: Janitor.JanitorObject,
	trainActionEvent: RemoteEvent,
	loopKey: string,
	tickInterval: number,
	tickAction: string,
	isStillHolding: () -> boolean
)
	janitor:Add(task.spawn(function()
		while isStillHolding() do
			task.wait(tickInterval)
			if isStillHolding() then
				trainActionEvent:FireServer(tickAction)
			end
		end
	end), loopKey)
end

function HeldActions.StopAll(
	controllers: Types.ControllerRegistry,
	janitor: Janitor.JanitorObject,
	trainActionEvent: RemoteEvent,
	except: string?
)
	local char = LocalPlayer.Character
	local anim = controllers.AnimationController
	local vfx = controllers.VFXController

	if _holdingGuard and except ~= "Guard" then
		_holdingGuard = false
		janitor:Remove("GuardLoop")
		trainActionEvent:FireServer("GuardStop")
		anim:Stop(char, "Guard")
		if char then
			vfx:SetGuardShield(char, false)
		end
	end

	if _holdingPushup and except ~= "Pushup" then
		_holdingPushup = false
		janitor:Remove("PushupLoop")
		trainActionEvent:FireServer("PushupStop")
		anim:Stop(char, "Pushup")
	end

	if _holdingKiCharge and except ~= "KiCharge" then
		_holdingKiCharge = false
		janitor:Remove("KiChargeLoop")
		trainActionEvent:FireServer("KiChargeStop")
		anim:Stop(char, "KiCharge")
		if char then
			vfx:SetKiChargeAura(char, false, nil)
		end
	end
end

function HeldActions.ResetOnRespawn(janitor: Janitor.JanitorObject)
	_holdingGuard = false
	_holdingPushup = false
	_holdingKiCharge = false
	janitor:Remove("GuardLoop")
	janitor:Remove("PushupLoop")
	janitor:Remove("KiChargeLoop")
end

function HeldActions.StartGuard(
	controllers: Types.ControllerRegistry,
	janitor: Janitor.JanitorObject,
	trainActionEvent: RemoteEvent,
	char: Model
)
	if _holdingGuard then
		return
	end
	HeldActions.StopAll(controllers, janitor, trainActionEvent, "Guard")
	_holdingGuard = true
	trainActionEvent:FireServer("GuardStart")
	controllers.AnimationController:Play(char, "Guard")
	controllers.VFXController:SetGuardShield(char, true)
	startLoop(janitor, trainActionEvent, "GuardLoop", GameConfig.Cooldowns.DefenseTick, "GuardTick", function()
		return _holdingGuard
	end)
end

function HeldActions.StartPushup(
	controllers: Types.ControllerRegistry,
	janitor: Janitor.JanitorObject,
	trainActionEvent: RemoteEvent,
	char: Model
)
	if _holdingPushup then
		return
	end
	HeldActions.StopAll(controllers, janitor, trainActionEvent, "Pushup")
	_holdingPushup = true
	trainActionEvent:FireServer("PushupStart")
	controllers.AnimationController:Play(char, "Pushup")
	startLoop(janitor, trainActionEvent, "PushupLoop", GameConfig.Cooldowns.VitalityTick, "PushupTick", function()
		return _holdingPushup
	end)
end

function HeldActions.StartKiCharge(
	controllers: Types.ControllerRegistry,
	janitor: Janitor.JanitorObject,
	trainActionEvent: RemoteEvent,
	char: Model
)
	if _holdingKiCharge then
		return
	end
	HeldActions.StopAll(controllers, janitor, trainActionEvent, "KiCharge")
	_holdingKiCharge = true
	trainActionEvent:FireServer("KiChargeStart")
	controllers.AnimationController:Play(char, "KiCharge")
	local activeFormId = LocalPlayer:GetAttribute("FormaActiva")
	controllers.VFXController:SetKiChargeAura(
		char,
		true,
		if typeof(activeFormId) == "string" then activeFormId else nil,
		getLocalPowerScale()
	)
	startLoop(janitor, trainActionEvent, "KiChargeLoop", GameConfig.Cooldowns.KiChargeTick, "KiChargeTick", function()
		return _holdingKiCharge
	end)
end

function HeldActions.IsHolding(kind: "Guard" | "Pushup" | "KiCharge"): boolean
	if kind == "Guard" then
		return _holdingGuard
	elseif kind == "Pushup" then
		return _holdingPushup
	end
	return _holdingKiCharge
end

return HeldActions
