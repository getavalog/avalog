-- Avatar asset types grouped by how they're worn

const rigidAccessories = {
	Enum.AvatarAssetType.Hat,
	Enum.AvatarAssetType.HairAccessory,
	Enum.AvatarAssetType.FaceAccessory,
	Enum.AvatarAssetType.NeckAccessory,
	Enum.AvatarAssetType.ShoulderAccessory,
	Enum.AvatarAssetType.FrontAccessory,
	Enum.AvatarAssetType.BackAccessory,
	Enum.AvatarAssetType.WaistAccessory,
}
const layeredClothing = {
	Enum.AvatarAssetType.TShirtAccessory,
	Enum.AvatarAssetType.ShirtAccessory,
	Enum.AvatarAssetType.SweaterAccessory,
	Enum.AvatarAssetType.JacketAccessory,
	Enum.AvatarAssetType.PantsAccessory,
	Enum.AvatarAssetType.ShortsAccessory,
	Enum.AvatarAssetType.DressSkirtAccessory,
	Enum.AvatarAssetType.LeftShoeAccessory,
	Enum.AvatarAssetType.RightShoeAccessory,
}
const classicClothing = {
	Enum.AvatarAssetType.Shirt,
	Enum.AvatarAssetType.TShirt,
	Enum.AvatarAssetType.Pants,
}
const facialFeatures = {
	Enum.AvatarAssetType.EyebrowAccessory,
	Enum.AvatarAssetType.EyelashAccessory,
}
const makeup = {
	Enum.AvatarAssetType.FaceMakeup,
	Enum.AvatarAssetType.LipMakeup,
	Enum.AvatarAssetType.EyeMakeup,
}
const animations = {
	Enum.AvatarAssetType.IdleAnimation,
	Enum.AvatarAssetType.WalkAnimation,
	Enum.AvatarAssetType.RunAnimation,
	Enum.AvatarAssetType.JumpAnimation,
	Enum.AvatarAssetType.FallAnimation,
	Enum.AvatarAssetType.ClimbAnimation,
	Enum.AvatarAssetType.SwimAnimation,
	Enum.AvatarAssetType.MoodAnimation,
}
const bodyParts = {
	Enum.AvatarAssetType.DynamicHead,
	Enum.AvatarAssetType.Torso,
	Enum.AvatarAssetType.LeftArm,
	Enum.AvatarAssetType.RightArm,
	Enum.AvatarAssetType.LeftLeg,
	Enum.AvatarAssetType.RightLeg,
}
const emotes = { Enum.AvatarAssetType.EmoteAnimation }
const gear = { Enum.AvatarAssetType.Gear }

--[[
Joins lists into one, without duplicates
]]
const function combine(lists: { { Enum.AvatarAssetType } }): { Enum.AvatarAssetType }
	const combined = {}
	for _, list in lists do
		for _, assetType in list do
			if table.find(combined, assetType) == nil then
				table.insert(combined, assetType)
			end
		end
	end
	return combined
end

const avatarAssetTypes = {
	rigidAccessories = rigidAccessories,
	layeredClothing = layeredClothing,
	classicClothing = classicClothing,
	facialFeatures = facialFeatures,
	makeup = makeup,
	animations = animations,
	bodyParts = bodyParts,
	emotes = emotes,
	gear = gear,

	-- Everything worn as an Accessory in a HumanoidDescription
	accessories = combine({ rigidAccessories, layeredClothing, facialFeatures }),
	clothing = combine({ classicClothing, layeredClothing }),
	all = combine({
		rigidAccessories,
		layeredClothing,
		classicClothing,
		facialFeatures,
		makeup,
		animations,
		bodyParts,
		emotes,
		gear,
	}),

	combine = combine,
}

return avatarAssetTypes
