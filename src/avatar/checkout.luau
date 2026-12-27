local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local net = require("@net/server")
local salesTracking = require("@src/avatar/salesTracking")
local constants = require("@src/constants")

const MAX_ITEM_ID = 2 ^ 53
const PROMPT_COOLDOWN_SECONDS = 3
const HOME_SEARCH_CATEGORY_ID = "all"

const lastPromptTimes: { [Player]: number } = {}
const subcategoryIdsByCategoryId: { [string]: { [string]: true } } = {}

for _, category in constants.categories do
	const subcategoryIds: { [string]: true } = {}
	for _, subcategory in category.subcategories or {} do
		subcategoryIds[subcategory.id] = true
	end
	subcategoryIdsByCategoryId[category.id] = subcategoryIds
end
subcategoryIdsByCategoryId[HOME_SEARCH_CATEGORY_ID] = {}

local disconnectPurchase: (() -> ())? = nil
local playerRemovingConnection: RBXScriptConnection? = nil

const function isValidItemId(id: number): boolean
	return id == id and id > 0 and id < MAX_ITEM_ID and id % 1 == 0
end

const function isValidOrigin(origin: salesTracking.ItemOrigin): boolean
	const subcategoryIds = subcategoryIdsByCategoryId[origin.category]
	if subcategoryIds == nil then
		return false
	end
	if origin.subcategory ~= "" and not subcategoryIds[origin.subcategory] then
		return false
	end
	const searchQueryLength = utf8.len(origin.searchQuery)
	if searchQueryLength == nil or searchQueryLength > constants.cloud.maxSearchQueryLength then
		return false
	end
	return not origin.isFeatured or origin.category == "home"
end

const function parseOrigin(origin: salesTracking.ItemOrigin?): salesTracking.ItemOrigin
	if origin == nil or not isValidOrigin(origin) then
		return {
			category = "",
			subcategory = "",
			searchQuery = "",
			isFeatured = false,
		}
	end
	return {
		category = origin.category,
		subcategory = origin.subcategory,
		searchQuery = origin.searchQuery,
		isFeatured = origin.isFeatured,
	}
end

const function parseItems(
	requestedItems: { { id: number, isBundle: boolean, origin: salesTracking.ItemOrigin? } }
): { salesTracking.PromptedItem }?
	const items: { salesTracking.PromptedItem } = {}
	const seenKeys: { [string]: true } = {}
	for _, item in requestedItems do
		if not isValidItemId(item.id) then
			return nil
		end
		const key = `{if item.isBundle then "Bundle" else "Asset"}{item.id}`
		if seenKeys[key] then
			return nil
		end
		seenKeys[key] = true
		table.insert(items, {
			id = item.id,
			isBundle = item.isBundle,
			origin = parseOrigin(item.origin),
		})
	end
	return items
end

const function openPrompt(player: Player, items: { salesTracking.PromptedItem })
	if #items == 1 then
		const item = items[1]
		if item.isBundle then
			MarketplaceService:PromptBundlePurchase(player, item.id)
		else
			MarketplaceService:PromptPurchase(player, item.id)
		end
		return
	end

	const lineItems = {}
	for _, item in items do
		table.insert(lineItems, {
			Type = if item.isBundle
				then Enum.MarketplaceProductType.AvatarBundle
				else Enum.MarketplaceProductType.AvatarAsset,
			Id = tostring(item.id),
		})
	end
	MarketplaceService:PromptBulkPurchase(player, lineItems, {})
end

const checkout = {}

function checkout.start()
	if disconnectPurchase ~= nil then
		return
	end

	disconnectPurchase = net.promptPurchase.setCallback(function(player, request)
		const now = os.clock()
		const lastPromptTime = lastPromptTimes[player]
		if lastPromptTime ~= nil and now - lastPromptTime < PROMPT_COOLDOWN_SECONDS then
			return
		end
		const items = parseItems(request.items)
		if items == nil then
			return
		end
		lastPromptTimes[player] = now

		salesTracking.trackPrompt(player, items)
		const success, err = pcall(function()
			openPrompt(player, items)
		end)
		if not success then
			warn("Purchase prompt failed:", err)
		end
	end)
	playerRemovingConnection = Players.PlayerRemoving:Connect(function(player)
		lastPromptTimes[player] = nil
	end)
end

function checkout.destroy()
	if disconnectPurchase ~= nil then
		disconnectPurchase()
		disconnectPurchase = nil
	end
	if playerRemovingConnection ~= nil then
		playerRemovingConnection:Disconnect()
		playerRemovingConnection = nil
	end
	table.clear(lastPromptTimes)
end

return checkout
