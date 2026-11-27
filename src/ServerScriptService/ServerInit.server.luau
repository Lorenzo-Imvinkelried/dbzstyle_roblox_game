--!strict
-- ServerScriptService/ServerInit.server.luau
-- Unico Script bootstrap del servidor: carga e inicializa todos los Services en orden.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Types"))
local ServicesFolder = ServerScriptService:WaitForChild("Services")

local ArenaService = require(ServicesFolder:WaitForChild("ArenaService"))
local DestructionService = require(ServicesFolder:WaitForChild("DestructionService"))
local StatsService = require(ServicesFolder:WaitForChild("StatsService"))
local EnemyService = require(ServicesFolder:WaitForChild("EnemyService"))
local CombatService = require(ServicesFolder:WaitForChild("CombatService"))

local registry: Types.ServiceRegistry = {
	ArenaService = ArenaService,
	DestructionService = DestructionService,
	StatsService = StatsService,
	EnemyService = EnemyService,
	CombatService = CombatService,
}

local bootOrder = { ArenaService, DestructionService, StatsService, EnemyService, CombatService }

for _, service in ipairs(bootOrder) do
	if service.Init then
		service:Init(registry)
	end
end

for _, service in ipairs(bootOrder) do
	if service.Start then
		service:Start()
	end
end
