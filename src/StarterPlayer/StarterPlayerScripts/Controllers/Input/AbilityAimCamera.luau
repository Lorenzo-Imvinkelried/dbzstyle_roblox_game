--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/Input/AbilityAimCamera.luau
-- Dos modos de camara al cargar/disparar Kamehameha (alternables en vivo con tecla [V]):
-- 1) Camara Lock 360° (mouse centrado + mira + seguimiento de camara y personaje)
-- 2) Cursor Libre (camara libre sin bloquear para ver el Kame desde cualquier angulo mientras sigue el cursor)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local CursorAim = require(script.Parent:WaitForChild("CursorAim"))
local FeedbackVFX = require(script.Parent.Parent:WaitForChild("VFX"):WaitForChild("FeedbackVFX"))

local AbilityAimCamera = {}

local DEFAULT_FOV = 70
local CHARGE_TARGET_FOV = 60
local FIRE_RECOIL_FOV = 79
local SHOULDER_OFFSET = Vector3.new(2.05, 0.72, 0)

local _active = false
local _firingHold = false
local _freeCursorMode = false
local _startedAt = 0
local _maxChargeTime = 2.6
local _renderConn: RBXScriptConnection? = nil
local _animController: any = nil
local _soundController: any = nil
local _trackedChar: Model? = nil
local _currentOffset = Vector3.zero

local _crosshairGui: ScreenGui? = nil
local _crosshairRing: Frame? = nil
local _crosshairStroke: UIStroke? = nil

local function ensureCrosshair()
	if _crosshairGui and _crosshairGui.Parent then
		return
	end
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "DBZ_AbilityCrosshair"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	gui.Parent = playerGui

	local ring = Instance.new("Frame")
	ring.Name = "Reticle"
	ring.Size = UDim2.fromOffset(30, 30)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = ring

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(68, 212, 255)
	stroke.Thickness = 2.0
	stroke.Transparency = 0.1
	stroke.Parent = ring

	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(5, 5)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	dot.BorderSizePixel = 0
	dot.Parent = ring
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = dot

	_crosshairGui = gui
	_crosshairRing = ring
	_crosshairStroke = stroke
end

local function applyLockVisualState()
	local lockedNow = _active and not _freeCursorMode and not _firingHold
	if lockedNow then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
		if _crosshairGui then
			_crosshairGui.Enabled = true
		end
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		if _crosshairGui then
			_crosshairGui.Enabled = false
		end
		if _freeCursorMode then
			_currentOffset = Vector3.zero
			FeedbackVFX.SetBaseCameraOffset(Vector3.zero)
			local cam = workspace.CurrentCamera
			if cam and math.abs(cam.FieldOfView - DEFAULT_FOV) > 0.2 then
				TweenService:Create(cam, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					FieldOfView = DEFAULT_FOV,
				}):Play()
			end
		end
	end
end

function AbilityAimCamera.IsFreeCursorMode(): boolean
	return _freeCursorMode
end

function AbilityAimCamera.ToggleFreeCursor(): boolean
	_freeCursorMode = not _freeCursorMode
	LocalPlayer:SetAttribute("KameFreeCursor", _freeCursorMode)
	applyLockVisualState()
	return _freeCursorMode
end

function AbilityAimCamera.GetAimDirection(hrp: BasePart): Vector3
	if _freeCursorMode then
		local shootDir = CursorAim.GetDirections(hrp)
		return shootDir
	end

	local cam = workspace.CurrentCamera
	if not cam then
		return hrp.CFrame.LookVector
	end

	local camOrigin = cam.CFrame.Position
	local camDir = cam.CFrame.LookVector
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	if LocalPlayer.Character then
		table.insert(exclude, LocalPlayer.Character)
	end
	local vfxFolder = workspace:FindFirstChild(GameConfig.Arena.VfxFolderName)
	if vfxFolder then
		table.insert(exclude, vfxFolder)
	end
	params.FilterDescendantsInstances = exclude

	local rayRes = workspace:Raycast(camOrigin, camDir * 480, params)
	local targetPoint = if rayRes then rayRes.Position else (camOrigin + camDir * 480)
	local muzzleOrigin = hrp.Position + Vector3.new(0, 0.5, 0)
	local toTarget = targetPoint - muzzleOrigin
	if toTarget.Magnitude > 1.5 then
		return toTarget.Unit
	end
	return camDir.Unit
