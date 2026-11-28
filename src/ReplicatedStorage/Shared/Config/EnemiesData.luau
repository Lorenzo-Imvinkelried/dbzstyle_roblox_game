--!strict
-- ReplicatedStorage/Shared/Config/EnemiesData.luau
-- Catalogo distribuido en el valle gigante (2048x2048): 14 enemigos patrullando en 7 niveles + 3 Bosses solitarios.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Types"))

local EnemiesData = {}

EnemiesData.SafeZoneMin = Vector3.new(-54, -20, -58)
EnemiesData.SafeZoneMax = Vector3.new(54, 80, 50)

EnemiesData.AI = {
	TickInterval = 0.12,
	PatrolSpeedRatio = 0.56,
	PatrolPauseMin = 1.4,
	PatrolPauseMax = 3.2,
	OutOfCombatRegenRatio = 0.08,
	GuardBlockExtraReduction = 0.65,
	GuardBlockDefGain = 2,
	EnemyKiBlastSpeed = 108,
	EnemyKiBlastMinRange = 16,
	EnemyKiBlastMaxRange = 68,
	EnemyKiBlastHitRadius = 5.2,
	BossShockwaveTelegraph = 0.72,
	BossShockwaveRadius = 28,
	BossShockwaveCooldown = 7.2,
}

type EnemyInput = {
	id: string,
	name: string,
	lv: number,
	boss: boolean,
	hp: number,
	dmg: number,
	spd: number,
	scale: number,
	pos: Vector3,
	patrol: number,
	respawn: number,
	kiCD: number,
	hitBonus: number,
	skin: Color3,
	armor: Color3,
	accent: Color3,
	aura: Color3,
	rewards: Types.EnemyRewards,
}

local function buildSpec(e: EnemyInput): Types.EnemySpec
	local isBoss = e.boss
	return {
		Id = e.id,
		Name = e.name,
		Level = e.lv,
		IsBoss = isBoss,
		MaxHP = e.hp,
		Damage = e.dmg,
		WalkSpeed = e.spd,
		Scale = e.scale,
		AggroRange = if isBoss then 62 else math.min(58, 36 + e.lv * 0.25),
		LeashRange = if isBoss then 125 else math.min(140, 82 + e.lv * 0.55),
		AttackRange = if isBoss then (8.5 + e.scale * 1.4) else (5.4 + e.scale * 0.9),
		AttackCooldown = if isBoss then 1.0 else math.clamp(1.35 - e.lv * 0.007, 0.78, 1.35),
		PatrolRadius = e.patrol,
		SpawnPos = e.pos,
		RespawnTime = e.respawn,
		CanKiBlast = e.kiCD > 0,
		KiBlastCooldown = e.kiCD,
		KiBlastDamage = math.floor(e.dmg * 0.88),
		HitStatBonus = e.hitBonus,
		SkinColor = e.skin,
		ArmorColor = e.armor,
		AccentColor = e.accent,
		AuraColor = e.aura,
		Rewards = e.rewards,
	}
end

