const j = require("@devPackages/JestGlobals")
local createFakePlayer = require("../support/createFakePlayer")
local createFakePlayers = require("../support/createFakePlayers")
local createFakeRunService = require("../support/createFakeRunService")
local createSignal = require("../support/createSignal")
local flushDeferred = require("../support/flushDeferred")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const net = mockNet()
const services: { [string]: any } = {}
mockServices(services)

local warnMock: any
local getProductInfo: any
j.beforeEach(function()
	j.jest.resetModules()
	warnMock = spyOnWarn()
	getProductInfo = j.jest.fn()
	services.RunService = createFakeRunService({ IsRunning = false })
	services.Players = createFakePlayers()
	services.MarketplaceService = { GetProductInfoAsync = getProductInfo }
	return nil
end)

const function failRequest()
	error("HTTP 500")
end

j.describe("itemInfoState", function()
	local itemInfoState: any
	j.beforeEach(function()
		itemInfoState = require("@src/state/itemInfoState")
		getProductInfo.mockReturnValue({
			Name = "Hat",
			AssetTypeId = Enum.AssetType.Hat.Value,
		})
		return nil
	end)

	j.it("returns the same placeholder until the info arrives", function()
		const placeholder = itemInfoState.item(5)
		j.expect(placeholder).toEqual({
			id = 5,
			name = "",
			creator = "",
		})
		j.expect(itemInfoState.item(5)).toBe(placeholder)
		flushDeferred()
		const item = itemInfoState.item(5)
		j.expect(item.name).toBe("Hat")
		j.expect(itemInfoState.item(5)).toBe(item)
		j.expect(getProductInfo).toHaveBeenCalledTimes(1)
	end)

	j.it("doesn't keep asking for an asset that can't be found", function()
		getProductInfo.mockImplementation(failRequest)
		for _ = 1, 3 do
			itemInfoState.item(5)
			flushDeferred()
		end
		j.expect(itemInfoState.item(5).name).toBe("")
		j.expect(getProductInfo).toHaveBeenCalledTimes(1)
	end)

	j.it("remembers catalog items but not bundles or catalog-less cosmetics", function()
		const hat = {
			id = 5,
			name = "Catalog hat",
			creator = "",
		}
		itemInfoState.remember(hat)
		j.expect(itemInfoState.item(5)).toBe(hat)
		itemInfoState.remember({
			id = 5,
			name = "Bundle",
			creator = "",
			isBundle = true,
		})
		itemInfoState.remember({
			id = 5,
			name = "Cosmetic",
			creator = "",
			cosmeticId = "wings",
		})
		j.expect(itemInfoState.item(5)).toBe(hat)
	end)

	j.it("doesn't replace an item remembered during the lookup", function()
		const hat = {
			id = 5,
			name = "Catalog hat",
			creator = "",
		}
		itemInfoState.item(5)
		itemInfoState.remember(hat)
		flushDeferred()
		j.expect(itemInfoState.item(5)).toBe(hat)
	end)

	j.it("resolves an asset type without a request, except for emotes", function()
		j.expect(itemInfoState.resolveAssetType({
			id = 5,
			assetType = Enum.AvatarAssetType.Pants,
		})).toBe(Enum.AvatarAssetType.Pants)
		j.expect(getProductInfo).never.toHaveBeenCalled()
		getProductInfo.mockReturnValue({ AssetTypeId = Enum.AssetType.EmoteAnimation.Value })
		j.expect(itemInfoState.resolveAssetType({
			id = 6,
			assetType = Enum.AvatarAssetType.EmoteAnimation,
		})).toBe(Enum.AvatarAssetType.EmoteAnimation)
		j.expect(getProductInfo).toHaveBeenCalledTimes(1)
	end)

	j.it("resolves nothing when the request fails", function()
		getProductInfo.mockImplementation(failRequest)
		j.expect(itemInfoState.resolveAssetType({ id = 5 })).toBeNil()
	end)
end)

j.describe("inspectState", function()
	j.it("closes the item whenever the search or menu changes", function()
		const inspectState: any = require("@src/state/inspectState")
		const avalogState: any = require("@src/state/avalogState")
		const changes: { () -> () } = {
			function()
				avalogState.setCategory("clothing")
			end,
			function()
				avalogState.setSubcategory("pants")
			end,
			function()
				avalogState.setQuery("blue")
			end,
			function()
				avalogState.setOpen(true)
			end,
			function()
				avalogState.setOpen(false)
			end,
			inspectState.close,
		}
		for _, change in changes do
			inspectState.inspect({ id = 5 })
			j.expect(inspectState.item()).toBeDefined()
			change()
			j.expect(inspectState.item()).toBeNil()
		end
	end)
end)

