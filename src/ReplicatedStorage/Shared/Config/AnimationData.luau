--!strict
-- ReplicatedStorage/Shared/Config/AnimationData.luau
-- Indice central de animaciones procedurales: reune clips por categoria y mapas R15/R6.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local AnimFolder = script.Parent:WaitForChild("Animations")
local MeleeClips = require(AnimFolder:WaitForChild("MeleeClips"))
local HeavyMeleeClips = require(AnimFolder:WaitForChild("HeavyMeleeClips"))
local TrainingClips = require(AnimFolder:WaitForChild("TrainingClips"))
local FlightClips = require(AnimFolder:WaitForChild("FlightClips"))
local KiClips = require(AnimFolder:WaitForChild("KiClips"))
local AbilityClips = require(AnimFolder:WaitForChild("AbilityClips"))

local AnimationData = {}

AnimationData.R15JointMap = {
	Root = { "LowerTorso", "Root" },
	Waist = { "UpperTorso", "Waist" },
	Head = { "Head", "Neck" },
	RightShoulder = { "RightUpperArm", "RightShoulder" },
	RightElbow = { "RightLowerArm", "RightElbow" },
	LeftShoulder = { "LeftUpperArm", "LeftShoulder" },
	LeftElbow = { "LeftLowerArm", "LeftElbow" },
	RightHip = { "RightUpperLeg", "RightHip" },
	RightKnee = { "RightLowerLeg", "RightKnee" },
	LeftHip = { "LeftUpperLeg", "LeftHip" },
	LeftKnee = { "LeftLowerLeg", "LeftKnee" },
}

AnimationData.R6TorsoJointMap = {
	Head = "Neck",
	RightShoulder = "Right Shoulder",
	LeftShoulder = "Left Shoulder",
	RightHip = "Right Hip",
	LeftHip = "Left Hip",
}

AnimationData.Tuning = {
	FlinchDecayRate = 6.0,
	FlinchAngleDeg = 6.0,
	TrembleFreqX = 48.0,
	TrembleFreqZ = 53.0,
	TrembleZScale = 0.6,
	MinBlendIn = 0.03,
	MinBlendOut = 0.05,
	MinStopBlendOut = 0.08,
	InitialPlayWeight = 0.15,
	CarryWeightRatio = 0.4,
}

local mergedClips: { [string]: Types.ClipDef } = {}
for _, group in ipairs({ MeleeClips, HeavyMeleeClips, TrainingClips, FlightClips, KiClips, AbilityClips }) do
	for clipName, clipDef in pairs(group) do
		mergedClips[clipName] = clipDef
	end
end

AnimationData.Clips = mergedClips

return AnimationData
