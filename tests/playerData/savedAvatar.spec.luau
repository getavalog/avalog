const HttpService = game:GetService("HttpService")

const j = require("@devPackages/JestGlobals")
local savedAvatar = require("@src/playerData/savedAvatar")
local createAvatarData = require("../support/createAvatarData")
local spyOnWarn = require("../support/spyOnWarn")

const function createFullAvatar(): any
	return createAvatarData({
		accessories = {
			{
				AssetId = 1,
				AccessoryType = Enum.AccessoryType.Jacket,
				IsLayered = true,
				Order = 2,
				Puffiness = 0.5,
				Position = Vector3.new(0.125, 0, -0.125),
				Rotation = Vector3.new(10, 20, -30),
				Scale = Vector3.new(1, 0.875, 1.125),
			},
		},
		makeup = {
			{
				AssetId = 2,
				MakeupType = Enum.MakeupType.Eye,
				Order = 1,
			},
		},
		emotes = { Wave = { 3 } },
		equippedEmotes = {
			{
				Name = "Wave",
				Slot = 1,
			},
		},
		cosmetics = { "wings" },
		background = 4,
		headShape = "Blockhead",
		staticFacialAnimation = true,
	})
end

j.describe("savedAvatar", function()
	local warnMock: any
	j.beforeEach(function()
		warnMock = spyOnWarn()
		return nil
	end)

	j.it("survives a trip through JSON", function()
		const avatar = createFullAvatar()
		const json = HttpService:JSONEncode(savedAvatar.encode(avatar))
		j.expect(savedAvatar.decode(HttpService:JSONDecode(json))).toEqual(avatar)
	end)

	j.it("encodes enums as values and colors as hex", function()
		const encoded = savedAvatar.encode(createFullAvatar())
		j.expect(encoded.accessories[1].AccessoryType).toBe(Enum.AccessoryType.Jacket.Value)
		j.expect(encoded.makeup[1].MakeupType).toBe(Enum.MakeupType.Eye.Value)
		j.expect(encoded.bodyPartColors.head).toBe("ffcc99")
	end)

	j.it("doesn't share tables with the avatar", function()
		const avatar = createFullAvatar()
		const encoded = savedAvatar.encode(avatar)
		avatar.scale.height = 0
		avatar.emotes.Wave[1] = 0
		table.insert(avatar.cosmetics, "halo")
		j.expect(encoded.scale.height).toBe(1)
		j.expect(encoded.emotes.Wave).toEqual({ 3 })
		j.expect(encoded.cosmetics).toEqual({ "wings" })
	end)

	j.it("decodes saves without the optional fields", function()
		const encoded = savedAvatar.encode(createAvatarData())
		encoded.cosmetics = nil
		const decoded = savedAvatar.decode(encoded) :: any
		j.expect(decoded.cosmetics).toEqual({})
		j.expect(decoded.background).toBeNil()
		j.expect(decoded.headShape).toBeNil()
		j.expect(decoded.staticFacialAnimation).toBeNil()
	end)

	j.it("decodes saves made before accessory adjustments", function()
		const encoded = savedAvatar.encode(createFullAvatar())
		encoded.accessories[1].Position = nil
		encoded.accessories[1].Rotation = nil
		encoded.accessories[1].Scale = nil
		const accessory = (savedAvatar.decode(encoded) :: any).accessories[1]
		j.expect(accessory.AssetId).toBe(1)
		j.expect(accessory.Position).toBeNil()
		j.expect(accessory.Rotation).toBeNil()
		j.expect(accessory.Scale).toBeNil()
	end)

	j.it("returns nil for values it can't decode", function()
		const function corrupt(change: (saved: any) -> ()): any
			const saved = savedAvatar.encode(createFullAvatar())
			change(saved)
			return savedAvatar.decode(saved)
		end
		j.expect(corrupt(function(saved)
			saved.accessories[1].AccessoryType = 9999
		end)).toBeNil()
		j.expect(corrupt(function(saved)
			saved.makeup[1].MakeupType = 9999
		end)).toBeNil()
		j.expect(corrupt(function(saved)
			saved.bodyPartColors.head = "not a color"
		end)).toBeNil()
		j.expect(corrupt(function(saved)
			saved.scale = nil
		end)).toBeNil()
		j.expect(corrupt(function(saved)
			saved.accessories = nil
		end)).toBeNil()
		j.expect(warnMock).toHaveBeenCalledTimes(5)
	end)
end)
