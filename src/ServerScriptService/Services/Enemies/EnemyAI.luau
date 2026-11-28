--!strict
-- ServerScriptService/Services/Enemies/EnemyAI.luau
-- Maquina de estados centralizada para enemigos patrullando y el Boss:
-- Patrol -> Chase -> Attack / Telegraph -> Return (respeta zona segura del Dojo).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local EnemiesData = require(Shared:WaitForChild("Config"):WaitForChild("EnemiesData"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))

local EnemyAttacks = require(script.Parent:WaitForChild("EnemyAttacks"))

local EnemyAI = {}

export type EnemyState = "Patrol" | "Chase" | "Return" | "Telegraph" | "Dead"

export type ContributorInfo = {
	Damage: number,
	LastHitAt: number,
}

export type EnemyRecord = {
	Spec: Types.EnemySpec,
	Model: Model,
	Humanoid: Humanoid,
	RootPart: BasePart,
	Torso: BasePart,
	BarFill: Frame,
	HpText: TextLabel,
	StateLabel: TextLabel,
	FlashParts: { [BasePart]: Color3 },
	Contributors: { [Player]: ContributorInfo },
	State: EnemyState,
	TargetPlayer: Player?,
	PatrolGoal: Vector3?,
	PatrolWaitUntil: number,
	NextAttackTime: number,
	NextKiTime: number,
	NextShockwaveTime: number,
	TelegraphEndTime: number,
	ComboIdx: number,
	HitSerial: number,
	LastHitDir: Vector3,
	LastHitHeavy: boolean,
}

local function isInSafeZone(pos: Vector3): boolean
	local mn = EnemiesData.SafeZoneMin
	local mx = EnemiesData.SafeZoneMax
	return pos.X >= mn.X and pos.X <= mx.X and pos.Z >= mn.Z and pos.Z <= mx.Z
end

local function pickPatrolPoint(spec: Types.EnemySpec): Vector3
	for _ = 1, 6 do
		local ang = math.random() * math.pi * 2
		local dist = spec.PatrolRadius * (0.35 + math.random() * 0.65)
		local pt = spec.SpawnPos + Vector3.new(math.cos(ang) * dist, 0, math.sin(ang) * dist)
		if not isInSafeZone(pt) then
			return pt
		end
	end
	return spec.SpawnPos
end

local function setStateVisual(rec: EnemyRecord, state: EnemyState)
	rec.State = state
	if state == "Patrol" then
		rec.StateLabel.Text = "PATRULLA"
		rec.StateLabel.TextColor3 = Color3.fromRGB(160, 184, 214)
	elseif state == "Chase" then
		rec.StateLabel.Text = "¡COMBATE!"
		rec.StateLabel.TextColor3 = Color3.fromRGB(255, 112, 82)
	elseif state == "Telegraph" then
		rec.StateLabel.Text = "¡CARGANDO!"
		rec.StateLabel.TextColor3 = Color3.fromRGB(255, 224, 66)
	elseif state == "Return" then
		rec.StateLabel.Text = "REGRESANDO"
		rec.StateLabel.TextColor3 = Color3.fromRGB(130, 210, 255)
	end
end

local function findNearestTarget(rec: EnemyRecord): Player?
	local origin = rec.RootPart.Position
	local bestPlayer: Player? = nil
	local bestDist = rec.Spec.AggroRange

	for _, player in ipairs(Players:GetPlayers()) do
		local pRoot = EnemyAttacks.GetLivingPlayerRoot(player)
		if pRoot and not isInSafeZone(pRoot.Position) then
			local dist = (pRoot.Position - origin).Magnitude
			if dist < bestDist then
				bestDist = dist
				bestPlayer = player
			end
		end
	end
	return bestPlayer
end

