const storybook = {
	name = "avalog",
	groupRoots = true, -- A folder per story root
	storyRoots = {
		script.Parent.components,
		script.Parent.guis,
	},
}

return storybook
