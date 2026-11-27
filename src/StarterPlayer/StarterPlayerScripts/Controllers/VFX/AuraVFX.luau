--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/AuraVFX.luau
-- Auras escaladas por Poder y Forma: Guardia, Carga de Ki, Super Aura con rayos,
-- Transformacion explosiva y Destransformacion con disipacion suave.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local FormsData = require(Shared:WaitForChild("Config"):WaitForChild("FormsData"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local VFXPrimitives = require(script.Parent:WaitForChild("VFXPrimitives"))

local AuraVFX = {}

local _chargeJanitors: { [Model]: Janitor.JanitorObject } = {}
local _superJanitors: { [Model]: Janitor.JanitorObject } = {}

local function spawnLightningBolt(center: Vector3, color: Color3, reachScale: number)
	local span = 4.2 * reachScale
	local p0 = center + Vector3.new((math.random() - 0.5) * span, (math.random() - 0.5) * span * 1.15, (math.random() - 0.5) * span)
	local p1 = p0 + Vector3.new((math.random() - 0.5) * 3.0 * reachScale, (math.random() - 0.5) * 3.0 * reachScale, (math.random() - 0.5) * 3.0 * reachScale)
	local dist = (p1 - p0).Magnitude
	if dist < 0.3 then
		return
	end
	local bolt = VFXPrimitives.MakeNeonPart(Enum.PartType.Block, Vector3.new(0.11, 0.11, dist), color, 0)
	bolt.CFrame = CFrame.lookAt((p0 + p1) * 0.5, p1)
	Debris:AddItem(bolt, 0.13)
	TweenService:Create(bolt, TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
	}):Play()
end

function AuraVFX.SetGuardShield(character: Model, active: boolean)
	local existing = character:FindFirstChild("DBZ_GuardShield")
	if not active then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing then
		return
	end

	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end

	local shield = Instance.new("Part")
	shield.Name = "DBZ_GuardShield"
	shield.Shape = Enum.PartType.Ball
	shield.Size = Vector3.new(6.8, 6.8, 6.8)
	shield.Color = GameConfig.Colors.GuardCyan
	shield.Material = Enum.Material.ForceField
	shield.Transparency = 0.25
	shield.CanCollide = false
	shield.CanQuery = false
	shield.CanTouch = false
	shield.CastShadow = false
	shield.Massless = true
	shield.CFrame = hrp.CFrame

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hrp
	weld.Part1 = shield
	weld.Parent = shield

	local light = Instance.new("PointLight")
	light.Color = GameConfig.Colors.GuardCyan
	light.Range = 12
	light.Brightness = 1.6
	light.Parent = shield

	shield.Parent = character
end

function AuraVFX.PulseGuardShield(character: Model)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local pulse = VFXPrimitives.MakeNeonPart(Enum.PartType.Ball, Vector3.new(6.2, 6.2, 6.2), GameConfig.Colors.GuardPulse, 0.55)
	pulse.CFrame = hrp.CFrame
	Debris:AddItem(pulse, 0.32)
	TweenService:Create(pulse, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(8.6, 8.6, 8.6),
		Transparency = 1,
	}):Play()
end

