--!strict
-- ReplicatedStorage/Shared/Utils/MathUtils.luau
-- Funciones matematicas puras, easing, formateo abreviado (K/M/B/T/Qa) y curvas de progresion.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local GameConfig = require(Config:WaitForChild("GameConfig"))

local MathUtils = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi" }

function MathUtils.FormatNumber(value: number): string
	local absVal = math.abs(value)
	local sign = if value < 0 then "-" else ""
	if absVal < 1000 then
		return sign .. tostring(math.floor(absVal + 0.5))
	end

	local idx = 1
	local scaled = absVal
	while scaled >= 1000 and idx < #SUFFIXES do
		scaled /= 1000
		idx += 1
	end

	local formatted: string
	if scaled >= 100 then
		formatted = string.format("%.0f", scaled)
	elseif scaled >= 10 then
		formatted = string.format("%.1f", scaled)
	else
		formatted = string.format("%.2f", scaled)
	end
	formatted = string.gsub(formatted, "%.0+$", "")
	formatted = string.gsub(formatted, "(%.%d)0+$", "%1")
	return sign .. formatted .. SUFFIXES[idx]
end

function MathUtils.FormatMult(mult: number): string
	if mult >= 1000 then
		return "x" .. MathUtils.FormatNumber(mult)
	elseif mult >= 100 then
		return string.format("x%.0f", mult)
	elseif mult >= 10 then
		local s = string.format("%.1f", mult)
		return "x" .. string.gsub(s, "%.0$", "")
	else
		local s = string.format("%.2f", mult)
		s = string.gsub(s, "%.0+$", "")
		s = string.gsub(s, "(%.%d)0+$", "%1")
		return "x" .. s
	end
end

function MathUtils.ApplyEase(t: number, mode: string?): number
	t = math.clamp(t, 0, 1)
	if mode == "QuadOut" then
		return 1 - (1 - t) * (1 - t)
	elseif mode == "QuadIn" then
		return t * t
	elseif mode == "ExpoOut" then
		return if t >= 1 then 1 else 1 - math.pow(2, -10 * t)
	elseif mode == "BackOut" then
		local c1 = 1.70158
		local c3 = c1 + 1
		return 1 + c3 * math.pow(t - 1, 3) + c1 * math.pow(t - 1, 2)
	elseif mode == "SineInOut" then
		return -(math.cos(math.pi * t) - 1) / 2
	end
	return t
end

function MathUtils.DegToCF(rotDeg: Vector3?, pos: Vector3?): CFrame
	local cf = if pos then CFrame.new(pos) else CFrame.identity
	if rotDeg then
		cf = cf * CFrame.Angles(math.rad(rotDeg.X), math.rad(rotDeg.Y), math.rad(rotDeg.Z))
	end
	return cf
end

function MathUtils.SafeFlatUnit(vec: Vector3, fallback: Vector3?): Vector3
	local flat = Vector3.new(vec.X, 0, vec.Z)
	if flat.Magnitude > 0.01 then
		return flat.Unit
	end
	return fallback or Vector3.new(0, 0, -1)
end

function MathUtils.ComputePowerLevel(ataque: number, defensa: number, agilidad: number, vitalidad: number, ki: number): number
	local w = GameConfig.PowerWeights
	return math.floor(
		ataque * w.Ataque
		+ defensa * w.Defensa
		+ agilidad * w.Agilidad
		+ vitalidad * w.Vitalidad
		+ ki * w.Ki
	)
end

function MathUtils.GetRank(powerLevel: number): (string, Color3)
	local currentName = GameConfig.Ranks[1].Name
	local currentColor = GameConfig.Ranks[1].Color
	for _, rank in ipairs(GameConfig.Ranks) do
		if powerLevel >= rank.MinPower then
			currentName = rank.Name
			currentColor = rank.Color
		end
	end
	return currentName, currentColor
end

function MathUtils.ComputeDamageMitigation(defensa: number): number
	local cfg = GameConfig.Scaling
	return math.min(cfg.MaxMitigationPercent, math.floor((defensa / (defensa + cfg.MitigationHalfPoint)) * 100))
end

-- Curva logaritmica suave pensada para escalar de 10 a 1T+ de Poder sin romper FPS ni fisica
function MathUtils.ComputePowerScale(powerLevel: number): number
	local cfg = GameConfig.PowerScaling
	local bonus = math.clamp(math.log(1 + math.max(powerLevel, 0) / cfg.Divisor) * cfg.LogSlope, 0, cfg.MaxBonus)
	return 1 + bonus
end

function MathUtils.ComputeAttackSpeedMult(agilidad: number): number
	local sc = GameConfig.Scaling
	local extra = math.max(0, agilidad - 1)
	local frac = extra / (extra + sc.AgilitySpeedHalfPoint)
	return 1 + (sc.MaxAttackSpeedMult - 1) * frac
end

function MathUtils.ComputeAttackCooldown(agilidad: number): number
	local mult = MathUtils.ComputeAttackSpeedMult(agilidad)
	return math.max(GameConfig.Scaling.MinAttackCooldown, GameConfig.Cooldowns.Attack / mult)
end

function MathUtils.ComputeKiSpeedMult(agilidad: number): number
	local sc = GameConfig.Scaling
	local extra = math.max(0, agilidad - 1)
	local frac = extra / (extra + sc.AgilitySpeedHalfPoint)
	return 1 + (sc.MaxKiBlastSpeedMult - 1) * frac
end

function MathUtils.ComputeKiBlastCooldown(agilidad: number): number
	local mult = MathUtils.ComputeKiSpeedMult(agilidad)
	return math.max(GameConfig.Scaling.MinKiBlastCooldown, GameConfig.Cooldowns.KiBlast / mult)
end

function MathUtils.ComputeKiBlastVelocity(agilidad: number): number
	local sc = GameConfig.Scaling
	local extra = math.max(0, agilidad - 1)
	local frac = extra / (extra + sc.AgilitySpeedHalfPoint)
	local projMult = 1 + (sc.MaxKiProjectileMult - 1) * frac
	return GameConfig.Combat.KiBlastSpeed * projMult
end

function MathUtils.ComputeKiBlastCost(kiMax: number): number
	local c = GameConfig.Costs
	return math.floor(math.clamp(math.max(c.KiBlast, kiMax * c.KiBlastPct), c.KiBlast, kiMax * 0.16) + 0.5)
end

-- Dano y radio de Presion de Aura (late-game): 0 si Poder < MinPower
function MathUtils.ComputeAuraPressure(
	powerLevel: number,
	formDamageMult: number?,
	isChargingKi: boolean
): (number, number)
	local cfg = GameConfig.AuraPressure
	if powerLevel < cfg.MinPower then
		return 0, 0
	end

	local excess = powerLevel - cfg.MinPower
	local hasForm = formDamageMult ~= nil and formDamageMult > 0
	local fFactor = if hasForm then math.pow(math.max(1, formDamageMult :: number), cfg.FormDamageExp) else cfg.BaseFormMult
	local modeMult = if isChargingKi
		then (if hasForm then cfg.ChargeFormModeMult else cfg.ChargeBaseModeMult)
		else cfg.PassiveModeMult

	local damage = math.max(1, math.floor(excess * cfg.DamagePerExcessPower * fFactor * modeMult + 0.5))
	local pScale = MathUtils.ComputePowerScale(powerLevel)
	local chargeBonus = if isChargingKi then 3.5 else 0
	local radius = math.clamp(cfg.BaseRadius + (pScale - 1) * 4.8 + chargeBonus, cfg.BaseRadius, cfg.MaxRadius)
	return damage, radius
end

return MathUtils
