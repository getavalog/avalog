local v = require("@packages/vide")
local tag = require("@src/styling/tag")

export type Props = {
	onLoadMore: (() -> ())?,
	[number]: any?,
}

const function LoadingScroller(props: Props)
	const onLoadMore = props.onLoadMore

	return (v.create :: any) "ScrollingFrame" {
		tag("flex flex-col items-stretch justify-stretch"),
		Name = "LoadingScroller",
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 0,
		(v.action :: any)(function(scroller: ScrollingFrame)
			const function loadMoreIfNearEnd()
				const windowHeight = scroller.AbsoluteWindowSize.Y
				const distanceToEnd = scroller.AbsoluteCanvasSize.Y - (scroller.CanvasPosition.Y + windowHeight)
				if onLoadMore ~= nil and distanceToEnd < windowHeight then
					onLoadMore()
				end
			end

			const connections = {
				scroller:GetPropertyChangedSignal("CanvasPosition"):Connect(loadMoreIfNearEnd),
				scroller:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(loadMoreIfNearEnd),
				scroller:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(loadMoreIfNearEnd),
			}
			v.cleanup(function()
				for _, connection in connections do
					connection:Disconnect()
				end
			end)
		end),

		table.unpack(props),
	}
end

return LoadingScroller
