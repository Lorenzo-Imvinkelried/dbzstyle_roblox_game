--!strict
-- ReplicatedStorage/Shared/Config/GameConfig.luau
-- Unica fuente de verdad para constantes, balanceo, colores, cooldowns, rangos y arena.
-- Prohibido hardcodear numeros magicos en Services o Controllers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Utils = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils")
local Types = require(Utils:WaitForChild("Types"))
local ProgressionData = require(script.Parent:WaitForChild("ProgressionData"))

local GameConfig = {}

GameConfig.Remotes = {
	TrainAction = "TrainAction",
	ActionBroadcast = "ActionBroadcast",
	StatPopup = "StatPopup",
	DummyHit = "DummyHit",
	WorldDestruction = "WorldDestruction",
}

GameConfig.StatsOrder = { "Ataque", "Defensa", "Agilidad", "Vitalidad", "Ki" } :: { Types.StatKey }

GameConfig.InitialStats = {
	Ataque = 1,
	Defensa = 1,
	Agilidad = 1,
	Vitalidad = 1,
	Ki = 1,
}

GameConfig.PowerWeights = {
	Ataque = 2.0,
	Defensa = 1.5,
	Agilidad = 1.5,
	Vitalidad = 1.8,
	Ki = 2.2,
}

GameConfig.Stats = {
	Ataque = {
		Key = "Ataque",
		Label = "Ataque",
		ShortLabel = "ATQ",
		KeybindText = "Click / F",
		ActionName = "Combo de Golpes",
		Color = Color3.fromRGB(255, 86, 64),
		AccentColor = Color3.fromRGB(255, 170, 90),
		Description = "Aumenta el dano de tus golpes y combos.",
	},
	Defensa = {
		Key = "Defensa",
		Label = "Defensa",
		ShortLabel = "DEF",
		KeybindText = "Q (Mantener)",
		ActionName = "Guardia Ferrea",
		Color = Color3.fromRGB(64, 178, 255),
		AccentColor = Color3.fromRGB(165, 225, 255),
		Description = "Reduce el dano recibido y refuerza tu escudo.",
	},
	Agilidad = {
		Key = "Agilidad",
		Label = "Agilidad",
		ShortLabel = "AGI",
		KeybindText = "E",
		ActionName = "Dash Zanzoken",
		Color = Color3.fromRGB(72, 238, 178),
		AccentColor = Color3.fromRGB(170, 255, 225),
		Description = "Aumenta velocidad, salto y rapidez de golpes y Ondas de Ki.",
	},
	Vitalidad = {
		Key = "Vitalidad",
		Label = "Vitalidad",
		ShortLabel = "VIT",
		KeybindText = "R (Mantener)",
		ActionName = "Flexiones",
		Color = Color3.fromRGB(98, 235, 92),
		AccentColor = Color3.fromRGB(190, 255, 150),
		Description = "Aumenta tu Vida Maxima real y regeneracion.",
	},
	Ki = {
		Key = "Ki",
		Label = "Ki",
		ShortLabel = "KI",
		KeybindText = "C / X",
		ActionName = "Cargar / Onda Ki",
		Color = Color3.fromRGB(255, 210, 56),
		AccentColor = Color3.fromRGB(255, 244, 168),
		Description = "Aumenta tu Ki Maximo, Rafagas de Ki y Modo Super.",
	},
} :: { [Types.StatKey]: Types.StatMeta }

GameConfig.Cooldowns = {
	Attack = 0.32,
	DefenseTick = 0.65,
	AgilityDash = 0.85,
	VitalityTick = 0.72,
	KiChargeTick = 0.55,
	KiBlast = 0.90,
	Transform = 1.20,
	ServerTolerance = 0.85, -- margen de latencia servidor vs cliente
}

