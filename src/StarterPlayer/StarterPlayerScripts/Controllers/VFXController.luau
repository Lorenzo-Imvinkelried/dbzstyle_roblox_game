--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFXController.luau
-- Fachada de efectos visuales: delega en CombatVFX, AuraVFX, MovementVFX,
-- DestructionVFX y FeedbackVFX con escalado por Nivel de Poder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local VfxFolder = script.Parent:WaitForChild("VFX")
local CombatVFX = require(VfxFolder:WaitForChild("CombatVFX"))
local AuraVFX = require(VfxFolder:WaitForChild("AuraVFX"))
local TransformVFX = require(VfxFolder:WaitForChild("TransformVFX"))
local MovementVFX = require(VfxFolder:WaitForChild("MovementVFX"))
local FeedbackVFX = require(VfxFolder:WaitForChild("FeedbackVFX"))
local DestructionVFX = require(VfxFolder:WaitForChild("DestructionVFX"))
local KamehamehaVFX = require(VfxFolder:WaitForChild("KamehamehaVFX"))
local RemoteStateSync = require(VfxFolder:WaitForChild("RemoteStateSync"))

local VFXController = {}

local _janitor = Janitor.new()
local _soundController: any = nil

function VFXController:AddCameraShake(intensity: number)
	FeedbackVFX.AddCameraShake(intensity)
end

function VFXController:SpawnFloatingText(worldPos: Vector3, text: string, color: Color3, big: boolean?)
	FeedbackVFX.SpawnFloatingText(worldPos, text, color, big)
end

function VFXController:SpawnPunchImpact(position: Vector3, color: Color3, heavy: boolean, powerScale: number?)
	CombatVFX.SpawnPunchImpact(position, color, heavy, powerScale)
end

function VFXController:SpawnKiBlastVisual(origin: Vector3, targetPos: Vector3, color: Color3, duration: number, powerScale: number?)
	CombatVFX.SpawnKiBlastVisual(origin, targetPos, color, duration, powerScale)
end

function VFXController:SpawnBossRing(position: Vector3, color: Color3, radius: number, isTelegraph: boolean)
	CombatVFX.SpawnBossRing(position, color, radius, isTelegraph)
end

function VFXController:SetGuardShield(character: Model, active: boolean)
	AuraVFX.SetGuardShield(character, active)
end

function VFXController:PulseGuardShield(character: Model)
	AuraVFX.PulseGuardShield(character)
end

function VFXController:SetKiChargeAura(character: Model, active: boolean, formId: string?, powerScale: number?)
	AuraVFX.SetKiChargeAura(character, active, formId, powerScale)
end

function VFXController:SetSuperAura(character: Model, active: boolean, formId: string?, powerScale: number?)
	AuraVFX.SetSuperAura(character, active, formId, powerScale)
end

function VFXController:SpawnTransformBurst(character: Model, formId: string?, powerScale: number?)
	TransformVFX.SpawnTransformBurst(character, formId, powerScale)
end

function VFXController:SpawnDetransformBurst(character: Model, formId: string?, powerScale: number?)
	TransformVFX.SpawnDetransformBurst(character, formId, powerScale)
end

function VFXController:SpawnAfterimage(character: Model, color: Color3)
	MovementVFX.SpawnAfterimage(character, color)
end

function VFXController:SpawnVitalityPulse(character: Model)
	MovementVFX.SpawnVitalityPulse(character)
end

function VFXController:SpawnFlightBurst(character: Model, color: Color3)
	MovementVFX.SpawnFlightBurst(character, color)
end

function VFXController:SetFlightTrail(character: Model, active: boolean, color: Color3?)
	MovementVFX.SetFlightTrail(character, active, color)
end

function VFXController:HandleWorldDestruction(payload: Types.WorldDestructionPayload)
	DestructionVFX.HandleEvent(payload)
end

function VFXController:StartKameCharge(character: Model, color: Color3, coreColor: Color3, maxChargeTime: number, powerScale: number?)
	KamehamehaVFX.StartCharge(character, color, coreColor, maxChargeTime, powerScale)
end

function VFXController:StopKameCharge(character: Model)
	KamehamehaVFX.StopCharge(character)
end

function VFXController:SpawnKameBeam(
	origin: Vector3,
	endPos: Vector3,
	beamRadius: number,
	blastRadius: number,
	chargeRatio: number,
	color: Color3,
	coreColor: Color3,
	powerScale: number?,
	explodedTargets: { Vector3 }?
)
	KamehamehaVFX.SpawnBeam(origin, endPos, beamRadius, blastRadius, chargeRatio, color, coreColor, powerScale, explodedTargets)
end

function VFXController:SpawnKameDetonation(
	position: Vector3,
	radius: number,
	chargeRatio: number,
	color: Color3,
	coreColor: Color3,
	powerScale: number?,
	explodedTargets: { Vector3 }?
)
	KamehamehaVFX.SpawnDetonation(position, radius, chargeRatio, color, coreColor, powerScale, explodedTargets)
end

function VFXController:Init(controllers: Types.ControllerRegistry)
	_soundController = controllers.SoundController
end

function VFXController:Start()
	_janitor:Add(RunService.RenderStepped:Connect(function(dt)
		FeedbackVFX.StepCameraShake(dt)
	end))
	RemoteStateSync.Start(_janitor, self, _soundController)
end

return VFXController
