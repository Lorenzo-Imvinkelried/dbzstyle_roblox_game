--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/AnimationController.luau
-- Controlador de animaciones procedurales (Motor6D.Transform en RunService.Stepped).
-- Compatible 100% con R15 y R6; usa Janitor para limpiar cada rig al destruirse.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnimationData = require(Shared:WaitForChild("Config"):WaitForChild("AnimationData"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local NpcWalkCycle = require(script.Parent:WaitForChild("Animation"):WaitForChild("NpcWalkCycle"))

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

local function collectMotors(character: Model): ({ [string]: Motor6D }, boolean)
	local motors: { [string]: Motor6D } = {}
	local isR15 = character:FindFirstChild("UpperTorso") ~= nil

	if isR15 then
		for key, pair in pairs(AnimationData.R15JointMap) do
			local part = character:FindFirstChild(pair[1])
			if part then
				local motor = part:FindFirstChild(pair[2])
				if motor and motor:IsA("Motor6D") then
					motors[key] = motor
				end
			end
		end
	else
		local hrp = character:FindFirstChild("HumanoidRootPart")
		local torso = character:FindFirstChild("Torso")
		if hrp then
			local m = hrp:FindFirstChild("RootJoint")
			if m and m:IsA("Motor6D") then
				motors.Root = m
			end
		end
		if torso then
			for key, motorName in pairs(AnimationData.R6TorsoJointMap) do
				local m = torso:FindFirstChild(motorName)
				if m and m:IsA("Motor6D") then
					motors[key] = m
				end
			end
		end
	end

	return motors, isR15
end

local function sampleClip(clip: Types.ClipDef, clipTime: number, totalTime: number): { [string]: CFrame }
	local kfs = clip.keyframes
	local count = #kfs
	if count == 0 then
		return {}
	end

	local prevKF = kfs[1]
	local nextKF = kfs[count]
	for i = 1, count - 1 do
		if clipTime >= kfs[i].time and clipTime <= kfs[i + 1].time then
			prevKF = kfs[i]
			nextKF = kfs[i + 1]
			break
		end
	end

	local span = math.max(nextKF.time - prevKF.time, 0.0001)
	local rawAlpha = math.clamp((clipTime - prevKF.time) / span, 0, 1)
	local alpha = MathUtils.ApplyEase(rawAlpha, nextKF.ease)

	local tuning = AnimationData.Tuning
	local result: { [string]: CFrame } = {}
	local visited: { [string]: boolean } = {}

	local function evalJoint(name: string)
		if visited[name] then
			return
		end
		visited[name] = true
		local pA = prevKF.joints[name]
		local pB = nextKF.joints[name]
		local cfA = if pA then MathUtils.DegToCF(pA.rot, pA.pos) else CFrame.identity
		local cfB = if pB then MathUtils.DegToCF(pB.rot, pB.pos) else CFrame.identity
		local cf = cfA:Lerp(cfB, alpha)

		if clip.tremble and clip.tremble > 0 and (name == "Waist" or name == "RightShoulder" or name == "LeftShoulder" or name == "Head") then
			local seed = string.byte(name, 1)
			local jitter = math.sin(totalTime * tuning.TrembleFreqX + seed) * clip.tremble
			local jitterZ = math.cos(totalTime * tuning.TrembleFreqZ + seed) * (clip.tremble * tuning.TrembleZScale)
			cf = cf * CFrame.Angles(math.rad(jitter), 0, math.rad(jitterZ))
		end

		result[name] = cf
	end

	for name in pairs(prevKF.joints) do
		evalJoint(name)
	end
	for name in pairs(nextKF.joints) do
		evalJoint(name)
	end

	return result
end

local function stepRig(rig: RigAnimator, dt: number)
	local clip = rig.ActiveClip
	if not clip then
		return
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
			pose = sampleClip(clip, loopT, rig.TotalTime)
		else
			if rig.Elapsed >= clip.duration then
				rig.ActiveClip = nil
				rig.ActiveClipName = nil
				rig.Weight = 0
				return
			end
			local inWeight = math.min(1, rig.Elapsed / math.max(clip.blendIn, tuning.MinBlendIn))
			local outWeight = math.min(1, (clip.duration - rig.Elapsed) / math.max(clip.blendOut, tuning.MinBlendOut))
			rig.Weight = math.min(inWeight, outWeight)
			pose = sampleClip(clip, rig.Elapsed, rig.TotalTime)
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
			motor.Transform = motor.Transform:Lerp(targetTransform, clampedWeight)
		end
	end
end

function AnimationController:_getOrCreateRig(character: Model): RigAnimator
	local existing = _rigs[character]
	if existing then
		return existing
	end

	local motors, isR15 = collectMotors(character)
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
	if next(rig.Motors) == nil then
		rig.Motors, rig.IsR15 = collectMotors(character)
	end
	local tuning = AnimationData.Tuning
	rig.ActiveClipName = clipName
	rig.ActiveClip = clip
	rig.Elapsed = 0
	rig.PlaybackSpeed = math.clamp(speedMult or 1.0, 0.25, 4.0)
	rig.Stopping = false
	rig.StopElapsed = 0
	rig.Weight = math.max(rig.Weight * tuning.CarryWeightRatio, tuning.InitialPlayWeight)
end

function AnimationController:IsPlaying(character: Model?): boolean
	if not character then
		return false
	end
	local rig = _rigs[character]
	return rig ~= nil and rig.ActiveClip ~= nil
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
	-- Un unico loop Stepped para todos los personajes activos (mejor rendimiento y cero fugas)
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

	local function watchPlayer(player: Player)
		if player.Character then
			self:_getOrCreateRig(player.Character)
		end
		_controllerJanitor:Add(player.CharacterAdded:Connect(function(char)
			task.wait(0.1)
			if char.Parent then
				self:_getOrCreateRig(char)
			end
		end))
	end

	for _, p in ipairs(Players:GetPlayers()) do
		watchPlayer(p)
	end
	_controllerJanitor:Add(Players.PlayerAdded:Connect(watchPlayer))
end

return AnimationController
