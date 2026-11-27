--!strict
-- ServerScriptService/Services/Arena/DummyEntity.luau
-- Encapsula un Dummy de Entrenamiento: construccion 3D de respaldo, UI de vida,
-- reaccion fisica (flash + wobble) y regeneracion automatica.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local DummyEntity = {}
DummyEntity.__index = DummyEntity

export type DummyObject = typeof(setmetatable({} :: {
	Model: Model,
	Spec: Types.DummySpec,
	Torso: BasePart,
	RestCFrames: { [BasePart]: CFrame },
	RestColors: { [BasePart]: Color3 },
	PivotPos: Vector3,
	BarFill: Frame,
	HpText: TextLabel,
	HitSerial: number,
	Regenerating: boolean,
	Janitor: Janitor.JanitorObject,
}, DummyEntity))

function DummyEntity.BuildModel(spec: Types.DummySpec): Model
	local pos = spec.Position
	local model = Instance.new("Model")
	model.Name = spec.Name

	local function makePart(name: string, shape: Enum.PartType, size: Vector3, color: Color3, mat: Enum.Material, cf: CFrame, collide: boolean): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size
		p.Color = color
		p.Material = mat
		p.Anchored = true
		p.CanCollide = collide
		p.CFrame = cf
		p.Parent = model
		return p
	end

	makePart("Base", Enum.PartType.Cylinder, Vector3.new(0.6, 4.4, 4.4), Color3.fromRGB(58, 62, 74), Enum.Material.Concrete, CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), true)
	makePart("Post", Enum.PartType.Cylinder, Vector3.new(2.4, 0.85, 0.85), Color3.fromRGB(115, 82, 52), Enum.Material.WoodPlanks, CFrame.new(pos + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), true)
	local torso = makePart("Torso", Enum.PartType.Block, Vector3.new(2.2, 2.8, 1.3), Color3.fromRGB(168, 122, 78), Enum.Material.WoodPlanks, CFrame.new(pos + Vector3.new(0, 3.8, 0)), true)
	makePart("TargetCore", Enum.PartType.Cylinder, Vector3.new(1.42, 1.35, 1.35), spec.Color, Enum.Material.Neon, CFrame.new(pos + Vector3.new(0, 3.9, 0)) * CFrame.Angles(0, math.rad(90), 0), false)
	makePart("Arms", Enum.PartType.Block, Vector3.new(4.8, 0.65, 0.65), Color3.fromRGB(145, 102, 62), Enum.Material.WoodPlanks, CFrame.new(pos + Vector3.new(0, 4.35, 0)), true)
	makePart("Head", Enum.PartType.Ball, Vector3.new(1.75, 1.75, 1.75), Color3.fromRGB(190, 146, 98), Enum.Material.SmoothPlastic, CFrame.new(pos + Vector3.new(0, 6.1, 0)), true)
	makePart("Headband", Enum.PartType.Block, Vector3.new(1.85, 0.32, 1.85), spec.Color, Enum.Material.Neon, CFrame.new(pos + Vector3.new(0, 6.35, 0)), false)

	model.PrimaryPart = torso
	return model
end

local function createOverheadUI(anchorPart: BasePart, spec: Types.DummySpec): (BillboardGui, Frame, TextLabel)
	local old = anchorPart:FindFirstChild("DummyOverhead")
	if old then
		old:Destroy()
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "DummyOverhead"
	bb.Size = UDim2.fromScale(6.6, 2.0)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 85
	bb.Parent = anchorPart

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	bg.BackgroundTransparency = 0.2
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.14, 0)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = spec.Color
	stroke.Thickness = 1.6
	stroke.Parent = bg

	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(0.92, 0.34)
	title.Position = UDim2.fromScale(0.04, 0.05)
	title.BackgroundTransparency = 1
	title.Text = string.format("%s (x%d ATQ)", spec.Name, spec.BonusMult)
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.Parent = bg

	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.fromScale(0.90, 0.24)
	barBack.Position = UDim2.fromScale(0.05, 0.43)
	barBack.BackgroundColor3 = Color3.fromRGB(32, 36, 48)
	barBack.BorderSizePixel = 0
	barBack.Parent = bg

	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0.35, 0)
	barCorner.Parent = barBack

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = spec.Color
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0.35, 0)
	fillCorner.Parent = barFill

	local minTag = if (spec.MinPower and spec.MinPower > 0)
		then string.format(" • Req %s", MathUtils.FormatNumber(spec.MinPower))
		else ""

	local hpText = Instance.new("TextLabel")
	hpText.Size = UDim2.fromScale(0.92, 0.24)
	hpText.Position = UDim2.fromScale(0.04, 0.71)
	hpText.BackgroundTransparency = 1
	hpText.Text = string.format("HP: %s%s", MathUtils.FormatNumber(spec.MaxHP), minTag)
	hpText.TextColor3 = Color3.fromRGB(215, 224, 238)
	hpText.Font = Enum.Font.GothamBold
	hpText.TextScaled = true
	hpText.Parent = bg

	return bb, barFill, hpText
