const j = require("@devPackages/JestGlobals")
local createFakePlayer = require("../support/createFakePlayer")
local createFakePlayers = require("../support/createFakePlayers")
local createSignal = require("../support/createSignal")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const net = mockNet()
const services: { [string]: any } = {}
mockServices(services)

const ItemStatus = Enum.MarketplaceItemPurchaseStatus
const PromptStatus = Enum.MarketplaceBulkPurchasePromptStatus

type Result = { isDone: boolean, value: boolean? }

j.describe("promptPurchase", function()
	local promptPurchase: any
	local marketplace: any
	local player: any
	local ownedIds: { [number]: boolean }

	const function prompt(items: { any }, onPurchased: (() -> ())?): Result
		const result: Result = { isDone = false }
		task.spawn(function()
			result.value = promptPurchase(player, items, onPurchased)
			result.isDone = true
		end)
		return result
	end

	const function createItems(count: number): { any }
		const items = {}
		for id = 1, count do
			table.insert(items, {
				id = id,
				price = 10,
			})
		end
		return items
	end

	j.beforeEach(function()
		j.jest.resetModules()
		spyOnWarn()
		net.promptPurchase.fire.mockReset()
		net.reportPurchases.fire.mockReset()
		ownedIds = {}
		player = createFakePlayer(1)
		const function isOwned(_: any, _player: any, id: number): boolean
			return ownedIds[id] == true
		end
		marketplace = {
			PromptPurchaseFinished = createSignal(),
			PromptBundlePurchaseFinished = createSignal(),
			PromptBulkPurchaseFinished = createSignal(),
			PlayerOwnsAssetAsync = isOwned,
			PlayerOwnsBundleAsync = isOwned,
		}
		services.MarketplaceService = marketplace
		services.Players = createFakePlayers()
		promptPurchase = require("@src/utils/promptPurchase") :: any
		return nil
	end)

	j.it("returns true without prompting when nothing is left to buy", function()
		ownedIds[1] = true
		const offsaleItem = { id = 2 }
		j.expect(prompt({}).value).toBe(true)
		j.expect(prompt({ offsaleItem }).value).toBe(true)
		j.expect(prompt(createItems(1)).value).toBe(true)
		j.expect(net.promptPurchase.fire).never.toHaveBeenCalled()
	end)

	j.it("prompts for a free item", function()
		prompt({
			{
				id = 1,
				price = 0,
			},
		})
		j.expect(net.promptPurchase.fire).toHaveBeenCalledTimes(1)
	end)

	j.it("waits for its own prompt to close and reports the purchase", function()
		const result = prompt(createItems(1))
		marketplace.PromptPurchaseFinished:fire(createFakePlayer(2), 1, true)
		marketplace.PromptPurchaseFinished:fire(player, 99, true)
		marketplace.PromptBundlePurchaseFinished:fire(player, 1, true)
		j.expect(result.isDone).toBe(false)
		marketplace.PromptPurchaseFinished:fire(player, 1, true)
		j.expect(result.value).toBe(true)
		j.expect(net.reportPurchases.fire).toHaveBeenCalledTimes(1)
		j.expect(net.reportPurchases.fire).toHaveBeenCalledWith({
			purchasedItems = {
				{
					id = 1,
					itemType = "Asset",
				},
			},
		})
		j.expect(marketplace.PromptPurchaseFinished:getConnectionCount()).toBe(0)
	end)

	j.it("reports nothing bought when the prompt is cancelled", function()
		const result = prompt(createItems(1))
		marketplace.PromptPurchaseFinished:fire(player, 1, false)
		j.expect(result.value).toBe(false)
		j.expect(net.reportPurchases.fire).toHaveBeenCalledWith({ purchasedItems = {} })
	end)

	j.it("calls onPurchased only when something was bought", function()
		const onPurchased = j.jest.fn()
		prompt(createItems(1), onPurchased)
		marketplace.PromptPurchaseFinished:fire(player, 1, false)
		j.expect(onPurchased).never.toHaveBeenCalled()
		prompt(createItems(1), onPurchased)
		marketplace.PromptPurchaseFinished:fire(player, 1, true)
		j.expect(onPurchased).toHaveBeenCalledTimes(1)
	end)

	j.it("uses the bundle prompt for a bundle", function()
		const result = prompt({
			{
				id = 1,
				isBundle = true,
				price = 10,
			},
		})
		marketplace.PromptBundlePurchaseFinished:fire(player, 1, true)
		j.expect(result.value).toBe(true)
		j.expect(net.reportPurchases.fire.mock.calls[1][1].purchasedItems[1].itemType).toBe("Bundle")
	end)

	j.it("sends only unowned items, with where they were picked", function()
		ownedIds[1] = true
		const items = createItems(3)
		items[2].origin = { category = "home" }
		prompt(items)
		j.expect(net.promptPurchase.fire).toHaveBeenCalledWith({
			items = {
				{
					id = 2,
					isBundle = false,
					origin = { category = "home" },
				},
				{
					id = 3,
					isBundle = false,
				},
			},
		})
	end)

	j.it("returns false when the prompt can't be opened", function()
		net.promptPurchase.fire.mockImplementation(function()
			error("buffer overflow")
		end)
		const result = prompt(createItems(1))
		j.expect(result.value).toBe(false)
		j.expect(marketplace.PromptPurchaseFinished:getConnectionCount()).toBe(0)
	end)

	j.describe("in bulk", function()
		const function finish(status: any, items: { any }?)
			marketplace.PromptBulkPurchaseFinished:fire(player, status, { Items = items })
		end

		j.it("succeeds when every item is bought or already owned", function()
			const result = prompt(createItems(2))
			finish(PromptStatus.Completed, {
				{
					id = "1",
					type = Enum.MarketplaceProductType.AvatarAsset,
					status = ItemStatus.Success,
				},
				{
					id = "2",
					type = Enum.MarketplaceProductType.AvatarAsset,
					status = ItemStatus.AlreadyOwned,
				},
			})
			j.expect(result.value).toBe(true)
			j.expect(net.reportPurchases.fire).toHaveBeenCalledWith({
				purchasedItems = {
					{
						id = 1,
						itemType = "Asset",
					},
				},
			})
		end)

		j.it("fails when one item fails but still reports the rest", function()
			const onPurchased = j.jest.fn()
			const result = prompt(createItems(2), onPurchased)
			finish(PromptStatus.Completed, {
				{
					id = "1",
					type = Enum.MarketplaceProductType.AvatarBundle,
					status = ItemStatus.Success,
				},
				{
					id = "2",
					type = Enum.MarketplaceProductType.AvatarAsset,
					status = ItemStatus.InsufficientRobux,
				},
			})
			j.expect(result.value).toBe(false)
			j.expect(onPurchased).toHaveBeenCalledTimes(1)
			j.expect(net.reportPurchases.fire.mock.calls[1][1].purchasedItems).toEqual({
				{
					id = 1,
					itemType = "Bundle",
				},
			})
		end)

		j.it("fails when the prompt is aborted, even without results", function()
			const result = prompt(createItems(2))
			marketplace.PromptBulkPurchaseFinished:fire(player, PromptStatus.Aborted, nil)
			j.expect(result.value).toBe(false)
			j.expect(net.reportPurchases.fire).toHaveBeenCalledWith({ purchasedItems = {} })
		end)

		j.it("ignores other players' prompts", function()
			const result = prompt(createItems(2))
			marketplace.PromptBulkPurchaseFinished:fire(createFakePlayer(2), PromptStatus.Completed, { Items = {} })
			j.expect(result.isDone).toBe(false)
		end)

		j.it("doesn't report a bought item without a usable id", function()
			prompt(createItems(2))
			finish(PromptStatus.Completed, {
				{
					id = "abc",
					status = ItemStatus.Success,
				},
			})
			j.expect(net.reportPurchases.fire).toHaveBeenCalledWith({ purchasedItems = {} })
		end)

		j.it("prompts for exactly 20 items and can succeed", function()
			const result = prompt(createItems(20))
			j.expect(#net.promptPurchase.fire.mock.calls[1][1].items).toBe(20)
			finish(PromptStatus.Completed, {})
			j.expect(result.value).toBe(true)
		end)

		j.it("prompts for only the first 20 of more items, so it never succeeds", function()
			const result = prompt(createItems(21))
			j.expect(#net.promptPurchase.fire.mock.calls[1][1].items).toBe(20)
			finish(PromptStatus.Completed, {})
			j.expect(result.value).toBe(false)
		end)
	end)
end)
