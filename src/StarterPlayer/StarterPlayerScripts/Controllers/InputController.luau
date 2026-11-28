--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/InputController.luau
-- Captura teclado/mouse, combos acelerados por Agilidad y delega Habilidades [1-5]
-- a Input/AbilityInput, estados mantenidos a Input/HeldActions y broadcasts a ActionDispatcher.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local FormsData = require(Shared:WaitForChild("Config"):WaitForChild("FormsData"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))

local InputFolder = script.Parent:WaitForChild("Input")
local ActionDispatcher = require(InputFolder:WaitForChild("ActionDispatcher"))
local CursorAim = require(InputFolder:WaitForChild("CursorAim"))
local HeldActions = require(InputFolder:WaitForChild("HeldActions"))
local AbilityInput = require(InputFolder:WaitForChild("AbilityInput"))
local LocalPredictor = require(InputFolder:WaitForChild("LocalPredictor"))

local InputController = {}

local _controllers: Types.ControllerRegistry
local _janitor = Janitor.new()

local _trainActionEvent: RemoteEvent
local _actionBroadcastEvent: RemoteEvent
local _statPopupEvent: RemoteEvent
local _dummyHitEvent: RemoteEvent
local _worldDestructionEvent: RemoteEvent

local _comboStep = 0
local _lastAttackTime = 0
local _lastDashTime = 0
local _lastKiBlastTime = 0
local _lastTransformTime = 0
local _holdingAttack = false

local SLOT_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
}

local function setLocalCooldownAttr(name: string, duration: number)
	LocalPlayer:SetAttribute("CD_" .. name, os.clock() + duration)
	LocalPlayer:SetAttribute("CDDur_" .. name, duration)
end

local function getLocalAgility(): number
	local baseAgi = (LocalPlayer:GetAttribute("Agilidad") :: number?) or GameConfig.InitialStats.Agilidad
	local activeId = LocalPlayer:GetAttribute("FormaActiva")
	if typeof(activeId) == "string" and activeId ~= "" then
		local form = FormsData.ById[activeId]
		if form then
			return math.floor(baseAgi * form.DamageMult + 0.5)
		end
	end
	return baseAgi
end

local function getLivingCharacter(): (Model?, BasePart?, Humanoid?)
	local char = LocalPlayer.Character
	if not char then
		return nil, nil, nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		return nil, nil, nil
	end
	return char, hrp, hum
end

function InputController:_performAttack()
	if AbilityInput.IsCharging() then
		return
	end
	local agi = getLocalAgility()
	local attackCD = MathUtils.ComputeAttackCooldown(agi)
	local now = os.clock()
	if now - _lastAttackTime < attackCD then
		return
	end
	local char, hrp = getLivingCharacter()
	if not char or not hrp then
		return
	end

	HeldActions.StopAll(_controllers, _janitor, _trainActionEvent, nil)

	if now - _lastAttackTime > GameConfig.Combat.ComboResetWindow then
		_comboStep = 1
	else
		_comboStep = (_comboStep % GameConfig.Combat.MaxComboHits) + 1
	end
	_lastAttackTime = now
	setLocalCooldownAttr("Attack", attackCD)

	local shootDir, flatAim = CursorAim.GetDirections(hrp)
	local cam = workspace.CurrentCamera
	local camPitchY = if cam then cam.CFrame.LookVector.Y else 0
	local isGroundSlam = (shootDir.Y <= GameConfig.Combat.GroundSlamPitchY)
		or (camPitchY <= GameConfig.Combat.GroundSlamPitchY - 0.12)

	hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flatAim)

	local animSpeed = MathUtils.ComputeAttackSpeedMult(agi)
	local swingPitch = math.clamp(0.92 + (_comboStep - 1) * 0.08 + (animSpeed - 1) * 0.14, 0.85, 1.45)
	_controllers.SoundController:PlayOnCharacter("PunchSwing", char, 0.9, swingPitch)
	local predictedSlamCrater = false
	if isGroundSlam then
		predictedSlamCrater = LocalPredictor.PredictGroundSlam(_controllers, hrp, flatAim)
		_controllers.AnimationController:Play(char, "PunchDown", animSpeed)
		_controllers.VFXController:AddCameraShake(GameConfig.CameraShake.ComboFinisher)
	else
		_controllers.AnimationController:Play(char, "Punch" .. tostring(_comboStep), animSpeed)
		if _comboStep == GameConfig.Combat.MaxComboHits then
			_controllers.VFXController:AddCameraShake(GameConfig.CameraShake.ComboFinisher)
		end
	end

	_trainActionEvent:FireServer("Attack", {
		combo = _comboStep,
		dir = shootDir,
		groundSlam = isGroundSlam,
		clientPos = hrp.Position,
		predictedCrater = predictedSlamCrater,
	})
