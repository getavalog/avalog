local createSignal = require("./createSignal")

--[[
A Players service stand-in. `join` and `leave` change the player list and fire its signals.
]]
const function createFakePlayers(initialPlayers: { any }?): any
	const players: { any } = initialPlayers or {}
	const fakePlayers: { [string]: any } = {
		LocalPlayer = nil,
		PlayerAdded = createSignal(),
		PlayerRemoving = createSignal(),
	}

	function fakePlayers.GetPlayers(_): { any }
		return table.clone(players)
	end

	function fakePlayers.join(player: any)
		table.insert(players, player)
		fakePlayers.PlayerAdded:fire(player)
	end

	function fakePlayers.leave(player: any)
		const index = table.find(players, player)
		if index ~= nil then
			table.remove(players, index)
		end
		fakePlayers.PlayerRemoving:fire(player)
		player.Parent = nil
	end

	return fakePlayers
end

return createFakePlayers
