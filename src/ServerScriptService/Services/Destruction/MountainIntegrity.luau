--!strict
-- ServerScriptService/Services/Destruction/MountainIntegrity.luau
-- Integridad estructural de montanas (20,000 HP), escalado por Poder/Forma y regeneracion pasiva.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local PropRegistry = require(script.Parent:WaitForChild("PropRegistry"))

local MountainIntegrity = {}

function MountainIntegrity.ComputeDamage(services: Types.ServiceRegistry, baseDamage: number, attacker: Player?): number
	local cfg = GameConfig.Destruction
	local pScale = 1.0
	local formMult = 1.0
	if attacker and services and services.StatsService then
		pScale = services.StatsService:GetPowerScale(attacker)
		local activeForm: Types.FormDef? = services.StatsService:GetActiveForm(attacker)
		if activeForm then
			formMult = activeForm.DamageMult
		end
	end
	return baseDamage * math.pow(pScale, cfg.MountainDamagePowerExp) * math.pow(formMult, cfg.MountainDamageFormExp)
end

function MountainIntegrity.ApplyDamage(
	services: Types.ServiceRegistry,
	record: PropRegistry.PropRecord,
	impactPos: Vector3,
	structuralDamage: number,
	attacker: Player?,
	crackedList: { Vector3 },
	collapsedList: { Types.MountainCollapseItem },
	onRegrown: (PropRegistry.PropRecord) -> ()
)
	local cfg = GameConfig.Destruction
	local dmg = math.max(1, structuralDamage)
	record.CurrentHP = math.max(0, record.CurrentHP - dmg)

	if record.CurrentHP <= 0 then
		PropRegistry.MarkBroken(record, cfg.MountainRegenTime, onRegrown)
		table.insert(collapsedList, {
			Position = record.Position,
			Size = record.BoundsSize,
			Color = record.MainColor,
		})
		if attacker and services and services.StatsService then
			services.StatsService:SendPopup(attacker, {
				Text = "¡MONTAÑA DESTRUIDA!",
				Color = GameConfig.Colors.SuperGold,
				WorldPos = impactPos + Vector3.new(0, 3.0, 0),
				Big = true,
			})
		end
		return
	end

	local pct = (record.CurrentHP / math.max(record.MaxHP, 1)) * 100
	if dmg >= 220 then
		table.insert(crackedList, impactPos)
	end
	if attacker and services and services.StatsService then
		local msg = if dmg < 100
			then string.format("Montaña intacta (%.1f%%) — ¡Más Poder!", pct)
			else string.format("Montaña: %.0f%% HP (-%s)", pct, MathUtils.FormatNumber(math.floor(dmg + 0.5)))
		services.StatsService:SendPopup(attacker, {
			Text = msg,
			Color = if dmg < 100 then GameConfig.Colors.NeutralText else GameConfig.Colors.DamageNormal,
			WorldPos = impactPos + Vector3.new(0, 2.2, 0),
			Big = false,
		})
	end
end

function MountainIntegrity.StartRegenLoop(janitor: Janitor.JanitorObject)
	local dt = GameConfig.Destruction.MountainRegenTickInterval
	local regenPerTick = GameConfig.Destruction.MountainRegenPerSec * dt
	janitor:Add(task.spawn(function()
		while true do
			task.wait(dt)
			for _, m in ipairs(PropRegistry.GetMountains()) do
				if not m.Destroyed and m.CurrentHP < m.MaxHP then
					m.CurrentHP = math.min(m.MaxHP, m.CurrentHP + regenPerTick)
				end
			end
		end
	end))
end

return MountainIntegrity
