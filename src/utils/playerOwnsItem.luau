local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

-- Only owned results are cached, since a purchase can change the answer
const owned: { [Player]: { [string]: true } } = {}

--[[
Whether a player owns an asset or bundle. Yields. Returns false if the request fails.
]]
const function playerOwnsItem(player: Player, id: number, isBundle: boolean?): boolean
	const key = `{if isBundle then "Bundle" else "Asset"}{id}`
	local playerOwned = owned[player]
	if playerOwned ~= nil and playerOwned[key] then
		return true
	end

	const success, result = pcall(function()
		if isBundle then
			return MarketplaceService:PlayerOwnsBundleAsync(player, id)
		end
		return MarketplaceService:PlayerOwnsAssetAsync(player, id)
	end)
	if not success then
		warn(`Couldn't check ownership of {key}:`, result)
		return false
	end

	if result then
		if playerOwned == nil then
			playerOwned = {}
			owned[player] = playerOwned
		end
		playerOwned[key] = true
	end

	return result
end

Players.PlayerRemoving:Connect(function(player)
	owned[player] = nil
end)

return playerOwnsItem
