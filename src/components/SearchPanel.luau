local assets = require("@src/assets")
local constants = require("@src/constants")
local v = require("@packages/vide")
local tag = require("@src/styling/tag")
local CheckboxOption = require("./CheckboxOption")
local IconButton = require("./IconButton")
local RadioOption = require("./RadioOption")
local Section = require("./Section")

type CatalogFilter = constants.CatalogFilter

export type Props = {
	sort: () -> string,
	isFilterEnabled: (filter: CatalogFilter) -> boolean,
	onSort: ((sort: string) -> ())?,
	onFilter: ((filter: CatalogFilter, enabled: boolean) -> ())?,
	onClose: (() -> ())?,
	[number]: any?,
}

const function SearchPanel(props: Props)
	const sortOptions = {}
	for index, option in constants.catalog.sorts do
		table.insert(
			sortOptions,
			RadioOption {
				label = option.label,
				selected = function()
					return props.sort() == option.id
				end,
				onSelect = function()
					if props.onSort then
						props.onSort(option.id)
					end
				end,
				{
					Name = option.id,
					LayoutOrder = index,
				},
			}
		)
	end

	const filterOptions = {}
	for index, option in constants.catalog.filters do
		table.insert(
			filterOptions,
			CheckboxOption {
				label = option.label,
				checked = function()
					return props.isFilterEnabled(option.id)
				end,
				onChange = function(checked)
					if props.onFilter then
						props.onFilter(option.id, checked)
					end
				end,
				{
					Name = option.id,
					LayoutOrder = index,
				},
			}
		)
	end

	return v.create "Frame" {
		tag("flex-1 auto-none bg-background-light p-4 flex flex-col items-stretch justify-stretch gap-3"),
		Name = "SearchPanel",

		v.create "Frame" {
			tag("flex flex-row"),
			Name = "Header",
			LayoutOrder = 1,

			IconButton {
				icon = assets.icons["arrowLeft.svg"],
				variant = "ghost",
				padding = {
					x = 0,
					y = 0,
				},
				onPress = props.onClose,
				{
					Name = "Back",
				},
			},
		},

		(v.create :: any) "ScrollingFrame" {
			tag("flex-1 flex flex-col items-stretch justify-stretch gap-3"),
			Name = "Options",
			LayoutOrder = 2,
			BorderSizePixel = 0,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = 0,

			Section {
				title = "Sorts",
				size = "large",
				{
					Name = "Sorts",
					LayoutOrder = 1,

					v.create "Frame" {
						tag("flex flex-col items-stretch justify-stretch"),
						Name = "Options",

						sortOptions,
					},
				},
			},
			Section {
				title = "Filters",
				size = "large",
				{
					Name = "Filters",
					LayoutOrder = 2,

					v.create "Frame" {
						tag("flex flex-col items-stretch justify-stretch"),
						Name = "Options",

						filterOptions,
					},
				},
			},
		},

		table.unpack(props),
	}
end

return SearchPanel
