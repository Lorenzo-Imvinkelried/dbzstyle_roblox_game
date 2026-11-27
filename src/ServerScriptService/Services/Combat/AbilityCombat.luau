--!strict
-- ServerScriptService/Services/Combat/AbilityCombat.luau
-- Autoridad Zero-Trust de Habilidades equipables (Slots 1..5) y Kamehameha cargable:
-- gestiona equipamiento, carga progresiva, rayo perforante, explosiones por objetivo y cooldowns.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local AbilitiesData = require(Shared:WaitForChild("Config"):WaitForChild("AbilitiesData"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))

local AbilityCombat = {}

type ChargeSession = {
	Ability: Types.AbilityDef,
	StartedAt: number,
	LastWindAt: number,
}

local _sessions: { [Player]: ChargeSession } = {}
local _cooldowns: { [Player]: { [string]: number } } = {}

local function isAbilityEquipped(player: Player, abilityId: string): boolean
	for slot = 1, AbilitiesData.MaxSlots do
		if player:GetAttribute("AbilitySlot_" .. tostring(slot)) == abilityId then
			return true
		end
	end
	return false
end

local function distPointToSegment(pt: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local lenSq = ab:Dot(ab)
	if lenSq < 0.0001 then
		return (pt - a).Magnitude
	end
	local t = math.clamp((pt - a):Dot(ab) / lenSq, 0, 1)
	local closest = a + ab * t
	return (pt - closest).Magnitude
end

function AbilityCombat.HandleEquip(services: Types.ServiceRegistry, player: Player, hrp: BasePart, payload: any)
	if typeof(payload) ~= "table" or typeof(payload.abilityId) ~= "string" then
		return
	end
	local ability = AbilitiesData.Get(payload.abilityId)
	if not ability then
		return
	end

	local stats = services.StatsService
	local poder = stats:GetStat(player, "Poder", 0)
	if poder < ability.MinPower then
		stats:SendPopup(player, {
			Text = string.format("Requiere Poder %s para %s", MathUtils.FormatNumber(ability.MinPower), ability.Name),
			Color = GameConfig.Colors.WarningGold,
			WorldPos = hrp.Position + Vector3.new(0, 2.4, 0),
			Big = false,
		})
		return
	end

	-- Quita duplicados si ya estaba en otro slot
	for i = 1, AbilitiesData.MaxSlots do
		local attr = "AbilitySlot_" .. tostring(i)
		if player:GetAttribute(attr) == ability.Id then
			player:SetAttribute(attr, "")
		end
	end

	local targetSlot: number? = nil
	if typeof(payload.slot) == "number" then
		local s = math.floor(payload.slot)
		if s >= 1 and s <= AbilitiesData.MaxSlots then
			targetSlot = s
		end
	end
	if not targetSlot then
		for i = 1, AbilitiesData.MaxSlots do
			local cur = player:GetAttribute("AbilitySlot_" .. tostring(i))
			if typeof(cur) ~= "string" or cur == "" then
				targetSlot = i
				break
			end
		end
	end
	local finalSlot = targetSlot or 1
	player:SetAttribute("AbilitySlot_" .. tostring(finalSlot), ability.Id)

	stats:SendPopup(player, {
		Text = string.format("%s equipada en [%d]", ability.Name, finalSlot),
		Color = ability.PrimaryColor,
		WorldPos = hrp.Position + Vector3.new(0, 2.4, 0),
		Big = false,
	})
end

function AbilityCombat.HandleUnequip(services: Types.ServiceRegistry, player: Player, payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if typeof(payload.slot) == "number" then
		local s = math.floor(payload.slot)
		if s >= 1 and s <= AbilitiesData.MaxSlots then
			player:SetAttribute("AbilitySlot_" .. tostring(s), "")
		end
		return
	end
	if typeof(payload.abilityId) == "string" then
		for i = 1, AbilitiesData.MaxSlots do
			local attr = "AbilitySlot_" .. tostring(i)
			if player:GetAttribute(attr) == payload.abilityId then
				player:SetAttribute(attr, "")
			end
		end
	end
end

function AbilityCombat.HandleChargeStart(
	services: Types.ServiceRegistry,
	actionBroadcast: RemoteEvent,
	player: Player,
	hrp: BasePart,
	payload: any
)
	if _sessions[player] or typeof(payload) ~= "table" or typeof(payload.abilityId) ~= "string" then
		return
	end
	local ability = AbilitiesData.Get(payload.abilityId)
	if not ability or not isAbilityEquipped(player, ability.Id) then
		return
	end

	local now = os.clock()
	local pCds = _cooldowns[player]
	if pCds and (pCds[ability.Id] or 0) > now then
		return
	end

	local stats = services.StatsService
	local kiCur = stats:GetStat(player, "KiActual", 0)
	local kiMax = stats:GetStat(player, "KiMax", GameConfig.Scaling.BaseMaxKi)
	local minCost = math.max(ability.MinKiFlat, kiMax * ability.MinKiCostPct)
	if kiCur < minCost then
		stats:SendPopup(player, {
			Text = "¡Sin Ki suficiente! Mantené C para cargar",
			Color = GameConfig.Colors.WarningGold,
			WorldPos = hrp.Position + Vector3.new(0, 2.4, 0),
			Big = false,
		})
		return
	end

	stats:ClearActionStates(player)
	player:SetAttribute("AbilityCharging", ability.Id)
	stats:ApplyCharacterScaling(player)

	_sessions[player] = {
		Ability = ability,
		StartedAt = now,
		LastWindAt = 0,
	}

	local pScale = stats:GetPowerScale(player)
	Network.FireNearby(actionBroadcast, hrp.Position, GameConfig.Multiplayer.VfxMidRange, player, player, "KameChargeStart", {
		abilityId = ability.Id,
		color = ability.PrimaryColor,
		coreColor = ability.CoreColor,
		maxChargeTime = ability.MaxChargeTime,
		powerScale = pScale,
	})
end

function AbilityCombat.HandleChargeCancel(services: Types.ServiceRegistry, actionBroadcast: RemoteEvent, player: Player)
	if not _sessions[player] then
		return
	end
	_sessions[player] = nil
	player:SetAttribute("AbilityCharging", "")
	services.StatsService:ApplyCharacterScaling(player)
	actionBroadcast:FireAllClients(player, "KameChargeStop", {})
end

function AbilityCombat.HandleChargeRelease(
	services: Types.ServiceRegistry,
	actionBroadcast: RemoteEvent,
	player: Player,
	hrp: BasePart,
	payload: any
)
	local session = _sessions[player]
	if not session then
		return
	end
	_sessions[player] = nil

	local ability = session.Ability
	local now = os.clock()
	local elapsed = math.max(0, now - session.StartedAt)
	local chargeRatio = math.clamp(
		(elapsed - ability.MinChargeTime) / math.max(ability.MaxChargeTime - ability.MinChargeTime, 0.1),
		0,
		1
	)

	local stats = services.StatsService
	local kiMax = stats:GetStat(player, "KiMax", GameConfig.Scaling.BaseMaxKi)
	local kiCur = stats:GetStat(player, "KiActual", 0)
	local costPct = ability.MinKiCostPct + (ability.MaxKiCostPct - ability.MinKiCostPct) * chargeRatio
	local kiCost = math.min(kiCur, math.floor(math.max(ability.MinKiFlat, kiMax * costPct) + 0.5))
	stats:AddKi(player, -kiCost)

	local pCds = _cooldowns[player]
	if not pCds then
		pCds = {}
		_cooldowns[player] = pCds
	end
	pCds[ability.Id] = now + ability.Cooldown * GameConfig.Cooldowns.ServerTolerance

	player:SetAttribute("AbilityCharging", "Firing")
	stats:ApplyCharacterScaling(player)
	task.delay(0.55, function()
		if player.Parent and player:GetAttribute("AbilityCharging") == "Firing" then
			player:SetAttribute("AbilityCharging", "")
			stats:ApplyCharacterScaling(player)
		end
	end)

	local dir = hrp.CFrame.LookVector
	if typeof(payload) == "table" and typeof(payload.dir) == "Vector3" and payload.dir.Magnitude > 0.01 then
		dir = payload.dir.Unit
	end

	local powerScale = stats:GetPowerScale(player)
	local activeForm: Types.FormDef? = stats:GetActiveForm(player)
	local formDmgMult = if activeForm then activeForm.DamageMult else 1.0
	local effKi = stats:GetEffectiveStat(player, "Ki")
	local dmgMult = ability.MinDamageMult + (ability.MaxDamageMult - ability.MinDamageMult) * chargeRatio
	local totalDmg = (GameConfig.Scaling.BaseKiBlastDamage * formDmgMult + effKi * GameConfig.Scaling.DamagePerKi) * dmgMult

	local range = (ability.MinRange + (ability.MaxRange - ability.MinRange) * chargeRatio) * (0.9 + math.min(powerScale, 3.0) * 0.12)
	local beamRadius = ability.MinBeamRadius + (ability.MaxBeamRadius - ability.MinBeamRadius) * chargeRatio
	local blastRadius = (ability.MinBlastRadius + (ability.MaxBlastRadius - ability.MinBlastRadius) * chargeRatio) * (0.85 + math.min(powerScale, 3.2) * 0.20)
	local origin = hrp.Position + dir * 3.8 + Vector3.new(0, 0.4, 0)

	-- Raycast del entorno (excluye Enemigos y Dummies para que el rayo los PERFORE y los haga explotar!)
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
	local hitMountain: Model? = nil
	if rayRes and rayRes.Instance then
		local m = rayRes.Instance:FindFirstAncestorOfClass("Model")
		if services.DestructionService:IsMountainModel(m) then
			hitMountain = m
		end
	end

	-- Dano perforante a TODOS los enemigos y dummies a lo largo del rayo + explosion final
	local explodedTargets: { Vector3 } = {}
	local hitCount = 0
	for _, enemy in ipairs(services.EnemyService:GetLivingEnemies()) do
		local torso = enemy:FindFirstChild("Torso") :: BasePart?
		if torso then
			local extraR = if enemy:GetAttribute("IsBoss") == true then 3.2 else 1.2
			local segDist = distPointToSegment(torso.Position, origin, endPos)
			local endDist = (torso.Position - endPos).Magnitude
			if segDist <= (beamRadius + extraR) or endDist <= (blastRadius + extraR) then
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
			local segDist = distPointToSegment(torso.Position, origin, endPos)
			local endDist = (torso.Position - endPos).Magnitude
			if segDist <= (beamRadius + 1.5) or endDist <= (blastRadius + 1.5) then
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

	local impactNormal = if (hitMountain and rayRes) then rayRes.Normal else Vector3.new(0, 1, 0)
	if rayRes or hitCount > 0 then
		local blastPower = (1.35 + chargeRatio * 2.65) * math.min(powerScale, 3.4)
		local rawKiBase = (GameConfig.Scaling.BaseKiBlastDamage + stats:GetStat(player, "Ki", 1) * GameConfig.Scaling.DamagePerKi) * dmgMult
		services.DestructionService:TriggerBlast(endPos, blastRadius, blastPower, ability.PrimaryColor, impactNormal, false, hitMountain, player, rawKiBase)
	end

	local kiReward = math.floor(2 + chargeRatio * 6 + math.min(hitCount, 3) * 2)
	stats:GrantStat(player, "Ki", kiReward, "(¡KAMEHAMEHA!)")
end

function AbilityCombat.StepCharging(services: Types.ServiceRegistry)
	local now = os.clock()
	for player, session in pairs(_sessions) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not player.Parent or not hrp or not hum or hum.Health <= 0 then
			_sessions[player] = nil
			if player.Parent then
				player:SetAttribute("AbilityCharging", "")
			end
		elseif now - session.LastWindAt >= 0.45 then
			session.LastWindAt = now
			local frac = math.clamp((now - session.StartedAt) / session.Ability.MaxChargeTime, 0, 1)
			local pScale = services.StatsService:GetPowerScale(player)
			local windR = (38 + frac * 72) * (0.78 + pScale * 0.30)
			local windInt = (0.85 + frac * 1.45) * (0.8 + pScale * 0.25)
			services.DestructionService:TriggerWindPulse(hrp.Position, windR, windInt, frac >= 0.25, session.Ability.PrimaryColor, true)
			services.EnemyService:ApplyAuraPressure(player, hrp.Position, true)
		end
	end
end

function AbilityCombat.CleanupPlayer(player: Player)
	_sessions[player] = nil
	_cooldowns[player] = nil
end

return AbilityCombat
