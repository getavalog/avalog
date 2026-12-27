const j = require("@devPackages/JestGlobals")
local createFakePlayer = require("../support/createFakePlayer")
local createFakePlayers = require("../support/createFakePlayers")
local createSignal = require("../support/createSignal")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const services: { [string]: any } = {}
mockServices(services)

local warnMock: any
j.beforeEach(function()
	j.jest.resetModules()
	table.clear(services)
	warnMock = spyOnWarn()
	services.MarketplaceService = {
		GetProductInfoAsync = j.jest.fn(),
		PlayerOwnsAssetAsync = j.jest.fn(),
		PlayerOwnsBundleAsync = j.jest.fn(),
	}
	services.Players = createFakePlayers()
	return nil
end)

const function failRequest()
	error("HTTP 429")
end

j.describe("getProductInfo", function()
	j.it("requests each id once per info type", function()
		const getProductInfo = require("@src/utils/getProductInfo")
		const request = services.MarketplaceService.GetProductInfoAsync
		request.mockImplementation(function(_, id, infoType)
			return { Name = `{infoType.Name}{id}` }
		end)
		j.expect(getProductInfo(1, Enum.InfoType.Asset)).toEqual({ Name = "Asset1" })
		j.expect(getProductInfo(1, Enum.InfoType.Asset)).toEqual({ Name = "Asset1" })
		j.expect(getProductInfo(1, Enum.InfoType.Bundle)).toEqual({ Name = "Bundle1" })
		j.expect(request).toHaveBeenCalledTimes(2)
	end)

	j.it("returns nil on failure and tries again next time", function()
		const getProductInfo = require("@src/utils/getProductInfo")
		const request = services.MarketplaceService.GetProductInfoAsync
		request.mockImplementationOnce(failRequest)
		request.mockReturnValue({ Name = "Hat" })
		j.expect(getProductInfo(1, Enum.InfoType.Asset)).toBeNil()
		j.expect(warnMock).toHaveBeenCalledTimes(1)
		j.expect(getProductInfo(1, Enum.InfoType.Asset)).toEqual({ Name = "Hat" })
	end)
end)

