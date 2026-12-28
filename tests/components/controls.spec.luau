const j = require("@devPackages/JestGlobals")
local createFakeRunService = require("../support/createFakeRunService")
local flushDeferred = require("../support/flushDeferred")
local mockButton = require("../support/mockButton")
local mockServices = require("../support/mockServices")
local mountComponent = require("../support/mountComponent")

mockServices({
	ReplicatedStorage = Instance.new("Folder"),
	RunService = createFakeRunService({ IsRunning = false }),
})
const press = mockButton()
const mount = mountComponent.mount

const v = require("@packages/vide") :: any
const assets: any = require("@src/assets")
const constants: any = require("@src/constants")
const Bevel: any = require("@src/components/Bevel")
const Button: any = require("@src/components/Button")
const CategoryTabs: any = require("@src/components/CategoryTabs")
const Checkbox: any = require("@src/components/Checkbox")
const CheckboxOption: any = require("@src/components/CheckboxOption")
const EmoteButton: any = require("@src/components/EmoteButton")
const Gui: any = require("@src/components/Gui")
const IconButton: any = require("@src/components/IconButton")
const PanelSlot: any = require("@src/components/PanelSlot")
const Radio: any = require("@src/components/Radio")
const RadioOption: any = require("@src/components/RadioOption")
const SearchBar: any = require("@src/components/SearchBar")
const SearchPanel: any = require("@src/components/SearchPanel")
const Section: any = require("@src/components/Section")
const Slider: any = require("@src/components/Slider")
const Tabs: any = require("@src/components/Tabs")

const function find(root: Instance, name: string): any
	return root:FindFirstChild(name, true)
end

const function findOption(root: Instance, label: string): any
	for _, descendant: any in root:GetDescendants() do
		if descendant:IsA("GuiButton") and descendant:FindFirstChild("Label") and descendant.Label.Text == label then
			return descendant
		end
	end
	return nil
end

const function texts(root: Instance): { string }
	const found: { string } = {}
	for _, descendant: any in root:GetDescendants() do
		if descendant:IsA("TextLabel") then
			table.insert(found, descendant.Text)
		end
	end
	return found
end

j.afterEach(function()
	mountComponent.unmountAll()
	return nil
end)

j.describe("Button", function()
	j.it("uses its variant's color, secondary by default", function()
		const variant = v.source(nil)
		const button = mount(function()
			return Button {
				variant = variant,
			}
		end)
		j.expect(button:HasTag("bg-secondary")).toBe(true)
		variant("danger")
		j.expect(button:HasTag("bg-danger")).toBe(true)
		j.expect(button:HasTag("bg-secondary")).toBe(false)
		variant("ghost")
		j.expect(button:HasTag("bg-danger")).toBe(false)
	end)

	j.it("fades when disabled, unless it has no surface", function()
		const isDisabled = v.source(false)
		const button = mount(function()
			return Button {
				variant = "primary",
				disabled = isDisabled,
			}
		end)
		const ghost = mount(function()
			return Button {
				variant = "ghost",
				disabled = true,
			}
		end)
		j.expect(button.BackgroundTransparency).toBe(0)
		isDisabled(true)
		j.expect(button.BackgroundTransparency).toBe(0.5)
		j.expect(ghost.BackgroundTransparency).toBe(0)
	end)

	j.it("presses only while enabled", function()
		const isDisabled = v.source(true)
		const onPress = j.jest.fn()
		const button = mount(function()
			return Button {
				disabled = isDisabled,
				onPress = onPress,
			}
		end)
		press(button)
		j.expect(onPress).never.toHaveBeenCalled()
		isDisabled(false)
		press(button)
		j.expect(onPress).toHaveBeenCalledTimes(1)
	end)

	j.it("shows asset ids as images and anything else as text", function()
		const content = v.source({ "rbxassetid://1", "100" })
		const button = mount(function()
			return Button {
				content = content,
			}
		end)
		j.expect(button:FindFirstChildWhichIsA("ImageLabel", true).Image).toBe("rbxassetid://1")
		j.expect(texts(button)).toEqual({ "100" })
		content({ "Offsale" })
		j.expect(button:FindFirstChildWhichIsA("ImageLabel", true)).toBeNil()
		content(nil)
		j.expect(texts(button)).toEqual({})
	end)

	j.it("colors its icons like its text", function()
		const button = mount(function()
			return Button {
				content = { "rbxassetid://1", "100" },
			}
		end)
		const iconText = button:FindFirstChildWhichIsA("ImageLabel", true).Parent
		j.expect(iconText:HasTag("child_text-gray-100")).toBe(true)
		j.expect(iconText:HasTag("child_fill-gray-100")).toBe(true)
	end)

	j.it("uses its size's padding unless given its own", function()
		const large = mount(function()
			return Button {
				size = "large",
			}
		end)
		const custom = mount(function()
			return Button {
				size = "large",
				padding = {
					x = 1,
					y = 0,
				},
			}
		end)
		j.expect(large:HasTag("px-5")).toBe(true)
		j.expect(custom:HasTag("px-1")).toBe(true)
		j.expect(custom:HasTag("px-5")).toBe(false)
	end)
end)

