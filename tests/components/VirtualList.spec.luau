const StarterGui = game:GetService("StarterGui")

const j = require("@devPackages/JestGlobals")
local flushDeferred = require("../support/flushDeferred")
local mountComponent = require("../support/mountComponent")

const v = require("@packages/vide") :: any
const tag: any = require("@src/styling/tag")
const tilly: any = require("@src/styling/tilly")
const Bevel: any = require("@src/components/Bevel")
const LoadingScroller: any = require("@src/components/LoadingScroller")
const VirtualList: any = require("@src/components/VirtualList")

const ITEM_HEIGHT = 50
const WINDOW_HEIGHT = 200

const function createItems(count: number, prefix: string?): { string }
	const items = {}
	for index = 1, count do
		table.insert(items, `{prefix or "Item"}{index}`)
	end
	return items
end

j.describe("components that measure their layout", function()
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

	j.describe("VirtualList", function()
		local items: any
		local onEndReached: any
		local list: any
		local renderedIndexes: { number }

		const function mountList(initialItems: { string })
			items = v.source(initialItems)
			onEndReached = j.jest.fn()
			renderedIndexes = {}
			list = mountComponent.mount(function()
				return VirtualList {
					items = items,
					itemHeight = ITEM_HEIGHT,
					overscanCount = 1,
					onEndReached = onEndReached,
					render = function(item: () -> string, index: number)
						table.insert(renderedIndexes, index)
						return v.create "TextLabel" {
							Name = "Label",
							Text = item,
						}
					end,
					{
						Size = UDim2.fromOffset(300, WINDOW_HEIGHT),
						Parent = screen,
					},
				}
			end)
			settle()
		end

		const function itemFrame(index: number): any
			return list.Content:FindFirstChild(`Item{index}`)
		end

		j.it("creates only the items in view plus the overscan", function()
			mountList(createItems(100))
			j.expect(itemFrame(1)).toBeDefined()
			j.expect(itemFrame(5)).toBeDefined()
			j.expect(itemFrame(10)).toBeNil()
			j.expect(list.Content.Size.Y.Offset).toBe(100 * ITEM_HEIGHT)
		end)

		j.it("moves its window when scrolled and keeps items still in view", function()
			mountList(createItems(100))
			const kept = itemFrame(5)
			list.CanvasPosition = Vector2.new(0, 3 * ITEM_HEIGHT)
			settle()
			j.expect(itemFrame(1)).toBeNil()
			j.expect(itemFrame(5)).toBe(kept)
			j.expect(itemFrame(8)).toBeDefined()
			j.expect(itemFrame(8).Position.Y.Offset).toBe(7 * ITEM_HEIGHT)
		end)

		j.it("updates items in place", function()
			mountList(createItems(100))
			const frame = itemFrame(2)
			items(createItems(100, "New"))
			settle()
			j.expect(itemFrame(2)).toBe(frame)
			j.expect(frame.Label.Text).toBe("New2")
		end)

		j.it("scrolls back when the list gets shorter", function()
			mountList(createItems(100))
			list.CanvasPosition = Vector2.new(0, 80 * ITEM_HEIGHT)
			settle()
			items(createItems(6))
			settle()
			j.expect(list.CanvasPosition.Y).toBeLessThanOrEqual(6 * ITEM_HEIGHT - WINDOW_HEIGHT)
			j.expect(itemFrame(6)).toBeDefined()
		end)

		j.it("reports the end once for each list", function()
			mountList(createItems(100))
			j.expect(onEndReached).never.toHaveBeenCalled()
			list.CanvasPosition = Vector2.new(0, 95 * ITEM_HEIGHT)
			settle()
			list.CanvasPosition = Vector2.new(0, 94 * ITEM_HEIGHT)
			settle()
			j.expect(onEndReached).toHaveBeenCalledTimes(1)
			items(createItems(101))
			settle()
			j.expect(onEndReached).toHaveBeenCalledTimes(2)
		end)

		j.it("asks for more straight away when the items don't fill it", function()
			mountList(createItems(2))
			j.expect(onEndReached).toHaveBeenCalledTimes(1)
		end)

		j.describe("with mixed heights", function()
			const heights = v.source({})

			const function mountMixedList(initialHeights: { number })
				heights(initialHeights)
				list = mountComponent.mount(function()
					return VirtualList {
						items = v.source(createItems(100)),
						itemHeight = function(_item: string, index: number)
							return heights()[(index - 1) % 2 + 1]
						end,
						gap = 10,
						overscanCount = 0,
						render = function(item: () -> string)
							return v.create "TextLabel" {
								Text = item,
							}
						end,
						{
							Size = UDim2.fromOffset(300, WINDOW_HEIGHT),
							Parent = screen,
						},
					}
				end)
				settle()
			end

			j.it("places items after each other and windows by their real heights", function()
				mountMixedList({ 20, 160 })
				j.expect(list.Content.Size.Y.Offset).toBe(50 * 200 - 10)
				j.expect(itemFrame(2).Position.Y.Offset).toBe(30)
				j.expect(itemFrame(2).Size.Y.Offset).toBe(160)
				list.CanvasPosition = Vector2.new(0, 10 * 200 + 40)
				settle()
				j.expect(itemFrame(21)).toBeNil()
				j.expect(itemFrame(22).Position.Y.Offset).toBe(10 * 200 + 30)
				j.expect(itemFrame(24)).toBeDefined()
				j.expect(itemFrame(25)).toBeNil()
			end)

			j.it("moves items in place when heights change", function()
				mountMixedList({ 20, 160 })
				const frame = itemFrame(2)
				heights({ 40, 60 })
				settle()
				j.expect(itemFrame(2)).toBe(frame)
				j.expect(frame.Position.Y.Offset).toBe(50)
				j.expect(frame.Size.Y.Offset).toBe(60)
				j.expect(list.Content.Size.Y.Offset).toBe(50 * 120 - 10)
			end)
		end)

		j.it("handles an empty list", function()
			mountList({})
			j.expect(list.Content.Size.Y.Offset).toBe(0)
			j.expect(renderedIndexes).toEqual({})
			items(createItems(1))
			settle()
			j.expect(itemFrame(1)).toBeDefined()
		end)
	end)

	j.it("loads more near the end of a LoadingScroller", function()
		const onLoadMore = j.jest.fn()
		const scroller = mountComponent.mount(function()
			return LoadingScroller {
				onLoadMore = onLoadMore,
				{
					tag("auto-none"),
					Size = UDim2.fromOffset(300, WINDOW_HEIGHT),
					Parent = screen,

					v.create "Frame" {
						Size = UDim2.fromOffset(300, 5000),
					},
				},
			}
		end)
		settle()
		onLoadMore.mockClear()
		scroller.CanvasPosition = Vector2.new(0, 100)
		settle()
		j.expect(onLoadMore).never.toHaveBeenCalled()
		scroller.CanvasPosition = Vector2.new(0, 4790)
		settle()
		j.expect(onLoadMore).toHaveBeenCalled()
	end)

	j.it("keeps a Bevel's lip the same thickness as its parent resizes", function()
		const frame = mountComponent.mount(function()
			return v.create "Frame" {
				Size = UDim2.fromOffset(100, 30),
				Parent = screen,

				Bevel {
					lip = 3,
					color = Color3.new(0.5, 0.5, 0.5),
				},
			}
		end)
		settle()
		const function lipStart(): number
			return frame.Bevel.Color.Keypoints[3].Time
		end
		j.expect(lipStart()).toBeCloseTo(0.9)
		frame.Size = UDim2.fromOffset(100, 60)
		settle()
		j.expect(lipStart()).toBeCloseTo(0.95)
	end)
end)
