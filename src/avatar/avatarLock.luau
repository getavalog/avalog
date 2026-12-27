local Players = game:GetService("Players")

local net = require("@net/server")

const lockedPlayers: { [Player]: true } = {}
local isLockedByDefault = false

local connections: { RBXScriptConnection } = {}

const function setPlayerLocked(player: Player, isLocked: boolean)
	if player.Parent == nil then
		return
	end
	lockedPlayers[player] = if isLocked then true else nil
	net.setLocked.fire(player, isLocked)
end

const avatarLock = {}

function avatarLock.isLocked(player: Player): boolean
	return lockedPlayers[player] == true
end

function avatarLock.lockFor(players: { Player })
	for _, player in players do
		setPlayerLocked(player, true)
	end
end

function avatarLock.unlockFor(players: { Player })
	for _, player in players do
		setPlayerLocked(player, false)
	end
end

function avatarLock.lock()
	isLockedByDefault = true
	avatarLock.lockFor(Players:GetPlayers())
end

function avatarLock.unlock()
	isLockedByDefault = false
	avatarLock.unlockFor(Players:GetPlayers())
end

function avatarLock.start()
	if #connections > 0 then
		return
	end

	table.insert(
		connections,
		Players.PlayerAdded:Connect(function(player)
			setPlayerLocked(player, isLockedByDefault)
		end)
	)
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player)
			lockedPlayers[player] = nil
		end)
	)
end

function avatarLock.destroy()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

return avatarLock
