--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/Input/ActionSoundHooks.luau
-- Enruta los eventos replicados de combate, transformaciones, habilidades y destruccion
-- hacia SoundController evitando duplicados con los sonidos inmediatos del cliente local.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local ActionSoundHooks = {}

function ActionSoundHooks.OnNpcAction(sfx: any, action: string, data: any)
	if not sfx or typeof(data) ~= "table" then
		return
	end

	if action == "EnemyAttack" then
		local pos: Vector3? = if typeof(data.hitPos) == "Vector3"
			then data.hitPos
			elseif typeof(data.npc) == "Instance" and data.npc:IsA("Model") and data.npc.PrimaryPart then data.npc.PrimaryPart.Position
			else nil
		if pos then
			sfx:PlayAt(if data.heavy then "PunchHeavy" else "PunchHit", pos, if data.heavy then 1.05 else 0.85)
		end

	elseif action == "EnemyKiBlast" then
		if typeof(data.origin) == "Vector3" then
			sfx:PlayAt("KiBlastFire", data.origin, 0.9, 0.88)
		end
		if typeof(data.targetPos) == "Vector3" then
			local targetPos: Vector3 = data.targetPos
			task.delay(data.duration or 0.4, function()
				sfx:PlayAt("KiExplosion", targetPos, 0.95)
			end)
		end

	elseif action == "BossShockwaveTelegraph" then
		if typeof(data.position) == "Vector3" then
			sfx:PlayAt("BossTelegraph", data.position, 1.05)
		end

	elseif action == "BossShockwave" then
		if typeof(data.position) == "Vector3" then
			sfx:PlayAt("BossShockwave", data.position, 1.25)
		end

	elseif action == "EnemyDefeated" then
		if typeof(data.position) == "Vector3" then
			sfx:PlayAt("EnemyDefeated", data.position, if data.isBoss then 1.3 else 0.95)
		end
	end
end

function ActionSoundHooks.OnPlayerBroadcast(sfx: any, char: Model, isLocal: boolean, action: string, data: any, pScale: number)
	if not sfx then
		return
	end

	if action == "Attack" then
		if not isLocal then
			local combo = (data and data.combo) or 1
			sfx:PlayOnCharacter("PunchSwing", char, 0.85, 0.92 + (combo - 1) * 0.08)
		end
		if data and data.groundSlam == true and data.hitTarget ~= true and typeof(data.hitPos) == "Vector3" then
			sfx:PlayAt("PunchHeavy", data.hitPos, math.clamp(0.85 + pScale * 0.16, 0.9, 1.3))
		end

	elseif action == "GuardStart" then
		if not isLocal then
			sfx:PlayOnCharacter("GuardStart", char, 0.85)
		end

	elseif action == "GuardPulse" then
		sfx:PlayOnCharacter("GuardBlock", char, 0.95)

	elseif action == "Dash" then
		if not isLocal then
			sfx:PlayOnCharacter("Dash", char, 0.85)
		end

	elseif action == "PushupPulse" then
		sfx:PlayOnCharacter("PushupPulse", char, 0.72)

	elseif action == "KiChargeStart" then
		if not isLocal then
			sfx:SetLoop(char, "KiCharge", "KiChargeLoop", 0.75, 1.0)
		end

	elseif action == "KiChargeStop" then
		if not isLocal then
			sfx:SetLoop(char, "KiCharge", nil)
		end

	elseif action == "KiBlast" then
		if not isLocal and data and typeof(data.origin) == "Vector3" then
			sfx:PlayAt("KiBlastFire", data.origin, 0.9)
		end
		if data and typeof(data.targetPos) == "Vector3" then
			local targetPos: Vector3 = data.targetPos
			local vol = math.clamp(0.75 + pScale * 0.2, 0.8, 1.35)
			task.delay(data.duration or 0.35, function()
				sfx:PlayAt("KiExplosion", targetPos, vol)
			end)
		end

	elseif action == "SuperOn" then
		sfx:PlayOnCharacter("TransformBurst", char, math.clamp(0.85 + pScale * 0.18, 0.9, 1.35))
		sfx:SetLoop(char, "SuperAura", "SuperAuraLoop", 0.65, 1.0)

	elseif action == "SuperOff" then
		sfx:SetLoop(char, "SuperAura", nil)
		if data and typeof(data.formId) == "string" and data.formId ~= "" then
			sfx:PlayOnCharacter("Detransform", char, 0.85)
		end

	elseif action == "SuperAuraSync" then
		sfx:SetLoop(char, "SuperAura", "SuperAuraLoop", 0.65, 1.0)

	elseif action == "FlyStart" then
		if not isLocal then
			sfx:PlayOnCharacter("FlyStart", char, 0.85)
			sfx:SetLoop(char, "FlyLoop", "FlyLoop", 0.35, 0.9)
		end

	elseif action == "FlyStop" then
		if not isLocal then
			sfx:SetLoop(char, "FlyLoop", nil)
		end

	elseif action == "KameChargeStart" then
		if not isLocal then
			sfx:SetLoop(char, "KameCharge", "KameChargeLoop", 0.85, 0.85)
		end

	elseif action == "KameChargeStop" then
		if not isLocal then
			sfx:SetLoop(char, "KameCharge", nil)
		end

	elseif action == "KameFire" then
		sfx:SetLoop(char, "KameCharge", nil)
		local ratio = if data and typeof(data.chargeRatio) == "number" then data.chargeRatio else 0.5
		if data and typeof(data.origin) == "Vector3" then
			sfx:PlayAt("KameFire", data.origin, 0.85 + ratio * 0.45, 0.92 + ratio * 0.14)
		end
		if data and typeof(data.endPos) == "Vector3" then
			sfx:PlayAt("KiExplosion", data.endPos, 0.95 + ratio * 0.5)
		end

	elseif action == "KameDetonate" then
		sfx:SetLoop(char, "KameCharge", nil)
		local ratio = if data and typeof(data.chargeRatio) == "number" then data.chargeRatio else 0.5
		if data and typeof(data.position) == "Vector3" then
			sfx:PlayAt("KameDetonate", data.position, 0.95 + ratio * 0.5)
		end
	end
