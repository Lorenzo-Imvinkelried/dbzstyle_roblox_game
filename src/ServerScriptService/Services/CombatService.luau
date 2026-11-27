--!strict
-- ServerScriptService/Services/CombatService.luau
-- Autoridad de combate y entrenamiento (Zero-Trust):
-- cuerpo a cuerpo contra Dummies y Enemigos (acelerado por Agilidad),
-- estados mantenidos con empuje de aura por Fase/Poder, y Ki/Formas en Combat/KiCombat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))

local CombatFolder = script.Parent:WaitForChild("Combat")
local KiCombat = require(CombatFolder:WaitForChild("KiCombat"))
local AbilityCombat = require(CombatFolder:WaitForChild("AbilityCombat"))

local CombatService = {}

local _services: Types.ServiceRegistry
local _janitor = Janitor.new()
local _trainActionEvent: RemoteEvent
local _actionBroadcastEvent: RemoteEvent
local _chargeCraterDone: { [Player]: boolean } = {}

local function getLivingRoot(player: Player): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		return nil
	end
	return hrp
end

function CombatService:_handleAttack(player: Player, hrp: BasePart, payload: any)
	local stats = _services.StatsService
	local arena = _services.ArenaService
	local enemies = _services.EnemyService
	local combatCfg = GameConfig.Combat

	local agi = stats:GetEffectiveStat(player, "Agilidad")
	local attackCD = MathUtils.ComputeAttackCooldown(agi)
	if not stats:CheckCooldown(player, "Attack", attackCD) then
		return
	end

	stats:ClearActionStates(player)
	stats:ApplyCharacterScaling(player)

	local combo = 1
	if typeof(payload) == "table" and typeof(payload.combo) == "number" then
		combo = math.clamp(math.floor(payload.combo), 1, combatCfg.MaxComboHits)
	end

	local aimDir = hrp.CFrame.LookVector
	local isGroundSlam = false
	if typeof(payload) == "table" then
		if typeof(payload.dir) == "Vector3" and payload.dir.Magnitude > 0.01 then
			aimDir = payload.dir.Unit
		end
		if payload.groundSlam == true then
			isGroundSlam = true
		end
	end
	if aimDir.Y <= combatCfg.GroundSlamPitchY then
		isGroundSlam = true
	end

	local lookUnit = MathUtils.SafeFlatUnit(aimDir, Vector3.new(0, 0, -1))
	local effAtq = stats:GetEffectiveStat(player, "Ataque")
	local powerScale = stats:GetPowerScale(player)
	local activeForm: Types.FormDef? = stats:GetActiveForm(player)
	local comboMult = combatCfg.ComboMultipliers[combo] or 1.0
	local formDmgMult = if activeForm then activeForm.DamageMult else 1.0
	local dmg = (GameConfig.Scaling.BasePunchDamage * formDmgMult + effAtq * GameConfig.Scaling.DamagePerAttack) * comboMult
	local isHeavy = (combo == combatCfg.MaxComboHits) or isGroundSlam

	-- 1) Verificar Dummies
	local hitDummy: Model? = nil
	local bestDist = combatCfg.MeleeRange
	for _, dummy in ipairs(arena:GetDummies()) do
		local torso = dummy:FindFirstChild("Torso") :: BasePart?
		if torso then
			local toDummy = torso.Position - hrp.Position
			local flatVec = Vector3.new(toDummy.X, 0, toDummy.Z)
			local dist = flatVec.Magnitude
			if dist < bestDist then
				local dot = if dist > 0.01 then flatVec.Unit:Dot(lookUnit) else 1
				if dot > combatCfg.MeleeMinDot or dist <= combatCfg.MeleeCloseRange then
					bestDist = dist
					hitDummy = dummy
				end
			end
		end
	end

	-- 2) Verificar Enemigos patrullando / Boss (hasta MeleeMaxCleaveTargets en arco frontal)
	local hitEnemies: { Model } = {}
	local firstEnemyPos: Vector3? = nil
	for _, enemy in ipairs(enemies:GetLivingEnemies()) do
		local torso = enemy:FindFirstChild("Torso") :: BasePart?
		if torso then
			local scaleBonus = if enemy:GetAttribute("IsBoss") == true then 2.8 else 0.8
			local toEnemy = torso.Position - hrp.Position
			local flatVec = Vector3.new(toEnemy.X, 0, toEnemy.Z)
			local dist = flatVec.Magnitude
			if dist <= (combatCfg.MeleeRange + scaleBonus) and math.abs(toEnemy.Y) <= (7.5 + scaleBonus) then
				local dot = if dist > 0.01 then flatVec.Unit:Dot(lookUnit) else 1
				if dot > combatCfg.MeleeMinDot or dist <= (combatCfg.MeleeCloseRange + scaleBonus) then
					table.insert(hitEnemies, enemy)
					if not firstEnemyPos then
						firstEnemyPos = torso.Position - lookUnit * 0.9
					end
					if #hitEnemies >= combatCfg.MeleeMaxCleaveTargets then
						break
					end
				end
			end
		end
	end

	local impactColor = if activeForm then activeForm.PrimaryColor else GameConfig.Stats.Ataque.Color
	local hitPos = if isGroundSlam
		then (hrp.Position + lookUnit * 2.2 - Vector3.new(0, 2.2, 0))
		else (hrp.Position + aimDir * combatCfg.MeleeForwardImpactOffset + Vector3.new(0, 0.4, 0))

	local rawPunchBaseDmg = GameConfig.Scaling.BasePunchDamage + stats:GetStat(player, "Ataque", 1) * GameConfig.Scaling.DamagePerAttack
	local hitProp, propHitPos = _services.DestructionService:TriggerMeleeStrike(
		hrp.Position,
		aimDir,
		hitPos,
		powerScale,
		combo == combatCfg.MaxComboHits,
		isGroundSlam,
		impactColor,
		player,
		rawPunchBaseDmg * comboMult
	)
	if propHitPos then
		hitPos = propHitPos
	end

	local didHitEnemy = false
	local bestEnemyBonus = 1
	for _, enemy in ipairs(hitEnemies) do
		if enemies:DamageEnemy(enemy, dmg, lookUnit, player, isHeavy) then
			didHitEnemy = true
			bestEnemyBonus = math.max(bestEnemyBonus, enemies:GetEnemyHitBonus(enemy))
		end
	end
	if didHitEnemy and firstEnemyPos then
		hitPos = firstEnemyPos
	end

	if didHitEnemy then
		stats:GrantStat(player, "Ataque", bestEnemyBonus, "(COMBATE!)")
	elseif hitDummy then
		local torso = hitDummy:FindFirstChild("Torso") :: BasePart?
		if torso then
			hitPos = torso.Position - lookUnit * 0.8
		end
		local poder = stats:GetStat(player, "Poder", 0)
		local bonusMult, reqPower = arena:GetDummyBonusMultiplier(hitDummy, poder)
		arena:DamageDummy(hitDummy, dmg, lookUnit, player, isHeavy)
		local tag = if reqPower > 0
			then string.format("(REQ. %s PODER)", MathUtils.FormatNumber(reqPower))
			else string.format("(DUMMY x%d!)", bonusMult)
		stats:GrantStat(player, "Ataque", bonusMult, tag)
	else
		stats:GrantStat(player, "Ataque", 1, if isGroundSlam then "(IMPACTO SUELO!)" elseif hitProp then "(DESTRUCCIÓN!)" else nil)
	end

	Network.FireNearby(_actionBroadcastEvent, hitPos, GameConfig.Multiplayer.VfxNearRange, player, player, "Attack", {
		combo = combo,
		groundSlam = isGroundSlam,
		hitPos = hitPos,
		hitTarget = didHitEnemy or (hitDummy ~= nil) or hitProp or isGroundSlam,
		formId = if activeForm then activeForm.Id else "",
		powerScale = powerScale,
		animSpeed = MathUtils.ComputeAttackSpeedMult(agi),
	})
