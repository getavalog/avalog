local Players = game:GetService("Players")

local net = require("@net/server")
local constants = require("@src/constants")
local getProductInfo = require("@src/utils/getProductInfo")
local mapConcurrently = require("@src/utils/mapConcurrently")
local playerOwnsItem = require("@src/utils/playerOwnsItem")
local salesReporting = require("@src/cloud/salesReporting")

export type ItemOrigin = {
	category: string,
	subcategory: string,
	searchQuery: string,
	isFeatured: boolean,
}

export type PromptedItem = {
	id: number,
	isBundle: boolean,
	origin: ItemOrigin,
}

type PricedItem = {
	price: number,
	itemCategory: string,
}

type PendingSale = {
	id: number,
	isBundle: boolean,
	origin: ItemOrigin,
	price: number,
	itemCategory: string,
}

type TrackedPrompt = {
	pendingSales: { [string]: PendingSale },
	isReady: boolean,
	waitingThreads: { thread },
}

const OWNERSHIP_CONFIRMATION_DELAY_SECONDS = 1
const UNKNOWN_ITEM_CATEGORY = "Unknown"

const trackedPrompts: { [Player]: TrackedPrompt } = {}

local disconnectReportPurchases: (() -> ())? = nil
local playerRemovingConnection: RBXScriptConnection? = nil

const function getItemKey(id: number, isBundle: boolean): string
	return `{if isBundle then "Bundle" else "Asset"}{id}`
end

const function isWholeRobux(value: unknown): boolean
	return type(value) == "number" and value >= 0 and value % 1 == 0
end

const function getPlusDiscount(info: { [string]: any }): number
	if type(info.PriceDiscountDetails) ~= "table" then
		return 0
	end
	for _, discount in info.PriceDiscountDetails do
		if
			type(discount) == "table"
			and discount.Type == "RobloxPlusSubscription"
			and isWholeRobux(discount.AmountInRobux)
		then
			return discount.AmountInRobux
		end
	end
	return 0
end

--[[
The item's `Enum.AssetType` name, or `Enum.BundleType` name for bundles, from its product info.
]]
const function getItemCategory(info: { [string]: any }, isBundle: boolean): string
	const itemCategory = if isBundle
		then (if type(info.BundleType) == "string" then Enum.BundleType:FromName(info.BundleType) else nil)
		else (if type(info.AssetTypeId) == "number" then Enum.AssetType:FromValue(info.AssetTypeId) else nil)
	return if itemCategory ~= nil then itemCategory.Name else UNKNOWN_ITEM_CATEGORY
end

const function getPricedItem(player: Player, item: PromptedItem): PricedItem?
	const info = getProductInfo(item.id, if item.isBundle then Enum.InfoType.Bundle else Enum.InfoType.Asset)
	if info == nil then
		return nil
	end
	const collectibleDetails = info.CollectiblesItemDetails
	if
		info.IsLimited == true
		or info.IsLimitedUnique == true
		or (type(collectibleDetails) == "table" and collectibleDetails.IsLimited == true)
	then
		return nil
	end

	const basePrice = info.UserBasePriceInRobux
	if not isWholeRobux(basePrice) then
		return nil
	end
	return {
		price = if player.HasRobloxSubscription then math.max(basePrice - getPlusDiscount(info), 0) else basePrice,
		itemCategory = getItemCategory(info, item.isBundle),
	}
end

const function waitUntilReady(trackedPrompt: TrackedPrompt)
	if not trackedPrompt.isReady then
		table.insert(trackedPrompt.waitingThreads, coroutine.running())
		coroutine.yield()
	end
end

const function markReady(trackedPrompt: TrackedPrompt)
	trackedPrompt.isReady = true
	for _, thread in trackedPrompt.waitingThreads do
		task.spawn(thread)
	end
	table.clear(trackedPrompt.waitingThreads)
end

const function confirmSale(player: Player, sale: PendingSale)
	task.wait(OWNERSHIP_CONFIRMATION_DELAY_SECONDS)
	if not constants.cloud.isSaleOwnershipSpoofed and not playerOwnsItem(player, sale.id, sale.isBundle) then
		return
	end
	salesReporting.reportSale({
		itemId = tostring(sale.id),
		itemType = if sale.isBundle then "Bundle" else "Asset",
		itemCategory = sale.itemCategory,
		itemPrice = sale.price,
		category = sale.origin.category,
		subcategory = sale.origin.subcategory,
		searchQuery = sale.origin.searchQuery,
		isFeatured = sale.origin.isFeatured,
	})
end

const function onPurchasesReported(
	player: Player,
	report: { purchasedItems: { { id: number, itemType: "Asset" | "Bundle" } } }
)
	const trackedPrompt = trackedPrompts[player]
	if trackedPrompt == nil then
		return
	end
	trackedPrompts[player] = nil
	waitUntilReady(trackedPrompt)
	for _, item in report.purchasedItems do
		const key = getItemKey(item.id, item.itemType == "Bundle")
		const sale = trackedPrompt.pendingSales[key]
		if sale ~= nil then
			trackedPrompt.pendingSales[key] = nil
			task.spawn(confirmSale, player, sale)
		end
	end
end

const salesTracking = {}

function salesTracking.start()
	if disconnectReportPurchases ~= nil or not salesReporting.isStarted() then
		return
	end

	disconnectReportPurchases = net.reportPurchases.setCallback(onPurchasesReported)
	playerRemovingConnection = Players.PlayerRemoving:Connect(function(player)
		trackedPrompts[player] = nil
	end)
end

function salesTracking.destroy()
	if disconnectReportPurchases ~= nil then
		disconnectReportPurchases()
		disconnectReportPurchases = nil
	end
	if playerRemovingConnection ~= nil then
		playerRemovingConnection:Disconnect()
		playerRemovingConnection = nil
	end
	table.clear(trackedPrompts)
end

function salesTracking.trackPrompt(player: Player, items: { PromptedItem })
	if disconnectReportPurchases == nil then
		return
	end

	const trackedPrompt: TrackedPrompt = {
		pendingSales = {},
		isReady = false,
		waitingThreads = {},
	}
	trackedPrompts[player] = trackedPrompt

	task.spawn(function()
		const pricedItems = mapConcurrently(items, function(item)
			return getPricedItem(player, item)
		end)
		const pricedSales: { PendingSale } = {}
		for index, item in items do
			const pricedItem = pricedItems[index]
			if pricedItem ~= nil then
				table.insert(pricedSales, {
					id = item.id,
					isBundle = item.isBundle,
					origin = item.origin,
					price = pricedItem.price,
					itemCategory = pricedItem.itemCategory,
				})
			end
		end

		const owned = mapConcurrently(pricedSales, function(sale)
			return not constants.cloud.isSaleOwnershipSpoofed and playerOwnsItem(player, sale.id, sale.isBundle)
		end)
		for index, sale in pricedSales do
			if owned[index] == false then
				trackedPrompt.pendingSales[getItemKey(sale.id, sale.isBundle)] = sale
			end
		end
		markReady(trackedPrompt)
	end)
end

return salesTracking
