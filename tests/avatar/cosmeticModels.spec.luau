const j = require("@devPackages/JestGlobals")
local createAvatarData = require("../support/createAvatarData")
local createFakePlayer = require("../support/createFakePlayer")
local createFakePlayers = require("../support/createFakePlayers")
local createFakeRunService = require("../support/createFakeRunService")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const net = mockNet()
const services: { [string]: any } = {}
mockServices(services)

j.describe("cosmeticModels", function()
	local cloud: any
	local cosmeticModels: any
	local loadAsset: any
	local ownedIds: { [number]: boolean }

	const function createModel(): Model
		const model = Instance.new("Model")
		const accessory = Instance.new("Accessory")
		accessory.Parent = model
		return model
	end

	const function getFolder(): Folder
		return services.ReplicatedStorage:FindFirstChild("AvalogCosmetics")
	end

	j.beforeEach(function()
		j.jest.resetModules()
		j.jest.useFakeTimers()
		spyOnWarn()
		ownedIds = {}
		loadAsset = j.jest.fn(createModel)
		services.AssetService = { LoadAssetAsync = loadAsset }
		services.ReplicatedStorage = Instance.new("Folder")
		services.Players = createFakePlayers()
		services.RunService = createFakeRunService()
		services.MarketplaceService = {
			PlayerOwnsAssetAsync = function(_, _player, id)
				return ownedIds[id] == true
			end,
		}
		const config: any = require("@src/config")
		config.groupCosmetic.groupId = 463515448
		cloud = require("@src/cloud") :: any
		cloud.setAppConfig({
			latestVersion = "1.0.0",
			shownCosmetics = {},
			featuredItems = {},
			cosmeticItems = {
				{
					id = "wings",
					modelId = "1",
				},
				{
					id = "linked",
					modelId = "2",
					itemId = "50",
				},
				{
					id = "linkedGroup",
					modelId = "3",
					itemId = "51",
					groupId = "9",
				},
			},
		})
		cosmeticModels = require("@src/avatar/cosmeticModels") :: any
		cosmeticModels.start()
		return nil
	end)

	j.afterEach(function()
		cosmeticModels.destroy()
		j.jest.useRealTimers()
		return nil
	end)

	j.describe("get", function()
		j.it("loads a model once and replicates it under its id", function()
			const cosmetic = cloud.getCosmetic("wings")
			const accessory = cosmeticModels.get(cosmetic)
			j.expect(accessory.Name).toBe("wings")
			j.expect(accessory.Parent).toBe(getFolder())
			j.expect(accessory:GetAttribute("AvalogCosmeticId")).toBe("wings")
			j.expect(cosmeticModels.get(cosmetic)).toBe(accessory)
			j.expect(loadAsset).toHaveBeenCalledTimes(1)
		end)

		j.it("doesn't tag a linked cosmetic", function()
			const accessory = cosmeticModels.get(cloud.getCosmetic("linked"))
			j.expect(accessory:GetAttribute("AvalogCosmeticId")).toBeNil()
		end)

		j.it("shares one load between calls made together", function()
			loadAsset.mockImplementation(function()
				task.wait(1)
				return createModel()
			end)
			const results: { any } = {}
			for _ = 1, 3 do
				task.spawn(function()
					const accessory = cosmeticModels.get(cloud.getCosmetic("wings"))
					table.insert(results, accessory)
				end)
			end
			j.jest.advanceTimersByTime(1000)
			j.expect(loadAsset).toHaveBeenCalledTimes(1)
			j.expect(#results).toBe(3)
			j.expect(results[1]).toBe(results[3])
		end)

		j.it("retries with a growing delay", function()
			loadAsset.mockImplementation(function()
				error("HTTP 500")
			end)
			local isDone = false
			local accessory: any = nil
			task.spawn(function()
				accessory = cosmeticModels.get(cloud.getCosmetic("wings"))
				isDone = true
			end)
			j.expect(loadAsset).toHaveBeenCalledTimes(1)
			j.jest.advanceTimersByTime(2000)
			j.expect(loadAsset).toHaveBeenCalledTimes(2)
			j.jest.advanceTimersByTime(3900)
			j.expect(loadAsset).toHaveBeenCalledTimes(2)
			loadAsset.mockImplementation(createModel)
			j.jest.advanceTimersByTime(100)
			j.expect(isDone).toBe(true)
			j.expect(accessory.Name).toBe("wings")
		end)

		j.it("gives up after three attempts, and a later call tries again", function()
			loadAsset.mockImplementation(function()
				error("HTTP 500")
			end)
			local result: any = "pending"
			task.spawn(function()
				result = cosmeticModels.get(cloud.getCosmetic("wings"))
			end)
			j.jest.advanceTimersByTime(2000)
			j.jest.advanceTimersByTime(4000)
			j.expect(result).toBeNil()
			j.expect(loadAsset).toHaveBeenCalledTimes(3)
			loadAsset.mockImplementation(createModel)
			j.expect(cosmeticModels.get(cloud.getCosmetic("wings"))).toBeDefined()
		end)

		j.it("doesn't retry a model that has no Accessory", function()
			loadAsset.mockImplementation(function()
				return Instance.new("Model")
			end)
			j.expect(cosmeticModels.get(cloud.getCosmetic("wings"))).toBeNil()
			j.expect(loadAsset).toHaveBeenCalledTimes(1)
		end)
	end)

	j.describe("canUse", function()
		const function createMember(): any
			return createFakePlayer(1, {
				IsInGroupAsync = function()
					return true
				end,
			})
		end

		j.it("lets anyone use a cosmetic without a group or item", function()
			j.expect(cosmeticModels.canUse(createFakePlayer(1), cloud.getCosmetic("wings"))).toBe(true)
		end)

		j.it("needs the group for a group cosmetic", function()
			j.expect(cosmeticModels.canUse(createFakePlayer(1), cloud.getCosmetic("groupCosmetic"))).toBe(false)
			j.expect(cosmeticModels.canUse(createMember(), cloud.getCosmetic("groupCosmetic"))).toBe(true)
		end)

		j.it("needs the catalog asset for a linked cosmetic", function()
			const player = createFakePlayer(1)
			j.expect(cosmeticModels.canUse(player, cloud.getCosmetic("linked"))).toBe(false)
			ownedIds[50] = true
			j.expect(cosmeticModels.canUse(player, cloud.getCosmetic("linked"))).toBe(true)
		end)

		j.it("accepts either for a linked group cosmetic", function()
			const cosmetic = cloud.getCosmetic("linkedGroup")
			j.expect(cosmeticModels.canUse(createFakePlayer(1), cosmetic)).toBe(false)
			j.expect(cosmeticModels.canUse(createMember(), cosmetic)).toBe(true)
			ownedIds[51] = true
			j.expect(cosmeticModels.canUse(createFakePlayer(2), cosmetic)).toBe(true)
		end)
	end)

	j.describe("resolve", function()
		j.it("splits worn cosmetics into models and locked ids", function()
			const accessories, lockedIds = cosmeticModels.resolve(
				createFakePlayer(1),
				createAvatarData({
					cosmetics = { "wings", "groupCosmetic" },
					face = 50,
				})
			)
			j.expect(#accessories).toBe(1)
			j.expect(accessories[1].Name).toBe("wings")
			j.expect(lockedIds).toEqual({ "groupCosmetic", "linked" })
		end)

		j.it("leaves out a model that can't be loaded without locking it", function()
			loadAsset.mockImplementation(function()
				return Instance.new("Model")
			end)
			const accessories, lockedIds, unloadedIds =
				cosmeticModels.resolve(createFakePlayer(1), createAvatarData({ cosmetics = { "wings" } }))
			j.expect(accessories).toEqual({})
			j.expect(lockedIds).toEqual({})
			j.expect(unloadedIds).toEqual({ "wings" })
		end)
	end)

	j.describe("in Studio", function()
		j.beforeEach(function()
			cosmeticModels.destroy()
			j.jest.resetModules()
			services.RunService = createFakeRunService({ IsStudio = true })
			const constants: any = require("@src/constants")
			constants.cosmetics.isLoadingDisabled = true
			cloud = require("@src/cloud") :: any
			cloud.setAppConfig({
				latestVersion = "1.0.0",
				shownCosmetics = {},
				featuredItems = {},
				cosmeticItems = {
					{
						id = "wings",
						modelId = "1",
					},
				},
			})
			cosmeticModels = require("@src/avatar/cosmeticModels") :: any
			cosmeticModels.start()
			return nil
		end)

		j.it("never loads models, and lists worn ones as unloaded", function()
			j.expect(cosmeticModels.get(cloud.getCosmetic("wings"))).toBeNil()
			net.callbacks.requestCosmetic(createFakePlayer(1), "wings")
			const accessories, lockedIds, unloadedIds =
				cosmeticModels.resolve(createFakePlayer(1), createAvatarData({ cosmetics = { "wings" } }))
			j.expect(loadAsset).never.toHaveBeenCalled()
			j.expect(accessories).toEqual({})
			j.expect(lockedIds).toEqual({})
			j.expect(unloadedIds).toEqual({ "wings" })
		end)
	end)

	j.describe("requests", function()
		j.it("loads known cosmetics, even locked ones, and ignores unknown ids", function()
			const player = createFakePlayer(1)
			net.callbacks.requestCosmetic(player, "unknown")
			j.expect(loadAsset).never.toHaveBeenCalled()
			net.callbacks.requestCosmetic(player, "groupCosmetic")
			j.expect(getFolder():FindFirstChild("groupCosmetic")).toBeDefined()
		end)

		j.it("limits requests per player in a sliding window", function()
			loadAsset.mockImplementation(function()
				return Instance.new("Model")
			end)
			const player = createFakePlayer(1)
			for _ = 1, 25 do
				net.callbacks.requestCosmetic(player, "wings")
			end
			j.expect(loadAsset).toHaveBeenCalledTimes(20)
			net.callbacks.requestCosmetic(createFakePlayer(2), "wings")
			j.expect(loadAsset).toHaveBeenCalledTimes(21)
			j.jest.advanceTimersByTime(10100)
			net.callbacks.requestCosmetic(player, "wings")
			j.expect(loadAsset).toHaveBeenCalledTimes(22)
		end)
	end)

	j.it("starts once, and removes its folder when destroyed", function()
		cosmeticModels.start()
		j.expect(#services.ReplicatedStorage:GetChildren()).toBe(1)
		cosmeticModels.destroy()
		j.expect(getFolder()).toBeNil()
		j.expect(net.callbacks.requestCosmetic).toBeNil()
	end)
end)
