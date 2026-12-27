const function getModules()
	local modules = {}

	for _, child in script:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(modules, child)
		end
	end

	return modules
end
const function getStates(modules: { ModuleScript })
	const features = {}
	for _, module in modules do
		task.spawn(function()
			features[module.Name] = require(module) :: any
		end)
	end
	return features
end

const state = {
	containers = {},
}

function state.start(self: typeof(state))
	self.containers = getStates(getModules())
end

function state.destroy(self: typeof(state))
	for _, container in self.containers :: { any } do
		if container.destroy ~= nil then
			container:destroy()
		end
	end
end

return state
