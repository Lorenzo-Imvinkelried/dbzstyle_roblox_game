--!strict
-- ServerScriptService/Services/EnemyService.luau
-- Servicio autoritativo de enemigos patrullando y Boss solitario:
-- gestiona spawn, dano recibido, aggro, recompensas de stats y respawn.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local EnemiesData = require(Shared:WaitForChild("Config"):WaitForChild("EnemiesData"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))

local EnemiesFolder = script.Parent:WaitForChild("Enemies")
local EnemyBuilder = require(EnemiesFolder:WaitForChild("EnemyBuilder"))
local EnemyAI = require(EnemiesFolder:WaitForChild("EnemyAI"))
local RagdollUtils = require(script.Parent:WaitForChild("Combat"):WaitForChild("RagdollUtils"))

local EnemyService = {}

local _services: Types.ServiceRegistry
local _janitor = Janitor.new()
local _dummyHitEvent: RemoteEvent
local _actionBroadcastEvent: RemoteEvent
local _worldFolder: Folder

local _recordsByModel: { [Model]: EnemyAI.EnemyRecord } = {}
local _allRecords: { EnemyAI.EnemyRecord } = {}

local function refreshEnemyUI(rec: EnemyAI.EnemyRecord)
	local hp = math.max(0, rec.Humanoid.Health)
	local maxHP = math.max(1, rec.Spec.MaxHP)
	local ratio = math.clamp(hp / maxHP, 0, 1)
	TweenService:Create(rec.BarFill, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(ratio, 1),
	}):Play()

	if hp <= 0 then
		rec.HpText.Text = "¡DERROTADO!"
		rec.HpText.TextColor3 = GameConfig.Colors.WarningGold
	else
		rec.HpText.Text = string.format("%s / %s", MathUtils.FormatNumber(math.ceil(hp)), MathUtils.FormatNumber(maxHP))
		rec.HpText.TextColor3 = Color3.fromRGB(220, 228, 240)
	end
end

local function spawnEnemyFromSpec(spec: Types.EnemySpec): EnemyAI.EnemyRecord
	local built = EnemyBuilder.Create(spec, _worldFolder)
	local now = os.clock()
	local rec: EnemyAI.EnemyRecord = {
		Spec = spec,
		Model = built.Model,
		Humanoid = built.Humanoid,
		RootPart = built.RootPart,
		Torso = built.Torso,
		BarFill = built.BarFill,
		HpText = built.HpText,
		StateLabel = built.StateLabel,
		FlashParts = built.FlashParts,
		Contributors = {},
		State = "Patrol",
		TargetPlayer = nil,
		PatrolGoal = nil,
		PatrolWaitUntil = now + math.random() * 1.5,
		NextAttackTime = 0,
		NextKiTime = now + 2.0,
		NextShockwaveTime = now + 4.5,
		TelegraphEndTime = 0,
		ComboIdx = 0,
		HitSerial = 0,
		LastHitDir = Vector3.new(0, 0, -1),
		LastHitHeavy = false,
	}
	_recordsByModel[built.Model] = rec
	return rec
end

local function grantKillRewards(attacker: Player?, spec: Types.EnemySpec, deathPos: Vector3)
	if not attacker or not attacker.Parent then
		return
	end
	local stats = _services.StatsService
	local rewardOrder: { Types.StatKey } = { "Ataque", "Defensa", "Agilidad", "Vitalidad", "Ki" }
	local rewardsMap = spec.Rewards :: { [string]: number? }
	local summaryParts: { string } = {}

	-- Otorga todos los stats en silencio y resume en 1 sola linea limpia (cero lluvia de texto!)
	for _, key in ipairs(rewardOrder) do
		local amount = rewardsMap[key]
		if amount and amount > 0 then
			local gained = stats:GrantStat(attacker, key, amount, nil, true)
			local shortLbl = GameConfig.Stats[key].ShortLabel
			table.insert(summaryParts, string.format("+%s %s", MathUtils.FormatNumber(gained), shortLbl))
		end
	end

	stats:SendPopup(attacker, {
		Text = if spec.IsBoss
			then "¡BOSS DERROTADO!"
			else string.format("¡%s DERROTADO!", string.upper(spec.Name)),
		Color = if spec.IsBoss then GameConfig.Colors.SuperGold else spec.AuraColor,
		WorldPos = deathPos + Vector3.new(0, 3.2, 0),
		Big = true,
	})

	if #summaryParts > 0 then
		local summaryText = table.concat(summaryParts, " • ")
		task.delay(0.16, function()
			if attacker.Parent then
				stats:SendPopup(attacker, {
					Text = summaryText,
					Color = Color3.fromRGB(165, 245, 195),
					WorldPos = deathPos + Vector3.new(0, 1.9, 0),
					Big = false,
				})
			end
		end)
	end
