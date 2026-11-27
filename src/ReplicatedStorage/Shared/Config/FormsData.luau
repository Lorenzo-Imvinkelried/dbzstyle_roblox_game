--!strict
-- ReplicatedStorage/Shared/Config/FormsData.luau
-- Indice central de las 100 Transformaciones (10 Tiers) construidas desde Config/Forms/*.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Types"))

local FormsFolder = script.Parent:WaitForChild("Forms")
local FormFactory = require(FormsFolder:WaitForChild("FormFactory"))
local Tiers1To5 = require(FormsFolder:WaitForChild("FormsTiers1To5"))
local Tiers6To10 = require(FormsFolder:WaitForChild("FormsTiers6To10"))

local FormsData = {}

export type TierMeta = {
	Tier: number,
	Name: string,
	StartIndex: number,
	EndIndex: number,
}

FormsData.DefaultFormId = "Kaioken"
FormsData.List = {} :: { Types.FormDef }
FormsData.Order = {} :: { string }
FormsData.ById = {} :: { [string]: Types.FormDef }
FormsData.Tiers = {} :: { TierMeta }

local function registerTierBlocks(blocks: { any })
	for _, block in ipairs(blocks) do
		local startIdx = #FormsData.List + 1
		for _, rawEntry in ipairs(block.Forms) do
			local idx = #FormsData.List + 1
			local form = FormFactory.BuildForm(idx, block.Tier, block.Name, rawEntry)
			table.insert(FormsData.List, form)
			table.insert(FormsData.Order, form.Id)
			FormsData.ById[form.Id] = form
		end
		table.insert(FormsData.Tiers, {
			Tier = block.Tier,
			Name = block.Name,
			StartIndex = startIdx,
			EndIndex = #FormsData.List,
		})
	end
end

registerTierBlocks(Tiers1To5)
registerTierBlocks(Tiers6To10)

function FormsData.Get(formId: string?): Types.FormDef
	if formId and FormsData.ById[formId] then
		return FormsData.ById[formId]
	end
	return FormsData.ById[FormsData.DefaultFormId]
end

function FormsData.GetBestUnlocked(powerLevel: number): Types.FormDef
	local best = FormsData.List[1]
	for _, form in ipairs(FormsData.List) do
		if powerLevel >= form.MinPower then
			best = form
		else
			break
		end
	end
	return best
end

return FormsData
