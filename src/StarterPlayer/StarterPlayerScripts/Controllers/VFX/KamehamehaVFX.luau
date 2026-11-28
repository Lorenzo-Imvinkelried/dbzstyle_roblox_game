--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/KamehamehaVFX.luau
-- Efectos visuales del Kamehameha: esfera de carga creciente entre las manos,
-- rayo de plasma con nucleo blanco, anillos de choque y explosiones por cada enemigo golpeado.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local VFXPrimitives = require(script.Parent:WaitForChild("VFXPrimitives"))
local CombatVFX = require(script.Parent:WaitForChild("CombatVFX"))

local KamehamehaVFX = {}

local _chargeJanitors: { [Model]: Janitor.JanitorObject } = {}

local function spawnIntakeSpark(targetPos: Vector3, color: Color3, radius: number)
	local dir = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
	if dir.Magnitude < 0.05 then
		dir = Vector3.new(1, 0, 0)
	else
		dir = dir.Unit
	end
	local startPos = targetPos + dir * (radius * 2.4 + 2.8)
	local spark = VFXPrimitives.MakeNeonPart(Enum.PartType.Block, Vector3.new(0.14, 0.14, 1.3), color, 0.1)
	spark.CFrame = CFrame.lookAt(startPos, targetPos)
	Debris:AddItem(spark, 0.24)
	TweenService:Create(spark, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = CFrame.lookAt(targetPos, targetPos - dir),
		Size = Vector3.new(0.04, 0.04, 0.2),
		Transparency = 1,
	}):Play()
end

function KamehamehaVFX.StartCharge(
	character: Model,
	color: Color3,
	coreColor: Color3,
	maxChargeTime: number,
	powerScale: number?
)
	KamehamehaVFX.StopCharge(character)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end

	local j = Janitor.new()
	_chargeJanitors[character] = j

	local pScale = math.clamp(powerScale or 1.0, 1.0, 3.0)
	local scaleBoost = 0.85 + pScale * 0.22
	local folder = VFXPrimitives.GetFolder()

	local outer = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(0.6, 0.6, 0.6), color, 0.14)
	outer.Name = "KameChargeOuter"
	outer.Parent = folder
	j:Add(outer)

	local core = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(0.32, 0.32, 0.32), coreColor, 0.02)
	core.Name = "KameChargeCore"
	core.Parent = folder
	j:Add(core)

	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 12
	light.Brightness = 2.4
	light.Parent = outer

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(coreColor, color)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.6, 0.65),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	emitter.Transparency = NumberSequence.new(0.15, 1)
	emitter.Lifetime = NumberRange.new(0.22, 0.42)
	emitter.Rate = 36
	emitter.Speed = NumberRange.new(4, 10)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.LightEmission = 1
	emitter.Parent = outer

	local startTime = os.clock()
	local lastSpark = 0
	local lastRing = 0
	local dur = math.max(maxChargeTime, 0.5)

	j:Add(RunService.RenderStepped:Connect(function()
		if not character.Parent or not hrp.Parent then
			KamehamehaVFX.StopCharge(character)
			return
		end
		local now = os.clock()
		local elapsed = now - startTime
		local frac = math.clamp(elapsed / dur, 0, 1)
		local pulse = 1 + math.sin(elapsed * 26) * (0.06 + frac * 0.05)

		-- Crece desde 0.55 hasta ~3.6 studs segun cuanto mantengas cargado
		local outerDia = (0.55 + frac * 3.05) * scaleBoost * pulse
		local coreDia = outerDia * 0.56
		local orbPos = (hrp.CFrame * CFrame.new(1.15, -0.15, 0.55)).Position

		outer.Size = Vector3.new(outerDia, outerDia, outerDia)
		outer.CFrame = CFrame.new(orbPos)
		core.Size = Vector3.new(coreDia, coreDia, coreDia)
		core.CFrame = CFrame.new(orbPos)
		light.Range = 12 + frac * 24
		light.Brightness = 2.2 + frac * 4.5
		emitter.Rate = 28 + frac * 42

		if now - lastSpark >= (0.12 - frac * 0.06) then
			lastSpark = now
			spawnIntakeSpark(orbPos, color, outerDia * 0.5)
		end
		if now - lastRing >= 0.34 then
			lastRing = now
			local ring = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.14, 2.2, 2.2), color, 0.25)
			ring.CFrame = CFrame.new(hrp.Position - Vector3.new(0, 2.7, 0)) * CFrame.Angles(0, 0, math.rad(90))
			Debris:AddItem(ring, 0.42)
			local endDia = (8.5 + frac * 11.0) * scaleBoost
			TweenService:Create(ring, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.05, endDia, endDia),
				Transparency = 1,
			}):Play()
		end
	end))

	j:Add(character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			KamehamehaVFX.StopCharge(character)
		end
	end))
