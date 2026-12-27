local AvatarEditorService = game:GetService("AvatarEditorService")
local Players = game:GetService("Players")

local HumanoidDescriber = require("./HumanoidDescriber")

--[[
Asks the local player to save the avatar as their Roblox avatar, using their character's rig type. Client only.
]]
const function promptSaveAvatar(avatar: HumanoidDescriber.Data)
	const character = Players.LocalPlayer.Character
	const humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	const rigType = if humanoid ~= nil then humanoid.RigType else Enum.HumanoidRigType.R15

	const description = HumanoidDescriber.createDescription(avatar)
	const success, err = pcall(function()
		AvatarEditorService:PromptSaveAvatar(description, rigType)
	end)
	if not success then
		warn("Save avatar prompt failed:", err)
	end
end

return promptSaveAvatar