end

function AbilityAimCamera.GetChargeFraction(): number
	if not _active or _firingHold then
		return 0
	end
	return math.clamp((os.clock() - _startedAt) / math.max(_maxChargeTime, 0.2), 0, 1)
end

function AbilityAimCamera.Begin(animController: any, soundController: any, character: Model, hrp: BasePart, maxChargeTime: number, color: Color3)
	AbilityAimCamera.End()
	ensureCrosshair()

	_active = true
	_firingHold = false
	_startedAt = os.clock()
	_maxChargeTime = maxChargeTime
	_animController = animController
	_soundController = soundController
	_trackedChar = character
	_currentOffset = Vector3.zero

	if _crosshairStroke then
		_crosshairStroke.Color = color
	end
	applyLockVisualState()

	_renderConn = RunService.RenderStepped:Connect(function(dt)
		local hum = character:FindFirstChildOfClass("Humanoid")
		if not _active or not character.Parent or not hrp.Parent or not hum or hum.Health <= 0 then
			AbilityAimCamera.End()
			return
		end
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end

		local frac = math.clamp((os.clock() - _startedAt) / math.max(_maxChargeTime, 0.2), 0, 1)
		if not _firingHold and _soundController then
			_soundController:UpdateLoopPitch(character, "KameCharge", 0.72 + frac * 1.15, 0.78 + frac * 0.55)
		end

		if not _freeCursorMode then
			if not _firingHold then
				UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
				local targetFov = DEFAULT_FOV - (DEFAULT_FOV - CHARGE_TARGET_FOV) * frac
				cam.FieldOfView += (targetFov - cam.FieldOfView) * math.clamp(dt * 8, 0.05, 1)
			end
			local lerpAlpha = math.clamp(dt * 12, 0.05, 1)
			_currentOffset = _currentOffset:Lerp(SHOULDER_OFFSET, lerpAlpha)
			FeedbackVFX.SetBaseCameraOffset(_currentOffset)

			if _crosshairRing then
				local sz = math.floor(34 - frac * 12 + math.sin(os.clock() * 20) * (1.5 * frac))
				_crosshairRing.Size = UDim2.fromOffset(sz, sz)
			end
		end

		-- En ambos modos todo el personaje apunta en 3D hacia la mira o hacia el cursor libre
		local aimDir = AbilityAimCamera.GetAimDirection(hrp)
		local flatAim = MathUtils.SafeFlatUnit(aimDir, hrp.CFrame.LookVector)
		hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flatAim)

		local pitchRad = math.asin(math.clamp(aimDir.Y, -0.82, 0.82))
		if _animController then
			_animController:SetAimPitch(character, pitchRad)
		end
	end)
end

function AbilityAimCamera.OnFireRecoil(chargeRatio: number)
	if not _active then
		return
	end
	_firingHold = true
	if not _freeCursorMode then
		local cam = workspace.CurrentCamera
		if cam then
			local kickFov = DEFAULT_FOV + (FIRE_RECOIL_FOV - DEFAULT_FOV) * (0.4 + chargeRatio * 0.6)
			TweenService:Create(cam, TweenInfo.new(0.10, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				FieldOfView = kickFov,
			}):Play()
		end
	end
	if _crosshairGui then
		_crosshairGui.Enabled = false
	end

	task.delay(0.46, function()
		if _firingHold then
			AbilityAimCamera.End()
		end
	end)
end

function AbilityAimCamera.End()
	_active = false
	_firingHold = false
	if _renderConn then
		_renderConn:Disconnect()
		_renderConn = nil
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	FeedbackVFX.SetBaseCameraOffset(Vector3.zero)
	if _crosshairGui then
		_crosshairGui.Enabled = false
	end
	if _animController and _trackedChar then
		_animController:SetAimPitch(_trackedChar, 0)
	end
	_soundController = nil
	_trackedChar = nil
	local cam = workspace.CurrentCamera
	if cam and math.abs(cam.FieldOfView - DEFAULT_FOV) > 0.2 then
		TweenService:Create(cam, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			FieldOfView = DEFAULT_FOV,
		}):Play()
	end
end

function AbilityAimCamera.IsActive(): boolean
	return _active
end

return AbilityAimCamera
