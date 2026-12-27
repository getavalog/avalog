const j = require("@devPackages/JestGlobals")
local deepCopy = require("@src/utils/deepCopy")

j.describe("deepCopy", function()
	j.it("returns primitives, enums and nil as they are", function()
		j.expect(deepCopy(5)).toBe(5)
		j.expect(deepCopy("text")).toBe("text")
		j.expect(deepCopy(false)).toBe(false)
		j.expect(deepCopy(nil)).toBeNil()
		j.expect(deepCopy(Enum.AccessoryType.Hat)).toBe(Enum.AccessoryType.Hat)
	end)

	j.it("copies an empty table into a new one", function()
		const original = {}
		const copy = deepCopy(original)
		j.expect(copy).toEqual({})
		j.expect(copy).never.toBe(original)
	end)

	j.it("copies every nested table", function()
		const original = {
			list = { { id = 1 } },
			name = "outfit",
		}
		const copy = deepCopy(original)
		j.expect(copy).toEqual(original)
		copy.list[1].id = 2
		table.insert(copy.list, { id = 3 })
		j.expect(original.list).toEqual({ { id = 1 } })
	end)

	j.it("keeps table keys by reference", function()
		const key = {}
		const copy = deepCopy({ [key] = "value" })
		j.expect(copy[key]).toBe("value")
	end)

	j.it("keeps instances by reference", function()
		const instance = Instance.new("Folder")
		j.expect(deepCopy({ instance = instance }).instance).toBe(instance)
	end)

	j.it("returns a writable copy of a frozen table", function()
		const copy = deepCopy(table.freeze({ nested = table.freeze({ value = 1 }) })) :: any
		copy.nested.value = 2
		j.expect(copy.nested.value).toBe(2)
	end)
end)
