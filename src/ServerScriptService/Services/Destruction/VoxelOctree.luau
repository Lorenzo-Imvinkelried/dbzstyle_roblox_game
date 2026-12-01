--!strict
-- ServerScriptService/Services/Destruction/VoxelOctree.luau
-- Motor puro de subdivision Octree en memoria (sin crear Parts intermedios):
-- talla esferas y capsulas (tuneles de Kamehameha) hasta cubos 4x4x4 con estratos geologicos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local VoxelMerge = require(script.Parent:WaitForChild("VoxelMerge"))

local VoxelOctree = {}

export type VoxelBox = {
	CF: CFrame,
	Size: Vector3,
	Color: Color3,
	Mat: Enum.Material,
	Scorched: boolean,
}

export type CarvePrimitive = {
	Kind: "Sphere" | "Capsule",
	Center: Vector3,
	SegB: Vector3?,
	Radius: number,
}

local SCORCH_TARGET = Color3.fromRGB(36, 34, 32)

local function distSqPointToAABB(pt: Vector3, half: Vector3): number
	local dx = math.max(math.abs(pt.X) - half.X, 0)
	local dy = math.max(math.abs(pt.Y) - half.Y, 0)
	local dz = math.max(math.abs(pt.Z) - half.Z, 0)
	return dx * dx + dy * dy + dz * dz
end

local function farthestDistSqPointToAABB(pt: Vector3, half: Vector3): number
	local dx = math.abs(pt.X) + half.X
	local dy = math.abs(pt.Y) + half.Y
	local dz = math.abs(pt.Z) + half.Z
	return dx * dx + dy * dy + dz * dz
end

local function closestPointOnSegment(pt: Vector3, a: Vector3, b: Vector3): Vector3
	local ab = b - a
	local lenSq = ab:Dot(ab)
	if lenSq < 0.0001 then
		return a
	end
	local t = math.clamp((pt - a):Dot(ab) / lenSq, 0, 1)
	return a + ab * t
end

-- Clasifica una caja frente a la primitiva en espacio local: "Outside" | "Inside" | "Partial"
local function classifyBox(cf: CFrame, size: Vector3, prim: CarvePrimitive): ("Outside" | "Inside" | "Partial", number)
	local half = size * 0.5
	local r = prim.Radius
	local rSq = r * r

	if prim.Kind == "Sphere" then
		local lp = cf:PointToObjectSpace(prim.Center)
		local dSq = distSqPointToAABB(lp, half)
		if dSq > rSq then
			return "Outside", dSq
		end
		if farthestDistSqPointToAABB(lp, half) <= rSq then
			return "Inside", 0
		end
		return "Partial", dSq
	end

	-- Capsula (segmento Center -> SegB) en espacio local de la caja
	local a = cf:PointToObjectSpace(prim.Center)
	local b = cf:PointToObjectSpace(prim.SegB or prim.Center)
	local ab = b - a
	local len = ab.Magnitude
	if len < 0.05 then
		local dSq = distSqPointToAABB(a, half)
		if dSq > rSq then
			return "Outside", dSq
		end
		if farthestDistSqPointToAABB(a, half) <= rSq then
			return "Inside", 0
		end
		return "Partial", dSq
	end

	-- Muestreo rapido exacto sobre el segmento respecto al centro y al punto mas cercano al AABB
	local closestToCenter = closestPointOnSegment(Vector3.zero, a, b)
	local clampedInBox = Vector3.new(
		math.clamp(closestToCenter.X, -half.X, half.X),
		math.clamp(closestToCenter.Y, -half.Y, half.Y),
		math.clamp(closestToCenter.Z, -half.Z, half.Z)
	)
	local refined = closestPointOnSegment(clampedInBox, a, b)
	local dSq = distSqPointToAABB(refined, half)

	-- Checa tambien extremos del segmento por seguridad en cajas alargadas
	local dA = distSqPointToAABB(a, half)
	local dB = distSqPointToAABB(b, half)
	if dA < dSq then
		dSq = dA
	end
	if dB < dSq then
		dSq = dB
	end
	if dSq > rSq then
		return "Outside", dSq
	end
	if farthestDistSqPointToAABB(closestToCenter, half) <= rSq then
		return "Inside", 0
	end
	return "Partial", dSq
end

local function isProtectedDojoBox(cf: CFrame, size: Vector3): boolean
	local cfg = GameConfig.Voxel
	local p = cf.Position
	local h = size * 0.5
	local mn = cfg.DojoProtectMin
	local mx = cfg.DojoProtectMax
	return (p.X + h.X) > mn.X and (p.X - h.X) < mx.X
		and (p.Z + h.Z) > mn.Z and (p.Z - h.Z) < mx.Z
		and (p.Y + h.Y) > mn.Y and (p.Y - h.Y) < mx.Y
end

-- Asigna color y material geologico realista segun profundidad Y (Pasto 2u -> Tierra -> Piedra)
function VoxelOctree.ResolveGroundStyle(worldPos: Vector3, sizeY: number): (Color3, Enum.Material)
	local cfg = GameConfig.Voxel
	local topY = worldPos.Y + sizeY * 0.5
	if topY >= -0.5 then
		local dx = worldPos.X - cfg.LakeCenter.X
		local dz = worldPos.Z - cfg.LakeCenter.Z
		if (dx * dx + dz * dz) <= (cfg.LakeRadius * cfg.LakeRadius) then
			return cfg.SandColor, Enum.Material.Concrete
		end
		return cfg.GrassColor, Enum.Material.Grass
	elseif topY >= -7.5 then
		return cfg.DirtColor, Enum.Material.Slate
	end
	return cfg.StoneColor, Enum.Material.Slate
