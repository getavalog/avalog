local HttpService = game:GetService("HttpService")

local constants = require("@src/constants")
local isAnalyticsEnabled = require("@src/cloud/isAnalyticsEnabled")

export type Sale = {
	itemId: string,
	itemType: "Asset" | "Bundle",
	itemCategory: string,
	itemPrice: number,
	category: string,
	subcategory: string,
	searchQuery: string,
	isFeatured: boolean,
}

const SALES_PATH = "/api/sales"

local isStarted = false

const function post(sale: Sale)
	const body = HttpService:JSONEncode({
		avalogVersion = constants.currentVersion,
		experienceId = tostring(game.GameId),
		jobId = game.JobId,
		itemId = sale.itemId,
		itemType = sale.itemType,
		itemCategory = sale.itemCategory,
		itemPrice = sale.itemPrice,
		category = sale.category,
		subcategory = sale.subcategory,
		searchQuery = sale.searchQuery,
		isFeatured = sale.isFeatured,
	})
	const success, result = pcall(function()
		return HttpService:PostAsync(
			constants.cloud.baseUrl .. SALES_PATH,
			body,
			Enum.HttpContentType.ApplicationJson,
			false
		)
	end)
	if not success then
		warn("Couldn't send Avalog item sale:", result)
	end
end

const salesReporting = {}

function salesReporting.start()
	if not isAnalyticsEnabled() then
		return
	end
	isStarted = true
end

function salesReporting.destroy()
	isStarted = false
end

function salesReporting.isStarted(): boolean
	return isStarted
end

function salesReporting.reportSale(sale: Sale)
	if isStarted then
		task.spawn(post, sale)
	end
end

return salesReporting
