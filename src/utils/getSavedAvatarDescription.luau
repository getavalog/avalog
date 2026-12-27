local Players = game:GetService("Players")

--[[
	Fetches a user's avatar as saved on Roblox. Yields. Returns nil if the request fails.
	Not cached, unlike the other web helpers, since the player can save a new avatar during the session.
]]
const function getSavedAvatarDescription(userId: number): HumanoidDescription?
	const success, description = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, userId)
	if not success then
		warn(`Couldn't get the saved avatar of user {userId}:`, description)
		return nil
	end
	return description
end

return getSavedAvatarDescription
