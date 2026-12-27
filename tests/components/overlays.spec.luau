const j = require("@devPackages/JestGlobals")
local createFakePlayers = require("../support/createFakePlayers")
local createFakeRunService = require("../support/createFakeRunService")
local mockButton = require("../support/mockButton")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local mountComponent = require("../support/mountComponent")

mockNet()
mockServices({
	Players = createFakePlayers(),
	ReplicatedStorage = Instance.new("Folder"),
	RunService = createFakeRunService({ IsRunning = false }),
})
const press = mockButton()
const mount = mountComponent.mount

const v = require("@packages/vide") :: any
const assets: any = require("@src/assets")
const AvatarActions: any = require("@src/components/AvatarActions")
const AvatarPanel: any = require("@src/components/AvatarPanel")
const PermissionBlocker: any = require("@src/components/PermissionBlocker")
const Prompt: any = require("@src/components/Prompt")
const Toast: any = require("@src/components/Toast")
const UpdatePromptBody: any = require("@src/components/UpdatePromptBody")

const function find(root: Instance, name: string): any
	return root:FindFirstChild(name, true)
end

j.afterEach(function()
	mountComponent.unmountAll()
	return nil
end)

j.describe("AvatarActions", function()
	j.it("reports each action and disables only those ruled out", function()
		const canUndo = v.source(false)
		const handlers: { [string]: any } = {
			onClear = j.jest.fn(),
			onUndo = j.jest.fn(),
			onRedo = j.jest.fn(),
			onPurchase = j.jest.fn(),
			onDone = j.jest.fn(),
		}
		const actions = mount(function()
			return AvatarActions {
				canUndo = canUndo,
				onClear = handlers.onClear,
				onUndo = handlers.onUndo,
				onRedo = handlers.onRedo,
				onPurchase = handlers.onPurchase,
				onDone = handlers.onDone,
			}
		end)
		for _, name in { "Clear", "Undo", "Redo", "Purchase", "Done" } do
			press(find(actions, name))
			j.expect(handlers[`on{name}`]).toHaveBeenCalledTimes(if name == "Undo" then 0 else 1)
		end
		canUndo(true)
		press(find(actions, "Undo"))
		j.expect(handlers.onUndo).toHaveBeenCalledTimes(1)
	end)
end)

j.describe("AvatarPanel", function()
	j.it("enables its buttons only when they'd do something", function()
		const items = v.source({})
		const canUndo = v.source(false)
		const canRedo = v.source(false)
		const handlers: { [string]: any } = {
			Purchase = j.jest.fn(),
			Undo = j.jest.fn(),
			Redo = j.jest.fn(),
		}
		const panel = mount(function()
			return AvatarPanel {
				assets = items,
				selected = function()
					return nil
				end,
				canUndo = canUndo,
				canRedo = canRedo,
				onPurchase = handlers.Purchase,
				onUndo = handlers.Undo,
				onRedo = handlers.Redo,
			}
		end)
		for name, handler in handlers do
			press(find(panel, name))
			j.expect(handler).never.toHaveBeenCalled()
		end
		canUndo(true)
		canRedo(true)
		items({
			{
				id = 1,
				name = "Hat",
				creator = "",
			},
		})
		for name, handler in handlers do
			press(find(panel, name))
			j.expect(handler).toHaveBeenCalledTimes(1)
		end
	end)
end)

j.describe("Toast and Prompt", function()
	j.it("make the first action primary unless told otherwise", function()
		const onPress = j.jest.fn()
		for _, component: any in { Toast, Prompt } do
			onPress.mockClear()
			const root = mount(function()
				return component {
					title = "Title",
					actions = {
						{
							text = "First",
							onPress = onPress,
						},
						{
							text = "Second",
						},
						{
							text = "Third",
							variant = "danger",
						},
					},
				}
			end)
			const buttons: { any } = {}
			for _, child in find(root, "Actions"):GetChildren() do
				if child:IsA("GuiButton") then
					buttons[child.LayoutOrder] = child
				end
			end
			j.expect(buttons[1]:HasTag("bg-primary")).toBe(true)
			j.expect(buttons[2]:HasTag("bg-secondary")).toBe(true)
			j.expect(buttons[3]:HasTag("bg-danger")).toBe(true)
			press(buttons[1])
			press(buttons[2])
			j.expect(onPress).toHaveBeenCalledTimes(1)
		end
	end)

	j.it("work without actions, and hide an empty body", function()
		const body: any = v.source(nil)
		const prompt = mount(function()
			return Prompt {
				title = "Title",
				body = body,
			}
		end)
		j.expect(find(prompt, "Body").Visible).toBe(false)
		body("Are you sure?")
		j.expect(find(prompt, "Body").Visible).toBe(true)
		const toast = mount(function()
			return Toast {
				title = "Title",
			}
		end)
		j.expect(find(toast, "Title").Text).toBe("Title")
	end)

	j.it("replace a prompt's body text with custom UI", function()
		const customBody = Instance.new("Frame")
		const prompt = mount(function()
			return Prompt {
				title = "Title",
				body = "Ignored",
				bodyOverride = function()
					return customBody
				end,
			}
		end)
		j.expect(customBody:IsDescendantOf(prompt)).toBe(true)
		j.expect(find(prompt, "Body")).toBeNil()
		j.expect(find(prompt, "Title").Text).toBe("Title")
	end)
end)

