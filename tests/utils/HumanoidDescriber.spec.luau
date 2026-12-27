const j = require("@devPackages/JestGlobals")
local createAvatarData = require("../support/createAvatarData")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const AvatarAssetType = Enum.AvatarAssetType

const productInfoRequest = j.jest.fn()
mockServices({
	MarketplaceService = { GetProductInfoAsync = productInfoRequest },
})

local HumanoidDescriber = require("@src/utils/HumanoidDescriber")

const function createDescriber(overrides: { [string]: any }?): HumanoidDescriber.HumanoidDescriber
	const describer = HumanoidDescriber.new()
	describer:updateData(function()
		return createAvatarData(overrides)
	end)
	return describer
end

const function createAccessory(assetId: number, accessoryType: Enum.AccessoryType, order: number?): any
	return {
		AssetId = assetId,
		AccessoryType = accessoryType,
		IsLayered = order ~= nil,
		Order = order,
	}
end

j.describe("HumanoidDescriber", function()
	j.beforeEach(function()
		productInfoRequest.mockReset()
		spyOnWarn()
		return nil
	end)

	j.describe("descriptions", function()
		j.it("round-trips every kind of data", function()
			const data = createAvatarData({
				accessories = {
					createAccessory(101, Enum.AccessoryType.Hat),
					createAccessory(102, Enum.AccessoryType.Jacket, 3),
				},
				makeup = {
					{
						AssetId = 201,
						MakeupType = Enum.MakeupType.Lip,
						Order = 1,
					},
					{
						AssetId = 202,
						MakeupType = Enum.MakeupType.Eye,
						Order = 2,
					},
				},
				emotes = { Wave = { 301 } },
				equippedEmotes = {
					{
						Name = "Wave",
						Slot = 2,
					},
				},
				face = 401,
			})
			data.clothing.tShirt = 402
			data.animations.swim = 403
			data.bodyParts.leftLeg = 404
			data.bodyPartColors.torso = Color3.fromRGB(1, 2, 3)

			const read = HumanoidDescriber.readDescription(HumanoidDescriber.createDescription(data))
			j.expect(read.face).toBe(401)
			j.expect(read.clothing).toEqual(data.clothing)
			j.expect(read.animations).toEqual(data.animations)
			j.expect(read.bodyParts).toEqual(data.bodyParts)
			j.expect(read.bodyPartColors.torso:ToHex()).toBe("010203")
			j.expect(read.emotes).toEqual(data.emotes)
			j.expect(read.equippedEmotes).toEqual(data.equippedEmotes)
			j.expect(read.makeup).toEqual(data.makeup)
			j.expect(#read.accessories).toBe(2)
			for key, value in data.scale do
				j.expect((read.scale :: any)[key]).toBeCloseTo(value)
			end
		end)

		j.it("round-trips accessory adjustments", function()
			const hat = createAccessory(101, Enum.AccessoryType.Hat)
			hat.Position = Vector3.new(0.125, 0, -0.125)
			hat.Rotation = Vector3.new(10, 20, -30)
			hat.Scale = Vector3.new(1, 0.875, 1.125)
			const description = HumanoidDescriber.createDescription(createAvatarData({ accessories = { hat } }))
			const read = HumanoidDescriber.readDescription(description).accessories[1]
			j.expect(read.Position).toBe(hat.Position)
			j.expect(read.Rotation).toBe(hat.Rotation)
			j.expect(read.Scale).toBe(hat.Scale)
		end)

		j.it("round-trips the head shape and static face", function()
			const data = createAvatarData({
				headShape = "Blockhead",
				staticFacialAnimation = true,
			})
			data.bodyParts.head = 501
			const read = HumanoidDescriber.readDescription(HumanoidDescriber.createDescription(data))
			j.expect(read.bodyParts.head).toBe(501)
			j.expect(read.headShape).toBe("Blockhead")
			j.expect(read.staticFacialAnimation).toBe(true)
		end)

		j.it("writes head shape and static face changes to a wrapped description", function()
			const description = Instance.new("HumanoidDescription")
			description.Head = 501
			const describer = HumanoidDescriber.new(description)
			describer:updateData(function(data)
				data.headShape = "Blockhead"
				data.staticFacialAnimation = true
				return data
			end)
			j.expect(HumanoidDescriber.readDescription(description).headShape).toBe("Blockhead")
			j.expect(description.StaticFacialAnimation).toBe(true)

			describer:updateData(function(data)
				data.headShape = nil
				data.staticFacialAnimation = nil
				return data
			end)
			j.expect(HumanoidDescriber.readDescription(description).headShape).toBeNil()
			j.expect(description.StaticFacialAnimation).toBe(false)
		end)

		j.it("keeps the head shape until the head changes", function()
			const function createShapedDescriber(): HumanoidDescriber.HumanoidDescriber
				const describer = createDescriber({ headShape = "Blockhead" })
				describer:updateData(function(data)
					data.bodyParts.head = 501
					return data
				end)
				return describer
			end

			const describer = createShapedDescriber()
			describer:equipAsset(502, AvatarAssetType.Torso)
			describer:setBundleEquipped({
				{
					id = 501,
					assetType = AvatarAssetType.DynamicHead,
				},
			}, true)
			j.expect(describer:getData().headShape).toBe("Blockhead")
			describer:equipAsset(503, AvatarAssetType.DynamicHead)
			j.expect(describer:getData().headShape).toBeNil()

			const unequipped = createShapedDescriber()
			unequipped:unequipAsset(501, AvatarAssetType.DynamicHead)
			j.expect(unequipped:getData().headShape).toBeNil()

			const removed = createShapedDescriber()
			removed:removeAsset(501)
			j.expect(removed:getData().headShape).toBeNil()
		end)

		j.it("reads a blank description", function()
			const data = HumanoidDescriber.readDescription(Instance.new("HumanoidDescription"))
			j.expect(data.accessories).toEqual({})
			j.expect(data.makeup).toEqual({})
			j.expect(data.emotes).toEqual({})
			j.expect(data.cosmetics).toEqual({})
			j.expect(data.background).toBeNil()
			j.expect(data.headShape).toBeNil()
			j.expect(data.staticFacialAnimation).toBe(false)
		end)

		j.it("fixes rigid and layered flags that don't match the accessory type", function()
			const data = createAvatarData({
				accessories = {
					{
						AssetId = 1,
						AccessoryType = Enum.AccessoryType.Hat,
						IsLayered = true,
						Order = 4,
					},
					{
						AssetId = 2,
						AccessoryType = Enum.AccessoryType.Jacket,
						IsLayered = false,
					},
					createAccessory(3, Enum.AccessoryType.Shirt, 5),
				},
			})
			const description = HumanoidDescriber.createDescription(data)
			j.expect(description.HatAccessory).toBe("1")
			const layers: { [number]: number } = {}
			for _, accessory in description:GetAccessories(false) do
				layers[accessory.AssetId] = accessory.Order
			end
			j.expect(layers[3]).toBe(5)
			j.expect(layers[2]).toBe(6)
			j.expect(data.accessories[1].Order).toBe(4)
		end)

		j.it("sorts makeup by order", function()
			const description = Instance.new("HumanoidDescription")
			for _, order in { 3, 1, 2 } do
				const makeup = Instance.new("MakeupDescription")
				makeup.AssetId = order
				makeup.Order = order
				makeup.Parent = description
			end
			const assetIds = {}
			for _, makeup in HumanoidDescriber.readDescription(description).makeup do
				table.insert(assetIds, makeup.AssetId)
			end
			j.expect(assetIds).toEqual({ 1, 2, 3 })
		end)

		j.it("only recreates makeup when it changes", function()
			const description = Instance.new("HumanoidDescription")
			const describer = HumanoidDescriber.new(description)
			describer:equipAsset(5, AvatarAssetType.LipMakeup)
			const makeup = description:FindFirstChildOfClass("MakeupDescription" :: any)
			describer:equipAsset(6, AvatarAssetType.Hat)
			j.expect(description:FindFirstChildOfClass("MakeupDescription" :: any)).toBe(makeup)
			describer:unequipAsset(5, AvatarAssetType.LipMakeup)
			j.expect(description:FindFirstChildOfClass("MakeupDescription" :: any)).toBeNil()
		end)

		j.it("wears cosmetic accessories and reads back only tagged, unique ones", function()
			const function createCosmetic(cosmeticId: string?): Accessory
				const accessory = Instance.new("Accessory")
				accessory:SetAttribute("AvalogCosmeticId", cosmeticId)
				return accessory
			end
			const description = HumanoidDescriber.createDescription(createAvatarData(), {
				createCosmetic("wings"),
				createCosmetic("wings"),
				createCosmetic(nil),
				Instance.new("Folder"),
			})
			const data = HumanoidDescriber.readDescription(description)
			j.expect(data.cosmetics).toEqual({ "wings" })
			j.expect(data.accessories).toEqual({})
		end)
	end)

	j.describe("updateData", function()
		j.it("gives listeners the old and new data until they disconnect", function()
			const describer = createDescriber({ face = 1 })
			const listener, callListener = j.jest.fn()
			const disconnect = describer:onUpdated(callListener)
			describer:equipAsset(2, AvatarAssetType.Face)
			j.expect(listener).toHaveBeenCalledTimes(1)
			j.expect(listener.mock.calls[1][1].face).toBe(1)
			j.expect(listener.mock.calls[1][2].face).toBe(2)
			disconnect()
			disconnect()
			describer:equipAsset(3, AvatarAssetType.Face)
			j.expect(listener).toHaveBeenCalledTimes(1)
		end)

		j.it("keeps listeners and callers from changing its data", function()
			const describer = createDescriber({ face = 1 })
			describer:onUpdated(function(_, new)
				new.face = 99
			end)
			describer:equipAsset(2, AvatarAssetType.Face)
			describer:getData().scale.height = 99
			j.expect(describer:getData().face).toBe(2)
			j.expect(describer:getData().scale.height).toBe(1)
		end)

		j.it("errors and keeps its data when the modifier returns nothing", function()
			const describer = createDescriber({ face = 1 })
			j.expect(function()
				describer:updateData(function(data)
					data.face = 2
					return nil :: any
				end)
			end).toThrow("Data was not returned.")
			j.expect(describer:getData().face).toBe(1)
		end)

		j.it("writes to the wrapped description unless told not to", function()
			const description = Instance.new("HumanoidDescription")
			const describer = HumanoidDescriber.new(description)
			describer:equipAsset(5, AvatarAssetType.Face)
			j.expect(description.Face).toBe(5)
			describer:updateData(function(data)
				data.face = 6
				return data
			end, false)
			j.expect(description.Face).toBe(5)
			j.expect(describer:getData().face).toBe(6)
		end)

		j.it("replaces its data with another description's", function()
			const description = Instance.new("HumanoidDescription")
			description.Pants = 8
			const describer = createDescriber({ face = 1 })
			describer:readFromDescription(description)
			j.expect(describer:getData().face).toBe(0)
			j.expect(describer:getData().clothing.pants).toBe(8)
		end)

		j.it("stops notifying after it's destroyed", function()
			const describer = createDescriber()
			const listener, callListener = j.jest.fn()
			describer:onUpdated(callListener)
			describer:destroy()
			describer:equipAsset(2, AvatarAssetType.Face)
			j.expect(listener).never.toHaveBeenCalled()
		end)
	end)

	j.describe("assets", function()
		j.it("wears and removes an asset of every supported type", function()
			const avatarAssetTypes = require("@src/utils/avatarAssetTypes")
			productInfoRequest.mockReturnValue({ Name = "Emote" })
			const describer = createDescriber()
			for index, assetType in avatarAssetTypes.all do
				if assetType == AvatarAssetType.Gear then
					continue
				end
				describer:equipAsset(index, assetType)
				j.expect(describer:isAssetEquipped(index, assetType)).toBe(true)
				describer:unequipAsset(index, assetType)
				j.expect(describer:isAssetEquipped(index, assetType)).toBe(false)
			end
		end)

		j.it("ignores gear", function()
			const describer = createDescriber()
			const before = describer:getData()
			describer:equipAsset(1, AvatarAssetType.Gear)
			j.expect(describer:isAssetEquipped(1, AvatarAssetType.Gear)).toBe(false)
			j.expect(describer:getData()).toEqual(before)
		end)

		j.it("replaces single-slot assets but stacks accessories", function()
			const describer = createDescriber()
			describer:equipAsset(1, AvatarAssetType.Shirt)
			describer:equipAsset(2, AvatarAssetType.Shirt)
			describer:equipAsset(3, AvatarAssetType.Hat)
			describer:equipAsset(4, AvatarAssetType.Hat)
			const data = describer:getData()
			j.expect(data.clothing.shirt).toBe(2)
			j.expect(#data.accessories).toBe(2)
		end)

		j.it("leaves a slot alone when removing an asset that isn't in it", function()
			const describer = createDescriber({ face = 1 })
			describer:unequipAsset(2, AvatarAssetType.Face)
			j.expect(describer:getData().face).toBe(1)
		end)

		j.it("doesn't notify for a change that's already in place", function()
			const describer = createDescriber({ face = 1 })
			const listener, callListener = j.jest.fn()
			describer:onUpdated(callListener)
			describer:equipAsset(1, AvatarAssetType.Face)
			describer:unequipAsset(5, AvatarAssetType.Hat)
			j.expect(listener).never.toHaveBeenCalled()
		end)

		j.it("orders layered clothing above what's worn and leaves rigid accessories unordered", function()
			const describer = createDescriber({
				accessories = { createAccessory(1, Enum.AccessoryType.Shirt, 7) },
			})
			describer:equipAsset(2, AvatarAssetType.JacketAccessory)
			describer:equipAsset(3, AvatarAssetType.Hat)
			const accessories = describer:getData().accessories
			j.expect(accessories[2].Order).toBe(8)
			j.expect(accessories[2].IsLayered).toBe(true)
			j.expect(accessories[3].Order).toBeNil()
			j.expect(accessories[3].IsLayered).toBe(false)
		end)

		j.it("puts new makeup on top", function()
			const describer = createDescriber()
			describer:equipAsset(1, AvatarAssetType.FaceMakeup)
			describer:equipAsset(2, AvatarAssetType.EyeMakeup)
			describer:unequipAsset(1, AvatarAssetType.FaceMakeup)
			describer:equipAsset(3, AvatarAssetType.LipMakeup)
			const makeup = describer:getData().makeup
			j.expect(makeup[1].Order).toBe(2)
			j.expect(makeup[2].Order).toBe(3)
		end)

		j.it("toggles an asset", function()
			const describer = createDescriber()
			describer:toggleAsset(1, AvatarAssetType.Hat)
			j.expect(describer:isAssetEquipped(1, AvatarAssetType.Hat)).toBe(true)
			describer:toggleAsset(1, AvatarAssetType.Hat)
			j.expect(describer:isAssetEquipped(1, AvatarAssetType.Hat)).toBe(false)
		end)

		j.it("sets a removed background to 0 rather than unknown", function()
			const describer = createDescriber()
			describer:equipAsset(1, AvatarAssetType.AvatarBackground)
			j.expect(describer:getData().background).toBe(1)
			describer:unequipAsset(1, AvatarAssetType.AvatarBackground)
			j.expect(describer:getData().background).toBe(0)
		end)

		j.it("removes an asset by id wherever it's worn", function()
			const describer = createDescriber({
				accessories = { createAccessory(1, Enum.AccessoryType.Hat) },
				makeup = {
					{
						AssetId = 2,
						MakeupType = Enum.MakeupType.Lip,
						Order = 1,
					},
				},
				face = 3,
				background = 4,
				emotes = { Wave = { 5 } },
				equippedEmotes = {
					{
						Name = "Wave",
						Slot = 1,
					},
				},
			})
			for assetId = 1, 5 do
				describer:removeAsset(assetId)
			end
			describer:removeAsset(999)
			const data = describer:getData()
			j.expect(describer:getWornAssets()).toEqual({})
			j.expect(data.background).toBe(0)
			j.expect(data.emotes).toEqual({ Wave = { 5 } })
		end)
	end)

	j.describe("bundles", function()
		const BUNDLE = {
			{
				id = 1,
				assetType = AvatarAssetType.Torso,
			},
			{
				id = 2,
				assetType = AvatarAssetType.DynamicHead,
			},
		}

		j.it("wears and removes a bundle as one edit", function()
			const describer = createDescriber()
			const listener, callListener = j.jest.fn()
			describer:onUpdated(callListener)
			describer:setBundleEquipped(BUNDLE, true)
			j.expect(describer:isBundleEquipped(BUNDLE)).toBe(true)
			j.expect(listener).toHaveBeenCalledTimes(1)
			describer:setBundleEquipped(BUNDLE, false)
			j.expect(describer:getWornAssets()).toEqual({})
		end)

		j.it("isn't equipped when only part of it is worn, or when it's empty", function()
			const describer = createDescriber()
			describer:equipAsset(1, AvatarAssetType.Torso)
			j.expect(describer:isBundleEquipped(BUNDLE)).toBe(false)
			j.expect(describer:isBundleEquipped({})).toBe(false)
		end)
	end)

	j.describe("emotes", function()
		const function createEmoteDescriber(count: number): HumanoidDescriber.HumanoidDescriber
			const emotes = {}
			for index = 1, count do
				emotes[`Emote{index}`] = { index }
			end
			return createDescriber({ emotes = emotes })
		end

		j.it("looks up a new emote's name once", function()
			productInfoRequest.mockReturnValue({ Name = "Dance" })
			const describer = createDescriber()
			describer:equipAsset(50, AvatarAssetType.EmoteAnimation)
			describer:unequipAsset(50, AvatarAssetType.EmoteAnimation)
			describer:equipAsset(50, AvatarAssetType.EmoteAnimation)
			j.expect(productInfoRequest).toHaveBeenCalledTimes(1)
			j.expect(describer:getEmote("Dance")).toEqual({ 50 })
			j.expect((describer:getEquippedEmote("Dance"))).toBe(1)
		end)

		j.it("doesn't equip an emote whose name can't be looked up", function()
			productInfoRequest.mockImplementation(function()
				error("HTTP 500")
			end)
			const describer = createDescriber()
			describer:equipAsset(51, AvatarAssetType.EmoteAnimation)
			j.expect(describer:isAssetEquipped(51, AvatarAssetType.EmoteAnimation)).toBe(false)
			j.expect(describer:getData().emotes).toEqual({})
		end)

		j.it("takes the first free slot", function()
			const describer = createEmoteDescriber(3)
			describer:setEmoteEquipped("Emote1", true)
			describer:setEmoteEquipped("Emote2", true, 3)
			describer:setEmoteEquipped("Emote3", true)
			j.expect((select(2, describer:getEquippedEmote("Emote3")) :: any).Slot).toBe(2)
		end)

		j.it("replaces slot 8 when every slot is full", function()
			const describer = createEmoteDescriber(9)
			for index = 1, 9 do
				describer:setEmoteEquipped(`Emote{index}`, true)
			end
			j.expect(#describer:getData().equippedEmotes).toBe(8)
			j.expect((describer:getEquippedEmote("Emote8"))).toBeNil()
			j.expect((select(2, describer:getEquippedEmoteBySlot(8)) :: any).Name).toBe("Emote9")
		end)

		j.it("moves an emote to another slot, replacing what's there", function()
			const describer = createEmoteDescriber(2)
			describer:setEmoteEquipped("Emote1", true, 1)
			describer:setEmoteEquipped("Emote2", true, 2)
			describer:setEmoteEquipped("Emote1", true, 2)
			j.expect(describer:getData().equippedEmotes).toEqual({
				{
					Name = "Emote1",
					Slot = 2,
				},
			})
		end)

		j.it("keeps an equipped emote's slot when no slot is given", function()
			const describer = createEmoteDescriber(1)
			describer:setEmoteEquipped("Emote1", true, 5)
			describer:setEmoteEquipped("Emote1", true)
			j.expect((describer:getEquippedEmoteBySlot(5))).toBe(1)
		end)

		j.it("unequips an emote when it's deleted", function()
			for _, isEmptyList in { true, false } do
				const describer = createEmoteDescriber(1)
				describer:setEmoteEquipped("Emote1", true)
				describer:setEmote("Emote1", if isEmptyList then {} else nil)
				j.expect(describer:getEmote("Emote1")).toBeNil()
				j.expect(describer:getData().equippedEmotes).toEqual({})
			end
		end)

		j.it("finds an emote by any of its asset ids", function()
			const describer = createDescriber({
				emotes = { Wave = { 1, 2 } },
			})
			const name, assetIds = describer:getEmoteByAssetId(2)
			j.expect(name).toBe("Wave")
			j.expect(assetIds).toEqual({ 1, 2 })
			j.expect((describer:getEmoteByAssetId(3))).toBeNil()
		end)
	end)

	j.describe("accessories", function()
		j.it("adds an accessory once and removes it", function()
			const describer = createDescriber()
			const hat = createAccessory(1, Enum.AccessoryType.Hat)
			describer:addAccessory(hat)
			describer:addAccessory(hat)
			j.expect(#describer:getData().accessories).toBe(1)
			j.expect((describer:getAccessory(1))).toBe(1)
			describer:removeAccessory(1)
			describer:removeAccessory(1)
			j.expect((describer:getAccessory(1))).toBeNil()
		end)

		j.it("toggles an accessory", function()
			const describer = createDescriber()
			const hat = createAccessory(1, Enum.AccessoryType.Hat)
			describer:toggleAccessory(hat)
			j.expect(#describer:getData().accessories).toBe(1)
			describer:toggleAccessory(hat)
			j.expect(describer:getData().accessories).toEqual({})
		end)
	end)

	j.describe("cosmetics", function()
		j.it("wears and removes a cosmetic, even when the data has no list", function()
			const describer = createDescriber()
			describer:updateData(function(data)
				data.cosmetics = nil
				return data
			end)
			j.expect(describer:isCosmeticEquipped("wings")).toBe(false)
			describer:setCosmeticEquipped("wings", true)
			describer:setCosmeticEquipped("wings", true)
			j.expect(describer:getData().cosmetics).toEqual({ "wings" })
			describer:setCosmeticEquipped("wings", false)
			j.expect(describer:getData().cosmetics).toEqual({})
		end)
	end)

	j.describe("body", function()
		j.it("sets a known scale and ignores unknown ones", function()
			const describer = createDescriber()
			describer:setScale("height", 0.95)
			describer:setScale("wingspan", 3)
			const scale = describer:getData().scale :: any
			j.expect(scale.height).toBe(0.95)
			j.expect(scale.wingspan).toBeNil()
		end)

		j.it("colors every part, or only the given known ones", function()
			const describer = createDescriber()
			const red = Color3.new(1, 0, 0)
			const blue = Color3.new(0, 0, 1)
			describer:setBodyPartColors(red)
			for _, color in describer:getData().bodyPartColors :: any do
				j.expect(color).toEqual(red)
			end
			describer:setBodyPartColors(blue, { "head", "tail" })
			const colors = describer:getData().bodyPartColors :: any
			j.expect(colors.head).toEqual(blue)
			j.expect(colors.torso).toEqual(red)
			j.expect(colors.tail).toBeNil()
		end)
	end)

	j.describe("worn assets", function()
		j.it("lists them in order without zeros or duplicates", function()
			const data = createAvatarData({
				accessories = { createAccessory(1, Enum.AccessoryType.Hat) },
				face = 1,
				background = 6,
				emotes = {
					First = { 8 },
					Second = { 7 },
					Unequipped = { 9 },
				},
				equippedEmotes = {
					{
						Name = "First",
						Slot = 4,
					},
					{
						Name = "Second",
						Slot = 1,
					},
					{
						Name = "Missing",
						Slot = 2,
					},
				},
			})
			data.clothing.pants = 5
			data.bodyParts.torso = 4
			j.expect(HumanoidDescriber.listWornAssets(data)).toEqual({ 1, 4, 5, 6, 7, 8 })
			j.expect(data.equippedEmotes[1].Name).toBe("First")
		end)

		j.it("lists unequipped emotes in getAssets and can leave out bundle assets", function()
			const data = createAvatarData({
				face = 1,
				emotes = { Wave = { 2 } },
			})
			data.bodyParts.torso = 3
			data.animations.run = 4
			const describer = createDescriber(data)
			const everything = describer:getAssets()
			table.sort(everything)
			j.expect(everything).toEqual({ 1, 2, 3, 4 })
			j.expect(describer:getAssets(true)).toEqual({ 1, 2 })
		end)
	end)
end)
