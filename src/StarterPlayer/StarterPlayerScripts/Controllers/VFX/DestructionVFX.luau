--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/DestructionVFX.luau
-- Fachada / enrutador de destruccion visual: cubos fisicos voxel, arboles reactivos y rocas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local DestFolder = script.Parent:WaitForChild("Destruction")
local DebrisPool = require(DestFolder:WaitForChild("DebrisPool"))
local TreeVFX = require(DestFolder:WaitForChild("TreeVFX"))
local RockMountainVFX = require(DestFolder:WaitForChild("RockMountainVFX"))
local VoxelDebrisVFX = require(DestFolder:WaitForChild("VoxelDebrisVFX"))

local DestructionVFX = {}

function DestructionVFX.HandleEvent(payload: Types.WorldDestructionPayload)
	if typeof(payload) ~= "table" then
		return
	end

	if payload.Kind == "BlastBatch" then
		local pos = payload.Position
		local origin = payload.Origin or pos
		local power = payload.Power or 1.4
		local col = payload.Color or GameConfig.Colors.KiCyan

		if origin and payload.BrokenTrees then
			for _, tree in ipairs(payload.BrokenTrees) do
				TreeVFX.SpawnBreak(tree, origin, power)
			end
		end
		if origin and payload.ShatteredBoulders then
			for _, boulder in ipairs(payload.ShatteredBoulders) do
				RockMountainVFX.SpawnBoulderShatter(boulder, origin, power)
			end
		end
		if origin and payload.SwayTrees then
			for _, item in ipairs(payload.SwayTrees) do
				TreeVFX.AnimateSway(item.Model, origin, item.Intensity)
			end
		end
		if payload.CrackedMountains then
			for _, crackPos in ipairs(payload.CrackedMountains) do
				RockMountainVFX.SpawnMountainCrack(crackPos, power)
			end
		end
		if payload.CollapsedMountains then
			for _, mItem in ipairs(payload.CollapsedMountains) do
				RockMountainVFX.SpawnMountainCollapse(mItem, col, power)
			end
		end
		if origin and payload.CarvedCubes and #payload.CarvedCubes > 0 then
			VoxelDebrisVFX.SpawnCubes(payload.CarvedCubes, origin, power, col)
		end

	elseif payload.Kind == "WindBatch" then
		if payload.Origin and payload.SwayTrees then
			for _, item in ipairs(payload.SwayTrees) do
				TreeVFX.AnimateSway(item.Model, payload.Origin, item.Intensity, payload.Sustained)
			end
		end
		if payload.EjectGroundDebris and payload.Position then
			DebrisPool.PulseChargeGround(payload.Position, payload.Power or 0.8)
		end

	elseif payload.Kind == "PropRegrow" and payload.Position then
		RockMountainVFX.SpawnPropRegrow(payload.Position)
	end
end

return DestructionVFX
