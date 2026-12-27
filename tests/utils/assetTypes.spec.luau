const j = require("@devPackages/JestGlobals")
local accessoryTypes = require("@src/utils/accessoryTypes")
local avatarAssetTypes = require("@src/utils/avatarAssetTypes")

j.describe("avatarAssetTypes", function()
	j.it("combines lists in order without duplicates", function()
		const combined = avatarAssetTypes.combine({
			{ Enum.AvatarAssetType.Hat, Enum.AvatarAssetType.Shirt },
			{},
			{ Enum.AvatarAssetType.Shirt, Enum.AvatarAssetType.Pants },
		})
		j.expect(#combined).toBe(3)
		j.expect(combined[1]).toBe(Enum.AvatarAssetType.Hat)
		j.expect(combined[2]).toBe(Enum.AvatarAssetType.Shirt)
		j.expect(combined[3]).toBe(Enum.AvatarAssetType.Pants)
	end)

	j.it("combines nothing into an empty list", function()
		j.expect(avatarAssetTypes.combine({})).toEqual({})
	end)

	j.it("lists every grouped type once in all", function()
		const seen: { [Enum.AvatarAssetType]: true } = {}
		for _, assetType in avatarAssetTypes.all do
			j.expect(seen[assetType]).toBeNil()
			seen[assetType] = true
		end
		for _, group in
			{
				avatarAssetTypes.accessories,
				avatarAssetTypes.clothing,
				avatarAssetTypes.makeup,
				avatarAssetTypes.animations,
				avatarAssetTypes.bodyParts,
				avatarAssetTypes.emotes,
				avatarAssetTypes.gear,
			}
		do
			for _, assetType in group do
				j.expect(seen[assetType]).toBe(true)
			end
		end
	end)
end)

j.describe("accessoryTypes", function()
	j.it("has an accessory type for exactly the types worn as accessories", function()
		local count = 0
		for _, assetType in avatarAssetTypes.accessories do
			j.expect(accessoryTypes[assetType]).toBeDefined()
			count += 1
		end
		local mappedCount = 0
		for _ in accessoryTypes do
			mappedCount += 1
		end
		j.expect(mappedCount).toBe(count)
	end)

	j.it("maps no two asset types to the same accessory type", function()
		const seen: { [Enum.AccessoryType]: true } = {}
		for _, accessoryType in accessoryTypes do
			j.expect(seen[accessoryType]).toBeNil()
			seen[accessoryType] = true
		end
	end)
end)
