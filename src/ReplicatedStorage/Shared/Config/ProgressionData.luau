--!strict
-- ReplicatedStorage/Shared/Config/ProgressionData.luau
-- Rangos de Poder (Aprendiz -> Entidad Absoluta) y los 5 Dummies de entrenamiento escalados.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Types"))

local ProgressionData = {}

ProgressionData.Dummies = {
	{
		Name = "Dummy Basico",
		Position = Vector3.new(-10, 0.5, -24),
		MaxHP = 500,
		Color = Color3.fromRGB(255, 118, 64),
		BonusMult = 2,
		MinPower = 0,
	},
	{
		Name = "Dummy Guerrero",
		Position = Vector3.new(0, 0.5, -26),
		MaxHP = 15000,
		Color = Color3.fromRGB(72, 188, 255),
		BonusMult = 5,
		MinPower = 400,
	},
	{
		Name = "Dummy Maestro",
		Position = Vector3.new(10, 0.5, -24),
		MaxHP = 350000,
		Color = Color3.fromRGB(255, 206, 52),
		BonusMult = 15,
		MinPower = 20000,
	},
	{
		Name = "Dummy Divino",
		Position = Vector3.new(-20, 0.5, -22),
		MaxHP = 12000000,
		Color = Color3.fromRGB(54, 178, 255),
		BonusMult = 50,
		MinPower = 1000000,
	},
	{
		Name = "Dummy Absoluto",
		Position = Vector3.new(20, 0.5, -22),
		MaxHP = 400000000,
		Color = Color3.fromRGB(218, 128, 255),
		BonusMult = 160,
		MinPower = 80000000,
	},
} :: { Types.DummySpec }

ProgressionData.Ranks = {
	{ MinPower = 0, Name = "Aprendiz", Color = Color3.fromRGB(205, 215, 225) },
	{ MinPower = 100, Name = "Guerrero Z", Color = Color3.fromRGB(96, 214, 255) },
	{ MinPower = 650, Name = "Artista Marcial", Color = Color3.fromRGB(95, 240, 145) },
	{ MinPower = 3500, Name = "Elite Saiyajin", Color = Color3.fromRGB(255, 198, 66) },
	{ MinPower = 22000, Name = "Super Guerrero", Color = Color3.fromRGB(255, 138, 56) },
	{ MinPower = 150000, Name = "Guerrero Dorado", Color = Color3.fromRGB(255, 216, 48) },
	{ MinPower = 1200000, Name = "Leyenda Primal", Color = Color3.fromRGB(255, 78, 102) },
	{ MinPower = 10000000, Name = "Semidios", Color = Color3.fromRGB(255, 92, 168) },
	{ MinPower = 85000000, Name = "Guerrero Divino", Color = Color3.fromRGB(64, 196, 255) },
	{ MinPower = 650000000, Name = "Campeon Cosmico", Color = Color3.fromRGB(168, 118, 255) },
	{ MinPower = 5000000000, Name = "Destructor", Color = Color3.fromRGB(192, 68, 255) },
	{ MinPower = 40000000000, Name = "Maestro Instinto", Color = Color3.fromRGB(218, 244, 255) },
	{ MinPower = 250000000000, Name = "Deidad Suprema", Color = Color3.fromRGB(165, 248, 255) },
	{ MinPower = 900000000000, Name = "Entidad Absoluta", Color = Color3.fromRGB(255, 232, 118) },
} :: { Types.RankDef }

return ProgressionData