GameConfig.Combat = {
	MaxComboHits = 4,
	ComboResetWindow = 1.25,
	ComboMultipliers = { 1.0, 1.0, 1.25, 1.65 },
	MeleeRange = 9.5,
	MeleeCloseRange = 5.5,
	MeleeMinDot = 0.15,
	MeleeForwardImpactOffset = 3.8,
	GroundSlamPitchY = -0.58, -- solo rompe piso al pegar mirando/apuntando claramente hacia abajo
	KiBlastMaxRange = 160,
	KiBlastSpeed = 165,
	KiBlastMinTravelTime = 0.08,
	KiBlastMaxTravelTime = 0.95,
	KiBlastSplashRadius = 7.5,
	KiBlastDummyBonusGain = 2,
	SuperDamageMult = 1.5,
	HoldAttackPollInterval = 0.04,
	MeleeMaxCleaveTargets = 3,
}

GameConfig.Movement = {
	GuardWalkSpeed = 8,
	GuardJumpPower = 30,
	DashBaseSpeed = 68,
	DashSpeedPerAgility = 0.45,
	DashMaxSpeed = 108,
	DashMaxForce = 75000,
	DashDuration = 0.21,
	DashAfterimageCount = 3,
	DashAfterimageInterval = 0.07,
}

GameConfig.Flight = {
	DoubleTapWindow = 0.34,
	BaseSpeed = 52,
	SpeedPerAgility = 0.42,
	MaxBaseSpeed = 128,
	FormSpeedMult = 1.65,
	MaxTotalSpeed = 195,
	VerticalSpeedRatio = 0.78,
	AccelRate = 12.0,
	DecelRate = 9.5,
	MaxForce = 180000,
	OrientationResponsiveness = 18,
	MaxForwardPitchDeg = 52,
	MaxBankRollDeg = 26,
	TakeoffBoostY = 18,
}

GameConfig.Costs = {
	KiBlast = 18,
	KiBlastPct = 0.045,        -- escala suavemente con KiMax en mid/late game
	SuperMinKiRatio = 0.35,
	SuperDrainPerSec = 6.5,
	PassiveKiRegenPerSec = 3.0,
	PassiveKiRegenPct = 0.028, -- 2.8% de KiMax por segundo en base
	KiGainPerChargeTick = 16,
	KiGainChargePct = 0.11,    -- 11% de KiMax por tick al cargar con C
	VitalityHealOnTrain = 14,
	VitalityHealPct = 0.06,    -- 6% HP maximo al entrenar flexiones
}

GameConfig.Multipliers = {
	DummyHitBonus = 2,
	GravityZoneBonus = 1.5,
	SuperFormBonus = 2,
}

GameConfig.Scaling = {
	BaseWalkSpeed = 16,
	WalkSpeedPerAgility = 0.35,
	MaxWalkSpeed = 48,
	SuperWalkSpeedBonus = 8,

	BaseJumpPower = 50,
	JumpPowerPerAgility = 0.35,
	MaxJumpPower = 82,

	BaseMaxHealth = 100,
	HealthPerVitality = 6,

	BaseMaxKi = 100,
	KiPerStat = 5,

	BasePunchDamage = 12,
	DamagePerAttack = 2.5,

	BaseKiBlastDamage = 20,
	DamagePerKi = 3.0,

	MaxMitigationPercent = 75,
	MitigationHalfPoint = 40,

	AgilitySpeedHalfPoint = 45,       -- curva suave de aceleracion por Agilidad
	MaxAttackSpeedMult = 2.65,        -- hasta 2.65x mas rapido al golpear (CD min ~0.12s)
	MinAttackCooldown = 0.12,
	MaxKiBlastSpeedMult = 2.40,       -- hasta 2.4x mas rapido lanzando Ondas de Ki (CD min ~0.37s)
	MinKiBlastCooldown = 0.36,
	MaxKiProjectileMult = 1.75,       -- las bolas de Ki viajan hasta 75% mas rapido
}

GameConfig.ServerLoop = {
	TickInterval = 0.20,
	RespawnSyncDelay = 0.15,
}