local rawSpawns: { EnemyInput } = {
	-- NV. 1: Saibaman Salvaje (justo al Sur del Dojo — acceso inmediato)
	{
		id = "Saibaman_1", name = "Saibaman Salvaje", lv = 1, boss = false,
		hp = 180, dmg = 14, spd = 15, scale = 0.86, pos = Vector3.new(-18, 3.0, 94), patrol = 28, respawn = 12,
		kiCD = 0, hitBonus = 2,
		skin = Color3.fromRGB(118, 194, 72), armor = Color3.fromRGB(64, 118, 48), accent = Color3.fromRGB(220, 62, 62), aura = Color3.fromRGB(128, 235, 90),
		rewards = { Ataque = 3, Agilidad = 2, Vitalidad = 2 },
	},
	{
		id = "Saibaman_2", name = "Saibaman Salvaje", lv = 1, boss = false,
		hp = 180, dmg = 14, spd = 15, scale = 0.86, pos = Vector3.new(40, 3.0, 92), patrol = 28, respawn = 12,
		kiCD = 0, hitBonus = 2,
		skin = Color3.fromRGB(112, 186, 68), armor = Color3.fromRGB(58, 110, 44), accent = Color3.fromRGB(220, 62, 62), aura = Color3.fromRGB(128, 235, 90),
		rewards = { Ataque = 3, Agilidad = 2, Vitalidad = 2 },
	},

	-- NV. 5: Soldado Galactico (Oeste y Norte cercano)
	{
		id = "Soldado_1", name = "Soldado Galactico", lv = 5, boss = false,
		hp = 1200, dmg = 65, spd = 18, scale = 1.0, pos = Vector3.new(-125, 3.2, -12), patrol = 36, respawn = 15,
		kiCD = 0, hitBonus = 4,
		skin = Color3.fromRGB(172, 140, 210), armor = Color3.fromRGB(232, 235, 245), accent = Color3.fromRGB(145, 58, 218), aura = Color3.fromRGB(176, 98, 255),
		rewards = { Ataque = 8, Defensa = 6, Ki = 6 },
	},
	{
		id = "Soldado_2", name = "Soldado Galactico", lv = 5, boss = false,
		hp = 1200, dmg = 65, spd = 18, scale = 1.0, pos = Vector3.new(14, 3.2, -124), patrol = 36, respawn = 15,
		kiCD = 0, hitBonus = 4,
		skin = Color3.fromRGB(140, 175, 212), armor = Color3.fromRGB(232, 235, 245), accent = Color3.fromRGB(145, 58, 218), aura = Color3.fromRGB(176, 98, 255),
		rewards = { Ataque = 8, Defensa = 6, Ki = 6 },
	},

	-- NV. 15: Guerrero Elite (Valle Medio)
	{
		id = "Elite_1", name = "Guerrero Elite", lv = 15, boss = false,
		hp = 18000, dmg = 420, spd = 22, scale = 1.08, pos = Vector3.new(-235, 3.5, -55), patrol = 44, respawn = 18,
		kiCD = 4.2, hitBonus = 10,
		skin = Color3.fromRGB(230, 186, 152), armor = Color3.fromRGB(28, 48, 108), accent = Color3.fromRGB(255, 198, 46), aura = Color3.fromRGB(78, 176, 255),
		rewards = { Ataque = 28, Defensa = 24, Agilidad = 20, Ki = 28 },
	},
	{
		id = "Elite_2", name = "Guerrero Elite", lv = 15, boss = false,
		hp = 18000, dmg = 420, spd = 22, scale = 1.08, pos = Vector3.new(195, 3.5, -55), patrol = 44, respawn = 18,
		kiCD = 4.2, hitBonus = 10,
		skin = Color3.fromRGB(230, 186, 152), armor = Color3.fromRGB(28, 48, 108), accent = Color3.fromRGB(255, 198, 46), aura = Color3.fromRGB(78, 176, 255),
		rewards = { Ataque = 28, Defensa = 24, Agilidad = 20, Ki = 28 },
	},

	-- NV. 30: Androide Oscuro (Valle Profundo)
	{
		id = "Androide_1", name = "Androide Oscuro", lv = 30, boss = false,
		hp = 260000, dmg = 4500, spd = 25, scale = 1.15, pos = Vector3.new(-275, 3.6, 235), patrol = 48, respawn = 22,
		kiCD = 3.2, hitBonus = 24,
		skin = Color3.fromRGB(184, 192, 206), armor = Color3.fromRGB(24, 26, 34), accent = Color3.fromRGB(255, 52, 82), aura = Color3.fromRGB(255, 58, 92),
		rewards = { Ataque = 95, Defensa = 80, Agilidad = 70, Vitalidad = 80, Ki = 95 },
	},
	{
		id = "Androide_2", name = "Androide Oscuro", lv = 30, boss = false,
		hp = 260000, dmg = 4500, spd = 25, scale = 1.15, pos = Vector3.new(285, 3.6, -245), patrol = 48, respawn = 22,
		kiCD = 3.2, hitBonus = 24,
		skin = Color3.fromRGB(184, 192, 206), armor = Color3.fromRGB(24, 26, 34), accent = Color3.fromRGB(255, 52, 82), aura = Color3.fromRGB(255, 58, 92),
		rewards = { Ataque = 95, Defensa = 80, Agilidad = 70, Vitalidad = 80, Ki = 95 },
	},

	-- NV. 50: Saiyajin Oscuro (Oeste lejano)
	{
		id = "SaiyajinOscuro_1", name = "Saiyajin Oscuro", lv = 50, boss = false,
		hp = 4500000, dmg = 55000, spd = 27, scale = 1.2, pos = Vector3.new(-440, 3.8, 55), patrol = 52, respawn = 24,
		kiCD = 2.9, hitBonus = 60,
		skin = Color3.fromRGB(224, 186, 162), armor = Color3.fromRGB(32, 24, 46), accent = Color3.fromRGB(255, 86, 186), aura = Color3.fromRGB(255, 86, 186),
		rewards = { Ataque = 320, Defensa = 280, Agilidad = 250, Vitalidad = 280, Ki = 320 },
	},
	{
		id = "SaiyajinOscuro_2", name = "Saiyajin Oscuro", lv = 50, boss = false,
		hp = 4500000, dmg = 55000, spd = 27, scale = 1.2, pos = Vector3.new(-380, 3.8, -225), patrol = 52, respawn = 24,
		kiCD = 2.9, hitBonus = 60,
		skin = Color3.fromRGB(224, 186, 162), armor = Color3.fromRGB(32, 24, 46), accent = Color3.fromRGB(255, 86, 186), aura = Color3.fromRGB(255, 86, 186),
		rewards = { Ataque = 320, Defensa = 280, Agilidad = 250, Vitalidad = 280, Ki = 320 },
	},

	-- NV. 70: Guerrero Divino (Sur y Sureste profundo)
	{
		id = "GuerreroDivino_1", name = "Guerrero Divino", lv = 70, boss = false,
		hp = 85000000, dmg = 850000, spd = 29, scale = 1.25, pos = Vector3.new(25, 4.0, 420), patrol = 55, respawn = 26,
		kiCD = 2.6, hitBonus = 160,
		skin = Color3.fromRGB(228, 212, 198), armor = Color3.fromRGB(22, 46, 86), accent = Color3.fromRGB(64, 212, 255), aura = Color3.fromRGB(56, 196, 255),
		rewards = { Ataque = 1200, Defensa = 1000, Agilidad = 950, Vitalidad = 1000, Ki = 1200 },
	},
	{
		id = "GuerreroDivino_2", name = "Guerrero Divino", lv = 70, boss = false,
		hp = 85000000, dmg = 850000, spd = 29, scale = 1.25, pos = Vector3.new(395, 4.0, 215), patrol = 55, respawn = 26,
		kiCD = 2.6, hitBonus = 160,
		skin = Color3.fromRGB(228, 212, 198), armor = Color3.fromRGB(22, 46, 86), accent = Color3.fromRGB(64, 212, 255), aura = Color3.fromRGB(56, 196, 255),
		rewards = { Ataque = 1200, Defensa = 1000, Agilidad = 950, Vitalidad = 1000, Ki = 1200 },
	},

	-- NV. 88: Heraldo del Vacio (Extremos del Valle)
	{
		id = "HeraldoVacio_1", name = "Heraldo del Vacio", lv = 88, boss = false,
		hp = 1800000000, dmg = 14000000, spd = 31, scale = 1.32, pos = Vector3.new(470, 4.2, -195), patrol = 58, respawn = 28,
		kiCD = 2.4, hitBonus = 420,
		skin = Color3.fromRGB(218, 226, 248), armor = Color3.fromRGB(20, 18, 34), accent = Color3.fromRGB(192, 92, 255), aura = Color3.fromRGB(215, 242, 255),
		rewards = { Ataque = 4500, Defensa = 3800, Agilidad = 3500, Vitalidad = 3800, Ki = 4500 },
	},
	{
		id = "HeraldoVacio_2", name = "Heraldo del Vacio", lv = 88, boss = false,
		hp = 1800000000, dmg = 14000000, spd = 31, scale = 1.32, pos = Vector3.new(-195, 4.2, -475), patrol = 58, respawn = 28,
		kiCD = 2.4, hitBonus = 420,
		skin = Color3.fromRGB(218, 226, 248), armor = Color3.fromRGB(20, 18, 34), accent = Color3.fromRGB(192, 92, 255), aura = Color3.fromRGB(215, 242, 255),
		rewards = { Ataque = 4500, Defensa = 3800, Agilidad = 3500, Vitalidad = 3800, Ki = 4500 },
	},

	-- BOSS 1 (NV. 25): Guerrero Legendario — Santuario Norte
	{
		id = "Boss_Legendario", name = "Guerrero Legendario", lv = 25, boss = true,
		hp = 150000, dmg = 2800, spd = 24, scale = 1.65, pos = Vector3.new(0, 6.0, -340), patrol = 20, respawn = 32,
		kiCD = 3.5, hitBonus = 30,
		skin = Color3.fromRGB(234, 192, 158), armor = Color3.fromRGB(26, 20, 38), accent = Color3.fromRGB(255, 202, 46), aura = Color3.fromRGB(82, 255, 118),
		rewards = { Ataque = 140, Defensa = 120, Agilidad = 100, Vitalidad = 120, Ki = 140 },
	},

	-- BOSS 2 (NV. 60): Emperador Oscuro — Santuario Noroeste
	{
		id = "Boss_EmperadorOscuro", name = "Emperador Oscuro", lv = 60, boss = true,
		hp = 45000000, dmg = 420000, spd = 28, scale = 1.78, pos = Vector3.new(-490, 6.4, -410), patrol = 22, respawn = 38,
		kiCD = 3.0, hitBonus = 180,
		skin = Color3.fromRGB(228, 224, 240), armor = Color3.fromRGB(22, 18, 30), accent = Color3.fromRGB(168, 72, 255), aura = Color3.fromRGB(168, 72, 255),
		rewards = { Ataque = 1100, Defensa = 950, Agilidad = 850, Vitalidad = 950, Ki = 1100 },
	},

	-- BOSS 3 (NV. 100): Dios de la Destruccion Supremo — Santuario Sureste
	{
		id = "Boss_DiosSupremo", name = "Dios de la Destruccion", lv = 100, boss = true,
		hp = 18000000000, dmg = 120000000, spd = 32, scale = 2.0, pos = Vector3.new(510, 7.0, 465), patrol = 26, respawn = 45,
		kiCD = 2.6, hitBonus = 1200,
		skin = Color3.fromRGB(162, 128, 210), armor = Color3.fromRGB(24, 16, 40), accent = Color3.fromRGB(255, 212, 62), aura = Color3.fromRGB(196, 62, 255),
		rewards = { Ataque = 18000, Defensa = 15000, Agilidad = 14000, Vitalidad = 15000, Ki = 18000 },
	},
}

EnemiesData.Spawns = {} :: { Types.EnemySpec }
for _, e in ipairs(rawSpawns) do
	table.insert(EnemiesData.Spawns, buildSpec(e))
end

return EnemiesData
