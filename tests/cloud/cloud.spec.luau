const j = require("@devPackages/JestGlobals")
local cloud = require("@src/cloud")
local config = require("@src/config")
local getWornCosmetics = require("@src/utils/getWornCosmetics")
local createAvatarData = require("../support/createAvatarData")
local spyOnWarn = require("../support/spyOnWarn")

const DEFAULT_GROUP_COSMETIC = config.groupCosmetic

const function setCosmetics(cosmeticItems: { cloud.CosmeticItem }, shownCosmetics: { string }?)
	cloud.setAppConfig({
		latestVersion = "1.0.0",
		shownCosmetics = shownCosmetics or {},
		featuredItems = {},
		cosmeticItems = cosmeticItems,
	})
end

const function shownIds(): { string }
	const ids = {}
	for _, cosmetic in cloud.getShownCosmetics() do
		table.insert(ids, cosmetic.id)
	end
	return ids
end

j.describe("cloud", function()
	local warnMock: any
	j.beforeEach(function()
		warnMock = spyOnWarn()
		config.groupCosmetic = {
			groupId = 463515448,
			modelId = 131198996948875,
		}
		setCosmetics({})
		return nil
	end)

	j.afterAll(function()
		config.groupCosmetic = DEFAULT_GROUP_COSMETIC
		return nil
	end)

	j.it("shows the group cosmetic first, then the shown cosmetics in their order", function()
		setCosmetics({
			{
				id = "wings",
				modelId = "1",
			},
			{
				id = "halo",
				modelId = "2",
			},
			{
				id = "hidden",
				modelId = "3",
			},
		}, { "halo", "unknown", "wings", "halo", "groupCosmetic" })
		j.expect(shownIds()).toEqual({ "groupCosmetic", "halo", "wings" })
		j.expect(cloud.getCosmetic("hidden")).toBeDefined()
	end)

	j.it("reads the group cosmetic from the config on every call", function()
		config.groupCosmetic = {
			groupId = 77,
			modelId = 5,
		}
		const cosmetic = cloud.getCosmetic("groupCosmetic") :: any
		j.expect(cloud.groupId(cosmetic)).toBe(77)
		j.expect(cloud.modelAssetId(cosmetic)).toBe(5)
	end)

	j.it("has no group cosmetic without a group", function()
		config.groupCosmetic = {
			modelId = 5,
		}
		j.expect(cloud.getCosmetic("groupCosmetic")).toBeNil()
		j.expect(shownIds()).toEqual({})
	end)

	j.it("doesn't let the cloud replace the group cosmetic", function()
		setCosmetics({
			{
				id = "groupCosmetic",
				modelId = "666",
			},
		}, { "groupCosmetic" })
		j.expect(shownIds()).toEqual({ "groupCosmetic" })
		j.expect((cloud.getCosmetic("groupCosmetic") :: any).modelId).never.toBe("666")
	end)

	j.it("returns the current app config without waiting", function()
		const appConfig = cloud.getAppConfig()
		j.expect(cloud.awaitAppConfig()).toBe(appConfig)
	end)

	j.it("waits for the first app config", function()
		j.jest.resetModules()
		const freshCloud: any = require("@src/cloud")
		local received: any = nil
		task.spawn(function()
			received = freshCloud.awaitAppConfig()
		end)
		j.expect(received).toBeNil()

		const appConfig = {
			latestVersion = "1.0.0",
			shownCosmetics = {},
			featuredItems = {},
			cosmeticItems = {},
		}
		freshCloud.setAppConfig(appConfig)
		j.expect(received).toBe(appConfig)
	end)

	j.it("skips cosmetics it can't use and warns", function()
		setCosmetics({
			{
				id = "noModel",
			},
			{
				id = "badModel",
				modelId = "abc",
			},
			{
				id = "badGroup",
				modelId = "1",
				groupId = "abc",
			},
			{
				id = "badItem",
				modelId = "1",
				itemId = "abc",
			},
			{
				id = "bundle",
				modelId = "1",
				itemId = "2",
				itemType = "Bundle",
			},
		}, { "noModel", "badModel", "badGroup", "badItem", "bundle" })
		j.expect(shownIds()).toEqual({ "groupCosmetic" })
		j.expect(warnMock).toHaveBeenCalledTimes(5)
	end)

	j.it("keeps the first of two cosmetics with the same id", function()
		setCosmetics({
			{
				id = "wings",
				modelId = "1",
			},
			{
				id = "wings",
				modelId = "2",
			},
		})
		j.expect((cloud.getCosmetic("wings") :: any).modelId).toBe("1")
	end)

	j.it("finds linked cosmetics by their catalog asset", function()
		setCosmetics({
			{
				id = "linked",
				modelId = "1",
				itemId = "50",
				itemType = "Asset",
			},
		})
		const cosmetic = cloud.getLinkedCosmetic(50) :: any
		j.expect(cosmetic.id).toBe("linked")
		j.expect(cloud.linkedAssetId(cosmetic)).toBe(50)
		j.expect(cloud.modelAssetId(cosmetic)).toBe(1)
		j.expect(cloud.groupId(cosmetic)).toBeNil()
		j.expect(cloud.getLinkedCosmetic(51)).toBeNil()
	end)

	j.it("drops the old cosmetics when a new config arrives", function()
		setCosmetics({
			{
				id = "old",
				modelId = "1",
				itemId = "50",
			},
		})
		setCosmetics({})
		j.expect(cloud.getCosmetic("old")).toBeNil()
		j.expect(cloud.getLinkedCosmetic(50)).toBeNil()
	end)

	j.it("returns a list callers can change", function()
		table.clear(cloud.getShownCosmetics())
		j.expect(shownIds()).toEqual({ "groupCosmetic" })
	end)

	j.describe("getWornCosmetics", function()
		const function wornIds(data: any): { string }
			const ids = {}
			for _, cosmetic in getWornCosmetics(data) do
				table.insert(ids, cosmetic.id)
			end
			return ids
		end

		j.beforeEach(function()
			setCosmetics({
				{
					id = "wings",
					modelId = "1",
				},
				{
					id = "linked",
					modelId = "2",
					itemId = "50",
				},
			})
			return nil
		end)

		j.it("lists catalog-less cosmetics, then linked ones", function()
			j.expect(wornIds(createAvatarData({
				cosmetics = { "wings" },
				face = 50,
			}))).toEqual({ "wings", "linked" })
		end)

		j.it("skips unknown ids and linked cosmetics listed by id", function()
			j.expect(wornIds(createAvatarData({ cosmetics = { "unknown", "linked" } }))).toEqual({})
		end)

		j.it("handles data without a cosmetics list", function()
			const data = createAvatarData()
			data.cosmetics = nil
			j.expect(wornIds(data)).toEqual({})
		end)
	end)
end)
