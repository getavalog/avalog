local v = require("@packages/vide")
local tag = require("@src/styling/tag")

const DEFAULT_OVERSCAN_COUNT = 2
const DEFAULT_END_REACHED_THRESHOLD = 1

type CanBe<T> = (() -> T) | T

export type Props<T> = {
	items: () -> { T },
	itemHeight: number | (item: T, index: number) -> number,
	render: (item: () -> T, index: number) -> any,
	gap: CanBe<number>?,
	overscanCount: number?,
	endReachedThreshold: number?,
	onEndReached: (() -> ())?,
	onWidthChanged: ((width: number) -> ())?,
	[number]: any?,
}

type Placements = {
	tops: { number },
	heights: { number },
	contentHeight: number,
}

--[[
Binary searches the ascending `tops`. Returns 0 if they're all past `position`.
]]
const function findLastIndexStartingBy(tops: { number }, position: number): number
	local low = 0
	local high = #tops
	while low < high do
		const middle = math.ceil((low + high) / 2)
		if tops[middle] <= position then
			low = middle
		else
			high = middle - 1
		end
	end
	return low
end

--[[
A vertical scrolling list that only creates the items in view, plus `overscanCount` either side. Items can differ in
height, but `itemHeight` has to give each height up front.

Each item's instance is kept while its index stays in view, and `render` gets the item as a source, so it updates when
`items` changes rather than being recreated. Children go after the items, or before them with a negative
`LayoutOrder`. The list doesn't grow to fit its items, so give it a size, such as `flex-1` in a flex parent.

`onEndReached` fires once the end is less than `endReachedThreshold` window heights away, and again only after
`items` changes, so it can load the next page directly.
]]
const function VirtualList<T>(props: Props<T>)
	const overscanCount = props.overscanCount or DEFAULT_OVERSCAN_COUNT
	const endReachedThreshold = props.endReachedThreshold or DEFAULT_END_REACHED_THRESHOLD
	const onEndReached = props.onEndReached
	const onWidthChanged = props.onWidthChanged

	const items = v.derive(function()
		return props.items()
	end)
	const viewTop = v.source(0)
	const viewHeight = v.source(0)

	const function gap(): number
		const value = props.gap
		return if type(value) == "function" then value() else value or 0
	end

	const placements = v.derive(function(): Placements
		const itemHeight = props.itemHeight
		const itemGap = gap()
		const tops = {}
		const heights = {}
		local nextTop = 0
		for index, item in items() do
			const height = if type(itemHeight) == "function" then itemHeight(item, index) else itemHeight
			tops[index] = nextTop
			heights[index] = height
			nextTop += height + itemGap
		end
		return {
			tops = tops,
			heights = heights,
			contentHeight = math.max(nextTop - itemGap, 0),
		}
	end)

	const function visibleIndexes(): { number }
		const current = placements()
		if current.contentHeight == 0 then
			return {}
		end

		const viewBottom = viewTop() + viewHeight()
		const first = math.max(findLastIndexStartingBy(current.tops, viewTop()) - overscanCount, 1)
		const last = math.min(findLastIndexStartingBy(current.tops, viewBottom) + overscanCount, #current.tops)
		const indexes = {}
		for index = first, last do
			table.insert(indexes, index)
		end
		return indexes
	end

	const content = v.create "Frame" {
		tag("auto-none"),
		Name = "Content",
		LayoutOrder = 0,
		Size = function()
			return UDim2.new(1, 0, 0, placements().contentHeight)
		end,
		Selectable = false,

		v.values(visibleIndexes, function(index: number)
			local lastItem: T
			const item = v.derive(function()
				const current = items()[index]
				if current ~= nil then
					lastItem = current
				end
				return lastItem
			end)

			return v.create "Frame" {
				tag("auto-none"),
				Name = `Item{index}`,
				Size = function()
					return UDim2.new(1, 0, 0, placements().heights[index] or 0)
				end,
				Position = function()
					return UDim2.fromOffset(0, placements().tops[index] or 0)
				end,

				props.render(item, index),
			}
		end),
	}

	local scroller: ScrollingFrame? = nil
	local endReachedItems: { T }? = nil

	const function updateView()
		const instance = scroller
		if instance == nil then
			return
		end
		const maxScroll = math.max(instance.AbsoluteCanvasSize.Y - instance.AbsoluteWindowSize.Y, 0)
		if instance.CanvasPosition.Y > maxScroll then
			instance.CanvasPosition = Vector2.new(instance.CanvasPosition.X, maxScroll)
		end
		viewTop(instance.AbsolutePosition.Y - content.AbsolutePosition.Y)
		viewHeight(instance.AbsoluteWindowSize.Y)
	end

	const function reachEndIfNear()
		const instance = scroller
		if onEndReached == nil or instance == nil then
			return
		end
		const windowHeight = instance.AbsoluteWindowSize.Y
		const distanceToEnd = instance.AbsoluteCanvasSize.Y - (instance.CanvasPosition.Y + windowHeight)
		const currentItems = v.untrack(items)
		if distanceToEnd < windowHeight * endReachedThreshold and endReachedItems ~= currentItems then
			endReachedItems = currentItems
			v.untrack(onEndReached)
		end
	end

	const function update()
		updateView()
		reachEndIfNear()
	end

	v.effect(function()
		items()
		task.defer(update)
	end)

	return (v.create :: any) "ScrollingFrame" {
		tag("auto-none flex flex-col items-stretch justify-stretch"),
		Name = "VirtualList",
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 0,

		(v.action :: any)(function(instance: ScrollingFrame)
			scroller = instance

			const function updateWidth()
				if onWidthChanged ~= nil then
					onWidthChanged(content.AbsoluteSize.X)
				end
			end
			updateWidth()
			task.defer(updateWidth)

			const connections = {
				instance:GetPropertyChangedSignal("CanvasPosition"):Connect(update),
				instance:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(update),
				instance:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(update),
				instance:GetPropertyChangedSignal("AbsoluteSize"):Connect(update),
				instance:GetPropertyChangedSignal("AbsolutePosition"):Connect(update),
				content:GetPropertyChangedSignal("AbsolutePosition"):Connect(updateView),
				content:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateWidth),
			}
			v.cleanup(function()
				scroller = nil
				for _, connection in connections do
					connection:Disconnect()
				end
			end)
		end),

		content,

		table.unpack(props),
	}
end

return VirtualList
