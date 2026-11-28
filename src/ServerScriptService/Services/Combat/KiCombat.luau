--!strict
-- ServerScriptService/Services/Combat/KiCombat.luau
-- Logica autoritativa de Onda de Ki (velocidad por Agilidad, dano a Dummies y Enemigos),
-- Transformaciones, Destransformaciones con mini-rotura y Seleccion de Formas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local FormsData = require(Shared:WaitForChild("Config"):WaitForChild("FormsData"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))
local ActionHelpers = require(script.Parent:WaitForChild("ActionHelpers"))

local KiCombat = {}

function KiCombat.HandleKiBlast(
	services: Types.ServiceRegistry,
	actionBroadcast: RemoteEvent,
	player: Player,
	hrp: BasePart,
	payload: any
)
	local stats = services.StatsService
	local arena = services.ArenaService
	local enemies = services.EnemyService
	local destruction = services.DestructionService
	local combatCfg = GameConfig.Combat

	local agi = stats:GetEffectiveStat(player, "Agilidad")
	local kiBlastCD = MathUtils.ComputeKiBlastCooldown(agi)
	if not stats:CheckCooldown(player, "KiBlast", kiBlastCD) then
		return
	end

	local kiCur = stats:GetStat(player, "KiActual", 0)
	local kiMax = stats:GetStat(player, "KiMax", GameConfig.Scaling.BaseMaxKi)
	local kiCost = MathUtils.ComputeKiBlastCost(kiMax)
	if kiCur < kiCost then
		stats:SendPopup(player, {
			Text = "¡Sin Ki! Mantené C para cargar",
			Color = GameConfig.Colors.WarningGold,
			WorldPos = hrp.Position + Vector3.new(0, 2.5, 0),
			Big = false,
		})
		return
	end

	stats:ClearActionStates(player)
	stats:AddKi(player, -kiCost)
	stats:ApplyCharacterScaling(player)

	local dir = hrp.CFrame.LookVector
	if typeof(payload) == "table" and typeof(payload.dir) == "Vector3" and payload.dir.Magnitude > 0.01 then
		dir = payload.dir.Unit
	end

	local powerScale = stats:GetPowerScale(player)
	local origin = hrp.Position + dir * 3.0 + Vector3.new(0, 0.5, 0)
	local maxRange = combatCfg.KiBlastMaxRange * (0.9 + powerScale * 0.25)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local filterList: { Instance } = {}
	if player.Character then
		table.insert(filterList, player.Character)
	end
	local vfxFolder = workspace:FindFirstChild(GameConfig.Arena.VfxFolderName)
	if vfxFolder then
		table.insert(filterList, vfxFolder)
	end
	params.FilterDescendantsInstances = filterList

	local rayResult = workspace:Raycast(origin, dir * maxRange, params)
	local endPos = if rayResult then rayResult.Position else origin + dir * maxRange
	local travelDist = (endPos - origin).Magnitude
	local projSpeed = MathUtils.ComputeKiBlastVelocity(agi)
	local travelTime = math.clamp(
		travelDist / projSpeed,
		combatCfg.KiBlastMinTravelTime,
		combatCfg.KiBlastMaxTravelTime
	)

	local activeForm: Types.FormDef? = stats:GetActiveForm(player)
	local blastColor = if activeForm then activeForm.PrimaryColor else GameConfig.Colors.KiCyan
	local dmgMult = if activeForm then activeForm.DamageMult else 1.0
	local kiStat = stats:GetStat(player, "Ki", 1)
	local effKi = stats:GetEffectiveStat(player, "Ki")
	local dmg = GameConfig.Scaling.BaseKiBlastDamage * dmgMult + effKi * GameConfig.Scaling.DamagePerKi

	local hitDummy: Model? = nil
	local hitEnemyDirect: Model? = nil
	local hitMountain = false
	if rayResult and rayResult.Instance then
		local model = rayResult.Instance:FindFirstAncestorOfClass("Model")
		if model and model:GetAttribute("IsTrainingDummy") then
			hitDummy = model
		elseif model and enemies:IsEnemyModel(model) then
			hitEnemyDirect = model
		elseif destruction:IsMountainInstance(rayResult.Instance) then
			hitMountain = true
		end
	end

	local splash = combatCfg.KiBlastSplashRadius * (0.85 + powerScale * 0.25)
	if not hitDummy and not hitEnemyDirect then
		for _, dummy in ipairs(arena:GetDummies()) do
			local torso = dummy:FindFirstChild("Torso") :: BasePart?
			if torso and (torso.Position - endPos).Magnitude <= splash then
				hitDummy = dummy
				endPos = torso.Position
				break
			end
		end
	end

	local hitEnemies: { Model } = {}
	if hitEnemyDirect then
		table.insert(hitEnemies, hitEnemyDirect)
	end
	for _, enemy in ipairs(enemies:GetLivingEnemies()) do
		if enemy ~= hitEnemyDirect then
			local torso = enemy:FindFirstChild("Torso") :: BasePart?
			local extraR = if enemy:GetAttribute("IsBoss") == true then 3.0 else 0.8
			if torso and (torso.Position - endPos).Magnitude <= (splash + extraR) then
				table.insert(hitEnemies, enemy)
			end
		end
	end

	Network.FireNearby(actionBroadcast, origin, GameConfig.Multiplayer.VfxMidRange, player, player, "KiBlast", {
		origin = origin,
		targetPos = endPos,
		duration = travelTime,
		color = blastColor,
		formId = if activeForm then activeForm.Id else "",
		powerScale = powerScale,
		animSpeed = MathUtils.ComputeKiSpeedMult(agi),
	})

	local impactPos = endPos
	-- Normal vertical/pared SOLO si pego a una Montana real (nunca en arboles, rocas, dummies ni enemigos)
	local impactNormal = if (hitMountain and rayResult) then rayResult.Normal else Vector3.new(0, 1, 0)
	local didHitSurface = rayResult ~= nil or hitDummy ~= nil or #hitEnemies > 0
	local targetDummy = hitDummy
	local targetEnemies = hitEnemies
	local formRadiusMult = if activeForm then 1.25 else 1.0
	local craterRadius = GameConfig.Destruction.KiBlastCraterRadius * (0.75 + powerScale * 0.45) * formRadiusMult
	local blastPower = GameConfig.Destruction.KiBlastPower * powerScale * (if activeForm then 1.35 else 1.0)
	local rawKiBaseDmg = GameConfig.Scaling.BaseKiBlastDamage + kiStat * GameConfig.Scaling.DamagePerKi

	task.delay(travelTime, function()
		if targetDummy and targetDummy.Parent then
			arena:DamageDummy(targetDummy, dmg, dir, player, true)
		end
		for _, enemy in ipairs(targetEnemies) do
			if enemy.Parent then
				enemies:DamageEnemy(enemy, dmg, dir, player, true)
			end
		end
		if didHitSurface then
			destruction:TriggerBlast(impactPos, craterRadius, blastPower, blastColor, impactNormal, false, nil, player, rawKiBaseDmg)
		end
	end)

	if #hitEnemies > 0 then
		stats:GrantStat(player, "Ki", combatCfg.KiBlastDummyBonusGain, "(ONDA KI COMBATE!)")
	elseif hitDummy then
		stats:GrantStat(player, "Ki", combatCfg.KiBlastDummyBonusGain, "(ONDA KI x2!)")
	else
		stats:GrantStat(player, "Ki", 1, "(ONDA KI)")
	end