j.describe("UpdatePromptBody", function()
	const function mountBody(features: { string }): any
		return mount(function()
			return UpdatePromptBody {
				latestVersion = "2.1.0",
				features = features,
				url = "https://example.com",
			}
		end)
	end

	const function getVisibleTexts(body: Instance): { string }
		const texts: { string } = {}
		for _, descendant in body:GetDescendants() do
			if descendant:IsA("TextLabel") and (descendant.Parent :: GuiObject).Visible then
				table.insert(texts, descendant.Text)
			end
		end
		return texts
	end

	const function getFeatures(body: Instance): { string }
		const features: { string } = {}
		for _, descendant in body:GetDescendants() do
			if descendant:IsA("TextLabel") and string.find(descendant.Text, "• ", 1, true) == 1 then
				features[descendant.LayoutOrder] = descendant.Text
			end
		end
		return features
	end

	j.it("shows the latest version, the features in order and the link", function()
		const body = mountBody({ "Outfits", "Search" })
		j.expect(getVisibleTexts(body)[1]).toContain("Update to v2.1.0")
		j.expect(getFeatures(body)).toEqual({ "• Outfits", "• Search" })
		j.expect(body:FindFirstChildWhichIsA("TextBox", true).Text).toBe("https://example.com")
	end)

	j.it("hides the list when there are no features", function()
		j.expect(getVisibleTexts(mountBody({}))).toHaveLength(1)
	end)
end)

j.describe("PermissionBlocker", function()
	j.it("puts missing permissions first, then reminders, then granted ones", function()
		const permissions = v.source({
			http = true,
			unsandboxed = true,
			studioDataStores = true,
			thirdPartyAssets = false,
			canVerifyThirdPartyAssets = true,
		})
		const blocker = mount(function()
			return PermissionBlocker {
				permissions = permissions,
				guideUrl = "https://example.com",
			}
		end)
		const function order(name: string): number
			return find(blocker, name).LayoutOrder
		end
		const function icon(name: string): string
			return find(find(blocker, name), "Icon").Image
		end
		j.expect(order("thirdPartyAssets")).toBeLessThan(order("Third-party sales"))
		j.expect(order("Third-party sales")).toBeLessThan(order("http"))
		j.expect(order("http")).toBeLessThan(order("unsandboxed"))
		j.expect(icon("thirdPartyAssets")).toBe(assets.icons["dismiss.svg"])
		j.expect(icon("http")).toBe(assets.icons["checkmark.svg"])

		const changed: any = table.clone(permissions() :: any)
		changed.thirdPartyAssets = true
		changed.http = false
		permissions(changed)
		j.expect(order("http")).toBeLessThan(order("Third-party sales"))
		j.expect(order("thirdPartyAssets")).toBeGreaterThan(order("Third-party sales"))
		j.expect(icon("thirdPartyAssets")).toBe(assets.icons["checkmark.svg"])
		j.expect(find(find(blocker, "Third-party sales"), "Dash")).toBeDefined()

		const unverified: any = table.clone(permissions() :: any)
		unverified.thirdPartyAssets = false
		unverified.canVerifyThirdPartyAssets = false
		permissions(unverified)
		j.expect(find(find(blocker, "thirdPartyAssets"), "Dash")).toBeDefined()
		j.expect(find(find(blocker, "thirdPartyAssets"), "Icon")).toBeNil()
		j.expect(order("http")).toBeLessThan(order("thirdPartyAssets"))
		j.expect(order("thirdPartyAssets")).toBeLessThan(order("Third-party sales"))
		j.expect(order("Third-party sales")).toBeLessThan(order("unsandboxed"))
	end)
end)