j.describe("itemOriginState", function()
	local itemOriginState: any
	local avalogState: any
	const ITEM = { id = 5 }

	j.beforeEach(function()
		avalogState = require("@src/state/avalogState")
		itemOriginState = require("@src/state/itemOriginState")
		return nil
	end)

	j.it("records where an item was last picked", function()
		j.expect(itemOriginState.get(ITEM)).toBeNil()
		avalogState.setCategory("clothing")
		avalogState.setSubcategory("pants")
		avalogState.setQuery("  blue jeans ")
		itemOriginState.record(ITEM)
		j.expect(itemOriginState.get({ id = 5 })).toEqual({
			category = "clothing",
			subcategory = "pants",
			searchQuery = "blue jeans",
			isFeatured = false,
		})
		avalogState.setCategory("body")
		itemOriginState.record(ITEM)
		j.expect(itemOriginState.get(ITEM).subcategory).toBe("")
	end)

	j.it("ignores outfits", function()
		itemOriginState.record({
			id = 5,
			isOutfit = true,
		})
		j.expect(itemOriginState.get(ITEM)).toBeNil()
	end)

	j.it("keeps a bundle apart from an asset with the same id", function()
		itemOriginState.record(ITEM)
		j.expect(itemOriginState.get({
			id = 5,
			isBundle = true,
		})).toBeNil()
	end)

	j.it("leaves out the query on Home, where it isn't used", function()
		avalogState.query("leftover")
		itemOriginState.record(ITEM)
		j.expect(itemOriginState.get(ITEM).searchQuery).toBe("")
	end)

	j.it("cuts long queries by characters and drops invalid text", function()
		avalogState.setCategory("clothing")
		avalogState.setQuery(string.rep("é", 101))
		itemOriginState.record(ITEM)
		j.expect(itemOriginState.get(ITEM).searchQuery).toBe(string.rep("é", 100))
		avalogState.setQuery("bad\255")
		itemOriginState.record(ITEM)
		j.expect(itemOriginState.get(ITEM).searchQuery).toBe("")
		avalogState.setQuery("   ")
		itemOriginState.record(ITEM)
		j.expect(itemOriginState.get(ITEM).searchQuery).toBe("")
	end)

	j.it("forgets everything when destroyed", function()
		itemOriginState.record(ITEM)
		itemOriginState:destroy()
		j.expect(itemOriginState.get(ITEM)).toBeNil()
	end)
end)

j.describe("groupState", function()
	local groupState: any
	local promptJoin: any
	local isInGroup: any

	j.beforeEach(function()
		promptJoin = j.jest.fn()
		isInGroup = j.jest.fn()
		services.GroupService = { PromptJoinAsync = promptJoin }
		groupState = require("@src/state/groupState")
		return nil
	end)

	j.it("checks membership once in the background", function()
		isInGroup.mockReturnValue(false)
		services.Players.LocalPlayer = createFakePlayer(1, { IsInGroupAsync = isInGroup })
		j.expect(groupState.isMember(9)).toBeNil()
		j.expect(groupState.isMember(9)).toBeNil()
		flushDeferred()
		j.expect(groupState.isMember(9)).toBe(false)
		j.expect(isInGroup).toHaveBeenCalledTimes(1)
	end)

	j.it("stays unknown without a player", function()
		groupState.isMember(9)
		flushDeferred()
		j.expect(groupState.isMember(9)).toBeNil()
	end)

	j.it("becomes a member only after joining", function()
		const results: { [Enum.GroupMembershipStatus]: boolean } = {
			[Enum.GroupMembershipStatus.None] = false,
			[Enum.GroupMembershipStatus.JoinRequestPending] = false,
			[Enum.GroupMembershipStatus.Joined] = true,
			[Enum.GroupMembershipStatus.AlreadyMember] = true,
		}
		local groupId = 0
		for status, isMember in results do
			groupId += 1
			promptJoin.mockReturnValueOnce(status)
			j.expect(groupState.join(groupId)).toBe(isMember)
			j.expect(groupState.isMember(groupId) == true).toBe(isMember)
		end
	end)

	j.it("returns false when the prompt fails", function()
		promptJoin.mockImplementation(failRequest)
		j.expect(groupState.join(9)).toBe(false)
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)
end)

