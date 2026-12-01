--!strict
-- ServerScriptService/Services/DestructionService.luau
-- Fachada de destruccion ambiental en servidor: coordina VoxelWorld (micro-bloques 2x2x2
-- escalados por Poder Efectivo) + PropRegistry (arboles y rocas) + CollisionGroups.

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

local function getEffectivePower(attacker: Player?): number
	if not attacker then
		return 150000 -- Bosses / ataques ambientales siempre tienen fuerza de terreno
	end
	local stats = _services and _services.StatsService
	if not stats then
		return 10
	end
	return stats:GetStat(attacker, "PoderEfectivo", stats:GetStat(attacker, "Poder", 10))
end

function DestructionService:TriggerBlast(
	position: Vector3,
	radius: number,
	power: number,
	color: Color3,
	normal: Vector3?,
	_skipCrater: boolean?,
	_hitMountainModel: Model?,
	attacker: Player?,
	_baseDamage: number?,
	skipCraterForUserId: number?
)
	local vCfg = GameConfig.Voxel
	local effPower = getEffectivePower(attacker)
	local groundScale = MathUtils.ComputeDestructionScale(effPower, vCfg.MinGroundBlastPower)
	local mountainScale = MathUtils.ComputeDestructionScale(effPower, vCfg.MinMountainBlastPower)

	local clampedRadius = math.clamp(radius, 3.0, GameConfig.PowerScaling.MaxCraterRadius)
	local brokenTrees, shatteredBoulders, swayTrees = PropRegistry.CollectInBlast(position, clampedRadius, power, notifyRegrown)

	local isWallHit = normal ~= nil and math.abs(normal.Y) < 0.75
	local carveCenter = if (not isWallHit and position.Y >= -3 and position.Y <= 7.5)
		then Vector3.new(position.X, math.min(position.Y, 0.25), position.Z)
		else position

	local carvedCubes: { Types.VoxelDebrisItem } = {}
	local carvedCount = 0
	local crackedMountains: { Vector3 } = {}

	local activeScale = if isWallHit then mountainScale else groundScale
	if activeScale > 0 then
		local maxRad = math.clamp(clampedRadius * 0.56, 4.0, 18.0)
		local voxelRadius = math.clamp(1.8 + (maxRad - 1.8) * activeScale, 2.0, 18.0)
		carvedCubes, carvedCount = VoxelWorld.CarveSphere(carveCenter, voxelRadius, groundScale > 0, mountainScale > 0)
	elseif isWallHit then
		table.insert(crackedMountains, position)
	end

	local netRange = if carvedCount > 0 then GameConfig.Multiplayer.VfxFarRange else GameConfig.Multiplayer.VfxMidRange
	Network.FireNearby(_worldDestructionEvent, position, netRange, attacker, {
		Kind = "BlastBatch",
		Position = position,
		Normal = if isWallHit then normal else Vector3.new(0, 1, 0),
		AllowWallCrater = false,
		Origin = position,
		Radius = clampedRadius,
		Power = power,
		Color = color,
		SkipCrater = true,
		SkipCraterForUserId = skipCraterForUserId,
		BrokenTrees = brokenTrees,
		ShatteredBoulders = shatteredBoulders,
		SwayTrees = swayTrees,
		CrackedMountains = crackedMountains,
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
	local vCfg = GameConfig.Voxel
	local effPower = getEffectivePower(attacker)
	local groundScale = MathUtils.ComputeDestructionScale(effPower, vCfg.MinKameCarvePower)
	local mountainScale = MathUtils.ComputeDestructionScale(effPower, vCfg.MinMountainKamePower)

	local cubesA: { Types.VoxelDebrisItem } = {}
	local crackedMountains: { Vector3 } = {}

	if groundScale > 0 or mountainScale > 0 then
		local tunnelScale = math.max(groundScale, mountainScale)
		local tunnelRad = math.clamp(1.9 + beamRadius * 0.85 * tunnelScale, 2.1, 11.5)
		local endRad = math.clamp(2.1 + blastRadius * 0.52 * tunnelScale, 2.2, 18.0)

		cubesA = VoxelWorld.CarveCapsule(segA, segB, tunnelRad, groundScale > 0, mountainScale > 0)
		local endCenter = if segB.Y >= -3 and segB.Y <= 7.5 then Vector3.new(segB.X, math.min(segB.Y, 0.25), segB.Z) else segB
		local cubesB = VoxelWorld.CarveSphere(endCenter, endRad, groundScale > 0, mountainScale > 0)

		local maxDebris = vCfg.MaxDebrisCubesPerBlast
		for _, cube in ipairs(cubesB) do
			if #cubesA >= maxDebris then
				break
			end
			table.insert(cubesA, cube)
		end
	else
		table.insert(crackedMountains, segB)
	end

	local brokenTrees, shatteredBoulders, swayTrees = PropRegistry.CollectInBlast(segB, math.clamp(blastRadius, 6, 34), power, notifyRegrown)
	Network.FireNearby(_worldDestructionEvent, segB, GameConfig.Multiplayer.VfxFarRange, attacker, {
		Kind = "BlastBatch",
		Position = segB,
		Normal = Vector3.new(0, 1, 0),
		AllowWallCrater = false,
		Origin = segB,
		Radius = math.clamp(blastRadius, 6, GameConfig.PowerScaling.MaxCraterRadius),
		Power = power,
		Color = color,
		SkipCrater = true,
		BrokenTrees = brokenTrees,
		ShatteredBoulders = shatteredBoulders,
		SwayTrees = swayTrees,
		CrackedMountains = crackedMountains,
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
	_skipCraterForUserId: number?
): (boolean, Vector3?)
	local cfg = GameConfig.Destruction
	local vCfg = GameConfig.Voxel
	local lookUnit = MathUtils.SafeFlatUnit(aimDir3D, Vector3.new(0, 0, -1))
	local reach = cfg.MeleeDestroyRange * math.min(1.55, 0.85 + powerScale * 0.25)
	local oneShot = isFinisher or isGroundSlam or powerScale >= cfg.MeleeOneShotScaleThreshold

	local effPower = getEffectivePower(attacker)
	local groundScale = MathUtils.ComputeDestructionScale(effPower, vCfg.MinGroundBlastPower)
	local mountainScale = MathUtils.ComputeDestructionScale(effPower, vCfg.MinMountainBlastPower)

	local carvedCubes: { Types.VoxelDebrisItem } = {}
	local carvedCount = 0
	local crackedMountains: { Vector3 } = {}
	local struckPos: Vector3? = nil
	local struckNormal: Vector3? = nil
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
			if mountainScale > 0 then
				local biteRadius = math.clamp(1.9 + (if isFinisher then 5.2 else 3.4) * mountainScale, 2.0, 7.5)
				carvedCubes, carvedCount = VoxelWorld.CarveSphere(wallRay.Position + aimDir3D * 0.9, biteRadius, false, true)
			else
				table.insert(crackedMountains, wallRay.Position)
			end
		end
	elseif groundScale > 0 and origin.Y >= -3 and origin.Y <= 9.0 then
		local slamCenter = Vector3.new(hitPos.X, 0.2, hitPos.Z)
		local slamRadius = math.clamp(1.9 + 5.8 * groundScale, 2.0, 8.0)
		carvedCubes, carvedCount = VoxelWorld.CarveSphere(slamCenter, slamRadius, true, false)
	end

	local brokenTrees, shatteredBoulders, swayTrees, propHitPos = PropRegistry.CollectInMelee(origin, lookUnit, reach, powerScale, oneShot, notifyRegrown)
	struckPos = struckPos or propHitPos

	local hasAnyEffect = carvedCount > 0 or #crackedMountains > 0 or #brokenTrees > 0 or #shatteredBoulders > 0 or #swayTrees > 0
	if hasAnyEffect then
		local baseRadius = if isGroundSlam then 5.6 else 3.8
		Network.FireNearby(_worldDestructionEvent, struckPos or hitPos, GameConfig.Multiplayer.VfxNearRange, attacker, {
			Kind = "BlastBatch",
			Position = struckPos or hitPos,
			Normal = if hitMountainWall then struckNormal else Vector3.new(0, 1, 0),
			AllowWallCrater = false,
			Origin = origin,
			Radius = math.clamp(baseRadius * powerScale, 3.2, 16.0),
			Power = (if isGroundSlam or isFinisher then 1.2 else 0.85) * powerScale,
			Color = color,
			SkipCrater = true,
			BrokenTrees = brokenTrees,
			ShatteredBoulders = shatteredBoulders,
			SwayTrees = swayTrees,
			CrackedMountains = crackedMountains,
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
	local swayTrees = PropRegistry.CollectTreesInWind(position, radius, intensity)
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
