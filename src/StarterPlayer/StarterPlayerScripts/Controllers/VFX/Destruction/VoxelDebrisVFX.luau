--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/Destruction/VoxelDebrisVFX.luau
-- Cubos fisicos estilo voxel que salen despedidos de cada excavacion real en suelo o montanas,
-- con pool FIFO estricto para mantener 60 FPS incluso en explosiones masivas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local VFXPrimitives = require(script.Parent.Parent:WaitForChild("VFXPrimitives"))

local VoxelDebrisVFX = {}

local MAX_ACTIVE_CUBES = 36
local _activeCubes: { Part } = {}

local function enforcePool()
	while #_activeCubes > MAX_ACTIVE_CUBES do
		local oldest = table.remove(_activeCubes, 1)
		if oldest and oldest.Parent then
			oldest:Destroy()
		end
	end
end

function VoxelDebrisVFX.SpawnCubes(cubes: { Types.VoxelDebrisItem }, origin: Vector3, power: number, accentColor: Color3)
	if #cubes == 0 then
		return
	end
	local folder = VFXPrimitives.GetFolder()
	local clampedPower = math.clamp(power, 0.8, 3.2)

	-- Destello sutil de energia dentro de la cavidad recien excavada
	local flashPos = cubes[1].Pos
	local glow = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(2.2, 2.2, 2.2), accentColor, 0.25)
	glow.CFrame = CFrame.new(flashPos)
	glow.Parent = folder
	Debris:AddItem(glow, 0.38)
	TweenService:Create(glow, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(6 + clampedPower * 4, 6 + clampedPower * 4, 6 + clampedPower * 4),
		Transparency = 1,
	}):Play()

	for _, item in ipairs(cubes) do
		local w = math.clamp(item.Size * (0.28 + math.random() * 0.24), 0.42, 1.25)
		local h = math.clamp(w * (0.22 + math.random() * 0.16), 0.12, 0.42)
		local d = math.clamp(w * (0.70 + math.random() * 0.45), 0.36, 1.28)
		local cube = Instance.new("Part")
		cube.Name = "VoxelDebrisCube"
		cube.Shape = Enum.PartType.Block
		cube.Size = Vector3.new(w, h, d)
		cube.Color = item.Color
		cube.Material = Enum.Material.Slate
		cube.TopSurface = Enum.SurfaceType.Smooth
		cube.BottomSurface = Enum.SurfaceType.Smooth
		cube.Anchored = false
		cube.CanCollide = true
		cube.CanQuery = false
		cube.CanTouch = false
		cube.CastShadow = false
		pcall(function()
			cube.CollisionGroup = "VfxDebris"
		end)
		cube.CFrame = CFrame.new(item.Pos + Vector3.new(0, 0.6, 0))
			* CFrame.Angles(math.random() * 6.28, math.random() * 6.28, math.random() * 6.28)
		cube.Parent = folder

		local outVec = item.Pos - origin
		local dir = if outVec.Magnitude > 0.2 then outVec.Unit else Vector3.new(math.random() - 0.5, 0.8, math.random() - 0.5).Unit
		local launchSpeed = (20 + math.random() * 24) * math.min(clampedPower, 2.2)
		cube.AssemblyLinearVelocity = Vector3.new(
			dir.X * launchSpeed + (math.random() - 0.5) * 14,
			math.abs(dir.Y) * launchSpeed * 0.6 + 18 + math.random() * 22,
			dir.Z * launchSpeed + (math.random() - 0.5) * 14
		)
		cube.AssemblyAngularVelocity = Vector3.new(
			(math.random() - 0.5) * 14,
			(math.random() - 0.5) * 14,
			(math.random() - 0.5) * 14
		)

		table.insert(_activeCubes, cube)
		enforcePool()

		task.delay(2.4 + math.random() * 1.1, function()
			if cube.Parent then
				cube.CanCollide = false
				TweenService:Create(cube, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Size = Vector3.new(0.15, 0.15, 0.15),
					Transparency = 1,
				}):Play()
			end
		end)
		Debris:AddItem(cube, 4.1)
	end
end

return VoxelDebrisVFX
