local constants = require("@src/constants")
local promptPurchase = require("@src/utils/promptPurchase")
local avalogState = require("./avalogState")
local catalogState = require("./catalogState")

type Item = catalogState.Item
type ItemOrigin = promptPurchase.ItemOrigin

const originsByItemKey: { [string]: ItemOrigin } = {}

const function getItemKey(item: Item): string
	return `{if item.isBundle then "Bundle" else "Asset"}{item.id}`
end

--[[
Trims the query and cuts it to `constants.cloud.maxSearchQueryLength` characters. Returns "" for invalid UTF-8.
]]
const function cleanSearchQuery(query: string): string
	const trimmed = string.match(query, "^%s*(.-)%s*$") or ""
	const length = utf8.len(trimmed)
	if length == nil then
		return ""
	end
	if length <= constants.cloud.maxSearchQueryLength then
		return trimmed
	end
	const cutOffset = utf8.offset(trimmed, constants.cloud.maxSearchQueryLength + 1) :: number
	return string.sub(trimmed, 1, cutOffset - 1)
end

const itemOriginState = {}

--[[
Remembers where in the catalog the item was just picked, replacing where it was picked before. Sales of the item
report it. Outfits are skipped, since they aren't sold and their ids can match asset ids.
]]
function itemOriginState.record(item: Item)
	if item.isOutfit then
		return
	end
	const category = avalogState.category()
	const isHome = category == "home"
	originsByItemKey[getItemKey(item)] = {
		category = category,
		subcategory = (avalogState.subcategory :: () -> string?)() or "",
		searchQuery = if isHome then "" else cleanSearchQuery(avalogState.query()),
		isFeatured = isHome and catalogState.isFeatured(item),
	}
end

function itemOriginState.get(item: Item): ItemOrigin?
	return originsByItemKey[getItemKey(item)]
end

function itemOriginState.destroy(self: typeof(itemOriginState))
	table.clear(originsByItemKey)
end

return itemOriginState