end

local function pushDebrisSample(
	debrisOut: { Types.VoxelDebrisItem },
	maxDebris: number,
	pos: Vector3,
	color: Color3,
	size: Vector3
)
	if #debrisOut >= maxDebris then
		return
	end
	local cubeSize = math.clamp(math.min(size.X, size.Y, size.Z), 0.85, 2.4)
	table.insert(debrisOut, {
		Pos = pos,
		Color = color,
		Size = cubeSize,
	})
end

function VoxelOctree.CarveBox(
	rootBox: VoxelBox,
	prim: CarvePrimitive,
	isGround: boolean,
	minVoxel: number,
	debrisOut: { Types.VoxelDebrisItem },
	maxDebris: number,
	remainingPartBudget: number
): ({ VoxelBox }, boolean, number, number)
	local initialState = classifyBox(rootBox.CF, rootBox.Size, prim)
	if initialState == "Outside" then
		return { rootBox }, false, 0, 0
	end

	local survivors: { VoxelBox } = {}
	local carvedCount = 0
	local carvedVol = 0
	local scorchBlend = GameConfig.Voxel.ScorchRimBlend
	local changed = false
	local budgetLeft = remainingPartBudget

	local function recurse(cf: CFrame, size: Vector3, baseColor: Color3, baseMat: Enum.Material, scorched: boolean)
		local state = classifyBox(cf, size, prim)
		if state == "Outside" then
			table.insert(survivors, {
				CF = cf,
				Size = size,
				Color = baseColor,
				Mat = baseMat,
				Scorched = scorched,
			})
			return
		end

		if isGround and isProtectedDojoBox(cf, size) then
			-- Si es una caja grande que apenas toca el Dojo, sigue subdividiendo; si es hoja en el Dojo, protegela
			local canSplitProtected = (size.X > minVoxel or size.Y > minVoxel or size.Z > minVoxel) and budgetLeft > 8
			if not canSplitProtected then
				table.insert(survivors, {
					CF = cf,
					Size = size,
					Color = baseColor,
					Mat = baseMat,
					Scorched = scorched,
				})
				return
			end
		end

		if state == "Inside" and not (isGround and isProtectedDojoBox(cf, size)) then
			changed = true
			carvedCount += 1
			carvedVol += size.X * size.Y * size.Z
			pushDebrisSample(debrisOut, maxDebris, cf.Position, baseColor, size)
			return
		end

		local maxAxis = math.max(size.X, size.Y, size.Z)
		local canSplitX = size.X > minVoxel * 1.05 and size.X >= maxAxis * 0.62
		local canSplitY = size.Y > minVoxel * 1.05 and size.Y >= maxAxis * 0.62
		local canSplitZ = size.Z > minVoxel * 1.05 and size.Z >= maxAxis * 0.62

		if not (canSplitX or canSplitY or canSplitZ) or budgetLeft <= 8 then
			-- Hoja final (4x4x4): elimina si el centro cae dentro del radio, sino conserva con borde chamuscado
			local centerDistSq: number
			if prim.Kind == "Sphere" then
				centerDistSq = (cf.Position - prim.Center).Magnitude ^ 2
			else
				local cp = closestPointOnSegment(cf.Position, prim.Center, prim.SegB or prim.Center)
				centerDistSq = (cf.Position - cp).Magnitude ^ 2
			end

			local allowDelete = not (isGround and isProtectedDojoBox(cf, size))
			if allowDelete and centerDistSq <= (prim.Radius * 1.04) ^ 2 then
				changed = true
				carvedCount += 1
				carvedVol += size.X * size.Y * size.Z
				pushDebrisSample(debrisOut, maxDebris, cf.Position, baseColor, size)
			else
				local rimColor = if not scorched then baseColor:Lerp(SCORCH_TARGET, scorchBlend) else baseColor
				if not scorched then
					changed = true
				end
				table.insert(survivors, {
					CF = cf,
					Size = size,
					Color = rimColor,
					Mat = baseMat,
					Scorched = true,
				})
			end
			return
		end

		changed = true
		local sx = if canSplitX then 2 else 1
		local sy = if canSplitY then 2 else 1
		local sz = if canSplitZ then 2 else 1
		budgetLeft -= (sx * sy * sz)

		local childSize = Vector3.new(size.X / sx, size.Y / sy, size.Z / sz)
		local offX = if sx == 2 then childSize.X * 0.5 else 0
		local offY = if sy == 2 then childSize.Y * 0.5 else 0
		local offZ = if sz == 2 then childSize.Z * 0.5 else 0

		for ix = 0, sx - 1 do
			local lx = if sx == 2 then (if ix == 0 then -offX else offX) else 0
			for iy = 0, sy - 1 do
				local ly = if sy == 2 then (if iy == 0 then -offY else offY) else 0
				for iz = 0, sz - 1 do
					local lz = if sz == 2 then (if iz == 0 then -offZ else offZ) else 0
					local childCF = cf * CFrame.new(lx, ly, lz)
					local cCol, cMat = baseColor, baseMat
					if isGround then
						cCol, cMat = VoxelOctree.ResolveGroundStyle(childCF.Position, childSize.Y)
					end
					recurse(childCF, childSize, cCol, cMat, false)
				end
			end
		end
	end

	recurse(rootBox.CF, rootBox.Size, rootBox.Color, rootBox.Mat, rootBox.Scorched)
	if changed and #survivors > 2 then
		survivors = VoxelMerge.Compress(rootBox.CF, survivors)
	end
	return survivors, changed, carvedCount, carvedVol
end

return VoxelOctree
