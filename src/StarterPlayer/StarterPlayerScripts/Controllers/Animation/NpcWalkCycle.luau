--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/Animation/NpcWalkCycle.luau
-- Animacion procedural 60 FPS en cliente para enemigos NPC (caminata + respiracion idle)
-- sobre Motor6D.Transform sin trafico de red adicional.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))

local NpcWalkCycle = {}

type NpcRigCache = {
	Root: Motor6D?,
	RightShoulder: Motor6D?,
	LeftShoulder: Motor6D?,
	RightHip: Motor6D?,
	LeftHip: Motor6D?,
	Phase: number,
}

local _cache: { [Model]: NpcRigCache } = {}
local _enemiesFolder: Folder? = nil
local _lastLookup = 0

local function resolveEnemiesFolder(): Folder?
	if _enemiesFolder and _enemiesFolder.Parent then
		return _enemiesFolder
	end
	local now = os.clock()
	if now - _lastLookup < 1.0 then
		return nil
	end
	_lastLookup = now
	local arena = workspace:FindFirstChild(GameConfig.Arena.FolderName)
	local folder = if arena then arena:FindFirstChild(GameConfig.Arena.EnemiesFolderName) else nil
	if folder and folder:IsA("Folder") then
		_enemiesFolder = folder
		return folder
	end
	return nil
end

local function applyCharSpace(motor: Motor6D?, charCF: CFrame, alpha: number)
	if not motor or not motor.Parent then
		return
	end
	local c0Rot = motor.C0.Rotation
	local target = c0Rot:Inverse() * charCF * c0Rot
	motor.Transform = motor.Transform:Lerp(target, alpha)
end

local function getOrCacheNpc(model: Model): NpcRigCache
	local entry = _cache[model]
	if entry then
		return entry
	end
	local hrp = model:FindFirstChild("HumanoidRootPart")
	local torso = model:FindFirstChild("Torso")
	local newEntry: NpcRigCache = {
		Root = if hrp then hrp:FindFirstChild("RootJoint") :: Motor6D? else nil,
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		LeftShoulder = if torso then torso:FindFirstChild("Left Shoulder") :: Motor6D? else nil,
		RightHip = if torso then torso:FindFirstChild("Right Hip") :: Motor6D? else nil,
		LeftHip = if torso then torso:FindFirstChild("Left Hip") :: Motor6D? else nil,
		Phase = math.random() * math.pi * 2,
	}
	_cache[model] = newEntry
	return newEntry
end

function NpcWalkCycle.Step(dt: number, animController: any)
	local folder = resolveEnemiesFolder()
	if not folder then
		return
	end

	for model in pairs(_cache) do
		if not model.Parent then
			_cache[model] = nil
		end
	end

	local blend = math.clamp(dt * 14, 0.1, 1)
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") and not animController:IsPlaying(child) then
			local hrp = child:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = child:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 then
				local rig = getOrCacheNpc(child)
				local vel = hrp.AssemblyLinearVelocity
				local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude

				if speed > 1.2 then
					rig.Phase += dt * math.clamp(speed * 0.52, 4.5, 13.5)
					local swing = math.sin(rig.Phase)
					local legAng = math.rad(swing * 34)
					local armAng = math.rad(-swing * 28)
					local bob = math.abs(math.cos(rig.Phase)) * 0.16

					applyCharSpace(rig.Root, CFrame.new(0, bob, 0) * CFrame.Angles(math.rad(-6), 0, 0), blend)
					applyCharSpace(rig.RightHip, CFrame.Angles(legAng, 0, 0), blend)
					applyCharSpace(rig.LeftHip, CFrame.Angles(-legAng, 0, 0), blend)
					applyCharSpace(rig.RightShoulder, CFrame.Angles(armAng, 0, math.rad(8)), blend)
					applyCharSpace(rig.LeftShoulder, CFrame.Angles(-armAng, 0, math.rad(-8)), blend)
				else
					rig.Phase += dt * 2.8
					local breath = math.sin(rig.Phase)
					applyCharSpace(rig.Root, CFrame.new(0, breath * 0.05, 0), blend)
					applyCharSpace(rig.RightHip, CFrame.identity, blend)
					applyCharSpace(rig.LeftHip, CFrame.identity, blend)
					applyCharSpace(rig.RightShoulder, CFrame.Angles(math.rad(12 + breath * 3), 0, math.rad(10)), blend)
					applyCharSpace(rig.LeftShoulder, CFrame.Angles(math.rad(12 - breath * 3), 0, math.rad(-10)), blend)
				end
			end
		end
	end
end

return NpcWalkCycle
