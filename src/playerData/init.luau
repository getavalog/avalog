local Players = game:GetService("Players")

local skilift = require("@packages/skilift")
local HumanoidDescriber = require("@src/utils/HumanoidDescriber")
local config = require("@src/config")
local deepCopy = require("@src/utils/deepCopy")
local savedAvatar = require("@src/playerData/savedAvatar")

export type PlayerData = {
	avatar: savedAvatar.SavedAvatar?,
}

type Session = skilift.Session<PlayerData>

const STORE_NAME = "Avalog2PlayerData"

const sessions: { [Player]: Session } = {}
const latestData: { [Player]: PlayerData } = {}
const savingSessions: { [Session]: true } = {}
const sessionAvatars: { [string]: HumanoidDescriber.Data } = {}

local store: skilift.Store<PlayerData>? = nil
local hasStoreFailed = false
local connections: { RBXScriptConnection } = {}
local isBoundToClose = false

const function isPlayerData(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	const avatar = (value :: any).avatar
	return avatar == nil or type(avatar) == "table"
end

const function setAvatarAction(data: PlayerData, avatar: savedAvatar.SavedAvatar): PlayerData
	data.avatar = avatar
	return data
end

--[[
Returns nil if the DataStore can't be opened, such as in an unpublished place or in Studio without API access, so
the server features that start after this one still run without saving.
]]
const function getStore(): skilift.Store<PlayerData>?
	if store ~= nil or hasStoreFailed then
		return store
	end

	const success, result = pcall(function()
		return skilift.store({
			name = STORE_NAME,
			migrations = {},
			default_data = function(): PlayerData
				return {}
			end,
			schema = isPlayerData,
			pull_delay = 120,
		})
	end)
	if not success then
		hasStoreFailed = true
		warn("Player data won't be saved, since the DataStore couldn't be opened:", result)
		return nil
	end

	result:action(setAvatarAction)
	store = result
	return result
end

const function loadPlayer(player: Player)
	if sessions[player] ~= nil then
		return
	end

	const playerStore = getStore()
	if playerStore == nil then
		return
	end

	const session = playerStore:load(tostring(player.UserId))
	session:userid(player.UserId)
	session:updated(function(data)
		latestData[player] = data
	end)
	sessions[player] = session
end

const function unloadPlayer(player: Player)
	sessionAvatars[tostring(player.UserId)] = nil

	const session = sessions[player]
	if session == nil then
		return
	end

	sessions[player] = nil
	latestData[player] = nil

	savingSessions[session] = true
	session:stop()
	task.spawn(function()
		session:await()
		savingSessions[session] = nil
	end)
end

const playerData = {}

function playerData.start()
	if #connections > 0 then
		return
	end

	table.insert(connections, Players.PlayerRemoving:Connect(unloadPlayer))
	if not config.persistenceEnabled then
		return
	end

	table.insert(connections, Players.PlayerAdded:Connect(loadPlayer))
	for _, player in Players:GetPlayers() do
		loadPlayer(player)
	end

	if not isBoundToClose then
		isBoundToClose = true
		game:BindToClose(function()
			for player in sessions do
				unloadPlayer(player)
			end
			while next(savingSessions) ~= nil do
				task.wait()
			end
		end)
	end
end

function playerData.destroy()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)

	for player in sessions do
		unloadPlayer(player)
	end
	table.clear(sessionAvatars)
end

const function getSessionAvatar(player: Player): HumanoidDescriber.Data?
	const sessionAvatar = sessionAvatars[tostring(player.UserId)]
	return if sessionAvatar ~= nil then deepCopy(sessionAvatar) else nil
end

--[[
Returns the player's saved avatar, or nil if they haven't saved one. Yields until their data has loaded. Without a
usable DataStore session, returns the avatar set since they joined.
]]
function playerData.getAvatar(player: Player): HumanoidDescriber.Data?
	const session = sessions[player]
	if session == nil then
		return getSessionAvatar(player)
	end

	if not session:loaded() then
		session:await()
	end
	if sessions[player] ~= session then
		return nil
	end
	const badReason = session:bad()
	if badReason ~= nil then
		warn(`Couldn't load {player.Name}'s saved avatar, since their data session failed:`, badReason)
		return getSessionAvatar(player)
	end

	const data = latestData[player]
	if data == nil or data.avatar == nil then
		return getSessionAvatar(player)
	end
	return savedAvatar.decode(data.avatar)
end

function playerData.setAvatar(player: Player, avatar: HumanoidDescriber.Data)
	if player.Parent ~= nil then
		sessionAvatars[tostring(player.UserId)] = deepCopy(avatar)
	end

	const session = sessions[player]
	if session == nil then
		return
	end
	const badReason = session:bad()
	if badReason ~= nil then
		warn(`Couldn't save {player.Name}'s avatar, since their data session failed:`, badReason)
		return
	end

	const success, err = pcall(function()
		session:patch(setAvatarAction, savedAvatar.encode(avatar))
	end)
	if not success then
		warn(`Saving {player.Name}'s avatar failed:`, err)
	end
end

return playerData
