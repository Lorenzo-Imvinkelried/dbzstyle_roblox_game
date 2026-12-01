--!strict
-- ServerScriptService/Services/Destruction/VoxelWorld.luau
-- Gestor en vivo del mundo Lazy Voxel: talla esferas y capsulas (tuneles de Kamehameha),
-- aplica presupuesto global FIFO de sub-bloques y fusiona/regenera chunks con evacuacion segura.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local VoxelOctree = require(script.Parent:WaitForChild("VoxelOctree"))
local VoxelWorldBuilder = require(script.Parent:WaitForChild("VoxelWorldBuilder"))

local VoxelWorld = {}

type VoxelChunk = VoxelWorldBuilder.VoxelChunk

local _groundGrid: { [string]: VoxelChunk } = {}
local _mountainChunks: { VoxelChunk } = {}
local _mountainModels: { [Model]: boolean } = {}
local _modifiedChunks: { [VoxelChunk]: boolean } = {}
local _activeSubFolder: Folder? = nil
local _totalActiveSubParts = 0

local function restoreChunk(chunk: VoxelChunk)
	if not chunk.Subdivided then
		return
	end
	VoxelWorldBuilder.EvacuateChunkArea(chunk)
	for _, sub in ipairs(chunk.ActiveParts) do
		if sub.Parent then
			sub:Destroy()
		end
	end
	_totalActiveSubParts = math.max(0, _totalActiveSubParts - #chunk.ActiveParts)
	table.clear(chunk.ActiveParts)

	if chunk.RootPart.Parent then
		chunk.RootPart.Transparency = 0
		chunk.RootPart.CanCollide = true
		chunk.RootPart.CanQuery = true
	end
	chunk.Subdivided = false
	chunk.CarvedVol = 0
	chunk.RegenAt = 0
	_modifiedChunks[chunk] = nil

	task.defer(function()
		if not chunk.Subdivided and chunk.RootPart.Parent then
			VoxelWorldBuilder.EvacuateChunkArea(chunk)
		end
	end)
end

local function enforcePartBudget()
	local maxBudget = GameConfig.Voxel.MaxActiveSubParts
	if _totalActiveSubParts <= maxBudget then
		return
	end
	local list: { VoxelChunk } = {}
	for ch in pairs(_modifiedChunks) do
		table.insert(list, ch)
	end
	table.sort(list, function(a, b)
		return a.LastDamagedAt < b.LastDamagedAt
	end)
	for _, ch in ipairs(list) do
		if _totalActiveSubParts <= math.floor(maxBudget * 0.78) then
			break
		end
		restoreChunk(ch)
	end
end

local function carveChunk(
	chunk: VoxelChunk,
	prim: VoxelOctree.CarvePrimitive,
	debrisOut: { Types.VoxelDebrisItem },
	budgetPerBlast: number
): (number, number)
	if not _activeSubFolder or not chunk.RootPart.Parent then
		return 0, 0
	end
	local cfg = GameConfig.Voxel
	local isGround = (chunk.Kind == "Ground")
	-- LOD adaptativo: micro-bloques 2x2x2 para roturas pequenas/medias, 4x4x4 en megablasts endgame
	local minVoxel = if prim.Radius <= cfg.FineMaxRadius then cfg.FineVoxelSize else cfg.CoarseVoxelSize
	local sourceParts: { BasePart } = if chunk.Subdivided then chunk.ActiveParts else { chunk.RootPart }

	local nextParts: { BasePart } = {}
	local anyChanged = false
	local totalCarved = 0
	local partsUsed = 0

	for _, part in ipairs(sourceParts) do
		if part.Parent then
			local box: VoxelOctree.VoxelBox = {
				CF = part.CFrame,
				Size = part.Size,
				Color = part.Color,
				Mat = part.Material,
				Scorched = part:GetAttribute("VoxelScorched") == true,
			}
			local survivors, changed, carved, cVol = VoxelOctree.CarveBox(
				box,
				prim,
				isGround,
				minVoxel,
				debrisOut,
				cfg.MaxDebrisCubesPerBlast,
				math.max(12, budgetPerBlast - partsUsed)
			)

			if not changed then
				table.insert(nextParts, part)
			else
				anyChanged = true
				totalCarved += carved
				chunk.CarvedVol += cVol
				if part == chunk.RootPart then
					part.Transparency = 1
					part.CanCollide = false
					part.CanQuery = false
				else
					_totalActiveSubParts = math.max(0, _totalActiveSubParts - 1)
					part:Destroy()
				end
				for _, surv in ipairs(survivors) do
					local newPart = VoxelWorldBuilder.MakeVoxelPart(surv, chunk.Kind, _activeSubFolder)
					table.insert(nextParts, newPart)
					_totalActiveSubParts += 1
					partsUsed += 1
				end
			end
		end
	end

	if anyChanged then
		chunk.Subdivided = true
		chunk.ActiveParts = nextParts
		local now = os.clock()
		chunk.LastDamagedAt = now
		chunk.RegenAt = now + (if isGround then cfg.ChunkRegenTime else cfg.MountainRegenTime)
		_modifiedChunks[chunk] = true
	end

	return totalCarved, partsUsed
end

local function collectCandidateChunks(
	minBounds: Vector3,
	maxBounds: Vector3,
	allowGround: boolean,
	allowMountain: boolean
): { VoxelChunk }
	local cfg = GameConfig.Voxel
	local tile = cfg.TileSizeXZ
	local candidates: { VoxelChunk } = {}

	if allowGround and minBounds.Y <= 4 and maxBounds.Y >= -(cfg.GroundDepth + 2) then
		local gxMin = math.floor(minBounds.X / tile)
		local gxMax = math.floor(maxBounds.X / tile)
		local gzMin = math.floor(minBounds.Z / tile)
		local gzMax = math.floor(maxBounds.Z / tile)
		for gx = gxMin, gxMax do
			for gz = gzMin, gzMax do
				local ch = _groundGrid[VoxelWorldBuilder.GridKey(gx, gz)]
				if ch then
					table.insert(candidates, ch)
				end
			end
		end
	end

	if allowMountain then
		local center = (minBounds + maxBounds) * 0.5
		local halfRad = (maxBounds - minBounds).Magnitude * 0.5
		for _, mChunk in ipairs(_mountainChunks) do
			if (mChunk.OrigCF.Position - center).Magnitude <= (mChunk.BoundRadius + halfRad) then
				table.insert(candidates, mChunk)
			end
		end
	end

	return candidates
end

local function runCarve(
	prim: VoxelOctree.CarvePrimitive,
	minB: Vector3,
	maxB: Vector3,
	allowGround: boolean,
	allowMountain: boolean
): ({ Types.VoxelDebrisItem }, number)
	if not allowGround and not allowMountain then
		return {}, 0
	end
	local candidates = collectCandidateChunks(minB, maxB, allowGround, allowMountain)
	local debrisOut: { Types.VoxelDebrisItem } = {}
	local totalCarved = 0
	local partsUsed = 0
	local maxBlastParts = GameConfig.Voxel.MaxCarvedPartsPerBlast

	for _, ch in ipairs(candidates) do
		if partsUsed >= maxBlastParts then
			break
		end
		local carved, used = carveChunk(ch, prim, debrisOut, maxBlastParts - partsUsed)
		totalCarved += carved
		partsUsed += used
	end

	if totalCarved > 0 then
		enforcePartBudget()
	end
	return debrisOut, totalCarved
end

function VoxelWorld.CarveSphere(
	center: Vector3,
	radius: number,
	allowGround: boolean?,
	allowMountain: boolean?
): ({ Types.VoxelDebrisItem }, number)
	local r = math.clamp(radius, 1.8, 22)
	local pad = Vector3.new(r + 2, r + 2, r + 2)
	return runCarve({
		Kind = "Sphere",
		Center = center,
		Radius = r,
	}, center - pad, center + pad, allowGround ~= false, allowMountain ~= false)
end

function VoxelWorld.CarveCapsule(
	segA: Vector3,
	segB: Vector3,
	radius: number,
	allowGround: boolean?,
	allowMountain: boolean?
): ({ Types.VoxelDebrisItem }, number)
	local r = math.clamp(radius, 2.0, 14)
	local pad = r + 2
	local minB = Vector3.new(math.min(segA.X, segB.X) - pad, math.min(segA.Y, segB.Y) - pad, math.min(segA.Z, segB.Z) - pad)
	local maxB = Vector3.new(math.max(segA.X, segB.X) + pad, math.max(segA.Y, segB.Y) + pad, math.max(segA.Z, segB.Z) + pad)
	return runCarve({
		Kind = "Capsule",
		Center = segA,
		SegB = segB,
		Radius = r,
	}, minB, maxB, allowGround ~= false, allowMountain ~= false)
end

function VoxelWorld.IsMountainInstance(inst: Instance?): boolean
	if not inst then
		return false
	end
	if inst:GetAttribute("VoxelKind") == "Mountain" then
		return true
	end
	local model = inst:FindFirstAncestorOfClass("Model")
	return model ~= nil and _mountainModels[model] == true
end

function VoxelWorld.Init(janitor: Janitor.JanitorObject)
	table.clear(_modifiedChunks)
	_totalActiveSubParts = 0
	_groundGrid, _mountainChunks, _mountainModels, _activeSubFolder = VoxelWorldBuilder.BuildWorld()

	janitor:Add(task.spawn(function()
		while true do
			task.wait(1.0)
			local now = os.clock()
			local toRestore: { VoxelChunk } = {}
			for ch in pairs(_modifiedChunks) do
				if ch.RegenAt > 0 and now >= ch.RegenAt then
					table.insert(toRestore, ch)
				end
			end
			for _, ch in ipairs(toRestore) do
				restoreChunk(ch)
			end
		end
	end))
end

return VoxelWorld
