--!strict
-- ReplicatedStorage/Shared/Config/Animations/AbilityClips.luau
-- Keyframes de habilidades especiales: carga iconica de Kamehameha y disparo con empuje de doble palma.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Types"))

local AbilityClips: { [string]: Types.ClipDef } = {
	KameCharge = {
		duration = 0.72,
		loop = true,
		blendIn = 0.14,
		blendOut = 0.14,
		upperBodyOnly = false,
		tremble = 2.1,
		keyframes = {
			{
				time = 0.00,
				joints = {
					Root = { pos = Vector3.new(0, -0.46, 0), rot = Vector3.new(8, 0, 0) },
					Waist = { rot = Vector3.new(6, -42, 0) },
					Head = { rot = Vector3.new(-4, 38, 0) },
					RightShoulder = { rot = Vector3.new(-16, -24, 18) },
					RightElbow = { rot = Vector3.new(96, 0, 0) },
					LeftShoulder = { rot = Vector3.new(38, 42, 48) },
					LeftElbow = { rot = Vector3.new(92, 0, 0) },
					RightHip = { rot = Vector3.new(28, -10, 20) },
					RightKnee = { rot = Vector3.new(-54, 0, 0) },
					LeftHip = { rot = Vector3.new(24, 10, -20) },
					LeftKnee = { rot = Vector3.new(-48, 0, 0) },
				},
			},
			{
				time = 0.36,
				ease = "SineInOut",
				joints = {
					Root = { pos = Vector3.new(0, -0.54, 0), rot = Vector3.new(10, 0, 0) },
					Waist = { rot = Vector3.new(10, -48, 0) },
					Head = { rot = Vector3.new(-6, 44, 0) },
					RightShoulder = { rot = Vector3.new(-22, -28, 22) },
					RightElbow = { rot = Vector3.new(104, 0, 0) },
					LeftShoulder = { rot = Vector3.new(42, 46, 52) },
					LeftElbow = { rot = Vector3.new(98, 0, 0) },
					RightHip = { rot = Vector3.new(32, -12, 22) },
					RightKnee = { rot = Vector3.new(-62, 0, 0) },
					LeftHip = { rot = Vector3.new(28, 12, -22) },
					LeftKnee = { rot = Vector3.new(-56, 0, 0) },
				},
			},
			{
				time = 0.72,
				ease = "SineInOut",
				joints = {
					Root = { pos = Vector3.new(0, -0.46, 0), rot = Vector3.new(8, 0, 0) },
					Waist = { rot = Vector3.new(6, -42, 0) },
					Head = { rot = Vector3.new(-4, 38, 0) },
					RightShoulder = { rot = Vector3.new(-16, -24, 18) },
					RightElbow = { rot = Vector3.new(96, 0, 0) },
					LeftShoulder = { rot = Vector3.new(38, 42, 48) },
					LeftElbow = { rot = Vector3.new(92, 0, 0) },
					RightHip = { rot = Vector3.new(28, -10, 20) },
					RightKnee = { rot = Vector3.new(-54, 0, 0) },
					LeftHip = { rot = Vector3.new(24, 10, -20) },
					LeftKnee = { rot = Vector3.new(-48, 0, 0) },
				},
			},
		},
	},

	KameFire = {
		duration = 0.92,
		loop = false,
		blendIn = 0.05,
		blendOut = 0.22,
		upperBodyOnly = false,
		tremble = 2.0,
		keyframes = {
			{
				time = 0.00,
				joints = {
					Root = { pos = Vector3.new(0, -0.42, 0), rot = Vector3.new(4, 0, 0) },
					Waist = { rot = Vector3.new(4, -36, 0) },
					Head = { rot = Vector3.new(0, 32, 0) },
					RightShoulder = { rot = Vector3.new(20, -18, 14) },
					RightElbow = { rot = Vector3.new(90, 0, 0) },
					LeftShoulder = { rot = Vector3.new(42, 34, 36) },
					LeftElbow = { rot = Vector3.new(86, 0, 0) },
					RightHip = { rot = Vector3.new(24, 0, 18) },
					RightKnee = { rot = Vector3.new(-48, 0, 0) },
					LeftHip = { rot = Vector3.new(24, 0, -18) },
					LeftKnee = { rot = Vector3.new(-48, 0, 0) },
				},
			},
			{
				time = 0.12,
				ease = "ExpoOut",
				joints = {
					Root = { pos = Vector3.new(0, -0.34, 0), rot = Vector3.new(-8, 0, 0) },
					Waist = { rot = Vector3.new(-14, 0, 0) },
					Head = { rot = Vector3.new(12, 0, 0) },
					RightShoulder = { rot = Vector3.new(94, -8, -16) },
					RightElbow = { rot = Vector3.new(10, 0, 0) },
					LeftShoulder = { rot = Vector3.new(94, 8, 16) },
					LeftElbow = { rot = Vector3.new(10, 0, 0) },
					RightHip = { rot = Vector3.new(28, 0, 20) },
					RightKnee = { rot = Vector3.new(-52, 0, 0) },
					LeftHip = { rot = Vector3.new(-14, 0, -16) },
					LeftKnee = { rot = Vector3.new(-22, 0, 0) },
				},
			},
			{
				time = 0.68,
				ease = "SineInOut",
				joints = {
					Root = { pos = Vector3.new(0, -0.32, 0), rot = Vector3.new(-6, 0, 0) },
					Waist = { rot = Vector3.new(-12, 0, 0) },
					Head = { rot = Vector3.new(10, 0, 0) },
					RightShoulder = { rot = Vector3.new(90, -8, -14) },
					RightElbow = { rot = Vector3.new(14, 0, 0) },
					LeftShoulder = { rot = Vector3.new(90, 8, 14) },
					LeftElbow = { rot = Vector3.new(14, 0, 0) },
					RightHip = { rot = Vector3.new(24, 0, 18) },
					RightKnee = { rot = Vector3.new(-46, 0, 0) },
					LeftHip = { rot = Vector3.new(-12, 0, -14) },
					LeftKnee = { rot = Vector3.new(-18, 0, 0) },
				},
			},
			{
				time = 0.92,
				ease = "QuadOut",
				joints = {
					Root = { pos = Vector3.zero, rot = Vector3.zero },
					Waist = { rot = Vector3.zero },
					Head = { rot = Vector3.zero },
					RightShoulder = { rot = Vector3.zero },
					RightElbow = { rot = Vector3.zero },
					LeftShoulder = { rot = Vector3.zero },
					LeftElbow = { rot = Vector3.zero },
					RightHip = { rot = Vector3.zero },
					RightKnee = { rot = Vector3.zero },
					LeftHip = { rot = Vector3.zero },
					LeftKnee = { rot = Vector3.zero },
				},
			},
		},
	},
}

return AbilityClips
