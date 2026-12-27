--[[
A blank avatar in `HumanoidDescriber.Data`'s shape, with `overrides` replacing top-level fields.
]]
const function createAvatarData(overrides: { [string]: any }?): any
	const skinColor = Color3.fromRGB(255, 204, 153)
	const data: { [string]: any } = {
		accessories = {},
		makeup = {},
		emotes = {},
		equippedEmotes = {},
		face = 0,
		scale = {
			bodyType = 0.5,
			proportion = 0.5,
			height = 1,
			width = 0.9,
			depth = 0.9,
			head = 1,
		},
		animations = {
			idle = 0,
			walk = 0,
			run = 0,
			jump = 0,
			fall = 0,
			climb = 0,
			swim = 0,
			mood = 0,
		},
		bodyParts = {
			head = 0,
			torso = 0,
			leftArm = 0,
			rightArm = 0,
			leftLeg = 0,
			rightLeg = 0,
		},
		bodyPartColors = {
			head = skinColor,
			torso = skinColor,
			leftArm = skinColor,
			rightArm = skinColor,
			leftLeg = skinColor,
			rightLeg = skinColor,
		},
		clothing = {
			shirt = 0,
			tShirt = 0,
			pants = 0,
		},
		cosmetics = {},
	}
	for key, value in overrides or {} do
		data[key] = value
	end
	return data
end

return createAvatarData
