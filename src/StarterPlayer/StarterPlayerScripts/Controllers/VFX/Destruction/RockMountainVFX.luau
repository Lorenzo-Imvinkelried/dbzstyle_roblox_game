--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/Destruction/RockMountainVFX.luau
-- Destruccion de rocas, desprendimientos de ladera, derrumbe de montanas y regeneracion.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local VfxRoot = script.Parent.Parent
local VFXPrimitives = require(VfxRoot:WaitForChild("VFXPrimitives"))
local FeedbackVFX = require(VfxRoot:WaitForChild("FeedbackVFX"))
local DebrisPool = require(script.Parent:WaitForChild("DebrisPool"))

local RockMountainVFX = {}

function RockMountainVFX.SpawnBoulderShatter(boulderModel: Model, blastOrigin: Vector3, power: number)
	local mainPart = boulderModel.PrimaryPart or boulderModel:FindFirstChildWhichIsA("BasePart")
	local center = if mainPart then mainPart.Position else blastOrigin
	local rockColor = if mainPart then mainPart.Color else Color3.fromRGB(122, 118, 112)
	local pushDir = MathUtils.SafeFlatUnit(center - blastOrigin, Vector3.new(0, 0, -1))

	for _ = 1, 6 do
		local randDir = Vector3.new(math.random() - 0.5, 0.5 + math.random() * 0.85, math.random() - 0.5).Unit
		local vel = (pushDir * 0.65 + randDir * 0.75) * (22 + power * 14)
		local sz = Vector3.new(0.65 + math.random() * 0.8, 0.20 + math.random() * 0.26, 0.60 + math.random() * 0.75)
		DebrisPool.LaunchChunk(center + randDir * 1.4, sz, rockColor, Enum.Material.Slate, vel, 5.0)
	end
end

function RockMountainVFX.SpawnMountainCrack(impactPos: Vector3, power: number)
	for _ = 1, 5 do
		local dir = Vector3.new(math.random() - 0.5, 0.35 + math.random() * 0.65, math.random() - 0.5).Unit
		local sz = Vector3.new(0.50 + math.random() * 0.65, 0.16 + math.random() * 0.20, 0.45 + math.random() * 0.60)
		DebrisPool.LaunchChunk(impactPos + dir * 1.6, sz, Color3.fromRGB(158, 124, 90), Enum.Material.Slate, dir * (20 + power * 12), 4.2)
	end
end

function RockMountainVFX.SpawnMountainCollapse(item: Types.MountainCollapseItem, color: Color3, power: number)
	local center = item.Position
	local maxSpan = math.max(item.Size.X, item.Size.Y, item.Size.Z)

	local dust = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(12, 12, 12), color:Lerp(Color3.fromRGB(230, 200, 155), 0.55), 0.2)
	dust.CFrame = CFrame.new(center)
	Debris:AddItem(dust, 0.95)
	TweenService:Create(dust, TweenInfo.new(0.88, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(maxSpan * 1.45, maxSpan * 1.25, maxSpan * 1.45),
		Transparency = 1,
	}):Play()

	local shockRing = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.6, 10, 10), color, 0.15)
	shockRing.CFrame = CFrame.new(center.X, 1.0, center.Z) * CFrame.Angles(0, 0, math.rad(90))
	Debris:AddItem(shockRing, 0.85)
	TweenService:Create(shockRing, TweenInfo.new(0.78, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.15, maxSpan * 2.1, maxSpan * 2.1),
		Transparency = 1,
	}):Play()

	for _ = 1, 10 do
		local randDir = Vector3.new(math.random() - 0.5, 0.45 + math.random() * 0.85, math.random() - 0.5).Unit
		local spawnOffset = Vector3.new(
			(math.random() - 0.5) * item.Size.X * 0.55,
			(math.random() - 0.3) * item.Size.Y * 0.5,
			(math.random() - 0.5) * item.Size.Z * 0.55
		)
		local sz = Vector3.new(1.6 + math.random() * 1.8, 0.48 + math.random() * 0.57, 1.4 + math.random() * 1.8)
		DebrisPool.LaunchChunk(center + spawnOffset, sz, item.Color, Enum.Material.Slate, randDir * (38 + power * 18), 5.4)
	end

	local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		local dist = (hrp.Position - center).Magnitude
		if dist < 260 then
			FeedbackVFX.AddCameraShake(math.clamp((1 - dist / 260) * 1.4, 0.35, 1.4))
		end
	end
end

function RockMountainVFX.SpawnPropRegrow(position: Vector3)
	local ring = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.2, 2.0, 2.0), GameConfig.Colors.VitalityGreen, 0.35)
	ring.CFrame = CFrame.new(position + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	Debris:AddItem(ring, 0.55)
	TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.05, 9.0, 9.0),
		Transparency = 1,
	}):Play()
end

return RockMountainVFX
