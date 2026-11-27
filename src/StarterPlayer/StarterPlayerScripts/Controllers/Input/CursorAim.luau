--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/Input/CursorAim.luau
-- Apuntado 3D exacto hacia el cursor (compatible con cursor libre y Shift-Lock via ViewportPointToRay).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))

local CursorAim = {}

function CursorAim.GetDirections(hrp: BasePart): (Vector3, Vector3)
	local cam = workspace.CurrentCamera
	if not cam then
		local look = MathUtils.SafeFlatUnit(hrp.CFrame.LookVector, Vector3.new(0, 0, -1))
		return look, look
	end

	local mousePos = UserInputService:GetMouseLocation()
	local unitRay = cam:ViewportPointToRay(mousePos.X, mousePos.Y)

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

	local result = workspace:Raycast(unitRay.Origin, unitRay.Direction * 350, params)
	local aimPoint = if result then result.Position else unitRay.Origin + unitRay.Direction * 250

	local origin = hrp.Position + Vector3.new(0, 0.5, 0)
	local toPoint = aimPoint - origin
	local shootDir = if toPoint.Magnitude > 2.5 then toPoint.Unit else unitRay.Direction.Unit
	local flatDir = MathUtils.SafeFlatUnit(toPoint, MathUtils.SafeFlatUnit(unitRay.Direction, Vector3.new(0, 0, -1)))
	return shootDir, flatDir
end

return CursorAim
