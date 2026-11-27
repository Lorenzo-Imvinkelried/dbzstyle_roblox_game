--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/DestructionVFX.luau
-- Fachada / enrutador liviano de destruccion visual: delega en VFX/Destruction/*.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local DestFolder = script.Parent:WaitForChild("Destruction")
local CraterVFX = require(DestFolder:WaitForChild("CraterVFX"))
local TreeVFX = require(DestFolder:WaitForChild("TreeVFX"))
local RockMountainVFX = require(DestFolder:WaitForChild("RockMountainVFX"))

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

		if pos and not payload.SkipCrater then
			CraterVFX.Spawn(pos, payload.Normal, payload.AllowWallCrater == true, payload.Radius or 8, power, col)
		end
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
				local clearRad = math.max(mItem.Size.X, mItem.Size.Y, mItem.Size.Z) * 0.85
				CraterVFX.ClearNear(mItem.Position, clearRad)
				RockMountainVFX.SpawnMountainCollapse(mItem, col, power)
			end
		end

	elseif payload.Kind == "WindBatch" then
		if payload.Origin and payload.SwayTrees then
			for _, item in ipairs(payload.SwayTrees) do
				TreeVFX.AnimateSway(item.Model, payload.Origin, item.Intensity, payload.Sustained)
			end
		end
		if payload.EjectGroundDebris and payload.Position then
			CraterVFX.PulseChargeGround(payload.Position, payload.Power or 0.8, payload.Color or GameConfig.Colors.KiCyan)
		end

	elseif payload.Kind == "PropRegrow" and payload.Position then
		RockMountainVFX.SpawnPropRegrow(payload.Position)
	end
end

return DestructionVFX
