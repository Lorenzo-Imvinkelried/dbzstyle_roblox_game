--!strict
-- ServerScriptService/Services/DestructionService.luau
-- Fachada de destruccion ambiental en servidor: coordina VoxelWorld (suelo y montanas
-- destructibles en bloques 4x4x4 con tuneles reales) + PropRegistry (arboles y rocas).

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))

local DestFolder = script.Parent:WaitForChild("Destruction")
local PropRegistry = require(DestFolder:WaitForChild("PropRegistry"))
local VoxelWorld = require(DestFolder:WaitForChild("VoxelWorld"))

local DestructionService = {}

local _services: Types.ServiceRegistry
local _janitor = Janitor.new()
local _worldDestructionEvent: RemoteEvent

local function notifyRegrown(record: PropRegistry.PropRecord)
	Network.FireNearby(_worldDestructionEvent, record.Position, GameConfig.Multiplayer.VfxMidRange, nil, {
		Kind = "PropRegrow",
		Model = record.Model,
		Position = record.Position,
	})
end

local function collectPropsInBlast(
	position: Vector3,
	clampedRadius: number,
	power: number
): ({ Model }, { Model }, { Types.SwayItem })
	local cfg = GameConfig.Destruction
	local outerMargin = cfg.TreeBendOuterMargin * math.clamp(power, 1.0, 3.8)
	local swayOuterRadius = clampedRadius + outerMargin

	local brokenTrees: { Model } = {}
	local shatteredBoulders: { Model } = {}
	local swayTrees: { Types.SwayItem } = {}

	for _, record in ipairs(PropRegistry.GetAll()) do
		if not record.Destroyed and record.Model.Parent then
			local propCenter = record.Position + Vector3.new(0, record.BoundsSize.Y * 0.35, 0)
			local delta3D = propCenter - position
			local dist3D = delta3D.Magnitude
			local vertDist = math.abs(delta3D.Y)
			local breakRange = clampedRadius + math.max(record.BoundsSize.X, record.BoundsSize.Z) * 0.25
			if dist3D <= breakRange then
				PropRegistry.MarkBroken(record, cfg.PropRegenTime, notifyRegrown)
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

function DestructionService:TriggerBlast(
	position: Vector3,
	radius: number,
	power: number,
	color: Color3,
	normal: Vector3?,
	skipCrater: boolean?,
	hitMountainModel: Model?,
	attacker: Player?,
	_baseDamage: number?,
	skipCraterForUserId: number?
)
	local clampedRadius = math.clamp(radius, 3.5, GameConfig.PowerScaling.MaxCraterRadius)
	local brokenTrees, shatteredBoulders, swayTrees = collectPropsInBlast(position, clampedRadius, power)

	-- Si el impacto es cerca del piso (no volando alto ni en pared), baja el centro al plano Y=0 para excavar bloques reales
	local isWallHit = normal ~= nil and math.abs(normal.Y) < 0.75
	local carveCenter = if (not isWallHit and position.Y >= -3 and position.Y <= 7.5)
		then Vector3.new(position.X, math.min(position.Y, 0.4), position.Z)
		else position
	local voxelRadius = math.clamp(clampedRadius * 0.72, 4.2, 22.0)
	local carvedCubes, carvedCount = VoxelWorld.CarveSphere(carveCenter, voxelRadius)

	-- Si se excavaron bloques 3D reales, omite el circulo plano 2D (en el Dojo protegido sigue usando crater 2D)
	local suppressCrater = (skipCrater == true) or (carvedCount > 0)
	local netRange = if carvedCount > 0 then GameConfig.Multiplayer.VfxFarRange else GameConfig.Multiplayer.VfxMidRange

	Network.FireNearby(_worldDestructionEvent, position, netRange, attacker, {
		Kind = "BlastBatch",
		Position = position,
		Normal = if isWallHit then normal else Vector3.new(0, 1, 0),
		AllowWallCrater = isWallHit and carvedCount == 0,
		Origin = position,
		Radius = clampedRadius,
		Power = power,
		Color = color,
		SkipCrater = suppressCrater,
		SkipCraterForUserId = skipCraterForUserId,
		BrokenTrees = brokenTrees,
		ShatteredBoulders = shatteredBoulders,
		SwayTrees = swayTrees,
		CarvedCubes = carvedCubes,
	})
