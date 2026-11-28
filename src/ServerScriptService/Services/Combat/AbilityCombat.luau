--!strict
-- ServerScriptService/Services/Combat/AbilityCombat.luau
-- Coordinador Zero-Trust de sesiones de carga, cooldowns y detonacion por muerte de habilidades.
-- Delega equipamiento a AbilityLoadout y resolucion de impactos/rayos a KameResolution.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local AbilitiesData = require(Shared:WaitForChild("Config"):WaitForChild("AbilitiesData"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))

local AbilityLoadout = require(script.Parent:WaitForChild("AbilityLoadout"))
local KameResolution = require(script.Parent:WaitForChild("KameResolution"))

local AbilityCombat = {}

type ChargeSession = {
	Ability: Types.AbilityDef,
	StartedAt: number,
	LastWindAt: number,
	LastPos: Vector3,
	DiedConn: RBXScriptConnection?,
}

local _sessions: { [Player]: ChargeSession } = {}
local _cooldowns: { [Player]: { [string]: number } } = {}

local function clearSession(player: Player): ChargeSession?
	local session = _sessions[player]
	if session then
		_sessions[player] = nil
		if session.DiedConn then
			session.DiedConn:Disconnect()
			session.DiedConn = nil
		end
	end
	return session
end

local function computeChargeRatio(ability: Types.AbilityDef, startedAt: number, now: number): number
	local elapsed = math.max(0, now - startedAt)
	return math.clamp((elapsed - ability.MinChargeTime) / math.max(ability.MaxChargeTime - ability.MinChargeTime, 0.1), 0, 1)
end

local function stampCooldown(player: Player, ability: Types.AbilityDef, now: number)
	local pCds = _cooldowns[player]
	if not pCds then
		pCds = {}
		_cooldowns[player] = pCds
	end
	pCds[ability.Id] = now + ability.Cooldown * GameConfig.Cooldowns.ServerTolerance
end

local function detonateOnDeath(services: Types.ServiceRegistry, actionBroadcast: RemoteEvent, player: Player)
	local session = clearSession(player)
	if not session then
		return
	end
	local now = os.clock()
	local chargeRatio = computeChargeRatio(session.Ability, session.StartedAt, now)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local detonatePos = if hrp then hrp.Position else session.LastPos

	if player.Parent then
		player:SetAttribute("AbilityCharging", "")
		stampCooldown(player, session.Ability, now)
	end
	KameResolution.DetonateAt(services, actionBroadcast, player, session.Ability, detonatePos, chargeRatio)
end

function AbilityCombat.HandleEquip(services: Types.ServiceRegistry, player: Player, hrp: BasePart, payload: any)
	AbilityLoadout.HandleEquip(services, player, hrp, payload)
end

function AbilityCombat.HandleUnequip(_services: Types.ServiceRegistry, player: Player, payload: any)
	AbilityLoadout.HandleUnequip(player, payload)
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
	if not ability or not AbilityLoadout.IsEquipped(player, ability.Id) then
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
	if kiCur < math.max(ability.MinKiFlat, kiMax * ability.MinKiCostPct) then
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

	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local diedConn = if hum then hum.Died:Once(function()
		detonateOnDeath(services, actionBroadcast, player)
	end) else nil

	_sessions[player] = {
		Ability = ability,
		StartedAt = now,
		LastWindAt = 0,
		LastPos = hrp.Position,
		DiedConn = diedConn,
	}

	Network.FireNearby(actionBroadcast, hrp.Position, GameConfig.Multiplayer.VfxMidRange, player, player, "KameChargeStart", {
		abilityId = ability.Id,
		color = ability.PrimaryColor,
		coreColor = ability.CoreColor,
		maxChargeTime = ability.MaxChargeTime,
		powerScale = stats:GetPowerScale(player),
	})
end

function AbilityCombat.HandleChargeCancel(services: Types.ServiceRegistry, actionBroadcast: RemoteEvent, player: Player)
	if not clearSession(player) then
		return
	end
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
	local session = clearSession(player)
	if not session then
		return
	end

	local ability = session.Ability
	local now = os.clock()
	local chargeRatio = computeChargeRatio(ability, session.StartedAt, now)

	local stats = services.StatsService
	local kiMax = stats:GetStat(player, "KiMax", GameConfig.Scaling.BaseMaxKi)
	local kiCur = stats:GetStat(player, "KiActual", 0)
	local costPct = ability.MinKiCostPct + (ability.MaxKiCostPct - ability.MinKiCostPct) * chargeRatio
	stats:AddKi(player, -math.min(kiCur, math.floor(math.max(ability.MinKiFlat, kiMax * costPct) + 0.5)))
	stampCooldown(player, ability, now)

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
	KameResolution.FireBeam(services, actionBroadcast, player, hrp, ability, dir, chargeRatio)
end

function AbilityCombat.StepCharging(services: Types.ServiceRegistry, actionBroadcast: RemoteEvent)
	local now = os.clock()
	for player, session in pairs(_sessions) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not player.Parent then
			clearSession(player)
		elseif not hrp or not hum or hum.Health <= 0 then
			detonateOnDeath(services, actionBroadcast, player)
		else
			session.LastPos = hrp.Position
			if now - session.LastWindAt >= 0.45 then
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
end

function AbilityCombat.CleanupPlayer(player: Player)
	clearSession(player)
	_cooldowns[player] = nil
end

return AbilityCombat