end

function ActionSoundHooks.OnStatPopup(sfx: any, info: Types.StatPopupPayload)
	if not sfx then
		return
	end
	if info.Big == true and typeof(info.Text) == "string" and string.find(info.Text, "RANGO", 1, true) then
		sfx:PlayUI("RankUp")
	end
end

function ActionSoundHooks.OnDummyHit(sfx: any, info: Types.DummyHitPayload)
	if not sfx or info.IsAura then
		return
	end
	sfx:PlayAt(if info.Heavy then "PunchHeavy" else "PunchHit", info.Position, if info.Heavy then 1.05 else 0.9)
end

function ActionSoundHooks.OnWorldDestruction(sfx: any, payload: Types.WorldDestructionPayload)
	if not sfx or typeof(payload) ~= "table" then
		return
	end
	local anchor = payload.Position or payload.Origin

	if payload.Kind == "TreeBreak" then
		local pos = anchor or (if payload.Model then payload.Model:GetPivot().Position else nil)
		if pos then
			sfx:PlayAt("TreeBreak", pos, 0.95)
		end
	elseif payload.Kind == "BoulderShatter" then
		local pos = anchor or (if payload.Model then payload.Model:GetPivot().Position else nil)
		if pos then
			sfx:PlayAt("RockShatter", pos, 1.0)
		end
	elseif payload.Kind == "BlastBatch" then
		local brokenTrees = payload.BrokenTrees
		if brokenTrees and #brokenTrees > 0 then
			local pos = anchor or brokenTrees[1]:GetPivot().Position
			sfx:PlayAt("TreeBreak", pos, math.clamp(0.85 + #brokenTrees * 0.08, 0.9, 1.3))
		end
		local shattered = payload.ShatteredBoulders
		local cracked = payload.CrackedMountains
		local carved = payload.CarvedCubes
		if (shattered and #shattered > 0) or (cracked and #cracked > 0) or (carved and #carved > 0) then
			local pos: Vector3? = anchor
			if not pos then
				if shattered and #shattered > 0 then
					pos = shattered[1]:GetPivot().Position
				elseif cracked and #cracked > 0 then
					pos = cracked[1]
				elseif carved and #carved > 0 then
					pos = carved[1].Pos
				end
			end
			if pos then
				sfx:PlayAt("RockShatter", pos, 1.05)
			end
		end
		local collapsed = payload.CollapsedMountains
		if collapsed and #collapsed > 0 then
			sfx:PlayAt("MountainCollapse", collapsed[1].Position, 1.25)
		end
	end
end

return ActionSoundHooks
