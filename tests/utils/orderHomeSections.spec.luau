const j = require("@devPackages/JestGlobals")
local constants = require("@src/constants")
local orderHomeSections = require("@src/utils/orderHomeSections")

const SECTIONS: { constants.HomeSection } = {
	{
		id = "featured",
		title = "Featured",
	},
	{
		id = "cosmetics",
		title = "Cosmetics",
	},
	{
		id = "all",
		title = "All items",
	},
}

const function orderedIds(ordering: { string }?): { string }
	const ids = {}
	for _, section in orderHomeSections(SECTIONS, ordering) do
		table.insert(ids, section.id)
	end
	return ids
end

j.describe("orderHomeSections", function()
	j.it("keeps the default order without an ordering", function()
		j.expect(orderedIds(nil)).toEqual({ "featured", "cosmetics", "all" })
		j.expect(orderedIds({})).toEqual({ "featured", "cosmetics", "all" })
	end)

	j.it("follows a full ordering", function()
		j.expect(orderedIds({ "all", "featured", "cosmetics" })).toEqual({ "all", "featured", "cosmetics" })
	end)

	j.it("puts unlisted sections after the listed ones, in their default order", function()
		j.expect(orderedIds({ "all" })).toEqual({ "all", "featured", "cosmetics" })
	end)

	j.it("ignores unknown and repeated ids", function()
		j.expect(orderedIds({ "missing", "cosmetics", "cosmetics", "featured" })).toEqual({
			"cosmetics",
			"featured",
			"all",
		})
	end)

	j.it("returns the same section tables", function()
		j.expect(orderHomeSections(SECTIONS, { "all" })[1]).toBe(SECTIONS[3])
	end)
end)
