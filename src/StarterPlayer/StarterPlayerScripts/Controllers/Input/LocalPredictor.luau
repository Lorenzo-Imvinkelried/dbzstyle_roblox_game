--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/Input/LocalPredictor.luau
-- Estabilizacion inmediata en cliente al cargar Ki [C] (frena inercia y bloquea rebotes
-- mientras el mundo voxel se excava bajo los pies) y lectura de PowerScale local.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local LocalPredictor = {}

local _stabilizeConn: RBXScriptConnection? = nil

function LocalPredictor.GetLocalPowerScale(): number
	local eff = LocalPlayer:GetAttribute("PoderEfectivo")
	local base = LocalPlayer:GetAttribute("Poder")
	local poder = if typeof(eff) == "number" then eff elseif typeof(base) == "number" then base else 10
	return MathUtils.ComputePowerScale(poder)
end

function LocalPredictor.PredictGroundSlam(_controllers: Types.ControllerRegistry, _hrp: BasePart, _flatAim: Vector3): boolean
	return false
end

function LocalPredictor.PredictKiCharge(controllers: Types.ControllerRegistry, hrp: BasePart): (boolean, string?, number)
	local activeId = LocalPlayer:GetAttribute("FormaActiva")
	local formStr = if typeof(activeId) == "string" and activeId ~= "" then activeId else nil
	local pScale = LocalPredictor.GetLocalPowerScale()

	-- Frena inercia horizontal y evita cualquier impulso/salto no deseado al excavar el suelo con tu propio Ki
	local isFlying = controllers.MovementController:IsFlying()
	local vel = hrp.AssemblyLinearVelocity
	hrp.AssemblyLinearVelocity = if isFlying then Vector3.zero else Vector3.new(0, math.min(vel.Y, 0), 0)

	if _stabilizeConn then
		_stabilizeConn:Disconnect()
		_stabilizeConn = nil
	end
	local endTime = os.clock() + 0.35
	_stabilizeConn = RunService.Heartbeat:Connect(function()
		if os.clock() > endTime or not hrp.Parent then
			if _stabilizeConn then
				_stabilizeConn:Disconnect()
				_stabilizeConn = nil
			end
			return
		end
		local v = hrp.AssemblyLinearVelocity
		if v.Y > 1.5 or math.abs(v.X) > 2 or math.abs(v.Z) > 2 then
			hrp.AssemblyLinearVelocity = Vector3.new(0, math.min(v.Y, 0), 0)
		end
	end)

	return false, formStr, pScale
end

function LocalPredictor.PredictTransform(_controllers: Types.ControllerRegistry, _hrp: BasePart?): boolean
	return false
end

return LocalPredictor
