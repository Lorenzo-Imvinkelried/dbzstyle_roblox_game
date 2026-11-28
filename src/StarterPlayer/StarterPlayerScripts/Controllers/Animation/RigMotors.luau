--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/Animation/RigMotors.luau
-- Recoleccion robusta y validacion en vivo de Motor6D para personajes R15 (jugadores) y R6 (NPCs),
-- mas muestreo de keyframes. Evita motores obsoletos tras CharacterAppearanceLoaded.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnimationData = require(Shared:WaitForChild("Config"):WaitForChild("AnimationData"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local RigMotors = {}

function RigMotors.Collect(character: Model): ({ [string]: Motor6D }, boolean)
	local motors: { [string]: Motor6D } = {}
	local isR15 = character:FindFirstChild("UpperTorso") ~= nil

	if isR15 then
		for key, pair in pairs(AnimationData.R15JointMap) do
			local part = character:FindFirstChild(pair[1])
			if part then
				local motor = part:FindFirstChild(pair[2])
				if motor and motor:IsA("Motor6D") then
					motors[key] = motor
				end
			end
		end
		-- Respaldo por si un bundle R15 personalizado parenta algun Motor6D en otra parte
		local missingAny = false
		for key in pairs(AnimationData.R15JointMap) do
			if not motors[key] then
				missingAny = true
				break
			end
		end
		if missingAny then
			for _, desc in ipairs(character:GetDescendants()) do
				if desc:IsA("Motor6D") then
					for key, pair in pairs(AnimationData.R15JointMap) do
						if not motors[key] and desc.Name == pair[2] then
							motors[key] = desc
						end
					end
				end
			end
		end
	else
		local hrp = character:FindFirstChild("HumanoidRootPart")
		local torso = character:FindFirstChild("Torso")
		if hrp then
			local m = hrp:FindFirstChild("RootJoint")
			if m and m:IsA("Motor6D") then
				motors.Root = m
			end
		end
		if torso then
			for key, motorName in pairs(AnimationData.R6TorsoJointMap) do
				local m = torso:FindFirstChild(motorName)
				if m and m:IsA("Motor6D") then
					motors[key] = m
				end
			end
		end
	end

	return motors, isR15
end

-- Verifica que los motores criticos sigan vivos dentro del modelo (CharacterAppearanceLoaded reemplaza partes en R15)
function RigMotors.NeedsRefresh(character: Model, motors: { [string]: Motor6D }, isR15: boolean): boolean
	local curR15 = character:FindFirstChild("UpperTorso") ~= nil
	if curR15 ~= isR15 then
		return true
	end
	local rShoulder = motors.RightShoulder
	local lShoulder = motors.LeftShoulder
	local root = motors.Root
	if
		not rShoulder or not rShoulder:IsDescendantOf(character)
		or not lShoulder or not lShoulder:IsDescendantOf(character)
		or not root or not root:IsDescendantOf(character)
	then
		return true
	end
	if isR15 then
		local waist = motors.Waist
		local rElbow = motors.RightElbow
		if not waist or not waist:IsDescendantOf(character) or not rElbow or not rElbow:IsDescendantOf(character) then
			return true
		end
	end
	return false
end

function RigMotors.SampleClip(clip: Types.ClipDef, clipTime: number, totalTime: number): { [string]: CFrame }
	local kfs = clip.keyframes
	local count = #kfs
	if count == 0 then
		return {}
	end

	local prevKF = kfs[1]
	local nextKF = kfs[count]
	for i = 1, count - 1 do
		if clipTime >= kfs[i].time and clipTime <= kfs[i + 1].time then
			prevKF = kfs[i]
			nextKF = kfs[i + 1]
			break
		end
	end

	local span = math.max(nextKF.time - prevKF.time, 0.0001)
	local rawAlpha = math.clamp((clipTime - prevKF.time) / span, 0, 1)
	local alpha = MathUtils.ApplyEase(rawAlpha, nextKF.ease)

	local tuning = AnimationData.Tuning
	local result: { [string]: CFrame } = {}
	local visited: { [string]: boolean } = {}

	local function evalJoint(name: string)
		if visited[name] then
			return
		end
		visited[name] = true
		local pA = prevKF.joints[name]
		local pB = nextKF.joints[name]
		local cfA = if pA then MathUtils.DegToCF(pA.rot, pA.pos) else CFrame.identity
		local cfB = if pB then MathUtils.DegToCF(pB.rot, pB.pos) else CFrame.identity
		local cf = cfA:Lerp(cfB, alpha)

		if clip.tremble and clip.tremble > 0 and (name == "Waist" or name == "RightShoulder" or name == "LeftShoulder" or name == "Head") then
			local seed = string.byte(name, 1)
			local jitter = math.sin(totalTime * tuning.TrembleFreqX + seed) * clip.tremble
			local jitterZ = math.cos(totalTime * tuning.TrembleFreqZ + seed) * (clip.tremble * tuning.TrembleZScale)
			cf = cf * CFrame.Angles(math.rad(jitter), 0, math.rad(jitterZ))
		end

		result[name] = cf
	end

	for name in pairs(prevKF.joints) do
		evalJoint(name)
	end
	for name in pairs(nextKF.joints) do
		evalJoint(name)
	end

	return result
end

return RigMotors
