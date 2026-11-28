--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/Input/ActionDispatcher.luau
-- Despacha eventos replicados desde el servidor (jugadores y enemigos NPC)
-- hacia AnimationController y VFXController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local FormsData = require(Shared:WaitForChild("Config"):WaitForChild("FormsData"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local ActionSoundHooks = require(script.Parent:WaitForChild("ActionSoundHooks"))

local ActionDispatcher = {}

local function resolveFormColor(formId: any, fallback: Color3): Color3
	if typeof(formId) == "string" and formId ~= "" then
		local form = FormsData.ById[formId]
		if form then
			return form.PrimaryColor
		end
	end
	return fallback
end

local function isNearCamera(worldPos: Vector3?, maxRange: number): boolean
	if not worldPos then
		return true
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return true
	end
	return (cam.CFrame.Position - worldPos).Magnitude <= maxRange
end

local function handleNpcAction(controllers: Types.ControllerRegistry, action: string, data: any): boolean
	if typeof(data) ~= "table" then
		return false
	end
	local anim = controllers.AnimationController
	local vfx = controllers.VFXController

	if action == "EnemyAttack" then
		if typeof(data.npc) == "Instance" and data.npc:IsA("Model") then
			anim:Play(data.npc, "Punch" .. tostring(data.combo or 1), 1.1)
		end
		if typeof(data.hitPos) == "Vector3" then
			vfx:SpawnPunchImpact(data.hitPos, data.color or Color3.fromRGB(255, 80, 70), data.heavy == true, data.scale or 1.1)
		end
		return true

	elseif action == "EnemyKiBlast" then
		if typeof(data.npc) == "Instance" and data.npc:IsA("Model") then
			anim:Play(data.npc, "KiBlast", 1.0)
		end
		if typeof(data.origin) == "Vector3" and typeof(data.targetPos) == "Vector3" then
			vfx:SpawnKiBlastVisual(data.origin, data.targetPos, data.color or Color3.fromRGB(255, 80, 90), data.duration or 0.4, data.scale or 1.2)
		end
		return true

	elseif action == "BossShockwaveTelegraph" then
		if typeof(data.npc) == "Instance" and data.npc:IsA("Model") then
			anim:Play(data.npc, "KiCharge", 1.2)
		end
		if typeof(data.position) == "Vector3" then
			vfx:SpawnBossRing(data.position, data.color or Color3.fromRGB(82, 255, 118), 26, true)
		end
		return true

	elseif action == "BossShockwave" then
		if typeof(data.npc) == "Instance" and data.npc:IsA("Model") then
			anim:Play(data.npc, "Transform", 1.15)
		end
		if typeof(data.position) == "Vector3" then
			vfx:SpawnBossRing(data.position, data.color or Color3.fromRGB(82, 255, 118), data.radius or 26, false)
			local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp and (hrp.Position - data.position).Magnitude <= 65 then
				vfx:AddCameraShake(1.1)
			end
		end
		return true

	elseif action == "EnemyDefeated" then
		if typeof(data.position) == "Vector3" then
			vfx:SpawnPunchImpact(data.position, data.color or GameConfig.Colors.SuperGold, true, if data.isBoss then 2.4 else 1.4)
			if data.isBoss then
				vfx:SpawnBossRing(data.position, data.color or GameConfig.Colors.SuperGold, 22, false)
			end
		end
		return true
	end

	return false
end

function ActionDispatcher.HandleBroadcast(controllers: Types.ControllerRegistry, sender: Player?, action: string, data: any)
	if handleNpcAction(controllers, action, data) then
		ActionSoundHooks.OnNpcAction(controllers.SoundController, action, data)
		return
	end
	if not sender or not sender.Character then
		return
	end
	local char = sender.Character
	local isLocal = (sender == LocalPlayer)
	local anim = controllers.AnimationController
	local vfx = controllers.VFXController
	local pScale: number = if data and typeof(data.powerScale) == "number" then data.powerScale else 1.0
	ActionSoundHooks.OnPlayerBroadcast(controllers.SoundController, char, isLocal, action, data, pScale)

	if action == "Attack" then
		local combo = (data and data.combo) or 1
		local isSlam = data and data.groundSlam == true
		local animSpd = if data and typeof(data.animSpeed) == "number" then data.animSpeed else 1.0
		if not isLocal then
			anim:Play(char, if isSlam then "PunchDown" else ("Punch" .. tostring(combo)), animSpd)
		end
		local hitPos = data and data.hitPos
		if typeof(hitPos) == "Vector3" then
			local col = resolveFormColor(data.formId, GameConfig.Stats.Ataque.Color)
			vfx:SpawnPunchImpact(hitPos, col, isSlam or combo == GameConfig.Combat.MaxComboHits or data.hitTarget == true, pScale)
		end

	elseif action == "GuardStart" then
		if not isLocal then
			anim:Play(char, "Guard")
			vfx:SetGuardShield(char, true)
		end

	elseif action == "GuardStop" then
		if not isLocal then
			anim:Stop(char, "Guard")
			vfx:SetGuardShield(char, false)
		end

	elseif action == "GuardPulse" then
		anim:TriggerGuardPulse(char)
		vfx:PulseGuardShield(char)

	elseif action == "Dash" then
		if not isLocal then
			anim:Play(char, "Dash")
			local col = resolveFormColor(data and data.formId, GameConfig.Stats.Agilidad.Color)
			vfx:SpawnAfterimage(char, col)
		end

	elseif action == "PushupStart" then
		if not isLocal then
			anim:Play(char, "Pushup")
		end

	elseif action == "PushupStop" then
		if not isLocal then
			anim:Stop(char, "Pushup")
		end

	elseif action == "PushupPulse" then
		vfx:SpawnVitalityPulse(char)

	elseif action == "KiChargeStart" then
		if not isLocal then
			anim:Play(char, "KiCharge")
			vfx:SetKiChargeAura(char, true, data and data.formId, pScale)
		end

	elseif action == "KiChargeStop" then
		if not isLocal then
			anim:Stop(char, "KiCharge")
			vfx:SetKiChargeAura(char, false, nil, nil)
		end

	elseif action == "KiBlast" then
		local animSpd = if data and typeof(data.animSpeed) == "number" then data.animSpeed else 1.0
		if not isLocal then
			anim:Play(char, "KiBlast", animSpd)
		end
		if data and typeof(data.origin) == "Vector3" and typeof(data.targetPos) == "Vector3" then
			local col = if typeof(data.color) == "Color3" then data.color else resolveFormColor(data.formId, GameConfig.Colors.KiCyan)
			vfx:SpawnKiBlastVisual(data.origin, data.targetPos, col, data.duration or 0.35, pScale)
		end

	elseif action == "SuperOn" then
		local formId = data and data.formId
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		vfx:SetSuperAura(char, true, formId, pScale)
		if isLocal and controllers.MovementController:IsFlying() then
			vfx:SetFlightTrail(char, true, resolveFormColor(formId, GameConfig.Colors.KiCyan))
		end
		if isLocal or isNearCamera(if hrp then hrp.Position else nil, GameConfig.Multiplayer.VfxFarRange) then
			anim:Play(char, "Transform")
			vfx:SpawnTransformBurst(char, formId, pScale)
		end
		if isLocal then
			vfx:AddCameraShake(GameConfig.CameraShake.Transform * math.min(1.4, 0.8 + pScale * 0.25))
		end

	elseif action == "SuperOff" then
		local prevFormId = data and data.formId
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		vfx:SetSuperAura(char, false, nil, nil)
		if typeof(prevFormId) == "string" and prevFormId ~= "" then
			if isLocal or isNearCamera(if hrp then hrp.Position else nil, GameConfig.Multiplayer.VfxMidRange) then
				vfx:SpawnDetransformBurst(char, prevFormId, pScale)
			end
			if isLocal then
				vfx:AddCameraShake(GameConfig.CameraShake.Detransform * math.min(1.5, 0.75 + pScale * 0.25))
			end
		end

	elseif action == "SuperAuraSync" then
		vfx:SetSuperAura(char, true, data and data.formId, pScale)

	elseif action == "FlyStart" then
		if not isLocal then
			local col = resolveFormColor(data and data.formId, GameConfig.Colors.KiCyan)
			vfx:SpawnFlightBurst(char, col)
			vfx:SetFlightTrail(char, true, col)
			anim:Play(char, "FlyHover", 1.0)
		end

	elseif action == "FlyStop" then
		if not isLocal then
			vfx:SetFlightTrail(char, false, nil)
			anim:Stop(char, "FlyHover")
			anim:Stop(char, "FlyForward")
		end

	elseif action == "KameChargeStart" then
		if not isLocal and data then
			anim:Play(char, "KameCharge", 1.0)
			vfx:StartKameCharge(
				char,
				data.color or GameConfig.Colors.KiCyan,
				data.coreColor or Color3.new(1, 1, 1),
				data.maxChargeTime or 2.6,
				pScale
			)
		end

	elseif action == "KameChargeStop" then
		if not isLocal then
			anim:Stop(char, "KameCharge")
			vfx:StopKameCharge(char)
		end

	elseif action == "KameFire" then
		if not isLocal then
			vfx:StopKameCharge(char)
			anim:Play(char, "KameFire", 1.0)
		end
		if data and typeof(data.origin) == "Vector3" and typeof(data.endPos) == "Vector3" then
			vfx:SpawnKameBeam(
				data.origin,
				data.endPos,
				data.beamRadius or 2.5,
				data.blastRadius or 14,
				data.chargeRatio or 0.5,
				data.color or GameConfig.Colors.KiCyan,
				data.coreColor or Color3.new(1, 1, 1),
				pScale,
				data.explodedTargets
			)
		end

	elseif action == "KameDetonate" then
		vfx:StopKameCharge(char)
		if data and typeof(data.position) == "Vector3" then
			vfx:SpawnKameDetonation(
				data.position,
				data.radius or 14,
				data.chargeRatio or 0.5,
				data.color or GameConfig.Colors.KiCyan,
				data.coreColor or Color3.new(1, 1, 1),
				pScale,
				data.explodedTargets
			)
			local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if isLocal or (hrp and (hrp.Position - data.position).Magnitude <= 85) then
				vfx:AddCameraShake(0.65 + (data.chargeRatio or 0.5) * 0.95)
			end
		end
	end
end

function ActionDispatcher.HandleStatPopup(controllers: Types.ControllerRegistry, info: Types.StatPopupPayload)
	if typeof(info) ~= "table" then
		return
	end
	local pos = info.WorldPos
	if typeof(pos) ~= "Vector3" then
		local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then
			return
		end
		pos = hrp.Position + Vector3.new(0, 2.4, 0)
	end
	controllers.VFXController:SpawnFloatingText(pos, tostring(info.Text or "+1"), info.Color or Color3.new(1, 1, 1), info.Big == true)
	ActionSoundHooks.OnStatPopup(controllers.SoundController, info)
end

function ActionDispatcher.HandleDummyHit(controllers: Types.ControllerRegistry, info: Types.DummyHitPayload)
	if typeof(info) ~= "table" or typeof(info.Position) ~= "Vector3" then
		return
	end
	local color = if info.IsAura
		then GameConfig.Colors.KiCyan
		elseif info.Heavy then GameConfig.Colors.DamageHeavy
		else GameConfig.Colors.DamageNormal
	controllers.VFXController:SpawnFloatingText(info.Position + Vector3.new(0, 1.4, 0), "-" .. MathUtils.FormatNumber(info.Damage or 10), color, info.Heavy)
	ActionSoundHooks.OnDummyHit(controllers.SoundController, info)
	if not info.IsAura and info.AttackerUserId == LocalPlayer.UserId then
		local shake = if info.Heavy then GameConfig.CameraShake.DummyHitHeavy else GameConfig.CameraShake.DummyHitLight
		controllers.VFXController:AddCameraShake(shake)
	end
end

function ActionDispatcher.HandleWorldDestruction(controllers: Types.ControllerRegistry, payload: Types.WorldDestructionPayload)
	controllers.VFXController:HandleWorldDestruction(payload)
	ActionSoundHooks.OnWorldDestruction(controllers.SoundController, payload)
end

return ActionDispatcher
