const HttpService = game:GetService("HttpService")

const j = require("@devPackages/JestGlobals")
local avalogModule = require("../support/avalogModule")
local createFakePlayer = require("../support/createFakePlayer")
local createFakePlayers = require("../support/createFakePlayers")
local createFakeRunService = require("../support/createFakeRunService")
local flushDeferred = require("../support/flushDeferred")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

mockNet()
const services: { [string]: any } = {}
mockServices(services)

const uploadAvatar = j.jest.fn()
const promptPurchase = j.jest.fn()
const promptSaveAvatar = j.jest.fn()
const getSavedAvatarDescription = j.jest.fn()
const getOutfitDescription = j.jest.fn()
j.jest.mock(avalogModule.avatar.uploadAvatar, function()
	return uploadAvatar
end)
j.jest.mock(avalogModule.utils.promptPurchase, function()
	return promptPurchase
end)
j.jest.mock(avalogModule.utils.promptSaveAvatar, function()
	return promptSaveAvatar
end)
j.jest.mock(avalogModule.utils.getSavedAvatarDescription, function()
	return getSavedAvatarDescription
end)
j.jest.mock(avalogModule.utils.getOutfitDescription, function()
	return getOutfitDescription
end)
const MOCKED_MODULES = {
	uploadAvatar,
	promptPurchase,
	promptSaveAvatar,
	getSavedAvatarDescription,
	getOutfitDescription,
}

const function createItem(id: number, assetType: Enum.AvatarAssetType?): any
	return {
		id = id,
		name = `Item{id}`,
		creator = "Creator",
		price = 10,
		assetType = assetType or Enum.AvatarAssetType.Hat,
	}
end

const BUNDLE: any = {
	id = 900,
	name = "Bundle",
	creator = "Creator",
	isBundle = true,
	price = 50,
}
const COSMETIC_ITEM: any = {
	id = 0,
	name = "Sparkles",
	creator = "",
	cosmetic = true,
	cosmeticId = "groupCosmetic",
}

