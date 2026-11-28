--!strict
-- ServerScriptService/Services/Combat/RagdollUtils.luau
-- Fisica ragdoll realista (BallSocketConstraints con limites anatomicos) para mobs y jugadores,
-- con impulso direccional del golpe final y desvanecimiento suave de cadaveres NPC.

local TweenService = game:GetService("TweenService")

local RagdollUtils = {}

local LIMB_NAMES: { [string]: boolean } = {
	Head = true,
	Torso = true,
	UpperTorso = true,
	LowerTorso = true,
	["Right Arm"] = true,
	["Left Arm"] = true,
	["Right Leg"] = true,
	["Left Leg"] = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	RightFoot = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true,
}

local function getJointLimits(motorName: string): (number, number, number)
	local low = string.lower(motorName)
	if string.find(low, "neck") then
		return 45, -45, 45
	elseif string.find(low, "elbow") or string.find(low, "knee") or string.find(low, "wrist") or string.find(low, "ankle") then
		return 58, -22, 22
	end
	return 82, -48, 48
end

function RagdollUtils.PrepareHumanoid(hum: Humanoid)
	hum.BreakJointsOnDeath = false
	hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
	hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
end

-- Asigna el CollisionGroup "Characters" al personaje para que escombros VFX nunca lo empujen
function RagdollUtils.TagCharacterCollision(char: Model, janitor: any)
	for _, desc in ipairs(char:GetDescendants()) do
		if desc:IsA("BasePart") then
			pcall(function()
				desc.CollisionGroup = "Characters"
			end)
		end
	end
	janitor:Add(char.DescendantAdded:Connect(function(desc)
		if desc:IsA("BasePart") then
			pcall(function()
				desc.CollisionGroup = "Characters"
			end)
		end
	end), "CharColGroup")
end

function RagdollUtils.Apply(character: Model, impulseDir: Vector3?, heavy: boolean?, isBoss: boolean?)
	if not character.Parent or character:GetAttribute("Ragdolled") == true then
		return
	end
	character:SetAttribute("Ragdolled", true)

	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.BreakJointsOnDeath = false
		hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
		hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
		hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
		hum.PlatformStand = true
		hum.AutoRotate = false
		local animator = hum:FindFirstChildOfClass("Animator")
		if animator then
			for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
				track:Stop(0)
			end
		end
		pcall(function()
			hum:ChangeState(Enum.HumanoidStateType.Physics)
		end)
	end

	-- Convierte cada articulacion Motor6D (excepto Root/RootJoint) en BallSocketConstraint realista
	for _, desc in ipairs(character:GetDescendants()) do
		if desc:IsA("Motor6D") and desc.Part0 and desc.Part1 then
			if desc.Name ~= "RootJoint" and desc.Name ~= "Root" then
				local a0 = Instance.new("Attachment")
				a0.Name = "RagdollA0_" .. desc.Name
				a0.CFrame = desc.C0
				a0.Parent = desc.Part0

				local a1 = Instance.new("Attachment")
				a1.Name = "RagdollA1_" .. desc.Name
				a1.CFrame = desc.C1
				a1.Parent = desc.Part1

				local upperAng, twistLow, twistHigh = getJointLimits(desc.Name)
				local socket = Instance.new("BallSocketConstraint")
				socket.Name = "RagdollSocket_" .. desc.Name
				socket.Attachment0 = a0
				socket.Attachment1 = a1
				socket.LimitsEnabled = true
				socket.UpperAngle = upperAng
				socket.TwistLimitsEnabled = true
				socket.TwistLowerAngle = twistLow
				socket.TwistUpperAngle = twistHigh
				socket.MaxFrictionTorque = 2.5
				socket.Parent = desc.Part0

				desc.Enabled = false
			end
		end
	end

	-- Activa colisiones y masa real en extremidades/torso; desactiva colision del Root invisible
	for _, desc in ipairs(character:GetDescendants()) do
		if desc:IsA("BasePart") then
			if desc.Name == "HumanoidRootPart" then
				desc.CanCollide = false
				desc.Massless = true
			elseif LIMB_NAMES[desc.Name] then
				desc.CanCollide = true
				desc.Massless = false
			end
		end
	end

	-- Impulso direccional + rotacion de caida acorde al golpe final
	local pushTarget = (character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if pushTarget then
		local dir = if impulseDir and impulseDir.Magnitude > 0.05
			then Vector3.new(impulseDir.X, 0, impulseDir.Z)
			else pushTarget.CFrame.LookVector * -1
		local flatDir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(0, 0, 1)
		local bossMult = if isBoss then 0.62 else 1.0
		local speed = (if heavy then 38 else 22) * bossMult
		local upPop = (if heavy then 20 else 11) * bossMult
		pushTarget.AssemblyLinearVelocity = Vector3.new(flatDir.X * speed, upPop, flatDir.Z * speed)
		pushTarget.AssemblyAngularVelocity = Vector3.new(
			(math.random() - 0.5) * 9,
			(math.random() - 0.5) * 7,
			(math.random() - 0.5) * 9
		)
	end
end

function RagdollUtils.ScheduleCorpseFade(model: Model, lingerSec: number, fadeSec: number)
	-- Apaga efectos brillantes/aura y oculta la barra overhead al poco tiempo de caer
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("ParticleEmitter") then
			desc.Enabled = false
		elseif desc:IsA("PointLight") then
			TweenService:Create(desc, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Brightness = 0,
			}):Play()
		end
	end

	task.delay(0.85, function()
		if not model.Parent then
			return
		end
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BillboardGui") then
				desc.Enabled = false
			end
		end
	end)

	task.delay(lingerSec, function()
		if not model.Parent then
			return
		end
		local info = TweenInfo.new(fadeSec, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") and desc.Transparency < 1 then
				TweenService:Create(desc, info, { Transparency = 1 }):Play()
			end
		end
		task.delay(fadeSec + 0.08, function()
			if model.Parent then
				model:Destroy()
			end
		end)
	end)
end

return RagdollUtils
