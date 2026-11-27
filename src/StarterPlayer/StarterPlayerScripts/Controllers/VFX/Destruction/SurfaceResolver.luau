--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/Destruction/SurfaceResolver.luau
-- Resuelve la superficie valida para crateres: suelo horizontal o pared SOLO de Montanas reales.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GameConfig"))

local SurfaceResolver = {}

local function getMountainsFolder(): Instance?
	local arena = workspace:FindFirstChild(GameConfig.Arena.FolderName)
	local dest = arena and arena:FindFirstChild(GameConfig.Arena.DestructiblesFolderName)
	return dest and dest:FindFirstChild(GameConfig.Arena.MountainsFolderName)
end

local function buildGroundExcludeList(): { Instance }
	local exclude: { Instance } = {}
	local vfxFolder = workspace:FindFirstChild(GameConfig.Arena.VfxFolderName)
	if vfxFolder then
		table.insert(exclude, vfxFolder)
	end
	local arena = workspace:FindFirstChild(GameConfig.Arena.FolderName)
	if arena then
		local dummies = arena:FindFirstChild(GameConfig.Arena.DummiesFolderName)
		if dummies then
			table.insert(exclude, dummies)
		end
		local destructibles = arena:FindFirstChild(GameConfig.Arena.DestructiblesFolderName)
		if destructibles then
			table.insert(exclude, destructibles)
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	return exclude
end

function SurfaceResolver.Resolve(
	position: Vector3,
	normalHint: Vector3?,
	allowWallCrater: boolean
): (Vector3?, Vector3?, Color3?, Enum.Material?)
	if allowWallCrater and normalHint and normalHint.Magnitude > 0.1 and math.abs(normalHint.Unit.Y) < 0.78 then
		local mountainsFolder = getMountainsFolder()
		if mountainsFolder then
			local n = normalHint.Unit
			local wallParams = RaycastParams.new()
			wallParams.FilterType = Enum.RaycastFilterType.Include
			wallParams.FilterDescendantsInstances = { mountainsFolder }
			local hit = workspace:Raycast(position + n * 2.0, -n * 6.0, wallParams)
			if hit and hit.Instance and hit.Instance:IsA("BasePart") then
				return hit.Position, hit.Normal.Unit, hit.Instance.Color, hit.Instance.Material
			end
		end
		return nil, nil, nil, nil
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = buildGroundExcludeList()
	local hit = workspace:Raycast(position + Vector3.new(0, 12, 0), Vector3.new(0, -30, 0), params)
	if hit and hit.Instance and hit.Instance:IsA("BasePart") and hit.Normal.Y >= 0.72 then
		return hit.Position, hit.Normal.Unit, hit.Instance.Color, hit.Instance.Material
	end
	return nil, nil, nil, nil
end

return SurfaceResolver