end

function KiCombat.HandleSelectForm(
	services: Types.ServiceRegistry,
	actionBroadcast: RemoteEvent,
	player: Player,
	hrp: BasePart,
	payload: any
)
	if typeof(payload) ~= "table" or typeof(payload.formId) ~= "string" then
		return
	end
	local form = FormsData.ById[payload.formId]
	if not form then
		return
	end

	local stats = services.StatsService
	local poder = stats:GetStat(player, "Poder", 0)
	if poder < form.MinPower then
		stats:SendPopup(player, {
			Text = string.format("Requiere Poder %s para %s", MathUtils.FormatNumber(form.MinPower), form.Name),
			Color = GameConfig.Colors.WarningGold,
			WorldPos = hrp.Position + Vector3.new(0, 2.5, 0),
			Big = false,
		})
		return
	end

	player:SetAttribute("FormaEquipada", form.Id)

	local activeId = player:GetAttribute("FormaActiva")
	if typeof(activeId) == "string" and activeId ~= "" and activeId ~= form.Id then
		player:SetAttribute("FormaActiva", form.Id)
		stats:UpdatePowerAndRank(player)
		stats:ApplyCharacterScaling(player)
		local powerScale = stats:GetPowerScale(player)
		actionBroadcast:FireAllClients(player, "SuperOn", {
			formId = form.Id,
			powerScale = powerScale,
		})
		services.DestructionService:TriggerBlast(
			hrp.Position,
			form.BlastRadius * (0.75 + powerScale * 0.35),
			form.BlastPower * powerScale,
			form.PrimaryColor,
			Vector3.new(0, 1, 0),
			false,
			nil,
			player,
			40 * form.BlastPower
		)
		services.EnemyService:ApplyAuraPressure(player, hrp.Position, true)
	end

	stats:SendPopup(player, {
		Text = "Forma equipada: " .. string.upper(form.Name),
		Color = form.PrimaryColor,
		WorldPos = hrp.Position + Vector3.new(0, 2.4, 0),
		Big = false,
	})
