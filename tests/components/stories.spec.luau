const j = require("@devPackages/JestGlobals")
local avalogModule = require("../support/avalogModule")
local createFakePlayers = require("../support/createFakePlayers")
local createFakeRunService = require("../support/createFakeRunService")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

mockNet()
mockServices({
	Players = createFakePlayers(),
	ReplicatedStorage = Instance.new("Folder"),
	RunService = createFakeRunService({ IsRunning = false }),
})

j.describe("stories", function()
	for _, folder in { avalogModule.components, avalogModule.guis } do
		for _, storyModule in folder:GetChildren() do
			if string.match(storyModule.Name, "%.story$") == nil then
				continue
			end

			j.it(`mounts {storyModule.Name} with its default controls`, function()
				j.jest.resetModules()
				const warnMock = spyOnWarn()
				const definition: any = (require :: any)(storyModule)
				const v = definition.vide
				const controls = {}
				for name, value in definition.controls or {} do
					controls[name] = v.source(value)
				end
				const target = Instance.new("Frame")
				const destroyRoot = v.root(function()
					const content = definition.story({
						controls = controls,
						target = target,
					})
					if typeof(content) == "Instance" then
						content.Parent = target
					end
				end)
				const instanceCount = #target:GetDescendants()
				destroyRoot()
				j.expect(instanceCount).toBeGreaterThan(0)
				j.expect(warnMock).never.toHaveBeenCalled()
			end)
		end
	end
end)