end

function DummyEntity.new(model: Model, spec: Types.DummySpec): DummyObject?
	local torso = model:FindFirstChild("Torso") :: BasePart?
	if not torso then
		return nil
	end
	if not model.PrimaryPart then
		model.PrimaryPart = torso
	end

	model:SetAttribute("IsTrainingDummy", true)
	model:SetAttribute("DummyDisplayName", spec.Name)
	model:SetAttribute("DummyMaxHP", spec.MaxHP)
	model:SetAttribute("DummyHP", spec.MaxHP)
	model:SetAttribute("DummyBonusMult", spec.BonusMult)

	local restCFrames: { [BasePart]: CFrame } = {}
	local restColors: { [BasePart]: Color3 } = {}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			restCFrames[desc] = desc.CFrame
			restColors[desc] = desc.Color
		end
	end

	local head = model:FindFirstChild("Head") :: BasePart?
	local bb, barFill, hpText = createOverheadUI(head or torso, spec)

	local j = Janitor.new()
	j:Add(bb)

	return setmetatable({
		Model = model,
		Spec = spec,
		Torso = torso,
		RestCFrames = restCFrames,
		RestColors = restColors,
		PivotPos = torso.Position - Vector3.new(0, 2.5, 0),
		BarFill = barFill,
		HpText = hpText,
		HitSerial = 0,
		Regenerating = false,
		Janitor = j,
	}, DummyEntity)
end

function DummyEntity:RefreshUI()
	local curHP = (self.Model:GetAttribute("DummyHP") :: number?) or self.Spec.MaxHP
	local ratio = math.clamp(curHP / math.max(self.Spec.MaxHP, 1), 0, 1)
	TweenService:Create(self.BarFill, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(ratio, 1),
	}):Play()

	if curHP <= 0 then
		self.HpText.Text = "¡K.O.! Regenerando..."
		self.HpText.TextColor3 = GameConfig.Colors.WarningGold
	else
		local minTag = if (self.Spec.MinPower and self.Spec.MinPower > 0)
			then string.format(" • Req %s", MathUtils.FormatNumber(self.Spec.MinPower))
			else ""
		self.HpText.Text = string.format("HP: %s / %s%s", MathUtils.FormatNumber(math.ceil(curHP)), MathUtils.FormatNumber(self.Spec.MaxHP), minTag)
		self.HpText.TextColor3 = Color3.fromRGB(215, 224, 238)
	end
end

function DummyEntity:ApplyDamage(damage: number, hitDir: Vector3): boolean
	local curHP = (self.Model:GetAttribute("DummyHP") :: number?) or 0
	if curHP <= 0 then
		return false
	end

	local newHP = math.max(0, curHP - damage)
	self.Model:SetAttribute("DummyHP", newHP)
	self:RefreshUI()

	self.HitSerial += 1
	local mySerial = self.HitSerial
	local flatDir = MathUtils.SafeFlatUnit(hitDir, Vector3.new(0, 0, -1))

	for part in pairs(self.RestColors) do
		if part.Name ~= "Base" and part.Name ~= "Post" then
			part.Color = Color3.new(1, 1, 1)
		end
	end

	local cfg = GameConfig.Arena
	task.spawn(function()
		local pivotCF = CFrame.new(self.PivotPos)
		local tiltAxis = Vector3.new(0, 1, 0):Cross(flatDir)
		tiltAxis = if tiltAxis.Magnitude > 0.01 then tiltAxis.Unit else Vector3.new(1, 0, 0)

		for i = 1, cfg.DummyWobbleSteps do
			if self.HitSerial ~= mySerial then
				return
			end
			local t = i / cfg.DummyWobbleSteps
			local wobble = math.sin(t * math.pi * 2.5) * math.exp(-t * 3.2) * math.rad(cfg.DummyWobbleAngleDeg)
			local rotOffset = CFrame.fromAxisAngle(tiltAxis, wobble)
			for part, origCF in pairs(self.RestCFrames) do
				if part.Name ~= "Base" then
					part.CFrame = pivotCF * rotOffset * pivotCF:ToObjectSpace(origCF)
				end
			end
			if i == 2 then
				for part, origColor in pairs(self.RestColors) do
					part.Color = origColor
				end
			end
			task.wait(cfg.DummyWobbleStepTime)
		end

		if self.HitSerial == mySerial then
			for part, origCF in pairs(self.RestCFrames) do
				part.CFrame = origCF
				part.Color = self.RestColors[part]
			end
		end
	end)

	if newHP <= 0 and not self.Regenerating then
		self.Regenerating = true
		task.delay(cfg.DummyRegenDelay, function()
			if self.Model.Parent then
				self.Model:SetAttribute("DummyHP", self.Spec.MaxHP)
				self:RefreshUI()
			end
			self.Regenerating = false
		end)
	end

	return true
end

function DummyEntity:Destroy()
	self.Janitor:Destroy()
end

return DummyEntity
