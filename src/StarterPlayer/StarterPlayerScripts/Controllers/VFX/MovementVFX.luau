--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/MovementVFX.luau
-- Efectos de movilidad y entrenamiento fisico: clones Zanzoken y pulso de Vitalidad.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GameConfig"))
local VFXPrimitives = require(script.Parent:WaitForChild("VFXPrimitives"))

local MovementVFX = {}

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

return MovementVFX