end

function EnemyService:_handleDeath(rec: EnemyAI.EnemyRecord, idxInList: number, killer: Player?)
	if rec.State == "Dead" then
		return
	end
	rec.State = "Dead"
	rec.TargetPlayer = nil
	rec.StateLabel.Text = "DERROTADO"
	rec.StateLabel.TextColor3 = GameConfig.Colors.WarningGold
	refreshEnemyUI(rec)

	local deathPos = rec.RootPart.Position
	local spec = rec.Spec
	_recordsByModel[rec.Model] = nil

	Network.FireNearby(_actionBroadcastEvent, deathPos, GameConfig.Multiplayer.VfxMidRange, killer, nil, "EnemyDefeated", {
		position = deathPos,
		color = spec.AuraColor,
		isBoss = spec.IsBoss,
	})

	-- Comparte recompensa con TODOS los jugadores que aportaron dano al enemigo/Boss
	local now = os.clock()
	local mpCfg = GameConfig.Multiplayer
	local minContribDmg = spec.MaxHP * mpCfg.AssistMinHpRatio
	local rewarded: { [Player]: boolean } = {}
	for player, info in pairs(rec.Contributors) do
		if player.Parent and (player == killer or (now - info.LastHitAt) <= mpCfg.AssistWindowSec or info.Damage >= minContribDmg) then
			rewarded[player] = true
			grantKillRewards(player, spec, deathPos)
		end
	end
	if killer and killer.Parent and not rewarded[killer] then
		grantKillRewards(killer, spec, deathPos)
	end
	table.clear(rec.Contributors)

	local deadModel = rec.Model
	RagdollUtils.Apply(deadModel, rec.LastHitDir, rec.LastHitHeavy, spec.IsBoss)
	RagdollUtils.ScheduleCorpseFade(deadModel, if spec.IsBoss then 6.5 else 5.0, 0.85)

	task.delay(spec.RespawnTime, function()
		if not _worldFolder.Parent then
			return
		end
		local newRec = spawnEnemyFromSpec(spec)
		_allRecords[idxInList] = newRec
	end)
end

function EnemyService:IsEnemyModel(model: Model?): boolean
	return model ~= nil and _recordsByModel[model] ~= nil
end

function EnemyService:GetLivingEnemies(): { Model }
	local list: { Model } = {}
	for _, rec in ipairs(_allRecords) do
		if rec.State ~= "Dead" and rec.Model.Parent and rec.Humanoid.Health > 0 then
			table.insert(list, rec.Model)
		end
	end
	return list
end

function EnemyService:GetEnemyHitBonus(model: Model): number
	local rec = _recordsByModel[model]
	return if rec then rec.Spec.HitStatBonus else 2
end

