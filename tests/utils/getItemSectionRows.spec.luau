const j = require("@devPackages/JestGlobals")
const getItemSectionRows: any = require("@src/utils/getItemSectionRows")

const function titleRow(title: string)
	return {
		kind = "title",
		title = title,
	}
end

const function itemsRow(items: { number })
	return {
		kind = "items",
		items = items,
	}
end

j.describe("getItemSectionRows", function()
	j.it("lists each section's title and rows in order", function()
		const rows = getItemSectionRows({
			{
				id = "a",
				title = "A",
				items = { 1, 2, 3 },
			},
			{
				id = "b",
				title = "B",
				items = { 4, 5 },
			},
		}, 2)
		j.expect(rows).toEqual({
			titleRow("A"),
			itemsRow({ 1, 2 }),
			itemsRow({ 3 }),
			titleRow("B"),
			itemsRow({ 4, 5 }),
		})
	end)

	j.it("adds no title row to an untitled section", function()
		const rows = getItemSectionRows({
			{
				id = "a",
				items = { 1, 2 },
			},
		}, 3)
		j.expect(rows).toEqual({ itemsRow({ 1, 2 }) })
	end)

	j.it("limits rows, not items", function()
		const sections = {
			{
				id = "a",
				items = { 1, 2, 3, 4, 5 },
				maxRows = 2,
			},
		}
		j.expect(getItemSectionRows(sections, 2)).toEqual({ itemsRow({ 1, 2 }), itemsRow({ 3, 4 }) })
		j.expect(getItemSectionRows(sections, 3)).toEqual({ itemsRow({ 1, 2, 3 }), itemsRow({ 4, 5 }) })
	end)

	j.it("keeps an empty section's title unless it hides when empty", function()
		const rows = getItemSectionRows({
			{
				id = "hidden",
				title = "Hidden",
				items = {},
				isHiddenWhenEmpty = true,
			},
			{
				id = "shown",
				title = "Shown",
				items = {},
			},
		}, 2)
		j.expect(rows).toEqual({ titleRow("Shown") })
		j.expect(getItemSectionRows({}, 2)).toEqual({})
	end)
end)