function AuraVFX.SetKiChargeAura(character: Model, active: boolean, formId: string?, powerScale: number?)
	local existing = _chargeJanitors[character]
	if not active then
		if existing then
			_chargeJanitors[character] = nil
			existing:Destroy()
		end
		return
	end
	if existing then
		return
	end

	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end

	local pScale = math.clamp(powerScale or 1.0, 1.0, 3.0)
	local s = 0.8 + pScale * 0.35
	local form = if formId and formId ~= "" then FormsData.ById[formId] else nil
	local auraColor = if form then form.PrimaryColor else GameConfig.Colors.KiCyan
	local j = Janitor.new()
	_chargeJanitors[character] = j

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "DBZ_KiChargeEmitter"
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.35, auraColor),
		ColorSequenceKeypoint.new(1, auraColor),
	})
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.3 * s),
		NumberSequenceKeypoint.new(0.6, 2.2 * s),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.7, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.35, 0.65)
	emitter.Rate = math.min(48 * s, GameConfig.PowerScaling.MaxParticleRate)
	emitter.Speed = NumberRange.new(8 * s, 14 * s)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(18, 18)
	emitter.LightEmission = 1
	emitter.Parent = hrp
	j:Add(emitter)

	local light = Instance.new("PointLight")
	light.Name = "DBZ_KiChargeLight"
	light.Color = auraColor
	light.Range = math.min(18 * s, 42)
	light.Brightness = math.min(2.8 * s, 6)
	light.Parent = hrp
	j:Add(light)

	local shell = Instance.new("Part")
	shell.Name = "DBZ_KiShell"
	shell.Shape = Enum.PartType.Cylinder
	shell.Size = Vector3.new(7.0 * (0.85 + pScale * 0.2), 4.2 * s, 4.2 * s)
	shell.Color = auraColor
	shell.Material = Enum.Material.ForceField
	shell.Transparency = 0.2
	shell.CanCollide = false
	shell.CanQuery = false
	shell.CanTouch = false
	shell.CastShadow = false
	shell.Massless = true
	shell.CFrame = hrp.CFrame * CFrame.Angles(0, 0, math.rad(90))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hrp
	weld.Part1 = shell
	weld.Parent = shell
	shell.Parent = character
	j:Add(shell)

	j:Add(character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			AuraVFX.SetKiChargeAura(character, false, nil, nil)
		end
	end))

	j:Add(task.spawn(function()
		while character.Parent and hrp.Parent do
			local floorPos = hrp.Position - Vector3.new(0, 2.8, 0)
			local ring = VFXPrimitives.MakeNeonPart(Enum.PartType.Cylinder, Vector3.new(0.15, 2.4 * s, 2.4 * s), auraColor, 0.2)
			ring.CFrame = CFrame.new(floorPos) * CFrame.Angles(0, 0, math.rad(90))
			Debris:AddItem(ring, 0.42)
			TweenService:Create(ring, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.05, 11.5 * s, 11.5 * s),
				Transparency = 1,
			}):Play()

			local angle = math.random() * math.pi * 2
			local dist = (3.5 + math.random() * 3.5) * s
			local rock = Instance.new("Part")
			rock.Size = Vector3.new(0.45, 0.35, 0.45) * (0.7 + math.random() * 0.8) * (0.85 + pScale * 0.22)
			rock.Color = Color3.fromRGB(130, 128, 122)
			rock.Material = Enum.Material.Slate
			rock.Anchored = true
			rock.CanCollide = false
			rock.CanQuery = false
			rock.CanTouch = false
			rock.CastShadow = false
			local startPos = floorPos + Vector3.new(math.cos(angle) * dist, 0.3, math.sin(angle) * dist)
			rock.CFrame = CFrame.new(startPos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
			rock.Parent = VFXPrimitives.GetFolder()
			Debris:AddItem(rock, 0.80)

			TweenService:Create(rock, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(startPos + Vector3.new(0, (4.2 + math.random() * 2.5) * s, 0))
					* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
				Transparency = 1,
			}):Play()

			task.wait(0.24)
		end
	end))
end

function AuraVFX.SetSuperAura(character: Model, active: boolean, formId: string?, powerScale: number?)
	local existing = _superJanitors[character]
	if existing then
		_superJanitors[character] = nil
		existing:Destroy()
	end
	if not active then
		return
	end

	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end

	local pScale = math.clamp(powerScale or 1.0, 1.0, 3.8)
	local form = FormsData.Get(formId)
	local formBoost = math.clamp(0.86 + form.BlastPower * 0.10, 0.9, 1.55)
	local s = (0.74 + math.min(pScale, 3.2) * 0.30) * formBoost
	local j = Janitor.new()
	_superJanitors[character] = j

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "DBZ_SuperEmitter"
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, form.CoreColor),
		ColorSequenceKeypoint.new(0.4, form.PrimaryColor),
		ColorSequenceKeypoint.new(1, form.AccentColor),
	})
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.25 * s),
		NumberSequenceKeypoint.new(0.5, 2.05 * s),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(0.75, 0.62),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.4, 0.7)
	emitter.Rate = math.min(40 * s, GameConfig.PowerScaling.MaxParticleRate)
	emitter.Speed = NumberRange.new(6 * s, 12.5 * s)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(20, 20)
	emitter.LightEmission = 1
	emitter.Parent = hrp
	j:Add(emitter)

	local light = Instance.new("PointLight")
	light.Name = "DBZ_SuperLight"
	light.Color = form.PrimaryColor
	light.Range = math.min(20 * s, 45)
	light.Brightness = math.min(2.6 * s, 5.5)
	light.Parent = hrp
	j:Add(light)

	j:Add(character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			AuraVFX.SetSuperAura(character, false, nil, nil)
		end
	end))

	if form.HasLightning then
		j:Add(task.spawn(function()
			while character.Parent and hrp.Parent do
				spawnLightningBolt(hrp.Position, form.LightningColor, s)
				if math.random() > 0.45 then
					spawnLightningBolt(hrp.Position, Color3.new(1, 1, 1), s)
				end
				task.wait(0.15 + math.random() * 0.12)
			end
		end))
	end
end

return AuraVFX
