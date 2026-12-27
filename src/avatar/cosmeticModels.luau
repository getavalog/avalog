local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local net = require("@net/server")
local cloud = require("@src/cloud")
local constants = require("@src/constants")
local getWornCosmetics = require("@src/utils/getWornCosmetics")
local HumanoidDescriber = require("@src/utils/HumanoidDescriber")
local playerIsInGroup = require("@src/utils/playerIsInGroup")
local playerOwnsItem = require("@src/utils/playerOwnsItem")

type Cosmetic = cloud.Cosmetic

local modelFolder: Folder? = nil
local disconnectRequest: (() -> ())? = nil
local playerRemovingConnection: RBXScriptConnection? = nil
const waitingThreads: { [string]: { thread } } = {}
const requestTimes: { [Player]: { number } } = {}

const function getModelFolder(): Folder
	if modelFolder ~= nil then
		return modelFolder
	end

	const folder = Instance.new("Folder")
	folder.Name = constants.cosmetics.modelFolderName
	folder.Parent = ReplicatedStorage
	modelFolder = folder
	return folder
end

--[[
Loads a cosmetic's Accessory, retrying failed requests. Yields. Returns nil if every attempt failed or the model has
no Accessory.
]]
const function loadModel(cosmetic: Cosmetic): Accessory?
	for attempt = 1, constants.cosmetics.loadAttempts do
		const success, result = pcall(function()
			return AssetService:LoadAssetAsync(cloud.modelAssetId(cosmetic))
		end)
		if success then
			const accessory = result:FindFirstChildWhichIsA("Accessory", true)
			if accessory == nil then
				warn(`Cosmetic {cosmetic.id}'s model {cosmetic.modelId} has no Accessory`)
			else
				accessory.Parent = nil
			end
			result:Destroy()
			return accessory
		end

		warn(`Loading cosmetic {cosmetic.id} failed (attempt {attempt}):`, result)
		if attempt < constants.cosmetics.loadAttempts then
			task.wait(constants.cosmetics.loadRetryDelaySeconds * attempt)
		end
	end
	return nil
end

const cosmeticModels = {}

--[[
Returns a cosmetic's Accessory, loading it into the replicated model folder the first time. Calls made while it loads
wait for the same load. Yields. Returns nil if it can't be loaded; the next call tries again. Never loads in Studio
outside Avalog's development place, where group-owned games can't load group-owned cosmetic models.
]]
function cosmeticModels.get(cosmetic: Cosmetic): Accessory?
	if constants.cosmetics.isLoadingDisabled then
		return nil
	end
	const folder = getModelFolder()
	const id = cosmetic.id
	const existing = folder:FindFirstChild(id)
	if existing ~= nil then
		return existing :: Accessory
	end

	const waiting = waitingThreads[id]
	if waiting ~= nil then
		table.insert(waiting, coroutine.running())
		return coroutine.yield()
	end

	const threads: { thread } = {}
	waitingThreads[id] = threads
	const accessory = loadModel(cosmetic)
	if accessory ~= nil then
		accessory.Name = id
		if cloud.linkedAssetId(cosmetic) == nil then
			accessory:SetAttribute(constants.cosmetics.idAttribute, id)
		end
		accessory.Parent = folder
	end

	waitingThreads[id] = nil
	for _, thread in threads do
		task.spawn(thread, accessory)
	end
	return accessory
end

--[[
Whether a player may wear a cosmetic on their character. Members of its group can; otherwise linked cosmetics need
their catalog asset owned, and catalog-less ones without a group are free. Yields.
]]
function cosmeticModels.canUse(player: Player, cosmetic: Cosmetic): boolean
	const groupId = cloud.groupId(cosmetic)
	if groupId ~= nil and playerIsInGroup(player, groupId) then
		return true
	end
	const linkedAssetId = cloud.linkedAssetId(cosmetic)
	if linkedAssetId ~= nil then
		return playerOwnsItem(player, linkedAssetId)
	end
	return groupId == nil
end

--[[
The Accessories to apply for the cosmetics an avatar wears, the ids of worn cosmetics the player can't use yet, and
the ids of usable ones whose model couldn't be loaded. Yields.
]]
function cosmeticModels.resolve(player: Player, data: HumanoidDescriber.Data): ({ Instance }, { string }, { string })
	const accessories: { Instance } = {}
	const lockedIds: { string } = {}
	const unloadedIds: { string } = {}
	for _, cosmetic in getWornCosmetics(data) do
		if not cosmeticModels.canUse(player, cosmetic) then
			table.insert(lockedIds, cosmetic.id)
			continue
		end

		const accessory = cosmeticModels.get(cosmetic)
		if accessory ~= nil then
			table.insert(accessories, accessory)
		else
			table.insert(unloadedIds, cosmetic.id)
		end
	end
	return accessories, lockedIds, unloadedIds
end

const function isRateLimited(player: Player): boolean
	local times = requestTimes[player]
	if times == nil then
		times = {}
		requestTimes[player] = times
	end

	const now = os.clock()
	while times[1] ~= nil and now - times[1] > constants.cosmetics.requestWindowSeconds do
		table.remove(times, 1)
	end
	if #times >= constants.cosmetics.maxRequestsPerWindow then
		return true
	end
	table.insert(times, now)
	return false
end

function cosmeticModels.start()
	if disconnectRequest ~= nil then
		return
	end

	getModelFolder()
	-- Any player may load any cosmetic's model, since locked cosmetics can still be tried on in the preview
	disconnectRequest = net.requestCosmetic.setCallback(function(player, cosmeticId)
		const cosmetic = cloud.getCosmetic(cosmeticId)
		if cosmetic ~= nil and not isRateLimited(player) then
			cosmeticModels.get(cosmetic)
		end
	end)
	playerRemovingConnection = Players.PlayerRemoving:Connect(function(player)
		requestTimes[player] = nil
	end)
end

function cosmeticModels.destroy()
	if disconnectRequest ~= nil then
		disconnectRequest()
		disconnectRequest = nil
	end
	if playerRemovingConnection ~= nil then
		playerRemovingConnection:Disconnect()
		playerRemovingConnection = nil
	end
	if modelFolder ~= nil then
		modelFolder:Destroy()
		modelFolder = nil
	end
	table.clear(requestTimes)
end

return cosmeticModels
