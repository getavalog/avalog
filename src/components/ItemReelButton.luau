local HeadlessButton = require("@src/vendor/horseman/Button")
local v = require("@packages/vide")
local catalogState = require("@src/state/catalogState")
local Thumbnail = require("./Thumbnail")

const SIZE = 15.5 -- In spacing units (62 pixels)

type CanBe<T> = (() -> T) | T

export type Props = {
	item: catalogState.Item,
	active: CanBe<boolean>?, -- Highlighted for removal
	onPress: (() -> ())?,
	[number]: any?,
}

const function ItemReelButton(props: Props)
	return HeadlessButton {
		{
			Name = "ItemReelButton",
			BackgroundTransparency = 1,
		},

		onPress = props.onPress,

		Thumbnail {
			size = SIZE,
			image = catalogState.thumbnail(props.item, 150),
			cosmetic = props.item.cosmetic,
			color = function()
				return if v.read(props.active) then "danger" else "secondary"
			end,
		},

		table.unpack(props),
	}
end

return ItemReelButton
