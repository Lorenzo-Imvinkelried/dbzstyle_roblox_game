--!strict
-- ServerScriptService/Services/StatsService.luau
-- Autoridad de stats del jugador, Formas activas, leaderstats, cooldowns Zero-Trust,
-- escalado fisico y limpieza de memoria por jugador con Janitor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local FormsData = require(Shared:WaitForChild("Config"):WaitForChild("FormsData"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))
local StatsRuntime = require(script.Parent:WaitForChild("Stats"):WaitForChild("StatsRuntime"))
local RagdollUtils = require(script.Parent:WaitForChild("Combat"):WaitForChild("RagdollUtils"))
local AbilitiesData = require(Shared:WaitForChild("Config"):WaitForChild("AbilitiesData"))

local StatsService = {}

type PlayerRuntime = {
	Cooldowns: { [string]: number },
	LastRank: string,
	LastHitDir: Vector3,
	LastHitHeavy: boolean,
	LeaderPoder: IntValue,
	LeaderRango: StringValue,
	Janitor: Janitor.JanitorObject,
}

local _services: Types.ServiceRegistry
local _players: { [Player]: PlayerRuntime } = {}
local _serviceJanitor = Janitor.new()
local _statPopupEvent: RemoteEvent
local _actionBroadcastEvent: RemoteEvent

function StatsService:GetStat(player: Player, key: string, defaultVal: number?): number
	local v = player:GetAttribute(key)
	if typeof(v) == "number" then
		return v
	end
	return defaultVal or 0
end

function StatsService:GetCombatStatMult(player: Player): number
	local activeForm = self:GetActiveForm(player)
	return if activeForm then activeForm.DamageMult else 1.0
end

function StatsService:GetEffectiveStat(player: Player, key: Types.StatKey): number
	local baseVal = self:GetStat(player, key, GameConfig.InitialStats[key] or 1)
	local mult = self:GetCombatStatMult(player)
	return math.floor(baseVal * mult + 0.5)
end

function StatsService:GetPowerScale(player: Player): number
	local effPower = self:GetStat(player, "PoderEfectivo", self:GetStat(player, "Poder", 10))
	return MathUtils.ComputePowerScale(effPower)
end

function StatsService:DeactivateForm(player: Player, silentPopup: boolean?)
	local prevForm = self:GetActiveForm(player)
	if not prevForm then
		return
	end
	local powerScale = self:GetPowerScale(player)
	player:SetAttribute("SuperActivo", false)
	player:SetAttribute("FormaActiva", "")
	self:UpdatePowerAndRank(player)
	self:ApplyCharacterScaling(player)

	_actionBroadcastEvent:FireAllClients(player, "SuperOff", {
		formId = prevForm.Id,
		powerScale = powerScale,
	})

	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		local dCfg = GameConfig.Destruction
		local miniRadius = prevForm.BlastRadius * dCfg.DetransformRadiusRatio * (0.75 + powerScale * 0.35)
		local miniPower = prevForm.BlastPower * dCfg.DetransformPowerRatio * powerScale
		_services.DestructionService:TriggerBlast(hrp.Position, miniRadius, miniPower, prevForm.PrimaryColor, Vector3.new(0, 1, 0), false, nil, player)

		if not silentPopup then
			self:SendPopup(player, {
				Text = "Forma base restaurada",
				Color = GameConfig.Colors.NeutralText,
				WorldPos = hrp.Position + Vector3.new(0, 2.4, 0),
				Big = false,
			})
		end
	end
end

function StatsService:GetEquippedForm(player: Player): Types.FormDef
	local id = player:GetAttribute("FormaEquipada")
	return FormsData.Get(if typeof(id) == "string" then id else nil)
end

function StatsService:GetActiveForm(player: Player): Types.FormDef?
	local id = player:GetAttribute("FormaActiva")
	if typeof(id) == "string" and id ~= "" then
		return FormsData.ById[id]
	end
	return nil
end

function StatsService:IsInGravityZone(player: Player): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return false
	end
	return _services.ArenaService:IsPositionInGravityZone(hrp.Position)
end

function StatsService:SendPopup(player: Player, payload: Types.StatPopupPayload)
	_statPopupEvent:FireClient(player, payload)
end

