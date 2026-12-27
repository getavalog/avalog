local MarketplaceService = game:GetService("MarketplaceService")

local net = require("@net/client")
local mapConcurrently = require("./mapConcurrently")
local playerOwnsItem = require("./playerOwnsItem")

const MAX_ITEMS = 20

export type ItemOrigin = {
	category: string,
	subcategory: string,
	searchQuery: string,
	isFeatured: boolean,
}

export type PurchasableItem = {
	id: number,
	isBundle: boolean?,
	price: number?,
	origin: ItemOrigin?,
}

type PromptedItem = {
	id: number,
	isBundle: boolean,
	origin: ItemOrigin?,
}

const function openServerPrompt(items: { PromptedItem })
	net.promptPurchase.fire({
		items = items,
	})
end

const function getItemType(isBundle: boolean): "Asset" | "Bundle"
	return if isBundle then "Bundle" else "Asset"
end

const function reportPurchases(purchasedItems: { { id: number, isBundle: boolean } }, onPurchased: (() -> ())?)
	const reportedItems = {}
	for _, item in purchasedItems do
		table.insert(reportedItems, {
			id = item.id,
			itemType = getItemType(item.isBundle),
		})
	end
	net.reportPurchases.fire({
		purchasedItems = reportedItems,
	})
	if #purchasedItems > 0 and onPurchased ~= nil then
		onPurchased()
	end
end

--[[
Opens a purchase prompt with `open` and yields until `finished` fires for it. `readResult` returns nil for events
that belong to another prompt, or whether everything in this one was bought. Returns false if the prompt can't open.
]]
const function waitForPrompt(finished: RBXScriptSignal, readResult: (...any) -> boolean?, open: () -> ()): boolean
	const thread = coroutine.running()
	local connection: RBXScriptConnection? = nil
	connection = finished:Connect(function(...)
		const result = readResult(...)
		if result ~= nil and connection ~= nil then
			connection:Disconnect()
			connection = nil
			task.spawn(thread, result)
		end
	end)

	const success, err = pcall(function()
		open()
	end)
	if not success then
		if connection ~= nil then
			connection:Disconnect()
		end
		warn("Purchase prompt failed:", err)
		return false
	end
	return coroutine.yield()
end

const function promptSingle(player: Player, item: PromptedItem, onPurchased: (() -> ())?): boolean
	const finished = if item.isBundle
		then MarketplaceService.PromptBundlePurchaseFinished
		else MarketplaceService.PromptPurchaseFinished
	return waitForPrompt(finished, function(promptedPlayer: Player, id: number, isPurchased: boolean)
		if promptedPlayer ~= player or id ~= item.id then
			return nil
		end
		reportPurchases(if isPurchased then { item } else {}, onPurchased)
		return isPurchased
	end, function()
		openServerPrompt({ item })
	end)
end

const function promptBulk(player: Player, items: { PromptedItem }, onPurchased: (() -> ())?): boolean
	return waitForPrompt(
		MarketplaceService.PromptBulkPurchaseFinished,
		function(promptedPlayer: Player, status: Enum.MarketplaceBulkPurchasePromptStatus, results: any)
			if promptedPlayer ~= player then
				return nil
			end
			const purchasedItems = {}
			local isEverythingOwned = status == Enum.MarketplaceBulkPurchasePromptStatus.Completed
			const resultItems = if type(results) == "table" and type(results.Items) == "table"
				then results.Items
				else {}
			for _, result in resultItems do
				const id = tonumber(result.id)
				if result.status == Enum.MarketplaceItemPurchaseStatus.Success and id ~= nil then
					table.insert(purchasedItems, {
						id = id,
						isBundle = result.type == Enum.MarketplaceProductType.AvatarBundle,
					})
				elseif result.status ~= Enum.MarketplaceItemPurchaseStatus.AlreadyOwned then
					isEverythingOwned = false
				end
			end
			reportPurchases(purchasedItems, onPurchased)
			return isEverythingOwned
		end,
		function()
			openServerPrompt(items)
		end
	)
end

--[[
Prompts the purchase of every item on sale that the player doesn't own, up to the first 20. The server opens the
prompt, so it can tell which sales came from Avalog. Client only. Yields until the prompt closes. Returns whether the
player now owns every item on sale, which is true straight away if they already did. Calls `onPurchased` if at least one
item was bought.

If the prompt fails to open on the server, this never returns.
]]
const function promptPurchase(player: Player, items: { PurchasableItem }, onPurchased: (() -> ())?): boolean
	const forSale: { PurchasableItem } = {}
	for _, item in items do
		if item.price ~= nil then
			table.insert(forSale, item)
		end
	end

	const owned = mapConcurrently(forSale, function(item)
		return playerOwnsItem(player, item.id, item.isBundle)
	end)
	const unowned: { PromptedItem } = {}
	local isTruncated = false
	for index, item in forSale do
		if owned[index] then
			continue
		end
		if #unowned == MAX_ITEMS then
			isTruncated = true
			break
		end
		table.insert(unowned, {
			id = item.id,
			isBundle = item.isBundle == true,
			origin = item.origin,
		})
	end

	if #unowned == 0 then
		return true
	end

	const isEverythingBought = if #unowned == 1
		then promptSingle(player, unowned[1], onPurchased)
		else promptBulk(player, unowned, onPurchased)
	return isEverythingBought and not isTruncated
end

return promptPurchase
