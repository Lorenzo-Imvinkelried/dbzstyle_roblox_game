--!strict
-- StarterPlayer/StarterPlayerScripts/ClientInit.client.luau
-- Unico LocalScript bootstrap del cliente: carga e inicializa todos los Controllers en orden.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Types"))
local ControllersFolder = script.Parent:WaitForChild("Controllers")

local AnimationController = require(ControllersFolder:WaitForChild("AnimationController"))
local SoundController = require(ControllersFolder:WaitForChild("SoundController"))
local VFXController = require(ControllersFolder:WaitForChild("VFXController"))
local MovementController = require(ControllersFolder:WaitForChild("MovementController"))
local UIController = require(ControllersFolder:WaitForChild("UIController"))
local InputController = require(ControllersFolder:WaitForChild("InputController"))

local registry: Types.ControllerRegistry = {
	AnimationController = AnimationController,
	SoundController = SoundController,
	VFXController = VFXController,
	MovementController = MovementController,
	UIController = UIController,
	InputController = InputController,
}

local bootOrder = {
	AnimationController,
	SoundController,
	VFXController,
	MovementController,
	UIController,
	InputController,
}

-- Fase 1: Init (prepara UI, conexiones de red y referencias cruzadas)
for _, controller in ipairs(bootOrder) do
	if controller.Init then
		controller:Init(registry)
	end
end

-- Fase 2: Start (arranca loops, listeners de input y animaciones)
for _, controller in ipairs(bootOrder) do
	if controller.Start then
		controller:Start()
	end
end
