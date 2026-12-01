--!strict
-- ServerScriptService/Services/Combat/ActionHelpers.luau
-- Validacion Zero-Trust de posicion del cliente (anti-lag en roturas al correr/saltar),
-- carga de Ki con deduplicacion de crater local y sincronizacion de vuelo libre.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local ActionHelpers = {}

-- Acepta la posicion enviada por el cliente solo dentro de un radio seguro (Zero-Trust)
-- para eliminar el desfase visual al activar roturas corriendo, saltando o volando.
function ActionHelpers.ResolveClientPos(hrp: BasePart, payload: any, maxDelta: number?): Vector3
	if typeof(payload) == "table" and typeof(payload.clientPos) == "Vector3" then
		local delta = payload.clientPos - hrp.Position
		local limit = maxDelta or 18
		if delta.Magnitude <= limit then
			return payload.clientPos
		elseif delta.Magnitude > 0.01 then
			return hrp.Position + delta.Unit * limit
		end
	end
	return hrp.Position
end

function ActionHelpers.ShouldSkipLocalCrater(player: Player, payload: any): number?
	if typeof(payload) == "table" and payload.predictedCrater == true then
		return player.UserId
	end
	return nil
end

function ActionHelpers.HandleKiChargeStart(
	services: Types.ServiceRegistry,
	actionBroadcast: RemoteEvent,
	chargeCraterDone: { [Player]: boolean },
	player: Player,
	hrp: BasePart,
	payload: any
)
	local stats = services.StatsService
	local activeForm: Types.FormDef? = stats:GetActiveForm(player)
	local activeFormId = if activeForm then activeForm.Id else ""

	stats:ClearActionStates(player)
	player:SetAttribute("KiChargeActivo", true)
	chargeCraterDone[player] = false
	stats:ApplyCharacterScaling(player)

	local powerScale = stats:GetPowerScale(player)
	local effPower = stats:GetStat(player, "PoderEfectivo", stats:GetStat(player, "Poder", 10))
	local originPos = ActionHelpers.ResolveClientPos(hrp, payload, 18)
	actionBroadcast:FireAllClients(player, "KiChargeStart", {
		formId = activeFormId,
		powerScale = powerScale,
	})

	if effPower >= GameConfig.Voxel.MinKiChargeCarvePower then
		chargeCraterDone[player] = true
		local auraColor = if activeForm then activeForm.PrimaryColor else GameConfig.Colors.KiCyan
		local skipUid = ActionHelpers.ShouldSkipLocalCrater(player, payload)
		services.DestructionService:TriggerBlast(
			originPos,
			3.8 * powerScale,
			0.8 * powerScale,
			auraColor,
			Vector3.new(0, 1, 0),
			false,
			nil,
			player,
			nil,
			skipUid
		)
	end

	if stats:CheckCooldown(player, "AuraStartBurst", GameConfig.AuraPressure.StartBurstCooldown) then
		services.EnemyService:ApplyAuraPressure(player, originPos, true)
	end
end

function ActionHelpers.HandleKiChargeTick(
	services: Types.ServiceRegistry,
	chargeCraterDone: { [Player]: boolean },
	player: Player,
	hrp: BasePart,
	payload: any
)
	if player:GetAttribute("KiChargeActivo") ~= true then
		return
	end
	local stats = services.StatsService
	if not stats:CheckCooldown(player, "KiChargeTick", GameConfig.Cooldowns.KiChargeTick) then
		return
	end

	local kiMax = stats:GetStat(player, "KiMax", GameConfig.Scaling.BaseMaxKi)
	local kiGain = math.max(GameConfig.Costs.KiGainPerChargeTick, kiMax * GameConfig.Costs.KiGainChargePct)
	stats:AddKi(player, kiGain)
	stats:GrantStat(player, "Ki", 1, nil)

	local activeForm: Types.FormDef? = stats:GetActiveForm(player)
	local powerScale = stats:GetPowerScale(player)
	local cfg = GameConfig.Destruction
	local auraColor = if activeForm then activeForm.PrimaryColor else GameConfig.Colors.KiCyan
	local originPos = ActionHelpers.ResolveClientPos(hrp, payload, 16)

	local swayRadius = if activeForm
		then (activeForm.AuraWindRadius + cfg.KiChargeFormRadiusBonus) * (0.78 + powerScale * 0.34)
		else (cfg.KiChargeSwayRadius + (powerScale - 1) * cfg.KiChargePowerRadiusGain)
	local swayIntensity = if activeForm
		then (activeForm.AuraWindIntensity + 0.45) * (0.76 + powerScale * 0.28)
		else (cfg.KiChargeSwayIntensity * (0.85 + powerScale * 0.35))

	services.DestructionService:TriggerWindPulse(
		originPos,
		swayRadius,
		swayIntensity,
		powerScale >= 1.12 or activeForm ~= nil,
		auraColor,
		true
	)
	services.EnemyService:ApplyAuraPressure(player, originPos, true)

	local effPower = stats:GetStat(player, "PoderEfectivo", stats:GetStat(player, "Poder", 10))
	if not chargeCraterDone[player] and effPower >= GameConfig.Voxel.MinKiChargeCarvePower then
		chargeCraterDone[player] = true
		services.DestructionService:TriggerBlast(originPos, 3.8 * powerScale, 0.8 * powerScale, auraColor, Vector3.new(0, 1, 0), false, nil, player, 18)
	end
end

function ActionHelpers.HandleFlyToggle(
	services: Types.ServiceRegistry,
	actionBroadcast: RemoteEvent,
	player: Player,
	active: boolean
)
	local stats = services.StatsService
	if active then
		player:SetAttribute("PushupActivo", false)
	end
	player:SetAttribute("Volando", active)
	local activeForm: Types.FormDef? = stats:GetActiveForm(player)
	actionBroadcast:FireAllClients(player, if active then "FlyStart" else "FlyStop", {
		formId = if activeForm then activeForm.Id else "",
	})
end

return ActionHelpers
