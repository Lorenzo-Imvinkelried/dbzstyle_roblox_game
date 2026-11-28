--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/MovementVFX.luau
-- Efectos de movilidad y entrenamiento fisico: clones Zanzoken y pulso de Vitalidad.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GameConfig"))
local VFXPrimitives = require(script.Parent:WaitForChild("VFXPrimitives"))

local MovementVFX = {}

local _flightTrails: { [Model]: { Instance } } = {}

function MovementVFX.SpawnAfterimage(character: Model, color: Color3)
	local folder = VFXPrimitives.GetFolder()
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" and child.Transparency < 0.9 then
			local ghost = Instance.new("Part")
			ghost.Name = "ZanzokenGhost"
			ghost.Size = child.Size
			ghost.CFrame = child.CFrame
			ghost.Color = color
			ghost.Material = Enum.Material.Neon
			ghost.Transparency = 0.45
			ghost.Anchored = true
			ghost.CanCollide = false
			ghost.CanQuery = false
			ghost.CanTouch = false
			ghost.CastShadow = false
			ghost.Parent = folder

			TweenService:Create(ghost, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 1,
			}):Play()
			Debris:AddItem(ghost, 0.36)
		end
	end

	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		local wind = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.2, 2.2, 2.2), color, 0.25)
		wind.CFrame = hrp.CFrame * CFrame.Angles(0, math.rad(90), 0)
		Debris:AddItem(wind, 0.30)
		TweenService:Create(wind, TweenInfo.new(0.25, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.06, 7.5, 7.5),
			Transparency = 1,
		}):Play()
	end
end

function MovementVFX.SpawnVitalityPulse(character: Model)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local floorPos = hrp.Position - Vector3.new(0, 2.4, 0)
	local ring = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.16, 2.4, 2.4), GameConfig.Colors.VitalityGreen, 0.25)
	ring.CFrame = CFrame.new(floorPos) * CFrame.Angles(0, 0, math.rad(90))
	TweenService:Create(ring, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.05, 8.8, 8.8),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.46)

	for _ = 1, 5 do
		local orb = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(0.42, 0.42, 0.42), GameConfig.Colors.VitalityOrb, 0.1)
		local offset = Vector3.new((math.random() - 0.5) * 4, -1.6, (math.random() - 0.5) * 4)
		orb.CFrame = CFrame.new(hrp.Position + offset)
		TweenService:Create(orb, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = hrp.Position + offset + Vector3.new(0, 4.5, 0),
			Size = Vector3.new(0.1, 0.1, 0.1),
			Transparency = 1,
		}):Play()
		Debris:AddItem(orb, 0.60)
	end
end

function MovementVFX.SpawnFlightBurst(character: Model, color: Color3)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local ring = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.18, 2.8, 2.8), color, 0.18)
	ring.CFrame = CFrame.new(hrp.Position - Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, 0, math.rad(90))
	TweenService:Create(ring, TweenInfo.new(0.38, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.05, 11.5, 11.5),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.42)
end

function MovementVFX.SetFlightTrail(character: Model, active: boolean, color: Color3?)
	local existing = _flightTrails[character]
	if existing then
		_flightTrails[character] = nil
		for _, inst in ipairs(existing) do
			if inst.Parent then
				inst:Destroy()
			end
		end
	end
	if not active or not character.Parent then
		return
	end
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end

	local col = color or GameConfig.Colors.KiCyan
	local a0 = Instance.new("Attachment")
	a0.Name = "FlightTrailA0"
	a0.Position = Vector3.new(-0.85, 0.4, 0.5)
	a0.Parent = hrp

	local a1 = Instance.new("Attachment")
	a1.Name = "FlightTrailA1"
	a1.Position = Vector3.new(0.85, -0.4, 0.5)
	a1.Parent = hrp

	local trail = Instance.new("Trail")
	trail.Name = "DBZ_FlightTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.3, col),
		ColorSequenceKeypoint.new(1, col),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Lifetime = 0.28
	trail.MinLength = 0.2
	trail.LightEmission = 0.85
	trail.FaceCamera = true
	trail.Parent = hrp

	_flightTrails[character] = { a0, a1, trail }
end

return MovementVFX