end

function KamehamehaVFX.StopCharge(character: Model)
	local existing = _chargeJanitors[character]
	if existing then
		_chargeJanitors[character] = nil
		existing:Destroy()
	end
end

function KamehamehaVFX.SpawnBeam(
	origin: Vector3,
	endPos: Vector3,
	beamRadius: number,
	blastRadius: number,
	chargeRatio: number,
	color: Color3,
	coreColor: Color3,
	powerScale: number?,
	explodedTargets: { Vector3 }?
)
	local vec = endPos - origin
	local length = math.max(vec.Magnitude, 6)
	local mid = (origin + endPos) * 0.5
	local beamCF = CFrame.lookAt(mid, endPos) * CFrame.Angles(0, math.rad(90), 0)
	local holdTime = 0.28 + chargeRatio * 0.36
	local fadeTime = 0.36 + chargeRatio * 0.22
	local dia = beamRadius * 2.0
	local coreDia = dia * 0.56

	-- 1) Destello en las manos (Muzzle Flare)
	local muzzle = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(dia * 0.7, dia * 0.7, dia * 0.7), coreColor, 0.04)
	muzzle.CFrame = CFrame.new(origin)
	Debris:AddItem(muzzle, holdTime + fadeTime + 0.1)
	TweenService:Create(muzzle, TweenInfo.new(0.12, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(dia * 1.45, dia * 1.45, dia * 1.45),
	}):Play()

	-- 2) Cilindro exterior de plasma + nucleo blanco brillante
	local outerBeam = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(length, dia * 0.25, dia * 0.25), color, 0.14)
	outerBeam.CFrame = beamCF
	Debris:AddItem(outerBeam, holdTime + fadeTime + 0.12)

	local coreBeam = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(length, coreDia * 0.25, coreDia * 0.25), coreColor, 0.02)
	coreBeam.CFrame = beamCF
	Debris:AddItem(coreBeam, holdTime + fadeTime + 0.12)

	TweenService:Create(outerBeam, TweenInfo.new(0.11, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(length, dia * 1.15, dia * 1.15),
	}):Play()
	TweenService:Create(coreBeam, TweenInfo.new(0.11, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(length, coreDia * 1.1, coreDia * 1.1),
	}):Play()

	task.delay(holdTime, function()
		if outerBeam.Parent then
			TweenService:Create(outerBeam, TweenInfo.new(fadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Size = Vector3.new(length, 0.15, 0.15),
				Transparency = 1,
			}):Play()
		end
		if coreBeam.Parent then
			TweenService:Create(coreBeam, TweenInfo.new(fadeTime * 0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Size = Vector3.new(length, 0.08, 0.08),
				Transparency = 1,
			}):Play()
		end
		if muzzle.Parent then
			TweenService:Create(muzzle, TweenInfo.new(fadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Size = Vector3.new(0.2, 0.2, 0.2),
				Transparency = 1,
			}):Play()
		end
	end)

	-- 3) Anillos de energia viajando a lo largo del rayo
	local ringCount = math.clamp(math.floor(4 + chargeRatio * 4), 4, 8)
	for i = 1, ringCount do
		local fracStart = (i - 1) / ringCount * 0.55
		local startPt = origin:Lerp(endPos, fracStart)
		local endPt = origin:Lerp(endPos, math.min(1, fracStart + 0.45))
		local ring = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.32, dia * 1.25, dia * 1.25), color, 0.15)
		ring.CFrame = CFrame.lookAt(startPt, endPos) * CFrame.Angles(0, math.rad(90), 0)
		Debris:AddItem(ring, holdTime + 0.2)
		TweenService:Create(ring, TweenInfo.new(holdTime + 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.lookAt(endPt, endPos + vec.Unit) * CFrame.Angles(0, math.rad(90), 0),
			Size = Vector3.new(0.10, dia * 1.9, dia * 1.9),
			Transparency = 1,
		}):Play()
	end

	-- 4) Explosion final masiva en el punto de impacto
	local expScale = math.clamp(0.95 + chargeRatio * 1.75 + (blastRadius / 28) * 0.6, 1.0, 3.4)
	CombatVFX.SpawnKiExplosion(endPos, color, expScale)

	local megaDome = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(dia, dia, dia), color, 0.12)
	megaDome.CFrame = CFrame.new(endPos)
	Debris:AddItem(megaDome, 0.62)
	TweenService:Create(megaDome, TweenInfo.new(0.56, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(blastRadius * 1.75, blastRadius * 1.75, blastRadius * 1.75),
		Transparency = 1,
	}):Play()

	-- 5) Explosiones individuales sobre cada enemigo/dummy alcanzado por el rayo
	if explodedTargets then
		local maxTargetBlasts = math.min(#explodedTargets, 8)
		local targetScale = 1.05 + chargeRatio * 1.35 * math.min(powerScale or 1, 2.2) * 0.6
		for i = 1, maxTargetBlasts do
			local tPos = explodedTargets[i]
			if typeof(tPos) == "Vector3" then
				CombatVFX.SpawnKiExplosion(tPos, color, math.clamp(targetScale, 1.0, 2.6))
			end
		end
	end
end

function KamehamehaVFX.SpawnDetonation(
	position: Vector3,
	radius: number,
	chargeRatio: number,
	color: Color3,
	coreColor: Color3,
	powerScale: number?,
	explodedTargets: { Vector3 }?
)
	local s = math.clamp(1.1 + chargeRatio * 1.85 + (radius / 26) * 0.55, 1.1, 3.5)
	CombatVFX.SpawnKiExplosion(position, color, s)

	local coreFlash = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(2.2, 2.2, 2.2), coreColor, 0.02)
	coreFlash.CFrame = CFrame.new(position)
	Debris:AddItem(coreFlash, 0.55)
	TweenService:Create(coreFlash, TweenInfo.new(0.48, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(radius * 1.35, radius * 1.35, radius * 1.35),
		Transparency = 1,
	}):Play()

	local dome = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(3.0, 3.0, 3.0), color, 0.12)
	dome.CFrame = CFrame.new(position)
	Debris:AddItem(dome, 0.68)
	TweenService:Create(dome, TweenInfo.new(0.62, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(radius * 1.95, radius * 1.95, radius * 1.95),
		Transparency = 1,
	}):Play()

	for i = 1, 3 do
		local ring = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.35, 3.5, 3.5), color, 0.1)
		ring.CFrame = CFrame.new(position) * CFrame.Angles(math.rad(i * 55), math.rad(i * 40), math.rad(90))
		Debris:AddItem(ring, 0.62)
		TweenService:Create(ring, TweenInfo.new(0.56, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.08, radius * 2.15, radius * 2.15),
			Transparency = 1,
		}):Play()
	end

	if explodedTargets then
		local maxTargetBlasts = math.min(#explodedTargets, 8)
		local targetScale = 1.0 + chargeRatio * 1.2 * math.min(powerScale or 1, 2.2) * 0.6
		for i = 1, maxTargetBlasts do
			local tPos = explodedTargets[i]
			if typeof(tPos) == "Vector3" then
				CombatVFX.SpawnKiExplosion(tPos, color, math.clamp(targetScale, 1.0, 2.4))
			end
		end
	end
end

return KamehamehaVFX
