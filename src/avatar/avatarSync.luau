local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local net = require("@net/server")
local avatarLock = require("@src/avatar/avatarLock")
local cloud = require("@src/cloud")
local cosmeticModels = require("@src/avatar/cosmeticModels")
local constants = require("@src/constants")
local permissions = require("@src/permissions")
local playerData = require("@src/playerData")
local HumanoidDescriber = require("@src/utils/HumanoidDescriber")
local getSavedAvatarDescription = require("@src/utils/getSavedAvatarDescription")
local sanitizeAvatar = require("@src/utils/sanitizeAvatar")

type Data = HumanoidDescriber.Data

-- The latest avatar each player sent that hasn't been applied yet
const pendingAvatars: { [Player]: Data } = {}
const applyingPlayers: { [Player]: true } = {}
const withheldAvatars: { [Player]: Data } = {}

local disconnectUpdate: (() -> ())? = nil
local disconnectPermissionsChanged: (() -> ())? = nil
local connections: { RBXScriptConnection } = {}
const appearanceConnections: { [Player]: RBXScriptConnection } = {}

--[[
Converts the network shape back into describer data and sanitizes it. Returns nil and the reason if the client sent
something that can't be applied.
]]
const function decode(avatar: net.AvatarData): (Data?, string?)
	const accessories: { HumanoidDescriber.Accessory } = {}
	for _, accessory in avatar.accessories do
		const accessoryType = Enum.AccessoryType:FromValue(accessory.AccessoryType)
		if accessoryType == nil then
			return nil, `unknown AccessoryType value {accessory.AccessoryType}`
		end
		table.insert(accessories, {
			AssetId = accessory.AssetId,
			AccessoryType = accessoryType,
			IsLayered = accessory.IsLayered,
			Order = accessory.Order,
			Puffiness = accessory.Puffiness,
			Position = accessory.Position,
			Rotation = accessory.Rotation,
			Scale = accessory.Scale,
		})
	end

	const makeup: { HumanoidDescriber.Makeup } = {}
	for _, entry in avatar.makeup do
		const makeupType = Enum.MakeupType:FromValue(entry.MakeupType)
		if makeupType == nil then
			return nil, `unknown MakeupType value {entry.MakeupType}`
		end
		table.insert(makeup, {
			AssetId = entry.AssetId,
			MakeupType = makeupType,
			Order = entry.Order,
		})
	end
	table.sort(makeup, function(first: HumanoidDescriber.Makeup, second: HumanoidDescriber.Makeup)
		return first.Order < second.Order
	end)

	return sanitizeAvatar({
		accessories = accessories,
		makeup = makeup,
		emotes = avatar.emotes,
		equippedEmotes = avatar.equippedEmotes,
		face = avatar.face,
		scale = avatar.scale,
		animations = avatar.animations,
		bodyParts = avatar.bodyParts,
		bodyPartColors = avatar.bodyPartColors,
		clothing = avatar.clothing,
		cosmetics = avatar.cosmetics,
		background = avatar.background,
		headShape = avatar.headShape,
		staticFacialAnimation = avatar.staticFacialAnimation,
	})
end

--[[
`data` without the catalog assets of locked linked cosmetics, so nothing of those is worn
]]
const function withoutLockedLinkedAssets(data: Data, lockedCosmeticIds: { string }): Data
	const describer = HumanoidDescriber.new()
	describer:updateData(function()
		return data
	end)
	for _, cosmeticId in lockedCosmeticIds do
		const cosmetic = cloud.getCosmetic(cosmeticId)
		const linkedAssetId = if cosmetic ~= nil then cloud.linkedAssetId(cosmetic) else nil
		if linkedAssetId ~= nil then
			describer:removeAsset(linkedAssetId)
		end
	end
	return describer:getData()
end

