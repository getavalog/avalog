local v = require("@packages/vide")
local getProductInfo = require("@src/utils/getProductInfo")
local catalogState = require("./catalogState")

type Item = catalogState.Item

-- Asset info by id, kept as the same tables so lists of items (like the reel) don't rebuild unchanged buttons
const knownItems = v.source({}) :: v.Source<{ [number]: Item }>
-- Shown until an asset's info arrives
const placeholderItems: { [number]: Item } = {}
const lookingUp: { [number]: true } = {}

const itemInfoState = {}

--[[
Keeps a catalog item's info, so assets worn from the catalog don't need looking up. Bundles are ignored, since
their ids can match asset ids.
]]
function itemInfoState.remember(item: Item)
	if item.isBundle or item.cosmeticId ~= nil or knownItems()[item.id] == item then
		return
	end

	const items = table.clone(knownItems())
	items[item.id] = item
	knownItems(items)
end

const function lookUp(assetId: number)
	if lookingUp[assetId] then
		return
	end

	-- Left set after a failure, so a missing asset isn't requested again every time it's read
	lookingUp[assetId] = true
	-- Deferred because a cached result doesn't yield, and would otherwise write knownItems while a derive reads it
	task.defer(function()
		const info = getProductInfo(assetId, Enum.InfoType.Asset)
		if info ~= nil and knownItems()[assetId] == nil then
			itemInfoState.remember(catalogState.itemFromProductInfo(assetId, info))
		end
	end)
end

--[[
An asset's info, reactively. Until it's known, returns a placeholder with only the id, and looks the info up in the
background.
]]
function itemInfoState.item(assetId: number): Item
	const known = knownItems()[assetId]
	if known ~= nil then
		return known
	end

	lookUp(assetId)
	local placeholder = placeholderItems[assetId]
	if placeholder == nil then
		placeholder = {
			id = assetId,
			name = "",
			creator = "",
		} :: Item
		placeholderItems[assetId] = placeholder
	end
	return placeholder
end

--[[
Finds an asset's type, from the catalog or its product info. Also loads the product info that equipping an emote
needs, so `HumanoidDescriber` finds it cached. Yields.
]]
function itemInfoState.resolveAssetType(item: Item): Enum.AvatarAssetType?
	if item.assetType ~= nil and item.assetType ~= Enum.AvatarAssetType.EmoteAnimation then
		return item.assetType
	end

	const info = getProductInfo(item.id, Enum.InfoType.Asset)
	return if info ~= nil then Enum.AvatarAssetType:FromValue(info.AssetTypeId) else nil
end

return itemInfoState
