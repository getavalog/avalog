local HumanoidDescriber = require("@src/utils/HumanoidDescriber")
local deepCopy = require("@src/utils/deepCopy")

type Data = HumanoidDescriber.Data

export type SavedVector = { number }
export type SavedAccessory = {
	AssetId: number,
	AccessoryType: number,
	IsLayered: boolean,
	Order: number?,
	Puffiness: number?,
	Position: SavedVector?,
	Rotation: SavedVector?,
	Scale: SavedVector?,
}
export type SavedMakeup = {
	AssetId: number,
	MakeupType: number,
	Order: number,
}
--[[
`HumanoidDescriber.Data` in a JSON-encodable shape: enums are stored as their `Value` and colors as hex strings.
]]
export type SavedAvatar = {
	accessories: { SavedAccessory },
	makeup: { SavedMakeup },
	emotes: { [string]: { number } },
	equippedEmotes: { HumanoidDescriber.EquippedEmote },
	face: number,
	scale: typeof(((nil :: any) :: Data).scale),
	animations: typeof(((nil :: any) :: Data).animations),
	bodyParts: HumanoidDescriber.BodyPartValues<number>,
	bodyPartColors: HumanoidDescriber.BodyPartValues<string>,
	clothing: typeof(((nil :: any) :: Data).clothing),
	cosmetics: { string }?,
	background: number?,
	headShape: string?,
	staticFacialAnimation: boolean?,
}

const savedAvatar = {}

const function encodeVector(vector: Vector3?): SavedVector?
	return if vector ~= nil then { vector.X, vector.Y, vector.Z } else nil
end

const function decodeVector(saved: SavedVector?): Vector3?
	return if saved ~= nil then Vector3.new(saved[1], saved[2], saved[3]) else nil
end

function savedAvatar.encode(avatar: Data): SavedAvatar
	const accessories: { SavedAccessory } = {}
	for _, accessory in avatar.accessories do
		table.insert(accessories, {
			AssetId = accessory.AssetId,
			AccessoryType = accessory.AccessoryType.Value,
			IsLayered = accessory.IsLayered,
			Order = accessory.Order,
			Puffiness = accessory.Puffiness,
			Position = encodeVector(accessory.Position),
			Rotation = encodeVector(accessory.Rotation),
			Scale = encodeVector(accessory.Scale),
		})
	end

	const makeup: { SavedMakeup } = {}
	for _, entry in avatar.makeup do
		table.insert(makeup, {
			AssetId = entry.AssetId,
			MakeupType = entry.MakeupType.Value,
			Order = entry.Order,
		})
	end

	const bodyPartColors: { [string]: string } = {}
	for bodyPart, color in avatar.bodyPartColors :: any do
		bodyPartColors[bodyPart] = (color :: Color3):ToHex()
	end

	return {
		accessories = accessories,
		makeup = makeup,
		emotes = deepCopy(avatar.emotes),
		equippedEmotes = deepCopy(avatar.equippedEmotes),
		face = avatar.face,
		scale = table.clone(avatar.scale),
		animations = table.clone(avatar.animations),
		bodyParts = table.clone(avatar.bodyParts),
		bodyPartColors = bodyPartColors :: any,
		clothing = table.clone(avatar.clothing),
		cosmetics = if avatar.cosmetics ~= nil then table.clone(avatar.cosmetics) else nil,
		background = avatar.background,
		headShape = avatar.headShape,
		staticFacialAnimation = avatar.staticFacialAnimation,
	}
end

const function decodeUnsafe(saved: SavedAvatar): Data
	const accessories: { HumanoidDescriber.Accessory } = {}
	for _, accessory in saved.accessories do
		table.insert(accessories, {
			AssetId = accessory.AssetId,
			AccessoryType = assert(Enum.AccessoryType:FromValue(accessory.AccessoryType)),
			IsLayered = accessory.IsLayered,
			Order = accessory.Order,
			Puffiness = accessory.Puffiness,
			Position = decodeVector(accessory.Position),
			Rotation = decodeVector(accessory.Rotation),
			Scale = decodeVector(accessory.Scale),
		})
	end

	const makeup: { HumanoidDescriber.Makeup } = {}
	for _, entry in saved.makeup do
		table.insert(makeup, {
			AssetId = entry.AssetId,
			MakeupType = assert(Enum.MakeupType:FromValue(entry.MakeupType)),
			Order = entry.Order,
		})
	end

	const bodyPartColors: { [string]: Color3 } = {}
	for bodyPart, hex in saved.bodyPartColors :: any do
		bodyPartColors[bodyPart] = Color3.fromHex(hex)
	end

	return {
		accessories = accessories,
		makeup = makeup,
		emotes = deepCopy(saved.emotes),
		equippedEmotes = deepCopy(saved.equippedEmotes),
		face = saved.face,
		scale = table.clone(saved.scale),
		animations = table.clone(saved.animations),
		bodyParts = table.clone(saved.bodyParts),
		bodyPartColors = bodyPartColors :: any,
		clothing = table.clone(saved.clothing),
		cosmetics = if saved.cosmetics ~= nil then table.clone(saved.cosmetics) else {},
		background = saved.background,
		headShape = saved.headShape,
		staticFacialAnimation = saved.staticFacialAnimation,
	}
end

--[[
Returns nil if the saved avatar can't be decoded, such as when it holds an enum value that no longer exists.
]]
function savedAvatar.decode(saved: SavedAvatar): Data?
	const success, result = pcall(function()
		return decodeUnsafe(saved)
	end)
	if not success then
		warn("Couldn't decode a saved avatar:", result)
		return nil
	end
	return result
end

return savedAvatar
