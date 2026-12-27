const j = require("@devPackages/JestGlobals")
local isVersionOutdated = require("@src/utils/isVersionOutdated")

j.describe("isVersionOutdated", function()
	j.it("returns false for the same version", function()
		j.expect(isVersionOutdated("2.0.0", "2.0.0")).toBe(false)
	end)

	j.it("compares parts as numbers rather than text", function()
		j.expect(isVersionOutdated("0.9.0", "0.10.0")).toBe(true)
		j.expect(isVersionOutdated("0.10.0", "0.9.0")).toBe(false)
	end)

	j.it("gives earlier parts priority", function()
		j.expect(isVersionOutdated("1.9.9", "2.0.0")).toBe(true)
		j.expect(isVersionOutdated("2.0.0", "1.9.9")).toBe(false)
	end)

	j.it("counts missing parts as zero", function()
		j.expect(isVersionOutdated("2", "2.0.0")).toBe(false)
		j.expect(isVersionOutdated("2.0.0", "2")).toBe(false)
		j.expect(isVersionOutdated("2", "2.0.1")).toBe(true)
	end)

	j.it("ignores a v prefix", function()
		j.expect(isVersionOutdated("v1.0.0", "1.0.0")).toBe(false)
		j.expect(isVersionOutdated("v1.0.0", "v1.0.1")).toBe(true)
	end)

	j.it("ignores leading zeros", function()
		j.expect(isVersionOutdated("1.01", "1.1")).toBe(false)
	end)

	j.it("treats a version without numbers as zero", function()
		j.expect(isVersionOutdated("", "0.0.1")).toBe(true)
		j.expect(isVersionOutdated("1.0.0", "")).toBe(false)
		j.expect(isVersionOutdated("", "")).toBe(false)
	end)
end)
