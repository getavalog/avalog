const PromptOverlay = require("@src/components/PromptOverlay")
const story = require("@src/story")

return story {
	controls = {
		Title = "Confirm action?",
		Body = "Hello, we’re asking a little question here about the prompt.",
	},
	fill = true,
	render = function(controls)
		return PromptOverlay {
			prompt = {
				title = controls.Title,
				body = controls.Body,
				actions = {
					{
						text = "Confirm",
					},
					{
						text = "Cancel",
					},
				},
			},
			onClose = function()
				print("Prompt closed")
			end,
		}
	end,
}