j.describe("avatarState", function()
	local avatarState: any
	local avalogState: any
	local inspectState: any
	local humanoid: any
	local player: any
	local getProductInfo: any
	local getBundleDetails: any

	const function load(isRunning: boolean, isStudio: boolean?)
		j.jest.resetModules()
		services.RunService = createFakeRunService({
			IsRunning = isRunning,
			IsStudio = isStudio == true,
		})
		const config: any = require("@src/config")
		config.groupCosmetic.groupId = 463515448
		const cloud: any = require("@src/cloud")
		cloud.setAppConfig({
			latestVersion = "1.0.0",
			shownCosmetics = {},
			featuredItems = {},
			cosmeticItems = {
				{
					id = "linked",
					modelId = "1",
					itemId = "50",
				},
				{
					id = "wings",
					modelId = "2",
				},
			},
		})
		avalogState = require("@src/state/avalogState")
		inspectState = require("@src/state/inspectState")
		avatarState = require("@src/state/avatarState")
	end

	const function createHumanoid(): any
		const attributes: { [string]: any } = {}
		return {
			attributes = attributes,
			face = 0,
			IsA = function()
				return true
			end,
			GetAttribute = function(_, name)
				return attributes[name]
			end,
			GetAppliedDescription = function(self)
				const description = Instance.new("HumanoidDescription")
				description.Face = self.face
				return description
			end,
		}
	end

	const function reelIds(): { number | string }
		const ids = {}
		for _, item in avatarState.items() do
			table.insert(ids, item.cosmeticId or item.id)
		end
		return ids
	end

	j.beforeEach(function()
		j.jest.useFakeTimers()
		spyOnWarn()
		for _, mock: any in MOCKED_MODULES do
			mock.mockReset()
		end
		getProductInfo = j.jest.fn(function(_, id)
			return {
				Name = `Asset{id}`,
				AssetTypeId = Enum.AssetType.Hat.Value,
			}
		end)
		getBundleDetails = j.jest.fn(function()
			return {
				Items = {
					{
						Id = 901,
						Type = "Asset",
					},
					{
						Id = 902,
						Type = "Asset",
					},
				},
			}
		end)
		services.MarketplaceService = {
			GetProductInfoAsync = getProductInfo,
			PlayerOwnsAssetAsync = function()
				return false
			end,
		}
		services.AssetService = { GetBundleDetailsAsync = getBundleDetails }
		services.AvatarEditorService = {
			SearchCatalog = function()
				error("offline")
			end,
		}
		services.Players = createFakePlayers()
		load(false)
		return nil
	end)

	j.afterEach(function()
		flushDeferred()
		j.jest.useRealTimers()
		return nil
	end)

	j.describe("wearing items", function()
		j.it("starts with a blank avatar outside a running game", function()
			j.expect(avatarState.avatar()).toBeDefined()
			j.expect(avatarState.items()).toEqual({})
		end)

		j.it("toggles an asset", function()
			const hat = createItem(1)
			avatarState.toggle(hat)
			j.expect(avatarState.isWearing(hat)).toBe(true)
			avatarState.toggle(hat)
			j.expect(avatarState.isWearing(hat)).toBe(false)
		end)

		j.it("toggles a bundle as one reel item", function()
			avatarState.toggle(BUNDLE)
			j.expect(avatarState.isWearing(BUNDLE)).toBe(true)
			j.expect(avatarState.items()).toEqual({ BUNDLE })
			avatarState.toggle(BUNDLE)
			j.expect(avatarState.isWearing(BUNDLE)).toBe(false)
			j.expect(avatarState.items()).toEqual({})
		end)

		j.it("splits a bundle into its assets once part of it is taken off", function()
			avatarState.toggle(BUNDLE)
			avatarState.toggle(createItem(901))
			j.expect(avatarState.isWearing(BUNDLE)).toBe(false)
			j.expect(reelIds()).toEqual({ 902 })
		end)

		j.it("doesn't confuse a bundle with an asset that has the same id", function()
			avatarState.toggle(createItem(900))
			j.expect(avatarState.isWearing(BUNDLE)).toBe(false)
		end)

		j.it("toggles a catalog-less cosmetic", function()
			avatarState.toggle(COSMETIC_ITEM)
			j.expect(avatarState.isWearing(COSMETIC_ITEM)).toBe(true)
			avatarState.toggle(COSMETIC_ITEM)
			j.expect(avatarState.isWearing(COSMETIC_ITEM)).toBe(false)
		end)

		j.it("prompts instead of wearing a cosmetic in Studio", function()
			load(false, true)
			const constants: any = require("@src/constants")
			constants.cosmetics.isLoadingDisabled = true
			const promptsState: any = require("@src/state/promptsState")
			avatarState.toggle(COSMETIC_ITEM)
			j.expect(avatarState.isWearing(COSMETIC_ITEM)).toBe(false)
			j.expect(#promptsState.queue()).toBe(1)
			j.expect(promptsState.current().title).toBe("Cosmetics unavailable in Studio")
		end)

		j.it("hides the preview avatar while third-party assets are known to be off", function()
			const permissions: any = require("@src/permissions")
			j.expect(avatarState.previewAvatar()).toBe(avatarState.avatar())
			const checked = table.clone(permissions.allGranted)
			checked.thirdPartyAssets = false
			permissions.set(checked)
			j.expect(avatarState.previewAvatar()).toBeNil()
		end)

		j.it("changes nothing when an item's info can't be loaded, and allows another try", function()
			getBundleDetails.mockImplementationOnce(function()
				error("HTTP 500")
			end)
			avatarState.toggle(BUNDLE)
			j.expect(avatarState.canUndo()).toBe(false)
			avatarState.toggle(BUNDLE)
			j.expect(avatarState.isWearing(BUNDLE)).toBe(true)
		end)

		j.it("ignores more presses while an item is loading", function()
			const details = getBundleDetails()
			getBundleDetails.mockImplementation(function()
				task.wait(1)
				return details
			end)
			avatarState.toggle(BUNDLE)
			avatarState.toggle(BUNDLE)
			j.jest.advanceTimersByTime(1000)
			j.expect(avatarState.isWearing(BUNDLE)).toBe(true)
		end)
	end)

	j.describe("outfits", function()
		const OUTFIT: any = {
			id = 300,
			name = "Outfit",
			creator = "",
			isOutfit = true,
		}

		j.beforeEach(function()
			const description = Instance.new("HumanoidDescription")
			description.Face = 5
			getOutfitDescription.mockReturnValue(description)
			return nil
		end)

		j.it("replaces the avatar as one undo step, and can be worn again", function()
			avatarState.toggle(createItem(1))
			avatarState.toggle(COSMETIC_ITEM)
			avatarState.toggle(OUTFIT)
			j.expect(getOutfitDescription).toHaveBeenCalledWith(300)
			j.expect(avatarState.avatar().face).toBe(5)
			j.expect(reelIds()).toEqual({ 5 })
			j.expect(avatarState.isWearing(OUTFIT)).toBe(false)

			avatarState.toggle(createItem(2))
			avatarState.toggle(OUTFIT)
			j.expect(reelIds()).toEqual({ 5 })

			avatarState.undo()
			avatarState.undo()
			avatarState.undo()
			j.expect(reelIds()).toEqual({ "groupCosmetic", 1 })
		end)

		j.it("keeps the background", function()
			const player = createFakePlayer(1)
			player:SetAttribute("AvalogProfileBackground", 77)
			services.Players.LocalPlayer = player
			getSavedAvatarDescription.mockReturnValue(Instance.new("HumanoidDescription"))
			avatarState.reset()
			avatarState.toggle(OUTFIT)
			j.expect(avatarState.avatar().face).toBe(5)
			j.expect(avatarState.avatar().background).toBe(77)
		end)

		j.it("changes nothing when the outfit can't be loaded, and allows another try", function()
			getOutfitDescription.mockReturnValueOnce(nil)
			avatarState.toggle(OUTFIT)
			j.expect(avatarState.canUndo()).toBe(false)
			avatarState.toggle(OUTFIT)
			j.expect(avatarState.avatar().face).toBe(5)
		end)

		j.it("requests once while the outfit is loading", function()
			getOutfitDescription.mockImplementation(function()
				task.wait(1)
				return nil
			end)
			avatarState.toggle(OUTFIT)
			avatarState.toggle(OUTFIT)
			j.expect(getOutfitDescription).toHaveBeenCalledTimes(1)
		end)
	end)

	j.describe("reel", function()
		j.it("puts cosmetics first, then the newest items", function()
			avatarState.toggle(createItem(1))
			avatarState.toggle(COSMETIC_ITEM)
			avatarState.toggle(createItem(2))
			avatarState.toggle(createItem(50))
			avatarState.toggle(createItem(3))
			j.expect(reelIds()).toEqual({ 50, "groupCosmetic", 3, 2, 1 })
		end)

		j.it("highlights an item first and removes it second", function()
			avatarState.toggle(createItem(1))
			avatarState.toggle(createItem(2))
			avatarState.pressReelItem(1)
			j.expect(avatarState.selected()).toBe(1)
			avatarState.pressReelItem(2)
			j.expect(avatarState.selected()).toBe(2)
			j.expect(#avatarState.items()).toBe(2)
			avatarState.pressReelItem(2)
			j.expect(reelIds()).toEqual({ 2 })
			j.expect(avatarState.selected()).toBeNil()
		end)

		j.it("ignores removing an item that isn't there", function()
			avatarState.remove(5)
			j.expect(avatarState.canUndo()).toBe(false)
		end)

		j.it("takes everything off as one undo step", function()
			avatarState.toggle(createItem(1))
			avatarState.toggle(BUNDLE)
			avatarState.toggle(COSMETIC_ITEM)
			avatarState.clear()
			j.expect(avatarState.items()).toEqual({})
			avatarState.undo()
			j.expect(#avatarState.items()).toBe(3)
		end)

		j.it("adds no undo step for clearing a bare avatar", function()
			avatarState.clear()
			j.expect(avatarState.canUndo()).toBe(false)
		end)
	end)

	j.describe("history", function()
		j.it("does nothing without history", function()
			const before = avatarState.avatar()
			avatarState.undo()
			avatarState.redo()
			j.expect(avatarState.avatar()).toBe(before)
		end)

		j.it("undoes and redoes", function()
			avatarState.toggle(createItem(1))
			avatarState.toggle(createItem(2))
			avatarState.undo()
			j.expect(reelIds()).toEqual({ 1 })
			j.expect(avatarState.canRedo()).toBe(true)
			avatarState.undo()
			j.expect(avatarState.canUndo()).toBe(false)
			avatarState.redo()
			avatarState.redo()
			j.expect(reelIds()).toEqual({ 2, 1 })
			j.expect(avatarState.canRedo()).toBe(false)
		end)

		j.it("drops redo steps after a new edit", function()
			avatarState.toggle(createItem(1))
			avatarState.undo()
			avatarState.toggle(createItem(2))
			j.expect(avatarState.canRedo()).toBe(false)
		end)

		j.it("keeps the last 50 steps", function()
			for id = 1, 55 do
				avatarState.toggle(createItem(id))
			end
			local undoCount = 0
			while avatarState.canUndo() do
				avatarState.undo()
				undoCount += 1
			end
			j.expect(undoCount).toBe(50)
			j.expect(#avatarState.items()).toBe(5)
		end)

		j.it("merges quick changes to one slider into one step", function()
			const height = avatarState.controls.height
			height.set(0.1)
			j.jest.advanceTimersByTime(900)
			height.set(0.2)
			j.jest.advanceTimersByTime(900)
			height.set(0.3)
			avatarState.undo()
			j.expect(avatarState.canUndo()).toBe(false)
		end)

		j.it("doesn't merge slow changes, other sliders or changes after an undo", function()
			const controls = avatarState.controls
			const function countSteps(): number
				local count = 0
				while avatarState.canUndo() do
					avatarState.undo()
					count += 1
				end
				return count
			end
			controls.height.set(0.1)
			j.jest.advanceTimersByTime(1100)
			controls.height.set(0.2)
			j.expect(countSteps()).toBe(2)

			controls.height.set(0.1)
			controls.width.set(0.1)
			controls.height.set(0.2)
			j.expect(countSteps()).toBe(3)

			controls.height.set(0.1)
			controls.width.set(0.2)
			avatarState.undo()
			controls.height.set(0.3)
			j.expect(countSteps()).toBe(2)
		end)
	end)

	j.describe("sliders", function()
		j.it("reads back the progress it was set to", function()
			for _, id in { "bodyType", "proportion", "height", "width", "depth", "head" } do
				const control = avatarState.controls[id]
				for _, progress in { 0, 0.25, 1 } do
					control.set(progress)
					j.expect(control.get()).toBeCloseTo(progress)
				end
			end
		end)

		j.it("clamps the progress of a scale outside the limits", function()
			const HumanoidDescriber: any = require("@src/utils/HumanoidDescriber")
			const description = Instance.new("HumanoidDescription")
			description.HeightScale = 5
			services.Players.LocalPlayer = createFakePlayer(1)
			getSavedAvatarDescription.mockReturnValue(description)
			avatarState.reset()
			j.expect(HumanoidDescriber.readDescription(description).scale.height).toBeGreaterThan(1.05)
			j.expect(avatarState.controls.height.get()).toBe(1)
		end)

		j.it("keeps the hue and saturation of grays and black", function()
			const controls = avatarState.controls
			controls.brightness.set(1)
			controls.saturation.set(0.5)
			controls.hue.set(0.4)
			controls.saturation.set(0)
			j.expect(controls.hue.get()).toBeCloseTo(0.4)
			controls.saturation.set(0.5)
			controls.brightness.set(0)
			j.expect(controls.hue.get()).toBeCloseTo(0.4)
			j.expect(controls.saturation.get()).toBeCloseTo(0.5)
		end)

		j.it("colors the whole body", function()
			avatarState.controls.saturation.set(1)
			avatarState.controls.hue.set(0)
			avatarState.controls.brightness.set(1)
			for _, color in avatarState.avatar().bodyPartColors do
				j.expect(color:ToHex()).toBe("ff0000")
			end
		end)
	end)

	j.describe("reset", function()
		j.beforeEach(function()
			player = createFakePlayer(1)
			player:SetAttribute("AvalogProfileBackground", 77)
			services.Players.LocalPlayer = player
			const description = Instance.new("HumanoidDescription")
			description.Face = 5
			getSavedAvatarDescription.mockReturnValue(description)
			return nil
		end)

		j.it("wears the Roblox avatar and profile background as one undo step", function()
			avatarState.toggle(createItem(1))
			avatarState.reset()
			j.expect(avatarState.avatar().face).toBe(5)
			j.expect(avatarState.avatar().background).toBe(77)
			avatarState.undo()
			j.expect(reelIds()).toEqual({ 1 })
		end)

		j.it("changes nothing when the request fails, and can be pressed again", function()
			getSavedAvatarDescription.mockReturnValueOnce(nil)
			avatarState.reset()
			j.expect(avatarState.canUndo()).toBe(false)
			avatarState.reset()
			j.expect(avatarState.avatar().face).toBe(5)
		end)

		j.it("requests once while a reset is running", function()
			getSavedAvatarDescription.mockImplementation(function()
				task.wait(1)
				return nil
			end)
			avatarState.reset()
			avatarState.reset()
			j.expect(getSavedAvatarDescription).toHaveBeenCalledTimes(1)
		end)

		j.it("does nothing without a player", function()
			services.Players.LocalPlayer = nil
			avatarState.reset()
			j.expect(getSavedAvatarDescription).never.toHaveBeenCalled()
		end)
	end)

	j.describe("in a running game", function()
		j.beforeEach(function()
			humanoid = createHumanoid()
			player = createFakePlayer(1, {
				Character = {
					WaitForChild = function()
						return humanoid
					end,
				},
			})
			services.Players = createFakePlayers({ player })
			services.Players.LocalPlayer = player
			load(true)
			return nil
		end)

		const function open()
			avalogState.setOpen(true)
			flushDeferred()
		end

		const function close()
			avalogState.setOpen(false)
			flushDeferred()
		end

		j.it("has no avatar, and ignores edits, until the menu opens", function()
			j.expect(avatarState.avatar()).toBeNil()
			avatarState.toggle(createItem(1))
			avatarState.controls.height.set(0.5)
			avatarState.clear()
			avatarState.purchase()
			j.expect(avatarState.avatar()).toBeNil()
			j.expect(avatarState.items()).toEqual({})
			j.expect(avatarState.isWearing(COSMETIC_ITEM)).toBe(false)
			j.expect(avatarState.controls.height.get()).toBe(0)
			j.expect(promptPurchase).never.toHaveBeenCalled()
		end)

		j.it("reads the character's avatar each time it opens", function()
			humanoid.face = 5
			open()
			j.expect(avatarState.avatar().face).toBe(5)
			avatarState.toggle(createItem(1))
			close()
			humanoid.face = 6
			open()
			j.expect(avatarState.avatar().face).toBe(6)
			j.expect(avatarState.canUndo()).toBe(false)
		end)

		j.it("uses the applied background before the profile's", function()
			player:SetAttribute("AvalogProfileBackground", 77)
			open()
			j.expect(avatarState.avatar().background).toBe(77)
			close()
			humanoid.attributes.AvalogBackground = 0
			open()
			j.expect(avatarState.avatar().background).toBe(0)
		end)

		j.it("uploads on close only when the avatar changed", function()
			open()
			close()
			j.expect(uploadAvatar).never.toHaveBeenCalled()
			open()
			avatarState.toggle(createItem(1))
			avatarState.undo()
			close()
			j.expect(uploadAvatar).never.toHaveBeenCalled()
			open()
			avatarState.toggle(createItem(1))
			close()
			j.expect(uploadAvatar).toHaveBeenCalledTimes(1)
			j.expect(uploadAvatar.mock.calls[1][1].accessories[1].AssetId).toBe(1)
		end)

		j.it("doesn't upload when the menu closes because it was locked", function()
			open()
			avatarState.toggle(createItem(1))
			avalogState.setLocked(true)
			j.expect(uploadAvatar).never.toHaveBeenCalled()
		end)

		j.it("uploads an unchanged avatar after joining a cosmetic's group", function()
			services.GroupService = {
				PromptJoinAsync = function()
					return Enum.GroupMembershipStatus.Joined
				end,
			}
			load(true)
			open()
			j.expect(avatarState.isCosmeticLocked(COSMETIC_ITEM)).toBe(true)
			avatarState.joinGroup(COSMETIC_ITEM)
			j.expect(avatarState.isCosmeticLocked(COSMETIC_ITEM)).toBe(false)
			close()
			j.expect(uploadAvatar).toHaveBeenCalledTimes(1)
		end)

		j.it("puts back the locked cosmetics the server left off", function()
			humanoid.attributes.AvalogLockedCosmetics =
				HttpService:JSONEncode({ "groupCosmetic", "linked", "unknown", 5 })
			open()
			j.expect(avatarState.isWearing(COSMETIC_ITEM)).toBe(true)
			j.expect(avatarState.isWearing(createItem(50))).toBe(true)
			close()
			j.expect(uploadAvatar).never.toHaveBeenCalled()
		end)

		j.it("still loads with an unreadable locked cosmetics list", function()
			for _, encoded in { "{not json", "5", 12 } :: { any } do
				humanoid.attributes.AvalogLockedCosmetics = encoded
				open()
				j.expect(avatarState.avatar()).toBeDefined()
				close()
			end
		end)

		j.it("shows a locked cosmetic's panel after reopening with it still worn", function()
			open()
			avatarState.toggle(COSMETIC_ITEM)
			flushDeferred()
			close()
			humanoid.attributes.AvalogLockedCosmetics = HttpService:JSONEncode({ "groupCosmetic" })
			open()
			j.expect(inspectState.item().cosmeticId).toBe("groupCosmetic")
			inspectState.close()
			avatarState.toggle(COSMETIC_ITEM)
			flushDeferred()
			close()
			humanoid.attributes.AvalogLockedCosmetics = nil
			open()
			j.expect(inspectState.item()).toBeNil()
		end)

		j.it("ignores a character that loads after the menu was reopened", function()
			const slowHumanoid = createHumanoid()
			slowHumanoid.face = 1
			const quickCharacter = player.Character
			humanoid.face = 2
			player.Character = {
				WaitForChild = function()
					task.wait(5)
					return slowHumanoid
				end,
			}
			open()
			j.expect(avatarState.avatar()).toBeNil()
			close()
			player.Character = quickCharacter
			open()
			j.jest.advanceTimersByTime(5000)
			j.expect(avatarState.avatar().face).toBe(2)
		end)

		j.it("stays empty when the character has no Humanoid", function()
			humanoid = nil
			open()
			j.expect(avatarState.avatar()).toBeNil()
			close()
			j.expect(uploadAvatar).never.toHaveBeenCalled()
		end)

		j.describe("purchases", function()
			j.it("offers to save the outfit once everything is owned", function()
				open()
				avatarState.toggle(createItem(1))
				promptPurchase.mockReturnValue(true)
				avatarState.purchase()
				j.expect(promptPurchase.mock.calls[1][2][1].id).toBe(1)
				j.expect(promptPurchase.mock.calls[1][2][1].price).toBe(10)
				j.expect(promptSaveAvatar).toHaveBeenCalledTimes(1)
			end)

			j.it("doesn't offer to save when something wasn't bought", function()
				open()
				promptPurchase.mockReturnValue(false)
				avatarState.purchase()
				j.expect(promptSaveAvatar).never.toHaveBeenCalled()
			end)

			j.it("doesn't offer to save after another purchase started", function()
				open()
				promptPurchase.mockImplementationOnce(function()
					task.wait(1)
					return true
				end)
				promptPurchase.mockReturnValue(true)
				avatarState.purchase()
				avatarState.purchaseItem(createItem(1))
				j.jest.advanceTimersByTime(1000)
				j.expect(promptPurchase).toHaveBeenCalledTimes(2)
				j.expect(promptSaveAvatar).never.toHaveBeenCalled()
			end)
		end)
	end)

	j.describe("locked cosmetics", function()
		j.it("only locks cosmetics that have a group", function()
			j.expect(avatarState.isCosmeticLocked(COSMETIC_ITEM)).toBe(true)
			j.expect(avatarState.isCosmeticLocked({ cosmeticId = "wings" })).toBe(false)
			j.expect(avatarState.isCosmeticLocked({ cosmeticId = "unknown" })).toBe(false)
			j.expect(avatarState.isCosmeticLocked(createItem(1))).toBe(false)
		end)

		j.it("ignores joining for an item without a group", function()
			const promptJoin = j.jest.fn()
			services.GroupService = { PromptJoinAsync = promptJoin }
			load(false)
			avatarState.joinGroup(createItem(1))
			j.expect(promptJoin).never.toHaveBeenCalled()
		end)
	end)
end)
