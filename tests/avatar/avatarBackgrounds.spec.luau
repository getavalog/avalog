const j = require("@devPackages/JestGlobals")
local createFakePlayer = require("../support/createFakePlayer")
local createFakePlayers = require("../support/createFakePlayers")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const net = mockNet()
const services: { [string]: any } = {}
mockServices(services)

const PROFILE_ATTRIBUTE = "AvalogProfileBackground"

const function createBackgroundModel(): Model
	const model = Instance.new("Model")
	const background = Instance.new("Folder")
	const imageId = Instance.new("IntValue")
	imageId.Name = "ImageId"
	imageId.Parent = background
	const color = Instance.new("Color3Value")
	color.Name = "Color"
	color.Parent = background
	background.Parent = model
	return model
end

j.describe("avatarBackgrounds", function()
	local avatarBackgrounds: any
	local loadAsset: any
	local getProfile: any
	local assetTypeId: number
	local warnMock: any
	local player: any

	const function getFolder(): Folder
		return services.ReplicatedStorage:FindFirstChild("AvalogBackgrounds")
	end

	const function request(assetId: number)
		task.spawn(net.callbacks.requestBackground, player, assetId)
	end

	j.beforeEach(function()
		j.jest.resetModules()
		j.jest.useFakeTimers()
		warnMock = spyOnWarn()
		assetTypeId = Enum.AssetType.AvatarBackground.Value
		loadAsset = j.jest.fn(createBackgroundModel)
		getProfile = j.jest.fn(function()
			return { BackgroundAssetId = 77 }
		end)
		player = createFakePlayer(1)
		services.Players = createFakePlayers({ player })
		services.Players.GetProfileConfigurationFromUserIdAsync = getProfile
		services.ReplicatedStorage = Instance.new("Folder")
		services.AssetService = { LoadAssetAsync = loadAsset }
		services.MarketplaceService = {
			GetProductInfoAsync = function()
				return { AssetTypeId = assetTypeId }
			end,
		}
		avatarBackgrounds = require("@src/avatar/avatarBackgrounds") :: any
		avatarBackgrounds.start()
		return nil
	end)

	j.afterEach(function()
		avatarBackgrounds.destroy()
		j.jest.useRealTimers()
		return nil
	end)

	j.describe("requests", function()
		j.it("replicates a background under its id, once", function()
			request(5)
			request(5)
			j.expect(#getFolder():GetChildren()).toBe(1)
			j.expect(getFolder():FindFirstChild("5")).toBeDefined()
			j.expect(loadAsset).toHaveBeenCalledTimes(1)
		end)

		j.it("ignores ids that aren't whole and positive", function()
			for _, assetId in { 0, -5, 1.5, 0 / 0, math.huge } do
				request(assetId)
			end
			j.expect(loadAsset).never.toHaveBeenCalled()
		end)

		j.it("won't load any other type of asset", function()
			assetTypeId = Enum.AssetType.Model.Value
			request(5)
			j.expect(loadAsset).never.toHaveBeenCalled()
		end)

		j.it("doesn't load the same background twice at once", function()
			loadAsset.mockImplementation(function()
				task.wait(1)
				return createBackgroundModel()
			end)
			request(5)
			request(5)
			j.jest.advanceTimersByTime(1000)
			j.expect(loadAsset).toHaveBeenCalledTimes(1)
		end)

		j.it("retries a failed load, and can be asked again after giving up", function()
			loadAsset.mockImplementation(function()
				error("HTTP 500")
			end)
			request(5)
			j.jest.advanceTimersByTime(2000)
			j.jest.advanceTimersByTime(4000)
			j.expect(loadAsset).toHaveBeenCalledTimes(3)
			loadAsset.mockImplementation(createBackgroundModel)
			request(5)
			j.expect(getFolder():FindFirstChild("5")).toBeDefined()
		end)

		j.it("warns about an asset without a background folder", function()
			loadAsset.mockImplementation(function()
				const model = Instance.new("Model")
				const incomplete = Instance.new("Folder")
				incomplete.Parent = model
				return model
			end)
			request(5)
			j.expect(getFolder():GetChildren()).toEqual({})
			j.expect(warnMock).toHaveBeenCalledTimes(1)
		end)

		j.it("drops a background that arrives after it's destroyed", function()
			loadAsset.mockImplementation(function()
				task.wait(1)
				return createBackgroundModel()
			end)
			request(5)
			avatarBackgrounds.destroy()
			avatarBackgrounds.start()
			j.jest.advanceTimersByTime(1000)
			j.expect(getFolder():GetChildren()).toEqual({})
		end)

		j.it("limits requests per player", function()
			for assetId = 1, 25 do
				request(assetId)
			end
			j.expect(loadAsset).toHaveBeenCalledTimes(20)
			j.jest.advanceTimersByTime(10100)
			request(30)
			j.expect(loadAsset).toHaveBeenCalledTimes(21)
		end)
	end)

	j.describe("profile backgrounds", function()
		j.it("lists them for players already here and those who join", function()
			const late = createFakePlayer(2)
			services.Players.join(late)
			j.expect(player:GetAttribute(PROFILE_ATTRIBUTE)).toBe(77)
			j.expect(late:GetAttribute(PROFILE_ATTRIBUTE)).toBe(77)
		end)

		j.it("uses 0 for a profile without one", function()
			getProfile.mockReturnValue({})
			const late = createFakePlayer(2)
			services.Players.join(late)
			j.expect(late:GetAttribute(PROFILE_ATTRIBUTE)).toBe(0)
		end)

		j.it("leaves it unset when every request fails", function()
			getProfile.mockImplementation(function()
				error("HTTP 500")
			end)
			const late = createFakePlayer(2)
			services.Players.join(late)
			j.jest.advanceTimersByTime(2000)
			j.jest.advanceTimersByTime(4000)
			j.expect(getProfile).toHaveBeenCalledTimes(4)
			j.expect(late:GetAttribute(PROFILE_ATTRIBUTE)).toBeNil()
		end)

		j.it("skips a player who left while it loaded", function()
			getProfile.mockImplementation(function()
				task.wait(1)
				return { BackgroundAssetId = 77 }
			end)
			const late = createFakePlayer(2)
			services.Players.join(late)
			services.Players.leave(late)
			j.jest.advanceTimersByTime(1000)
			j.expect(late:GetAttribute(PROFILE_ATTRIBUTE)).toBeNil()
		end)
	end)
end)