j.describe("IconButton and EmoteButton", function()
	j.it("show their icon", function()
		for _, component: any in { IconButton, EmoteButton } do
			const button = mount(function()
				return component {
					icon = "rbxassetid://5",
				}
			end)
			j.expect(find(button, "Icon").Image).toBe("rbxassetid://5")
		end
	end)

	j.it("tints icons with the theme, but not emote thumbnails", function()
		const iconButton = mount(function()
			return IconButton {
				icon = "rbxassetid://5",
			}
		end)
		const emoteButton = mount(function()
			return EmoteButton {
				icon = "rbxassetid://5",
			}
		end)
		j.expect(find(iconButton, "Icon"):HasTag("fill-gray-100")).toBe(true)
		j.expect(find(emoteButton, "Icon"):HasTag("fill-gray-100")).toBe(false)
	end)

	j.it("highlights a playing emote", function()
		const isPlaying = v.source(false)
		const button = mount(function()
			return EmoteButton {
				icon = "",
				playing = isPlaying,
			}
		end)
		j.expect(button:HasTag("bg-secondary")).toBe(true)
		isPlaying(true)
		j.expect(button:HasTag("bg-primary")).toBe(true)
	end)
end)

j.describe("Bevel", function()
	j.it("draws nothing without a parent height or lip", function()
		const bevel = mount(function()
			return Bevel {
				lip = 3,
				color = Color3.new(0.5, 0.5, 0.5),
			}
		end)
		j.expect(bevel.Color).toEqual(ColorSequence.new(Color3.new(1, 1, 1)))
	end)
end)

j.describe("checkboxes and radios", function()
	j.it("show their mark only when on", function()
		const isOn = v.source(false)
		const checkbox = mount(function()
			return Checkbox {
				checked = isOn,
			}
		end)
		const radio = mount(function()
			return Radio {
				selected = isOn,
			}
		end)
		j.expect(find(checkbox, "Checkmark")).toBeNil()
		j.expect(find(radio, "Fill")).toBeNil()
		isOn(true)
		j.expect(find(checkbox, "Checkmark").Image).toBe(assets.icons["checkmark.svg"])
		j.expect(find(radio, "Fill")).toBeDefined()
		isOn(false)
		j.expect(find(checkbox, "Checkmark")).toBeNil()
	end)

	j.it("color their checkmark to contrast with their surface in any theme", function()
		const colorsByVariant: { [string]: { surface: string, checkmark: string } } = {
			primary = {
				surface = "bg-primary",
				checkmark = "fill-gray-100",
			},
			secondary = {
				surface = "bg-gray-100",
				checkmark = "fill-background",
			},
		}
		for variant, colors in colorsByVariant do
			const checkbox = mount(function()
				return Checkbox {
					checked = true,
					variant = variant,
				}
			end)
			j.expect(checkbox:HasTag(colors.surface)).toBe(true)
			j.expect(find(checkbox, "Checkmark"):HasTag(colors.checkmark)).toBe(true)
		end
	end)

	j.it("asks for the opposite of the current value", function()
		const isChecked = v.source(false)
		const onChange = j.jest.fn()
		const option = mount(function()
			return CheckboxOption {
				label = "Option",
				checked = isChecked,
				onChange = onChange,
			}
		end)
		press(option)
		isChecked(true)
		press(option)
		j.expect(onChange.mock.calls).toEqual({ { true }, { false } })
	end)

	j.it("can be pressed without listeners", function()
		const checkboxOption = mount(function()
			return CheckboxOption {
				label = "Option",
				checked = false,
			}
		end)
		const radioOption = mount(function()
			return RadioOption {
				label = "Option",
				selected = false,
			}
		end)
		j.expect(function()
			press(checkboxOption)
			press(radioOption)
		end).never
			.toThrow()
	end)
end)

