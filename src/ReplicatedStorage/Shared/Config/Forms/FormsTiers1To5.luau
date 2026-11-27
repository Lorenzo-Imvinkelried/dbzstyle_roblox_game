--!strict
-- ReplicatedStorage/Shared/Config/Forms/FormsTiers1To5.luau
-- Catalogo de las primeras 50 fases (Tiers 1 a 5), ordenadas por jerarquia de poder DBZ.

local FormFactory = require(script.Parent:WaitForChild("FormFactory"))

export type TierBlock = {
	Tier: number,
	Name: string,
	Forms: { FormFactory.RawFormEntry },
}

local Tiers: { TierBlock } = {
	{
		Tier = 1,
		Name = "T1: Kaio-Ken & SSJ",
		Forms = {
			{ Id = "Kaioken", Name = "Kaio-Ken", ShortName = "Kaio-Ken", Palette = "Kaioken", Lightning = false, Desc = "Técnica carmesí de multiplicación rápida de energía." },
			{ Id = "Kaioken2", Name = "Kaio-Ken x2", ShortName = "Kaio x2", Palette = "Kaioken", Lightning = false, Desc = "Doble sobrecarga de Ki carmesí." },
			{ Id = "Kaioken3", Name = "Kaio-Ken x3", ShortName = "Kaio x3", Palette = "Kaioken", Lightning = false, Desc = "Presión intensa que estremece el suelo." },
			{ Id = "Kaioken4", Name = "Kaio-Ken x4", ShortName = "Kaio x4", Palette = "Kaioken", Lightning = false, Desc = "Poder límite para choques de energía." },
			{ Id = "Oozaru", Name = "Oozaru", ShortName = "Oozaru", Palette = "Oozaru", Lightning = false, Desc = "Fuerza bestial del gran mono Saiyajin." },
			{ Id = "Kaioken10", Name = "Kaio-Ken x10", ShortName = "Kaio x10", Palette = "Kaioken", Lightning = false, Desc = "Aura ardiente multiplicada diez veces." },
			{ Id = "Kaioken20", Name = "Kaio-Ken x20", ShortName = "Kaio x20", Palette = "Kaioken", Lightning = true, Desc = "Máxima potencia Kaio-Ken con chispas carmesí." },
			{ Id = "FalseSSJ", Name = "Falso Super Saiyajin", ShortName = "Falso SSJ", Palette = "PrimalAmber", Lightning = false, Desc = "Despertar dorado incompleto impulsado por ira." },
			{ Id = "SSJ1", Name = "Super Saiyajin", ShortName = "SSJ", Palette = "SSJGold", Lightning = false, Desc = "El legendario guerrero de aura dorada." },
			{ Id = "SSJGrade2", Name = "Super Saiyajin Grade 2 (Ascendido)", ShortName = "SSJ G2", Palette = "SSJGold", Lightning = false, Desc = "Fuerza muscular y Ki superiores al SSJ base." },
		},
	},
	{
		Tier = 2,
		Name = "T2: Maestría SSJ",
		Forms = {
			{ Id = "SSJGrade3", Name = "Super Saiyajin Grade 3 (Ultra)", ShortName = "SSJ G3", Palette = "SSJGold", Lightning = false, Desc = "Desborde de potencia física dorada." },
			{ Id = "SSJFullPower", Name = "Super Saiyajin Full Power", ShortName = "SSJ FP", Palette = "SSJGold", Lightning = false, Desc = "Dominio total del SSJ sin desgaste." },
			{ Id = "SSJGotenks", Name = "Super Saiyajin Gotenks", ShortName = "SSJ Gotenks", Palette = "SSJGold", Lightning = false, Desc = "Energía explosiva de fusión juvenil." },
			{ Id = "SSJ2", Name = "Super Saiyajin 2", ShortName = "SSJ 2", Palette = "SSJGold", Lightning = true, Desc = "Poder desbordante rodeado de rayos eléctricos." },
			{ Id = "SSJ2FP", Name = "Super Saiyajin 2 Full Power", ShortName = "SSJ 2 FP", Palette = "SSJGold", Lightning = true, Desc = "Descargas doradas al 100% de intensidad." },
			{ Id = "SSJ3", Name = "Super Saiyajin 3", ShortName = "SSJ 3", Palette = "SSJGold", Lightning = true, Desc = "Transformación extrema que sacude el planeta." },
			{ Id = "SSJ3Gotenks", Name = "Super Saiyajin 3 Gotenks", ShortName = "SSJ3 Gotenks", Palette = "SSJGold", Lightning = true, Desc = "Poder caótico capaz de rasgar dimensiones." },
			{ Id = "SSJ3Asc", Name = "Super Saiyajin 3 Ascendido", ShortName = "SSJ 3 Asc", Palette = "SSJGold", Lightning = true, Desc = "Fase 3 refinada más allá de su límite." },
			{ Id = "SSJ3FP", Name = "Super Saiyajin 3 Full Power", ShortName = "SSJ 3 FP", Palette = "SSJGold", Lightning = true, Desc = "Dominio absoluto de la tercera transformación." },
			{ Id = "PotentialUnleashed", Name = "Potential Unleashed", ShortName = "Potencial", Palette = "Mystic", Lightning = false, Desc = "Todo el potencial latente liberado en estado puro." },
		},
	},
	{
		Tier = 3,
		Name = "T3: Místico & Villanos",
		Forms = {
			{ Id = "MysticGohan", Name = "Mystic / Ultimate Gohan", ShortName = "Ultimate", Palette = "Mystic", Lightning = false, Desc = "Aura blanca cristalina de poder definitivo." },
			{ Id = "UltimateGotenks", Name = "Ultimate Gotenks", ShortName = "Ult Gotenks", Palette = "Mystic", Lightning = true, Desc = "Fusión perfeccionada con potencial desbloqueado." },
			{ Id = "MetalCooler", Name = "Metal Cooler", ShortName = "Metal Cooler", Palette = "MetalSilver", Lightning = true, Desc = "Cuerpo biomecánico plateado de regeneración fría." },
			{ Id = "Super17", Name = "Super 17", ShortName = "Super 17", Palette = "VillainDark", Lightning = true, Desc = "Fusión androide con absorción de energía." },
			{ Id = "Super17FP", Name = "Super 17 Full Power", ShortName = "Super 17 FP", Palette = "VillainDark", Lightning = true, Desc = "Sobrecarga violeta al máximo voltaje." },
			{ Id = "BabyVegeta", Name = "Baby Vegeta", ShortName = "Baby Veg", Palette = "VillainDark", Lightning = false, Desc = "Poder Tsufur fusionado con orgullo Saiyajin." },
			{ Id = "SuperBaby1", Name = "Super Baby Vegeta 1", ShortName = "Baby 1", Palette = "VillainDark", Lightning = true, Desc = "Primera evolución parasitaria de alto Ki." },
			{ Id = "SuperBaby2", Name = "Super Baby Vegeta 2", ShortName = "Baby 2", Palette = "VillainDark", Lightning = true, Desc = "Aura oscura cargada de venganza galáctica." },
			{ Id = "GreatApeBaby", Name = "Great Ape Baby", ShortName = "Ape Baby", Palette = "Oozaru", Lightning = true, Desc = "Coloso dorado controlado por Baby." },
			{ Id = "GoldenOozaru", Name = "Golden Oozaru", ShortName = "Gold Oozaru", Palette = "SSJGold", Lightning = true, Desc = "Furia primordial del gran mono dorado." },
		},
	},
	{
		Tier = 4,
		Name = "T4: Primal & SSJ 4",
		Forms = {
			{ Id = "ControlledGoldenOozaru", Name = "Oozaru Dorado Controlado", ShortName = "Oozaru Ctrl", Palette = "PrimalAmber", Lightning = true, Desc = "Fuerza del mono dorado domada por la voluntad." },
			{ Id = "SSJ4", Name = "Super Saiyajin 4", ShortName = "SSJ 4", Palette = "SSJ4Crimson", Lightning = false, Desc = "Forma definitiva del linaje primal Saiyajin." },
			{ Id = "SSJ4Asc", Name = "Super Saiyajin 4 Ascendido", ShortName = "SSJ 4 Asc", Palette = "SSJ4Crimson", Lightning = true, Desc = "Evolución carmesí con energía desbordada." },
			{ Id = "SSJ4FP", Name = "Super Saiyajin 4 Full Power", ShortName = "SSJ 4 FP", Palette = "SSJ4Crimson", Lightning = true, Desc = "Máximo poder del guerrero primal." },
			{ Id = "SSJPrimal", Name = "Super Saiyajin Primal", ShortName = "Primal", Palette = "PrimalAmber", Lightning = false, Desc = "Instinto salvaje cristalizado en Ki ardiente." },
			{ Id = "SSJPrimal2", Name = "Super Saiyajin Primal 2", ShortName = "Primal 2", Palette = "PrimalAmber", Lightning = true, Desc = "Segunda etapa primal con relámpagos áureos." },
			{ Id = "SSJPrimal3", Name = "Super Saiyajin Primal 3", ShortName = "Primal 3", Palette = "PrimalAmber", Lightning = true, Desc = "Tercer despertar del poder ancestral." },
			{ Id = "SuperGogeta", Name = "Super Gogeta", ShortName = "S. Gogeta", Palette = "SSJGold", Lightning = true, Desc = "Fusión metamorana de velocidad y brillo puro." },
			{ Id = "SuperVegito", Name = "Super Vegito", ShortName = "S. Vegito", Palette = "SSJGold", Lightning = true, Desc = "Fusión Pothala invencible de Ki dorado." },
			{ Id = "SSJ4Gogeta", Name = "Super Saiyajin 4 Gogeta", ShortName = "SSJ4 Gogeta", Palette = "SSJ4Crimson", Lightning = true, Desc = "El pináculo absoluto del poder SSJ4." },
		},
	},
	{
		Tier = 5,
		Name = "T5: Furia Legendaria",
		Forms = {
			{ Id = "WrathfulBroly", Name = "Wrathful Broly", ShortName = "Wrathful", Palette = "LegendaryGreen", Lightning = false, Desc = "Poder Oozaru canalizado en forma humana." },
			{ Id = "SSJIkari", Name = "Super Saiyajin Ikari", ShortName = "SSJ Ikari", Palette = "LegendaryGreen", Lightning = true, Desc = "Rabia desatada de energía salvaje." },
			{ Id = "SSJBerserker", Name = "Super Saiyajin Berserker", ShortName = "Berserker", Palette = "LegendaryGreen", Lightning = true, Desc = "Aura verde incontrolable de destrucción." },
			{ Id = "SSJBerserker2", Name = "Super Saiyajin Berserker 2", ShortName = "Berserker 2", Palette = "LegendaryGreen", Lightning = true, Desc = "Segunda etapa berserker con tormenta de Ki." },
			{ Id = "SSJRage", Name = "Super Saiyajin Rage", ShortName = "SSJ Rage", Palette = "BlueDivine", Lightning = true, Desc = "Doble aura dorada y azul nacida de la furia." },
			{ Id = "LSSJBrolyZ", Name = "Legendary Super Saiyan Broly (Z)", ShortName = "LSSJ Z", Palette = "LegendaryGreen", Lightning = true, Desc = "El demonio legendario de Ki esmeralda infinito." },
			{ Id = "LSSJBrolyFP", Name = "Legendary Super Saiyan Broly Full Power", ShortName = "LSSJ FP", Palette = "LegendaryGreen", Lightning = true, Desc = "Explosión esmeralda sin freno alguno." },
			{ Id = "SSJLegendary", Name = "Super Saiyajin Legendario", ShortName = "Legendario", Palette = "LegendaryGreen", Lightning = true, Desc = "Mutación legendaria de poder colosal." },
			{ Id = "SSJLegendaryFP", Name = "Super Saiyajin Legendario Full Power", ShortName = "Leg. FP", Palette = "LegendaryGreen", Lightning = true, Desc = "Potencia legendaria al máximo rendimiento." },
			{ Id = "SSJBrolySuper", Name = "Super Saiyajin Broly (Super)", ShortName = "Broly Super", Palette = "LegendaryGreen", Lightning = true, Desc = "Furia capaz de superar a dioses Saiyajin." },
		},
	},
}

return Tiers
