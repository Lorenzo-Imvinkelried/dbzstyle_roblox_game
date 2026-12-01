--!strict
-- ServerScriptService/Services/Combat/KameResolution.luau
-- Resolucion autoritativa de impactos del Kamehameha: rayo perforante y detonacion al morir.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))

local KameResolution = {}

local function distPointToSegment(pt: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local lenSq = ab:Dot(ab)
	if lenSq < 0.0001 then
		return (pt - a).Magnitude
	end
	local t = math.clamp((pt - a):Dot(ab) / lenSq, 0, 1)
	return (pt - (a + ab * t)).Magnitude
end

local function computeScaledDamage(
	services: Types.ServiceRegistry,
	player: Player,
	ability: Types.AbilityDef,
	chargeRatio: number,
	scaleFactor: number
): (number, number, number)
	local stats = services.StatsService
	local powerScale = stats:GetPowerScale(player)
	local activeForm: Types.FormDef? = stats:GetActiveForm(player)
	local formDmgMult = if activeForm then activeForm.DamageMult else 1.0
	local effKi = stats:GetEffectiveStat(player, "Ki")
	local dmgMult = (ability.MinDamageMult + (ability.MaxDamageMult - ability.MinDamageMult) * chargeRatio) * scaleFactor
	local totalDmg = (GameConfig.Scaling.BaseKiBlastDamage * formDmgMult + effKi * GameConfig.Scaling.DamagePerKi) * dmgMult
	local rawKiBase = (GameConfig.Scaling.BaseKiBlastDamage + stats:GetStat(player, "Ki", 1) * GameConfig.Scaling.DamagePerKi) * dmgMult
	return totalDmg, rawKiBase, powerScale
end

function KameResolution.DetonateAt(
	services: Types.ServiceRegistry,
	actionBroadcast: RemoteEvent,
	player: Player,
	ability: Types.AbilityDef,
	detonatePos: Vector3,
	chargeRatio: number
)
	local totalDmg, rawKiBase, powerScale = computeScaledDamage(services, player, ability, chargeRatio, 0.85)
	local blastRadius = (ability.MinBlastRadius + (ability.MaxBlastRadius - ability.MinBlastRadius) * chargeRatio)
		* (0.9 + math.min(powerScale, 3.2) * 0.22)

	local explodedTargets: { Vector3 } = {}
	for _, enemy in ipairs(services.EnemyService:GetLivingEnemies()) do
		local torso = enemy:FindFirstChild("Torso") :: BasePart?
		if torso then
			local delta = torso.Position - detonatePos
			local extraR = if enemy:GetAttribute("IsBoss") == true then 3.2 else 1.2
			if delta.Magnitude <= (blastRadius + extraR) then
				if services.EnemyService:DamageEnemy(enemy, totalDmg, delta, player, true) then
					table.insert(explodedTargets, torso.Position)
				end
			end
		end
	end

	for _, dummy in ipairs(services.ArenaService:GetDummies()) do
		local torso = dummy:FindFirstChild("Torso") :: BasePart?
		if torso then
			local delta = torso.Position - detonatePos
			if delta.Magnitude <= (blastRadius + 1.5) then
				if services.ArenaService:DamageDummy(dummy, totalDmg, delta, player, true) then
					table.insert(explodedTargets, torso.Position)
				end
			end
		end
	end

	Network.FireNearby(actionBroadcast, detonatePos, GameConfig.Multiplayer.VfxFarRange, player, player, "KameDetonate", {
		position = detonatePos,
		radius = blastRadius,
		chargeRatio = chargeRatio,
		color = ability.PrimaryColor,
		coreColor = ability.CoreColor,
		powerScale = powerScale,
		explodedTargets = explodedTargets,
	})

	local blastPower = (1.45 + chargeRatio * 2.75) * math.min(powerScale, 3.4)
	services.DestructionService:TriggerBlast(detonatePos, blastRadius, blastPower, ability.PrimaryColor, Vector3.new(0, 1, 0), false, nil, player, rawKiBase)
end

function KameResolution.FireBeam(
	services: Types.ServiceRegistry,
	actionBroadcast: RemoteEvent,
	player: Player,
	hrp: BasePart,
	ability: Types.AbilityDef,
	dir: Vector3,
	chargeRatio: number
)
	local totalDmg, rawKiBase, powerScale = computeScaledDamage(services, player, ability, chargeRatio, 1.0)
	local range = (ability.MinRange + (ability.MaxRange - ability.MinRange) * chargeRatio) * (0.9 + math.min(powerScale, 3.0) * 0.12)
	local beamRadius = ability.MinBeamRadius + (ability.MaxBeamRadius - ability.MinBeamRadius) * chargeRatio
	local blastRadius = (ability.MinBlastRadius + (ability.MaxBlastRadius - ability.MinBlastRadius) * chargeRatio) * (0.85 + math.min(powerScale, 3.2) * 0.20)
	local origin = hrp.Position + dir * 3.8 + Vector3.new(0, 0.4, 0)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	if player.Character then
		table.insert(exclude, player.Character)
	end
	local vfxFolder = workspace:FindFirstChild(GameConfig.Arena.VfxFolderName)
	if vfxFolder then
		table.insert(exclude, vfxFolder)
	end
	local arenaFolder = workspace:FindFirstChild(GameConfig.Arena.FolderName)
	if arenaFolder then
		local ef = arenaFolder:FindFirstChild(GameConfig.Arena.EnemiesFolderName)
		local df = arenaFolder:FindFirstChild(GameConfig.Arena.DummiesFolderName)
		if ef then
			table.insert(exclude, ef)
		end
		if df then
			table.insert(exclude, df)
		end
	end
	params.FilterDescendantsInstances = exclude

	local rayRes = workspace:Raycast(origin, dir * range, params)
	local endPos = if rayRes then rayRes.Position else (origin + dir * range)
	local hitMountain = rayRes ~= nil and services.DestructionService:IsMountainInstance(rayRes.Instance)
	local hitGround = rayRes ~= nil and rayRes.Instance and rayRes.Instance:GetAttribute("VoxelKind") == "Ground"

	-- Perforacion real en bloques escalada por Poder Efectivo (montanas requieren poder alto)
	local vCfg = GameConfig.Voxel
	local effPower = services.StatsService:GetStat(player, "PoderEfectivo", services.StatsService:GetStat(player, "Poder", 10))
	local mScale = MathUtils.ComputeDestructionScale(effPower, vCfg.MinMountainKamePower)
	local gScale = MathUtils.ComputeDestructionScale(effPower, vCfg.MinKameCarvePower)
	local carveEnd = endPos
	if hitMountain and rayRes and mScale > 0 then
		local pen = (8 + chargeRatio * 56) * mScale
		local totalDist = math.min(range, (rayRes.Position - origin).Magnitude + pen)
		carveEnd = origin + dir * totalDist
		endPos = carveEnd
	elseif hitGround and rayRes and gScale > 0 then
		local pen = (2.5 + chargeRatio * 10) * gScale
		carveEnd = rayRes.Position + dir * pen
	end

	local explodedTargets: { Vector3 } = {}
	local hitCount = 0
	for _, enemy in ipairs(services.EnemyService:GetLivingEnemies()) do
		local torso = enemy:FindFirstChild("Torso") :: BasePart?
		if torso then
			local extraR = if enemy:GetAttribute("IsBoss") == true then 3.2 else 1.2
			if distPointToSegment(torso.Position, origin, endPos) <= (beamRadius + extraR) or (torso.Position - endPos).Magnitude <= (blastRadius + extraR) then
				if services.EnemyService:DamageEnemy(enemy, totalDmg, dir, player, true) then
					table.insert(explodedTargets, torso.Position)
					hitCount += 1
				end
			end
		end
	end

	for _, dummy in ipairs(services.ArenaService:GetDummies()) do
		local torso = dummy:FindFirstChild("Torso") :: BasePart?
		if torso then
			if distPointToSegment(torso.Position, origin, endPos) <= (beamRadius + 1.5) or (torso.Position - endPos).Magnitude <= (blastRadius + 1.5) then
				if services.ArenaService:DamageDummy(dummy, totalDmg, dir, player, true) then
					table.insert(explodedTargets, torso.Position)
					hitCount += 1
				end
			end
		end
	end

	Network.FireNearby(actionBroadcast, origin, GameConfig.Multiplayer.VfxFarRange, player, player, "KameFire", {
		origin = origin,
		endPos = endPos,
		beamRadius = beamRadius,
		blastRadius = blastRadius,
		chargeRatio = chargeRatio,
		color = ability.PrimaryColor,
		coreColor = ability.CoreColor,
		powerScale = powerScale,
		explodedTargets = explodedTargets,
	})

	if rayRes or hitCount > 0 then
		local blastPower = (1.35 + chargeRatio * 2.65) * math.min(powerScale, 3.4)
		local carveStart = origin + dir * 4.5
		services.DestructionService:TriggerBeamCarve(carveStart, carveEnd, beamRadius, blastRadius, blastPower, ability.PrimaryColor, player)
	end

	services.StatsService:GrantStat(player, "Ki", math.floor(2 + chargeRatio * 6 + math.min(hitCount, 3) * 2), "(¡KAMEHAMEHA!)")
end

return KameResolution