j.describe("topbarState", function()
	local changed: any
	local insetAreas: { [Enum.ScreenInsets]: Rect }
	j.beforeEach(function()
		changed = createSignal()
		insetAreas = {
			[Enum.ScreenInsets.None] = Rect.new(-59, -58, 792, 334),
			[Enum.ScreenInsets.DeviceSafeInsets] = Rect.new(0, -58, 733, 334),
		}
		services.RunService = createFakeRunService({ IsRunning = true })
		services.GuiService = {
			TopbarInset = Rect.new(164, 0, 733, 58),
			GetPropertyChangedSignal = function()
				return changed
			end,
			GetInsetArea = function(_, screenInsets: Enum.ScreenInsets)
				return insetAreas[screenInsets]
			end,
		}
		return nil
	end)

	j.it("adds the notch above the topbar after rotating to portrait, until destroyed", function()
		const topbarState: any = require("@src/state/topbarState")
		j.expect(topbarState.inset()).toBe(Vector2.new(792, 58))
		insetAreas[Enum.ScreenInsets.None] = Rect.new(0, -117, 391, 734)
		insetAreas[Enum.ScreenInsets.DeviceSafeInsets] = Rect.new(0, -58, 391, 700)
		services.GuiService.TopbarInset = Rect.new(164, 0, 391, 58)
		changed:fire()
		j.expect(topbarState.inset()).toBe(Vector2.new(391, 117))
		topbarState:destroy()
		j.expect(changed:getConnectionCount()).toBe(0)
	end)

	j.it("has no inset in stories", function()
		services.RunService = createFakeRunService({ IsRunning = false })
		const topbarState: any = require("@src/state/topbarState")
		j.expect(topbarState.inset()).toBe(Vector2.zero)
		topbarState:destroy()
	end)
end)

j.describe("appConfigState", function()
	const function createAppConfig(latestVersion: string): any
		return {
			latestVersion = latestVersion,
			featuredItems = {},
			cosmeticItems = {},
		}
	end

	j.beforeEach(function()
		net.getAppConfig.call.mockReset()
		return nil
	end)

	j.it("stores the config, and fetches it again when it changes", function()
		net.getAppConfig.call.mockReturnValueOnce(createAppConfig("1.0.0"))
		net.getAppConfig.call.mockReturnValueOnce(createAppConfig("2.0.0"))
		const cloud: any = require("@src/cloud")
		const appConfigState: any = require("@src/state/appConfigState")
		j.expect(cloud.getAppConfig().latestVersion).toBe("1.0.0")
		net.callbacks.appConfigUpdated()
		j.expect(cloud.getAppConfig().latestVersion).toBe("2.0.0")
		appConfigState:destroy()
		j.expect(net.callbacks.appConfigUpdated).toBeNil()
	end)

	j.it("keeps the current config when the server has none or the call fails", function()
		net.getAppConfig.call.mockReturnValueOnce(createAppConfig("1.0.0"))
		const cloud: any = require("@src/cloud")
		const _appConfigState: any = require("@src/state/appConfigState")
		net.getAppConfig.call.mockReturnValueOnce(nil)
		net.callbacks.appConfigUpdated()
		net.getAppConfig.call.mockImplementationOnce(failRequest)
		net.callbacks.appConfigUpdated()
		j.expect(cloud.getAppConfig().latestVersion).toBe("1.0.0")
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)

	j.it("drops a response that arrives after a newer one", function()
		net.getAppConfig.call.mockImplementationOnce(function()
			task.wait(0.1)
			return createAppConfig("1.0.0")
		end)
		const cloud: any = require("@src/cloud")
		const _appConfigState: any = require("@src/state/appConfigState")
		net.getAppConfig.call.mockReturnValueOnce(createAppConfig("2.0.0"))
		net.callbacks.appConfigUpdated()
		task.wait(0.2)
		j.expect(cloud.getAppConfig().latestVersion).toBe("2.0.0")
	end)
end)

j.describe("permissionsState", function()
	const function createPermissions(isHttpOn: boolean): any
		return {
			http = isHttpOn,
			thirdPartyAssets = true,
			canVerifyThirdPartyAssets = true,
			studioDataStores = true,
			unsandboxed = true,
		}
	end

	j.beforeEach(function()
		net.getPermissions.call.mockReset()
		return nil
	end)

	j.it("stores the permissions and refreshes them when told to", function()
		net.getPermissions.call.mockReturnValueOnce(createPermissions(false))
		net.getPermissions.call.mockReturnValueOnce(createPermissions(true))
		const permissions: any = require("@src/permissions")
		const permissionsState: any = require("@src/state/permissionsState")
		j.expect(permissions.get().http).toBe(false)
		net.callbacks.permissionsUpdated()
		j.expect(permissions.get().http).toBe(true)
		permissionsState:destroy()
		j.expect(net.callbacks.permissionsUpdated).toBeNil()
	end)

	j.it("doesn't block the menu when the call fails", function()
		net.getPermissions.call.mockImplementation(failRequest)
		const permissions: any = require("@src/permissions")
		const _permissionsState: any = require("@src/state/permissionsState")
		j.expect(permissions.isMissingAny(permissions.get())).toBe(false)
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)
end)