end

function CombatService:_onTrainAction(player: Player, action: string, payload: any)
	if typeof(action) ~= "string" then
		return
	end
	local hrp = getLivingRoot(player)
	if not hrp then
		return
	end

	local stats = _services.StatsService
	local activeForm: Types.FormDef? = stats:GetActiveForm(player)
	local activeFormId = if activeForm then activeForm.Id else ""

	if action == "Attack" then
		self:_handleAttack(player, hrp, payload)

	elseif action == "GuardStart" then
		stats:ClearActionStates(player)
		player:SetAttribute("GuardActivo", true)
		stats:ApplyCharacterScaling(player)
		_actionBroadcastEvent:FireAllClients(player, "GuardStart", {})

	elseif action == "GuardStop" then
		player:SetAttribute("GuardActivo", false)
		stats:ApplyCharacterScaling(player)
		_actionBroadcastEvent:FireAllClients(player, "GuardStop", {})

	elseif action == "GuardTick" then
		if player:GetAttribute("GuardActivo") ~= true then
			return
		end
		if not stats:CheckCooldown(player, "DefenseTick", GameConfig.Cooldowns.DefenseTick) then
			return
		end
		stats:GrantStat(player, "Defensa", 1, nil)
		Network.FireNearby(_actionBroadcastEvent, hrp.Position, GameConfig.Multiplayer.VfxNearRange, player, player, "GuardPulse", {})

	elseif action == "Dash" then
		if not stats:CheckCooldown(player, "AgilityDash", GameConfig.Cooldowns.AgilityDash) then
			return
		end
		stats:ClearActionStates(player)
		stats:ApplyCharacterScaling(player)
		stats:GrantStat(player, "Agilidad", 1, nil)
		Network.FireNearby(_actionBroadcastEvent, hrp.Position, GameConfig.Multiplayer.VfxNearRange, player, player, "Dash", { formId = activeFormId })

	elseif action == "PushupStart" then
		stats:ClearActionStates(player)
		player:SetAttribute("PushupActivo", true)
		stats:ApplyCharacterScaling(player)
		_actionBroadcastEvent:FireAllClients(player, "PushupStart", {})

	elseif action == "PushupStop" then
		player:SetAttribute("PushupActivo", false)
		stats:ApplyCharacterScaling(player)
		_actionBroadcastEvent:FireAllClients(player, "PushupStop", {})

	elseif action == "PushupTick" then
		if player:GetAttribute("PushupActivo") ~= true then
			return
		end
		if not stats:CheckCooldown(player, "VitalityTick", GameConfig.Cooldowns.VitalityTick) then
			return
		end
		stats:GrantStat(player, "Vitalidad", 1, nil)
		Network.FireNearby(_actionBroadcastEvent, hrp.Position, GameConfig.Multiplayer.VfxNearRange, player, player, "PushupPulse", {})

	elseif action == "KiChargeStart" then
		stats:ClearActionStates(player)
		player:SetAttribute("KiChargeActivo", true)
		_chargeCraterDone[player] = false
		stats:ApplyCharacterScaling(player)
		local powerScale = stats:GetPowerScale(player)
		_actionBroadcastEvent:FireAllClients(player, "KiChargeStart", {
			formId = activeFormId,
			powerScale = powerScale,
		})
		if powerScale >= GameConfig.Destruction.KiChargeCrackPowerThreshold then
			_chargeCraterDone[player] = true
			local auraColor = if activeForm then activeForm.PrimaryColor else GameConfig.Colors.KiCyan
			_services.DestructionService:TriggerBlast(hrp.Position, 4.8 * powerScale, 0.8 * powerScale, auraColor, Vector3.new(0, 1, 0), false, nil, player)
		end
		if stats:CheckCooldown(player, "AuraStartBurst", GameConfig.AuraPressure.StartBurstCooldown) then
			_services.EnemyService:ApplyAuraPressure(player, hrp.Position, true)
		end

	elseif action == "KiChargeStop" then
		player:SetAttribute("KiChargeActivo", false)
		_chargeCraterDone[player] = nil
		stats:ApplyCharacterScaling(player)
		_actionBroadcastEvent:FireAllClients(player, "KiChargeStop", {})

	elseif action == "KiChargeTick" then
		if player:GetAttribute("KiChargeActivo") ~= true then
			return
		end
		if not stats:CheckCooldown(player, "KiChargeTick", GameConfig.Cooldowns.KiChargeTick) then
			return
		end
		local kiMax = stats:GetStat(player, "KiMax", GameConfig.Scaling.BaseMaxKi)
		local kiGain = math.max(GameConfig.Costs.KiGainPerChargeTick, kiMax * GameConfig.Costs.KiGainChargePct)
		stats:AddKi(player, kiGain)
		stats:GrantStat(player, "Ki", 1, nil)

		local powerScale = stats:GetPowerScale(player)
		local cfg = GameConfig.Destruction
		local auraColor = if activeForm then activeForm.PrimaryColor else GameConfig.Colors.KiCyan
		local swayRadius = if activeForm
			then (activeForm.AuraWindRadius + cfg.KiChargeFormRadiusBonus) * (0.78 + powerScale * 0.34)
			else (cfg.KiChargeSwayRadius + (powerScale - 1) * cfg.KiChargePowerRadiusGain)
		local swayIntensity = if activeForm
			then (activeForm.AuraWindIntensity + 0.45) * (0.76 + powerScale * 0.28)
			else (cfg.KiChargeSwayIntensity * (0.85 + powerScale * 0.35))
		_services.DestructionService:TriggerWindPulse(hrp.Position, swayRadius, swayIntensity, powerScale >= 1.12 or activeForm ~= nil, auraColor, true)
		_services.EnemyService:ApplyAuraPressure(player, hrp.Position, true)

		if not _chargeCraterDone[player] and powerScale >= cfg.KiChargeCrackPowerThreshold then
			_chargeCraterDone[player] = true
			_services.DestructionService:TriggerBlast(hrp.Position, 4.8 * powerScale, 0.8 * powerScale, auraColor, Vector3.new(0, 1, 0), false, nil, player, 18)
		end

	elseif action == "KiBlast" then
		KiCombat.HandleKiBlast(_services, _actionBroadcastEvent, player, hrp, payload)

	elseif action == "ToggleSuper" then
		KiCombat.HandleToggleForm(_services, _actionBroadcastEvent, player, hrp)

	elseif action == "SelectForm" then
		KiCombat.HandleSelectForm(_services, _actionBroadcastEvent, player, hrp, payload)

	elseif action == "EquipAbility" then
		AbilityCombat.HandleEquip(_services, player, hrp, payload)

	elseif action == "UnequipAbility" then
		AbilityCombat.HandleUnequip(_services, player, payload)

	elseif action == "AbilityChargeStart" then
		AbilityCombat.HandleChargeStart(_services, _actionBroadcastEvent, player, hrp, payload)

	elseif action == "AbilityChargeCancel" then
		AbilityCombat.HandleChargeCancel(_services, _actionBroadcastEvent, player)

	elseif action == "AbilityChargeRelease" then
		AbilityCombat.HandleChargeRelease(_services, _actionBroadcastEvent, player, hrp, payload)
	end
end

function CombatService:Init(services: Types.ServiceRegistry)
	_services = services
	_trainActionEvent = Network.GetEvent(GameConfig.Remotes.TrainAction)
	_actionBroadcastEvent = Network.GetEvent(GameConfig.Remotes.ActionBroadcast)
end

function CombatService:Start()
	_janitor:Add(_trainActionEvent.OnServerEvent:Connect(function(player, action, payload)
		self:_onTrainAction(player, action, payload)
	end))
	_janitor:Add(Players.PlayerRemoving:Connect(function(player)
		_chargeCraterDone[player] = nil
		AbilityCombat.CleanupPlayer(player)
	end))
	_janitor:Add(task.spawn(function()
		while true do
			task.wait(0.20)
			AbilityCombat.StepCharging(_services)
		end
	end))
end

return CombatService
