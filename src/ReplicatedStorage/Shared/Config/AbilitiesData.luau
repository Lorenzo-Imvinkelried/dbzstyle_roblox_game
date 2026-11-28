--!strict
-- ReplicatedStorage/Shared/Config/AbilitiesData.luau
-- Catalogo de Habilidades especiales equipables en la barra numerica (1..5).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Types"))

local AbilitiesData = {}

AbilitiesData.MaxSlots = 5

AbilitiesData.List = {
	{
		Id = "Kamehameha",
		Name = "Kamehameha",
		ShortName = "Kamehameha",
		Tag = "RAYO CARGABLE",
		MinPower = 0,
		Cooldown = 3.8,
		MinChargeTime = 0.20,
		MaxChargeTime = 2.60,
		MinKiFlat = 18,
		MinKiCostPct = 0.10,
		MaxKiCostPct = 0.34,
		MinDamageMult = 2.4,
		MaxDamageMult = 9.0,
		MinRange = 140,
		MaxRange = 360,
		MinBeamRadius = 1.6,
		MaxBeamRadius = 6.2,
		MinBlastRadius = 10,
		MaxBlastRadius = 30,
		PrimaryColor = Color3.fromRGB(48, 198, 255),
		CoreColor = Color3.fromRGB(238, 252, 255),
		AccentColor = Color3.fromRGB(16, 104, 255),
		Description = "Mantené Click Izq. para cargar y soltá para disparar un rayo explosivo (tecla V: alterna cámara Lock / Cursor Libre). Si morís cargando, estalla en el lugar.",
	},
} :: { Types.AbilityDef }

AbilitiesData.ById = {} :: { [string]: Types.AbilityDef }
for _, ability in ipairs(AbilitiesData.List) do
	AbilitiesData.ById[ability.Id] = ability
end

function AbilitiesData.Get(abilityId: string?): Types.AbilityDef?
	if abilityId and AbilitiesData.ById[abilityId] then
		return AbilitiesData.ById[abilityId]
	end
	return nil
end

return AbilitiesData