GameConfig.Arena = {
	FolderName = "DBZ_Arena",
	DummiesFolderName = "Dummies",
	EnemiesFolderName = "Enemies",
	DestructiblesFolderName = "Destructibles",
	TreesFolderName = "Trees",
	BouldersFolderName = "Boulders",
	MountainsFolderName = "Mountains",
	VoxelFolderName = "VoxelWorld",
	VfxFolderName = "DBZ_VFX",
	GravityPadName = "GravityZonePad",
	GravityZoneCenter = Vector3.new(-36, 0.6, -10),
	GravityZoneRadius = 15,
	DummyRegenDelay = 2.2,
	DummyWobbleSteps = 10,
	DummyWobbleStepTime = 0.03,
	DummyWobbleAngleDeg = 22,
}

GameConfig.Destruction = {
	CraterLifetime = 14.0,
	DebrisLifetime = 5.5,
	PropRegenTime = 16.0,
	MountainRegenTime = 26.0,
	MountainMaxHP = 45000,         -- indestructible en base, cede al escalar fases y poder
	MountainRegenPerSec = 140,     -- regeneracion estructural continua
	MountainRegenTickInterval = 0.5,
	MountainDamagePowerExp = 2.0,  -- escalado fuerte con Poder
	MountainDamageFormExp = 1.15,  -- escalado limpio compatible con las 100 fases
	CraterSameSpotDist = 1.6,      -- solo reutiliza crater si es literalmente el mismo punto
	CraterReplaceRatio = 1.18,     -- un crater mas grande en el mismo punto reemplaza al chico
	CraterLayerStep = 0.008,       -- micro-capa (8mm) para fusionar crateres sin z-fighting
	CraterLayerSlots = 16,
	MaxActiveCraters = 14,
	MaxActiveDebris = 42,
	MaxActiveLeaves = 36,
	TreeBendOuterMargin = 26,
	AuraWindTickInterval = 0.48,   -- frecuencia del empuje ambiental del aura activa
	KiBlastCraterRadius = 8.5,
	KiBlastPower = 1.45,
	KiChargeSwayRadius = 34,
	KiChargePowerRadiusGain = 42,  -- radio extra segun Poder al cargar Ki
	KiChargeFormRadiusBonus = 28,  -- bonus al cargar Ki estando transformado
	KiChargeSwayIntensity = 0.78,
	KiChargeCrackPowerThreshold = 1.55,
	MeleeDestroyRange = 10.5,
	MeleeMinDot = 0.20,
	MeleeCloseRange = 6.0,
	MeleeHitsToBreakBase = 2,
	MeleeOneShotScaleThreshold = 1.45,
	DetransformRadiusRatio = 0.34,
	DetransformPowerRatio = 0.35,
}

-- Motor de Destruccion Lazy Voxel (subdivision adaptativa Octree hasta micro-cubos 2x2x2 + Greedy Merge)
GameConfig.Voxel = {
	TileSizeXZ = 64,
	GroundDepth = 32,
	PlayableHalfExtent = 768,      -- 1536x1536 (24x24 = 576 bloques base de 64x32x64)
	FineVoxelSize = 2,             -- micro-bloques realistas 2x2x2 studs (8x mas fino que 4x4x4)
	CoarseVoxelSize = 4,           -- bloques 4x4x4 solo en mega-explosiones endgame (> FineMaxRadius)
	FineMaxRadius = 9.5,           -- radios <= 9.5 studs usan resolucion fina 2x2x2
	MaxActiveSubParts = 2600,      -- presupuesto global maximo de sub-bloques activos simultaneos
	MaxCarvedPartsPerBlast = 420,  -- tope de seguridad por impacto gigante
	ChunkRegenTime = 30.0,         -- segundos antes de fusionar y regenerar el bloque de suelo
	MountainRegenTime = 36.0,      -- segundos antes de regenerar bloques de montana
	ScorchRimBlend = 0.42,         -- oscurecimiento de bordes recien excavados
	MaxDebrisCubesPerBlast = 20,   -- fragmentos fisicos enviados al cliente por explosion
	-- Umbrales de Poder Efectivo para progresion realista (Fase 1 ya no rompe pozos gigantes)
	MinGroundBlastPower = 1500,    -- Ki Blast / Transform / Ground Slam empiezan a picar el suelo (SSJ1+)
	MinKiChargeCarvePower = 25000, -- Cargar Ki [C] empieza a agrietar el suelo (SSJ3-SSJ4+)
	MinKameCarvePower = 400,       -- Kamehameha hace pequenas muescas finas desde temprano
	MinMountainKamePower = 8000,   -- Kamehameha empieza a perforar montanas
	MinMountainBlastPower = 25000, -- Ki Blasts y golpes pesados empiezan a picar montanas
	DojoProtectMin = Vector3.new(-56, -40, -60),
	DojoProtectMax = Vector3.new(56, 20, 52),
	GrassColor = Color3.fromRGB(84, 146, 70),
	DirtColor = Color3.fromRGB(118, 84, 54),
	StoneColor = Color3.fromRGB(86, 90, 98),
	SandColor = Color3.fromRGB(186, 174, 132),
	LakeCenter = Vector3.new(340, 0, 45),
	LakeRadius = 74,
}

