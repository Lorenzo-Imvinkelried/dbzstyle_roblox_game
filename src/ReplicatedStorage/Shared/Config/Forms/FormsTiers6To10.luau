--!strict
-- ReplicatedStorage/Shared/Config/Forms/FormsTiers6To10.luau
-- Catalogo de las fases 51 a 100 (Tiers 6 a 10): Dioses, Blue, Bestia, SSJ 5-10, Ultra y Absoluto.

local FormFactory = require(script.Parent:WaitForChild("FormFactory"))

export type TierBlock = {
	Tier: number,
	Name: string,
	Forms: { FormFactory.RawFormEntry },
}

local Tiers: { TierBlock } = {
	{
		Tier = 6,
		Name = "T6: Ki Divino & Rosé",
		Forms = {
			{ Id = "SSJGod", Name = "Super Saiyajin Dios", ShortName = "SSJ Dios", Palette = "GodRed", Lightning = false, Desc = "Llamas divinas carmesí del ritual sagrado." },
			{ Id = "SSJGodAsc", Name = "Super Saiyajin Dios Ascendido", ShortName = "Dios Asc", Palette = "GodRed", Lightning = true, Desc = "Ki divino rojo refinado con destellos." },
			{ Id = "SSJPrimalGod", Name = "Super Saiyajin Primal Dios", ShortName = "Primal Dios", Palette = "GodRed", Lightning = true, Desc = "Fusión de instinto primal y divinidad." },
			{ Id = "SSJLegGod", Name = "Super Saiyajin Legendario Dios", ShortName = "Leg. Dios", Palette = "LegendaryGreen", Lightning = true, Desc = "Energía legendaria elevada a nivel divino." },
			{ Id = "GoldenCooler", Name = "Golden Cooler", ShortName = "Gold Cooler", Palette = "SSJGold", Lightning = true, Desc = "Evolución dorada imperial de Cooler." },
			{ Id = "GoldenFrieza", Name = "Golden Frieza", ShortName = "Gold Frieza", Palette = "SSJGold", Lightning = true, Desc = "Brillo dorado letal del emperador galáctico." },
			{ Id = "SSJBlue", Name = "Super Saiyajin Blue", ShortName = "SSJ Blue", Palette = "BlueDivine", Lightning = true, Desc = "Super Saiyajin potenciado con Ki divino azul." },
			{ Id = "SSJRose", Name = "Super Saiyajin Rosé", ShortName = "SSJ Rosé", Palette = "RosePink", Lightning = true, Desc = "Divinidad carmesí-rosa de elegancia mortal." },
			{ Id = "SSJRoseFP", Name = "Super Saiyajin Rosé Full Power", ShortName = "Rosé FP", Palette = "RosePink", Lightning = true, Desc = "Guadaña de Ki rosado al 100%." },
			{ Id = "SSJBluePerfected", Name = "Super Saiyajin Blue Perfected", ShortName = "Blue Perf.", Palette = "BlueDivine", Lightning = true, Desc = "Ki azul sellado sin fugas de energía." },
		},
	},
	{
		Tier = 7,
		Name = "T7: Blue Evo & Fusiones",
		Forms = {
			{ Id = "SSJBlueKK", Name = "Super Saiyajin Blue Kaioken", ShortName = "Blue KK", Palette = "BlueKaioken", Lightning = true, Desc = "Doble aura azul divina y carmesí Kaio-Ken." },
			{ Id = "SSJBlueKK10", Name = "Super Saiyajin Blue Kaioken x10", ShortName = "Blue KKx10", Palette = "BlueKaioken", Lightning = true, Desc = "Diez veces el poder del Ki divino azul." },
			{ Id = "SSJBlueKK20", Name = "Super Saiyajin Blue Kaioken x20", ShortName = "Blue KKx20", Palette = "BlueKaioken", Lightning = true, Desc = "Límite extremo capaz de desafiar dioses." },
			{ Id = "SSJBlueEvo", Name = "Super Saiyajin Blue Evolution", ShortName = "Blue Evo", Palette = "BlueDivine", Lightning = true, Desc = "Azul zafiro profundo nacido del orgullo." },
			{ Id = "SSJFPBroly", Name = "Super Saiyajin Full Power Broly", ShortName = "Broly FP", Palette = "LegendaryGreen", Lightning = true, Desc = "Tormenta esmeralda que quiebra realidades." },
			{ Id = "SSJ4GokuLB", Name = "Super Saiyan 4 Goku (Limit Breaker)", ShortName = "SSJ4 LB G", Palette = "SSJ4Crimson", Lightning = true, Desc = "SSJ4 sobrealimentado con Ki divino." },
			{ Id = "SSJ4VegetaLB", Name = "Super Saiyan 4 Vegeta (Limit Breaker)", ShortName = "SSJ4 LB V", Palette = "SSJ4Crimson", Lightning = true, Desc = "Orgullo primal rompiendo toda barrera." },
			{ Id = "SSJ4GogetaLB", Name = "Super Saiyan 4 Gogeta (Limit Breaker)", ShortName = "Gogeta4 LB", Palette = "SSJ4Crimson", Lightning = true, Desc = "Fusión primal con poder de dioses." },
			{ Id = "VegitoBlue", Name = "Vegito Blue", ShortName = "Vegito Blue", Palette = "BlueDivine", Lightning = true, Desc = "Fusión Pothala envuelta en Ki divino." },
			{ Id = "GogetaBlue", Name = "Gogeta Blue", ShortName = "Gogeta Blue", Palette = "BlueDivine", Lightning = true, Desc = "Fusión perfecta que domina el combate divino." },
		},
	},
	{
		Tier = 8,
		Name = "T8: Bestia & Blue/Rosé 2–4",
		Forms = {
			{ Id = "GogetaBlueFP", Name = "Gogeta Blue (Full Power)", ShortName = "Gogeta FP", Palette = "BlueDivine", Lightning = true, Desc = "Máxima descarga dimensional de Gogeta Blue." },
			{ Id = "OrangePiccolo", Name = "Orange Piccolo", ShortName = "Orange Pic.", Palette = "OrangePiccolo", Lightning = false, Desc = "Poder namekiano colosal de tono naranja." },
			{ Id = "OrangePiccoloAwk", Name = "Orange Piccolo Awakened", ShortName = "Orange Awk", Palette = "OrangePiccolo", Lightning = true, Desc = "Despertar total del guardián naranja." },
			{ Id = "BeastGohan", Name = "Beast Gohan", ShortName = "Beast", Palette = "BeastSilver", Lightning = true, Desc = "Aura plateada con relámpagos magenta letales." },
			{ Id = "SSJBlue2", Name = "Super Saiyajin Blue 2", ShortName = "Blue 2", Palette = "BlueDivine", Lightning = true, Desc = "Segunda evolución del Super Saiyajin Blue." },
			{ Id = "SSJRose2", Name = "Super Saiyajin Rosé 2", ShortName = "Rosé 2", Palette = "RosePink", Lightning = true, Desc = "Segunda evolución del Ki divino Rosé." },
			{ Id = "SSJBlue3", Name = "Super Saiyajin Blue 3", ShortName = "Blue 3", Palette = "BlueDivine", Lightning = true, Desc = "Tercera etapa azul de destrucción sísmica." },
			{ Id = "SSJRose3", Name = "Super Saiyajin Rosé 3", ShortName = "Rosé 3", Palette = "RosePink", Lightning = true, Desc = "Tercera etapa rosada de poder abrumador." },
			{ Id = "SSJBlue4", Name = "Super Saiyajin Blue 4", ShortName = "Blue 4", Palette = "BlueDivine", Lightning = true, Desc = "Unión suprema de SSJ4 y divinidad Blue." },
			{ Id = "SSJRose4", Name = "Super Saiyajin Rosé 4", ShortName = "Rosé 4", Palette = "RosePink", Lightning = true, Desc = "Unión oscura de poder primal y Rosé." },
		},
	},
	{
		Tier = 9,
		Name = "T9: SSJ 5–10 & Black",
		Forms = {
			{ Id = "SSJ5", Name = "Super Saiyajin 5", ShortName = "SSJ 5", Palette = "SSJ5White", Lightning = true, Desc = "Mítica quinta fase plateada de aura titánica." },
			{ Id = "SSJ5FP", Name = "Super Saiyajin 5 Full Power", ShortName = "SSJ 5 FP", Palette = "SSJ5White", Lightning = true, Desc = "Dominio pleno del mítico SSJ5." },
			{ Id = "SSJ6", Name = "Super Saiyajin 6", ShortName = "SSJ 6", Palette = "SSJ5White", Lightning = true, Desc = "Sexta evolución trascendiendo lo mortal." },
			{ Id = "SSJ7", Name = "Super Saiyajin 7", ShortName = "SSJ 7", Palette = "AbsoluteCosmic", Lightning = true, Desc = "Séptimo escalón de energía cósmica." },
			{ Id = "SSJ8", Name = "Super Saiyajin 8", ShortName = "SSJ 8", Palette = "AbsoluteCosmic", Lightning = true, Desc = "Octava transformación de poder astral." },
			{ Id = "SSJ9", Name = "Super Saiyajin 9", ShortName = "SSJ 9", Palette = "AbsoluteCosmic", Lightning = true, Desc = "Novena fase al borde de la omnipotencia." },
			{ Id = "SSJ10", Name = "Super Saiyajin 10", ShortName = "SSJ 10", Palette = "AbsoluteCosmic", Lightning = true, Desc = "Décima transformación legendaria definitiva." },
			{ Id = "BlackFrieza", Name = "Black Frieza", ShortName = "Black Frieza", Palette = "BlackFrieza", Lightning = true, Desc = "Diez años de entrenamiento oscuro absoluto." },
			{ Id = "UISign", Name = "Ultra Instinct Sign", ShortName = "UI Sign", Palette = "UltraInstinct", Lightning = false, Desc = "Reflejo divino inicial de aura plateada." },
			{ Id = "UIOmen", Name = "Ultra Instinct Omen", ShortName = "UI Omen", Palette = "UltraInstinct", Lightning = true, Desc = "Presagio perfeccionado de velocidad pura." },
		},
	},
	{
		Tier = 10,
		Name = "T10: Divinidad Absoluta",
		Forms = {
			{ Id = "UIPerfected", Name = "Ultra Instinct Perfected", ShortName = "UI Perf.", Palette = "UltraInstinct", Lightning = true, Desc = "Doctrina Egoísta dominada de resplandor blanco." },
			{ Id = "TrueUI", Name = "True Ultra Instinct", ShortName = "True UI", Palette = "UltraInstinct", Lightning = true, Desc = "Instinto unido a las emociones Saiyajin." },
			{ Id = "UIAscended", Name = "Ultra Instinto Ascendido", ShortName = "UI Asc.", Palette = "UltraInstinct", Lightning = true, Desc = "Nivel superior de serenidad y reflejo divino." },
			{ Id = "UIMasteredFP", Name = "Ultra Instinto Dominado Full Power", ShortName = "UI Dom. FP", Palette = "UltraInstinct", Lightning = true, Desc = "Avatar de energía plateada al límite." },
			{ Id = "HakaiForm", Name = "Hakai Energy Form", ShortName = "Hakai", Palette = "UltraEgo", Lightning = true, Desc = "Energía pura de la destrucción universal." },
			{ Id = "UltraEgo", Name = "Ultra Ego", ShortName = "Ultra Ego", Palette = "UltraEgo", Lightning = true, Desc = "Doctrina de destrucción que crece en combate." },
			{ Id = "UltraEgoAsc", Name = "Ultra Ego Ascendido", ShortName = "Ego Asc.", Palette = "UltraEgo", Lightning = true, Desc = "Fuego púrpura divino desatado al máximo." },
			{ Id = "SupremeAngel", Name = "Ángel Supremo", ShortName = "Ángel Sup.", Palette = "AngelDivine", Lightning = true, Desc = "Autoridad celestial por encima de los universos." },
			{ Id = "SupremeHakaishin", Name = "Dios de la Destrucción Supremo", ShortName = "Dios Dest.", Palette = "UltraEgo", Lightning = true, Desc = "Soberano absoluto de la aniquilación cósmica." },
			{ Id = "AbsoluteSaiyan", Name = "Saiyajin Absoluto (Forma Final)", ShortName = "Absoluto", Palette = "AbsoluteCosmic", Lightning = true, Desc = "La cúspide definitiva de las 100 transformaciones." },
		},
	},
}

return Tiers
