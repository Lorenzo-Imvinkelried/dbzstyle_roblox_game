--!strict
-- ReplicatedStorage/Shared/Config/Forms/FormFactory.luau
-- Generador de curvas balanceadas (exponencial media 1..100) y paletas visuales de aura
-- para construir las 100 transformaciones de forma compacta, limpia y consistente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Types"))

local FormFactory = {}

export type RawFormEntry = {
	Id: string,
	Name: string,
	ShortName: string,
	Palette: string,
	Lightning: boolean,
	Desc: string,
}

type PaletteDef = {
	Primary: Color3,
	Core: Color3,
	Accent: Color3,
	Lightning: Color3,
}

local PALETTES: { [string]: PaletteDef } = {
	Kaioken = {
		Primary = Color3.fromRGB(255, 56, 72),
		Core = Color3.fromRGB(255, 212, 220),
		Accent = Color3.fromRGB(215, 22, 44),
		Lightning = Color3.fromRGB(255, 145, 160),
	},
	Oozaru = {
		Primary = Color3.fromRGB(186, 118, 48),
		Core = Color3.fromRGB(255, 214, 154),
		Accent = Color3.fromRGB(122, 68, 22),
		Lightning = Color3.fromRGB(255, 185, 86),
	},
	SSJGold = {
		Primary = Color3.fromRGB(255, 216, 48),
		Core = Color3.fromRGB(255, 250, 188),
		Accent = Color3.fromRGB(255, 148, 20),
		Lightning = Color3.fromRGB(122, 234, 255),
	},
	Mystic = {
		Primary = Color3.fromRGB(218, 232, 255),
		Core = Color3.fromRGB(255, 255, 255),
		Accent = Color3.fromRGB(130, 168, 235),
		Lightning = Color3.fromRGB(185, 222, 255),
	},
	VillainDark = {
		Primary = Color3.fromRGB(168, 86, 255),
		Core = Color3.fromRGB(234, 204, 255),
		Accent = Color3.fromRGB(98, 28, 178),
		Lightning = Color3.fromRGB(224, 138, 255),
	},
	MetalSilver = {
		Primary = Color3.fromRGB(164, 216, 245),
		Core = Color3.fromRGB(240, 250, 255),
		Accent = Color3.fromRGB(84, 132, 182),
		Lightning = Color3.fromRGB(152, 234, 255),
	},
	SSJ4Crimson = {
		Primary = Color3.fromRGB(242, 66, 94),
		Core = Color3.fromRGB(255, 224, 162),
		Accent = Color3.fromRGB(255, 174, 42),
		Lightning = Color3.fromRGB(255, 222, 92),
	},
	PrimalAmber = {
		Primary = Color3.fromRGB(255, 152, 42),
		Core = Color3.fromRGB(255, 238, 175),
		Accent = Color3.fromRGB(214, 62, 24),
		Lightning = Color3.fromRGB(255, 210, 100),
	},
	LegendaryGreen = {
		Primary = Color3.fromRGB(88, 255, 114),
		Core = Color3.fromRGB(224, 255, 212),
		Accent = Color3.fromRGB(24, 186, 72),
		Lightning = Color3.fromRGB(165, 255, 155),
	},
	GodRed = {
		Primary = Color3.fromRGB(255, 62, 102),
		Core = Color3.fromRGB(255, 206, 170),
		Accent = Color3.fromRGB(255, 112, 34),
		Lightning = Color3.fromRGB(255, 152, 130),
	},
	BlueDivine = {
		Primary = Color3.fromRGB(46, 188, 255),
		Core = Color3.fromRGB(210, 246, 255),
		Accent = Color3.fromRGB(22, 112, 248),
		Lightning = Color3.fromRGB(178, 242, 255),
	},
	BlueKaioken = {
		Primary = Color3.fromRGB(62, 186, 255),
		Core = Color3.fromRGB(255, 210, 224),
		Accent = Color3.fromRGB(255, 42, 78),
		Lightning = Color3.fromRGB(255, 92, 128),
	},
	RosePink = {
		Primary = Color3.fromRGB(255, 86, 186),
		Core = Color3.fromRGB(255, 214, 242),
		Accent = Color3.fromRGB(186, 26, 132),
		Lightning = Color3.fromRGB(255, 155, 224),
	},
	OrangePiccolo = {
		Primary = Color3.fromRGB(255, 138, 28),
		Core = Color3.fromRGB(255, 232, 165),
		Accent = Color3.fromRGB(224, 62, 18),
		Lightning = Color3.fromRGB(255, 192, 82),
	},
	BeastSilver = {
		Primary = Color3.fromRGB(226, 236, 255),
		Core = Color3.fromRGB(255, 255, 255),
		Accent = Color3.fromRGB(216, 42, 92),
		Lightning = Color3.fromRGB(255, 76, 126),
	},
	SSJ5White = {
		Primary = Color3.fromRGB(235, 242, 255),
		Core = Color3.fromRGB(255, 255, 255),
		Accent = Color3.fromRGB(162, 184, 222),
		Lightning = Color3.fromRGB(142, 224, 255),
	},
	BlackFrieza = {
		Primary = Color3.fromRGB(142, 62, 255),
		Core = Color3.fromRGB(232, 212, 255),
		Accent = Color3.fromRGB(28, 24, 38),
		Lightning = Color3.fromRGB(198, 120, 255),
	},
	UltraInstinct = {
		Primary = Color3.fromRGB(218, 244, 255),
		Core = Color3.fromRGB(255, 255, 255),
		Accent = Color3.fromRGB(110, 198, 255),
		Lightning = Color3.fromRGB(230, 248, 255),
	},
	UltraEgo = {
		Primary = Color3.fromRGB(178, 52, 255),
		Core = Color3.fromRGB(246, 206, 255),
		Accent = Color3.fromRGB(112, 16, 198),
		Lightning = Color3.fromRGB(238, 118, 255),
	},
	AngelDivine = {
		Primary = Color3.fromRGB(165, 248, 255),
		Core = Color3.fromRGB(255, 255, 255),
		Accent = Color3.fromRGB(255, 224, 118),
		Lightning = Color3.fromRGB(255, 248, 196),
	},
	AbsoluteCosmic = {
		Primary = Color3.fromRGB(255, 228, 112),
		Core = Color3.fromRGB(255, 255, 255),
		Accent = Color3.fromRGB(112, 216, 255),
		Lightning = Color3.fromRGB(255, 138, 248),
	},
}

