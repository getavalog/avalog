local cloud = require("@src/cloud")
local HumanoidDescriber = require("./HumanoidDescriber")

--[[
The cosmetics an avatar wears: its catalog-less ones, then those linked to a catalog asset it wears. Unknown ids are
skipped.
]]
const function getWornCosmetics(data: HumanoidDescriber.Data): { cloud.Cosmetic }
	const cosmetics: { cloud.Cosmetic } = {}
	for _, cosmeticId in data.cosmetics or {} do
		const cosmetic = cloud.getCosmetic(cosmeticId)
		if cosmetic ~= nil and cloud.linkedAssetId(cosmetic) == nil then
			table.insert(cosmetics, cosmetic)
		end
	end
	for _, assetId in HumanoidDescriber.listWornAssets(data) do
		const cosmetic = cloud.getLinkedCosmetic(assetId)
		if cosmetic ~= nil then
			table.insert(cosmetics, cosmetic)
		end
	end
	return cosmetics
end

return getWornCosmetics