end

function KiCombat.HandleToggleForm(
	services: Types.ServiceRegistry,
	actionBroadcast: RemoteEvent,
	player: Player,
	hrp: BasePart,
	payload: any
)
	local stats = services.StatsService
	if not stats:CheckCooldown(player, "Transform", GameConfig.Cooldowns.Transform) then
		return
	end

	if player:GetAttribute("SuperActivo") == true then
		stats:DeactivateForm(player, false)
		return
	end

	local form: Types.FormDef = stats:GetEquippedForm(player)
	local poder = stats:GetStat(player, "Poder", 0)
	if poder < form.MinPower then
		form = FormsData.Get(FormsData.DefaultFormId)
		player:SetAttribute("FormaEquipada", form.Id)
	end

	local kiCur = stats:GetStat(player, "KiActual", 0)
	local kiMax = stats:GetStat(player, "KiMax", GameConfig.Scaling.BaseMaxKi)
	if kiCur < kiMax * form.MinKiRatio then
		stats:SendPopup(player, {
			Text = string.format("¡Necesitás %d%% de Ki! Mantené C", math.floor(form.MinKiRatio * 100)),
			Color = GameConfig.Colors.WarningGold,
			WorldPos = hrp.Position + Vector3.new(0, 2.5, 0),
			Big = false,
		})
		return
	end

	player:SetAttribute("SuperActivo", true)
	player:SetAttribute("FormaActiva", form.Id)
	stats:UpdatePowerAndRank(player)
	stats:ApplyCharacterScaling(player)
	local powerScale = stats:GetPowerScale(player)
	local originPos = ActionHelpers.ResolveClientPos(hrp, payload, 18)
	local skipUid = ActionHelpers.ShouldSkipLocalCrater(player, payload)
	actionBroadcast:FireAllClients(player, "SuperOn", {
		formId = form.Id,
		powerScale = powerScale,
	})

	services.DestructionService:TriggerBlast(
		originPos,
		form.BlastRadius * (0.75 + powerScale * 0.35),
		form.BlastPower * powerScale,
		form.PrimaryColor,
		Vector3.new(0, 1, 0),
		false,
		nil,
		player,
		40 * form.BlastPower,
		skipUid
	)
	services.EnemyService:ApplyAuraPressure(player, originPos, true)

	stats:SendPopup(player, {
		Text = string.format("¡%s! (%s TODO)", string.upper(form.ShortName), MathUtils.FormatMult(form.DamageMult)),
		Color = form.PrimaryColor,
		WorldPos = originPos + Vector3.new(0, 3.0, 0),
		Big = true,
	})
end

return KiCombat
