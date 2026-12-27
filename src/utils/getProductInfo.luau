local MarketplaceService = game:GetService("MarketplaceService")

const cache: { [Enum.InfoType]: { [number]: { [string]: any } } } = {}

--[[
Fetches an item's product info, once per id and info type. Yields. Returns nil if the request fails.
]]
const function getProductInfo(id: number, infoType: Enum.InfoType): { [string]: any }?
	local typeCache = cache[infoType]
	if typeCache == nil then
		typeCache = {}
		cache[infoType] = typeCache
	end

	const cached = typeCache[id]
	if cached ~= nil then
		return cached
	end

	const success, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(id, infoType)
	end)
	if not success then
		warn(`Couldn't get product info for {infoType.Name} {id}:`, info)
		return nil
	end

	typeCache[id] = info
	return info
end

return getProductInfo
