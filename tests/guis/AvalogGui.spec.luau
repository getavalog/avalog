const j = require("@devPackages/JestGlobals")
local avalogModule = require("../support/avalogModule")
local createFakeRunService = require("../support/createFakeRunService")
local mockButton = require("../support/mockButton")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local mountComponent = require("../support/mountComponent")

mockNet()
mockServices({
	RunService = createFakeRunService({ IsRunning = false }),
})
const press = mockButton()
j.jest.mock(avalogModule.components.Avalog, function()
	return function()
		return Instance.new("Frame")
	end
end)

const AvalogGui: any = require("@src/guis/AvalogGui")
const avalogState: any = require("@src/state/avalogState")
const promptsState: any = require("@src/state/promptsState")

const function mountGui(): any
	return mountComponent.mount(function()
		return AvalogGui {}
	end)
end

const function getOverlay(gui: Instance): any
	return gui:FindFirstChild("PromptOverlay")
end

const function getTitle(gui: Instance): string
	return getOverlay(gui):FindFirstChild("Title", true).Text
end

const function getButton(gui: Instance, index: number): any
	for _, child in getOverlay(gui):FindFirstChild("Actions", true):GetChildren() do
		if child:IsA("GuiButton") and child.LayoutOrder == index then
			return child
		end
	end
	error(`No action {index}`)
end

j.beforeEach(function()
	avalogState.setOpen(true)
	return nil
end)

j.afterEach(function()
	mountComponent.unmountAll()
	promptsState.clear()
	avalogState.setOpen(false)
	return nil
end)

j.describe("AvalogGui prompts", function()
	j.it("overlays the menu only while a prompt is queued", function()
		const gui = mountGui()
		j.expect(getOverlay(gui)).toBeNil()
		const guid = promptsState.push({
			title = "Reset?",
			body = "This can't be undone.",
		})
		const overlay = getOverlay(gui)
		j.expect(overlay:IsA("GuiButton")).toBe(true)
		j.expect(overlay.InputSink).toBe(Enum.InputSink.All)
		j.expect(getTitle(gui)).toBe("Reset?")
		j.expect(overlay:FindFirstChild("Body", true).Text).toBe("This can't be undone.")
		for _, sibling in gui:GetChildren() do
			if sibling ~= overlay and sibling:IsA("GuiObject") then
				j.expect(overlay.ZIndex).toBeGreaterThan(sibling.ZIndex)
			end
		end
		press(overlay)
		j.expect(getOverlay(gui)).toBe(overlay)
		promptsState.pop(guid)
		j.expect(getOverlay(gui)).toBeNil()
	end)

	j.it("shows a prompt's custom body", function()
		const gui = mountGui()
		promptsState.push({
			title = "Update",
			bodyOverride = function()
				const body = Instance.new("Frame")
				body.Name = "CustomBody"
				return body
			end,
		})
		j.expect(getOverlay(gui):FindFirstChild("CustomBody", true)).never.toBeNil()
	end)

	j.it("centers the prompt on both axes", function()
		const gui = mountGui()
		promptsState.push({ title = "Reset?" })
		const center = getOverlay(gui):FindFirstChild("Center", true)
		j.expect(center:HasTag("justify-center")).toBe(true)
		j.expect(center:HasTag("content-center")).toBe(true)
	end)

	j.it("hides a prompt while the menu is closed, and shows it when it opens", function()
		avalogState.setOpen(false)
		const gui = mountGui()
		promptsState.push({ title = "Reset?" })
		j.expect(gui.Visible).toBe(false)
		avalogState.setOpen(true)
		j.expect(gui.Visible).toBe(true)
		j.expect(getTitle(gui)).toBe("Reset?")
	end)

	j.it("runs the pressed action and moves on to the next prompt", function()
		const onConfirm = j.jest.fn()
		const onCancel = j.jest.fn()
		const gui = mountGui()
		promptsState.push({
			title = "First",
			actions = {
				{
					text = "Confirm",
					onPress = function()
						onConfirm()
					end,
				},
				{
					text = "Cancel",
					onPress = function()
						onCancel()
					end,
				},
			},
		})
		promptsState.push({
			title = "Second",
			actions = {
				{
					text = "Okay",
				},
			},
		})
		j.expect(getTitle(gui)).toBe("First")
		press(getButton(gui, 1))
		j.expect(onConfirm).toHaveBeenCalledTimes(1)
		j.expect(onCancel).never.toHaveBeenCalled()
		j.expect(getTitle(gui)).toBe("Second")
		press(getButton(gui, 1))
		j.expect(getOverlay(gui)).toBeNil()
	end)

	j.it("stays open after an action with popOnPress off", function()
		const onBuy = j.jest.fn()
		const gui = mountGui()
		promptsState.push({
			title = "Keep your outfit?",
			actions = {
				{
					text = "Buy",
					popOnPress = false,
					onPress = function()
						onBuy()
					end,
				},
			},
		})
		press(getButton(gui, 1))
		press(getButton(gui, 1))
		j.expect(onBuy).toHaveBeenCalledTimes(2)
		j.expect(getTitle(gui)).toBe("Keep your outfit?")
	end)

	j.it("shows a prompt pushed from an action", function()
		const gui = mountGui()
		promptsState.push({
			title = "First",
			actions = {
				{
					text = "Next",
					onPress = function()
						promptsState.push({ title = "Follow-up" })
					end,
				},
			},
		})
		press(getButton(gui, 1))
		j.expect(getTitle(gui)).toBe("Follow-up")
		j.expect(promptsState.queue()).toHaveLength(1)
	end)

	j.it("keeps each action's variant", function()
		const gui = mountGui()
		promptsState.push({
			title = "Delete?",
			actions = {
				{
					text = "Delete",
					variant = "danger",
				},
				{
					text = "Cancel",
				},
			},
		})
		j.expect(getButton(gui, 1):HasTag("bg-danger")).toBe(true)
		j.expect(getButton(gui, 2):HasTag("bg-secondary")).toBe(true)
	end)
end)
