const j = require("@devPackages/JestGlobals")
local cloud = require("@src/cloud")
local config = require("@src/config")
local constants = require("@src/constants")
local sanitizeAvatar = require("@src/utils/sanitizeAvatar")
local createAvatarData = require("../support/createAvatarData")

const function sanitize(overrides: { [string]: any }): any
	return (sanitizeAvatar(createAvatarData(overrides)))
end

j.describe("sanitizeAvatar", function()
	j.it("keeps a valid avatar and copies it", function()
		const data = createAvatarData()
		const sanitized, reason = sanitizeAvatar(data)
		j.expect(sanitized).toEqual(data)
		j.expect(sanitized).never.toBe(data)
		j.expect(reason).toBeNil()
	end)

	j.describe("scales", function()
		j.it("clamps each scale to its limits", function()
			const tooLow = createAvatarData()
			const tooHigh = createAvatarData()
			for key in (constants.avatar :: any).scaleLimits do
				tooLow.scale[key] = -math.huge
				tooHigh.scale[key] = math.huge
			end
			const raised = sanitizeAvatar(tooLow) :: any
			const lowered = sanitizeAvatar(tooHigh) :: any
			for key, limits in (constants.avatar :: any).scaleLimits do
				j.expect(raised.scale[key]).toBe(limits.min)
				j.expect(lowered.scale[key]).toBe(limits.max)
			end
		end)

		j.it("rejects NaN and unknown scales", function()
			const invalidScales: { [string]: number } = {
				height = 0 / 0,
				wingspan = 1,
			}
			for key, value in invalidScales do
				const data = createAvatarData()
				data.scale[key] = value
				const sanitized, reason = sanitizeAvatar(data)
				j.expect(sanitized).toBeNil()
				j.expect(reason).toContain(`scale.{key}`)
			end
		end)
	end)

	j.it("keeps usable head shapes and drops the rest", function()
		j.expect(sanitize({ headShape = "Blockhead" }).headShape).toBe("Blockhead")
		j.expect(sanitize({ headShape = string.rep("a", 65) }).headShape).toBeNil()
		j.expect(sanitize({ headShape = "\255" }).headShape).toBeNil()
		j.expect(sanitize({ staticFacialAnimation = true }).staticFacialAnimation).toBe(true)
	end)

	j.describe("accessories and makeup", function()
		j.it("drops ids that aren't positive", function()
			const accessories = {}
			const makeup = {}
			for _, assetId in { 0, -1, 0 / 0, 5 } do
				table.insert(accessories, {
					AssetId = assetId,
					AccessoryType = Enum.AccessoryType.Hat,
					IsLayered = false,
				})
				table.insert(makeup, {
					AssetId = assetId,
					MakeupType = Enum.MakeupType.Lip,
					Order = 1,
				})
			end
			const sanitized = sanitize({
				accessories = accessories,
				makeup = makeup,
			})
			j.expect(#sanitized.accessories).toBe(1)
			j.expect(sanitized.accessories[1].AssetId).toBe(5)
			j.expect(#sanitized.makeup).toBe(1)
			j.expect(sanitized.makeup[1].AssetId).toBe(5)
		end)

		j.it("clamps accessory adjustments and drops NaN ones", function()
			const function sanitizeAdjustment(position: Vector3?, rotation: Vector3?, scale: Vector3?): any
				return sanitize({
					accessories = {
						{
							AssetId = 5,
							AccessoryType = Enum.AccessoryType.Hat,
							IsLayered = false,
							Position = position,
							Rotation = rotation,
							Scale = scale,
						},
					},
				}).accessories[1]
			end

			const valid =
				sanitizeAdjustment(Vector3.new(0.125, 0, -0.25), Vector3.new(10, 0, -30), Vector3.new(1, 0.875, 1.125))
			j.expect(valid.Position).toBe(Vector3.new(0.125, 0, -0.25))
			j.expect(valid.Rotation).toBe(Vector3.new(10, 0, -30))
			j.expect(valid.Scale).toBe(Vector3.new(1, 0.875, 1.125))

			const extreme =
				sanitizeAdjustment(Vector3.new(math.huge, 0, -5), Vector3.new(720, 0, -90), Vector3.new(50, 1, -1))
			j.expect(extreme.Position).toBe(Vector3.new(0.25, 0, -0.25))
			j.expect(extreme.Rotation).toBe(Vector3.new(30, 0, -30))
			j.expect(extreme.Scale).toBe(Vector3.new(1.2, 1, 0.8))

			const nan = Vector3.new(0, 0 / 0, 0)
			const invalid = sanitizeAdjustment(nan, nan, nan)
			j.expect(invalid.AssetId).toBe(5)
			j.expect(invalid.Position).toBeNil()
			j.expect(invalid.Rotation).toBeNil()
			j.expect(invalid.Scale).toBeNil()

			const missing = sanitizeAdjustment(nil, nil, nil)
			j.expect(missing.Position).toBeNil()
			j.expect(missing.Rotation).toBeNil()
			j.expect(missing.Scale).toBeNil()
		end)

		j.it("drops fields that aren't part of the data", function()
			const sanitized = sanitize({
				accessories = {
					{
						AssetId = 5,
						AccessoryType = Enum.AccessoryType.Hat,
						IsLayered = false,
						Puffiness = 0.5,
						Instance = Instance.new("Accessory"),
					},
				},
				makeup = {
					{
						AssetId = 6,
						MakeupType = Enum.MakeupType.Lip,
						Order = 1,
						Instance = Instance.new("Decal"),
					},
				},
			})
			j.expect(sanitized.accessories[1].Instance).toBeNil()
			j.expect(sanitized.accessories[1].Puffiness).toBe(0.5)
			j.expect(sanitized.makeup[1].Instance).toBeNil()
		end)
	end)

	j.describe("emotes", function()
		const function createEmotes(count: number): { [string]: { number } }
			const emotes = {}
			for index = 1, count do
				emotes[`Emote{index}`] = { index }
			end
			return emotes
		end

		const function countKeys(values: { [any]: any }): number
			local count = 0
			for _ in values do
				count += 1
			end
			return count
		end

		j.it("keeps up to 20 emotes", function()
			j.expect(countKeys(sanitize({ emotes = createEmotes(20) }).emotes)).toBe(20)
			j.expect(countKeys(sanitize({ emotes = createEmotes(21) }).emotes)).toBe(20)
		end)

		j.it("keeps equipped emotes before others", function()
			const equippedEmotes = {}
			for slot = 1, 8 do
				table.insert(equippedEmotes, {
					Name = `Emote{100 - slot}`,
					Slot = slot,
				})
			end
			const emotes = sanitize({
				emotes = createEmotes(100),
				equippedEmotes = equippedEmotes,
			}).emotes
			for _, equippedEmote in equippedEmotes do
				j.expect(emotes[equippedEmote.Name]).toBeDefined()
			end
			j.expect(countKeys(emotes)).toBe(20)
		end)

		j.it("tolerates an equipped emote that isn't owned", function()
			const sanitized = sanitize({
				equippedEmotes = {
					{
						Name = "Missing",
						Slot = 1,
					},
				},
			})
			j.expect(sanitized.emotes).toEqual({})
		end)
	end)

	j.describe("cosmetics", function()
		j.beforeEach(function()
			const cosmeticItems: { cloud.CosmeticItem } = {
				{
					id = "linked",
					itemId = "500",
					modelId = "1",
				},
			}
			config.groupCosmetic.groupId = 463515448
			for index = 1, constants.cosmetics.maxWorn + 5 do
				table.insert(cosmeticItems, {
					id = `cosmetic{index}`,
					modelId = tostring(index),
				})
			end
			cloud.setAppConfig({
				latestVersion = "1.0.0",
				shownCosmetics = {},
				featuredItems = {},
				cosmeticItems = cosmeticItems,
			})
			return nil
		end)

		j.it("drops unknown, linked, repeated and non-string ids", function()
			const sanitized = sanitize({
				cosmetics = { "cosmetic1", "unknown", "linked", "cosmetic1", 5, "groupCosmetic" },
			})
			j.expect(sanitized.cosmetics).toEqual({ "cosmetic1", "groupCosmetic" })
		end)

		j.it("caps how many can be worn", function()
			const cosmetics = {}
			for index = 1, constants.cosmetics.maxWorn + 5 do
				table.insert(cosmetics, `cosmetic{index}`)
			end
			j.expect(#sanitize({ cosmetics = cosmetics }).cosmetics).toBe(constants.cosmetics.maxWorn)
		end)

		j.it("turns a missing list into an empty one", function()
			const data = createAvatarData()
			data.cosmetics = nil
			j.expect((sanitizeAvatar(data) :: any).cosmetics).toEqual({})
		end)
	end)

	j.describe("background", function()
		j.it("keeps whole, non-negative ids", function()
			for _, background in { 0, 1, 123456789012 } do
				j.expect(sanitize({ background = background }).background).toBe(background)
			end
		end)

		j.it("drops anything else", function()
			for _, background in { -1, 1.5, 0 / 0, math.huge } do
				j.expect(sanitize({ background = background }).background).toBeNil()
			end
		end)
	end)
end)
