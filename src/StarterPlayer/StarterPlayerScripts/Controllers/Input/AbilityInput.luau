--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/Input/AbilityInput.luau
-- Gestiona la seleccion de slots numericos [1-5] y el ciclo local de carga/disparo
-- de Habilidades (Kamehameha con camara libre 360° y VFX de carga).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local AbilitiesData = require(Shared:WaitForChild("Config"):WaitForChild("AbilitiesData"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local AbilityAimCamera = require(script.Parent:WaitForChild("AbilityAimCamera"))

local AbilityInput = {}

local _chargingAbilityId: string? = nil
local _chargeStartedAt = 0

function AbilityInput.IsCharging(): boolean
	return _chargingAbilityId ~= nil
end

function AbilityInput.GetSelectedAbility(): Types.AbilityDef?
	local slot = (LocalPlayer:GetAttribute("SelectedAbilitySlot") :: number?) or 0
	if slot < 1 or slot > AbilitiesData.MaxSlots then
		return nil
	end
	local id = LocalPlayer:GetAttribute("AbilitySlot_" .. tostring(slot))
	return if typeof(id) == "string" and id ~= "" then AbilitiesData.Get(id) else nil
end

function AbilityInput.CancelCharge(controllers: Types.ControllerRegistry, trainActionEvent: RemoteEvent)
	if not _chargingAbilityId then
		return
	end
	_chargingAbilityId = nil
	AbilityAimCamera.End()
	local char = LocalPlayer.Character
	if char then
		controllers.AnimationController:Stop(char, "KameCharge")
		controllers.VFXController:StopKameCharge(char)
		controllers.SoundController:SetLoop(char, "KameCharge", nil)
	end
	trainActionEvent:FireServer("AbilityChargeCancel")
end

function AbilityInput.StartCharge(
	controllers: Types.ControllerRegistry,
	trainActionEvent: RemoteEvent,
	stopHeldActions: () -> (),
	ability: Types.AbilityDef,
	char: Model,
	hrp: BasePart
)
	if _chargingAbilityId then
		return
	end
	local now = os.clock()
	local cdEnd = (LocalPlayer:GetAttribute("CD_Ability_" .. ability.Id) :: number?) or 0
	if now < cdEnd then
		return
	end

	local kiCur = (LocalPlayer:GetAttribute("KiActual") :: number?) or 0
	local kiMax = (LocalPlayer:GetAttribute("KiMax") :: number?) or GameConfig.Scaling.BaseMaxKi
	local minCost = math.max(ability.MinKiFlat, kiMax * ability.MinKiCostPct)
	if kiCur < minCost then
		trainActionEvent:FireServer("AbilityChargeStart", { abilityId = ability.Id })
		return
	end

	stopHeldActions()
	_chargingAbilityId = ability.Id
	_chargeStartedAt = now

	local effPower = (LocalPlayer:GetAttribute("PoderEfectivo") :: number?)
		or ((LocalPlayer:GetAttribute("Poder") :: number?) or 10)
	local pScale = MathUtils.ComputePowerScale(effPower)

	AbilityAimCamera.Begin(
		controllers.AnimationController,
		controllers.SoundController,
		char,
		hrp,
		ability.MaxChargeTime,
		ability.PrimaryColor
	)
	controllers.AnimationController:Play(char, "KameCharge", 1.0)
	controllers.VFXController:StartKameCharge(char, ability.PrimaryColor, ability.CoreColor, ability.MaxChargeTime, pScale)
	controllers.SoundController:SetLoop(char, "KameCharge", "KameChargeLoop", 0.85, 0.72)
	trainActionEvent:FireServer("AbilityChargeStart", { abilityId = ability.Id })

	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			if _chargingAbilityId == ability.Id then
				_chargingAbilityId = nil
				AbilityAimCamera.End()
				controllers.VFXController:StopKameCharge(char)
				controllers.SoundController:SetLoop(char, "KameCharge", nil)
			end
		end)
	end
end

function AbilityInput.ReleaseCharge(
	controllers: Types.ControllerRegistry,
	trainActionEvent: RemoteEvent,
	char: Model?,
	hrp: BasePart?
)
	local abId = _chargingAbilityId
	if not abId then
		return
	end
	_chargingAbilityId = nil

	local ability = AbilitiesData.Get(abId)
	if not ability or not char or not hrp then
		AbilityAimCamera.End()
		trainActionEvent:FireServer("AbilityChargeCancel")
		return
	end

	local elapsed = os.clock() - _chargeStartedAt
	local chargeRatio = math.clamp(
		(elapsed - ability.MinChargeTime) / math.max(ability.MaxChargeTime - ability.MinChargeTime, 0.1),
		0,
		1
	)
	local aimDir = AbilityAimCamera.GetAimDirection(hrp)

	LocalPlayer:SetAttribute("CD_Ability_" .. ability.Id, os.clock() + ability.Cooldown)
	controllers.VFXController:StopKameCharge(char)
	controllers.SoundController:SetLoop(char, "KameCharge", nil)
	controllers.AnimationController:Play(char, "KameFire", 1.0)
	controllers.VFXController:AddCameraShake(0.45 + chargeRatio * 1.05)
	AbilityAimCamera.OnFireRecoil(chargeRatio)

	trainActionEvent:FireServer("AbilityChargeRelease", {
		abilityId = ability.Id,
		dir = aimDir,
	})
end

function AbilityInput.ToggleSlot(controllers: Types.ControllerRegistry, trainActionEvent: RemoteEvent, slotIndex: number)
	if slotIndex < 1 or slotIndex > AbilitiesData.MaxSlots then
		return
	end
	AbilityInput.CancelCharge(controllers, trainActionEvent)
	local eqId = LocalPlayer:GetAttribute("AbilitySlot_" .. tostring(slotIndex))
	if typeof(eqId) ~= "string" or eqId == "" then
		LocalPlayer:SetAttribute("SelectedAbilitySlot", 0)
		return
	end
	local cur = (LocalPlayer:GetAttribute("SelectedAbilitySlot") :: number?) or 0
	local nextSlot = if cur == slotIndex then 0 else slotIndex
	LocalPlayer:SetAttribute("SelectedAbilitySlot", nextSlot)
	controllers.SoundController:PlayUI("UiClick", if nextSlot > 0 then 1.12 else 0.88)
end

function AbilityInput.Unequip(controllers: Types.ControllerRegistry, trainActionEvent: RemoteEvent, abilityId: string)
	local sel = AbilityInput.GetSelectedAbility()
	if sel and sel.Id == abilityId then
		AbilityInput.CancelCharge(controllers, trainActionEvent)
		LocalPlayer:SetAttribute("SelectedAbilitySlot", 0)
	end
	trainActionEvent:FireServer("UnequipAbility", { abilityId = abilityId })
end

function AbilityInput.ToggleCameraMode(controllers: Types.ControllerRegistry)
	local isFree = AbilityAimCamera.ToggleFreeCursor()
	controllers.SoundController:PlayUI("UiClick", if isFree then 1.18 else 0.94)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		controllers.VFXController:SpawnFloatingText(
			hrp.Position + Vector3.new(0, 2.5, 0),
			if isFree then "Kame: CURSOR LIBRE [V]" else "Kame: CÁMARA LOCK [V]",
			if isFree then Color3.fromRGB(110, 245, 195) else Color3.fromRGB(78, 212, 255),
			false
		)
	end
end

function AbilityInput.ResetOnRespawn()
	_chargingAbilityId = nil
	AbilityAimCamera.End()
end

return AbilityInput