function EnemyAI.StepRecord(
	services: Types.ServiceRegistry,
	actionBroadcast: RemoteEvent,
	refreshUI: (EnemyRecord) -> (),
	rec: EnemyRecord,
	now: number,
	dt: number
)
	if rec.State == "Dead" or not rec.Model.Parent or rec.Humanoid.Health <= 0 then
		return
	end

	local spec = rec.Spec
	local hrp = rec.RootPart
	local hum = rec.Humanoid
	local aiCfg = EnemiesData.AI

	if rec.State == "Telegraph" then
		hum:MoveTo(hrp.Position)
		if now >= rec.TelegraphEndTime then
			EnemyAttacks.PerformBossShockwave(services, actionBroadcast, rec)
			rec.NextShockwaveTime = now + aiCfg.BossShockwaveCooldown
			rec.NextAttackTime = now + spec.AttackCooldown
			setStateVisual(rec, "Chase")
		end
		return
	end

	local distFromSpawn = (hrp.Position - spec.SpawnPos).Magnitude
	if rec.State == "Chase" then
		local tRoot = EnemyAttacks.GetLivingPlayerRoot(rec.TargetPlayer)
		if not tRoot or isInSafeZone(tRoot.Position) or distFromSpawn > spec.LeashRange then
			rec.TargetPlayer = nil
			setStateVisual(rec, "Return")
			return
		end

		hum.WalkSpeed = spec.WalkSpeed
		local toTarget = tRoot.Position - hrp.Position
		local flatDist = Vector3.new(toTarget.X, 0, toTarget.Z).Magnitude
		local vertDist = math.abs(toTarget.Y)
		local dist3D = toTarget.Magnitude
		local maxMeleeVert = 4.5 + spec.Scale * 2.2

		if vertDist > 92 then
			rec.TargetPlayer = nil
			setStateVisual(rec, "Return")
			return
		end

		if
			spec.IsBoss
			and flatDist <= aiCfg.BossShockwaveRadius * 0.85
			and vertDist <= aiCfg.BossShockwaveRadius * 0.68
			and now >= rec.NextShockwaveTime
		then
			setStateVisual(rec, "Telegraph")
			rec.TelegraphEndTime = now + aiCfg.BossShockwaveTelegraph
			hum:MoveTo(hrp.Position)
			Network.FireNearby(actionBroadcast, hrp.Position, GameConfig.Multiplayer.VfxMidRange, rec.TargetPlayer, nil, "BossShockwaveTelegraph", {
				npc = rec.Model,
				position = hrp.Position,
				color = spec.AuraColor,
			})
			return
		end

		if flatDist <= spec.AttackRange and vertDist <= maxMeleeVert then
			hum:MoveTo(hrp.Position)
			if now >= rec.NextAttackTime then
				rec.NextAttackTime = now + spec.AttackCooldown
				rec.ComboIdx = (rec.ComboIdx % 4) + 1
				local flatDir = MathUtils.SafeFlatUnit(toTarget, Vector3.new(0, 0, -1))
				hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flatDir)

				Network.FireNearby(actionBroadcast, hrp.Position, GameConfig.Multiplayer.VfxNearRange, rec.TargetPlayer, nil, "EnemyAttack", {
					npc = rec.Model,
					combo = rec.ComboIdx,
					hitPos = tRoot.Position - flatDir * 0.9,
					color = spec.AuraColor,
					heavy = spec.IsBoss or rec.ComboIdx == 4,
					scale = if spec.IsBoss then 1.8 else 1.1,
				})
				if rec.TargetPlayer then
					EnemyAttacks.DamagePlayer(services, actionBroadcast, rec.TargetPlayer, spec.Damage, flatDir, spec.IsBoss or rec.ComboIdx == 4)
				end
			end
		else
			if flatDist > 3.5 then
				hum:MoveTo(Vector3.new(tRoot.Position.X, hrp.Position.Y, tRoot.Position.Z))
			else
				hum:MoveTo(hrp.Position)
			end
			local canShootKi = spec.CanKiBlast
				and dist3D <= aiCfg.EnemyKiBlastMaxRange
				and (dist3D >= aiCfg.EnemyKiBlastMinRange or vertDist > maxMeleeVert)
			if canShootKi and now >= rec.NextKiTime then
				rec.NextKiTime = now + spec.KiBlastCooldown
				local flatDir = MathUtils.SafeFlatUnit(toTarget, Vector3.new(0, 0, -1))
				hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flatDir)
				EnemyAttacks.PerformKiBlast(services, actionBroadcast, rec, tRoot.Position)
			end
		end

	elseif rec.State == "Return" then
		hum.WalkSpeed = spec.WalkSpeed * 1.15
		hum:MoveTo(spec.SpawnPos)
		if hum.Health < hum.MaxHealth then
			hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * aiCfg.OutOfCombatRegenRatio * dt)
			refreshUI(rec)
		end
		if distFromSpawn <= 10 then
			hum.Health = hum.MaxHealth
			table.clear(rec.Contributors)
			refreshUI(rec)
			rec.PatrolGoal = nil
			rec.PatrolWaitUntil = now + 1.0
			setStateVisual(rec, "Patrol")
		end

	else
		local target = findNearestTarget(rec)
		if target then
			rec.TargetPlayer = target
			setStateVisual(rec, "Chase")
			return
		end

		hum.WalkSpeed = spec.WalkSpeed * aiCfg.PatrolSpeedRatio
		if rec.PatrolGoal then
			local delta = rec.PatrolGoal - hrp.Position
			if Vector3.new(delta.X, 0, delta.Z).Magnitude <= 4.5 then
				rec.PatrolGoal = nil
				rec.PatrolWaitUntil = now + aiCfg.PatrolPauseMin + math.random() * (aiCfg.PatrolPauseMax - aiCfg.PatrolPauseMin)
			else
				hum:MoveTo(rec.PatrolGoal)
			end
		elseif now >= rec.PatrolWaitUntil then
			rec.PatrolGoal = pickPatrolPoint(spec)
			if rec.PatrolGoal then
				hum:MoveTo(rec.PatrolGoal)
			end
		end
	end
end

return EnemyAI
