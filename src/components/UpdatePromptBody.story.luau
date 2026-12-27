const Prompt = require("@src/components/Prompt")
const UpdatePromptBody = require("@src/components/UpdatePromptBody")
const constants = require("@src/constants")
const story = require("@src/story")

return story {
	controls = {
		LatestVersion = "2.1.0",
		Features = "A sample feature, A second sample feature that is especially long, A sample bug fix",
	},
	render = function(controls)
		return Prompt {
			title = "Avalog is out of date",
			bodyOverride = function()
				return UpdatePromptBody {
					latestVersion = controls.LatestVersion,
					features = if controls.Features ~= "" then string.split(controls.Features :: string, ", ") else {},
					url = constants.devforumUrl,
				}
			end,
			actions = {
				{
					text = "Got it",
				},
			},
		}
	end,
}
