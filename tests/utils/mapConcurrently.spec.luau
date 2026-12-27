const j = require("@devPackages/JestGlobals")
local mapConcurrently = require("@src/utils/mapConcurrently")
local spyOnWarn = require("../support/spyOnWarn")

j.describe("mapConcurrently", function()
	local warnMock: any
	j.beforeEach(function()
		warnMock = spyOnWarn()
		return nil
	end)

	j.it("returns straight away for an empty list", function()
		const transform, callTransform = j.jest.fn()
		j.expect(mapConcurrently({}, callTransform)).toEqual({})
		j.expect(transform).never.toHaveBeenCalled()
	end)

	j.it("maps values without yielding", function()
		j.expect(mapConcurrently({ 1, 2, 3 }, function(value: number): any
			return value * 2
		end)).toEqual({ 2, 4, 6 })
	end)

	j.it("keeps results in order when transforms finish out of order", function()
		const delays = { 0.06, 0, 0.03 }
		j.expect(mapConcurrently({ 1, 2, 3 }, function(value: number): any
			if delays[value] > 0 then
				task.wait(delays[value])
			end
			return value * 10
		end)).toEqual({ 10, 20, 30 })
	end)

	j.it("runs transforms at the same time", function()
		local running = 0
		local mostRunning = 0
		mapConcurrently({ 1, 2, 3 }, function(_: number)
			running += 1
			mostRunning = math.max(mostRunning, running)
			task.wait()
			running -= 1
			return true
		end)
		j.expect(mostRunning).toBe(3)
	end)

	j.it("leaves a gap for a transform that errors and warns", function()
		const results = mapConcurrently({ 1, 2, 3 }, function(value: number): any
			if value == 2 then
				error("boom")
			end
			return value
		end)
		j.expect(results[1]).toBe(1)
		j.expect(results[2]).toBeNil()
		j.expect(results[3]).toBe(3)
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)

	j.it("still returns when every transform errors after yielding", function()
		const results = mapConcurrently({ 1, 2 }, function(_: number): any
			task.wait()
			error("boom")
		end)
		j.expect(results[1]).toBeNil()
		j.expect(results[2]).toBeNil()
		j.expect(warnMock).toHaveBeenCalledTimes(2)
	end)

	j.it("keeps false results", function()
		j.expect(mapConcurrently({ 1 }, function()
			return false
		end)).toEqual({ false })
	end)
end)
