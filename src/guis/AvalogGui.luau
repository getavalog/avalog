local v = require("@packages/vide")
local Avalog = require("@src/components/Avalog")
local Gui = require("@src/components/Gui")
local PermissionBlocker = require("@src/components/PermissionBlocker")
local PromptOverlay = require("@src/components/PromptOverlay")
local avalogState = require("@src/state/avalogState")
local constants = require("@src/constants")
local permissions = require("@src/permissions")
local promptsState = require("@src/state/promptsState")
local topbarState = require("@src/state/topbarState")

export type Props = {
	[number]: any,
}

return function(props: Props)
	const function isBlocked()
		return permissions.isMissingAny(permissions.get())
	end

	const function shownPrompts(): { promptsState.QueuedPrompt }
		const prompt = promptsState.current()
		return if prompt then { prompt } else {}
	end

	const function overlayPosition()
		return UDim2.fromOffset(0, topbarState.inset().Y)
	end

	const function overlaySize()
		return UDim2.new(1, 0, 1, -topbarState.inset().Y)
	end

	return Gui({
		name = script.Name,
		displayOrder = 5,
		enabled = avalogState.open,
		screenInsets = Enum.ScreenInsets.None,

		Avalog {
			isOpen = avalogState.open,
		},

		v.show(isBlocked, function()
			return PermissionBlocker {
				permissions = permissions.get,
				guideUrl = constants.permissionsGuideUrl,
				{
					Position = overlayPosition,
					Size = overlaySize,
					ZIndex = 3,
				},
			}
		end),

		v.values(shownPrompts, function(prompt: promptsState.QueuedPrompt)
			return PromptOverlay {
				prompt = prompt,
				onClose = function()
					promptsState.pop(prompt.guid)
				end,
				{
					Position = overlayPosition,
					Size = overlaySize,
					ZIndex = 4,
				},
			}
		end),

		table.unpack(props),
	})
end
