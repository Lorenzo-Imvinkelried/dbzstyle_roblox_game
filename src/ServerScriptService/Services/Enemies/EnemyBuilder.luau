--!strict
-- ServerScriptService/Services/Enemies/EnemyBuilder.luau
-- Construye rigs Humanoid procedurales estilo DBZ (sin assets externos), con
-- articulaciones Motor6D compatibles con AnimationController, aura de Boss y barra de HP.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local EnemyBuilder = {}

export type BuiltEnemy = {
	Model: Model,
	Humanoid: Humanoid,
	RootPart: BasePart,
	Torso: BasePart,
	BarFill: Frame,
	HpText: TextLabel,
	StateLabel: TextLabel,
	FlashParts: { [BasePart]: Color3 },
}

local function weldAccessory(parentPart: BasePart, name: string, size: Vector3, color: Color3, mat: Enum.Material, offsetCF: CFrame, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = mat
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = parentPart.CFrame * offsetCF
	p.Parent = parentPart.Parent

	local w = Instance.new("WeldConstraint")
	w.Part0 = parentPart
	w.Part1 = p
	w.Parent = p
	return p
end

local function createMotor(name: string, parent: Instance, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = p0
	m.Part1 = p1
	m.C0 = c0
	m.C1 = c1
	m.Parent = parent
	return m
end

local function createOverheadUI(head: BasePart, spec: Types.EnemySpec): (Frame, TextLabel, TextLabel)
	local s = spec.Scale
	local bb = Instance.new("BillboardGui")
	bb.Name = "EnemyOverhead"
	-- Tamano en studs (Scale) para que acompañe la perspectiva al hacer zoom out y nunca tape el cuerpo
	bb.Size = if spec.IsBoss
		then UDim2.fromScale(10.8, 3.1)
		else UDim2.fromScale(6.4 * math.max(s, 0.95), 1.95 * math.max(s, 0.95))
	bb.StudsOffsetWorldSpace = if spec.IsBoss
		then Vector3.new(0, 2.75 * s + 2.3, 0)
		else Vector3.new(0, 2.25 * s + 1.55, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = if spec.IsBoss then 155 else 95
	bb.Parent = head

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = if spec.IsBoss then Color3.fromRGB(22, 12, 28) else Color3.fromRGB(14, 18, 28)
	bg.BackgroundTransparency = 0.16
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.14, 0)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = if spec.IsBoss then spec.AuraColor else spec.AccentColor
	stroke.Thickness = if spec.IsBoss then 2.4 else 1.5
	stroke.Parent = bg

	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(0.92, 0.34)
	title.Position = UDim2.fromScale(0.04, 0.05)
	title.BackgroundTransparency = 1
	title.Text = if spec.IsBoss
		then string.format("BOSS NV.%d • %s", spec.Level, string.upper(spec.Name))
		else string.format("NV.%d • %s", spec.Level, spec.Name)
	title.TextColor3 = if spec.IsBoss then spec.AccentColor else Color3.new(1, 1, 1)
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.Parent = bg

	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.fromScale(0.90, 0.24)
	barBack.Position = UDim2.fromScale(0.05, 0.43)
	barBack.BackgroundColor3 = Color3.fromRGB(34, 30, 44)
	barBack.BorderSizePixel = 0
	barBack.Parent = bg

	local bCorner = Instance.new("UICorner")
	bCorner.CornerRadius = UDim.new(0.35, 0)
	bCorner.Parent = barBack

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = if spec.IsBoss then spec.AuraColor else Color3.fromRGB(235, 68, 76)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack

	local fCorner = Instance.new("UICorner")
	fCorner.CornerRadius = UDim.new(0.35, 0)
	fCorner.Parent = barFill

	local hpText = Instance.new("TextLabel")
	hpText.Size = UDim2.fromScale(0.54, 0.24)
	hpText.Position = UDim2.fromScale(0.05, 0.71)
	hpText.BackgroundTransparency = 1
	hpText.Text = string.format("%s / %s", MathUtils.FormatNumber(spec.MaxHP), MathUtils.FormatNumber(spec.MaxHP))
	hpText.TextColor3 = Color3.fromRGB(220, 228, 240)
	hpText.Font = Enum.Font.GothamBold
	hpText.TextScaled = true
	hpText.TextXAlignment = Enum.TextXAlignment.Left
	hpText.Parent = bg

	local stateLabel = Instance.new("TextLabel")
	stateLabel.Size = UDim2.fromScale(0.36, 0.24)
	stateLabel.Position = UDim2.fromScale(0.59, 0.71)
	stateLabel.BackgroundTransparency = 1
	stateLabel.Text = "PATRULLA"
	stateLabel.TextColor3 = Color3.fromRGB(160, 184, 214)
	stateLabel.Font = Enum.Font.GothamBold
	stateLabel.TextScaled = true
	stateLabel.TextXAlignment = Enum.TextXAlignment.Right
	stateLabel.Parent = bg

	return barFill, hpText, stateLabel
end

function EnemyBuilder.Create(spec: Types.EnemySpec, parentFolder: Instance): BuiltEnemy
	local s = spec.Scale
	local spawnCF = CFrame.new(spec.SpawnPos)
	local model = Instance.new("Model")
	model.Name = spec.Id
	model:SetAttribute("IsEnemy", true)
	model:SetAttribute("EnemyId", spec.Id)
	model:SetAttribute("EnemyLevel", spec.Level)
	model:SetAttribute("IsBoss", spec.IsBoss)

	local flashParts: { [BasePart]: Color3 } = {}

	local function makeBodyPart(name: string, size: Vector3, color: Color3, mat: Enum.Material, collide: boolean, massless: boolean, trans: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = mat
		p.Transparency = trans or 0
		p.CanCollide = collide
		p.Massless = massless
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		pcall(function()
			p.CollisionGroup = "Characters"
		end)
		p.CFrame = spawnCF
		p.Parent = model
		if (trans or 0) < 0.9 then
			flashParts[p] = color
		end
		return p
	end

	local hrp = makeBodyPart("HumanoidRootPart", Vector3.new(2.0 * s, 2.0 * s, 1.0 * s), spec.ArmorColor, Enum.Material.SmoothPlastic, true, false, 1)
	hrp.RootPriority = 1

	local torso = makeBodyPart("Torso", Vector3.new(2.0 * s, 2.0 * s, 1.0 * s), spec.ArmorColor, Enum.Material.SmoothPlastic, false, true)
	local head = makeBodyPart("Head", Vector3.new(1.35 * s, 1.35 * s, 1.35 * s), spec.SkinColor, Enum.Material.SmoothPlastic, false, true)
	local rightArm = makeBodyPart("Right Arm", Vector3.new(0.95 * s, 2.0 * s, 0.95 * s), spec.SkinColor, Enum.Material.SmoothPlastic, false, true)
	local leftArm = makeBodyPart("Left Arm", Vector3.new(0.95 * s, 2.0 * s, 0.95 * s), spec.SkinColor, Enum.Material.SmoothPlastic, false, true)
	local rightLeg = makeBodyPart("Right Leg", Vector3.new(0.95 * s, 2.0 * s, 0.95 * s), spec.ArmorColor, Enum.Material.SmoothPlastic, false, true)
	local leftLeg = makeBodyPart("Left Leg", Vector3.new(0.95 * s, 2.0 * s, 0.95 * s), spec.ArmorColor, Enum.Material.SmoothPlastic, false, true)

	createMotor("RootJoint", hrp, hrp, torso, CFrame.identity, CFrame.identity)
	createMotor("Neck", torso, torso, head, CFrame.new(0, 1.0 * s, 0), CFrame.new(0, -0.68 * s, 0))
	createMotor("Right Shoulder", torso, torso, rightArm, CFrame.new(1.5 * s, 0.65 * s, 0), CFrame.new(0, 0.65 * s, 0))
	createMotor("Left Shoulder", torso, torso, leftArm, CFrame.new(-1.5 * s, 0.65 * s, 0), CFrame.new(0, 0.65 * s, 0))
	createMotor("Right Hip", torso, torso, rightLeg, CFrame.new(0.5 * s, -1.0 * s, 0), CFrame.new(0, 1.0 * s, 0))
	createMotor("Left Hip", torso, torso, leftLeg, CFrame.new(-0.5 * s, -1.0 * s, 0), CFrame.new(0, 1.0 * s, 0))

	-- Detalles esteticos DBZ (visor/ojos, hombreras, nucleo de armadura y cresta/cabello)
	weldAccessory(head, "Visor", Vector3.new(1.15 * s, 0.30 * s, 0.25 * s), spec.AccentColor, Enum.Material.Neon, CFrame.new(0, 0.12 * s, -0.62 * s))
	weldAccessory(torso, "ChestPlate", Vector3.new(1.85 * s, 1.15 * s, 1.14 * s), spec.AccentColor, Enum.Material.SmoothPlastic, CFrame.new(0, 0.25 * s, 0))
	weldAccessory(torso, "KiCore", Vector3.new(0.55 * s, 0.55 * s, 0.22 * s), spec.AuraColor, Enum.Material.Neon, CFrame.new(0, 0.28 * s, -0.54 * s), Enum.PartType.Ball)
	weldAccessory(torso, "Belt", Vector3.new(2.08 * s, 0.34 * s, 1.10 * s), spec.AccentColor, Enum.Material.SmoothPlastic, CFrame.new(0, -0.78 * s, 0))
	weldAccessory(torso, "PadRight", Vector3.new(0.85 * s, 0.32 * s, 1.25 * s), spec.AccentColor, Enum.Material.SmoothPlastic, CFrame.new(1.38 * s, 0.96 * s, 0) * CFrame.Angles(0, 0, math.rad(-14)))
	weldAccessory(torso, "PadLeft", Vector3.new(0.85 * s, 0.32 * s, 1.25 * s), spec.AccentColor, Enum.Material.SmoothPlastic, CFrame.new(-1.38 * s, 0.96 * s, 0) * CFrame.Angles(0, 0, math.rad(14)))

	local hairColor = if spec.IsBoss then spec.AuraColor else Color3.fromRGB(24, 24, 30)
	local hairMat = if spec.IsBoss then Enum.Material.Neon else Enum.Material.SmoothPlastic
	weldAccessory(head, "HairTop", Vector3.new(1.48 * s, 0.52 * s, 1.48 * s), hairColor, hairMat, CFrame.new(0, 0.72 * s, 0.08 * s))
	if spec.IsBoss then
		weldAccessory(head, "BossSpikeL", Vector3.new(0.42 * s, 1.1 * s, 0.42 * s), spec.AuraColor, Enum.Material.Neon, CFrame.new(-0.55 * s, 1.18 * s, 0.15 * s) * CFrame.Angles(math.rad(-18), 0, math.rad(24)))
		weldAccessory(head, "BossSpikeC", Vector3.new(0.50 * s, 1.35 * s, 0.50 * s), spec.AccentColor, Enum.Material.Neon, CFrame.new(0, 1.30 * s, 0.10 * s) * CFrame.Angles(math.rad(-14), 0, 0))
		weldAccessory(head, "BossSpikeR", Vector3.new(0.42 * s, 1.1 * s, 0.42 * s), spec.AuraColor, Enum.Material.Neon, CFrame.new(0.55 * s, 1.18 * s, 0.15 * s) * CFrame.Angles(math.rad(-18), 0, math.rad(-24)))

		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.35, spec.AuraColor),
			ColorSequenceKeypoint.new(1, spec.AccentColor),
		})
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.8),
			NumberSequenceKeypoint.new(0.6, 2.8),
			NumberSequenceKeypoint.new(1, 0.2),
		})
		emitter.Transparency = NumberSequence.new(0.3, 1)
		emitter.Lifetime = NumberRange.new(0.45, 0.8)
		emitter.Rate = 34
		emitter.Speed = NumberRange.new(7, 13)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.SpreadAngle = Vector2.new(22, 22)
		emitter.LightEmission = 1
		emitter.Parent = torso

		local light = Instance.new("PointLight")
		light.Color = spec.AuraColor
		light.Range = 28
		light.Brightness = 3.2
		light.Parent = torso
	end

	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.AutomaticScalingEnabled = false
	hum.RequiresNeck = false
	hum.MaxHealth = spec.MaxHP
	hum.Health = spec.MaxHP
	hum.WalkSpeed = spec.WalkSpeed * 0.56
	hum.HipHeight = 2.0 * s
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.BreakJointsOnDeath = false
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
	hum.Parent = model

	local barFill, hpText, stateLabel = createOverheadUI(head, spec)

	model.PrimaryPart = hrp
	model.Parent = parentFolder
	pcall(function()
		hrp:SetNetworkOwner(nil)
	end)

	return {
		Model = model,
		Humanoid = hum,
		RootPart = hrp,
		Torso = torso,
		BarFill = barFill,
		HpText = hpText,
		StateLabel = stateLabel,
		FlashParts = flashParts,
	}
end

return EnemyBuilder
