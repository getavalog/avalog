const j = require("@devPackages/JestGlobals")

const constants: any = require("@src/constants")

const function ids(list: { any }): { string }
	const found = {}
	for _, entry in list do
		table.insert(found, entry.id)
	end
	return found
end

const function hasDuplicates(values: { string }): boolean
	const seen: { [string]: true } = {}
	for _, value in values do
		if seen[value] then
			return true
		end
		seen[value] = true
	end
	return false
end

j.describe("constants", function()
	j.it("has unique ids", function()
		const subcategoryIds = {}
		for _, category in constants.categories do
			for _, subcategory in category.subcategories or {} do
				table.insert(subcategoryIds, subcategory.id)
			end
		end
		for _, list in
			{
				ids(constants.categories),
				subcategoryIds,
				ids(constants.homeSections),
				ids(constants.catalog.sorts),
				ids(constants.catalog.filters),
			}
		do
			j.expect(hasDuplicates(list)).toBe(false)
		end
	end)

	j.it("keeps the All tab's empty id and the all category free", function()
		for _, category in constants.categories do
			j.expect(category.id).never.toBe("all")
			for _, subcategory in category.subcategories or {} do
				j.expect(subcategory.id).never.toBe("")
			end
		end
	end)

	j.it("has usable scale limits", function()
		for _, limits in constants.avatar.scaleLimits do
			j.expect(limits.min).toBeLessThan(limits.max)
		end
	end)
end)