function StatsService:ApplyCharacterScaling(player: Player, healBonus: number?)
	StatsRuntime.ApplyCharacterScaling(self, player, healBonus)
end

function StatsService:ClearActionStates(player: Player)
	player:SetAttribute("GuardActivo", false)
	player:SetAttribute("KiChargeActivo", false)
	player:SetAttribute("PushupActivo", false)
	player:SetAttribute("AbilityCharging", "")
end

function StatsService:UpdatePowerAndRank(player: Player)
	local rt = _players[player]
	if not rt then
		return
	end

	local power = MathUtils.ComputePowerLevel(
		self:GetStat(player, "Ataque", 1),
		self:GetStat(player, "Defensa", 1),
		self:GetStat(player, "Agilidad", 1),
		self:GetStat(player, "Vitalidad", 1),
		self:GetStat(player, "Ki", 1)
	)
	local effPower = math.floor(power * self:GetCombatStatMult(player) + 0.5)
	local rankName, rankColor = MathUtils.GetRank(power)

	player:SetAttribute("Poder", power)
	player:SetAttribute("PoderEfectivo", effPower)
	player:SetAttribute("Rango", rankName)
	rt.LeaderPoder.Value = math.min(effPower, 9000000000000000000)
	rt.LeaderRango.Value = rankName

	if rt.LastRank ~= "" and rt.LastRank ~= rankName then
		rt.LastRank = rankName
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			self:SendPopup(player, {
				Text = "¡NUEVO RANGO: " .. string.upper(rankName) .. "!",
				Color = rankColor,
				WorldPos = hrp.Position + Vector3.new(0, 3.2, 0),
				Big = true,
			})
		end
	else
		rt.LastRank = rankName
	end
end

function StatsService:GrantStat(
	player: Player,
	statKey: Types.StatKey,
	baseAmount: number,
	reasonTag: string?,
	silentPopup: boolean?
): number
	local mult = 1
	local activeForm = self:GetActiveForm(player)
	if activeForm then
		mult *= activeForm.StatMult
	end
	if self:IsInGravityZone(player) then
		mult *= GameConfig.Multipliers.GravityZoneBonus
	end

	local gained = math.max(1, math.floor(baseAmount * mult + 0.5))
	local current = self:GetStat(player, statKey, 1)
	player:SetAttribute(statKey, current + gained)

	self:UpdatePowerAndRank(player)
	local healBonus = if statKey == "Vitalidad" then GameConfig.Costs.VitalityHealOnTrain else nil
	self:ApplyCharacterScaling(player, healBonus)

	if not silentPopup then
		local meta = GameConfig.Stats[statKey]
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if meta and hrp then
			local text = string.format("+%s %s", MathUtils.FormatNumber(gained), string.upper(meta.ShortLabel))
			if reasonTag and reasonTag ~= "" then
				text ..= " " .. reasonTag
			end
			self:SendPopup(player, {
				StatKey = statKey,
				Amount = gained,
				Text = text,
				Color = meta.Color,
				WorldPos = hrp.Position + Vector3.new(0, 2.2, 0),
				Big = false,
			})
		end
	end
	return gained
end

function StatsService:CheckCooldown(player: Player, actionKey: string, baseCooldown: number): boolean
	local rt = _players[player]
	if not rt then
		return false
	end
	local now = os.clock()
	local last = rt.Cooldowns[actionKey] or 0
	if now - last < (baseCooldown * GameConfig.Cooldowns.ServerTolerance) then
		return false
	end
	rt.Cooldowns[actionKey] = now
	return true
end

function StatsService:AddKi(player: Player, delta: number)
	local cur = self:GetStat(player, "KiActual", 0)
	local maxKi = self:GetStat(player, "KiMax", GameConfig.Scaling.BaseMaxKi)
	player:SetAttribute("KiActual", math.clamp(cur + delta, 0, maxKi))
end

function StatsService:RecordIncomingHit(player: Player, hitDir: Vector3, heavy: boolean)
	local rt = _players[player]
	if rt then
		rt.LastHitDir = hitDir
		rt.LastHitHeavy = heavy
	end
end