--[[
Applies the avatar with the cosmetics the player can use. Locked linked cosmetics leave out their catalog asset too.
Worn cosmetics left off, locked or unloaded, are listed on the Humanoid, so the client still shows them when it reads
the avatar back from the character and saving it doesn't drop them.
]]
const function applyAvatar(player: Player, data: Data)
	const cosmeticAccessories, lockedCosmeticIds, unloadedCosmeticIds = cosmeticModels.resolve(player, data)
	const leftOffCosmeticIds = table.clone(lockedCosmeticIds)
	table.move(unloadedCosmeticIds, 1, #unloadedCosmeticIds, #leftOffCosmeticIds + 1, leftOffCosmeticIds)
	const appliedData = withoutLockedLinkedAssets(data, lockedCosmeticIds)

	const character = player.Character
	const humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil then
		return
	end

	const success, err = pcall(function()
		const description = HumanoidDescriber.createDescription(appliedData, cosmeticAccessories)
		humanoid:ApplyDescriptionReset(description, Enum.AssetTypeVerification.Default)
	end)
	if not success then
		warn(`Applying {player.Name}'s avatar failed:`, err)
	end

	humanoid:SetAttribute(
		constants.cosmetics.lockedAttribute,
		if #leftOffCosmeticIds > 0 then HttpService:JSONEncode(leftOffCosmeticIds) else nil
	)
	humanoid:SetAttribute(constants.backgrounds.attribute, data.background)
end

--[[
Applies avatars one at a time per player, since ApplyDescriptionReset yields. Avatars sent meanwhile replace each
other, so only the latest is applied next. Waits for the permission check, and while avatars can't be applied keeps
the latest one to apply once they can.
]]
const function queueAvatar(player: Player, data: Data)
	pendingAvatars[player] = data
	if applyingPlayers[player] then
		return
	end

	applyingPlayers[player] = true
	task.spawn(function()
		while pendingAvatars[player] ~= nil and player.Parent ~= nil do
			const checked = permissions.awaitChecked()
			const nextAvatar = pendingAvatars[player]
			pendingAvatars[player] = nil
			if nextAvatar == nil then
				break
			end
			if not permissions.canApplyAvatars(checked) then
				withheldAvatars[player] = nextAvatar
				continue
			end
			withheldAvatars[player] = nil
			applyAvatar(player, nextAvatar)
		end
		pendingAvatars[player] = nil
		applyingPlayers[player] = nil
	end)
end

const function applySavedAvatar(player: Player)
	const saved = playerData.getAvatar(player)
	if saved == nil or player.Parent == nil then
		return
	end

	const sanitized, reason = sanitizeAvatar(saved)
	if sanitized == nil then
		warn(`{player.Name}'s saved avatar can't be applied: {reason}`)
		return
	end
	queueAvatar(player, sanitized)
end

const function watchPlayer(player: Player)
	appearanceConnections[player] = player.CharacterAppearanceLoaded:Connect(function()
		applySavedAvatar(player)
	end)
	if player:HasAppearanceLoaded() then
		task.spawn(applySavedAvatar, player)
	end
end

const avatarSync = {}

--[[
Returns the avatar Avalog has saved for the player. Without one, falls back to their character's applied description,
then their Roblox avatar, then a blank description, so it never returns nil. Yields.
]]
function avatarSync.getAvatar(player: Player): Data
	const saved = playerData.getAvatar(player)
	if saved ~= nil then
		return saved
	end

	const character = player.Character
	const humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid ~= nil then
		return HumanoidDescriber.readDescription(humanoid:GetAppliedDescription())
	end

	const robloxAvatar = getSavedAvatarDescription(player.UserId)
	if robloxAvatar ~= nil then
		return HumanoidDescriber.readDescription(robloxAvatar)
	end

	return HumanoidDescriber.readDescription(Instance.new("HumanoidDescription"))
end

--[[
Applies `data` to the player's character with `ApplyDescriptionReset` and saves it. Errors if `data` can't be applied,
such as a NaN scale.
]]
function avatarSync.setAvatar(player: Player, data: Data)
	const sanitized, reason = sanitizeAvatar(data)
	if sanitized == nil then
		error(`Can't set {player.Name}'s avatar: {reason}`, 2)
	end
	queueAvatar(player, sanitized)
	playerData.setAvatar(player, sanitized)
end

function avatarSync.start()
	if disconnectUpdate ~= nil then
		return
	end

	disconnectUpdate = net.updateAvatar.setCallback(function(player, avatar)
		if avatarLock.isLocked(player) then
			return
		end
		const data, reason = decode(avatar)
		if data == nil then
			warn(`Rejected {player.Name}'s avatar: {reason}`)
			return
		end
		queueAvatar(player, data)
		playerData.setAvatar(player, data)
	end)

	disconnectPermissionsChanged = permissions.onChanged(function()
		if not permissions.canApplyAvatars(permissions.get()) then
			return
		end
		for player, data in withheldAvatars do
			withheldAvatars[player] = nil
			queueAvatar(player, data)
		end
	end)

	table.insert(connections, Players.PlayerAdded:Connect(watchPlayer))
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player)
			pendingAvatars[player] = nil
			applyingPlayers[player] = nil
			withheldAvatars[player] = nil
			const appearanceConnection = appearanceConnections[player]
			if appearanceConnection ~= nil then
				appearanceConnection:Disconnect()
				appearanceConnections[player] = nil
			end
		end)
	)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
end

function avatarSync.destroy()
	if disconnectUpdate ~= nil then
		disconnectUpdate()
		disconnectUpdate = nil
	end
	if disconnectPermissionsChanged ~= nil then
		disconnectPermissionsChanged()
		disconnectPermissionsChanged = nil
	end
	table.clear(withheldAvatars)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, connection in appearanceConnections do
		connection:Disconnect()
	end
	table.clear(appearanceConnections)
end

return avatarSync
