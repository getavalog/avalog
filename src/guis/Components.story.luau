const v = require("@packages/vide")

const Button = require("@src/components/Button")
const Checkbox = require("@src/components/Checkbox")
const CheckboxOption = require("@src/components/CheckboxOption")
const EmoteButton = require("@src/components/EmoteButton")
const IconButton = require("@src/components/IconButton")
const ItemButton = require("@src/components/ItemButton")
const ItemReelButton = require("@src/components/ItemReelButton")
const Prompt = require("@src/components/Prompt")
const Radio = require("@src/components/Radio")
const RadioOption = require("@src/components/RadioOption")
const SearchBar = require("@src/components/SearchBar")
const Slider = require("@src/components/Slider")
const TabButton = require("@src/components/TabButton")
const Toast = require("@src/components/Toast")
const assets = require("@src/assets")
const catalogState = require("@src/state/catalogState")
const story = require("@src/story")
const tag = require("@src/styling/tag")

type ColumnProps = {
	name: string,
	layoutOrder: number,
	children: { any },
}

--[[
Every component variant from the Figma Components page, laid out in columns for side-by-side comparison
]]
const function Column(props: ColumnProps)
	return v.create "Frame" {
		tag("flex flex-col gap-3"),
		Name = props.name,
		LayoutOrder = props.layoutOrder,

		props.children,
	}
end

return story {
	render = function()
		const items = catalogState.items()
		const item = items[1]
		const cosmetic = table.clone(item)
		cosmetic.cosmetic = true

		return v.create "Frame" {
			tag("flex flex-row gap-8"),
			Name = "Components",

			Column {
				name = "Button",
				layoutOrder = 1,
				children = {
					Button {
						content = { "Button" },
						variant = "secondary",
						size = "large",
						{
							LayoutOrder = 1,
						},
					},
					Button {
						content = { "Button" },
						variant = "secondary",
						{
							LayoutOrder = 2,
						},
					},
					Button {
						content = { "Button" },
						variant = "secondary",
						size = "small",
						{
							LayoutOrder = 3,
						},
					},
					Button {
						content = { "Button" },
						variant = "primary",
						size = "large",
						{
							LayoutOrder = 4,
						},
					},
					Button {
						content = { "Button" },
						variant = "primary",
						{
							LayoutOrder = 5,
						},
					},
					Button {
						content = { "Button" },
						variant = "primary",
						size = "small",
						{
							LayoutOrder = 6,
						},
					},
				},
			},

			Column {
				name = "IconButton",
				layoutOrder = 2,
				children = {
					IconButton {
						icon = assets.icons["undo.svg"],
						variant = "secondary",
						{
							LayoutOrder = 1,
						},
					},
					IconButton {
						icon = assets.icons["cart.svg"],
						variant = "primary",
						{
							LayoutOrder = 2,
						},
					},
					IconButton {
						icon = assets.icons["delete.svg"],
						variant = "danger",
						{
							LayoutOrder = 3,
						},
					},
					IconButton {
						icon = assets.icons["dismiss.svg"],
						variant = "ghost",
						{
							LayoutOrder = 4,
						},
					},
				},
			},

			Column {
				name = "Misc",
				layoutOrder = 3,
				children = {
					EmoteButton {
						icon = catalogState.thumbnail(item, 150),
						{
							LayoutOrder = 1,
						},
					},
					EmoteButton {
						icon = catalogState.thumbnail(item, 150),
						playing = true,
						{
							LayoutOrder = 2,
						},
					},
					ItemReelButton {
						item = item,
						{
							LayoutOrder = 3,
						},
					},
					ItemReelButton {
						item = item,
						active = true,
						{
							LayoutOrder = 4,
						},
					},
					TabButton {
						text = "Accessories",
						{
							LayoutOrder = 5,
						},
					},
					TabButton {
						text = "Accessories",
						active = true,
						{
							LayoutOrder = 6,
						},
					},
					v.create "Frame" {
						tag("w-64 flex flex-row items-center content-center"),
						Name = "SliderContainer",
						LayoutOrder = 7,

						Slider {
							progress = 0.6,
							variant = "primary",
						},
					},
					v.create "Frame" {
						tag("w-64 flex flex-row items-center content-center"),
						Name = "SecondarySliderContainer",
						LayoutOrder = 8,

						Slider {
							progress = 0.6,
							variant = "secondary",
						},
					},
				},
			},

			Column {
				name = "Items",
				layoutOrder = 4,
				children = {
					ItemButton {
						item = item,
						{
							LayoutOrder = 1,
						},
					},
					ItemButton {
						item = item,
						equipped = true,
						{
							LayoutOrder = 2,
						},
					},
					ItemButton {
						item = cosmetic,
						{
							LayoutOrder = 3,
						},
					},
					ItemButton {
						item = cosmetic,
						equipped = true,
						{
							LayoutOrder = 4,
						},
					},
				},
			},

			Column {
				name = "Overlays",
				layoutOrder = 5,
				children = {
					v.create "Frame" {
						tag("w-64 flex flex-row"),
						Name = "SearchBarContainer",
						LayoutOrder = 1,

						SearchBar {},
					},
					Toast {
						title = "You got toasted!",
						actions = {
							{
								text = "Okay",
							},
							{
								text = "What",
							},
						},
						{
							LayoutOrder = 2,
						},
					},
					Prompt {
						title = "Confirm action?",
						body = "Hello, we’re asking a little question here about the prompt.",
						actions = {
							{
								text = "Confirm",
							},
							{
								text = "Cancel",
							},
						},
						{
							LayoutOrder = 3,
						},
					},
				},
			},
			Column {
				name = "Options",
				layoutOrder = 6,
				children = {
					v.create "Frame" {
						tag("flex flex-row items-center gap-4"),
						Name = "Toggles",
						LayoutOrder = 1,

						Radio {
							selected = false,
							{
								LayoutOrder = 1,
							},
						},
						Radio {
							selected = true,
							{
								LayoutOrder = 2,
							},
						},
						Checkbox {
							checked = false,
							{
								LayoutOrder = 3,
							},
						},
						Checkbox {
							checked = true,
							{
								LayoutOrder = 4,
							},
						},
						Checkbox {
							checked = false,
							variant = "primary",
							{
								LayoutOrder = 5,
							},
						},
						Checkbox {
							checked = true,
							variant = "primary",
							{
								LayoutOrder = 6,
							},
						},
					},
					v.create "Frame" {
						tag("w-72 flex flex-col items-stretch justify-stretch"),
						Name = "OptionRows",
						LayoutOrder = 2,

						RadioOption {
							label = "Radio option",
							selected = false,
							{
								LayoutOrder = 1,
							},
						},
						RadioOption {
							label = "Radio option",
							selected = true,
							{
								LayoutOrder = 2,
							},
						},
						CheckboxOption {
							label = "Checkbox option",
							checked = false,
							{
								LayoutOrder = 3,
							},
						},
						CheckboxOption {
							label = "Checkbox option",
							checked = true,
							{
								LayoutOrder = 4,
							},
						},
					},
				},
			},
		}
	end,
}