end

function DestructionService:TriggerBeamCarve(
	segA: Vector3,
	segB: Vector3,
	beamRadius: number,
	blastRadius: number,
	power: number,
	color: Color3,
	attacker: Player?
)
	local tunnelRad = math.clamp(beamRadius * 1.15, 4.2, 13.0)
	local endRad = math.clamp(blastRadius * 0.68, 5.5, 22.0)

	local cubesA, countA = VoxelWorld.CarveCapsule(segA, segB, tunnelRad)
	local endCenter = if segB.Y >= -3 and segB.Y <= 7.5 then Vector3.new(segB.X, math.min(segB.Y, 0.4), segB.Z) else segB
	local cubesB, countB = VoxelWorld.CarveSphere(endCenter, endRad)

	local maxDebris = GameConfig.Voxel.MaxDebrisCubesPerBlast
	for _, cube in ipairs(cubesB) do
		if #cubesA >= maxDebris then
			break
		end
		table.insert(cubesA, cube)
	end

	local totalCarved = countA + countB
	local brokenTrees, shatteredBoulders, swayTrees = collectPropsInBlast(segB, math.clamp(blastRadius, 6, 34), power)

	Network.FireNearby(_worldDestructionEvent, segB, GameConfig.Multiplayer.VfxFarRange, attacker, {
		Kind = "BlastBatch",
		Position = segB,
		Normal = Vector3.new(0, 1, 0),
		AllowWallCrater = false,
		Origin = segB,
		Radius = math.clamp(blastRadius, 6, GameConfig.PowerScaling.MaxCraterRadius),
		Power = power,
		Color = color,
		SkipCrater = totalCarved > 0,
		BrokenTrees = brokenTrees,
		ShatteredBoulders = shatteredBoulders,
		SwayTrees = swayTrees,
		CarvedCubes = cubesA,
	})
end

