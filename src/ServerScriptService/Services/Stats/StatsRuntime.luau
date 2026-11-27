--!strict
-- ServerScriptService/Services/Stats/StatsRuntime.luau
-- Submodulo de StatsService: escalado fisico del personaje y loop de servidor
-- (Zona de Gravedad, consumo/regen de Ki y viento ambiental del aura activa sobre arboles).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local StatsRuntime = {}

function StatsRuntime.ApplyCharacterScaling(statsService: any, player: Player, healBonus: number?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end

	local agi = statsService:GetEffectiveStat(player, "Agilidad")
	local vit = statsService:GetEffectiveStat(player, "Vitalidad")
	local kiStat = statsService:GetEffectiveStat(player, "Ki")

	local activeForm: Types.FormDef? = statsService:GetActiveForm(player)
	local isGuarding = player:GetAttribute("GuardActivo") == true
	local isCharging = player:GetAttribute("KiChargeActivo") == true
	local isPushup = player:GetAttribute("PushupActivo") == true
	local abilityCharging = player:GetAttribute("AbilityCharging")
	local isUsingAbility = typeof(abilityCharging) == "string" and abilityCharging ~= ""

	local scaling = GameConfig.Scaling
	local movement = GameConfig.Movement

	local newMaxHP = scaling.BaseMaxHealth + math.floor(vit * scaling.HealthPerVitality)
	if hum.MaxHealth ~= newMaxHP then
		local ratio = if hum.MaxHealth > 0 then hum.Health / hum.MaxHealth else 1
		hum.MaxHealth = newMaxHP
		hum.Health = math.clamp(newMaxHP * ratio, 1, newMaxHP)
	end
	if healBonus and healBonus > 0 then
		local pctHeal = hum.MaxHealth * GameConfig.Costs.VitalityHealPct
		hum.Health = math.min(hum.MaxHealth, hum.Health + math.max(healBonus, pctHeal))
	end

	local oldMaxKi = statsService:GetStat(player, "KiMax", scaling.BaseMaxKi)
	local oldCurKi = statsService:GetStat(player, "KiActual", oldMaxKi)
	local newMaxKi = scaling.BaseMaxKi + math.floor(kiStat * scaling.KiPerStat)
	player:SetAttribute("KiMax", newMaxKi)
	if oldMaxKi ~= newMaxKi and oldMaxKi > 0 then
		local kiRatio = math.clamp(oldCurKi / oldMaxKi, 0, 1)
		player:SetAttribute("KiActual", math.clamp(newMaxKi * kiRatio, 0, newMaxKi))
	elseif oldCurKi > newMaxKi then
		player:SetAttribute("KiActual", newMaxKi)
	end

	hum.UseJumpPower = true
	if isPushup or isCharging or isUsingAbility then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
	elseif isGuarding then
		hum.WalkSpeed = movement.GuardWalkSpeed
		hum.JumpPower = movement.GuardJumpPower
	else
		local baseSpeed = scaling.BaseWalkSpeed + agi * scaling.WalkSpeedPerAgility
		local formExtra = if activeForm then activeForm.SpeedBonus else 0
		hum.WalkSpeed = math.min(baseSpeed + formExtra, scaling.MaxWalkSpeed + formExtra)

		local jump = scaling.BaseJumpPower + agi * scaling.JumpPowerPerAgility
		hum.JumpPower = math.min(jump, scaling.MaxJumpPower)
	end
end

function StatsRuntime.StartTickLoop(
	janitor: Janitor.JanitorObject,
	statsService: any,
	services: Types.ServiceRegistry
)
	local dt = GameConfig.ServerLoop.TickInterval
	local windInterval = GameConfig.Destruction.AuraWindTickInterval
	local windAccum = 0

	janitor:Add(task.spawn(function()
		while true do
			task.wait(dt)
			windAccum += dt
			local emitAuraWind = false
			if windAccum >= windInterval then
				windAccum -= windInterval
				emitAuraWind = true
			end

			for _, player in ipairs(Players:GetPlayers()) do
				local inGrav = statsService:IsInGravityZone(player)
				if player:GetAttribute("EnZonaGravedad") ~= inGrav then
					player:SetAttribute("EnZonaGravedad", inGrav)
				end

				local kiCur = statsService:GetStat(player, "KiActual", 0)
				local kiMax = statsService:GetStat(player, "KiMax", GameConfig.Scaling.BaseMaxKi)
				local activeForm: Types.FormDef? = statsService:GetActiveForm(player)
				local isCharging = player:GetAttribute("KiChargeActivo") == true

				if activeForm and not isCharging then
					local drainPerSec = math.max(activeForm.KiDrainPerSec, kiMax * activeForm.KiDrainPct)
					local nextKi = math.max(0, kiCur - drainPerSec * dt)
					player:SetAttribute("KiActual", nextKi)
					if nextKi <= 0 then
						statsService:DeactivateForm(player, true)
					elseif emitAuraWind then
						local char = player.Character
						local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
						local hum = char and char:FindFirstChildOfClass("Humanoid")
						if hrp and hum and hum.Health > 0 then
							local pScale = statsService:GetPowerScale(player)
							local windRadius = activeForm.AuraWindRadius * (0.72 + pScale * 0.34)
							local windIntensity = activeForm.AuraWindIntensity * (0.68 + pScale * 0.28)
							services.DestructionService:TriggerWindPulse(
								hrp.Position,
								windRadius,
								windIntensity,
								false,
								activeForm.PrimaryColor,
								true
							)
							services.EnemyService:ApplyAuraPressure(player, hrp.Position, false)
						end
					end
				elseif not activeForm and not isCharging and kiCur < kiMax then
					local regenPerSec = math.max(GameConfig.Costs.PassiveKiRegenPerSec, kiMax * GameConfig.Costs.PassiveKiRegenPct)
					player:SetAttribute("KiActual", math.min(kiMax, kiCur + regenPerSec * dt))
				end
			end
		end
	end))
end

return StatsRuntime
