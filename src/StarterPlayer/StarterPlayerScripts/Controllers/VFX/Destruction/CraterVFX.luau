--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/Destruction/CraterVFX.luau
-- Crateres 3D en suelo/montana: fusion natural sin z-fighting, poda de bordes internos,
-- refresco de vida al cargar Ki y presupuesto FIFO global.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GameConfig"))
local VFXPrimitives = require(script.Parent.Parent:WaitForChild("VFXPrimitives"))
local DebrisPool = require(script.Parent:WaitForChild("DebrisPool"))
local SurfaceResolver = require(script.Parent:WaitForChild("SurfaceResolver"))

local CraterVFX = {}

type CraterRecord = {
	Model: Model,
	Position: Vector3,
	Normal: Vector3,
	Radius: number,
	Ember: Part,
	RimRocks: { Part },
	ExpiresAt: number,
}

local _activeCraters: { CraterRecord } = {}
local _craterLayerIndex = 0

local function removeCraterRecord(rec: CraterRecord)
	local idx = table.find(_activeCraters, rec)
	if idx then
		table.remove(_activeCraters, idx)
	end
	if not rec.Model.Parent then
		return
	end
	for _, desc in ipairs(rec.Model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.CanCollide = false
			TweenService:Create(desc, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Transparency = 1,
			}):Play()
		end
	end
	Debris:AddItem(rec.Model, 0.72)
end

local function scheduleExpiry(rec: CraterRecord)
	local waitSec = math.max(0.2, rec.ExpiresAt - os.clock())
	task.delay(waitSec, function()
		if not rec.Model.Parent then
			return
		end
		if os.clock() + 0.05 < rec.ExpiresAt then
			scheduleExpiry(rec)
			return
		end
		removeCraterRecord(rec)
	end)
end

function CraterVFX.ClearNear(center: Vector3, radius: number)
	for i = #_activeCraters, 1, -1 do
		local rec = _activeCraters[i]
		if (rec.Position - center).Magnitude <= radius then
			removeCraterRecord(rec)
		end
	end
end

function CraterVFX.PulseChargeGround(position: Vector3, power: number, color: Color3)
	local surfPos, surfNormal, surfColor, surfMat = SurfaceResolver.Resolve(position, nil, false)
	if not surfPos or not surfNormal or not surfColor or not surfMat then
		return
	end

	local cfg = GameConfig.Destruction
	for i = #_activeCraters, 1, -1 do
		local rec = _activeCraters[i]
		if not rec.Model.Parent then
			table.remove(_activeCraters, i)
		elseif rec.Normal.Y > 0.7 and (rec.Position - surfPos).Magnitude <= cfg.CraterSameSpotDist * 1.4 then
			rec.ExpiresAt = os.clock() + cfg.CraterLifetime
			if rec.Ember.Parent then
				rec.Ember.Color = color
				rec.Ember.Transparency = 0.52
				TweenService:Create(rec.Ember, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Transparency = 1,
				}):Play()
			end
			break
		end
	end

	local rimMat = if surfMat == Enum.Material.Grass then Enum.Material.Slate else surfMat
	local rimCol = surfColor:Lerp(Color3.fromRGB(95, 90, 82), 0.45)
	local chunkCount = math.clamp(math.floor(2 + power * 1.1), 2, 4)
	DebrisPool.SpawnSurfaceBurst(surfPos, surfNormal, Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), rimCol, rimMat, math.clamp(power, 0.6, 1.5), chunkCount)
end

