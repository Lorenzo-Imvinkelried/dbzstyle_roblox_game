--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/VFXPrimitives.luau
-- Primitivas compartidas para crear partes Neon y organizar la carpeta temporal DBZ_VFX.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GameConfig"))

local VFXPrimitives = {}

function VFXPrimitives.GetFolder(): Folder
	local name = GameConfig.Arena.VfxFolderName
	local folder = workspace:FindFirstChild(name)
	if folder and folder:IsA("Folder") then
		return folder
	end
	local created = Instance.new("Folder")
	created.Name = name
	created.Parent = workspace
	return created
end

function VFXPrimitives.MakeNeonPart(shape: Enum.PartType, size: Vector3, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Transparency = transparency
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = VFXPrimitives.GetFolder()
	return p
end

return VFXPrimitives
