local AvatarEditorService = game:GetService("AvatarEditorService")

local hasAccess: boolean? = nil
local isPrompting = false

--[[
Asks the local player to let the game read their inventory, which `AvatarEditorService:GetInventory` needs.
Yields until they answer, or returns their earlier answer. Calls made while the prompt is open wait for the same
answer. Returns false if the prompt fails.
]]
const function requestInventoryAccess(): boolean
	if hasAccess ~= nil then
		return hasAccess
	end

	if not isPrompting then
		isPrompting = true
		const success, result = pcall(AvatarEditorService.PromptAllowInventoryReadAccess, AvatarEditorService)
		if not success then
			isPrompting = false
			warn("Couldn't prompt for inventory access:", result)
			return false
		end
	end

	const result: Enum.AvatarPromptResult = AvatarEditorService.PromptAllowInventoryReadAccessCompleted:Wait()
	const isGranted = result == Enum.AvatarPromptResult.Success
	isPrompting = false
	hasAccess = isGranted
	return isGranted
end

return requestInventoryAccess
