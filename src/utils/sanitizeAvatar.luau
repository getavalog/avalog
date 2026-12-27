local cloud = require("@src/cloud")
local constants = require("@src/constants")
local HumanoidDescriber = require("@src/utils/HumanoidDescriber")
local deepCopy = require("@src/utils/deepCopy")

type Data = HumanoidDescriber.Data

const MAX_EMOTES = 20

const adjustmentLimits = constants.avatar.accessoryAdjustmentLimits

const function clampAdjustment(adjustment: Vector3?, limits: { min: number, max: number }): Vector3?
	if adjustment == nil or adjustment ~= adjustment then
		return nil
	end
	return Vector3.new(
		math.clamp(adjustment.X, limits.min, limits.max),
		math.clamp(adjustment.Y, limits.min, limits.max),
		math.clamp(adjustment.Z, limits.min, limits.max)
	)
end

--[[
Returns a copy of `data` within the limits the server applies: scales clamped to `constants.avatar.scaleLimits`, at
most `MAX_EMOTES` emotes, keeping equipped ones first, and at most `constants.cosmetics.maxWorn` known catalog-less
cosmetics. A background that isn't a whole, non-negative asset id is dropped, and so is a head shape that's
too long or isn't valid UTF-8. Accessories and makeup keep only their
own fields and positive asset ids, so data passed to `Avalog:setAvatar` can't carry other properties (such as an
`Instance`) into the description. Accessory adjustments are clamped to `constants.avatar.accessoryAdjustmentLimits`, and
NaN ones are dropped. Returns nil and the reason if it can't be fixed, such as a NaN scale.
]]
const function sanitizeAvatar(data: Data): (Data?, string?)
	const sanitized = deepCopy(data)

	const accessories: { HumanoidDescriber.Accessory } = {}
	for _, accessory in sanitized.accessories do
		if accessory.AssetId > 0 then
			table.insert(accessories, {
				AssetId = accessory.AssetId,
				AccessoryType = accessory.AccessoryType,
				IsLayered = accessory.IsLayered,
				Order = accessory.Order,
				Puffiness = accessory.Puffiness,
				Position = clampAdjustment(accessory.Position, adjustmentLimits.position),
				Rotation = clampAdjustment(accessory.Rotation, adjustmentLimits.rotation),
				Scale = clampAdjustment(accessory.Scale, adjustmentLimits.scale),
			})
		end
	end
	sanitized.accessories = accessories

	const makeup: { HumanoidDescriber.Makeup } = {}
	for _, entry in sanitized.makeup do
		if entry.AssetId > 0 then
			table.insert(makeup, {
				AssetId = entry.AssetId,
				MakeupType = entry.MakeupType,
				Order = entry.Order,
			})
		end
	end
	sanitized.makeup = makeup

	const scale: { [string]: number } = sanitized.scale :: any
	for key, value in scale do
		if value ~= value then
			return nil, `scale.{key} is NaN`
		end
		const limits = (constants.avatar.scaleLimits :: any)[key]
		if limits == nil then
			return nil, `scale.{key} isn't a known scale`
		end
		scale[key] = math.clamp(value, limits.min, limits.max)
	end

	const emotes: { [string]: { number } } = {}
	local emoteCount = 0
	for _, equippedEmote in sanitized.equippedEmotes do
		const assetIds = sanitized.emotes[equippedEmote.Name]
		if assetIds ~= nil and emotes[equippedEmote.Name] == nil and emoteCount < MAX_EMOTES then
			emotes[equippedEmote.Name] = assetIds
			emoteCount += 1
		end
	end
	for name, assetIds in sanitized.emotes do
		if emoteCount >= MAX_EMOTES then
			break
		end
		if emotes[name] == nil then
			emotes[name] = assetIds
			emoteCount += 1
		end
	end
	sanitized.emotes = emotes

	const cosmetics: { string } = {}
	for _, cosmeticId in sanitized.cosmetics or {} do
		const cosmetic = if type(cosmeticId) == "string" then cloud.getCosmetic(cosmeticId) else nil
		if
			cosmetic ~= nil
			and cloud.linkedAssetId(cosmetic) == nil
			and table.find(cosmetics, cosmeticId) == nil
			and #cosmetics < constants.cosmetics.maxWorn
		then
			table.insert(cosmetics, cosmeticId)
		end
	end
	sanitized.cosmetics = cosmetics

	const background = sanitized.background
	if background ~= nil and (background < 0 or background % 1 ~= 0) then
		sanitized.background = nil
	end

	const headShape = sanitized.headShape
	if headShape ~= nil and (#headShape > constants.avatar.maxHeadShapeLength or utf8.len(headShape) == nil) then
		sanitized.headShape = nil
	end

	return sanitized, nil
end

return sanitizeAvatar