j.describe("Tabs", function()
	j.it("underlines the active tab and selects a pressed one", function()
		const active = v.source("first")
		const onSelect = j.jest.fn()
		const tabs = mount(function()
			return Tabs {
				tabs = function()
					return {
						{
							id = "first",
							label = "First",
						},
						{
							id = "second",
							label = "Second",
						},
					}
				end,
				active = active,
				onSelect = onSelect,
			}
		end)
		const second = find(tabs, "second")
		j.expect(second.LayoutOrder).toBe(2)
		j.expect(find(second, "Underline"):HasTag("bg-gray-200")).toBe(false)
		active("second")
		j.expect(find(second, "Underline"):HasTag("bg-gray-200")).toBe(true)
		press(second)
		j.expect(onSelect).toHaveBeenCalledWith("second")
	end)
end)

j.describe("CategoryTabs", function()
	local active: any
	local activeSubcategory: any
	local onSelectSubcategory: any
	local tabs: any

	j.beforeEach(function()
		active = v.source("home")
		activeSubcategory = v.source(nil)
		onSelectSubcategory = j.jest.fn()
		tabs = mount(function()
			return CategoryTabs {
				categories = function()
					return constants.categories
				end,
				active = active,
				activeSubcategory = activeSubcategory,
				onSelectSubcategory = onSelectSubcategory,
			}
		end)
		return nil
	end)

	const function isUnderlined(id: string): boolean
		const row = find(tabs, "Subcategories")
		for _, button in row:GetChildren() do
			if button.Name == id then
				return find(button, "Underline"):HasTag("bg-gray-200")
			end
		end
		return false
	end

	j.it("shows a subcategory row only for categories that have some", function()
		j.expect(find(tabs, "Subcategories")).toBeNil()
		active("clothing")
		j.expect(find(find(tabs, "Subcategories"), "pants")).toBeDefined()
		active("makeup")
		j.expect(find(find(tabs, "Subcategories"), "pants")).toBeNil()
		active("all")
		j.expect(find(tabs, "Subcategories")).toBeNil()
	end)

	j.it("treats All as no subcategory", function()
		active("clothing")
		j.expect(isUnderlined("")).toBe(true)
		activeSubcategory("pants")
		j.expect(isUnderlined("")).toBe(false)
		j.expect(isUnderlined("pants")).toBe(true)
		const row = find(tabs, "Subcategories")
		press(find(row, "shirts"))
		j.expect(onSelectSubcategory).toHaveBeenLastCalledWith("shirts")
		for _, button in row:GetChildren() do
			if button.Name == "" then
				press(button)
			end
		end
		j.expect(onSelectSubcategory).toHaveBeenCalledTimes(2)
		j.expect(onSelectSubcategory).toHaveBeenLastCalledWith(nil)
	end)
end)

