const StarterGui = game:GetService("StarterGui")

const j = require("@devPackages/JestGlobals")
local createFakePlayers = require("../support/createFakePlayers")
local createFakeRunService = require("../support/createFakeRunService")
local flushDeferred = require("../support/flushDeferred")
local mockServices = require("../support/mockServices")
local mountComponent = require("../support/mountComponent")

mockServices({
	Players = createFakePlayers(),
	ReplicatedStorage = Instance.new("Folder"),
	RunService = createFakeRunService({ IsRunning = false }),
})

const v = require("@packages/vide") :: any
const cloud: any = require("@src/cloud")
const config: any = require("@src/config")
const constants: any = require("@src/constants")
const tilly: any = require("@src/styling/tilly")
const HomePage: any = require("@src/components/HomePage")
const ItemSections: any = require("@src/components/ItemSections")

const TWO_COLUMN_WIDTH = 268
const ITEM_WIDTH = 128
const PRICED_ROW_HEIGHT = ITEM_WIDTH + 80
const UNPRICED_ROW_HEIGHT = ITEM_WIDTH + 52

const function createItems(count: number, price: number?): { any }
	const items = {}
	for id = 1, count do
		table.insert(items, {
			id = id,
			name = `Item{id}`,
			creator = "Creator",
			price = price,
		})
	end
	return items
end

