local RunService = game:GetService("RunService")

const v = require("@packages/vide")

type CanBe<T> = T | () -> T

export type Props = {
	name: CanBe<string>?,
	parent: CanBe<Instance>?,
	enabled: CanBe<boolean>?,
	displayOrder: CanBe<number>?,
	screenInsets: CanBe<Enum.ScreenInsets>?,
	[number]: any?,
}

return function(props: Props): ScreenGui | Frame
	-- Conditionally renders to support both live sessions and storybooks

	if RunService:IsRunning() then
		return v.create "ScreenGui" {
			Name = props.name,
			Parent = props.parent,
			Enabled = props.enabled,
			DisplayOrder = props.displayOrder,
			ScreenInsets = props.screenInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			ResetOnSpawn = false,

			table.unpack(props),
		}
	else
		return v.create "Frame" {
			Name = props.name,
			Parent = props.parent,
			Visible = props.enabled,
			ZIndex = props.displayOrder,
			Size = UDim2.fromScale(1, 1),

			table.unpack(props),
		}
	end
end
