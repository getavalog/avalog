const j = require("@devPackages/JestGlobals")
local createAvatarData = require("../support/createAvatarData")
local createFakePlayers = require("../support/createFakePlayers")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const services: { [string]: any } = {}
mockServices(services)

local warnMock: any
j.beforeEach(function()
	j.jest.resetModules()
	table.clear(services)
	warnMock = spyOnWarn()
	services.Players = createFakePlayers()
	return nil
end)

j.describe("disableCoreUi", function()
	local enabledCoreGui: { [Enum.CoreGuiType]: boolean }

	j.beforeEach(function()
		enabledCoreGui = {}
		for _, coreGuiType in Enum.CoreGuiType:GetEnumItems() do
			enabledCoreGui[coreGuiType] = true
		end
		services.StarterGui = {
			GetCoreGuiEnabled = function(_, coreGuiType)
				return enabledCoreGui[coreGuiType]
			end,
			SetCoreGuiEnabled = function(_, coreGuiType, isEnabled)
				if coreGuiType == Enum.CoreGuiType.All then
					for key in enabledCoreGui do
						enabledCoreGui[key] = isEnabled
					end
				else
					enabledCoreGui[coreGuiType] = isEnabled
				end
			end,
		}
		services.GuiService = { TouchControlsEnabled = true }
		services.Players.LocalPlayer = {
			FindFirstChildOfClass = function() end,
		}
		return nil
	end)

	j.it("hides everything and restores only what was showing", function()
		const disableCoreUi = require("@src/utils/disableCoreUi")
		enabledCoreGui[Enum.CoreGuiType.Chat] = false
		const restore = disableCoreUi()
		j.expect(enabledCoreGui[Enum.CoreGuiType.Backpack]).toBe(false)
		j.expect(services.GuiService.TouchControlsEnabled).toBe(false)
		restore()
		j.expect(enabledCoreGui[Enum.CoreGuiType.Backpack]).toBe(true)
		j.expect(enabledCoreGui[Enum.CoreGuiType.Chat]).toBe(false)
		j.expect(services.GuiService.TouchControlsEnabled).toBe(true)
	end)

	j.it("leaves touch controls off when they already were", function()
		const disableCoreUi = require("@src/utils/disableCoreUi")
		services.GuiService.TouchControlsEnabled = false
		disableCoreUi()()
		j.expect(services.GuiService.TouchControlsEnabled).toBe(false)
	end)

	j.it("works with a PlayerModule it can't read controls from", function()
		const disableCoreUi = require("@src/utils/disableCoreUi")
		const playerScripts = Instance.new("Folder")
		const playerModule = Instance.new("ModuleScript")
		playerModule.Name = "PlayerModule"
		playerModule.Parent = playerScripts
		services.Players.LocalPlayer.FindFirstChildOfClass = function()
			return playerScripts
		end
		j.expect(function()
			disableCoreUi()()
		end).never
			.toThrow()
	end)
end)

j.describe("promptSaveAvatar", function()
	local promptSave: any

	j.beforeEach(function()
		promptSave = j.jest.fn()
		services.AvatarEditorService = { PromptSaveAvatar = promptSave }
		services.Players.LocalPlayer = {}
		return nil
	end)

	j.it("saves with the character's rig type", function()
		const promptSaveAvatar = require("@src/utils/promptSaveAvatar")
		const character = Instance.new("Model")
		const humanoid = Instance.new("Humanoid")
		humanoid.RigType = Enum.HumanoidRigType.R6
		humanoid.Parent = character
		services.Players.LocalPlayer.Character = character
		promptSaveAvatar(createAvatarData({ face = 5 }))
		j.expect(promptSave.mock.calls[1][2].Face).toBe(5)
		j.expect(promptSave.mock.calls[1][3]).toBe(Enum.HumanoidRigType.R6)
	end)

	j.it("assumes R15 without a character or Humanoid", function()
		const promptSaveAvatar = require("@src/utils/promptSaveAvatar")
		promptSaveAvatar(createAvatarData())
		services.Players.LocalPlayer.Character = Instance.new("Model")
		promptSaveAvatar(createAvatarData())
		j.expect(promptSave.mock.calls[1][3]).toBe(Enum.HumanoidRigType.R15)
		j.expect(promptSave.mock.calls[2][3]).toBe(Enum.HumanoidRigType.R15)
	end)

	j.it("warns instead of erroring when the prompt fails", function()
		const promptSaveAvatar = require("@src/utils/promptSaveAvatar")
		promptSave.mockImplementation(function()
			error("Not allowed")
		end)
		promptSaveAvatar(createAvatarData())
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)
end)

j.describe("getItemGridLayout", function()
	local getItemGridLayout: any
	j.beforeEach(function()
		services.ReplicatedStorage = Instance.new("Folder")
		getItemGridLayout = require("@src/utils/getItemGridLayout") :: any
		return nil
	end)

	j.it("always has a column of at least the minimum width", function()
		for _, width in { -50, 0, 1, 127, 128 } do
			const layout = getItemGridLayout(width)
			j.expect(layout.columns).toBe(1)
			j.expect(layout.itemWidth).toBe(128)
		end
	end)

	j.it("adds a column as soon as one fits", function()
		j.expect(getItemGridLayout(267).columns).toBe(1)
		j.expect(getItemGridLayout(268).columns).toBe(2)
	end)

	j.it("never makes a row wider than the space", function()
		for width = 128, 2000, 37 do
			const layout = getItemGridLayout(width)
			const rowWidth = layout.columns * layout.itemWidth + (layout.columns - 1) * layout.gap
			j.expect(rowWidth).toBeLessThanOrEqual(width)
			j.expect(layout.itemWidth).toBeGreaterThanOrEqual(128)
			j.expect(layout.itemWidth % 1).toBe(0)
		end
	end)
end)
