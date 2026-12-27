local ReplicatedStorage = game:GetService("ReplicatedStorage")

local net = require("@net/client")
local constants = require("@src/constants")

local modelFolder: Instance? = nil
local isWaitingForFolder = false
const requestTimes: { [string]: number } = {}
const listeners: { [{}]: () -> () } = {}

const function notifyListeners()
	for _, listener in listeners do
		task.spawn(listener)
	end
end

const function watchFolder(folder: Instance)
	modelFolder = folder
	folder.ChildAdded:Connect(notifyListeners)
	notifyListeners()
end

const function findFolder(): Instance?
	if modelFolder ~= nil then
		return modelFolder
	end

	const folder = ReplicatedStorage:FindFirstChild(constants.cosmetics.modelFolderName)
	if folder ~= nil then
		watchFolder(folder)
		return folder
	end

	if not isWaitingForFolder then
		isWaitingForFolder = true
		task.spawn(function()
			watchFolder(ReplicatedStorage:WaitForChild(constants.cosmetics.modelFolderName))
		end)
	end
	return nil
end

--[[
Cosmetic models for the client's preview, loaded by the server on request. Client only.
]]
const cosmeticPreviewModels = {}

--[[
Returns a cosmetic's Accessory once the server has replicated it. Until then, asks the server to load it (again after
`constants.cosmetics.requestRetrySeconds`, in case loading failed) and returns nil. Always nil while cosmetic loading
is disabled. Doesn't yield.
]]
function cosmeticPreviewModels.find(cosmeticId: string): Accessory?
	if constants.cosmetics.isLoadingDisabled then
		return nil
	end
	const folder = findFolder()
	const model = if folder ~= nil then folder:FindFirstChild(cosmeticId) else nil
	if model ~= nil and model:IsA("Accessory") then
		return model
	end

	const lastRequestTime = requestTimes[cosmeticId]
	if lastRequestTime == nil or os.clock() - lastRequestTime > constants.cosmetics.requestRetrySeconds then
		requestTimes[cosmeticId] = os.clock()
		net.requestCosmetic.fire(cosmeticId)
	end
	return nil
end

--[[
Calls `listener` whenever a model arrives. Returns a function that disconnects it.
]]
function cosmeticPreviewModels.onModelAdded(listener: () -> ()): () -> ()
	const key = {}
	listeners[key] = listener
	return function()
		listeners[key] = nil
	end
end

return cosmeticPreviewModels
