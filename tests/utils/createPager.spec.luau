const j = require("@devPackages/JestGlobals")
local createPager = require("@src/utils/createPager")
local spyOnWarn = require("../support/spyOnWarn")

const function createFakePages(pageList: { { any } }): any
	const pages: { [string]: any } = {
		index = 1,
		failuresLeft = 0,
		advanceCount = 0,
		IsFinished = #pageList <= 1,
	}

	function pages.AdvanceToNextPageAsync(self: any)
		self.advanceCount += 1
		if self.failuresLeft > 0 then
			self.failuresLeft -= 1
			error("Too many requests")
		end
		self.index += 1
		self.IsFinished = self.index >= #pageList
	end

	function pages.GetCurrentPage(self: any): { any }
		return pageList[self.index]
	end

	return pages
end

j.describe("createPager", function()
	local warnMock: any
	j.beforeEach(function()
		warnMock = spyOnWarn()
		return nil
	end)

	j.it("loads nothing until asked", function()
		const pager = createPager(createFakePages({ { 1 } }))
		j.expect(pager.results).toEqual({})
		j.expect(pager.finished).toBe(false)
	end)

	j.it("returns each page and gathers the results", function()
		const pager = createPager(createFakePages({ { 1, 2 }, { 3 } }))
		j.expect(pager.loadNext()).toEqual({ 1, 2 })
		j.expect(pager.finished).toBe(false)
		j.expect(pager.loadNext()).toEqual({ 3 })
		j.expect(pager.finished).toBe(true)
		j.expect(pager.results).toEqual({ 1, 2, 3 })
	end)

	j.it("returns nothing after the last page", function()
		const pages = createFakePages({ { 1 } })
		const pager = createPager(pages)
		pager.loadNext()
		j.expect(pager.loadNext()).toEqual({})
		j.expect(pages.advanceCount).toBe(0)
	end)

	j.it("finishes on a single empty page", function()
		const pager = createPager(createFakePages({ {} }))
		j.expect(pager.loadNext()).toEqual({})
		j.expect(pager.finished).toBe(true)
	end)

	j.it("warns and can retry the same page after a failure", function()
		const pages = createFakePages({ { 1 }, { 2 } })
		const pager = createPager(pages)
		pager.loadNext()
		pages.failuresLeft = 1
		j.expect(pager.loadNext()).toEqual({})
		j.expect(warnMock).toHaveBeenCalledTimes(1)
		j.expect(pager.finished).toBe(false)
		j.expect(pager.loadNext()).toEqual({ 2 })
		j.expect(pager.results).toEqual({ 1, 2 })
	end)

	j.it("ignores calls made while a page is loading", function()
		const pages = createFakePages({ { 1 }, { 2 } })
		const pager = createPager(pages)
		pager.loadNext()
		const advance = pages.AdvanceToNextPageAsync
		pages.AdvanceToNextPageAsync = function(self: any)
			task.wait()
			advance(self)
		end
		local firstResult: { any }? = nil
		task.spawn(function()
			firstResult = pager.loadNext()
		end)
		j.expect(pager.loadNext()).toEqual({})
		task.wait(0.1)
		j.expect(firstResult).toEqual({ 2 })
		j.expect(pages.advanceCount).toBe(1)
	end)
end)
