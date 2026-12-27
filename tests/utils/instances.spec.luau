const j = require("@devPackages/JestGlobals")
local cloneCharacter = require("@src/utils/cloneCharacter")
local instantiate = require("@src/utils/instantiate")

j.describe("instantiate", function()
	j.it("creates an instance with its properties", function()
		const part = instantiate("Part", {
			Name = "Wall",
			Anchored = true,
		}) :: Part
		j.expect(part.ClassName).toBe("Part")
		j.expect(part.Name).toBe("Wall")
		j.expect(part.Anchored).toBe(true)
		j.expect(part.Parent).toBeNil()
	end)

	j.it("sets Parent after every other property", function()
		const parent = Instance.new("Folder")
		local nameWhenAdded = ""
		parent.ChildAdded:Connect(function(child)
			nameWhenAdded = child.Name
		end)
		const child = instantiate("Folder", {
			Parent = parent,
			Name = "Child",
		})
		j.expect(child.Parent).toBe(parent)
		task.wait()
		j.expect(nameWhenAdded).toBe("Child")
	end)

	j.it("errors for an unknown class or property", function()
		j.expect(function()
			instantiate("NotAClass", {})
		end).toThrow()
		j.expect(function()
			instantiate("Folder", { NotAProperty = 1 })
		end).toThrow()
	end)
end)

j.describe("cloneCharacter", function()
	const function createCharacter(): Model
		const character = Instance.new("Model")
		const root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.CFrame = CFrame.new(10, 20, 30)
		root.Parent = character
		character.PrimaryPart = root
		return character
	end

	j.it("clones a character that isn't archivable and leaves it that way", function()
		const character = createCharacter()
		character.Archivable = false
		const clone = cloneCharacter(character)
		j.expect(clone).never.toBe(character)
		j.expect(clone:FindFirstChild("HumanoidRootPart")).toBeDefined()
		j.expect(character.Archivable).toBe(false)
	end)

	j.it("moves only the clone to the origin", function()
		const character = createCharacter()
		const clone = cloneCharacter(character)
		j.expect(clone:GetPivot().Position).toEqual(Vector3.zero)
		j.expect(character:GetPivot().Position).toEqual(Vector3.new(10, 20, 30))
	end)
end)
