local v = require("@packages/vide")
local tag = require("@src/styling/tag")

type CanBe<T> = (() -> T) | T

export type Props = {
	selected: CanBe<boolean>,
	[number]: any?,
}

const function Radio(props: Props)
	return v.create "Frame" {
		tag("size-5 rounded-full border border-gray-100 flex flex-row items-center content-center justify-center"),
		Name = "Radio",

		v.show(function()
			return v.read(props.selected)
		end, function()
			return v.create "Frame" {
				tag("size-2.5 rounded-full bg-gray-100"),
				Name = "Fill",
			}
		end),

		table.unpack(props),
	}
end

return Radio
