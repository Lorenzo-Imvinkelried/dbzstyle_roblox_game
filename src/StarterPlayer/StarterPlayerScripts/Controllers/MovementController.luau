--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/MovementController.luau
-- Controlador de movilidad del personaje local (Dash Zanzoken ahora; listo para Vuelo / Doble Salto).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local FormsData = require(Shared:WaitForChild("Config"):WaitForChild("FormsData"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))

local FlightController = require(script.Parent:WaitForChild("Movement"):WaitForChild("FlightController"))

local MovementController = {}

local _controllers: Types.ControllerRegistry
local _trainActionEvent: RemoteEvent

function MovementController:ExecuteDash(character: Model, hrp: BasePart, humanoid: Humanoid, cursorDir: Vector3?)
	local moveCfg = GameConfig.Movement
	local flatMove = Vector3.new(humanoid.MoveDirection.X, 0, humanoid.MoveDirection.Z)
	local dashDir = if flatMove.Magnitude > 0.05
		then flatMove.Unit
		elseif cursorDir and cursorDir.Magnitude > 0.05 then MathUtils.SafeFlatUnit(cursorDir, Vector3.new(0, 0, -1))
		else MathUtils.SafeFlatUnit(hrp.CFrame.LookVector, Vector3.new(0, 0, -1))

	hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + dashDir)

	local baseAgi = (LocalPlayer:GetAttribute("Agilidad") :: number?) or GameConfig.InitialStats.Agilidad
	local activeFormId = LocalPlayer:GetAttribute("FormaActiva")
	local activeForm = if typeof(activeFormId) == "string" and activeFormId ~= "" then FormsData.ById[activeFormId] else nil
	local agi = if activeForm then math.floor(baseAgi * activeForm.DamageMult + 0.5) else baseAgi
	local dashSpeed = math.min(moveCfg.DashBaseSpeed + agi * moveCfg.DashSpeedPerAgility, moveCfg.DashMaxSpeed)

	local rootAtt = hrp:FindFirstChild("RootAttachment") :: Attachment?
	local tempAtt: Attachment? = nil
	if not rootAtt then
		local a = Instance.new("Attachment")
		a.Name = "DashTempAttachment"
		a.Parent = hrp
		rootAtt = a
		tempAtt = a
	end

	local lv = Instance.new("LinearVelocity")
	lv.Name = "ZanzokenVelocity"
	lv.Attachment0 = rootAtt
	if FlightController.IsFlying() then
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.VectorVelocity = Vector3.new(dashDir.X * dashSpeed, 0, dashDir.Z * dashSpeed)
	else
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		lv.PrimaryTangentAxis = Vector3.new(1, 0, 0)
		lv.SecondaryTangentAxis = Vector3.new(0, 0, 1)
		lv.PlaneVelocity = Vector2.new(dashDir.X * dashSpeed, dashDir.Z * dashSpeed)
	end
	lv.MaxForce = moveCfg.DashMaxForce
	lv.Parent = hrp

	local ghostColor = if activeForm then activeForm.PrimaryColor else GameConfig.Stats.Agilidad.Color
	for i = 0, moveCfg.DashAfterimageCount - 1 do
		task.delay(i * moveCfg.DashAfterimageInterval, function()
			if character.Parent then
				_controllers.VFXController:SpawnAfterimage(character, ghostColor)
			end
		end)
	end

	task.delay(moveCfg.DashDuration, function()
		if lv.Parent then
			lv:Destroy()
		end
		if tempAtt and tempAtt.Parent then
			tempAtt:Destroy()
		end
	end)

	_controllers.AnimationController:Play(character, "Dash")
	_controllers.VFXController:AddCameraShake(GameConfig.CameraShake.Dash)
end

function MovementController:OnSpacePressed()
	FlightController.OnSpacePressed(_controllers, _trainActionEvent)
end

function MovementController:ToggleFlight()
	FlightController.Toggle(_controllers, _trainActionEvent)
end

function MovementController:StopFlight(silent: boolean?)
	FlightController.Stop(_controllers, _trainActionEvent, silent)
end

function MovementController:IsFlying(): boolean
	return FlightController.IsFlying()
end

function MovementController:Init(controllers: Types.ControllerRegistry)
	_controllers = controllers
	_trainActionEvent = Network.GetEvent(GameConfig.Remotes.TrainAction)
end

function MovementController:Start()
	-- Vuelo libre gestionado por doble Espacio en FlightController
end

return MovementController
