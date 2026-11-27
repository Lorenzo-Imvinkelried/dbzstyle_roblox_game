--!strict
-- ServerScriptService/Services/Destruction/PropRegistry.luau
-- Registro de objetos destructibles del mapa (Trees, Boulders, Mountains) y ciclo de regeneracion.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GameConfig"))

local PropRegistry = {}

export type PropKind = "Tree" | "Boulder" | "Mountain"

export type PropRecord = {
	Model: Model,
	Kind: PropKind,
	Position: Vector3,
	BoundsSize: Vector3,
	MainColor: Color3,
	BreakableParts: { BasePart },
	Destroyed: boolean,
	HitsTaken: number,
	CurrentHP: number,
	MaxHP: number,
}

local _all: { PropRecord } = {}
local _mountains: { PropRecord } = {}
local _byModel: { [Model]: PropRecord } = {}

local function setPartsBroken(parts: { BasePart }, broken: boolean)
	for _, part in ipairs(parts) do
		if part.Parent then
			part.Transparency = if broken then 1 else 0
			part.CanCollide = not broken
			part.CanQuery = not broken
		end
	end
end

local function registerFolder(folder: Instance?, kind: PropKind)
	if not folder then
		return
	end
	local maxMountainHP = GameConfig.Destruction.MountainMaxHP
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") then
			local bbCF, bbSize = child:GetBoundingBox()
			local firstPart = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
			if firstPart then
				local breakables: { BasePart } = {}
				for _, desc in ipairs(child:GetDescendants()) do
					if desc:IsA("BasePart") and not (kind == "Tree" and desc.Name == "Stump") then
						table.insert(breakables, desc)
					end
				end
				local rec: PropRecord = {
					Model = child,
					Kind = kind,
					Position = if kind == "Mountain" then bbCF.Position else firstPart.Position,
					BoundsSize = bbSize,
					MainColor = firstPart.Color,
					BreakableParts = breakables,
					Destroyed = false,
					HitsTaken = 0,
					CurrentHP = if kind == "Mountain" then maxMountainHP else 1,
					MaxHP = if kind == "Mountain" then maxMountainHP else 1,
				}
				table.insert(_all, rec)
				_byModel[child] = rec
				if kind == "Mountain" then
					table.insert(_mountains, rec)
				end
			end
		end
	end
end

function PropRegistry.ScanWorkspace()
	table.clear(_all)
	table.clear(_mountains)
	table.clear(_byModel)

	local cfg = GameConfig.Arena
	local arena = workspace:FindFirstChild(cfg.FolderName)
	local dest = arena and arena:FindFirstChild(cfg.DestructiblesFolderName)
	if not dest then
		return
	end
	registerFolder(dest:FindFirstChild(cfg.TreesFolderName), "Tree")
	registerFolder(dest:FindFirstChild(cfg.BouldersFolderName), "Boulder")
	registerFolder(dest:FindFirstChild(cfg.MountainsFolderName), "Mountain")
end

function PropRegistry.GetAll(): { PropRecord }
	return _all
end

function PropRegistry.GetMountains(): { PropRecord }
	return _mountains
end

function PropRegistry.GetByModel(model: Model?): PropRecord?
	return if model then _byModel[model] else nil
end

function PropRegistry.MarkBroken(record: PropRecord, regenDelay: number, onRegrown: (PropRecord) -> ())
	record.Destroyed = true
	record.HitsTaken = 0
	record.CurrentHP = 0
	setPartsBroken(record.BreakableParts, true)

	task.delay(regenDelay, function()
		if not record.Model.Parent then
			return
		end
		setPartsBroken(record.BreakableParts, false)
		record.Destroyed = false
		record.HitsTaken = 0
		record.CurrentHP = record.MaxHP
		onRegrown(record)
	end)
end

return PropRegistry
