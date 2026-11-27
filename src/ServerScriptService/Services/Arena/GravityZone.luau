--!strict
-- ServerScriptService/Services/Arena/GravityZone.luau
-- Gestiona la Zona de Gravedad x10: pad visual de respaldo, cartel 3D y deteccion de radio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))

local GravityZone = {}

local _janitor = Janitor.new()

function GravityZone.Setup(arena: Instance)
	local cfg = GameConfig.Arena
	local pad = arena:FindFirstChild(cfg.GravityPadName)
	if not pad then
		local created = Instance.new("Part")
		created.Name = cfg.GravityPadName
		created.Shape = Enum.PartType.Cylinder
		created.Size = Vector3.new(0.4, cfg.GravityZoneRadius * 2, cfg.GravityZoneRadius * 2)
		created.Color = Color3.fromRGB(48, 128, 255)
		created.Material = Enum.Material.Neon
		created.Transparency = 0.55
		created.Anchored = true
		created.CanCollide = false
		created.CFrame = CFrame.new(cfg.GravityZoneCenter) * CFrame.Angles(0, 0, math.rad(90))
		created.Parent = arena
		pad = created
	end

	if pad and pad:IsA("BasePart") then
		local existing = pad:FindFirstChild("GravitySign")
		if existing then
			existing:Destroy()
		end
		local sign = Instance.new("BillboardGui")
		sign.Name = "GravitySign"
		sign.Size = UDim2.fromOffset(250, 62)
		sign.StudsOffset = Vector3.new(0, 5.5, 0)
		sign.AlwaysOnTop = false
		sign.MaxDistance = 90
		sign.Parent = pad
		_janitor:Add(sign)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 0.58)
		lbl.BackgroundTransparency = 1
		lbl.Text = "ZONA DE GRAVEDAD x10"
		lbl.TextColor3 = Color3.fromRGB(110, 215, 255)
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextScaled = true
		lbl.TextStrokeTransparency = 0.2
		lbl.Parent = sign

		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.fromScale(1, 0.42)
		sub.Position = UDim2.fromScale(0, 0.58)
		sub.BackgroundTransparency = 1
		sub.Text = "Entrená acá adentro para +50% STATS!"
		sub.TextColor3 = Color3.fromRGB(235, 245, 255)
		sub.Font = Enum.Font.GothamBold
		sub.TextScaled = true
		sub.TextStrokeTransparency = 0.3
		sub.Parent = sign
	end
end

function GravityZone.IsPositionInside(position: Vector3): boolean
	local cfg = GameConfig.Arena
	local delta = position - cfg.GravityZoneCenter
	return Vector3.new(delta.X, 0, delta.Z).Magnitude <= cfg.GravityZoneRadius
end

return GravityZone