function StatsService:_onPlayerAdded(player: Player)
	local playerJanitor = Janitor.new()

	for statKey, initVal in pairs(GameConfig.InitialStats) do
		player:SetAttribute(statKey, initVal)
	end

	local initKiMax = GameConfig.Scaling.BaseMaxKi + GameConfig.InitialStats.Ki * GameConfig.Scaling.KiPerStat
	player:SetAttribute("KiMax", initKiMax)
	player:SetAttribute("KiActual", initKiMax)
	player:SetAttribute("FormaEquipada", FormsData.DefaultFormId)
	player:SetAttribute("FormaActiva", "")
	player:SetAttribute("SuperActivo", false)
	player:SetAttribute("GuardActivo", false)
	player:SetAttribute("KiChargeActivo", false)
	player:SetAttribute("PushupActivo", false)
	player:SetAttribute("Volando", false)
	player:SetAttribute("EnZonaGravedad", false)
	player:SetAttribute("AbilityCharging", "")
	for slot = 1, AbilitiesData.MaxSlots do
		player:SetAttribute("AbilitySlot_" .. tostring(slot), "")
	end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player
	playerJanitor:Add(leaderstats)

	local poderVal = Instance.new("IntValue")
	poderVal.Name = "Poder"
	poderVal.Value = 0
	poderVal.Parent = leaderstats

	local rangoVal = Instance.new("StringValue")
	rangoVal.Name = "Rango"
	rangoVal.Value = GameConfig.Ranks[1].Name
	rangoVal.Parent = leaderstats

	_players[player] = {
		Cooldowns = {},
		LastRank = "",
		LastHitDir = Vector3.new(0, 0, 1),
		LastHitHeavy = false,
		LeaderPoder = poderVal,
		LeaderRango = rangoVal,
		Janitor = playerJanitor,
	}

	self:UpdatePowerAndRank(player)

	local function resetFormOnDeath()
		if not _players[player] then
			return
		end
		local wasSuper = (player:GetAttribute("SuperActivo") == true)
			or (typeof(player:GetAttribute("FormaActiva")) == "string" and player:GetAttribute("FormaActiva") ~= "")
		self:ClearActionStates(player)
		player:SetAttribute("Volando", false)
		if wasSuper then
			player:SetAttribute("SuperActivo", false)
			player:SetAttribute("FormaActiva", "")
			self:UpdatePowerAndRank(player)
			_actionBroadcastEvent:FireAllClients(player, "SuperOff", {
				formId = "",
				powerScale = 1,
			})
		end
	end

	local function onCharacterSpawned(char: Model)
		resetFormOnDeath()
		RagdollUtils.TagCharacterCollision(char, playerJanitor)
		local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
		if hum and _players[player] then
			RagdollUtils.PrepareHumanoid(hum)
			playerJanitor:Add(hum.Died:Once(function()
				resetFormOnDeath()
				local rt = _players[player]
				if rt and char.Parent then
					RagdollUtils.Apply(char, rt.LastHitDir, rt.LastHitHeavy, false)
				end
			end), "CharDied")
		end
		task.wait(GameConfig.ServerLoop.RespawnSyncDelay)
		if not _players[player] then
			return
		end
		self:ApplyCharacterScaling(player)
		local kiMax = self:GetStat(player, "KiMax", GameConfig.Scaling.BaseMaxKi)
		player:SetAttribute("KiActual", kiMax)
	end

	playerJanitor:Add(player.CharacterAdded:Connect(onCharacterSpawned))
	if player.Character then
		task.spawn(onCharacterSpawned, player.Character)
	end
end

function StatsService:_onPlayerRemoving(player: Player)
	local rt = _players[player]
	if rt then
		rt.Janitor:Destroy()
		_players[player] = nil
	end
end

function StatsService:Init(services: Types.ServiceRegistry)
	_services = services
	_statPopupEvent = Network.GetEvent(GameConfig.Remotes.StatPopup)
	_actionBroadcastEvent = Network.GetEvent(GameConfig.Remotes.ActionBroadcast)
end

function StatsService:Start()
	_serviceJanitor:Add(Players.PlayerAdded:Connect(function(p)
		self:_onPlayerAdded(p)
	end))
	_serviceJanitor:Add(Players.PlayerRemoving:Connect(function(p)
		self:_onPlayerRemoving(p)
	end))

	for _, p in ipairs(Players:GetPlayers()) do
		self:_onPlayerAdded(p)
	end

	StatsRuntime.StartTickLoop(_serviceJanitor, self, _services)
end

return StatsService
