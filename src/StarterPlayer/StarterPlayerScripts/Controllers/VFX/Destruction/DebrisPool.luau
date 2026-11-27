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
		local sz = Vector3.new(0.65 + math.random() * 0.9, 0.55 + math.random() * 0.75, 0.65 + math.random() * 0.9)
		DebrisPool.LaunchChunk(surfPos + surfNormal * 0.8 + tang * 1.4, sz, color, material, vel, cfg.DebrisLifetime)
	end
end

return DebrisPool
