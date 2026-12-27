export type Pager = {
	results: { any },
	finished: boolean,
	loadNext: () -> { any },
}

--[[
Wraps a Pages object (from SearchCatalog, GetInventory and so on) for infinite scrolling
]]
const function newPager(pages: Pages): Pager
	local started = false
	local loading = false

	const pager = {
		results = {},
		finished = false,
	} :: Pager

	function pager.loadNext(): { any }
		if loading or pager.finished then
			return {}
		end

		loading = true
		const success, page = pcall(function()
			if started then
				pages:AdvanceToNextPageAsync()
			end
			return pages:GetCurrentPage()
		end)
		loading = false

		if not success then
			warn("Couldn't load page:", page)
			return {}
		end

		started = true
		pager.finished = pages.IsFinished
		table.move(page, 1, #page, #pager.results + 1, pager.results)

		return page
	end

	return pager
end

return newPager
