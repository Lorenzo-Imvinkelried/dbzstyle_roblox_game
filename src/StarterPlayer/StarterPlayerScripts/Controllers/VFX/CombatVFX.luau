--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/CombatVFX.luau
-- Efectos de combate escalados por Nivel de Poder (golpes, Ondas de Ki y explosiones).

local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local VFXPrimitives = require(script.Parent:WaitForChild("VFXPrimitives"))

local CombatVFX = {}

function CombatVFX.SpawnPunchImpact(position: Vector3, color: Color3, heavy: boolean, powerScale: number?)
	local pScale = math.clamp(powerScale or 1.0, 1.0, 2.8)
	local scale = (if heavy then 1.55 else 1.0) * (0.75 + pScale * 0.35)

	local core = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(0.8, 0.8, 0.8) * scale, Color3.new(1, 1, 1), 0.1)
	core.CFrame = CFrame.new(position)
	Debris:AddItem(core, 0.22)
	TweenService:Create(core, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(3.6, 3.6, 3.6) * scale,
		Transparency = 1,
	}):Play()

	local ring = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.18, 1.2 * scale, 1.2 * scale), color, 0.15)
	ring.CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
	Debris:AddItem(ring, 0.30)
	TweenService:Create(ring, TweenInfo.new(0.26, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.06, 6.2 * scale, 6.2 * scale),
		Transparency = 1,
	}):Play()

	local sparkCount = math.min(if heavy then 9 else 5, 10)
	for _ = 1, sparkCount do
		local dir = Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5).Unit
		local spark = VFXPrimitives.MakeNeonPart(Enum.PartType.Block, Vector3.new(0.16, 0.16, 1.1 * scale), color, 0)
		spark.CFrame = CFrame.lookAt(position, position + dir)
		Debris:AddItem(spark, 0.28)
		local targetPos = position + dir * (math.random(3, 6) * scale)
		TweenService:Create(spark, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.lookAt(targetPos, targetPos + dir),
			Size = Vector3.new(0.05, 0.05, 0.2),
			Transparency = 1,
		}):Play()
	end
end

function CombatVFX.SpawnKiExplosion(position: Vector3, color: Color3, powerScale: number?)
	local pScale = math.clamp(powerScale or 1.0, 1.0, 3.0)
	local s = 0.75 + pScale * 0.42

	local flash = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(1.8, 1.8, 1.8) * s, Color3.new(1, 1, 1), 0.05)
	flash.CFrame = CFrame.new(position)
	Debris:AddItem(flash, 0.28)

	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.min(24 * s, 52)
	light.Brightness = math.min(5.5 * s, 10)
	light.Parent = flash

	TweenService:Create(flash, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(9.5, 9.5, 9.5) * s,
		Transparency = 1,
	}):Play()
	TweenService:Create(light, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
	}):Play()

	local sphere = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(2.4, 2.4, 2.4) * s, color, 0.1)
	sphere.CFrame = CFrame.new(position)
	Debris:AddItem(sphere, 0.44)
	TweenService:Create(sphere, TweenInfo.new(0.38, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(14.5, 14.5, 14.5) * s,
		Transparency = 1,
	}):Play()

	for i = 1, 2 do
		local shock = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.26, 2.0 * s, 2.0 * s), color, 0.12)
		shock.CFrame = CFrame.new(position) * CFrame.Angles(math.rad(i * 45), math.rad(i * 60), math.rad(90))
		Debris:AddItem(shock, 0.42)
		TweenService:Create(shock, TweenInfo.new(0.36, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.06, 16.0 * s, 16.0 * s),
			Transparency = 1,
		}):Play()
	end

	CombatVFX.SpawnPunchImpact(position, color, true, pScale)
end

function CombatVFX.SpawnKiBlastVisual(origin: Vector3, targetPos: Vector3, color: Color3, duration: number, powerScale: number?)
	local pScale = math.clamp(powerScale or 1.0, 1.0, 2.8)
	local orbScale = 0.78 + pScale * 0.32

	local orb = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(1.8, 1.8, 1.8) * orbScale, color, 0.05)
	orb.CFrame = CFrame.new(origin)

	local core = Instance.new("Part")
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(1.0, 1.0, 1.0) * orbScale
	core.Color = Color3.new(1, 1, 1)
	core.Material = Enum.Material.Neon
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.CFrame = CFrame.new(origin)
	core.Parent = orb

	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.min(18 * orbScale, 36)
	light.Brightness = 3.2
	light.Parent = orb

	local att0 = Instance.new("Attachment")
	att0.Position = Vector3.new(0, 0.6 * orbScale, 0)
	att0.Parent = orb
	local att1 = Instance.new("Attachment")
	att1.Position = Vector3.new(0, -0.6 * orbScale, 0)
	att1.Parent = orb

	local trail = Instance.new("Trail")
	trail.Attachment0 = att0
	trail.Attachment1 = att1
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	trail.Lifetime = 0.25
	trail.LightEmission = 1
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Parent = orb

	local travelTime = math.max(duration, 0.06)
	Debris:AddItem(orb, travelTime + 0.5)
	local startTime = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if not orb.Parent then
			conn:Disconnect()
			return
		end
		local alpha = math.clamp((os.clock() - startTime) / travelTime, 0, 1)
		local curPos = origin:Lerp(targetPos, alpha)
		orb.CFrame = CFrame.new(curPos)
		core.CFrame = CFrame.new(curPos)
		if alpha >= 1 then
			conn:Disconnect()
			orb:Destroy()
			CombatVFX.SpawnKiExplosion(targetPos, color, pScale)
		end
	end)
end

function CombatVFX.SpawnBossRing(position: Vector3, color: Color3, radius: number, isTelegraph: boolean)
	local startDia = if isTelegraph then radius * 2.0 else 4.0
	local endDia = if isTelegraph then 4.5 else radius * 2.15
	local dur = if isTelegraph then 0.65 else 0.45

	local ring = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.32, startDia, startDia), color, if isTelegraph then 0.42 else 0.12)
	ring.CFrame = CFrame.new(position - Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	Debris:AddItem(ring, dur + 0.08)
	TweenService:Create(ring, TweenInfo.new(dur, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.10, endDia, endDia),
		Transparency = 1,
	}):Play()

	if not isTelegraph then
		CombatVFX.SpawnKiExplosion(position, color, 2.2)
	end
end

return CombatVFX
