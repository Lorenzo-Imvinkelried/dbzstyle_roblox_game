--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/Movement/FlightController.luau
-- Sistema de vuelo libre DBZ activable con doble Espacio:
-- movimiento 3D relativo a camara (WASD + Espacio sube + Ctrl baja), inclinacion aerodinamica,
-- animaciones FlyHover/FlyForward, VFX de estela y convivencia limpia con combate y Kamehameha.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local FormsData = require(Shared:WaitForChild("Config"):WaitForChild("FormsData"))
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local InputFolder = script.Parent.Parent:WaitForChild("Input")
local AbilityAimCamera = require(InputFolder:WaitForChild("AbilityAimCamera"))
local HeldActions = require(InputFolder:WaitForChild("HeldActions"))

local FlightController = {}

local _flying = false
local _lastSpaceTap = 0
local _currentVel = Vector3.zero
local _currentFlightClip: string? = nil
local _trackedChar: Model? = nil
local _flightJanitor = Janitor.new()

local function getFlightColor(): Color3
	local activeId = LocalPlayer:GetAttribute("FormaActiva")
	if typeof(activeId) == "string" and activeId ~= "" then
		local form = FormsData.ById[activeId]
		if form then
			return form.PrimaryColor
		end
	end
	return GameConfig.Colors.KiCyan
end

local function computeFlightSpeed(): number
	local cfg = GameConfig.Flight
	local baseAgi = (LocalPlayer:GetAttribute("Agilidad") :: number?) or GameConfig.InitialStats.Agilidad
	local activeId = LocalPlayer:GetAttribute("FormaActiva")
	local activeForm = if typeof(activeId) == "string" and activeId ~= "" then FormsData.ById[activeId] else nil
	local effAgi = if activeForm then math.floor(baseAgi * activeForm.DamageMult + 0.5) else baseAgi

	local speed = math.min(cfg.BaseSpeed + effAgi * cfg.SpeedPerAgility, cfg.MaxBaseSpeed)
	if activeForm then
		speed = math.min(speed * cfg.FormSpeedMult + activeForm.SpeedBonus * 0.65, cfg.MaxTotalSpeed)
	end
	return speed
end

local function isActionHoverLocked(): boolean
	if AbilityAimCamera.IsActive() then
		return true
	end
	if HeldActions.IsHolding("KiCharge") or HeldActions.IsHolding("Pushup") then
		return true
	end
	if LocalPlayer:GetAttribute("KiChargeActivo") == true or LocalPlayer:GetAttribute("PushupActivo") == true then
		return true
	end
	return false
end

function FlightController.IsFlying(): boolean
	return _flying
end

function FlightController.Stop(controllers: Types.ControllerRegistry, trainActionEvent: RemoteEvent?, silent: boolean?)
	local wasFlying = _flying
	_flying = false
	_currentVel = Vector3.zero
	_flightJanitor:Cleanup()

	local char = _trackedChar or LocalPlayer.Character
	_trackedChar = nil
	if char and char.Parent then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.AutoRotate = true
		end
		if _currentFlightClip then
			controllers.AnimationController:Stop(char, _currentFlightClip)
		end
		controllers.VFXController:SetFlightTrail(char, false, nil)
		controllers.SoundController:SetLoop(char, "FlyLoop", nil)
	end
	_currentFlightClip = nil

	if wasFlying and not silent and trainActionEvent then
		trainActionEvent:FireServer("FlyStop")
	end
end