end

function InputController:_performDash()
	AbilityInput.CancelCharge(_controllers, _trainActionEvent)
	local now = os.clock()
	if now - _lastDashTime < GameConfig.Cooldowns.AgilityDash then
		return
	end
	local char, hrp, hum = getLivingCharacter()
	if not char or not hrp or not hum then
		return
	end

	HeldActions.StopAll(_controllers, _janitor, _trainActionEvent, nil)
	_lastDashTime = now
	setLocalCooldownAttr("Dash", GameConfig.Cooldowns.AgilityDash)

	local _, flatAim = CursorAim.GetDirections(hrp)
	_controllers.SoundController:PlayOnCharacter("Dash", char, 0.95)
	_controllers.MovementController:ExecuteDash(char, hrp, hum, flatAim)
	_trainActionEvent:FireServer("Dash")
end

function InputController:_performKiBlast()
	if AbilityInput.IsCharging() then
		return
	end
	local agi = getLocalAgility()
	local kiCD = MathUtils.ComputeKiBlastCooldown(agi)
	local now = os.clock()
	if now - _lastKiBlastTime < kiCD then
		return
	end
	local char, hrp = getLivingCharacter()
	if not char or not hrp then
		return
	end

	local shootDir, flatAim = CursorAim.GetDirections(hrp)
	local kiCur = (LocalPlayer:GetAttribute("KiActual") :: number?) or 0
	local kiMax = (LocalPlayer:GetAttribute("KiMax") :: number?) or GameConfig.Scaling.BaseMaxKi
	if kiCur < MathUtils.ComputeKiBlastCost(kiMax) then
		_trainActionEvent:FireServer("KiBlast", { dir = shootDir })
		return
	end

	HeldActions.StopAll(_controllers, _janitor, _trainActionEvent, nil)
	_lastKiBlastTime = now
	setLocalCooldownAttr("KiBlast", kiCD)

	hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flatAim)

	local animSpeed = MathUtils.ComputeKiSpeedMult(agi)
	_controllers.SoundController:PlayOnCharacter("KiBlastFire", char, 0.95, math.clamp(0.95 + (animSpeed - 1) * 0.16, 0.9, 1.35))
	_controllers.AnimationController:Play(char, "KiBlast", animSpeed)
	_controllers.VFXController:AddCameraShake(GameConfig.CameraShake.KiBlast)
	_trainActionEvent:FireServer("KiBlast", { dir = shootDir })
end

function InputController:_performToggleSuper()
	AbilityInput.CancelCharge(_controllers, _trainActionEvent)
	local now = os.clock()
	if now - _lastTransformTime < GameConfig.Cooldowns.Transform then
		return
	end
	_lastTransformTime = now
	setLocalCooldownAttr("Transform", GameConfig.Cooldowns.Transform)
	HeldActions.StopAll(_controllers, _janitor, _trainActionEvent, nil)

	local _, hrp = getLivingCharacter()
	local predictedCrater = LocalPredictor.PredictTransform(_controllers, hrp)
	_trainActionEvent:FireServer("ToggleSuper", {
		clientPos = if hrp then hrp.Position else nil,
		predictedCrater = predictedCrater,
	})
end

function InputController:ToggleAbilitySlot(slotIndex: number)
	AbilityInput.ToggleSlot(_controllers, _trainActionEvent, slotIndex)
end

function InputController:EquipAbility(abilityId: string)
	_trainActionEvent:FireServer("EquipAbility", { abilityId = abilityId })
end

function InputController:UnequipAbility(abilityId: string)
	AbilityInput.Unequip(_controllers, _trainActionEvent, abilityId)
end

function InputController:SelectForm(formId: string)
	_trainActionEvent:FireServer("SelectForm", { formId = formId })
end

function InputController:ToggleSuper()
	self:_performToggleSuper()
end

function InputController:Init(controllers: Types.ControllerRegistry)
	_controllers = controllers
	_trainActionEvent = Network.GetEvent(GameConfig.Remotes.TrainAction)
	_actionBroadcastEvent = Network.GetEvent(GameConfig.Remotes.ActionBroadcast)
	_statPopupEvent = Network.GetEvent(GameConfig.Remotes.StatPopup)
	_dummyHitEvent = Network.GetEvent(GameConfig.Remotes.DummyHit)
	_worldDestructionEvent = Network.GetEvent(GameConfig.Remotes.WorldDestruction)
	LocalPlayer:SetAttribute("SelectedAbilitySlot", 0)
