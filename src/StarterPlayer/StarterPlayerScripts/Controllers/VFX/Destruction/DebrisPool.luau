--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/Destruction/DebrisPool.luau
-- Pool FIFO global de escombros fisicos (60 FPS constantes sin saturar el solver de fisica).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GameConfig"))
local VFXPrimitives = require(script.Parent.Parent:WaitForChild("VFXPrimitives"))

local DebrisPool = {}

local _activeDebris: { BasePart } = {}

function DebrisPool.LaunchChunk(
	pos: Vector3,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	velocity: Vector3,
	lifetime: number
)
	local chunk = Instance.new("Part")
	chunk.Name = "DebrisChunk"
	chunk.Size = size
	chunk.Color = color
	chunk.Material = material
	chunk.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
	chunk.Anchored = false
	chunk.CanCollide = true
	chunk.CanQuery = false
	chunk.CanTouch = false
	chunk.CastShadow = false
	pcall(function()
		chunk.CollisionGroup = "VfxDebris"
	end)
	chunk.Parent = VFXPrimitives.GetFolder()

	table.insert(_activeDebris, chunk)
	while #_activeDebris > GameConfig.Destruction.MaxActiveDebris do
		local oldest = table.remove(_activeDebris, 1)
		if oldest and oldest.Parent then
			oldest:Destroy()
		end
	end

	chunk.AssemblyLinearVelocity = velocity
	chunk.AssemblyAngularVelocity = Vector3.new(
		(math.random() - 0.5) * 13,
		(math.random() - 0.5) * 13,
		(math.random() - 0.5) * 13
	)

	Debris:AddItem(chunk, lifetime + 0.5)
	task.delay(math.max(lifetime - 1.1, 0.4), function()
		if chunk.Parent then
			chunk.CanCollide = false
			TweenService:Create(chunk, TweenInfo.new(1.0, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Transparency = 1,
				Size = size * 0.25,
			}):Play()
		end
	end)
end

function DebrisPool.SpawnSurfaceBurst(
	surfPos: Vector3,
	surfNormal: Vector3,
	tangentR: Vector3,
	tangentU: Vector3,
	color: Color3,
	material: Enum.Material,
	power: number,
	countOverride: number?
)
	local cfg = GameConfig.Destruction
	local chunkCount = countOverride or math.clamp(math.floor(4 + power * 2.2), 4, 10)
	for _ = 1, chunkCount do
		local ang = math.random() * math.pi * 2
		local tang = tangentR * math.cos(ang) + tangentU * math.sin(ang)
		local vel = tang * (12 + math.random() * 18 * power) + surfNormal * (16 + math.random() * 18 * power) + Vector3.new(0, 6, 0)
		local w = 0.36 + math.random() * 0.46
		local h = 0.12 + math.random() * 0.16
		local d = 0.34 + math.random() * 0.44
		local sz = Vector3.new(w, h, d)
		DebrisPool.LaunchChunk(surfPos + surfNormal * 0.6 + tang * 1.4, sz, color, material, vel, cfg.DebrisLifetime)
	end
end

-- Levanta pequenas piedritas al cargar Ki cerca del suelo (sin circulos planos ni empuje al jugador)
function DebrisPool.PulseChargeGround(position: Vector3, power: number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	local vfxFolder = workspace:FindFirstChild(GameConfig.Arena.VfxFolderName)
	if vfxFolder then
		table.insert(exclude, vfxFolder)
	end
	params.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), params)
	if not hit or not hit.Instance or not hit.Instance:IsA("BasePart") or hit.Normal.Y < 0.72 then
		return
	end
	local mat = if hit.Instance.Material == Enum.Material.Grass then Enum.Material.Slate else hit.Instance.Material
	local col = hit.Instance.Color:Lerp(Color3.fromRGB(95, 90, 82), 0.42)
	local count = math.clamp(math.floor(2 + power * 0.9), 2, 4)
	DebrisPool.SpawnSurfaceBurst(hit.Position, hit.Normal.Unit, Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), col, mat, math.clamp(power, 0.5, 1.3), count)
end

return DebrisPool
