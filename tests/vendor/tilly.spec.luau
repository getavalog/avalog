const j = require("@devPackages/JestGlobals")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const services: { [string]: any } = { ReplicatedStorage = Instance.new("Folder") }
mockServices(services)

const Tilly: any = require("@src/vendor/tilly")
const resolveTag: any = require("@src/vendor/tilly/resolveTag")

const TOKENS = {
	spacing = 4,
	["color-brand"] = Color3.new(1, 0, 0),
	["font-sans"] = "rbxassetid://12187372629",
	["font-weight-normal"] = Enum.FontWeight.Medium,
	["font-weight-bold"] = Enum.FontWeight.Bold,
}

j.describe("Tilly", function()
	local tilly: any
	local warnMock: any

	j.beforeEach(function()
		warnMock = spyOnWarn()
		tilly = Tilly.new(TOKENS)
		return nil
	end)

	j.afterEach(function()
		tilly:destroy()
		return nil
	end)

	const function countRules(selector: string): number
		local count = 0
		for _, rule in tilly.styleSheet:GetChildren() do
			if rule.Selector == selector then
				count += 1
			end
		end
		return count
	end

	j.it("merges custom tokens over the defaults", function()
		const tokens = tilly:getTokens()
		j.expect(tokens["color-brand"]).toBe(Color3.new(1, 0, 0))
		j.expect(tokens["color-white"]).toBeDefined()
	end)

	j.it("adds and removes tags", function()
		const frame = Instance.new("Frame")
		const removeTags = tilly:addTags(frame, "bg-brand hover:bg-white")
		j.expect(frame:HasTag("bg-brand")).toBe(true)
		j.expect(frame:HasTag("hover_bg-white")).toBe(true)
		removeTags()
		j.expect(frame:GetTags()).toEqual({})
	end)

	j.it("makes one rule per tag however often it's used", function()
		for _ = 1, 3 do
			tilly:addTags(Instance.new("Frame"), "bg-brand")
		end
		j.expect(countRules(".bg-brand")).toBe(1)
	end)

	j.it("warns about an invalid tag once", function()
		for _ = 1, 2 do
			tilly:addTags(Instance.new("Frame"), "not-a-tag")
		end
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)

	j.it("combines tags that each set part of one property", function()
		tilly:addTags(Instance.new("Frame"), "w-2 h-3")
		j.expect(countRules(".h-3.w-2")).toBe(1)
		tilly:addTags(Instance.new("Frame"), "h-3 w-2")
		j.expect(countRules(".h-3.w-2")).toBe(1)
		tilly:addTags(Instance.new("Frame"), "w-2")
		j.expect(countRules(".h-3.w-2")).toBe(1)
	end)

	j.it("links a root until it's unmounted or destroyed", function()
		const first = Instance.new("Frame")
		const second = Instance.new("Frame")
		const unmount = tilly:mount(first)
		tilly:mount(second)
		const styleLink: any = first:FindFirstChildOfClass("StyleLink" :: any)
		j.expect(styleLink.StyleSheet).toBe(tilly.styleSheet)
		unmount()
		j.expect(#first:GetChildren()).toBe(0)
		tilly:destroy()
		j.expect(#second:GetChildren()).toBe(0)
	end)

	j.describe("resolveTag", function()
		const function resolve(tag: string): any
			return resolveTag(tag, tilly:getTokens())
		end

		j.it("resolves colors, multiples of a base token and pixels", function()
			j.expect(resolve("bg-brand").properties).toEqual({
				BackgroundColor3 = Color3.new(1, 0, 0),
				BackgroundTransparency = 0,
			})
			j.expect(resolve("gap-2").properties.Padding).toEqual(UDim.new(0, 8))
			j.expect(resolve("gap-2.5").properties.Padding).toEqual(UDim.new(0, 10))
			j.expect(resolve("size-px").properties.Size).toEqual(UDim2.fromOffset(1, 1))
		end)

		j.it("sets one axis and leaves the other automatic", function()
			j.expect(resolve("h-3").properties.Size).toEqual(UDim2.fromOffset(0, 12))
			j.expect(resolve("w-3").properties.Size).toEqual(UDim2.fromOffset(12, 0))
		end)

		j.it("turns variants into selectors and gives them priority", function()
			const plain = resolve("bg-brand")
			const hovered = resolve("hover:bg-brand")
			j.expect(hovered.selector).toBe(".hover_bg-brand:Hover")
			j.expect(hovered.priority).toBeGreaterThan(plain.priority)
			j.expect(resolve("*:bg-brand").selector).toBe(".child_bg-brand > GuiObject")
			j.expect(resolve("**:bg-brand").selector).toBe(".desc_bg-brand >> GuiObject")
			j.expect(resolve("bg-brand!").priority).toBeGreaterThan(hovered.priority)
		end)

		j.it("rejects unknown and malformed tags", function()
			for _, tag in { "", "-", "bg-", "bg--brand", "bg-unknown", "gap-x", "gap-1.", "unknown" } do
				j.expect(resolve(tag)).toBeNil()
			end
		end)
	end)
end)
