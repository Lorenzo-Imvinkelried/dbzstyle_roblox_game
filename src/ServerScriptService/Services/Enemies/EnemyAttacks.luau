--!strict
-- ServerScriptService/Services/Enemies/EnemyAttacks.luau
-- Ejecucion de ataques enemigos: dano a jugadores con mitigacion por Defensa/Guardia,
-- Ondas de Ki enemigas y Onda Expansiva del Boss con destruccion ambiental.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local EnemiesData = require(Shared:WaitForChild("Config"):WaitForChild("EnemiesData"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))

local EnemyAttacks = {}

function EnemyAttacks.GetLivingPlayerRoot(player: Player?): (BasePart?, Humanoid?)
	if not player or not player.Parent then
		return nil, nil
	end
	local char = player.Character
	if not char then
		return nil, nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		return nil, nil
	end
	return hrp, hum
end

function EnemyAttacks.DamagePlayer(
	services: Types.ServiceRegistry,
	actionBroadcast: RemoteEvent,
	player: Player,
	rawDamage: number,
	knockDir: Vector3,
	heavy: boolean
)
	local hrp, hum = EnemyAttacks.GetLivingPlayerRoot(player)
	if not hrp or not hum then
		return
	end

	local stats = services.StatsService
	local def = stats:GetEffectiveStat(player, "Defensa")
	local mitRatio = MathUtils.ComputeCombatMitigation(def, rawDamage)
	local dmg = rawDamage * (1 - mitRatio)
	local isGuarding = player:GetAttribute("GuardActivo") == true
	if isGuarding then
		dmg *= (1 - EnemiesData.AI.GuardBlockExtraReduction)
	end

	local finalDmg = math.max(1, math.floor(dmg + 0.5))
	stats:RecordIncomingHit(player, knockDir, heavy)
	hum:TakeDamage(finalDmg)

	if isGuarding then
		Network.FireNearby(actionBroadcast, hrp.Position, GameConfig.Multiplayer.VfxNearRange, player, player, "GuardPulse", {})
		stats:GrantStat(player, "Defensa", EnemiesData.AI.GuardBlockDefGain, "(BLOQUEO!)")
		stats:SendPopup(player, {
			Text = string.format("BLOQUEADO (-%s)", MathUtils.FormatNumber(finalDmg)),
			Color = GameConfig.Colors.GuardCyan,
			WorldPos = hrp.Position + Vector3.new(0, 2.4, 0),
			Big = false,
		})
	else
		stats:SendPopup(player, {
			Text = string.format("-%s HP", MathUtils.FormatNumber(finalDmg)),
			Color = if heavy then Color3.fromRGB(255, 62, 62) else Color3.fromRGB(255, 110, 88),
			WorldPos = hrp.Position + Vector3.new(0, 2.4, 0),
			Big = heavy,
		})
		local push = MathUtils.SafeFlatUnit(knockDir, Vector3.new(0, 0, -1))
		local impulse = if heavy then 28 else 14
		hrp.AssemblyLinearVelocity = Vector3.new(push.X * impulse, if heavy then 14 else 6, push.Z * impulse)
	end
end

function EnemyAttacks.PerformKiBlast(
	services: Types.ServiceRegistry,
	actionBroadcast: RemoteEvent,
	rec: any,
	targetPos: Vector3
)
	local spec: Types.EnemySpec = rec.Spec
	local hrp: BasePart = rec.RootPart
	local dir = targetPos - hrp.Position
	if dir.Magnitude < 0.1 then
		return
	end
	dir = dir.Unit
	local origin = hrp.Position + dir * (2.5 * spec.Scale) + Vector3.new(0, 0.5 * spec.Scale, 0)
	local dist = math.min((targetPos - origin).Magnitude, EnemiesData.AI.EnemyKiBlastMaxRange)
	local endPos = origin + dir * dist
	local travelTime = math.clamp(dist / EnemiesData.AI.EnemyKiBlastSpeed, 0.12, 0.72)

	Network.FireNearby(actionBroadcast, origin, GameConfig.Multiplayer.VfxMidRange, nil, nil, "EnemyKiBlast", {
		npc = rec.Model,
		origin = origin,
		targetPos = endPos,
		duration = travelTime,
		color = spec.AuraColor,
		scale = if spec.IsBoss then 1.9 else 1.25,
	})

	task.delay(travelTime, function()
		if rec.State == "Dead" or not rec.Model.Parent then
			return
		end
		local hitRadius = EnemiesData.AI.EnemyKiBlastHitRadius * (if spec.IsBoss then 1.45 else 1.0)
		for _, player in ipairs(Players:GetPlayers()) do
			local pRoot = EnemyAttacks.GetLivingPlayerRoot(player)
			if pRoot and (pRoot.Position - endPos).Magnitude <= hitRadius then
				EnemyAttacks.DamagePlayer(services, actionBroadcast, player, spec.KiBlastDamage, dir, spec.IsBoss)
			end
		end
		if spec.IsBoss then
			services.DestructionService:TriggerBlast(endPos, 10.5, 1.45, spec.AuraColor, Vector3.new(0, 1, 0), false, nil, nil, 160)
		end
	end)
end

function EnemyAttacks.PerformBossShockwave(
	services: Types.ServiceRegistry,
	actionBroadcast: RemoteEvent,
	rec: any
)
	local spec: Types.EnemySpec = rec.Spec
	local center = rec.RootPart.Position
	Network.FireNearby(actionBroadcast, center, GameConfig.Multiplayer.VfxMidRange, nil, nil, "BossShockwave", {
		npc = rec.Model,
		position = center,
		color = spec.AuraColor,
		radius = EnemiesData.AI.BossShockwaveRadius,
	})

	services.DestructionService:TriggerBlast(center, 16.0, 2.2, spec.AuraColor, Vector3.new(0, 1, 0), false, nil, nil, 380)

	for _, player in ipairs(Players:GetPlayers()) do
		local pRoot = EnemyAttacks.GetLivingPlayerRoot(player)
		if pRoot then
			local delta = pRoot.Position - center
			if delta.Magnitude <= EnemiesData.AI.BossShockwaveRadius and math.abs(delta.Y) <= EnemiesData.AI.BossShockwaveRadius * 0.72 then
				EnemyAttacks.DamagePlayer(services, actionBroadcast, player, spec.Damage * 1.45, delta, true)
			end
		end
	end
end

return EnemyAttacks
