const j = require("@devPackages/JestGlobals")
local mockServices = require("../support/mockServices")

const services: { [string]: any } = { ReplicatedStorage = Instance.new("Folder") }
mockServices(services)

j.describe("shared Tilly instance", function()
	local tilly: any

	const function loadTokens(themeTokens: { [string]: any }): { [string]: any }
		j.jest.resetModules()
		const config: any = require("@src/config")
		config.themeTokens = themeTokens
		tilly = require("@src/styling/tilly") :: any
		return tilly:getTokens()
	end

	j.afterEach(function()
		tilly:destroy()
		return nil
	end)

	j.it("overrides only the tokens the config sets", function()
		const defaultTokens = table.clone(loadTokens({}))
		tilly:destroy()

		const red = Color3.new(1, 0, 0)
		const tokens = loadTokens({ ["color-primary"] = red })
		j.expect(defaultTokens["color-primary"]).never.toBe(red)
		defaultTokens["color-primary"] = red
		j.expect(tokens).toEqual(defaultTokens)
	end)

	j.it("overrides Tilly's own tokens", function()
		j.expect(loadTokens({ spacing = 6 }).spacing).toBe(6)
	end)

	j.it("makes new tokens usable as tags", function()
		const brand = Color3.new(0, 1, 0)
		loadTokens({ ["color-brand"] = brand })
		tilly:addTags(Instance.new("Frame"), "bg-brand")
		for _, rule in tilly.styleSheet:GetChildren() do
			if rule.Selector == ".bg-brand" then
				j.expect(rule:GetProperty("BackgroundColor3")).toBe(brand)
				return
			end
		end
		error("No rule was made for bg-brand")
	end)
end)
