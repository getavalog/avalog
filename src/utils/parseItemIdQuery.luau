export type ItemIdQuery = {
	id: number,
	includesAssets: boolean,
	includesBundles: boolean,
	isLink: boolean,
}

const MAX_ID_DIGITS = 15

const function toId(digits: string?): number?
	if digits == nil or #digits > MAX_ID_DIGITS then
		return nil
	end
	const id = tonumber(digits)
	return if id ~= nil and id > 0 then id else nil
end

--[[
Reads an item id from a search query: a plain id, which could be an asset's or a bundle's, or a catalog or bundle link.
Nil for anything else.
]]
const function parseItemIdQuery(query: string): ItemIdQuery?
	const plainId = toId(string.match(query, "^%s*(%d+)%s*$"))
	if plainId ~= nil then
		return {
			id = plainId,
			includesAssets = true,
			includesBundles = true,
			isLink = false,
		}
	end

	const link = string.match(query, "^%s*(%S+)%s*$")
	if link == nil then
		return nil
	end

	const assetId = toId(string.match(link, "/catalog/(%d+)"))
	const bundleId = toId(string.match(link, "/bundles/(%d+)"))
	const id = assetId or bundleId
	if id == nil then
		return nil
	end
	return {
		id = id,
		includesAssets = assetId ~= nil,
		includesBundles = assetId == nil,
		isLink = true,
	}
end

return parseItemIdQuery
