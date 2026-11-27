--!strict
-- ServerScriptService/Services/DestructionService.luau
-- Fachada de destruccion ambiental en servidor: coordina PropRegistry + MountainIntegrity
-- y envia paquetes batched eficientes (BlastBatch / WindBatch) a los clientes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))

local DestFolder = script.Parent:WaitForChild("Destruction")
local PropRegistry = require(DestFolder:WaitForChild("PropRegistry"))
local MountainIntegrity = require(DestFolder:WaitForChild("MountainIntegrity"))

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

function DestructionService:TriggerBlast(
	position: Vector3,
	radius: number,
	power: number,
	color: Color3,
	normal: Vector3?,
	skipCrater: boolean?,
	hitMountainModel: Model?,
	attacker: Player?,
	baseDamage: number?
)
	local cfg = GameConfig.Destruction
	local clampedRadius = math.clamp(radius, 3.5, GameConfig.PowerScaling.MaxCraterRadius)
	local outerMargin = cfg.TreeBendOuterMargin * math.clamp(power, 1.0, 3.8)
	local swayOuterRadius = clampedRadius + outerMargin

	local brokenTrees: { Model } = {}
	local shatteredBoulders: { Model } = {}
	local swayTrees: { Types.SwayItem } = {}
	local crackedMountains: { Vector3 } = {}
	local collapsedMountains: { Types.MountainCollapseItem } = {}
	local damagedMountains: { [PropRegistry.PropRecord]: boolean } = {}

	local structuralDmg = MountainIntegrity.ComputeDamage(_services, baseDamage or (22 * power), attacker)

	local didHitRealMountain = false
	if hitMountainModel then
		local rec = PropRegistry.GetByModel(hitMountainModel)
		if rec and rec.Kind == "Mountain" and not rec.Destroyed then
			didHitRealMountain = true
			damagedMountains[rec] = true
			MountainIntegrity.ApplyDamage(_services, rec, position, structuralDmg, attacker, crackedMountains, collapsedMountains, notifyRegrown)
		end
	end

	for _, record in ipairs(PropRegistry.GetAll()) do
		if not record.Destroyed and record.Model.Parent then
			if record.Kind == "Mountain" then
				if not damagedMountains[record] then
					local halfExtent = math.max(record.BoundsSize.X, record.BoundsSize.Z) * 0.5
					local delta = record.Position - position
					if Vector3.new(delta.X, 0, delta.Z).Magnitude <= (clampedRadius + halfExtent * 0.78) then
						damagedMountains[record] = true
						MountainIntegrity.ApplyDamage(_services, record, position, structuralDmg * 0.85, attacker, crackedMountains, collapsedMountains, notifyRegrown)
					end
				end
			else
				local delta = record.Position - position
				local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
				if flatDist <= clampedRadius then
					PropRegistry.MarkBroken(record, cfg.PropRegenTime, notifyRegrown)
					if record.Kind == "Tree" then
						table.insert(brokenTrees, record.Model)
					else
						table.insert(shatteredBoulders, record.Model)
					end
				elseif record.Kind == "Tree" and flatDist <= swayOuterRadius then
					local falloff = 1 - ((flatDist - clampedRadius) / math.max(outerMargin, 1))
					table.insert(swayTrees, {
						Model = record.Model,
						Intensity = math.clamp(falloff * power, 0.3, 2.8),
					})
				end
			end
		end
	end

	local allowWallCrater = didHitRealMountain and (#collapsedMountains == 0)
	local craterRadius = if allowWallCrater
		then math.clamp(clampedRadius * math.clamp(0.45 + (structuralDmg / 4500), 0.45, 1.25), 3.0, clampedRadius)
		else clampedRadius
	local suppressCrater = (skipCrater == true) or (didHitRealMountain and #collapsedMountains > 0)

	local netRange = if #collapsedMountains > 0
		then GameConfig.Multiplayer.VfxFarRange
		else GameConfig.Multiplayer.VfxMidRange
	Network.FireNearby(_worldDestructionEvent, position, netRange, attacker, {
		Kind = "BlastBatch",
		Position = position,
		Normal = if allowWallCrater then normal else Vector3.new(0, 1, 0),
		AllowWallCrater = allowWallCrater,
		Origin = position,
		Radius = craterRadius,
		Power = power,
		Color = color,
		SkipCrater = suppressCrater,
		BrokenTrees = brokenTrees,
		ShatteredBoulders = shatteredBoulders,
		SwayTrees = swayTrees,
		CrackedMountains = crackedMountains,
		CollapsedMountains = collapsedMountains,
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
	rawPunchDamage: number?
): (boolean, Vector3?)
	local cfg = GameConfig.Destruction
	local lookUnit = MathUtils.SafeFlatUnit(aimDir3D, Vector3.new(0, 0, -1))
	local reach = cfg.MeleeDestroyRange * math.min(1.55, 0.85 + powerScale * 0.25)

	local brokenTrees: { Model } = {}
	local shatteredBoulders: { Model } = {}
	local swayTrees: { Types.SwayItem } = {}
	local crackedMountains: { Vector3 } = {}
	local collapsedMountains: { Types.MountainCollapseItem } = {}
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
		if wallRay and wallRay.Instance then
			local mRec = PropRegistry.GetByModel(wallRay.Instance:FindFirstAncestorOfClass("Model"))
			if mRec and mRec.Kind == "Mountain" and not mRec.Destroyed then
				hitMountainWall = true
				struckPos = wallRay.Position
				struckNormal = wallRay.Normal
				local dmg = MountainIntegrity.ComputeDamage(_services, rawPunchDamage or 15, attacker)
				MountainIntegrity.ApplyDamage(_services, mRec, wallRay.Position, dmg, attacker, crackedMountains, collapsedMountains, notifyRegrown)
			end
		end
	end

	for _, record in ipairs(PropRegistry.GetAll()) do
		if record.Kind ~= "Mountain" and not record.Destroyed and record.Model.Parent then
			local toProp = record.Position - origin
			local flatVec = Vector3.new(toProp.X, 0, toProp.Z)
			local dist = flatVec.Magnitude
			if dist <= reach then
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

	local allowWallCrater = hitMountainWall and (#collapsedMountains == 0)
	local makeCrater = isGroundSlam or allowWallCrater
	local hasAnyEffect = makeCrater or #brokenTrees > 0 or #shatteredBoulders > 0 or #swayTrees > 0 or #collapsedMountains > 0
	if hasAnyEffect then
		local baseRadius = if isGroundSlam then 5.6 else 3.8
		local netRange = if #collapsedMountains > 0
			then GameConfig.Multiplayer.VfxFarRange
			else GameConfig.Multiplayer.VfxNearRange
		Network.FireNearby(_worldDestructionEvent, struckPos or hitPos, netRange, attacker, {
			Kind = "BlastBatch",
			Position = struckPos or hitPos,
			Normal = if allowWallCrater then struckNormal else Vector3.new(0, 1, 0),
			AllowWallCrater = allowWallCrater,
			Origin = origin,
			Radius = math.clamp(baseRadius * powerScale, 3.2, 16.0),
			Power = (if isGroundSlam or isFinisher then 1.2 else 0.85) * powerScale,
			Color = color,
			SkipCrater = not makeCrater,
			BrokenTrees = brokenTrees,
			ShatteredBoulders = shatteredBoulders,
			SwayTrees = swayTrees,
			CrackedMountains = crackedMountains,
			CollapsedMountains = collapsedMountains,
		})
	end

	return struckPos ~= nil, struckPos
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
	for _, record in ipairs(PropRegistry.GetAll()) do
		if record.Kind == "Tree" and not record.Destroyed and record.Model.Parent then
			local delta = record.Position - position
			local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
			if flatDist <= radius then
				local falloff = math.clamp(1 - (flatDist / math.max(radius, 1)), 0.22, 1)
				table.insert(swayTrees, {
					Model = record.Model,
					Intensity = math.clamp(intensity * falloff, 0.24, 2.8),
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

function DestructionService:IsMountainModel(model: Model?): boolean
	local rec = PropRegistry.GetByModel(model)
	return rec ~= nil and rec.Kind == "Mountain"
end

function DestructionService:Init(services: Types.ServiceRegistry)
	_services = services
	_worldDestructionEvent = Network.GetEvent(GameConfig.Remotes.WorldDestruction)
end

function DestructionService:Start()
	PropRegistry.ScanWorkspace()
	MountainIntegrity.StartRegenLoop(_janitor)
end

return DestructionService
