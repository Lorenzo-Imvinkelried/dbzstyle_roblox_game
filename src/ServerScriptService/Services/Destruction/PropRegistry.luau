--!strict
-- ServerScriptService/Services/Destruction/PropRegistry.luau
-- Registro de objetos destructibles del mapa (Trees, Boulders, Mountains) y ciclo de regeneracion.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local PropRegistry = {}

export type PropKind = "Tree" | "Boulder" | "Mountain"

export type PropRecord = {
	Model: Model,
	Kind: PropKind,
	Position: Vector3,
	BoundsSize: Vector3,
	MainColor: Color3,
	BreakableParts: { BasePart },
	Destroyed: boolean,
	HitsTaken: number,
	CurrentHP: number,
	MaxHP: number,
}

local _all: { PropRecord } = {}
local _mountains: { PropRecord } = {}
local _byModel: { [Model]: PropRecord } = {}

local function setPartsBroken(parts: { BasePart }, broken: boolean)
	for _, part in ipairs(parts) do
		if part.Parent then
			part.Transparency = if broken then 1 else 0
			part.CanCollide = not broken
			part.CanQuery = not broken
		end
	end
end

local function registerFolder(folder: Instance?, kind: PropKind)
	if not folder then
		return
	end
	local maxMountainHP = GameConfig.Destruction.MountainMaxHP
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") then
			local bbCF, bbSize = child:GetBoundingBox()
			local firstPart = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
			if firstPart then
				local breakables: { BasePart } = {}
				for _, desc in ipairs(child:GetDescendants()) do
					if desc:IsA("BasePart") and not (kind == "Tree" and desc.Name == "Stump") then
						table.insert(breakables, desc)
					end
				end
				local rec: PropRecord = {
					Model = child,
					Kind = kind,
					Position = if kind == "Mountain" then bbCF.Position else firstPart.Position,
					BoundsSize = bbSize,
					MainColor = firstPart.Color,
					BreakableParts = breakables,
					Destroyed = false,
					HitsTaken = 0,
					CurrentHP = if kind == "Mountain" then maxMountainHP else 1,
					MaxHP = if kind == "Mountain" then maxMountainHP else 1,
				}
				table.insert(_all, rec)
				_byModel[child] = rec
				if kind == "Mountain" then
					table.insert(_mountains, rec)
				end
			end
		end
	end
end

function PropRegistry.ScanWorkspace()
	table.clear(_all)
	table.clear(_mountains)
	table.clear(_byModel)

	local cfg = GameConfig.Arena
	local arena = workspace:FindFirstChild(cfg.FolderName)
	local dest = arena and arena:FindFirstChild(cfg.DestructiblesFolderName)
	if not dest then
		return
	end
	registerFolder(dest:FindFirstChild(cfg.TreesFolderName), "Tree")
	registerFolder(dest:FindFirstChild(cfg.BouldersFolderName), "Boulder")
	-- Las Montanas ahora son gestionadas por VoxelWorld (subdivision Lazy Voxel 4x4x4)
end

function PropRegistry.GetAll(): { PropRecord }
	return _all
end

function PropRegistry.GetMountains(): { PropRecord }
	return _mountains
end

function PropRegistry.GetByModel(model: Model?): PropRecord?
	return if model then _byModel[model] else nil
end

local function computePartsBounds(parts: { BasePart }, fallbackPos: Vector3, fallbackSize: Vector3): (Vector3, Vector3)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local found = false
	for _, part in ipairs(parts) do
		if part.Parent then
			found = true
			local p = part.Position
			local half = part.Size * 0.5
			minX = math.min(minX, p.X - half.X)
			minY = math.min(minY, p.Y - half.Y)
			minZ = math.min(minZ, p.Z - half.Z)
			maxX = math.max(maxX, p.X + half.X)
			maxY = math.max(maxY, p.Y + half.Y)
			maxZ = math.max(maxZ, p.Z + half.Z)
		end
	end
	if not found then
		local half = fallbackSize * 0.5
		return fallbackPos - half, fallbackPos + half
	end
	return Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ)
end

-- Eleva de forma segura a jugadores y enemigos que esten debajo o dentro de una montana/roca al regenerarse
local function evacuateIntersectingEntities(record: PropRecord)
	if record.Kind == "Tree" then
		return
	end
	local minV, maxV = computePartsBounds(record.BreakableParts, record.Position, record.BoundsSize)
	local padXZ = 3.2
	local safeY = maxV.Y + 4.5

	local function liftModelIfInside(model: Model?)
		if not model or not model.Parent then
			return
		end
		local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			return
		end
		local pos = hrp.Position
		if
			pos.X >= (minV.X - padXZ) and pos.X <= (maxV.X + padXZ)
			and pos.Z >= (minV.Z - padXZ) and pos.Z <= (maxV.Z + padXZ)
			and pos.Y >= (minV.Y - 4.0) and pos.Y <= (maxV.Y + 3.5)
		then
			hrp.CFrame = CFrame.new(pos.X, safeY, pos.Z) * hrp.CFrame.Rotation
			hrp.AssemblyLinearVelocity = Vector3.new(0, 10, 0)
		end
	end

	for _, player in ipairs(Players:GetPlayers()) do
		liftModelIfInside(player.Character)
	end
	local arena = workspace:FindFirstChild(GameConfig.Arena.FolderName)
	local enemiesFolder = arena and arena:FindFirstChild(GameConfig.Arena.EnemiesFolderName)
	if enemiesFolder then
		for _, child in ipairs(enemiesFolder:GetChildren()) do
			if child:IsA("Model") then
				liftModelIfInside(child)
			end
		end
	end