function DestructionService:TriggerMeleeStrike(
	origin: Vector3,
	aimDir3D: Vector3,
	hitPos: Vector3,
	powerScale: number,
	isFinisher: boolean,
	isGroundSlam: boolean,
	color: Color3,
	attacker: Player?,
	_rawPunchDamage: number?,
	skipCraterForUserId: number?
): (boolean, Vector3?)
	local cfg = GameConfig.Destruction
	local lookUnit = MathUtils.SafeFlatUnit(aimDir3D, Vector3.new(0, 0, -1))
	local reach = cfg.MeleeDestroyRange * math.min(1.55, 0.85 + powerScale * 0.25)

	local brokenTrees: { Model } = {}
	local shatteredBoulders: { Model } = {}
	local swayTrees: { Types.SwayItem } = {}
	local carvedCubes: { Types.VoxelDebrisItem } = {}
	local carvedCount = 0
	local struckPos: Vector3? = nil
	local struckNormal: Vector3? = nil
	local oneShot = isFinisher or isGroundSlam or powerScale >= cfg.MeleeOneShotScaleThreshold

	local hitMountainWall = false
	if not isGroundSlam then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local exclude: { Instance } = {}
		if attacker and attacker.Character then
			table.insert(exclude, attacker.Character)
		end
		params.FilterDescendantsInstances = exclude
		local wallRay = workspace:Raycast(origin + Vector3.new(0, 0.5, 0), aimDir3D * reach, params)
		if wallRay and wallRay.Instance and VoxelWorld.IsMountainInstance(wallRay.Instance) then
			hitMountainWall = true
			struckPos = wallRay.Position
			struckNormal = wallRay.Normal
			local biteRadius = math.clamp((if isFinisher then 5.2 else 4.0) * math.min(powerScale, 2.2), 4.0, 10.5)
			carvedCubes, carvedCount = VoxelWorld.CarveSphere(wallRay.Position + aimDir3D * 1.4, biteRadius)
		end
	elseif origin.Y >= -3 and origin.Y <= 9.0 then
		local slamCenter = Vector3.new(hitPos.X, 0.2, hitPos.Z)
		local slamRadius = math.clamp(4.4 * math.min(powerScale, 2.4), 4.2, 11.5)
		carvedCubes, carvedCount = VoxelWorld.CarveSphere(slamCenter, slamRadius)
	end

	for _, record in ipairs(PropRegistry.GetAll()) do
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
						PropRegistry.MarkBroken(record, cfg.PropRegenTime, notifyRegrown)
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

	local allowWallCrater = hitMountainWall and carvedCount == 0
	local makeCrater = (isGroundSlam or allowWallCrater) and carvedCount == 0
	local hasAnyEffect = makeCrater or carvedCount > 0 or #brokenTrees > 0 or #shatteredBoulders > 0 or #swayTrees > 0
	if hasAnyEffect then
		local baseRadius = if isGroundSlam then 5.6 else 3.8
		Network.FireNearby(_worldDestructionEvent, struckPos or hitPos, GameConfig.Multiplayer.VfxNearRange, attacker, {
			Kind = "BlastBatch",
			Position = struckPos or hitPos,
			Normal = if allowWallCrater then struckNormal else Vector3.new(0, 1, 0),
			AllowWallCrater = allowWallCrater,
			Origin = origin,
			Radius = math.clamp(baseRadius * powerScale, 3.2, 16.0),
			Power = (if isGroundSlam or isFinisher then 1.2 else 0.85) * powerScale,
			Color = color,
			SkipCrater = not makeCrater,
			SkipCraterForUserId = if isGroundSlam and makeCrater then skipCraterForUserId else nil,
			BrokenTrees = brokenTrees,
			ShatteredBoulders = shatteredBoulders,
			SwayTrees = swayTrees,
			CarvedCubes = carvedCubes,
		})
	end

	return struckPos ~= nil or carvedCount > 0, struckPos
end

function DestructionService:TriggerWindPulse(
	position: Vector3,
	radius: number,
	intensity: number,
	ejectGroundDebris: boolean?,
	color: Color3?,
	sustained: boolean?
)
	local swayTrees: { Types.SwayItem } = {}
	local maxVertWind = math.min(radius * 0.68, 40)
	for _, record in ipairs(PropRegistry.GetAll()) do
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

	if #swayTrees > 0 or ejectGroundDebris then
		local windRange = math.max(GameConfig.Multiplayer.VfxNearRange, radius + 120)
		Network.FireNearby(_worldDestructionEvent, position, windRange, nil, {
			Kind = "WindBatch",
			Origin = position,
			Position = position,
			Power = intensity,
			Color = color,
			Sustained = sustained == true,
			EjectGroundDebris = ejectGroundDebris == true,
			SwayTrees = swayTrees,
		})
	end
end

function DestructionService:IsMountainInstance(inst: Instance?): boolean
	return VoxelWorld.IsMountainInstance(inst)
end

function DestructionService:IsMountainModel(model: Model?): boolean
	return VoxelWorld.IsMountainInstance(model)
end

function DestructionService:Init(services: Types.ServiceRegistry)
	_services = services
	_worldDestructionEvent = Network.GetEvent(GameConfig.Remotes.WorldDestruction)
	-- Los escombros VFX rebotan contra el terreno pero nunca empujan ni lanzan a jugadores/mobs
	pcall(function()
		PhysicsService:RegisterCollisionGroup("Characters")
		PhysicsService:RegisterCollisionGroup("VfxDebris")
		PhysicsService:CollisionGroupSetCollidable("VfxDebris", "Characters", false)
		PhysicsService:CollisionGroupSetCollidable("VfxDebris", "VfxDebris", false)
		PhysicsService:CollisionGroupSetCollidable("VfxDebris", "Default", true)
	end)
end

function DestructionService:Start()
	VoxelWorld.Init(_janitor)
	PropRegistry.ScanWorkspace()
end

return DestructionService
