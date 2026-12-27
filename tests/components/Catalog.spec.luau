const StarterGui = game:GetService("StarterGui")

const j = require("@devPackages/JestGlobals")
local createFakePlayers = require("../support/createFakePlayers")
local createFakeRunService = require("../support/createFakeRunService")
local flushDeferred = require("../support/flushDeferred")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local mountComponent = require("../support/mountComponent")

mockNet()
mockServices({
	Players = createFakePlayers(),
	ReplicatedStorage = Instance.new("Folder"),
	RunService = createFakeRunService({ IsRunning = false }),
})

const v = require("@packages/vide") :: any
const Catalog: any = require("@src/components/Catalog")
const avalogState: any = require("@src/state/avalogState")
const catalogState: any = require("@src/state/catalogState")
const tilly: any = require("@src/styling/tilly")

j.describe("Catalog", function()
	local screen: ScreenGui
	local catalog: any

	const function settle()
		for _ = 1, 3 do
			flushDeferred()
		end
	end

	const function setOpen(isOpen: boolean)
		avalogState.setOpen(isOpen)
		settle()
	end

	j.beforeEach(function()
		screen = Instance.new("ScreenGui")
		screen.Name = "AvalogSpec"
		screen.Archivable = false
		screen.Parent = StarterGui
		tilly:mount(screen)
		mountComponent.mount(function()
			v.effect(function()
				screen.Enabled = avalogState.open()
			end)
			catalog = Catalog {
				category = v.source("all"),
				subcategory = v.source(nil),
				query = v.source(""),
				items = v.source(catalogState.mockItems(200)),
				sections = v.source({}),
				loading = v.source(false),
				{
					Size = UDim2.fromOffset(500, 500),
					Visible = avalogState.open,
					Parent = screen,
				},
			}
			return catalog
		end)
		settle()
		return nil
	end)

	j.afterEach(function()
		mountComponent.unmountAll()
		avalogState.setOpen(false)
		screen:Destroy()
		return nil
	end)

	j.afterAll(function()
		tilly:destroy()
		return nil
	end)

	j.it("creates its page only once the menu opens", function()
		j.expect(catalog:FindFirstChild("ItemsPage")).toBeNil()
		setOpen(true)
		j.expect(catalog:FindFirstChild("ItemsPage")).toBeDefined()
	end)

	j.it("keeps its page and scroll position while the menu is closed", function()
		setOpen(true)
		const page = catalog.ItemsPage
		page.CanvasPosition = Vector2.new(0, 1000)
		settle()
		j.expect(page.CanvasPosition.Y).toBe(1000)
		setOpen(false)
		j.expect(catalog:FindFirstChild("ItemsPage")).toBe(page)
		setOpen(true)
		j.expect(page.CanvasPosition.Y).toBe(1000)
	end)
end)
