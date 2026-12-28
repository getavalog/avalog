const j = require("@devPackages/JestGlobals")
local createFakePlayers = require("../support/createFakePlayers")
local createFakeRunService = require("../support/createFakeRunService")
local mockButton = require("../support/mockButton")
local mockServices = require("../support/mockServices")
local mountComponent = require("../support/mountComponent")

mockServices({
	Players = createFakePlayers(),
	ReplicatedStorage = Instance.new("Folder"),
	RunService = createFakeRunService({ IsRunning = false }),
})
const press = mockButton()
const mount = mountComponent.mount

const v = require("@packages/vide") :: any
const ItemButton: any = require("@src/components/ItemButton")
const ItemPanel: any = require("@src/components/ItemPanel")
const ItemReel: any = require("@src/components/ItemReel")
const Thumbnail: any = require("@src/components/Thumbnail")

const function find(root: Instance, name: string): any
	return root:FindFirstChild(name, true)
end

const function createItem(id: number, overrides: { [string]: any }?): any
	const item: { [string]: any } = {
		id = id,
		name = `Item{id}`,
		creator = "Creator",
		price = 10,
	}
	for key, value in overrides or {} do
		item[key] = value
	end
	return item
end

const function createItems(count: number): { any }
	const items = {}
	for id = 1, count do
		table.insert(items, createItem(id))
	end
	return items
end

j.afterEach(function()
	mountComponent.unmountAll()
	return nil
end)

j.describe("Thumbnail", function()
	j.it("tints only cosmetics", function()
		const isCosmetic = v.source(false)
		const thumbnail = mount(function()
			return Thumbnail {
				image = "rbxassetid://1",
				size = 10,
				cosmetic = isCosmetic,
			}
		end)
		const tint = find(thumbnail, "CosmeticTint")
		j.expect(tint.BackgroundTransparency).toBe(1)
		isCosmetic(true)
		j.expect(tint.BackgroundTransparency).toBeLessThan(1)
		j.expect(find(thumbnail, "Image").Image).toBe("rbxassetid://1")
	end)
end)

