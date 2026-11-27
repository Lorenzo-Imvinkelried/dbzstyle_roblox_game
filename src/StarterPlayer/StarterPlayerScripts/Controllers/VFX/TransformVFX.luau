--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/TransformVFX.luau
-- Efectos cinematograficos de Transformacion explosiva y Destransformacion suave por Forma.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local FormsData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("FormsData"))
local VFXPrimitives = require(script.Parent:WaitForChild("VFXPrimitives"))

local TransformVFX = {}

function TransformVFX.SpawnTransformBurst(character: Model, formId: string?, powerScale: number?)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local pScale = math.clamp(powerScale or 1.0, 1.0, 3.0)
	local s = 0.78 + pScale * 0.40
	local form = FormsData.Get(formId)
	local pos = hrp.Position

	local pillar = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(70 * s, 3.8 * s, 3.8 * s), form.PrimaryColor, 0.12)
	pillar.CFrame = CFrame.new(pos + Vector3.new(0, 30 * s, 0)) * CFrame.Angles(0, 0, math.rad(90))
	Debris:AddItem(pillar, 0.72)
	TweenService:Create(pillar, TweenInfo.new(0.65, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(90 * s, 16 * s, 16 * s),
		Transparency = 1,
	}):Play()

	local dome = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(4 * s, 4 * s, 4 * s), form.CoreColor, 0.15)
	dome.CFrame = CFrame.new(pos)
	Debris:AddItem(dome, 0.62)
	TweenService:Create(dome, TweenInfo.new(0.55, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(28 * s, 28 * s, 28 * s),
		Transparency = 1,
	}):Play()

	for i = 1, 2 do
		task.delay((i - 1) * 0.12, function()
			local ring = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.3, 4 * s, 4 * s), form.PrimaryColor, 0.1)
			ring.CFrame = CFrame.new(pos - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
			Debris:AddItem(ring, 0.60)
			TweenService:Create(ring, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.08, (28 + i * 8) * s, (28 + i * 8) * s),
				Transparency = 1,
			}):Play()
		end)
	end
end

function TransformVFX.SpawnDetransformBurst(character: Model, formId: string?, powerScale: number?)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local pScale = math.clamp(powerScale or 1.0, 1.0, 3.0)
	local s = 0.72 + pScale * 0.28
	local form = FormsData.Get(formId)
	local pos = hrp.Position

	local puff = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(2.2 * s, 2.2 * s, 2.2 * s), form.CoreColor, 0.25)
	puff.CFrame = CFrame.new(pos)
	Debris:AddItem(puff, 0.40)
	TweenService:Create(puff, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(10.5 * s, 10.5 * s, 10.5 * s),
		Transparency = 1,
	}):Play()

	local ring = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.18, 2.5 * s, 2.5 * s), form.PrimaryColor, 0.22)
	ring.CFrame = CFrame.new(pos - Vector3.new(0, 2.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
	Debris:AddItem(ring, 0.44)
	TweenService:Create(ring, TweenInfo.new(0.40, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.05, 13.5 * s, 13.5 * s),
		Transparency = 1,
	}):Play()
end

return TransformVFX
