const j = require("@devPackages/JestGlobals")
local avalogModule = require("../support/avalogModule")
local createFakePlayers = require("../support/createFakePlayers")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")

const net = mockNet()
const services: { [string]: any } = {}
mockServices(services)

const ViewportGui = j.jest.fn()
const restoreCoreUi = j.jest.fn()
const disableCoreUi = j.jest.fn()
const createTopbarButton = j.jest.fn()
const loadPromotedSection = j.jest.fn()
const state = {
	start = j.jest.fn(),
	destroy = j.jest.fn(),
}
local viewportGuiLoadCount = 0
j.jest.mock(avalogModule.guis.ViewportGui, function()
	viewportGuiLoadCount += 1
	return ViewportGui
end)
j.jest.mock(avalogModule.utils.disableCoreUi, function()
	return disableCoreUi
end)
j.jest.mock(avalogModule.utils.createTopbarButton, function()
	return createTopbarButton
end)
j.jest.mock(avalogModule.state.avatarState, function()
	return { purchase = function() end }
end)
j.jest.mock(avalogModule.state.catalogState, function()
	return { loadPromotedSection = loadPromotedSection }
end)
j.jest.mock(avalogModule.state, function()
	return state
end)

j.describe("client loader", function()
	local client: any
	local avalogState: any

	j.beforeEach(function()
		j.jest.resetModules()
		const mocks: { any } = {
			ViewportGui,
			restoreCoreUi,
			disableCoreUi,
			createTopbarButton,
			loadPromotedSection,
			state.start,
			state.destroy,
		}
		for _, mock in mocks do
			mock.mockReset()
		end
		net.recordMenuOpen.fire.mockReset()
		const _, callRestore = j.jest.fn(function()
			restoreCoreUi()
		end)
		disableCoreUi.mockReturnValue(callRestore)
		viewportGuiLoadCount = 0
		services.Players = createFakePlayers()
		services.Players.LocalPlayer = {
			WaitForChild = function()
				return "PlayerGui"
			end,
		}
		client = require("@src/loader/client")
		avalogState = require("@src/state/avalogState")
		return nil
	end)

	j.describe("setSearch", function()
		j.it("changes only what's given", function()
			avalogState.setSort("favorites")
			avalogState.setFilter("limited", true)
			client.setSearch("hat")
			j.expect(avalogState.query()).toBe("hat")
			j.expect(avalogState.sort()).toBe("favorites")
			j.expect(avalogState.isFilterEnabled("limited")).toBe(true)
		end)

		j.it("replaces every filter, even with none", function()
			avalogState.setFilter("limited", true)
			client.setSearch("hat", { filters = { "offsale", "byRoblox" } })
			j.expect(avalogState.filters()).toEqual({
				offsale = true,
				byRoblox = true,
			})
			client.setSearch("hat", { filters = {} })
			j.expect(avalogState.filters()).toEqual({})
		end)

		j.it("changes nothing when a sort or filter is unknown", function()
			j.expect(function()
				client.setSearch("hat", {
					sort = "favorites",
					filters = { "limited", "shiny" },
				})
			end).toThrow('Unknown filter "shiny"')
			j.expect(function()
				client.setSearch("hat", { sort = "random" })
			end).toThrow('Unknown sort "random"')
			j.expect(avalogState.query()).toBe("")
			j.expect(avalogState.sort()).toBe("relevance")
			j.expect(avalogState.filters()).toEqual({})
		end)
	end)

	j.describe("setCategory", function()
		j.it("sets a category, with or without a subcategory", function()
			client.setCategory("clothing", "pants")
			j.expect(avalogState.category()).toBe("clothing")
			j.expect(avalogState.subcategory()).toBe("pants")
			client.setCategory("clothing")
			j.expect(avalogState.subcategory()).toBeNil()
		end)

		j.it("accepts every category and subcategory", function()
			const constants = require("@src/constants")
			for _, category in constants.categories do
				client.setCategory(category.id)
				for _, subcategory in category.subcategories or {} do
					client.setCategory(category.id, subcategory.id)
				end
			end
		end)

		j.it("changes nothing when either is unknown or they don't match", function()
			j.expect(function()
				client.setCategory("cars")
			end).toThrow('Unknown category "cars"')
			j.expect(function()
				client.setCategory("clothing", "hats")
			end).toThrow('Category "clothing" has no subcategory "hats"')
			j.expect(function()
				client.setCategory("home", "hats")
			end).toThrow()
			j.expect(avalogState.category()).toBe("home")
		end)
	end)

	j.describe("lifecycle", function()
		j.afterEach(function()
			client.destroy()
			return nil
		end)

		j.it("mounts once into PlayerGui", function()
			client.start()
			client.start()
			j.expect(ViewportGui).toHaveBeenCalledTimes(1)
			j.expect(ViewportGui).toHaveBeenCalledWith({ Parent = "PlayerGui" })
			j.expect(state.start).toHaveBeenCalledTimes(1)
		end)

		j.it("loads the UI on start, once games have set the theme", function()
			j.expect(viewportGuiLoadCount).toBe(0)
			client.start()
			j.expect(viewportGuiLoadCount).toBe(1)
		end)

		j.it("loads the promoted section on start, once games have set the config", function()
			client.start()
			client.start()
			j.expect(loadPromotedSection).toHaveBeenCalledTimes(1)
		end)

		j.it("adds the topbar button unless it's disabled", function()
			const config: any = require("@src/config")
			config.disableTopbarButton = true
			client.start()
			j.expect(createTopbarButton).never.toHaveBeenCalled()
			client.destroy()
			config.disableTopbarButton = false
			client.start()
			j.expect(createTopbarButton).toHaveBeenCalledTimes(1)
		end)

		j.it("reports only real changes to whether the menu is open", function()
			client.start()
			j.expect(net.recordMenuOpen.fire).never.toHaveBeenCalled()
			client.setOpen(true)
			client.setOpen(true)
			client.setOpen(false)
			j.expect(net.recordMenuOpen.fire.mock.calls).toEqual({ { true }, { false } })
		end)

		j.it("restores the core UI when the menu closes or Avalog is destroyed", function()
			client.start()
			client.setOpen(true)
			client.setOpen(false)
			j.expect(disableCoreUi.mock.calls).toHaveLength(#restoreCoreUi.mock.calls)
			client.setOpen(true)
			client.destroy()
			j.expect(disableCoreUi.mock.calls).toHaveLength(#restoreCoreUi.mock.calls)
		end)

		j.it("closes when the server locks it", function()
			client.start()
			client.setOpen(true)
			net.callbacks.setLocked(true)
			j.expect(client.open()).toBe(false)
			j.expect(client.isLocked()).toBe(true)
		end)

		j.it("does nothing when destroyed before starting", function()
			client.destroy()
			j.expect(state.destroy).never.toHaveBeenCalled()
		end)

		j.it("stops listening to the server when destroyed", function()
			client.start()
			client.destroy()
			j.expect(net.callbacks.setLocked).toBeNil()
			j.expect(state.destroy).toHaveBeenCalledTimes(1)
		end)
	end)
end)
