const Prompt = require("@src/components/Prompt")
const story = require("@src/story")

return story {
	controls = {
		Title = "Confirm action?",
		Body = "Hello, we’re asking a little question here about the prompt.",
		FirstAction = "Confirm",
		SecondAction = "Cancel",
	},
	render = function(controls)
		const actions: { Prompt.Action } = {}
		for _, text in { controls.FirstAction, controls.SecondAction } do
			if text ~= "" then
				table.insert(actions, {
					text = text,
					onPress = function()
						print("Prompt action pressed:", text)
					end,
				})
			end
		end

		return Prompt {
			title = controls.Title,
			body = controls.Body,
			actions = actions,
		}
	end,
}