function CraterVFX.Spawn(
	position: Vector3,
	normalHint: Vector3?,
	allowWallCrater: boolean,
	radius: number,
	power: number,
	color: Color3
)
	local cfg = GameConfig.Destruction
	local surfPos, surfNormal, surfColor, surfMat = SurfaceResolver.Resolve(position, normalHint, allowWallCrater)
	if not surfPos or not surfNormal or not surfColor or not surfMat then
		return
	end

	local clampedRadius = math.clamp(radius, 3.2, GameConfig.PowerScaling.MaxCraterRadius)
	local upHint = if math.abs(surfNormal.Y) > 0.98 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
	local basisCF = CFrame.lookAt(surfPos, surfPos + surfNormal, upHint)
	local rimMat = if surfMat == Enum.Material.Grass then Enum.Material.Slate else surfMat
	local rimCol = surfColor:Lerp(Color3.fromRGB(92, 88, 82), 0.45)

	local overlappingSamePlane: { CraterRecord } = {}
	for i = #_activeCraters, 1, -1 do
		local existing = _activeCraters[i]
		if not existing.Model.Parent then
			table.remove(_activeCraters, i)
		elseif existing.Normal:Dot(surfNormal) > 0.7 then
			local dist = (existing.Position - surfPos).Magnitude
			if dist <= cfg.CraterSameSpotDist then
				if clampedRadius > existing.Radius * cfg.CraterReplaceRatio then
					removeCraterRecord(existing)
				else
					existing.ExpiresAt = os.clock() + cfg.CraterLifetime
					if existing.Ember.Parent then
						existing.Ember.Color = color
						existing.Ember.Transparency = 0.25
						TweenService:Create(existing.Ember, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Transparency = 1,
						}):Play()
					end
					DebrisPool.SpawnSurfaceBurst(surfPos, surfNormal, basisCF.RightVector, basisCF.UpVector, rimCol, rimMat, power * 0.75, nil)
					return
				end
			elseif dist < (existing.Radius + clampedRadius) * 0.75 then
				table.insert(overlappingSamePlane, existing)
			end
		end
	end

	local newInnerClear = clampedRadius * 0.62
	for _, other in ipairs(overlappingSamePlane) do
		for j = #other.RimRocks, 1, -1 do
			local oldRock = other.RimRocks[j]
			if not oldRock.Parent then
				table.remove(other.RimRocks, j)
			elseif (oldRock.Position - surfPos).Magnitude < newInnerClear then
				oldRock:Destroy()
				table.remove(other.RimRocks, j)
			end
		end
	end

	_craterLayerIndex = (_craterLayerIndex + 1) % cfg.CraterLayerSlots
	local layerLift = 0.065 + _craterLayerIndex * cfg.CraterLayerStep

	local crater = Instance.new("Model")
	crater.Name = "DBZ_Crater"
	crater.Parent = VFXPrimitives.GetFolder()

	local scorch = Instance.new("Part")
	scorch.Shape = Enum.PartType.Cylinder
	scorch.Size = Vector3.new(0.14, clampedRadius * 1.4, clampedRadius * 1.4)
	scorch.Color = Color3.fromRGB(34, 32, 30)
	scorch.Material = Enum.Material.Slate
	scorch.Anchored = true
	scorch.CanCollide = false
	scorch.CanQuery = false
	scorch.CanTouch = false
	scorch.CastShadow = false
	scorch.CFrame = basisCF * CFrame.new(0, 0, -layerLift) * CFrame.Angles(0, math.rad(90), 0)
	scorch.Parent = crater

	local ember = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.16, clampedRadius * 0.85, clampedRadius * 0.85), color, 0.25)
	ember.CFrame = basisCF * CFrame.new(0, 0, -(layerLift + 0.035)) * CFrame.Angles(0, math.rad(90), 0)
	ember.Parent = crater
	TweenService:Create(ember, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
	}):Play()

	local rimCount = math.clamp(math.floor(clampedRadius * 0.85), 6, 14)
	local rimRadius = clampedRadius * 0.66
	local rimRocks: { Part } = {}
	for i = 1, rimCount do
		local ang = (i / rimCount) * math.pi * 2 + (math.random() - 0.5) * 0.2
		local tang = basisCF.RightVector * math.cos(ang) + basisCF.UpVector * math.sin(ang)
		local rockSize = Vector3.new(
			1.2 + math.random() * (clampedRadius * 0.14),
			0.75 + math.random() * (clampedRadius * 0.12),
			1.45 + math.random() * (clampedRadius * 0.15)
		)
		local pos = surfPos + tang * rimRadius + surfNormal * (rockSize.Y * 0.28)

		local insideNeighborPit = false
		for _, other in ipairs(overlappingSamePlane) do
			if (pos - other.Position).Magnitude < other.Radius * 0.58 then
				insideNeighborPit = true
				break
			end
		end

		if not insideNeighborPit then
			local rock = Instance.new("Part")
			rock.Size = rockSize
			rock.Color = rimCol
			rock.Material = rimMat
			rock.Anchored = true
			rock.CanCollide = false
			rock.CanQuery = false
			rock.CanTouch = false
			rock.CastShadow = false
			rock.CFrame = CFrame.lookAt(pos, pos + tang, surfNormal) * CFrame.Angles(math.rad(-26 - math.random() * 14), 0, (math.random() - 0.5) * 0.3)
			rock.Parent = crater
			table.insert(rimRocks, rock)
		end
	end

	DebrisPool.SpawnSurfaceBurst(surfPos, surfNormal, basisCF.RightVector, basisCF.UpVector, rimCol, rimMat, power, nil)

	local record: CraterRecord = {
		Model = crater,
		Position = surfPos,
		Normal = surfNormal,
		Radius = clampedRadius,
		Ember = ember,
		RimRocks = rimRocks,
		ExpiresAt = os.clock() + cfg.CraterLifetime,
	}
	table.insert(_activeCraters, record)
	while #_activeCraters > cfg.MaxActiveCraters do
		removeCraterRecord(_activeCraters[1])
	end

	scheduleExpiry(record)
end

return CraterVFX