j.describe("SearchBar", function()
	j.it("tints its icon with the theme", function()
		const bar = mount(function()
			return SearchBar {}
		end)
		j.expect(find(bar, "Icon"):HasTag("fill-gray-100")).toBe(true)
	end)

	j.it("follows its query and reports typed text", function()
		const query = v.source("hat")
		const onChange = j.jest.fn()
		const bar = mount(function()
			return SearchBar {
				query = query,
				onChange = onChange,
			}
		end)
		const input = find(bar, "Input")
		j.expect(input.Text).toBe("hat")
		j.expect(input.PlaceholderText).toBe("Search...")
		query("cap")
		j.expect(input.Text).toBe("cap")
		input.Text = "cape"
		flushDeferred()
		j.expect(onChange).toHaveBeenLastCalledWith("cape")
	end)
end)

j.describe("SearchPanel", function()
	j.it("lists and reports every sort and filter", function()
		const onSort = j.jest.fn()
		const onFilter = j.jest.fn()
		const onClose = j.jest.fn()
		const sort = v.source("relevance")
		const panel = mount(function()
			return SearchPanel {
				sort = sort,
				isFilterEnabled = function(filter: string)
					return filter == "limited"
				end,
				onSort = onSort,
				onFilter = onFilter,
				onClose = onClose,
			}
		end)
		for _, option in constants.catalog.sorts do
			press(findOption(panel, option.label))
			j.expect(onSort).toHaveBeenLastCalledWith(option.id)
		end
		for _, option in constants.catalog.filters do
			press(findOption(panel, option.label))
			j.expect(onFilter).toHaveBeenLastCalledWith(option.id, option.id ~= "limited")
		end
		press(find(panel, "Back"))
		j.expect(onClose).toHaveBeenCalledTimes(1)
		j.expect(find(findOption(panel, "Favorites"), "Fill")).toBeNil()
		sort("favorites")
		j.expect(find(findOption(panel, "Favorites"), "Fill")).toBeDefined()
		j.expect(find(findOption(panel, "Relevance"), "Fill")).toBeNil()
	end)
end)

j.describe("Slider", function()
	j.it("places its handle at the progress, clamped to the track", function()
		const progress = v.source(0.25)
		const slider = mount(function()
			return Slider {
				progress = progress,
			}
		end)
		const handle = find(slider, "Handle")
		j.expect(handle.Position.X.Scale).toBeCloseTo(0.25)
		progress(4)
		j.expect(handle.Position.X.Scale).toBe(1)
		progress(-1)
		j.expect(handle.Position.X.Scale).toBe(0)
	end)

	j.it("colors its fill and handle with the theme", function()
		const slider = mount(function()
			return Slider {
				progress = 0.5,
			}
		end)
		j.expect(find(slider, "Fill"):HasTag("bg-gray-100")).toBe(true)
		j.expect(find(slider, "Handle"):HasTag("bg-gray-100")).toBe(true)
	end)
end)

j.describe("layout helpers", function()
	j.it("puts a section's title first", function()
		const section = mount(function()
			return Section {
				title = "Sorts",
			}
		end)
		j.expect(find(section, "Title").Text).toBe("Sorts")
		j.expect(find(section, "Title").LayoutOrder).toBe(-1)
		j.expect(find(section, "Title"):HasTag("text-gray-100")).toBe(true)
	end)

	j.it("moves the panel slot from the side to the top in portrait", function()
		const isPortrait = v.source(false)
		const slot = mount(function()
			return PanelSlot {
				isPortrait = isPortrait,
			}
		end)
		j.expect(slot.Size.X.Scale).toBeCloseTo(0.4)
		isPortrait(true)
		j.expect(slot.Size.Y.Scale).toBeCloseTo(0.5)
	end)

	j.it("makes a Frame instead of a ScreenGui in stories", function()
		const isEnabled = v.source(true)
		const gui = mount(function()
			return Gui {
				name = "Menu",
				enabled = isEnabled,
			}
		end)
		j.expect(gui.ClassName).toBe("Frame")
		isEnabled(false)
		j.expect(gui.Visible).toBe(false)
	end)
end)