j.describe("item sections", function()
	local screen: ScreenGui

	j.beforeEach(function()
		screen = Instance.new("ScreenGui")
		screen.Name = "AvalogSpec"
		screen.Archivable = false
		screen.Parent = StarterGui
		tilly:mount(screen)
		return nil
	end)

	j.afterEach(function()
		mountComponent.unmountAll()
		screen:Destroy()
		return nil
	end)

	j.afterAll(function()
		tilly:destroy()
		return nil
	end)

	const function settle()
		for _ = 1, 3 do
			flushDeferred()
		end
	end

	const function mountSized(component: any, props: { [any]: any }, height: number): any
		const sizedProps: { [any]: any } = table.clone(props) :: any
		sizedProps[1] = {
			Size = UDim2.fromOffset(TWO_COLUMN_WIDTH, height),
			Parent = screen,
		}
		const list = mountComponent.mount(function()
			return component(sizedProps)
		end)
		settle()
		return list
	end

	const function rowAt(list: any, index: number): any
		return list.Content:FindFirstChild(`Item{index}`)
	end

	const function shownTitles(list: any): { string }
		const titles: { any } = {}
		for _, descendant in list:GetDescendants() do
			if descendant.Name == "Title" then
				table.insert(titles, descendant)
			end
		end
		table.sort(titles, function(a: any, b: any)
			return a.Parent.Position.Y.Offset < b.Parent.Position.Y.Offset
		end)
		const texts = {}
		for _, title in titles do
			table.insert(texts, title.Text)
		end
		return texts
	end

	const function countButtons(root: Instance): number
		local count = 0
		for _, descendant in root:GetDescendants() do
			if descendant:IsA("GuiButton") then
				count += 1
			end
		end
		return count
	end

	j.describe("ItemSections", function()
		j.it("creates only the rows in view", function()
			const list = mountSized(ItemSections, {
				sections = v.source({
					{
						id = "long",
						title = "Long",
						items = createItems(200, 10),
					},
				}),
			}, 400)
			j.expect(countButtons(list)).toBeGreaterThan(0)
			j.expect(countButtons(list)).toBeLessThan(20)
			j.expect(shownTitles(list)).toEqual({ "Long" })
			list.CanvasPosition = Vector2.new(0, 5000)
			settle()
			j.expect(shownTitles(list)).toEqual({})
			j.expect(countButtons(list)).toBeLessThan(20)
		end)

		j.it("spaces sections and leaves out the price line of unpriced rows", function()
			const list = mountSized(ItemSections, {
				sections = v.source({
					{
						id = "priced",
						title = "Priced",
						items = createItems(2, 10),
					},
					{
						id = "unpriced",
						title = "Unpriced",
						items = createItems(2),
					},
				}),
			}, 1000)
			j.expect(rowAt(list, 1).Size.Y.Offset).toBe(28)
			j.expect(rowAt(list, 2).Position.Y.Offset).toBe(40)
			j.expect(rowAt(list, 2).Size.Y.Offset).toBe(PRICED_ROW_HEIGHT)
			j.expect(rowAt(list, 3).Size.Y.Offset).toBe(32)
			j.expect(rowAt(list, 4).Size.Y.Offset).toBe(UNPRICED_ROW_HEIGHT)
		end)

		j.it("turns rows into titles and back as sections load and reorder", function()
			const first = {
				id = "first",
				title = "First",
				items = {},
			}
			const second = {
				id = "second",
				title = "Second",
				items = createItems(2, 10),
			}
			const sections = v.source({ first, second })
			const list = mountSized(ItemSections, { sections = sections }, 1000)
			j.expect(shownTitles(list)).toEqual({ "First", "Second" })
			j.expect(countButtons(list)).toBe(2)

			const loadedFirst: { [string]: any } = table.clone(first) :: any
			loadedFirst.items = createItems(3, 10)
			sections({ loadedFirst, second })
			settle()
			j.expect(shownTitles(list)).toEqual({ "First", "Second" })
			j.expect(countButtons(list)).toBe(5)

			sections({ second, loadedFirst })
			settle()
			j.expect(shownTitles(list)).toEqual({ "Second", "First" })
			j.expect(countButtons(list)).toBe(5)
		end)

		j.it("loads more near the end of the last section", function()
			const onLoadMore = j.jest.fn()
			const list = mountSized(ItemSections, {
				sections = v.source({
					{
						id = "long",
						items = createItems(100, 10),
					},
				}),
				onLoadMore = onLoadMore,
			}, 400)
			onLoadMore.mockClear()
			list.CanvasPosition = Vector2.new(0, 1000)
			settle()
			j.expect(onLoadMore).never.toHaveBeenCalled()
			list.CanvasPosition = Vector2.new(0, list.AbsoluteCanvasSize.Y - 500)
			settle()
			j.expect(onLoadMore).toHaveBeenCalledTimes(1)
		end)
	end)

	j.describe("HomePage", function()
		const function setCloudOrdering(ordering: { string }?)
			cloud.setAppConfig({
				latestVersion = "1.0.0",
				shownCosmetics = {},
				featuredItems = {},
				cosmeticItems = {},
				homeSectionOrdering = ordering,
			})
			settle()
		end

		const function mountHomePage(sections: any): any
			return mountSized(HomePage, { sections = sections }, 2000)
		end

		const function titlesOf(sectionIds: { string }): { string }
			const titles = {}
			for _, sectionId in sectionIds do
				for _, section in constants.homeSections do
					if section.id == sectionId then
						table.insert(titles, section.title)
					end
				end
			end
			return titles
		end

		j.afterEach(function()
			config.homeSectionOrdering = nil
			setCloudOrdering(nil)
			return nil
		end)

		j.it("titles sections before their items load, but hides an empty promoted section", function()
			const sections = v.source({})
			const page = mountHomePage(sections)
			j.expect(shownTitles(page)).toEqual(titlesOf({ "featured", "all", "cosmetics" }))
			j.expect(countButtons(page)).toBe(0)
			sections({ promoted = createItems(2, 10) })
			settle()
			j.expect(shownTitles(page)).toEqual(titlesOf({ "promoted", "featured", "all", "cosmetics" }))
			j.expect(countButtons(page)).toBe(2)
			sections({ promoted = {} })
			settle()
			j.expect(shownTitles(page)).toEqual(titlesOf({ "featured", "all", "cosmetics" }))
		end)

		j.it("follows the app config's ordering when the config has none", function()
			const page = mountHomePage(v.source({ promoted = createItems(1, 10) }))
			setCloudOrdering({ "all", "cosmetics" })
			j.expect(shownTitles(page)).toEqual(titlesOf({ "all", "cosmetics", "promoted", "featured" }))
			setCloudOrdering(nil)
			j.expect(shownTitles(page)).toEqual(titlesOf({ "promoted", "featured", "all", "cosmetics" }))
		end)

		j.it("prefers the config's ordering over the app config's", function()
			config.homeSectionOrdering = { "cosmetics" }
			setCloudOrdering({ "all", "featured" })
			const page = mountHomePage(v.source({ promoted = createItems(1, 10) }))
			j.expect(shownTitles(page)).toEqual(titlesOf({ "cosmetics", "promoted", "featured", "all" }))
		end)
	end)
end)