function EnemyService:DamageEnemy(
	model: Model,
	damage: number,
	hitDir: Vector3,
	attacker: Player?,
	heavy: boolean,
	isAura: boolean?
): boolean
	local rec = _recordsByModel[model]
	if not rec or rec.State == "Dead" or rec.Humanoid.Health <= 0 then
		return false
	end

	local finalDmg = math.max(1, math.floor(damage + 0.5))
	rec.Humanoid.Health = math.max(0, rec.Humanoid.Health - finalDmg)
	refreshEnemyUI(rec)

	if attacker and attacker.Parent then
		local existing = rec.Contributors[attacker]
		if existing then
			existing.Damage += finalDmg
			existing.LastHitAt = os.clock()
		else
			rec.Contributors[attacker] = { Damage = finalDmg, LastHitAt = os.clock() }
		end
	end

	-- Aggro inmediato al recibir un golpe o rafaga de Ki
	if attacker and rec.State ~= "Telegraph" then
		rec.TargetPlayer = attacker
		if rec.State == "Patrol" or rec.State == "Return" then
			rec.State = "Chase"
			rec.StateLabel.Text = "¡COMBATE!"
			rec.StateLabel.TextColor3 = Color3.fromRGB(255, 112, 82)
		end
	end

	-- Flash blanco breve de impacto + empuje leve
	rec.HitSerial += 1
	local serial = rec.HitSerial
	for part in pairs(rec.FlashParts) do
		if part.Parent then
			part.Color = Color3.new(1, 1, 1)
		end
	end
	task.delay(0.09, function()
		if rec.HitSerial == serial and rec.Model.Parent then
			for part, origCol in pairs(rec.FlashParts) do
				if part.Parent then
					part.Color = origCol
				end
			end
		end
	end)

	local flatDir = MathUtils.SafeFlatUnit(hitDir, Vector3.new(0, 0, -1))
	rec.LastHitDir = flatDir
	rec.LastHitHeavy = heavy
	local knockMult = if rec.Spec.IsBoss then 0.35 else 1.0
	local push = (if isAura then 12 elseif heavy then 22 else 10) * knockMult
	rec.RootPart.AssemblyLinearVelocity = Vector3.new(flatDir.X * push, if heavy then 8 * knockMult else 3, flatDir.Z * push)

	Network.FireNearby(_dummyHitEvent, rec.Torso.Position, GameConfig.Multiplayer.VfxNearRange, attacker, {
		Position = rec.Torso.Position,
		Damage = finalDmg,
		Heavy = heavy,
		AttackerUserId = if attacker then attacker.UserId else 0,
		IsAura = isAura == true,
	})

	if rec.Humanoid.Health <= 0 then
		for idx, r in ipairs(_allRecords) do
			if r == rec then
				self:_handleDeath(rec, idx, attacker)
				break
			end
		end
	end

	return true
end

function EnemyService:ApplyAuraPressure(attacker: Player, center: Vector3, isChargingKi: boolean)
	local stats = _services.StatsService
	local poder = stats:GetStat(attacker, "Poder", 0)
	local activeForm: Types.FormDef? = stats:GetActiveForm(attacker)
	local formDmgMult = if activeForm then activeForm.DamageMult else nil
	local dmg, radius = MathUtils.ComputeAuraPressure(poder, formDmgMult, isChargingKi)
	if dmg <= 0 or radius <= 0 then
		return
	end

	for _, rec in ipairs(_allRecords) do
		if rec.State ~= "Dead" and rec.Model.Parent and rec.Humanoid.Health > 0 then
			local delta = rec.Torso.Position - center
			local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
			if flatDist <= radius and math.abs(delta.Y) <= 14 then
				local falloff = math.clamp(1 - (flatDist / (radius * 1.45)), 0.55, 1.0)
				local bossMult = if rec.Spec.IsBoss then GameConfig.AuraPressure.BossDamageReduction else 1.0
				self:DamageEnemy(rec.Model, dmg * falloff * bossMult, delta, attacker, false, true)
			end
		end
	end
end

function EnemyService:Init(services: Types.ServiceRegistry)
	_services = services
	_dummyHitEvent = Network.GetEvent(GameConfig.Remotes.DummyHit)
	_actionBroadcastEvent = Network.GetEvent(GameConfig.Remotes.ActionBroadcast)
end

function EnemyService:Start()
	local arenaFolder = workspace:WaitForChild(GameConfig.Arena.FolderName)
	local existing = arenaFolder:FindFirstChild(GameConfig.Arena.EnemiesFolderName)
	if existing and existing:IsA("Folder") then
		_worldFolder = existing
	else
		local f = Instance.new("Folder")
		f.Name = GameConfig.Arena.EnemiesFolderName
		f.Parent = arenaFolder
		_worldFolder = f
	end

	for _, spec in ipairs(EnemiesData.Spawns) do
		table.insert(_allRecords, spawnEnemyFromSpec(spec))
	end

	_janitor:Add(Players.PlayerRemoving:Connect(function(leavingPlayer)
		for _, rec in ipairs(_allRecords) do
			rec.Contributors[leavingPlayer] = nil
			if rec.TargetPlayer == leavingPlayer then
				rec.TargetPlayer = nil
			end
		end
	end))

	local dt = EnemiesData.AI.TickInterval
	_janitor:Add(task.spawn(function()
		while true do
			task.wait(dt)
			local now = os.clock()
			for _, rec in ipairs(_allRecords) do
				EnemyAI.StepRecord(_services, _actionBroadcastEvent, refreshEnemyUI, rec, now, dt)
			end
		end
	end))
end

return EnemyService
