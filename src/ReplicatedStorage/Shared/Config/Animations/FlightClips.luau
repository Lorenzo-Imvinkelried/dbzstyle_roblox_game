--!strict
-- ReplicatedStorage/Shared/Config/Animations/FlightClips.luau
-- Keyframes procedurales de vuelo libre DBZ: flotacion en reposo (FlyHover) y avance aerodinamico (FlyForward).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Types"))

local FlightClips: { [string]: Types.ClipDef } = {
	FlyHover = {
		duration = 1.60,
		loop = true,
		blendIn = 0.16,
		blendOut = 0.18,
		upperBodyOnly = false,
		keyframes = {
			{
				time = 0.00,
				joints = {
					Root = { pos = Vector3.new(0, 0.16, 0), rot = Vector3.new(-6, 0, 0) },
					Waist = { rot = Vector3.new(-4, 0, 0) },
					Head = { rot = Vector3.new(8, 0, 0) },
					RightShoulder = { rot = Vector3.new(-8, 0, 14) },
					RightElbow = { rot = Vector3.new(26, 0, 0) },
					LeftShoulder = { rot = Vector3.new(-8, 0, -14) },
					LeftElbow = { rot = Vector3.new(26, 0, 0) },
					RightHip = { rot = Vector3.new(24, 0, 7) },
					RightKnee = { rot = Vector3.new(-44, 0, 0) },
					LeftHip = { rot = Vector3.new(-12, 0, -6) },
					LeftKnee = { rot = Vector3.new(-16, 0, 0) },
				},
			},
			{
				time = 0.80,
				ease = "SineInOut",
				joints = {
					Root = { pos = Vector3.new(0, -0.14, 0), rot = Vector3.new(-8, 0, 0) },
					Waist = { rot = Vector3.new(-6, 0, 0) },
					Head = { rot = Vector3.new(10, 0, 0) },
					RightShoulder = { rot = Vector3.new(-12, 0, 18) },
					RightElbow = { rot = Vector3.new(32, 0, 0) },
					LeftShoulder = { rot = Vector3.new(-12, 0, -18) },
					LeftElbow = { rot = Vector3.new(32, 0, 0) },
					RightHip = { rot = Vector3.new(30, 0, 9) },
					RightKnee = { rot = Vector3.new(-52, 0, 0) },
					LeftHip = { rot = Vector3.new(-16, 0, -7) },
					LeftKnee = { rot = Vector3.new(-20, 0, 0) },
				},
			},
			{
				time = 1.60,
				ease = "SineInOut",
				joints = {
					Root = { pos = Vector3.new(0, 0.16, 0), rot = Vector3.new(-6, 0, 0) },
					Waist = { rot = Vector3.new(-4, 0, 0) },
					Head = { rot = Vector3.new(8, 0, 0) },
					RightShoulder = { rot = Vector3.new(-8, 0, 14) },
					RightElbow = { rot = Vector3.new(26, 0, 0) },
					LeftShoulder = { rot = Vector3.new(-8, 0, -14) },
					LeftElbow = { rot = Vector3.new(26, 0, 0) },
					RightHip = { rot = Vector3.new(24, 0, 7) },
					RightKnee = { rot = Vector3.new(-44, 0, 0) },
					LeftHip = { rot = Vector3.new(-12, 0, -6) },
					LeftKnee = { rot = Vector3.new(-16, 0, 0) },
				},
			},
		},
	},

	FlyForward = {
		duration = 0.80,
		loop = true,
		blendIn = 0.14,
		blendOut = 0.16,
		upperBodyOnly = false,
		keyframes = {
			{
				time = 0.00,
				joints = {
					Root = { pos = Vector3.zero, rot = Vector3.new(-18, 0, 0) },
					Waist = { rot = Vector3.new(-10, 0, 0) },
					Head = { rot = Vector3.new(44, 0, 0) },
					RightShoulder = { rot = Vector3.new(-36, 0, 14) },
					RightElbow = { rot = Vector3.new(18, 0, 0) },
					LeftShoulder = { rot = Vector3.new(-36, 0, -14) },
					LeftElbow = { rot = Vector3.new(18, 0, 0) },
					RightHip = { rot = Vector3.new(-8, 0, 5) },
					RightKnee = { rot = Vector3.new(-14, 0, 0) },
					LeftHip = { rot = Vector3.new(-16, 0, -5) },
					LeftKnee = { rot = Vector3.new(-22, 0, 0) },
				},
			},
			{
				time = 0.40,
				ease = "SineInOut",
				joints = {
					Root = { pos = Vector3.new(0, 0.08, 0), rot = Vector3.new(-21, 0, 0) },
					Waist = { rot = Vector3.new(-12, 0, 0) },
					Head = { rot = Vector3.new(48, 0, 0) },
					RightShoulder = { rot = Vector3.new(-40, 0, 16) },
					RightElbow = { rot = Vector3.new(20, 0, 0) },
					LeftShoulder = { rot = Vector3.new(-40, 0, -16) },
					LeftElbow = { rot = Vector3.new(20, 0, 0) },
					RightHip = { rot = Vector3.new(-12, 0, 6) },
					RightKnee = { rot = Vector3.new(-18, 0, 0) },
					LeftHip = { rot = Vector3.new(-20, 0, -6) },
					LeftKnee = { rot = Vector3.new(-26, 0, 0) },
				},
			},
			{
				time = 0.80,
				ease = "SineInOut",
				joints = {
					Root = { pos = Vector3.zero, rot = Vector3.new(-18, 0, 0) },
					Waist = { rot = Vector3.new(-10, 0, 0) },
					Head = { rot = Vector3.new(44, 0, 0) },
					RightShoulder = { rot = Vector3.new(-36, 0, 14) },
					RightElbow = { rot = Vector3.new(18, 0, 0) },
					LeftShoulder = { rot = Vector3.new(-36, 0, -14) },
					LeftElbow = { rot = Vector3.new(18, 0, 0) },
					RightHip = { rot = Vector3.new(-8, 0, 5) },
					RightKnee = { rot = Vector3.new(-14, 0, 0) },
					LeftHip = { rot = Vector3.new(-16, 0, -5) },
					LeftKnee = { rot = Vector3.new(-22, 0, 0) },
				},
			},
		},
	},
}

return FlightClips
