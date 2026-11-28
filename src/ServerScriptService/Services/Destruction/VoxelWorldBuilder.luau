--!strict
-- ServerScriptService/Services/Destruction/VoxelWorldBuilder.luau
-- Construye la grilla base Lazy Voxel (576 tiles de 64x32x64 sobre Bedrock), registra
-- las Montanas y evacua de forma segura a jugadores/enemigos cuando un bloque regenera.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local VoxelOctree = require(script.Parent:WaitForChild("VoxelOctree"))

local VoxelWorldBuilder = {}

export type VoxelChunk = {
	Kind: "Ground" | "Mountain",
	RootPart: BasePart,
	Model: Model?,
	OrigCF: CFrame,
	OrigSize: Vector3,
	OrigColor: Color3,
	OrigMat: Enum.Material,
	BoundRadius: number,
	Subdivided: boolean,
	ActiveParts: { BasePart },
	LastDamagedAt: number,
	RegenAt: number,
	CarvedVol: number,
	OrigVol: number,
}

function VoxelWorldBuilder.GridKey(gx: number, gz: number): string
	return tostring(gx) .. "," .. tostring(gz)
end

function VoxelWorldBuilder.MakeVoxelPart(box: VoxelOctree.VoxelBox, kind: "Ground" | "Mountain", parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = if kind == "Mountain" then "VoxelRock" else "VoxelBlock"
	p.Anchored = true
	p.CanCollide = true
	p.CanQuery = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = box.Size
	p.CFrame = box.CF
	p.Color = box.Color
	p.Material = box.Mat
	p:SetAttribute("VoxelKind", kind)
	if box.Scorched then
		p:SetAttribute("VoxelScorched", true)
	end
	p.Parent = parent
	return p
end

-- Evacua a jugadores y enemigos que esten dentro de un crater o tunel cuando el bloque se regenera
function VoxelWorldBuilder.EvacuateChunkArea(chunk: VoxelChunk)
	local half = chunk.OrigSize * 0.5
	local padXZ = 2.8
	local topWorldY = chunk.OrigCF.Position.Y + half.Y + 4.4
	if chunk.Model and chunk.Model.Parent then
		local mCF, mSize = chunk.Model:GetBoundingBox()
		topWorldY = math.max(topWorldY, mCF.Position.Y + mSize.Y * 0.5 + 4.4)
	end

	local function liftIfInside(model: Model?)
		if not model or not model.Parent then
			return
		end
		local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			return
		end
		local lp = chunk.OrigCF:PointToObjectSpace(hrp.Position)
		if
			math.abs(lp.X) <= (half.X + padXZ)
			and math.abs(lp.Z) <= (half.Z + padXZ)
			and lp.Y >= -(half.Y + 2.5)
			and lp.Y <= (half.Y + 2.2)
		then
			local pos = hrp.Position
			hrp.CFrame = CFrame.new(pos.X, math.max(pos.Y + 2, topWorldY), pos.Z) * hrp.CFrame.Rotation
			hrp.AssemblyLinearVelocity = Vector3.new(0, 10, 0)
		end
	end

	for _, player in ipairs(Players:GetPlayers()) do
		liftIfInside(player.Character)
	end
	local arena = workspace:FindFirstChild(GameConfig.Arena.FolderName)
	local enemiesFolder = arena and arena:FindFirstChild(GameConfig.Arena.EnemiesFolderName)
	if enemiesFolder then
		for _, child in ipairs(enemiesFolder:GetChildren()) do
			if child:IsA("Model") then
				liftIfInside(child)
			end
		end
	end
end

function VoxelWorldBuilder.BuildWorld(): ({ [string]: VoxelChunk }, { VoxelChunk }, { [Model]: boolean }, Folder?)
	local groundGrid: { [string]: VoxelChunk } = {}
	local mountainChunks: { VoxelChunk } = {}
	local mountainModels: { [Model]: boolean } = {}

	local arena = workspace:FindFirstChild(GameConfig.Arena.FolderName)
	if not arena then
		return groundGrid, mountainChunks, mountainModels, nil
	end

	local placeholder = arena:FindFirstChild("StudioGroundPlaceholder")
	if placeholder then
		placeholder:Destroy()
	end

	local oldFolder = arena:FindFirstChild(GameConfig.Arena.VoxelFolderName)
	if oldFolder then
		oldFolder:Destroy()
	end

	local rootFolder = Instance.new("Folder")
	rootFolder.Name = GameConfig.Arena.VoxelFolderName
	rootFolder.Parent = arena

	local groundFolder = Instance.new("Folder")
	groundFolder.Name = "GroundChunks"
	groundFolder.Parent = rootFolder

	local subFolder = Instance.new("Folder")
	subFolder.Name = "ActiveSubVoxels"
	subFolder.Parent = rootFolder

	-- 1) Genera los 576 tiles base del suelo jugable (64x32x64, tope en Y=0 sobre Bedrock Y=-32)
	local cfg = GameConfig.Voxel
	local tile = cfg.TileSizeXZ
	local depth = cfg.GroundDepth
	local halfExt = cfg.PlayableHalfExtent
	local minIdx = math.floor(-halfExt / tile)
	local maxIdx = math.floor(halfExt / tile) - 1

	for gx = minIdx, maxIdx do
		for gz = minIdx, maxIdx do
			local cx = (gx + 0.5) * tile
			local cz = (gz + 0.5) * tile
			local cf = CFrame.new(cx, -depth * 0.5, cz)
			local size = Vector3.new(tile, depth, tile)
			local col, mat = VoxelOctree.ResolveGroundStyle(cf.Position, size.Y)
			local key = VoxelWorldBuilder.GridKey(gx, gz)

			local p = Instance.new("Part")
			p.Name = "Ground_" .. key
			p.Anchored = true
			p.CanCollide = true
			p.CanQuery = true
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.Size = size
			p.CFrame = cf
			p.Color = col
			p.Material = mat
			p:SetAttribute("VoxelKind", "Ground")
			p.Parent = groundFolder

			groundGrid[key] = {
				Kind = "Ground",
				RootPart = p,
				Model = nil,
				OrigCF = cf,
				OrigSize = size,
				OrigColor = col,
				OrigMat = mat,
				BoundRadius = size.Magnitude * 0.5,
				Subdivided = false,
				ActiveParts = {},
				LastDamagedAt = 0,
				RegenAt = 0,
				CarvedVol = 0,
				OrigVol = size.X * size.Y * size.Z,
			}
		end
	end

	-- 2) Registra todas las partes de Montanas como bloques Lazy Voxel tallables
	local dest = arena:FindFirstChild(GameConfig.Arena.DestructiblesFolderName)
	local mountains = dest and dest:FindFirstChild(GameConfig.Arena.MountainsFolderName)
	if mountains then
		for _, model in ipairs(mountains:GetChildren()) do
			if model:IsA("Model") then
				mountainModels[model] = true
				for _, desc in ipairs(model:GetDescendants()) do
					if desc:IsA("BasePart") then
						desc:SetAttribute("VoxelKind", "Mountain")
						table.insert(mountainChunks, {
							Kind = "Mountain",
							RootPart = desc,
							Model = model,
							OrigCF = desc.CFrame,
							OrigSize = desc.Size,
							OrigColor = desc.Color,
							OrigMat = desc.Material,
							BoundRadius = desc.Size.Magnitude * 0.5,
							Subdivided = false,
							ActiveParts = {},
							LastDamagedAt = 0,
							RegenAt = 0,
							CarvedVol = 0,
							OrigVol = desc.Size.X * desc.Size.Y * desc.Size.Z,
						})
					end
				end
			end
		end
	end

	return groundGrid, mountainChunks, mountainModels, subFolder
end

return VoxelWorldBuilder
