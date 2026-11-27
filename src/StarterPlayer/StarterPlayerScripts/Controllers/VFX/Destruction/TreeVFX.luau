--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/Destruction/TreeVFX.luau
-- Arboles reactivos: viento sostenido de aura (inclinacion suave sin cortes),
-- impulso de explosiones, lluvia FIFO de hojas y rotura fisica.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local VFXPrimitives = require(script.Parent.Parent:WaitForChild("VFXPrimitives"))
local DebrisPool = require(script.Parent:WaitForChild("DebrisPool"))

local TreeVFX = {}

type SwayState = {
	RestMap: { [BasePart]: CFrame },
	PivotCF: CFrame,
	TiltAxis: Vector3,
	TargetAxis: Vector3,
	CurrentAngle: number,
	TargetAngle: number,
	Sustained: boolean,
	Elapsed: number,
	Duration: number,
	FlutterPhase: number,
	LastLeafTime: number,
}

local _activeLeaves: { BasePart } = {}
local _treeRestCache: { [Model]: { [BasePart]: CFrame } } = {}
local _swayingTrees: { [Model]: SwayState } = {}
local _swayConn: RBXScriptConnection? = nil

local function spawnLeaves(center: Vector3, count: number, leafColor: Color3)
	local folder = VFXPrimitives.GetFolder()
	local maxLeaves = GameConfig.Destruction.MaxActiveLeaves
	for _ = 1, count do
		local leaf = Instance.new("Part")
		leaf.Name = "LeafVFX"
		leaf.Size = Vector3.new(0.65, 0.12, 0.45)
		leaf.Color = leafColor
		leaf.Material = Enum.Material.SmoothPlastic
		leaf.Anchored = true
		leaf.CanCollide = false
		leaf.CanQuery = false
		leaf.CanTouch = false
		leaf.CastShadow = false
		local startPos = center + Vector3.new((math.random() - 0.5) * 6, (math.random() - 0.3) * 4, (math.random() - 0.5) * 6)
		leaf.CFrame = CFrame.new(startPos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		leaf.Parent = folder

		table.insert(_activeLeaves, leaf)
		while #_activeLeaves > maxLeaves do
			local oldest = table.remove(_activeLeaves, 1)
			if oldest and oldest.Parent then
				oldest:Destroy()
			end
		end
		Debris:AddItem(leaf, 1.35)

		local drift = Vector3.new((math.random() - 0.5) * 16, -math.random(3, 6), (math.random() - 0.5) * 16)
		TweenService:Create(leaf, TweenInfo.new(1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(startPos + drift) * CFrame.Angles(math.random() * 10, math.random() * 10, math.random() * 10),
			Transparency = 1,
		}):Play()
	end
end

local function ensureSwayLoop()
	if _swayConn then
		return
	end
	_swayConn = RunService.Heartbeat:Connect(function(dt)
		local anyActive = false
		local smooth = 1 - math.exp(-dt * 9.5)

		for model, state in pairs(_swayingTrees) do
			if not model.Parent then
				_swayingTrees[model] = nil
			else
				state.Elapsed += dt
				state.FlutterPhase += dt * 11.0
				local t = math.clamp(state.Elapsed / state.Duration, 0, 1)

				if t >= 1 then
					for part, origCF in pairs(state.RestMap) do
						if part.Parent then
							part.CFrame = origCF
						end
					end
					_swayingTrees[model] = nil
				else
					anyActive = true
					-- Mezcla suave del eje de empuje si el jugador se mueve con aura encendida
					local blendedAxis = state.TiltAxis:Lerp(state.TargetAxis, smooth)
					if blendedAxis.Magnitude > 0.01 then
						state.TiltAxis = blendedAxis.Unit
					end

					local desiredAngle: number
					if state.Sustained then
						local release = math.clamp((state.Duration - state.Elapsed) / 0.38, 0, 1)
						local flutter = 0.80 + 0.20 * math.sin(state.FlutterPhase)
						desiredAngle = state.TargetAngle * flutter * release
					else
						desiredAngle = math.sin(t * math.pi * 2.5) * math.exp(-t * 2.4) * state.TargetAngle
					end

					state.CurrentAngle += (desiredAngle - state.CurrentAngle) * smooth
					local rot = CFrame.fromAxisAngle(state.TiltAxis, state.CurrentAngle)
					for part, origCF in pairs(state.RestMap) do
						if part.Parent and part.Transparency < 0.9 then
							part.CFrame = state.PivotCF * rot * state.PivotCF:ToObjectSpace(origCF)
						end
					end
				end
			end
		end

		if not anyActive and _swayConn then
			_swayConn:Disconnect()
			_swayConn = nil
		end
	end)
end

function TreeVFX.AnimateSway(treeModel: Model, blastOrigin: Vector3, intensity: number, sustained: boolean?)
	if not treeModel.Parent then
		return
	end
	local stump = treeModel:FindFirstChild("Stump") :: BasePart?
	if not stump then
		return
	end

	local restMap = _treeRestCache[treeModel]
	if not restMap then
		restMap = {}
		for _, desc in ipairs(treeModel:GetDescendants()) do
			if desc:IsA("BasePart") and desc.Name ~= "Stump" then
				restMap[desc] = desc.CFrame
			end
		end
		_treeRestCache[treeModel] = restMap
	end

	local pushDir = MathUtils.SafeFlatUnit(stump.Position - blastOrigin, Vector3.new(1, 0, 0))
	local tiltAxis = Vector3.new(0, 1, 0):Cross(pushDir)
	tiltAxis = if tiltAxis.Magnitude > 0.01 then tiltAxis.Unit else Vector3.new(0, 0, 1)

	local isSustained = sustained == true
	local maxDeg = if isSustained then math.clamp(13 * intensity, 6, 34) else math.clamp(15 * intensity, 8, 32)
	local targetAngle = math.rad(maxDeg)
	local now = os.clock()

	local existing = _swayingTrees[treeModel]
	if existing and isSustained then
		-- Renueva suavemente la inclinacion continua sin volver a 0 ni dar tirones
		existing.TargetAxis = tiltAxis
		existing.TargetAngle = math.max(existing.TargetAngle * 0.75, targetAngle)
		existing.Sustained = true
		existing.Elapsed = 0
		existing.Duration = 0.95
		if now - existing.LastLeafTime >= 0.45 then
			existing.LastLeafTime = now
			local canopy = treeModel:FindFirstChild("CanopyLower") :: BasePart?
			if canopy then
				spawnLeaves(canopy.Position, math.clamp(math.floor(1 + intensity * 1.4), 1, 3), canopy.Color)
			end
		end
		ensureSwayLoop()
		return
	end

	local canopy = treeModel:FindFirstChild("CanopyLower") :: BasePart?
	if canopy then
		local leafCount = if isSustained
			then math.clamp(math.floor(1 + intensity * 1.5), 1, 3)
			else math.clamp(math.floor(3 + intensity * 2.5), 3, 7)
		spawnLeaves(canopy.Position, leafCount, canopy.Color)
	end

	_swayingTrees[treeModel] = {
		RestMap = restMap,
		PivotCF = CFrame.new(stump.Position + Vector3.new(0, 1.0, 0)),
		TiltAxis = if existing then existing.TiltAxis else tiltAxis,
		TargetAxis = tiltAxis,
		CurrentAngle = if existing then existing.CurrentAngle else 0,
		TargetAngle = targetAngle,
		Sustained = isSustained,
		Elapsed = 0,
		Duration = if isSustained then 0.95 else 0.56,
		FlutterPhase = if existing then existing.FlutterPhase else math.random() * 6,
		LastLeafTime = now,
	}
	ensureSwayLoop()
end

function TreeVFX.SpawnBreak(treeModel: Model, blastOrigin: Vector3, power: number)
	_swayingTrees[treeModel] = nil
	local stump = treeModel:FindFirstChild("Stump") :: BasePart?
	local trunk = treeModel:FindFirstChild("Trunk") :: BasePart?
	local canopy = treeModel:FindFirstChild("CanopyLower") :: BasePart?
	local basePos = if stump then stump.Position else (if trunk then trunk.Position else blastOrigin)
	local pushDir = MathUtils.SafeFlatUnit(basePos - blastOrigin, Vector3.new(0, 0, -1))
	local leafColor = if canopy then canopy.Color else Color3.fromRGB(64, 152, 68)
	local trunkColor = if trunk then trunk.Color else Color3.fromRGB(110, 74, 46)

	local trunkVel = pushDir * (26 + power * 12) + Vector3.new(0, 22 + power * 7, 0)
	DebrisPool.LaunchChunk(basePos + Vector3.new(0, 5.5, 0), Vector3.new(1.8, 7.5, 1.8), trunkColor, Enum.Material.WoodPlanks, trunkVel, 4.8)

	for i = 1, 2 do
		local spread = Vector3.new((math.random() - 0.5) * 14, 18 + math.random() * 12, (math.random() - 0.5) * 14)
		local sz = Vector3.new(3.8 - i * 0.6, 3.2 - i * 0.5, 3.8 - i * 0.6)
		DebrisPool.LaunchChunk(basePos + Vector3.new(0, 9.5 + i, 0), sz, leafColor, Enum.Material.Grass, pushDir * (22 + power * 9) + spread, 4.2)
	end
	spawnLeaves(basePos + Vector3.new(0, 10, 0), 10, leafColor)
end

return TreeVFX