end

function PropRegistry.MarkBroken(record: PropRecord, regenDelay: number, onRegrown: (PropRecord) -> ())
	record.Destroyed = true
	record.HitsTaken = 0
	record.CurrentHP = 0
	setPartsBroken(record.BreakableParts, true)

	task.delay(regenDelay, function()
		if not record.Model.Parent then
			return
		end
		evacuateIntersectingEntities(record)
		setPartsBroken(record.BreakableParts, false)
		-- Segunda pasada en el siguiente paso por si alguien entro justo en el frame de regeneracion
		task.defer(function()
			if record.Model.Parent and not record.Destroyed then
				evacuateIntersectingEntities(record)
			end
		end)
		record.Destroyed = false
		record.HitsTaken = 0
		record.CurrentHP = record.MaxHP
		onRegrown(record)
	end)
end

function PropRegistry.CollectInBlast(
	position: Vector3,
	clampedRadius: number,
	power: number,
	onRegrown: (PropRecord) -> ()
): ({ Model }, { Model }, { Types.SwayItem })
	local cfg = GameConfig.Destruction
	local outerMargin = cfg.TreeBendOuterMargin * math.clamp(power, 1.0, 3.8)
	local swayOuterRadius = clampedRadius + outerMargin

	local brokenTrees: { Model } = {}
	local shatteredBoulders: { Model } = {}
	local swayTrees: { Types.SwayItem } = {}

	for _, record in ipairs(_all) do
		if not record.Destroyed and record.Model.Parent then
			local propCenter = record.Position + Vector3.new(0, record.BoundsSize.Y * 0.35, 0)
			local delta3D = propCenter - position
			local dist3D = delta3D.Magnitude
			local vertDist = math.abs(delta3D.Y)
			local breakRange = clampedRadius + math.max(record.BoundsSize.X, record.BoundsSize.Z) * 0.25
			if dist3D <= breakRange then
				PropRegistry.MarkBroken(record, cfg.PropRegenTime, onRegrown)
				if record.Kind == "Tree" then
					table.insert(brokenTrees, record.Model)
				else
					table.insert(shatteredBoulders, record.Model)
				end
			elseif record.Kind == "Tree" and dist3D <= swayOuterRadius and vertDist <= math.min(swayOuterRadius * 0.72, 42) then
				local falloff = 1 - ((dist3D - clampedRadius) / math.max(outerMargin, 1))
				table.insert(swayTrees, {
					Model = record.Model,
					Intensity = math.clamp(falloff * power, 0.3, 2.8),
				})
			end
		end
	end

	return brokenTrees, shatteredBoulders, swayTrees
end

function PropRegistry.CollectInMelee(
	origin: Vector3,
	lookUnit: Vector3,
	reach: number,
	powerScale: number,
	oneShot: boolean,
	onRegrown: (PropRecord) -> ()
): ({ Model }, { Model }, { Types.SwayItem }, Vector3?)
	local cfg = GameConfig.Destruction
	local brokenTrees: { Model } = {}
	local shatteredBoulders: { Model } = {}
	local swayTrees: { Types.SwayItem } = {}
	local struckPos: Vector3? = nil

	for _, record in ipairs(_all) do
		if not record.Destroyed and record.Model.Parent then
			local toProp = record.Position - origin
			local flatVec = Vector3.new(toProp.X, 0, toProp.Z)
			local dist = flatVec.Magnitude
			local maxVert = record.BoundsSize.Y * 0.65 + 6.5
			if dist <= reach and math.abs(toProp.Y) <= maxVert then
				local dot = if dist > 0.01 then flatVec.Unit:Dot(lookUnit) else 1
				if dot > cfg.MeleeMinDot or dist <= cfg.MeleeCloseRange then
					struckPos = struckPos or (record.Position + Vector3.new(0, 2.5, 0))
					record.HitsTaken += 1
					if oneShot or record.HitsTaken >= cfg.MeleeHitsToBreakBase then
						PropRegistry.MarkBroken(record, cfg.PropRegenTime, onRegrown)
						if record.Kind == "Tree" then
							table.insert(brokenTrees, record.Model)
						else
							table.insert(shatteredBoulders, record.Model)
						end
					elseif record.Kind == "Tree" then
						table.insert(swayTrees, {
							Model = record.Model,
							Intensity = math.clamp(0.95 * powerScale, 0.8, 1.8),
						})
					end
				end
			end
		end
	end

	return brokenTrees, shatteredBoulders, swayTrees, struckPos
end

function PropRegistry.CollectTreesInWind(position: Vector3, radius: number, intensity: number): { Types.SwayItem }
	local swayTrees: { Types.SwayItem } = {}
	local maxVertWind = math.min(radius * 0.68, 40)
	for _, record in ipairs(_all) do
		if record.Kind == "Tree" and not record.Destroyed and record.Model.Parent then
			local treeCenter = record.Position + Vector3.new(0, record.BoundsSize.Y * 0.35, 0)
			local delta3D = treeCenter - position
			local dist3D = delta3D.Magnitude
			local vertDist = math.abs(delta3D.Y)
			if dist3D <= radius and vertDist <= maxVertWind then
				local falloff = math.clamp(1 - (dist3D / math.max(radius, 1)), 0.20, 1)
				local vertFalloff = math.clamp(1 - (vertDist / math.max(maxVertWind, 1)) * 0.65, 0.25, 1)
				table.insert(swayTrees, {
					Model = record.Model,
					Intensity = math.clamp(intensity * falloff * vertFalloff, 0.22, 2.8),
				})
			end
		end
	end
	return swayTrees
end

return PropRegistry