GameConfig.PowerScaling = {
	Divisor = 25,
	LogSlope = 0.13,
	MaxBonus = 2.8, -- escala visual suave de 1.0x hasta 3.8x a lo largo de las 100 fases (10 -> 1T)
	MaxParticleRate = 85,
	MaxCraterRadius = 38,
}

-- Presion de Aura (mid/late-game): vaporiza mobs muy inferiores con tu sola aura o carga de Ki
GameConfig.AuraPressure = {
	MinPower = 600,             -- recien se activa a partir de 600 Poder (Tiers 2-3+)
	DamagePerExcessPower = 0.0045,
	FormDamageExp = 0.35,       -- curva sub-lineal sobre DamageMult para no romper Bosses
	BaseFormMult = 0.75,
	PassiveModeMult = 1.0,      -- transformado quieto/caminando
	ChargeBaseModeMult = 1.65,  -- cargando Ki en base
	ChargeFormModeMult = 2.20,  -- cargando Ki transformado
	BossDamageReduction = 0.25, -- los Bosses resisten 75% de la presion pasiva de aura
	BaseRadius = 11.5,
	MaxRadius = 28.0,
	StartBurstCooldown = 0.55,
}

GameConfig.Dummies = ProgressionData.Dummies
GameConfig.Ranks = ProgressionData.Ranks

-- Optimizacion Multijugador: distancias de culling de VFX/red y ventana de asistencia en Bosses
GameConfig.Multiplayer = {
	VfxNearRange = 280,     -- golpes, dashes, pulsos de viento de aura, popups de dano
	VfxMidRange = 430,      -- Ondas de Ki, crateres, escombros, ataques de Boss
	VfxFarRange = 780,      -- transformaciones explosivas y colapso de montanas
	AssistWindowSec = 25,   -- segundos tras el ultimo golpe para compartir recompensa de kill
	AssistMinHpRatio = 0.05,-- o haber hecho >= 5% del HP maximo del enemigo/Boss
}

GameConfig.Colors = {
	SuperGold = Color3.fromRGB(255, 214, 48),
	SuperCore = Color3.fromRGB(255, 245, 165),
	SuperOrange = Color3.fromRGB(255, 145, 20),
	KiCyan = Color3.fromRGB(70, 212, 255),
	GuardCyan = Color3.fromRGB(64, 186, 255),
	GuardPulse = Color3.fromRGB(115, 220, 255),
	VitalityGreen = Color3.fromRGB(98, 240, 102),
	VitalityOrb = Color3.fromRGB(140, 255, 130),
	DamageNormal = Color3.fromRGB(255, 128, 72),
	DamageHeavy = Color3.fromRGB(255, 224, 72),
	WarningGold = Color3.fromRGB(255, 200, 60),
	NeutralText = Color3.fromRGB(200, 210, 225),
}

GameConfig.CameraShake = {
	MaxIntensity = 1.6,
	DecayRate = 4.8,
	ComboFinisher = 0.35,
	Dash = 0.22,
	KiBlast = 0.40,
	Transform = 1.0,
	Detransform = 0.30,
	DummyHitLight = 0.25,
	DummyHitHeavy = 0.55,
}

return GameConfig
