--!strict
-- ServerScriptService/Services/Combat/AbilityLoadout.luau
-- Submodulo de habilidades: equipamiento y validacion de slots numericos [1..5].

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local AbilitiesData = require(Shared:WaitForChild("Config"):WaitForChild("AbilitiesData"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("MathUtils"))
local Types = require(Shared:WaitForChild("Utils"):WaitForChild("Types"))

local AbilityLoadout = {}

function AbilityLoadout.IsEquipped(player: Player, abilityId: string): boolean
	for slot = 1, AbilitiesData.MaxSlots do
		if player:GetAttribute("AbilitySlot_" .. tostring(slot)) == abilityId then
			return true
		end
	end
	return false
end

function AbilityLoadout.HandleEquip(services: Types.ServiceRegistry, player: Player, hrp: BasePart, payload: any)
	if typeof(payload) ~= "table" or typeof(payload.abilityId) ~= "string" then
		return
	end
	local ability = AbilitiesData.Get(payload.abilityId)
	if not ability then
		return
	end

	local stats = services.StatsService
	local poder = stats:GetStat(player, "Poder", 0)
	if poder < ability.MinPower then
		stats:SendPopup(player, {
			Text = string.format("Requiere Poder %s para %s", MathUtils.FormatNumber(ability.MinPower), ability.Name),
			Color = GameConfig.Colors.WarningGold,
			WorldPos = hrp.Position + Vector3.new(0, 2.4, 0),
			Big = false,
		})
		return
	end

	for i = 1, AbilitiesData.MaxSlots do
		local attr = "AbilitySlot_" .. tostring(i)
		if player:GetAttribute(attr) == ability.Id then
			player:SetAttribute(attr, "")
		end
	end

	local targetSlot: number? = nil
	if typeof(payload.slot) == "number" then
		local s = math.floor(payload.slot)
		if s >= 1 and s <= AbilitiesData.MaxSlots then
			targetSlot = s
		end
	end
	if not targetSlot then
		for i = 1, AbilitiesData.MaxSlots do
			local cur = player:GetAttribute("AbilitySlot_" .. tostring(i))
			if typeof(cur) ~= "string" or cur == "" then
				targetSlot = i
				break
			end
		end
	end
	local finalSlot = targetSlot or 1
	player:SetAttribute("AbilitySlot_" .. tostring(finalSlot), ability.Id)

	stats:SendPopup(player, {
		Text = string.format("%s equipada en [%d]", ability.Name, finalSlot),
		Color = ability.PrimaryColor,
		WorldPos = hrp.Position + Vector3.new(0, 2.4, 0),
		Big = false,
	})
end

function AbilityLoadout.HandleUnequip(player: Player, payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if typeof(payload.slot) == "number" then
		local s = math.floor(payload.slot)
		if s >= 1 and s <= AbilitiesData.MaxSlots then
			player:SetAttribute("AbilitySlot_" .. tostring(s), "")
		end
		return
	end
	if typeof(payload.abilityId) == "string" then
		for i = 1, AbilitiesData.MaxSlots do
			local attr = "AbilitySlot_" .. tostring(i)
			if player:GetAttribute(attr) == payload.abilityId then
				player:SetAttribute(attr, "")
			end
		end
	end
end

return AbilityLoadout
