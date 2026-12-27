const j = require("@devPackages/JestGlobals")
local createFakeRunService = require("../support/createFakeRunService")
local flushDeferred = require("../support/flushDeferred")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")

const net = mockNet()
const services: { [string]: any } = {}
mockServices(services)

const function createFolder(name: string): Folder
	const folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = services.ReplicatedStorage
	return folder
end

j.beforeEach(function()
	j.jest.resetModules()
	j.jest.useFakeTimers()
	net.requestCosmetic.fire.mockReset()
	net.requestBackground.fire.mockReset()
	services.ReplicatedStorage = Instance.new("Folder")
	services.RunService = createFakeRunService()
	return nil
end)

j.afterEach(function()
	j.jest.useRealTimers()
	return nil
end)

j.describe("cosmeticPreviewModels", function()
	local previews: any
	j.beforeEach(function()
		previews = require("@src/avatar/cosmeticPreviewModels") :: any
		return nil
	end)

	j.it("returns a replicated model without asking for it", function()
		const accessory = Instance.new("Accessory")
		accessory.Name = "wings"
		accessory.Parent = createFolder("AvalogCosmetics")
		j.expect(previews.find("wings")).toBe(accessory)
		j.expect(net.requestCosmetic.fire).never.toHaveBeenCalled()
	end)

	j.it("asks for each missing model, and again after 30 seconds", function()
		createFolder("AvalogCosmetics")
		j.expect(previews.find("wings")).toBeNil()
		previews.find("wings")
		previews.find("halo")
		j.expect(net.requestCosmetic.fire.mock.calls).toEqual({ { "wings" }, { "halo" } })
		j.jest.advanceTimersByTime(30000)
		previews.find("wings")
		j.expect(net.requestCosmetic.fire).toHaveBeenCalledTimes(2)
		j.jest.advanceTimersByTime(100)
		previews.find("wings")
		j.expect(net.requestCosmetic.fire).toHaveBeenCalledTimes(3)
	end)

	j.it("never asks for models in Studio", function()
		j.jest.resetModules()
		services.RunService = createFakeRunService({ IsStudio = true })
		const constants: any = require("@src/constants")
		constants.cosmetics.isLoadingDisabled = true
		previews = require("@src/avatar/cosmeticPreviewModels") :: any
		const accessory = Instance.new("Accessory")
		accessory.Name = "wings"
		accessory.Parent = createFolder("AvalogCosmetics")
		j.expect(previews.find("wings")).toBeNil()
		j.expect(previews.find("halo")).toBeNil()
		j.expect(net.requestCosmetic.fire).never.toHaveBeenCalled()
	end)

	j.it("ignores something other than an Accessory with the same name", function()
		const impostor = Instance.new("Part")
		impostor.Name = "wings"
		impostor.Parent = createFolder("AvalogCosmetics")
		j.expect(previews.find("wings")).toBeNil()
	end)

	j.it("tells listeners when the folder or a model arrives, until they disconnect", function()
		j.jest.useRealTimers()
		const listener, callListener = j.jest.fn()
		const disconnect = previews.onModelAdded(callListener)
		previews.find("wings")
		const folder = createFolder("AvalogCosmetics")
		task.wait(0.1)
		j.expect(listener).toHaveBeenCalledTimes(1)
		Instance.new("Accessory", folder)
		task.wait(0.1)
		j.expect(listener).toHaveBeenCalledTimes(2)
		disconnect()
		Instance.new("Accessory", folder)
		task.wait(0.1)
		j.expect(listener).toHaveBeenCalledTimes(2)
	end)
end)

j.describe("backgroundPreviews", function()
	local previews: any
	j.beforeEach(function()
		previews = require("@src/avatar/backgroundPreviews") :: any
		return nil
	end)

	const function createBackground(name: string, folder: Folder): Folder
		const background = Instance.new("Folder")
		background.Name = name
		const imageId = Instance.new("IntValue")
		imageId.Name = "ImageId"
		imageId.Value = 12
		imageId.Parent = background
		const color = Instance.new("Color3Value")
		color.Name = "Color"
		color.Value = Color3.new(1, 0, 0)
		color.Parent = background
		background.Parent = folder
		return background
	end

	j.it("reads a replicated background", function()
		createBackground("5", createFolder("AvalogBackgrounds"))
		j.expect(previews.find(5)).toEqual({
			imageId = 12,
			color = Color3.new(1, 0, 0),
		})
		j.expect(net.requestBackground.fire).never.toHaveBeenCalled()
	end)

	j.it("returns nil for an incomplete background without asking again", function()
		const background = createBackground("5", createFolder("AvalogBackgrounds"))
		const color: any = background:FindFirstChild("Color")
		color:Destroy()
		j.expect(previews.find(5)).toBeNil()
		j.expect(net.requestBackground.fire).never.toHaveBeenCalled()
	end)

	j.it("asks for a missing background, and again after 30 seconds", function()
		createFolder("AvalogBackgrounds")
		previews.find(5)
		previews.find(5)
		j.expect(net.requestBackground.fire.mock.calls).toEqual({ { 5 } })
		j.jest.advanceTimersByTime(30100)
		previews.find(5)
		j.expect(net.requestBackground.fire).toHaveBeenCalledTimes(2)
	end)

	j.it("tells listeners when a background arrives", function()
		const folder = createFolder("AvalogBackgrounds")
		const listener, callListener = j.jest.fn()
		previews.find(5)
		previews.onBackgroundAdded(callListener)
		createBackground("5", folder)
		flushDeferred()
		j.expect(listener).toHaveBeenCalled()
	end)
end)
