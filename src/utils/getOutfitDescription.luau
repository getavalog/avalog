local Players = game:GetService("Players")

--[[
Fetches a saved outfit as a HumanoidDescription. Yields. Returns nil if the request fails.
Not cached, unlike the other web helpers, since the player can update the outfit during the session.
]]
const function getOutfitDescription(outfitId: number): HumanoidDescription?
	const success, description = pcall(function()
		return Players:GetHumanoidDescriptionFromOutfitIdAsync(outfitId)
	end)
	if not success then
		warn(`Couldn't get outfit {outfitId}:`, description)
		return nil
	end
	return description
end

return getOutfitDescription
