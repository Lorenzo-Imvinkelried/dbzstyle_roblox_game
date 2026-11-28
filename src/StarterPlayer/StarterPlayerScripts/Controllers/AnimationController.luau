--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/AnimationController.luau
-- Controlador de animaciones procedurales (Motor6D.Transform en RunService.Stepped).
-- Compatible 100% con R15 (jugadores) y R6 (NPCs) con auto-refresco tras CharacterAppearanceLoaded.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnimationData = require(Shared:WaitForChild("Config"):WaitForChild("AnimationData"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local AnimFolder = script.Parent:WaitForChild("Animation")
local RigMotors = require(AnimFolder:WaitForChild("RigMotors"))
local NpcWalkCycle = require(AnimFolder:WaitForChild("NpcWalkCycle"))

local AnimationController = {}

type RigAnimator = {
	Character: Model,
	Motors: { [string]: Motor6D },
	IsR15: boolean,
	ActiveClipName: string?,
	ActiveClip: Types.ClipDef?,
	Elapsed: number,
	TotalTime: number,
	PlaybackSpeed: number,
	Weight: number,
	Stopping: boolean,
	StopElapsed: number,
	StopStartWeight: number,
	LastPose: { [string]: CFrame },
	FlinchAlpha: number,
	AimPitchRad: number,
	Janitor: Janitor.JanitorObject,
}

local _rigs: { [Model]: RigAnimator } = {}
local _controllerJanitor = Janitor.new()

local function stepRig(rig: RigAnimator, dt: number)
	local clip = rig.ActiveClip
	if not clip then
		return
	end
	if rig.Character:GetAttribute("Ragdolled") == true then
		rig.ActiveClip = nil
		rig.ActiveClipName = nil
		rig.Weight = 0
		return
	end

	-- Revalida motores si R15 termino de cargar apariencia despues del spawn
	if RigMotors.NeedsRefresh(rig.Character, rig.Motors, rig.IsR15) then
		rig.Motors, rig.IsR15 = RigMotors.Collect(rig.Character)
	end

	local tuning = AnimationData.Tuning
	rig.TotalTime += dt
	rig.FlinchAlpha = math.max(0, rig.FlinchAlpha - dt * tuning.FlinchDecayRate)

	local pose: { [string]: CFrame }
	if rig.Stopping then
		rig.StopElapsed += dt
		local outTime = math.max(clip.blendOut, tuning.MinStopBlendOut)
		rig.Weight = rig.StopStartWeight * math.max(0, 1 - (rig.StopElapsed / outTime))
		pose = rig.LastPose
		if rig.Weight <= 0.001 then
			rig.ActiveClip = nil
			rig.ActiveClipName = nil
			rig.Stopping = false
			rig.Weight = 0
			return
		end
	else
		rig.Elapsed += dt * rig.PlaybackSpeed
		if clip.loop then
			local loopT = rig.Elapsed % clip.duration
			rig.Weight = math.min(1, rig.Elapsed / math.max(clip.blendIn, tuning.MinBlendIn))
			pose = RigMotors.SampleClip(clip, loopT, rig.TotalTime)
		else
			if rig.Elapsed >= clip.duration then
				rig.ActiveClip = nil
				rig.ActiveClipName = nil
				rig.Weight = 0
				return
			end
			local inWeight = math.max(0.75, math.min(1, rig.Elapsed / math.max(clip.blendIn, tuning.MinBlendIn)))
			local outWeight = math.min(1, (clip.duration - rig.Elapsed) / math.max(clip.blendOut, tuning.MinBlendOut))
			rig.Weight = math.min(inWeight, outWeight)
			pose = RigMotors.SampleClip(clip, rig.Elapsed, rig.TotalTime)
		end
		rig.LastPose = pose
	end

	if not rig.IsR15 and pose.Waist then
		local rootCF = pose.Root or CFrame.identity
		pose = table.clone(pose)
		pose.Root = rootCF * pose.Waist
	end

	local clampedWeight = math.clamp(rig.Weight, 0, 1)
	for jointName, charSpaceCF in pairs(pose) do
		local motor = rig.Motors[jointName]
		if motor and motor.Parent then
			local finalCF = charSpaceCF
			if rig.FlinchAlpha > 0 and (jointName == "Waist" or jointName == "RightShoulder" or jointName == "LeftShoulder") then
				finalCF = finalCF * CFrame.Angles(math.rad(tuning.FlinchAngleDeg * rig.FlinchAlpha), 0, 0)
			end
			if math.abs(rig.AimPitchRad) > 0.005 then
				if jointName == "Waist" or (not rig.IsR15 and jointName == "Root") then
					finalCF = CFrame.Angles(rig.AimPitchRad * 0.55, 0, 0) * finalCF
				elseif jointName == "Head" then
					finalCF = CFrame.Angles(rig.AimPitchRad * 0.45, 0, 0) * finalCF
				elseif jointName == "RightShoulder" or jointName == "LeftShoulder" then
					finalCF = CFrame.Angles(rig.AimPitchRad * 0.50, 0, 0) * finalCF
				end
			end
			local c0Rot = motor.C0.Rotation
			local targetTransform = c0Rot:Inverse() * finalCF * c0Rot
			-- Sobrescritura nitida al 100% para que el Animator idle/walk de R15 nunca apague los golpes
			if clampedWeight >= 0.90 then
				motor.Transform = targetTransform
			else
				motor.Transform = motor.Transform:Lerp(targetTransform, clampedWeight)
			end
		end
	end
end

function AnimationController:_getOrCreateRig(character: Model): RigAnimator
	local existing = _rigs[character]
	if existing then
		if RigMotors.NeedsRefresh(character, existing.Motors, existing.IsR15) then
			existing.Motors, existing.IsR15 = RigMotors.Collect(character)
		end
		return existing
	end

	local motors, isR15 = RigMotors.Collect(character)
	local rigJanitor = Janitor.new()

	local rig: RigAnimator = {
		Character = character,
		Motors = motors,
		IsR15 = isR15,
		ActiveClipName = nil,
		ActiveClip = nil,
		Elapsed = 0,
		TotalTime = 0,
		PlaybackSpeed = 1,
		Weight = 0,
		Stopping = false,
		StopElapsed = 0,
		StopStartWeight = 1,
		LastPose = {},
		FlinchAlpha = 0,
		AimPitchRad = 0,
		Janitor = rigJanitor,
	}
	_rigs[character] = rig

	rigJanitor:Add(character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			self:_destroyRig(character)
		end
	end))

	return rig
end

function AnimationController:_destroyRig(character: Model)
	local rig = _rigs[character]
	if rig then
		_rigs[character] = nil
		rig.Janitor:Destroy()
	end
end

function AnimationController:Play(character: Model?, clipName: string, speedMult: number?)
	if not character or not character.Parent then
		return
	end
	local clip = AnimationData.Clips[clipName]
	if not clip then
		return
	end
	local rig = self:_getOrCreateRig(character)
	local tuning = AnimationData.Tuning
	rig.ActiveClipName = clipName
	rig.ActiveClip = clip
	rig.Elapsed = 0
	rig.PlaybackSpeed = math.clamp(speedMult or 1.0, 0.25, 4.0)
	rig.Stopping = false
	rig.StopElapsed = 0
	-- Peso inicial firme para golpes instantaneos igual de nitidos que los NPCs
	rig.Weight = math.max(rig.Weight * tuning.CarryWeightRatio, 0.72)
end

function AnimationController:IsPlaying(character: Model?): boolean
	if not character then
		return false
	end
	local rig = _rigs[character]
	return rig ~= nil and rig.ActiveClip ~= nil
end

function AnimationController:GetActiveClipName(character: Model?): string?
	if not character then
		return nil
	end
	local rig = _rigs[character]
	return if rig then rig.ActiveClipName else nil
end

function AnimationController:Stop(character: Model?, clipName: string?)
	if not character then
		return
	end
	local rig = _rigs[character]
	if not rig or not rig.ActiveClip then
		return
	end
	if clipName and rig.ActiveClipName ~= clipName then
		return
	end
	rig.Stopping = true
	rig.StopElapsed = 0
	rig.StopStartWeight = rig.Weight
end

function AnimationController:TriggerGuardPulse(character: Model?)
	if not character then
		return
	end
	local rig = _rigs[character]
	if rig then
		rig.FlinchAlpha = 1
	end
end

function AnimationController:SetAimPitch(character: Model?, pitchRad: number)
	if not character then
		return
	end
	local rig = _rigs[character]
	if rig then
		rig.AimPitchRad = math.clamp(pitchRad, -0.88, 0.88)
	end
end

function AnimationController:Init(_controllers: Types.ControllerRegistry)
	-- Sin dependencias externas de arranque
end

function AnimationController:Start()
	_controllerJanitor:Add(RunService.Stepped:Connect(function(_, dt)
		for character, rig in pairs(_rigs) do
			if not character.Parent then
				self:_destroyRig(character)
			else
				stepRig(rig, dt)
			end
		end
		NpcWalkCycle.Step(dt, self)
	end))

	local function hookLocalDeathRagdoll(player: Player, char: Model)
		if player ~= Players.LocalPlayer then
			return
		end
		task.spawn(function()
			local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
			if hum then
				hum.Died:Once(function()
					hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
					hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
					hum.PlatformStand = true
					pcall(function()
						hum:ChangeState(Enum.HumanoidStateType.Physics)
					end)
				end)
			end
		end)
	end

	local function watchPlayer(player: Player)
		if player.Character then
			hookLocalDeathRagdoll(player, player.Character)
			self:_getOrCreateRig(player.Character)
		end
		_controllerJanitor:Add(player.CharacterAdded:Connect(function(char)
			hookLocalDeathRagdoll(player, char)
			task.delay(0.15, function()
				if char.Parent then
					self:_getOrCreateRig(char)
				end
			end)
		end))
		_controllerJanitor:Add(player.CharacterAppearanceLoaded:Connect(function(char)
			if char.Parent then
				local rig = self:_getOrCreateRig(char)
				rig.Motors, rig.IsR15 = RigMotors.Collect(char)
			end
		end))
	end

	for _, p in ipairs(Players:GetPlayers()) do
		watchPlayer(p)
	end
	_controllerJanitor:Add(Players.PlayerAdded:Connect(watchPlayer))
end

return AnimationController
