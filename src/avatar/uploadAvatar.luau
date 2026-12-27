local net = require("@net/client")
local HumanoidDescriber = require("@src/utils/HumanoidDescriber")
local sanitizeAvatar = require("@src/utils/sanitizeAvatar")

--[[
Sends the avatar to the server, which applies it to the player's character. Client only.
]]
const function uploadAvatar(avatar: HumanoidDescriber.Data)
	const data, reason = sanitizeAvatar(avatar)
	if data == nil then
		warn("Avatar wasn't uploaded:", reason)
		return
	end

	const accessories = {}
	for _, accessory in data.accessories do
		table.insert(accessories, {
			AssetId = accessory.AssetId,
			AccessoryType = accessory.AccessoryType.Value,
			IsLayered = accessory.IsLayered,
			Order = accessory.Order,
			Puffiness = accessory.Puffiness,
			Position = accessory.Position,
			Rotation = accessory.Rotation,
			Scale = accessory.Scale,
		})
	end

	const makeup = {}
	for _, entry in data.makeup do
		table.insert(makeup, {
			AssetId = entry.AssetId,
			MakeupType = entry.MakeupType.Value,
			Order = entry.Order,
		})
	end

	net.updateAvatar.fire({
		accessories = accessories,
		makeup = makeup,
		emotes = data.emotes,
		equippedEmotes = data.equippedEmotes,
		face = data.face,
		scale = data.scale,
		animations = data.animations,
		bodyParts = data.bodyParts,
		bodyPartColors = data.bodyPartColors,
		clothing = data.clothing,
		cosmetics = data.cosmetics or {},
		background = data.background,
		headShape = data.headShape,
		staticFacialAnimation = data.staticFacialAnimation,
	})
end

return uploadAvatar
