local HeadlessButton = require("@src/vendor/horseman/Button")
local v = require("@packages/vide")
local promptsState = require("@src/state/promptsState")
local tag = require("@src/styling/tag")
local Prompt = require("./Prompt")

export type Props = {
	prompt: promptsState.Prompt,
	onClose: () -> (),
	[number]: any?,
}

const OVERLAY_TRANSPARENCY = 0.5

--[[
A prompt centered on a dimmed overlay that covers the menu. Pressing an action closes it, unless the action turns
`popOnPress` off. Scrolls when the prompt is taller than the screen. The root is a button to block the menu's buttons behind it (see `PermissionBlocker`).
]]
const function PromptOverlay(props: Props)
	const actions: { Prompt.Action } = {}
	for _, action in props.prompt.actions or {} do
		table.insert(actions, {
			text = action.text,
			variant = action.variant,
			onPress = function()
				if action.popOnPress ~= false then
					props.onClose()
				end
				if action.onPress then
					action.onPress()
				end
			end,
		})
	end

	return HeadlessButton {
		{
			tag("auto-none bg-black"),
			Name = "PromptOverlay",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = OVERLAY_TRANSPARENCY,
			InputSink = Enum.InputSink.All,
			Selectable = false,

			v.create "ScrollingFrame" {
				tag("auto-none"),
				Name = "Content",
				Size = UDim2.fromScale(1, 1),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.new(),
				ScrollBarThickness = 0,

				v.create "Frame" {
					tag("p-3 flex flex-col items-center justify-center content-center"),
					Name = "Center",
					Size = UDim2.fromScale(1, 1),
					AutomaticSize = Enum.AutomaticSize.Y,

					Prompt {
						title = props.prompt.title,
						body = props.prompt.body,
						bodyOverride = props.prompt.bodyOverride,
						actions = actions,
					},
				},
			},

			table.unpack(props),
		},
	}
end

return PromptOverlay
