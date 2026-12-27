export type ItemSection<T> = {
	id: string,
	title: string?,
	items: { T },
	maxRows: number?,
	isHiddenWhenEmpty: boolean?,
}

export type TitleRow = {
	kind: "title",
	title: string,
}

export type ItemsRow<T> = {
	kind: "items",
	items: { T },
}

export type ItemSectionRow<T> = TitleRow | ItemsRow<T>

--[[
Flattens sections into the rows of one list: each section's title, if it has one, then its items split into `columns`.
An empty section keeps its title unless `isHiddenWhenEmpty` is true.
]]
const function getItemSectionRows<T>(sections: { ItemSection<T> }, columns: number): { ItemSectionRow<T> }
	const rows: { ItemSectionRow<T> } = {}
	for _, section in sections do
		const items = section.items
		if section.title ~= nil and not (section.isHiddenWhenEmpty and #items == 0) then
			table.insert(rows, {
				kind = "title" :: "title",
				title = section.title,
			})
		end

		const shownCount = if section.maxRows ~= nil then math.min(#items, section.maxRows * columns) else #items
		for first = 1, shownCount, columns do
			table.insert(rows, {
				kind = "items" :: "items",
				items = table.move(items, first, math.min(first + columns - 1, shownCount), 1, {}),
			})
		end
	end
	return rows
end

return getItemSectionRows
