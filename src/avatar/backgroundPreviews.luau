local ReplicatedStorage = game:GetService("ReplicatedStorage")

local net = require("@net/client")
local constants = require("@src/constants")

export type Background = {
	imageId: number,
	color: Color3,
}

local backgroundFolder: Instance? = nil
local isWaitingForFolder = false
const requestTimes: { [number]: number } = {}
const listeners: { [{}]: () -> () } = {}

const function notifyListeners()
	for _, listener in listeners do
		task.spawn(listener)
	end
end

const function watchFolder(folder: Instance)
	backgroundFolder = folder
	folder.ChildAdded:Connect(notifyListeners)
	notifyListeners()
end

const function findFolder(): Instance?
	if backgroundFolder ~= nil then
		return backgroundFolder
	end

	const folder = ReplicatedStorage:FindFirstChild(constants.backgrounds.folderName)
	if folder ~= nil then
		watchFolder(folder)
		return folder
	end

	if not isWaitingForFolder then
		isWaitingForFolder = true
		task.spawn(function()
			watchFolder(ReplicatedStorage:WaitForChild(constants.backgrounds.folderName))
		end)
	end
	return nil
end

const function readBackground(instance: Instance): Background?
	const imageId = instance:FindFirstChild("ImageId")
	const color = instance:FindFirstChild("Color")
	if imageId == nil or not imageId:IsA("IntValue") or color == nil or not color:IsA("Color3Value") then
		return nil
	end
	return {
		imageId = imageId.Value,
		color = color.Value,
	}
end

--[[
AvatarBackground assets for the client's preview, loaded by the server on request. Client only.
]]
const backgroundPreviews = {}

--[[
Returns a background once the server has replicated it. Until then, asks the server to load it (again after
`constants.backgrounds.requestRetrySeconds`, in case loading failed) and returns nil. Doesn't yield.
]]
function backgroundPreviews.find(assetId: number): Background?
	const folder = findFolder()
	const instance = if folder ~= nil then folder:FindFirstChild(tostring(assetId)) else nil
	if instance ~= nil then
		return readBackground(instance)
	end

	const lastRequestTime = requestTimes[assetId]
	if lastRequestTime == nil or os.clock() - lastRequestTime > constants.backgrounds.requestRetrySeconds then
		requestTimes[assetId] = os.clock()
		net.requestBackground.fire(assetId)
	end
	return nil
end

--[[
Calls `listener` whenever a background arrives. Returns a function that disconnects it.
]]
function backgroundPreviews.onBackgroundAdded(listener: () -> ()): () -> ()
	const key = {}
	listeners[key] = listener
	return function()
		listeners[key] = nil
	end
end

return backgroundPreviews
