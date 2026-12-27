local v = require("@packages/vide")
local avatarState = require("@src/state/avatarState")
local tag = require("@src/styling/tag")
local Section = require("./Section")
local Slider = require("./Slider")

export type Props = {
	[number]: any?,
}

const BODY_SLIDERS = {
	{
		id = "bodyType",
		title = "Body type",
	},
	{
		id = "proportion",
		title = "Proportion",
	},
	{
		id = "height",
		title = "Height",
	},
	{
		id = "width",
		title = "Width",
	},
	{
		id = "depth",
		title = "Depth",
	},
	{
		id = "head",
		title = "Head",
	},
}

const SKIN_SLIDERS = {
	{
		id = "hue",
		title = "Hue",
	},
	{
		id = "saturation",
		title = "Saturation",
	},
	{
		id = "brightness",
		title = "Brightness",
	},
}

type SliderGroupProps = {
	title: string,
	sliders: { { id: string, title: string } },
	layoutOrder: number,
}

const function SliderGroup(props: SliderGroupProps)
	const sections = {}
	for index, slider in props.sliders do
		const control = avatarState.controls[slider.id]
		table.insert(
			sections,
			Section {
				title = slider.title,
				Slider {
					progress = control.get,
					onChange = control.set,
				},
				{
					Name = slider.id,
					LayoutOrder = index,
				},
			}
		)
	end

	return Section {
		title = props.title,
		size = "large",
		tag("flex-1"),
		{
			Name = props.title,
			LayoutOrder = props.layoutOrder,
		},

		sections,
	}
end

const function CustomizePage(props: Props)
	return v.create "Frame" {
		tag("flex flex-row items-start gap-8"),
		Name = "CustomizePage",
		Selectable = false,

		SliderGroup {
			title = "Body scale",
			sliders = BODY_SLIDERS,
			layoutOrder = 1,
		},
		SliderGroup {
			title = "Skin color",
			sliders = SKIN_SLIDERS,
			layoutOrder = 2,
		},

		table.unpack(props),
	}
end

return CustomizePage
