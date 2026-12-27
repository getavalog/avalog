local Players = game:GetService("Players")

-- Only member results are cached, since a player can join mid-session
const memberships: { [Player]: { [number]: true } } = {}

--[[
Whether a player is in a group. Yields. Returns false if the request fails.
]]
const function playerIsInGroup(player: Player, groupId: number): boolean
	local playerMemberships = memberships[player]
	if playerMemberships ~= nil and playerMemberships[groupId] then
		return true
	end

	const success, result = pcall(player.IsInGroupAsync, player, groupId)
	if not success then
		warn(`Couldn't check membership of group {groupId}:`, result)
		return false
	end

	if result then
		if playerMemberships == nil then
			playerMemberships = {}
			memberships[player] = playerMemberships
		end
		playerMemberships[groupId] = true
	end

	return result
end

Players.PlayerRemoving:Connect(function(player)
	memberships[player] = nil
end)

return playerIsInGroup
