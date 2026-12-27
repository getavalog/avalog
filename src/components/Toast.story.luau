const Toast = require("@src/components/Toast")
const story = require("@src/story")

return story {
	controls = {
		Title = "You got toasted!",
		FirstAction = "Okay",
		SecondAction = "What",
	},
	render = function(controls)
		const actions: { Toast.Action } = {}
		for _, text in { controls.FirstAction, controls.SecondAction } do
			if text ~= "" then
				table.insert(actions, {
					text = text,
					onPress = function()
						print("Toast action pressed:", text)
					end,
				})
			end
		end

		return Toast {
			title = controls.Title,
			actions = actions,
		}
	end,
}
