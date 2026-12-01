--!strict
-- ServerScriptService/Services/Destruction/VoxelMerge.luau
-- Compresor Greedy 3D (ejes X -> Z -> Y) en espacio local del chunk:
-- fusiona bloques vecinos identicos reduciendo 40%-65% la cantidad de Parts sin perder detalle 2x2x2.

local VoxelMerge = {}

export type BoxLike = {
	CF: CFrame,
	Size: Vector3,
	Color: Color3,
	Mat: Enum.Material,
	Scorched: boolean,
}

type LocalBox = {
	lx: number,
	ly: number,
	lz: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	mat: Enum.Material,
	scorched: boolean,
	styleKey: string,
}

local MAX_MERGED_SPAN = 32.05
local EPS = 0.03

local function makeStyleKey(col: Color3, mat: Enum.Material, scorched: boolean): string
	return string.format(
		"%d_%d_%d_%d_%d",
		math.floor(col.R * 255 + 0.5),
		math.floor(col.G * 255 + 0.5),
		math.floor(col.B * 255 + 0.5),
		mat.Value,
		if scorched then 1 else 0
	)
end

local function quant(v: number): number
	return math.floor(v * 20 + 0.5)
end

local function mergeAlongAxis(items: { LocalBox }, axis: "X" | "Z" | "Y"): { LocalBox }
	if #items <= 1 then
		return items
	end

	table.sort(items, function(a, b)
		if a.styleKey ~= b.styleKey then
			return a.styleKey < b.styleKey
		end
		if axis == "X" then
			local ay, by = quant(a.ly), quant(b.ly)
			if ay ~= by then return ay < by end
			local az, bz = quant(a.lz), quant(b.lz)
			if az ~= bz then return az < bz end
			local asy, bsy = quant(a.sy), quant(b.sy)
			if asy ~= bsy then return asy < bsy end
			local asz, bsz = quant(a.sz), quant(b.sz)
			if asz ~= bsz then return asz < bsz end
			return a.lx < b.lx
		elseif axis == "Z" then
			local ax, bx = quant(a.lx), quant(b.lx)
			if ax ~= bx then return ax < bx end
			local ay, by = quant(a.ly), quant(b.ly)
			if ay ~= by then return ay < by end
			local asx, bsx = quant(a.sx), quant(b.sx)
			if asx ~= bsx then return asx < bsx end
			local asy, bsy = quant(a.sy), quant(b.sy)
			if asy ~= bsy then return asy < bsy end
			return a.lz < b.lz
		else
			local ax, bx = quant(a.lx), quant(b.lx)
			if ax ~= bx then return ax < bx end
			local az, bz = quant(a.lz), quant(b.lz)
			if az ~= bz then return az < bz end
			local asx, bsx = quant(a.sx), quant(b.sx)
			if asx ~= bsx then return asx < bsx end
			local asz, bsz = quant(a.sz), quant(b.sz)
			if asz ~= bsz then return asz < bsz end
			return a.ly < b.ly
		end
	end)

	local merged: { LocalBox } = { items[1] }
	for i = 2, #items do
		local cur = items[i]
		local prev = merged[#merged]
		local canMerge = false

		if prev.styleKey == cur.styleKey then
			if axis == "X" then
				canMerge = math.abs(prev.ly - cur.ly) < EPS
					and math.abs(prev.lz - cur.lz) < EPS
					and math.abs(prev.sy - cur.sy) < EPS
					and math.abs(prev.sz - cur.sz) < EPS
					and math.abs((prev.lx + prev.sx * 0.5) - (cur.lx - cur.sx * 0.5)) < EPS
					and (prev.sx + cur.sx) <= MAX_MERGED_SPAN
				if canMerge then
					local minX = prev.lx - prev.sx * 0.5
					prev.sx += cur.sx
					prev.lx = minX + prev.sx * 0.5
				end
			elseif axis == "Z" then
				canMerge = math.abs(prev.lx - cur.lx) < EPS
					and math.abs(prev.ly - cur.ly) < EPS
					and math.abs(prev.sx - cur.sx) < EPS
					and math.abs(prev.sy - cur.sy) < EPS
					and math.abs((prev.lz + prev.sz * 0.5) - (cur.lz - cur.sz * 0.5)) < EPS
					and (prev.sz + cur.sz) <= MAX_MERGED_SPAN
				if canMerge then
					local minZ = prev.lz - prev.sz * 0.5
					prev.sz += cur.sz
					prev.lz = minZ + prev.sz * 0.5
				end
			else
				canMerge = math.abs(prev.lx - cur.lx) < EPS
					and math.abs(prev.lz - cur.lz) < EPS
					and math.abs(prev.sx - cur.sx) < EPS
					and math.abs(prev.sz - cur.sz) < EPS
					and math.abs((prev.ly + prev.sy * 0.5) - (cur.ly - cur.sy * 0.5)) < EPS
					and (prev.sy + cur.sy) <= MAX_MERGED_SPAN
				if canMerge then
					local minY = prev.ly - prev.sy * 0.5
					prev.sy += cur.sy
					prev.ly = minY + prev.sy * 0.5
				end
			end
		end

		if not canMerge then
			table.insert(merged, cur)
		end
	end

	return merged
end

function VoxelMerge.Compress(rootCF: CFrame, boxes: { BoxLike }): { BoxLike }
	if #boxes <= 2 then
		return boxes
	end

	local locals: { LocalBox } = table.create(#boxes)
	for i, b in ipairs(boxes) do
		local lp = rootCF:PointToObjectSpace(b.CF.Position)
		locals[i] = {
			lx = lp.X,
			ly = lp.Y,
			lz = lp.Z,
			sx = b.Size.X,
			sy = b.Size.Y,
			sz = b.Size.Z,
			color = b.Color,
			mat = b.Mat,
			scorched = b.Scorched,
			styleKey = makeStyleKey(b.Color, b.Mat, b.Scorched),
		}
	end

	locals = mergeAlongAxis(locals, "X")
	locals = mergeAlongAxis(locals, "Z")
	locals = mergeAlongAxis(locals, "Y")

	local result: { BoxLike } = table.create(#locals)
	for i, lb in ipairs(locals) do
		result[i] = {
			CF = rootCF * CFrame.new(lb.lx, lb.ly, lb.lz),
			Size = Vector3.new(lb.sx, lb.sy, lb.sz),
			Color = lb.color,
			Mat = lb.mat,
			Scorched = lb.scorched,
		}
	end
	return result
end

return VoxelMerge
