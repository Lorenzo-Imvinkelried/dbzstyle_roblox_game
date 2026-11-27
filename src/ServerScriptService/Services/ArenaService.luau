--!strict
-- ServerScriptService/Services/ArenaService.luau
-- Fachada de la Arena 3D: coordina los Dummies (DummyEntity) y la Zona de Gravedad (GravityZone).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))
local Network = require(ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Network"))

local ArenaSubfolder = script.Parent:WaitForChild("Arena")
local DummyEntity = require(ArenaSubfolder:WaitForChild("DummyEntity"))
local GravityZone = require(ArenaSubfolder:WaitForChild("GravityZone"))

local ArenaService = {}

local _dummies: { [Model]: DummyEntity.DummyObject } = {}
local _dummyHitEvent: RemoteEvent

function ArenaService:Init(_services: Types.ServiceRegistry)
	Network.EnsureServerRemotes()
	_dummyHitEvent = Network.GetEvent(GameConfig.Remotes.DummyHit)
end

function ArenaService:Start()
	local cfg = GameConfig.Arena
	local arena = workspace:FindFirstChild(cfg.FolderName)
	if not arena then
		arena = Instance.new("Folder")
		arena.Name = cfg.FolderName
		arena.Parent = workspace
	end

	local dummiesFolder = arena:FindFirstChild(cfg.DummiesFolderName)
	if not dummiesFolder then
		dummiesFolder = Instance.new("Folder")
		dummiesFolder.Name = cfg.DummiesFolderName
		dummiesFolder.Parent = arena
	end

	for _, spec in ipairs(GameConfig.Dummies) do
		local model = dummiesFolder:FindFirstChild(spec.Name)
		if not model or not model:IsA("Model") then
			model = DummyEntity.BuildModel(spec)
			model.Parent = dummiesFolder
		end
		local entity = DummyEntity.new(model :: Model, spec)
		if entity then
			_dummies[model :: Model] = entity
		end
	end

	GravityZone.Setup(arena)
end

function ArenaService:GetDummies(): { Model }
	local list: { Model } = {}
	for model in pairs(_dummies) do
		if model.Parent then
			table.insert(list, model)
		end
	end
	return list
end

function ArenaService:GetDummyBonusMultiplier(dummy: Model, playerPower: number?): (number, number)
	local entity = _dummies[dummy]
	if not entity then
		return GameConfig.Multipliers.DummyHitBonus, 0
	end
	local minP = entity.Spec.MinPower or 0
	if minP > 0 and (playerPower or 0) < minP then
		return GameConfig.Multipliers.DummyHitBonus, minP
	end
	return entity.Spec.BonusMult, 0
end

function ArenaService:IsPositionInGravityZone(position: Vector3): boolean
	return GravityZone.IsPositionInside(position)
end

function ArenaService:DamageDummy(dummy: Model, damage: number, hitDir: Vector3, attacker: Player, heavy: boolean): boolean
	local entity = _dummies[dummy]
	if not entity then
		return false
	end
	local applied = entity:ApplyDamage(damage, hitDir)
	if not applied then
		return false
	end

	local payload: Types.DummyHitPayload = {
		Position = entity.Torso.Position,
		Damage = math.floor(damage + 0.5),
		Heavy = heavy,
		AttackerUserId = attacker.UserId,
	}
	Network.FireNearby(_dummyHitEvent, entity.Torso.Position, GameConfig.Multiplayer.VfxNearRange, attacker, payload)
	return true
end

return ArenaService