local function roundNice(val: number): number
	if val <= 0 then
		return 0
	end
	if val < 50 then
		return math.floor(val / 5 + 0.5) * 5
	end
	local exp = math.floor(math.log10(val))
	local step = math.pow(10, math.max(0, exp - 1))
	return math.floor(val / step + 0.5) * step
end

function FormFactory.BuildForm(index: number, tier: number, tierName: string, entry: RawFormEntry): Types.FormDef
	local k = index - 1
	local frac = k / 99
	local pal = PALETTES[entry.Palette] or PALETTES.SSJGold

	local minPower = if index == 1 then 0 else roundNice(15 * math.pow(1.285, k))
	local rawStatMult = 1.25 * math.pow(1.132, k)
	local statMult = if rawStatMult < 10 then math.floor(rawStatMult * 20 + 0.5) / 20 else roundNice(rawStatMult)
	local rawDmgMult = 1.20 * math.pow(1.105, k)
	local dmgMult = if rawDmgMult < 10 then math.floor(rawDmgMult * 20 + 0.5) / 20 else roundNice(rawDmgMult)

	return {
		Id = entry.Id,
		Index = index,
		Tier = tier,
		TierName = tierName,
		Name = entry.Name,
		ShortName = entry.ShortName,
		MinPower = minPower,
		StatMult = statMult,
		DamageMult = dmgMult,
		SpeedBonus = math.floor(4 + 34 * math.pow(frac, 0.7)),
		KiDrainPerSec = math.floor((4.0 + 16.0 * frac) * 10 + 0.5) / 10,
		KiDrainPct = 0.024 + 0.032 * frac,
		MinKiRatio = 0.22 + 0.28 * frac,
		PrimaryColor = pal.Primary,
		CoreColor = pal.Core,
		AccentColor = pal.Accent,
		HasLightning = entry.Lightning,
		LightningColor = pal.Lightning,
		BlastRadius = math.floor((14 + 38 * math.pow(frac, 0.65)) * 10) / 10,
		BlastPower = math.floor((1.1 + 5.4 * math.pow(frac, 0.75)) * 10) / 10,
		AuraWindRadius = math.floor(38 + 165 * math.pow(frac, 0.65)),
		AuraWindIntensity = math.floor((0.75 + 2.25 * math.pow(frac, 0.7)) * 100) / 100,
		Description = entry.Desc,
	}
end

return FormFactory
