const j = require("@devPackages/JestGlobals")
local inverseLerp = require("@src/utils/inverseLerp")

j.describe("inverseLerp", function()
	j.it("maps the ends of the range to 0 and 1", function()
		j.expect(inverseLerp(10, 20, 10)).toBe(0)
		j.expect(inverseLerp(10, 20, 20)).toBe(1)
	end)

	j.it("doesn't clamp values outside the range", function()
		j.expect(inverseLerp(10, 20, 5)).toBe(-0.5)
		j.expect(inverseLerp(10, 20, 30)).toBe(2)
	end)

	j.it("handles a reversed range", function()
		j.expect(inverseLerp(20, 10, 15)).toBe(0.5)
	end)

	j.it("undoes math.lerp", function()
		j.expect(inverseLerp(0.9, 1.05, math.lerp(0.9, 1.05, 0.3))).toBeCloseTo(0.3)
	end)
end)