end

function InputController:Start()
	_janitor:Add(UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		local slotNum = SLOT_KEYS[input.KeyCode]
		if slotNum then
			self:ToggleAbilitySlot(slotNum)
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			local selectedAbility = AbilityInput.GetSelectedAbility()
			if selectedAbility then
				local char, hrp = getLivingCharacter()
				if char and hrp then
					AbilityInput.StartCharge(_controllers, _trainActionEvent, function()
						HeldActions.StopAll(_controllers, _janitor, _trainActionEvent, nil)
					end, selectedAbility, char, hrp)
				end
			else
				_holdingAttack = true
				self:_performAttack()
			end
		elseif input.KeyCode == Enum.KeyCode.F then
			_holdingAttack = true
			self:_performAttack()
		elseif input.KeyCode == Enum.KeyCode.Q then
			AbilityInput.CancelCharge(_controllers, _trainActionEvent)
			local char = getLivingCharacter()
			if char then
				HeldActions.StartGuard(_controllers, _janitor, _trainActionEvent, char)
			end
		elseif input.KeyCode == Enum.KeyCode.E then
			self:_performDash()
		elseif input.KeyCode == Enum.KeyCode.R then
			AbilityInput.CancelCharge(_controllers, _trainActionEvent)
			local char = getLivingCharacter()
			if char then
				HeldActions.StartPushup(_controllers, _janitor, _trainActionEvent, char)
			end
		elseif input.KeyCode == Enum.KeyCode.C then
			AbilityInput.CancelCharge(_controllers, _trainActionEvent)
			local char = getLivingCharacter()
			if char then
				HeldActions.StartKiCharge(_controllers, _janitor, _trainActionEvent, char)
			end
		elseif input.KeyCode == Enum.KeyCode.X then
			self:_performKiBlast()
		elseif input.KeyCode == Enum.KeyCode.T then
			self:_performToggleSuper()
		elseif input.KeyCode == Enum.KeyCode.V then
			AbilityInput.ToggleCameraMode(_controllers)
		elseif input.KeyCode == Enum.KeyCode.Space then
			_controllers.MovementController:OnSpacePressed()
		end
	end))

	_janitor:Add(UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			_holdingAttack = false
			if AbilityInput.IsCharging() then
				local char, hrp = getLivingCharacter()
				AbilityInput.ReleaseCharge(_controllers, _trainActionEvent, char, hrp)
			end
		elseif input.KeyCode == Enum.KeyCode.F then
			_holdingAttack = false
		elseif input.KeyCode == Enum.KeyCode.Q and HeldActions.IsHolding("Guard") then
			HeldActions.StopAll(_controllers, _janitor, _trainActionEvent, nil)
		elseif input.KeyCode == Enum.KeyCode.R and HeldActions.IsHolding("Pushup") then
			HeldActions.StopAll(_controllers, _janitor, _trainActionEvent, nil)
		elseif input.KeyCode == Enum.KeyCode.C and HeldActions.IsHolding("KiCharge") then
			HeldActions.StopAll(_controllers, _janitor, _trainActionEvent, nil)
		end
	end))

	_janitor:Add(LocalPlayer.CharacterAdded:Connect(function()
		_holdingAttack = false
		_controllers.MovementController:StopFlight(true)
		AbilityInput.ResetOnRespawn()
		HeldActions.ResetOnRespawn(_janitor)
	end))

	_janitor:Add(task.spawn(function()
		while true do
			task.wait(GameConfig.Combat.HoldAttackPollInterval)
			if _holdingAttack then
				self:_performAttack()
			end
		end
	end))

	_janitor:Add(_actionBroadcastEvent.OnClientEvent:Connect(function(sender, action, data)
		ActionDispatcher.HandleBroadcast(_controllers, sender, action, data)
	end))
	_janitor:Add(_statPopupEvent.OnClientEvent:Connect(function(info)
		ActionDispatcher.HandleStatPopup(_controllers, info)
	end))
	_janitor:Add(_dummyHitEvent.OnClientEvent:Connect(function(info)
		ActionDispatcher.HandleDummyHit(_controllers, info)
	end))
	_janitor:Add(_worldDestructionEvent.OnClientEvent:Connect(function(payload)
		ActionDispatcher.HandleWorldDestruction(_controllers, payload)
	end))
end

return InputController
