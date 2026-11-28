--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/VFX/FeedbackVFX.luau
-- Feedback compacto y legible: textos flotantes con anti-solapamiento por carriles y Camera Shake.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local VFXPrimitives = require(script.Parent:WaitForChild("VFXPrimitives"))

local FeedbackVFX = {}

type ActivePopup = {
	Anchor: BasePart,
	Origin: Vector3,
	Lane: number,
	ExpireAt: number,
}

local MAX_ACTIVE_POPUPS = 12
local LANE_COUNT = 6

local _shakeMagnitude = 0
local _baseCameraOffset = Vector3.zero
local _activePopups: { ActivePopup } = {}

function FeedbackVFX.SetBaseCameraOffset(offset: Vector3)
	_baseCameraOffset = offset
end

function FeedbackVFX.AddCameraShake(intensity: number)
	_shakeMagnitude = math.min(GameConfig.CameraShake.MaxIntensity, math.max(_shakeMagnitude, intensity))
end

function FeedbackVFX.StepCameraShake(dt: number)
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		_shakeMagnitude = 0
		return
	end
	if _shakeMagnitude > 0.005 then
		local ox = (math.random() - 0.5) * 2 * _shakeMagnitude
		local oy = (math.random() - 0.5) * 2 * _shakeMagnitude
		hum.CameraOffset = _baseCameraOffset + Vector3.new(ox, oy, 0)
		_shakeMagnitude = math.max(0, _shakeMagnitude - dt * GameConfig.CameraShake.DecayRate)
	elseif (hum.CameraOffset - _baseCameraOffset).Magnitude > 0.001 then
		hum.CameraOffset = _baseCameraOffset
	end
end

local function pickFreeLane(worldPos: Vector3, now: number): number
	local kept: { ActivePopup } = {}
	local usedLanes: { [number]: boolean } = {}

	for _, entry in ipairs(_activePopups) do
		if entry.ExpireAt > now and entry.Anchor.Parent then
			table.insert(kept, entry)
			if (entry.Origin - worldPos).Magnitude <= 11 then
				usedLanes[entry.Lane] = true
			end
		end
	end

	while #kept >= MAX_ACTIVE_POPUPS do
		local oldest = table.remove(kept, 1)
		if oldest and oldest.Anchor.Parent then
			oldest.Anchor:Destroy()
		end
	end
	_activePopups = kept

	for lane = 0, LANE_COUNT - 1 do
		if not usedLanes[lane] then
			return lane
		end
	end
	return math.random(0, LANE_COUNT - 1)
end

function FeedbackVFX.SpawnFloatingText(worldPos: Vector3, text: string, color: Color3, big: boolean?)
	local now = os.clock()
	local isBig = big == true
	local lane = pickFreeLane(worldPos, now)
	local sideShift = if lane == 0 then 0 else ((if lane % 2 == 1 then 1 else -1) * 0.95)
	local laneOffset = Vector3.new(sideShift, lane * 1.12, 0)

	local anchor = Instance.new("Part")
	anchor.Name = "PopupAnchor"
	anchor.Size = Vector3.new(0.15, 0.15, 0.15)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.CFrame = CFrame.new(worldPos + laneOffset)
	anchor.Parent = VFXPrimitives.GetFolder()

	local bb = Instance.new("BillboardGui")
	bb.Size = if isBig then UDim2.fromOffset(230, 26) else UDim2.fromOffset(152, 20)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 95
	bb.StudsOffsetWorldSpace = Vector3.new(0, 0.9, 0)
	bb.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = if isBig then 0.35 else 1
	label.BackgroundColor3 = Color3.fromRGB(12, 15, 24)
	label.BorderSizePixel = 0
	label.Text = text
	label.TextColor3 = MathUtils.LiftTextColor(color, 0.70)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = if isBig then 15 else 13
	label.TextScaled = false
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.TextStrokeTransparency = 0.1
	label.TextStrokeColor3 = Color3.fromRGB(8, 10, 16)
	label.Parent = bb

	if isBig then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = label
	end

	local duration = if isBig then 1.25 else 0.82
	table.insert(_activePopups, {
		Anchor = anchor,
		Origin = worldPos,
		Lane = lane,
		ExpireAt = now + duration * 0.72,
	})

	TweenService:Create(anchor, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = anchor.Position + Vector3.new(0, if isBig then 3.2 else 2.2, 0),
	}):Play()
	TweenService:Create(label, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		BackgroundTransparency = 1,
	}):Play()

	Debris:AddItem(anchor, duration + 0.08)
end

return FeedbackVFX