function FlightController.Start(controllers: Types.ControllerRegistry, trainActionEvent: RemoteEvent)
	if _flying then
		return
	end
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hrp or not hum or hum.Health <= 0 then
		return
	end

	local cfg = GameConfig.Flight
	_flying = true
	_trackedChar = char
	_currentFlightClip = nil
	_currentVel = Vector3.new(hrp.AssemblyLinearVelocity.X * 0.5, cfg.TakeoffBoostY, hrp.AssemblyLinearVelocity.Z * 0.5)
	_flightJanitor:Cleanup()

	local att = Instance.new("Attachment")
	att.Name = "DBZ_FlightAttachment"
	att.Parent = hrp
	_flightJanitor:Add(att)

	local linVel = Instance.new("LinearVelocity")
	linVel.Name = "DBZ_FlightVelocity"
	linVel.Attachment0 = att
	linVel.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	linVel.MaxForce = cfg.MaxForce
	linVel.VectorVelocity = _currentVel
	linVel.Parent = hrp
	_flightJanitor:Add(linVel)

	local alignOrient = Instance.new("AlignOrientation")
	alignOrient.Name = "DBZ_FlightOrientation"
	alignOrient.Attachment0 = att
	alignOrient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOrient.RigidityEnabled = false
	alignOrient.MaxTorque = 160000
	alignOrient.Responsiveness = cfg.OrientationResponsiveness
	alignOrient.CFrame = CFrame.lookAt(Vector3.zero, MathUtils.SafeFlatUnit(hrp.CFrame.LookVector, Vector3.new(0, 0, -1)))
	alignOrient.Parent = hrp
	_flightJanitor:Add(alignOrient)

	hum.AutoRotate = false
	hum:ChangeState(Enum.HumanoidStateType.Freefall)

	local col = getFlightColor()
	controllers.VFXController:SpawnFlightBurst(char, col)
	controllers.VFXController:SetFlightTrail(char, true, col)
	controllers.SoundController:PlayOnCharacter("FlyStart", char, 0.95)
	controllers.SoundController:SetLoop(char, "FlyLoop", "FlyLoop", 0.45, 0.82)
	trainActionEvent:FireServer("FlyStart")

	_flightJanitor:Add(hum.Died:Once(function()
		FlightController.Stop(controllers, trainActionEvent, true)
	end))

	_flightJanitor:Add(RunService.RenderStepped:Connect(function(dt: number)
		if not _flying or not char.Parent or not hrp.Parent or hum.Health <= 0 then
			FlightController.Stop(controllers, trainActionEvent, true)
			return
		end

		-- Si se ejecuta un Dash Zanzoken en el aire, cede velocidad durante el impulso
		local dashingNow = hrp:FindFirstChild("ZanzokenVelocity") ~= nil
		linVel.Enabled = not dashingNow

		local aimingAbility = AbilityAimCamera.IsActive()
		alignOrient.Enabled = not aimingAbility

		local cam = workspace.CurrentCamera
		local camCF = if cam then cam.CFrame else hrp.CFrame
		local maxSpeed = computeFlightSpeed()

		local inputDir = Vector3.zero
		if not isActionHoverLocked() then
			local f = (if UserInputService:IsKeyDown(Enum.KeyCode.W) then 1 else 0)
				- (if UserInputService:IsKeyDown(Enum.KeyCode.S) then 1 else 0)
			local r = (if UserInputService:IsKeyDown(Enum.KeyCode.D) then 1 else 0)
				- (if UserInputService:IsKeyDown(Enum.KeyCode.A) then 1 else 0)
			local u = (if UserInputService:IsKeyDown(Enum.KeyCode.Space) then 1 else 0)
				- (if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then 1 else 0)

			if f ~= 0 or r ~= 0 or u ~= 0 then
				inputDir = camCF.LookVector * f + camCF.RightVector * r + Vector3.new(0, u * cfg.VerticalSpeedRatio, 0)
			elseif hum.MoveDirection.Magnitude > 0.08 then
				inputDir = hum.MoveDirection
			end
		end

		local targetVel = if inputDir.Magnitude > 0.05 then inputDir.Unit * maxSpeed else Vector3.zero
		local rate = if targetVel.Magnitude > 1 then cfg.AccelRate else cfg.DecelRate
		_currentVel = _currentVel:Lerp(targetVel, math.clamp(dt * rate, 0.05, 1))
		linVel.VectorVelocity = _currentVel

		local flatCamLook = MathUtils.SafeFlatUnit(camCF.LookVector, hrp.CFrame.LookVector)
		local horizSpeed = Vector3.new(_currentVel.X, 0, _currentVel.Z).Magnitude
		local speedRatio = math.clamp(_currentVel.Magnitude / math.max(maxSpeed, 1), 0, 1)

		if not aimingAbility then
			if horizSpeed > 8 then
				local horizDir = Vector3.new(_currentVel.X, 0, _currentVel.Z).Unit
				local baseLook = CFrame.lookAt(Vector3.zero, horizDir)
				local pitchRatio = math.clamp(horizSpeed / math.max(maxSpeed, 1), 0, 1)
				local vertBias = math.clamp(_currentVel.Y / math.max(maxSpeed, 1), -0.7, 0.7) * 28
				local forwardPitch = -math.rad(cfg.MaxForwardPitchDeg * pitchRatio - vertBias)
				local sideDot = camCF.RightVector:Dot(horizDir)
				local bankRoll = -math.rad(cfg.MaxBankRollDeg * sideDot * pitchRatio)
				alignOrient.CFrame = baseLook * CFrame.Angles(forwardPitch, 0, bankRoll)
			else
				alignOrient.CFrame = CFrame.lookAt(Vector3.zero, flatCamLook)
			end
		end

		-- Solo aplica pose de vuelo si no hay un clip de combate/Ki/habilidad activo
		local activeClip = controllers.AnimationController:GetActiveClipName(char)
		local desiredClip = if horizSpeed > 14 and not isActionHoverLocked() then "FlyForward" else "FlyHover"
		if activeClip == nil or activeClip == "FlyHover" or activeClip == "FlyForward" then
			if activeClip ~= desiredClip then
				controllers.AnimationController:Play(char, desiredClip, 1.0)
				_currentFlightClip = desiredClip
			end
		end

		controllers.SoundController:UpdateLoopPitch(char, "FlyLoop", 0.78 + speedRatio * 0.95, 0.36 + speedRatio * 0.65)
	end))
end

function FlightController.Toggle(controllers: Types.ControllerRegistry, trainActionEvent: RemoteEvent)
	if _flying then
		FlightController.Stop(controllers, trainActionEvent, false)
	else
		FlightController.Start(controllers, trainActionEvent)
	end
end

function FlightController.OnSpacePressed(controllers: Types.ControllerRegistry, trainActionEvent: RemoteEvent)
	local now = os.clock()
	if (now - _lastSpaceTap) <= GameConfig.Flight.DoubleTapWindow then
		_lastSpaceTap = 0
		FlightController.Toggle(controllers, trainActionEvent)
	else
		_lastSpaceTap = now
	end
end

return FlightController
