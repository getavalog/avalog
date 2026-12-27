local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local net = require("@net/server")
local constants = require("@src/constants")
local getProductInfo = require("@src/utils/getProductInfo")

local backgroundFolder: Folder? = nil
local disconnectRequest: (() -> ())? = nil
local connections: { RBXScriptConnection } = {}
const loadingAssetIds: { [number]: true } = {}
const requestTimes: { [Player]: { number } } = {}

const function getBackgroundFolder(): Folder
	if backgroundFolder ~= nil then
		return backgroundFolder
	end

	const folder = Instance.new("Folder")
	folder.Name = constants.backgrounds.folderName
	folder.Parent = ReplicatedStorage
	backgroundFolder = folder
	return folder
end

--[[
Runs `request` up to `constants.backgrounds.loadAttempts` times, waiting longer after each failure. Yields. Returns
whether it succeeded and its result or last error.
]]
const function retry(description: string, request: () -> any): (boolean, any)
	local lastError: any = nil
	for attempt = 1, constants.backgrounds.loadAttempts do
		const success, result = pcall(request)
		if success then
			return true, result
		end

		lastError = result
		warn(`{description} failed (attempt {attempt}):`, result)
		if attempt < constants.backgrounds.loadAttempts then
			task.wait(constants.backgrounds.loadRetryDelaySeconds * attempt)
		end
	end
	return false, lastError
end

--[[
An AvatarBackground asset is a Folder holding an `ImageId` IntValue and a `Color` Color3Value.
]]
const function isBackground(instance: Instance): boolean
	const imageId = instance:FindFirstChild("ImageId")
	const color = instance:FindFirstChild("Color")
	return instance:IsA("Folder")
		and imageId ~= nil
		and imageId:IsA("IntValue")
		and color ~= nil
		and color:IsA("Color3Value")
end

--[[
Loads an AvatarBackground asset into the replicated background folder, named after its id, unless it's there already
or loading. Assets of any other type are ignored. Yields.
]]
const function loadBackground(assetId: number)
	const folder = getBackgroundFolder()
	const name = tostring(assetId)
	if folder:FindFirstChild(name) ~= nil or loadingAssetIds[assetId] then
		return
	end

	loadingAssetIds[assetId] = true
	const info = getProductInfo(assetId, Enum.InfoType.Asset)
	if info == nil or info.AssetTypeId ~= Enum.AssetType.AvatarBackground.Value then
		loadingAssetIds[assetId] = nil
		return
	end

	const success, result = retry(`Loading background {assetId}`, function()
		return AssetService:LoadAssetAsync(assetId)
	end)
	loadingAssetIds[assetId] = nil
	if not success then
		return
	end

	const model = result :: Instance
	local background: Instance? = nil
	for _, descendant in model:GetDescendants() do
		if isBackground(descendant) then
			background = descendant
			break
		end
	end
	if background == nil then
		warn(`Background {assetId} has no AvatarBackground folder`)
	elseif backgroundFolder == folder then
		background.Name = name
		background.Parent = folder
	end
	model:Destroy()
end

--[[
Lists the player's Roblox profile background on them as `constants.backgrounds.profileAttribute` (0 for none), so the
client can wear it when no Avalog avatar is saved. Left unset if it can't be fetched. Yields.
]]
const function readProfileBackground(player: Player)
	const success, result = retry(`Getting {player.Name}'s profile background`, function()
		return Players:GetProfileConfigurationFromUserIdAsync(player.UserId)
	end)
	if not success or type(result) ~= "table" or player.Parent == nil then
		return
	end

	const backgroundAssetId = result.BackgroundAssetId
	player:SetAttribute(
		constants.backgrounds.profileAttribute,
		if type(backgroundAssetId) == "number" then backgroundAssetId else 0
	)
end

const function isRateLimited(player: Player): boolean
	local times = requestTimes[player]
	if times == nil then
		times = {}
		requestTimes[player] = times
	end

	const now = os.clock()
	while times[1] ~= nil and now - times[1] > constants.backgrounds.requestWindowSeconds do
		table.remove(times, 1)
	end
	if #times >= constants.backgrounds.maxRequestsPerWindow then
		return true
	end
	table.insert(times, now)
	return false
end

const avatarBackgrounds = {}

function avatarBackgrounds.start()
	if disconnectRequest ~= nil then
		return
	end

	getBackgroundFolder()
	disconnectRequest = net.requestBackground.setCallback(function(player, assetId)
		if assetId > 0 and assetId % 1 == 0 and not isRateLimited(player) then
			loadBackground(assetId)
		end
	end)

	table.insert(
		connections,
		Players.PlayerAdded:Connect(function(player)
			readProfileBackground(player)
		end)
	)
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player)
			requestTimes[player] = nil
		end)
	)
	for _, player in Players:GetPlayers() do
		task.spawn(readProfileBackground, player)
	end
end

function avatarBackgrounds.destroy()
	if disconnectRequest ~= nil then
		disconnectRequest()
		disconnectRequest = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if backgroundFolder ~= nil then
		backgroundFolder:Destroy()
		backgroundFolder = nil
	end
	table.clear(requestTimes)
	table.clear(loadingAssetIds)
end

return avatarBackgrounds
