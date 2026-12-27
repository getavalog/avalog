local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")

local v = require("@packages/vide")
local playerIsInGroup = require("@src/utils/playerIsInGroup")

const memberships = v.source({}) :: v.Source<{ [number]: boolean }>
const checkingGroups: { [number]: true } = {}

const function setMembership(groupId: number, isMember: boolean)
	const updated = table.clone(memberships())
	updated[groupId] = isMember
	memberships(updated)
end

const groupState = {}

--[[
Whether the local player is in a group, reactively. Nil until it's known, while it's checked in the background, and
always in stories and edit mode, where there's no player.
]]
function groupState.isMember(groupId: number): boolean?
	const known = memberships()[groupId]
	if known ~= nil then
		return known
	end

	const player = Players.LocalPlayer
	if player ~= nil and not checkingGroups[groupId] then
		checkingGroups[groupId] = true
		-- Deferred so a cached result isn't written while a derive reads memberships
		task.defer(function()
			setMembership(groupId, playerIsInGroup(player, groupId))
		end)
	end
	return nil
end

--[[
Prompts the local player to join a group. Yields until the prompt closes. Returns whether they're now a member.
]]
function groupState.join(groupId: number): boolean
	const success, status = pcall(function()
		return GroupService:PromptJoinAsync(groupId)
	end)
	if not success then
		warn(`Couldn't prompt to join group {groupId}:`, status)
		return false
	end

	const isMember = status == Enum.GroupMembershipStatus.Joined or status == Enum.GroupMembershipStatus.AlreadyMember
	if isMember then
		setMembership(groupId, true)
	end
	return isMember
end

return groupState