j.describe("ItemButton", function()
	const function mountItem(item: any, props: { [string]: any }?): any
		const buttonProps: { [any]: any } = table.clone(props or {}) :: any
		buttonProps.item = item
		return mount(function()
			return ItemButton(buttonProps)
		end)
	end

	j.it("shows a price only for items on sale", function()
		j.expect(find(mountItem(createItem(1)), "Amount").Text).toBe("10")
		j.expect(find(mountItem(createItem(1, { price = 0 })), "Amount").Text).toBe("Free")
		const offsale = createItem(1)
		offsale.price = nil
		j.expect(find(mountItem(offsale), "Price")).toBeNil()
	end)

	j.it("colors its Robux icon like the price", function()
		const button = mountItem(createItem(1))
		j.expect(find(button, "Amount"):HasTag("text-gray-100")).toBe(true)
		j.expect(find(button, "RobuxIcon"):HasTag("fill-gray-100")).toBe(true)
	end)

	j.it("swaps its text for a Details button while equipped", function()
		const isEquipped = v.source(false)
		const onPress = j.jest.fn()
		const onDetails = j.jest.fn()
		const item = createItem(1)
		const button = mountItem(item, {
			equipped = isEquipped,
			onPress = onPress,
			onDetails = onDetails,
		})
		j.expect(find(button, "Details")).toBeNil()
		isEquipped(true)
		j.expect(find(button, "Names")).toBeNil()
		press(find(button, "Details"))
		j.expect(onDetails).toHaveBeenCalledWith(item)
		j.expect(onPress).never.toHaveBeenCalled()
		press(button)
		j.expect(onPress).toHaveBeenCalledWith(item)
		isEquipped(false)
		j.expect(find(button, "Names")).toBeDefined()
	end)

	j.it("updates only when its own equipped state changes", function()
		const wornIds = v.source({ [1] = true })
		const isEquipped = j.jest.fn(function()
			return wornIds()[1] == true
		end)
		const referenceCheck = j.jest.fn(function()
			return wornIds()[1] == true
		end)
		mountItem(createItem(1), {
			equipped = function()
				return isEquipped()
			end,
		})
		mount(function()
			v.derive(function()
				return referenceCheck()
			end)
			return nil
		end)
		isEquipped.mockClear()
		referenceCheck.mockClear()
		wornIds({
			[1] = true,
			[2] = true,
		})
		j.expect(#referenceCheck.mock.calls).toBeGreaterThan(0)
		j.expect(#isEquipped.mock.calls).toBe(#referenceCheck.mock.calls)
	end)

	j.it("gives cosmetics their own Details color", function()
		const button = mountItem(createItem(1, { cosmetic = true }), { equipped = true })
		j.expect(find(button, "Details"):HasTag("bg-violet-500")).toBe(true)
	end)

	j.it("keeps its thumbnail square at any width", function()
		const width = v.source(150)
		const button = mountItem(createItem(1), { width = width })
		j.expect(find(button, "Thumbnail").Size).toEqual(UDim2.fromOffset(150, 150))
		width(200)
		j.expect(find(button, "Thumbnail").Size).toEqual(UDim2.fromOffset(200, 200))
	end)
end)

j.describe("ItemPanel", function()
	local item: any
	local isEquipped: any
	local isLocked: any
	local onPurchase: any
	local onJoinGroup: any
	local onClose: any

	const function mountPanel(shownItem: any): any
		item = v.source(shownItem)
		isEquipped = v.source(true)
		isLocked = v.source(false)
		onPurchase = j.jest.fn()
		onJoinGroup = j.jest.fn()
		onClose = j.jest.fn()
		return mount(function()
			return ItemPanel {
				item = item,
				equipped = isEquipped,
				locked = isLocked,
				onPurchase = onPurchase,
				onJoinGroup = onJoinGroup,
				onClose = onClose,
			}
		end)
	end

	const function buttonText(panel: any): string
		return find(panel, "Purchase"):FindFirstChildWhichIsA("TextLabel", true).Text
	end

	j.it("buys an item on sale", function()
		const hat = createItem(1)
		const panel = mountPanel(hat)
		j.expect(buttonText(panel)).toBe("10")
		press(find(panel, "Purchase"))
		j.expect(onPurchase).toHaveBeenCalledWith(hat)
		j.expect(onJoinGroup).never.toHaveBeenCalled()
	end)

	j.it("can't buy an offsale item", function()
		const offsale = createItem(1)
		offsale.price = nil
		const panel = mountPanel(offsale)
		j.expect(buttonText(panel)).toBe("Offsale")
		press(find(panel, "Purchase"))
		j.expect(onPurchase).never.toHaveBeenCalled()
	end)

	j.it("offers the group for a locked catalog-less cosmetic", function()
		const cosmetic = createItem(0, {
			cosmetic = true,
			cosmeticId = "wings",
		})
		const panel = mountPanel(cosmetic)
		j.expect(buttonText(panel)).toBe("Unlocked")
		press(find(panel, "Purchase"))
		j.expect(onJoinGroup).never.toHaveBeenCalled()
		isLocked(true)
		j.expect(buttonText(panel)).toBe("Join group")
		press(find(panel, "Purchase"))
		j.expect(onJoinGroup).toHaveBeenCalledWith(cosmetic)
		j.expect(onPurchase).never.toHaveBeenCalled()
	end)

	j.it("shows a cosmetic note, a description or neither", function()
		const panel = mountPanel(createItem(1, { description = "A nice hat" }))
		j.expect(find(panel, "Description").Text).toBe("A nice hat")
		item(createItem(2, { description = "" }))
		j.expect(find(panel, "Description")).toBeNil()
		item(createItem(3, {
			cosmetic = true,
			description = "A nice hat",
		}))
		j.expect(find(panel, "Description")).toBeNil()
		j.expect(find(panel, "CosmeticNote")).toBeDefined()
		j.expect(find(panel, "Name").Text).toBe("Item3")
		j.expect(find(panel, "Name"):HasTag("text-gray-100")).toBe(true)
	end)

	j.it("closes when the item is taken off or Back is pressed", function()
		const panel = mountPanel(createItem(1))
		j.expect(onClose).never.toHaveBeenCalled()
		press(find(panel, "Back"))
		j.expect(onClose).toHaveBeenCalledTimes(1)
		onClose.mockClear()
		isEquipped(false)
		j.expect(onClose).toHaveBeenCalled()
	end)
end)

j.describe("ItemReel", function()
	j.it("highlights the selected item and reports presses by position", function()
		const items = v.source(createItems(3))
		const selected = v.source(nil)
		const onPress = j.jest.fn()
		const reel = mount(function()
			return ItemReel {
				items = items,
				selected = selected,
				onPress = onPress,
			}
		end)
		const function buttonAt(position: number): any
			for _, child in find(reel, "Items"):GetChildren() do
				if child:IsA("GuiButton") and child.LayoutOrder == position then
					return child
				end
			end
			return nil
		end
		selected(2)
		j.expect(find(buttonAt(2), "Thumbnail"):HasTag("bg-danger")).toBe(true)
		j.expect(find(buttonAt(1), "Thumbnail"):HasTag("bg-danger")).toBe(false)
		press(buttonAt(3))
		j.expect(onPress).toHaveBeenLastCalledWith(3)

		const remaining: { any } = table.clone(items() :: any)
		table.remove(remaining, 1)
		items(remaining)
		j.expect(buttonAt(3)).toBeNil()
		press(buttonAt(2))
		j.expect(onPress).toHaveBeenLastCalledWith(2)
	end)
end)
