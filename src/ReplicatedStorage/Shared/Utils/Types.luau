--!strict
-- ReplicatedStorage/Shared/Utils/Types.luau
-- Tipos centralizados compartidos entre Servidor y Cliente.

export type StatKey = "Ataque" | "Defensa" | "Agilidad" | "Vitalidad" | "Ki"

export type StatMeta = {
	Key: StatKey,
	Label: string,
	ShortLabel: string,
	KeybindText: string,
	ActionName: string,
	Color: Color3,
	AccentColor: Color3,
	Description: string,
}

export type RankDef = {
	MinPower: number,
	Name: string,
	Color: Color3,
}

export type DummySpec = {
	Name: string,
	Position: Vector3,
	MaxHP: number,
	Color: Color3,
	BonusMult: number,
	MinPower: number?,
}

export type FormDef = {
	Id: string,
	Index: number,
	Tier: number,
	TierName: string,
	Name: string,
	ShortName: string,
	MinPower: number,
	StatMult: number,
	DamageMult: number,
	SpeedBonus: number,
	KiDrainPerSec: number,
	KiDrainPct: number,
	MinKiRatio: number,
	PrimaryColor: Color3,
	CoreColor: Color3,
	AccentColor: Color3,
	HasLightning: boolean,
	LightningColor: Color3,
	BlastRadius: number,
	BlastPower: number,
	AuraWindRadius: number,
	AuraWindIntensity: number,
	Description: string,
}

export type AbilityDef = {
	Id: string,
	Name: string,
	ShortName: string,
	Tag: string,
	MinPower: number,
	Cooldown: number,
	MinChargeTime: number,
	MaxChargeTime: number,
	MinKiFlat: number,
	MinKiCostPct: number,
	MaxKiCostPct: number,
	MinDamageMult: number,
	MaxDamageMult: number,
	MinRange: number,
	MaxRange: number,
	MinBeamRadius: number,
	MaxBeamRadius: number,
	MinBlastRadius: number,
	MaxBlastRadius: number,
	PrimaryColor: Color3,
	CoreColor: Color3,
	AccentColor: Color3,
	Description: string,
}

export type EnemyRewards = {
	Ataque: number?,
	Defensa: number?,
	Agilidad: number?,
	Vitalidad: number?,
	Ki: number?,
}

export type EnemySpec = {
	Id: string,
	Name: string,
	Level: number,
	IsBoss: boolean,
	MaxHP: number,
	Damage: number,
	WalkSpeed: number,
	Scale: number,
	AggroRange: number,
	LeashRange: number,
	AttackRange: number,
	AttackCooldown: number,
	PatrolRadius: number,
	SpawnPos: Vector3,
	RespawnTime: number,
	CanKiBlast: boolean,
	KiBlastCooldown: number,
	KiBlastDamage: number,
	HitStatBonus: number,
	SkinColor: Color3,
	ArmorColor: Color3,
	AccentColor: Color3,
	AuraColor: Color3,
	Rewards: EnemyRewards,
}

export type SwayItem = {
	Model: Model,
	Intensity: number,
}

export type MountainCollapseItem = {
	Position: Vector3,
	Size: Vector3,
	Color: Color3,
}

export type VoxelDebrisItem = {
	Pos: Vector3,
	Color: Color3,
	Size: number,
}

export type WorldDestructionPayload = {
	Kind: "Crater" | "TreeSway" | "TreeBreak" | "BoulderShatter" | "PropRegrow" | "BlastBatch" | "WindBatch",
	Position: Vector3?,
	Normal: Vector3?,
	AllowWallCrater: boolean?,
	Radius: number?,
	Power: number?,
	Color: Color3?,
	Model: Model?,
	Origin: Vector3?,
	Intensity: number?,
	Sustained: boolean?,
	EjectGroundDebris: boolean?,
	BrokenTrees: { Model }?,
	ShatteredBoulders: { Model }?,
	SwayTrees: { SwayItem }?,
	CrackedMountains: { Vector3 }?,
	CollapsedMountains: { MountainCollapseItem }?,
	CarvedCubes: { VoxelDebrisItem }?,
	SkipCrater: boolean?,
	SkipCraterForUserId: number?,
}

export type JointPose = {
	rot: Vector3?,
	pos: Vector3?,
}

export type KeyframeData = {
	time: number,
	ease: string?,
	joints: { [string]: JointPose },
}

export type ClipDef = {
	duration: number,
	loop: boolean,
	blendIn: number,
	blendOut: number,
	upperBodyOnly: boolean?,
	tremble: number?,
	keyframes: { KeyframeData },
}

export type StatPopupPayload = {
	StatKey: StatKey?,
	Amount: number?,
	Text: string,
	Color: Color3,
	WorldPos: Vector3?,
	Big: boolean?,
}

export type DummyHitPayload = {
	Position: Vector3,
	Damage: number,
	Heavy: boolean,
	AttackerUserId: number,
	IsAura: boolean?,
}

export type ServiceRegistry = {
	ArenaService: any,
	DestructionService: any,
	StatsService: any,
	EnemyService: any,
	CombatService: any,
}

export type ControllerRegistry = {
	AnimationController: any,
	SoundController: any,
	VFXController: any,
	MovementController: any,
	UIController: any,
	InputController: any,
}

return {}
