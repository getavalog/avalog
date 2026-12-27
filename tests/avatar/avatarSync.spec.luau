const HttpService = game:GetService("HttpService")

const j = require("@devPackages/JestGlobals")
local avalogModule = require("../support/avalogModule")
local createAvatarData = require("../support/createAvatarData")
local createFakePlayer = require("../support/createFakePlayer")
local createFakePlayers = require("../support/createFakePlayers")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const net = mockNet()
const services: { [string]: any } = {}
mockServices(services)

const getSavedAvatar = j.jest.fn()
const saveAvatar = j.jest.fn()
local lockedCosmeticIds: { string } = {}
local unloadedCosmeticIds: { string } = {}
const getRobloxAvatar = j.jest.fn()
j.jest.mock(avalogModule.playerData, function()
	return {
		getAvatar = getSavedAvatar,
		setAvatar = saveAvatar,
	}
end)
j.jest.mock(avalogModule.avatar.cosmeticModels, function()
	return {
		resolve = function()
			return {}, lockedCosmeticIds, unloadedCosmeticIds
		end,
	}
end)
j.jest.mock(avalogModule.utils.getSavedAvatarDescription, function()
	return getRobloxAvatar
end)

local HumanoidDescriber = require("@src/utils/HumanoidDescriber")

j.describe("avatarSync", function()
	local avatarSync: any
	local avatarLock: any
	local humanoid: any
	local player: any
	local warnMock: any
	local permissions: any

	const function createHumanoid(): any
		const attributes: { [string]: any } = {}
		return {
			attributes = attributes,
			ApplyDescriptionReset = j.jest.fn(),
			SetAttribute = function(_, name, value)
				attributes[name] = value
			end,
			GetAppliedDescription = function()
				const description = Instance.new("HumanoidDescription")
				description.Face = 33
				return description
			end,
		}
	end

	const function createCharacter(characterHumanoid: any): any
		return {
			FindFirstChildOfClass = function()
				return characterHumanoid
			end,
		}
	end

	const function createNetAvatar(overrides: { [string]: any }?): any
		return createAvatarData(overrides)
	end

	const function appliedFace(call: number): number
		return humanoid.ApplyDescriptionReset.mock.calls[call][2].Face
	end

	j.beforeEach(function()
		j.jest.resetModules()
		j.jest.useFakeTimers()
		warnMock = spyOnWarn()
		getSavedAvatar.mockReset()
		saveAvatar.mockReset()
		getRobloxAvatar.mockReset()
		lockedCosmeticIds = {}
		unloadedCosmeticIds = {}
		humanoid = createHumanoid()
		player = createFakePlayer(1, { Character = createCharacter(humanoid) })
		services.Players = createFakePlayers({ player })
		permissions = require("@src/permissions") :: any
		permissions.set(permissions.allGranted)
		avatarSync = require("@src/avatar/avatarSync") :: any
		avatarLock = require("@src/avatar/avatarLock") :: any
		avatarSync.start()
		return nil
	end)

	j.afterEach(function()
		avatarSync.destroy()
		j.jest.useRealTimers()
		return nil
	end)

	j.describe("uploads", function()
		j.it("applies and saves an avatar, with enums decoded and makeup sorted", function()
			net.callbacks.updateAvatar(
				player,
				createNetAvatar({
					face = 5,
					accessories = {
						{
							AssetId = 1,
							AccessoryType = Enum.AccessoryType.Hat.Value,
							IsLayered = false,
						},
					},
					makeup = {
						{
							AssetId = 2,
							MakeupType = Enum.MakeupType.Lip.Value,
							Order = 2,
						},
						{
							AssetId = 3,
							MakeupType = Enum.MakeupType.Eye.Value,
							Order = 1,
						},
					},
				})
			)
			j.expect(appliedFace(1)).toBe(5)
			const saved = saveAvatar.mock.calls[1][2]
			j.expect(saved.accessories[1].AccessoryType).toBe(Enum.AccessoryType.Hat)
			j.expect(saved.makeup[1].AssetId).toBe(3)
			j.expect(saved.makeup[2].MakeupType).toBe(Enum.MakeupType.Lip)
		end)

		j.it("applies and saves accessory adjustments", function()
			const adjustment = {
				Position = Vector3.new(0.125, 0, -0.125),
				Rotation = Vector3.new(10, 20, -30),
				Scale = Vector3.new(1, 0.875, 1.125),
			}
			net.callbacks.updateAvatar(
				player,
				createNetAvatar({
					accessories = {
						{
							AssetId = 1,
							AccessoryType = Enum.AccessoryType.Hat.Value,
							IsLayered = false,
							Position = adjustment.Position,
							Rotation = adjustment.Rotation,
							Scale = adjustment.Scale,
						},
					},
				})
			)
			const description = humanoid.ApplyDescriptionReset.mock.calls[1][2]
			const applied = description:GetAccessories(true)[1]
			const saved = saveAvatar.mock.calls[1][2].accessories[1]
			for field, value in adjustment :: { [string]: Vector3 } do
				j.expect(applied[field]).toBe(value)
				j.expect(saved[field]).toBe(value)
			end
		end)

		j.it("applies and saves the head shape and static face", function()
			const avatar = createNetAvatar({
				headShape = "Blockhead",
				staticFacialAnimation = true,
			})
			avatar.bodyParts.head = 501
			net.callbacks.updateAvatar(player, avatar)
			const description = humanoid.ApplyDescriptionReset.mock.calls[1][2]
			const applied = HumanoidDescriber.readDescription(description)
			const saved = saveAvatar.mock.calls[1][2]
			for _, data in { applied, saved } do
				j.expect(data.headShape).toBe("Blockhead")
				j.expect(data.staticFacialAnimation).toBe(true)
			end
		end)

		j.it("clamps scales", function()
			const avatar = createNetAvatar()
			avatar.scale.height = 50
			net.callbacks.updateAvatar(player, avatar)
			j.expect(saveAvatar.mock.calls[1][2].scale.height).toBe(1.05)
		end)

		j.it("rejects unknown enum values and NaN scales", function()
			const nanScale = createNetAvatar()
			nanScale.scale.width = 0 / 0
			const invalidAvatars = {
				nanScale,
				createNetAvatar({
					accessories = {
						{
							AssetId = 1,
							AccessoryType = 9999,
							IsLayered = false,
						},
					},
				}),
				createNetAvatar({
					makeup = {
						{
							AssetId = 1,
							MakeupType = 9999,
							Order = 1,
						},
					},
				}),
			}
			for _, avatar in invalidAvatars do
				net.callbacks.updateAvatar(player, avatar)
			end
			j.expect(humanoid.ApplyDescriptionReset).never.toHaveBeenCalled()
			j.expect(saveAvatar).never.toHaveBeenCalled()
			j.expect(warnMock).toHaveBeenCalledTimes(3)
		end)

		j.it("ignores a locked player", function()
			avatarLock.lockFor({ player })
			net.callbacks.updateAvatar(player, createNetAvatar())
			j.expect(saveAvatar).never.toHaveBeenCalled()
			avatarLock.unlockFor({ player })
			net.callbacks.updateAvatar(player, createNetAvatar())
			j.expect(saveAvatar).toHaveBeenCalledTimes(1)
		end)

		j.it("saves an avatar sent without a character", function()
			player.Character = nil
			net.callbacks.updateAvatar(player, createNetAvatar())
			j.expect(saveAvatar).toHaveBeenCalledTimes(1)
			j.expect(warnMock).never.toHaveBeenCalled()
		end)
	end)

	j.describe("applying", function()
		j.beforeEach(function()
			humanoid.ApplyDescriptionReset.mockImplementation(function()
				task.wait(1)
			end)
			return nil
		end)

		j.it("applies one at a time and skips to the latest", function()
			for face = 1, 4 do
				avatarSync.setAvatar(player, createAvatarData({ face = face }))
			end
			j.expect(humanoid.ApplyDescriptionReset).toHaveBeenCalledTimes(1)
			j.jest.advanceTimersByTime(1000)
			j.expect(humanoid.ApplyDescriptionReset).toHaveBeenCalledTimes(2)
			j.expect(appliedFace(2)).toBe(4)
			j.jest.advanceTimersByTime(1000)
			j.expect(humanoid.ApplyDescriptionReset).toHaveBeenCalledTimes(2)
		end)

		j.it("doesn't hold up other players", function()
			const otherHumanoid = createHumanoid()
			const other = createFakePlayer(2, { Character = createCharacter(otherHumanoid) })
			avatarSync.setAvatar(player, createAvatarData())
			avatarSync.setAvatar(other, createAvatarData())
			j.expect(otherHumanoid.ApplyDescriptionReset).toHaveBeenCalledTimes(1)
		end)

		j.it("stops when the player leaves", function()
			avatarSync.setAvatar(player, createAvatarData({ face = 1 }))
			avatarSync.setAvatar(player, createAvatarData({ face = 2 }))
			services.Players.leave(player)
			j.jest.advanceTimersByTime(1000)
			j.expect(humanoid.ApplyDescriptionReset).toHaveBeenCalledTimes(1)
		end)

		j.it("keeps applying after a failure", function()
			humanoid.ApplyDescriptionReset.mockImplementationOnce(function()
				error("boom")
			end)
			avatarSync.setAvatar(player, createAvatarData({ face = 1 }))
			avatarSync.setAvatar(player, createAvatarData({ face = 2 }))
			j.expect(warnMock).toHaveBeenCalledTimes(1)
			j.expect(appliedFace(2)).toBe(2)
		end)
	end)

	j.describe("cosmetics and backgrounds", function()
		j.it("takes off locked linked assets and lists the locked ids", function()
			const cloud = require("@src/cloud")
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
				},
			})
			lockedCosmeticIds = { "linked", "groupCosmetic" }
			avatarSync.setAvatar(player, createAvatarData({ face = 50 }))
			j.expect(appliedFace(1)).toBe(0)
			j.expect(HttpService:JSONDecode(humanoid.attributes.AvalogLockedCosmetics)).toEqual({
				"linked",
				"groupCosmetic",
			})
			j.expect(saveAvatar.mock.calls[1][2].face).toBe(50)

			lockedCosmeticIds = {}
			avatarSync.setAvatar(player, createAvatarData({ face = 50 }))
			j.expect(appliedFace(2)).toBe(50)
			j.expect(humanoid.attributes.AvalogLockedCosmetics).toBeNil()
		end)

		j.it("lists unloaded cosmetics with locked ones, so saving doesn't drop them", function()
			lockedCosmeticIds = { "groupCosmetic" }
			unloadedCosmeticIds = { "wings" }
			avatarSync.setAvatar(player, createAvatarData({ cosmetics = { "wings", "groupCosmetic" } }))
			j.expect(HttpService:JSONDecode(humanoid.attributes.AvalogLockedCosmetics)).toEqual({
				"groupCosmetic",
				"wings",
			})
		end)

		j.it("lists the background on the Humanoid, and clears an old one", function()
			avatarSync.setAvatar(player, createAvatarData({ background = 8 }))
			j.expect(humanoid.attributes.AvalogBackground).toBe(8)
			avatarSync.setAvatar(player, createAvatarData())
			j.expect(humanoid.attributes.AvalogBackground).toBeNil()
		end)
	end)

	j.describe("third-party assets", function()
		const function setThirdPartyAssets(isGranted: boolean, canVerify: boolean?)
			const checked = table.clone(permissions.allGranted)
			checked.thirdPartyAssets = isGranted
			checked.canVerifyThirdPartyAssets = canVerify ~= false
			permissions.set(checked)
		end

		j.it("withholds avatars while they're known to be off, but still saves them", function()
			setThirdPartyAssets(false)
			avatarSync.setAvatar(player, createAvatarData({ face = 5 }))
			j.expect(humanoid.ApplyDescriptionReset).never.toHaveBeenCalled()
			j.expect(saveAvatar).toHaveBeenCalledTimes(1)
		end)

		j.it("applies the latest withheld avatar once they're granted", function()
			setThirdPartyAssets(false)
			avatarSync.setAvatar(player, createAvatarData({ face = 5 }))
			avatarSync.setAvatar(player, createAvatarData({ face = 6 }))
			setThirdPartyAssets(true)
			j.expect(humanoid.ApplyDescriptionReset).toHaveBeenCalledTimes(1)
			j.expect(appliedFace(1)).toBe(6)
			setThirdPartyAssets(true)
			j.expect(humanoid.ApplyDescriptionReset).toHaveBeenCalledTimes(1)
		end)

		j.it("applies avatars when third-party assets can't be verified", function()
			setThirdPartyAssets(false, false)
			avatarSync.setAvatar(player, createAvatarData({ face = 5 }))
			j.expect(appliedFace(1)).toBe(5)
		end)

		j.it("waits for the first permission check", function()
			j.jest.resetModules()
			avatarSync.destroy()
			permissions = require("@src/permissions") :: any
			avatarSync = require("@src/avatar/avatarSync") :: any
			avatarSync.start()
			avatarSync.setAvatar(player, createAvatarData({ face = 5 }))
			j.expect(humanoid.ApplyDescriptionReset).never.toHaveBeenCalled()
			permissions.set(permissions.allGranted)
			j.expect(appliedFace(1)).toBe(5)
		end)
	end)

	j.describe("saved avatars", function()
		j.it("applies one whenever the character's appearance loads", function()
			getSavedAvatar.mockReturnValue(createAvatarData({ face = 9 }))
			player.CharacterAppearanceLoaded:fire()
			player.CharacterAppearanceLoaded:fire()
			j.expect(humanoid.ApplyDescriptionReset).toHaveBeenCalledTimes(2)
			j.expect(appliedFace(1)).toBe(9)
			j.expect(saveAvatar).never.toHaveBeenCalled()
		end)

		j.it("applies one to a player whose appearance had already loaded", function()
			getSavedAvatar.mockReturnValue(createAvatarData({ face = 9 }))
			const lateHumanoid = createHumanoid()
			services.Players.join(createFakePlayer(2, {
				Character = createCharacter(lateHumanoid),
				HasAppearanceLoaded = function()
					return true
				end,
			}))
			j.expect(lateHumanoid.ApplyDescriptionReset).toHaveBeenCalledTimes(1)
		end)

		j.it("leaves the character alone without one, or with one it can't apply", function()
			player.CharacterAppearanceLoaded:fire()
			const broken = createAvatarData()
			broken.scale.head = 0 / 0
			getSavedAvatar.mockReturnValue(broken)
			player.CharacterAppearanceLoaded:fire()
			j.expect(humanoid.ApplyDescriptionReset).never.toHaveBeenCalled()
			j.expect(warnMock).toHaveBeenCalledTimes(1)
		end)

		j.it("doesn't apply one that loads after the player left", function()
			getSavedAvatar.mockImplementation(function()
				task.wait(1)
				return createAvatarData()
			end)
			player.CharacterAppearanceLoaded:fire()
			services.Players.leave(player)
			j.jest.advanceTimersByTime(1000)
			j.expect(humanoid.ApplyDescriptionReset).never.toHaveBeenCalled()
		end)
	end)

	j.describe("getAvatar", function()
		j.it("prefers the saved avatar, then the character, then Roblox, then a blank one", function()
			const robloxDescription = Instance.new("HumanoidDescription")
			robloxDescription.Face = 44
			getRobloxAvatar.mockReturnValue(robloxDescription)
			getSavedAvatar.mockReturnValueOnce(createAvatarData({ face = 22 }))
			j.expect(avatarSync.getAvatar(player).face).toBe(22)
			j.expect(avatarSync.getAvatar(player).face).toBe(33)
			player.Character = nil
			j.expect(avatarSync.getAvatar(player).face).toBe(44)
			getRobloxAvatar.mockReturnValue(nil)
			j.expect(avatarSync.getAvatar(player).face).toBe(0)
		end)
	end)

	j.describe("setAvatar", function()
		j.it("errors without saving when the avatar can't be applied", function()
			const broken = createAvatarData()
			broken.scale.head = 0 / 0
			j.expect(function()
				avatarSync.setAvatar(player, broken)
			end).toThrow("scale.head is NaN")
			j.expect(saveAvatar).never.toHaveBeenCalled()
		end)

		j.it("works on a locked player, since the game asked for it", function()
			avatarLock.lockFor({ player })
			avatarSync.setAvatar(player, createAvatarData())
			j.expect(saveAvatar).toHaveBeenCalledTimes(1)
		end)
	end)

	j.it("starts once and disconnects everything when destroyed", function()
		avatarSync.start()
		j.expect(services.Players.PlayerAdded:getConnectionCount()).toBe(1)
		avatarSync.destroy()
		j.expect(net.callbacks.updateAvatar).toBeNil()
		j.expect(services.Players.PlayerAdded:getConnectionCount()).toBe(0)
		j.expect(player.CharacterAppearanceLoaded:getConnectionCount()).toBe(0)
	end)
end)