j.describe("getBundleAssets", function()
	const BUNDLE_ITEMS = {
		{
			Type = "Asset",
			Id = 11,
		},
		{
			Type = "UserOutfit",
			Id = 12,
		},
		{
			Type = "Asset",
			Id = 13,
		},
	}

	j.beforeEach(function()
		services.AssetService = {
			GetBundleDetailsAsync = j.jest.fn(function()
				return { Items = BUNDLE_ITEMS }
			end),
		}
		services.MarketplaceService.GetProductInfoAsync.mockReturnValue({
			AssetTypeId = Enum.AvatarAssetType.Hat.Value,
		})
		return nil
	end)

	j.it("lists only the bundle's assets and requests it once", function()
		const getBundleAssets = require("@src/utils/getBundleAssets")
		const assets = getBundleAssets(5)
		j.expect(assets).toEqual({
			{
				id = 11,
				assetType = Enum.AvatarAssetType.Hat,
			},
			{
				id = 13,
				assetType = Enum.AvatarAssetType.Hat,
			},
		})
		j.expect(getBundleAssets(5)).toBe(assets)
		j.expect(services.AssetService.GetBundleDetailsAsync).toHaveBeenCalledTimes(1)
	end)

	j.it("returns nil when the bundle request fails", function()
		const getBundleAssets = require("@src/utils/getBundleAssets")
		services.AssetService.GetBundleDetailsAsync.mockImplementationOnce(failRequest)
		j.expect(getBundleAssets(5)).toBeNil()
		j.expect(getBundleAssets(5)).toBeDefined()
	end)

	j.it("returns nil without caching when one asset's info fails", function()
		const getBundleAssets = require("@src/utils/getBundleAssets")
		services.MarketplaceService.GetProductInfoAsync.mockImplementationOnce(failRequest)
		j.expect(getBundleAssets(5)).toBeNil()
		j.expect(#(getBundleAssets(5) :: { any })).toBe(2)
	end)

	j.it("returns nil for an asset that isn't an avatar asset", function()
		const getBundleAssets = require("@src/utils/getBundleAssets")
		services.MarketplaceService.GetProductInfoAsync.mockReturnValue({
			AssetTypeId = Enum.AssetType.Audio.Value,
		})
		j.expect(getBundleAssets(5)).toBeNil()
	end)
end)

j.describe("playerOwnsItem", function()
	j.it("checks assets and bundles separately, even with the same id", function()
		const playerOwnsItem = require("@src/utils/playerOwnsItem")
		const player = createFakePlayer(1)
		services.MarketplaceService.PlayerOwnsAssetAsync.mockReturnValue(true)
		services.MarketplaceService.PlayerOwnsBundleAsync.mockReturnValue(false)
		j.expect(playerOwnsItem(player, 7)).toBe(true)
		j.expect(playerOwnsItem(player, 7, true)).toBe(false)
	end)

	j.it("remembers owned items but rechecks unowned ones", function()
		const playerOwnsItem = require("@src/utils/playerOwnsItem")
		const player = createFakePlayer(1)
		const request = services.MarketplaceService.PlayerOwnsAssetAsync
		request.mockReturnValueOnce(false)
		request.mockReturnValue(true)
		j.expect(playerOwnsItem(player, 7)).toBe(false)
		j.expect(playerOwnsItem(player, 7)).toBe(true)
		j.expect(playerOwnsItem(player, 7)).toBe(true)
		j.expect(request).toHaveBeenCalledTimes(2)
	end)

	j.it("doesn't share ownership between players", function()
		const playerOwnsItem = require("@src/utils/playerOwnsItem")
		const request = services.MarketplaceService.PlayerOwnsAssetAsync
		request.mockImplementation(function(_, player)
			return player.UserId == 1
		end)
		j.expect(playerOwnsItem(createFakePlayer(1), 7)).toBe(true)
		j.expect(playerOwnsItem(createFakePlayer(2), 7)).toBe(false)
	end)

	j.it("returns false when the request fails", function()
		const playerOwnsItem = require("@src/utils/playerOwnsItem")
		services.MarketplaceService.PlayerOwnsAssetAsync.mockImplementation(failRequest)
		j.expect(playerOwnsItem(createFakePlayer(1), 7)).toBe(false)
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)

	j.it("forgets a player who leaves", function()
		const playerOwnsItem = require("@src/utils/playerOwnsItem")
		const player = createFakePlayer(1)
		const request = services.MarketplaceService.PlayerOwnsAssetAsync
		request.mockReturnValue(true)
		playerOwnsItem(player, 7)
		services.Players.leave(player)
		playerOwnsItem(player, 7)
		j.expect(request).toHaveBeenCalledTimes(2)
	end)
end)

j.describe("playerIsInGroup", function()
	j.it("remembers members but rechecks everyone else", function()
		const playerIsInGroup = require("@src/utils/playerIsInGroup")
		const request = j.jest.fn()
		request.mockReturnValueOnce(false)
		request.mockReturnValue(true)
		const player = createFakePlayer(1, { IsInGroupAsync = request })
		j.expect(playerIsInGroup(player, 9)).toBe(false)
		j.expect(playerIsInGroup(player, 9)).toBe(true)
		j.expect(playerIsInGroup(player, 9)).toBe(true)
		j.expect(request).toHaveBeenCalledTimes(2)
	end)

	j.it("checks each group separately", function()
		const playerIsInGroup = require("@src/utils/playerIsInGroup")
		const player = createFakePlayer(1, {
			IsInGroupAsync = function(_, groupId)
				return groupId == 9
			end,
		})
		j.expect(playerIsInGroup(player, 9)).toBe(true)
		j.expect(playerIsInGroup(player, 10)).toBe(false)
	end)

	j.it("returns false when the request fails", function()
		const playerIsInGroup = require("@src/utils/playerIsInGroup")
		j.expect(playerIsInGroup(createFakePlayer(1, { IsInGroupAsync = failRequest }), 9)).toBe(false)
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)
end)

j.describe("getSavedAvatarDescription", function()
	j.it("requests the avatar every time", function()
		const getSavedAvatarDescription = require("@src/utils/getSavedAvatarDescription")
		const description = Instance.new("HumanoidDescription")
		const request = j.jest.fn(function()
			return description
		end)
		services.Players.GetHumanoidDescriptionFromUserIdAsync = request
		j.expect(getSavedAvatarDescription(1)).toBe(description)
		getSavedAvatarDescription(1)
		j.expect(request).toHaveBeenCalledTimes(2)
	end)

	j.it("returns nil when the request fails", function()
		const getSavedAvatarDescription = require("@src/utils/getSavedAvatarDescription")
		services.Players.GetHumanoidDescriptionFromUserIdAsync = failRequest
		j.expect(getSavedAvatarDescription(1)).toBeNil()
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)
end)

j.describe("getOutfitDescription", function()
	j.it("requests the outfit every time", function()
		const getOutfitDescription = require("@src/utils/getOutfitDescription")
		const description = Instance.new("HumanoidDescription")
		const request = j.jest.fn(function()
			return description
		end)
		services.Players.GetHumanoidDescriptionFromOutfitIdAsync = request
		j.expect(getOutfitDescription(7)).toBe(description)
		getOutfitDescription(7)
		j.expect(request).toHaveBeenCalledTimes(2)
		j.expect(request.mock.calls[1][2]).toBe(7)
	end)

	j.it("returns nil when the request fails", function()
		const getOutfitDescription = require("@src/utils/getOutfitDescription")
		services.Players.GetHumanoidDescriptionFromOutfitIdAsync = failRequest
		j.expect(getOutfitDescription(7)).toBeNil()
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)
end)

j.describe("requestInventoryAccess", function()
	local completed: any
	local prompt: any
	j.beforeEach(function()
		completed = createSignal()
		prompt = j.jest.fn()
		services.AvatarEditorService = {
			PromptAllowInventoryReadAccess = prompt,
			PromptAllowInventoryReadAccessCompleted = completed,
		}
		return nil
	end)

	j.it("prompts once for calls made together and gives them the same answer", function()
		const requestInventoryAccess = require("@src/utils/requestInventoryAccess")
		const answers: { boolean } = {}
		for _ = 1, 2 do
			task.spawn(function()
				table.insert(answers, requestInventoryAccess())
			end)
		end
		j.expect(answers).toEqual({})
		completed:fire(Enum.AvatarPromptResult.Success)
		j.expect(answers).toEqual({ true, true })
		j.expect(prompt).toHaveBeenCalledTimes(1)
		j.expect(requestInventoryAccess()).toBe(true)
		j.expect(prompt).toHaveBeenCalledTimes(1)
	end)

	j.it("remembers a refusal", function()
		const requestInventoryAccess = require("@src/utils/requestInventoryAccess")
		local answer: boolean? = nil
		task.spawn(function()
			answer = requestInventoryAccess()
		end)
		completed:fire(Enum.AvatarPromptResult.PermissionDenied)
		j.expect(answer).toBe(false)
		j.expect(requestInventoryAccess()).toBe(false)
		j.expect(prompt).toHaveBeenCalledTimes(1)
	end)

	j.it("returns false when the prompt fails and prompts again next time", function()
		const requestInventoryAccess = require("@src/utils/requestInventoryAccess")
		prompt.mockImplementationOnce(failRequest)
		j.expect(requestInventoryAccess()).toBe(false)
		task.spawn(requestInventoryAccess)
		j.expect(prompt).toHaveBeenCalledTimes(2)
	end)
end)

j.describe("searchCatalog", function()
	j.it("copies the options it knows into the search", function()
		const pages = {}
		const search = j.jest.fn(function()
			return pages
		end)
		services.AvatarEditorService = { SearchCatalog = search }
		const searchCatalog = require("@src/utils/searchCatalog")
		const options: any = {
			searchKeyword = "hat",
			minPrice = 5,
			maxPrice = 10,
			sortType = Enum.CatalogSortType.Bestselling,
			includeOffSale = true,
			creatorName = "Roblox",
			limit = 60,
			assetTypes = { Enum.AvatarAssetType.Hat },
			unknownOption = true,
		}
		j.expect(searchCatalog(options)).toBe(pages)
		const params = search.mock.calls[1][2]
		j.expect(params.SearchKeyword).toBe("hat")
		j.expect(params.MinPrice).toBe(5)
		j.expect(params.MaxPrice).toBe(10)
		j.expect(params.SortType).toBe(Enum.CatalogSortType.Bestselling)
		j.expect(params.IncludeOffSale).toBe(true)
		j.expect(params.CreatorName).toBe("Roblox")
		j.expect(params.Limit).toBe(60)
		j.expect(params.AssetTypes).toEqual({ Enum.AvatarAssetType.Hat })
	end)

	j.it("returns nil when the search fails", function()
		services.AvatarEditorService = { SearchCatalog = failRequest }
		const searchCatalog = require("@src/utils/searchCatalog")
		j.expect(searchCatalog({})).toBeNil()
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)
end)
