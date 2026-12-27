const j = require("@devPackages/JestGlobals")
local parseItemIdQuery = require("@src/utils/parseItemIdQuery")

j.describe("parseItemIdQuery", function()
	j.it("reads a plain id as an asset or bundle id", function()
		j.expect(parseItemIdQuery(" 4646306583 ")).toEqual({
			id = 4646306583,
			includesAssets = true,
			includesBundles = true,
			isLink = false,
		})
	end)

	j.it("reads catalog links as assets", function()
		j.expect(parseItemIdQuery("https://www.roblox.com/catalog/4646306583/Curtsy")).toEqual({
			id = 4646306583,
			includesAssets = true,
			includesBundles = false,
			isLink = true,
		})
		j.expect(parseItemIdQuery("roblox.com/catalog/12")).toMatchObject({ id = 12 })
	end)

	j.it("reads bundle links as bundles", function()
		j.expect(parseItemIdQuery("https://www.roblox.com/bundles/192/Rthro")).toEqual({
			id = 192,
			includesAssets = false,
			includesBundles = true,
			isLink = true,
		})
	end)

	j.it("ignores other queries", function()
		j.expect(parseItemIdQuery("")).toBeNil()
		j.expect(parseItemIdQuery("hat")).toBeNil()
		j.expect(parseItemIdQuery("12 hats")).toBeNil()
		j.expect(parseItemIdQuery("-12")).toBeNil()
		j.expect(parseItemIdQuery("1.5")).toBeNil()
		j.expect(parseItemIdQuery("https://www.roblox.com/games/12/Place")).toBeNil()
		j.expect(parseItemIdQuery("https://www.roblox.com/catalog/12 hat")).toBeNil()
	end)

	j.it("ignores ids that are zero or too long to be exact", function()
		j.expect(parseItemIdQuery("0")).toBeNil()
		j.expect(parseItemIdQuery("1234567890123456")).toBeNil()
		j.expect(parseItemIdQuery("123456789012345")).toMatchObject({ id = 123456789012345 })
	end)
end)
