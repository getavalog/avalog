--[[
Creates an instance of `className` with `properties` set. `Parent` is set last, so the instance is fully set up before
it enters the tree.
]]
const function instantiate(className: string, properties: { [string]: any }): Instance
	const instance = Instance.new(className)
	for property, value in properties do
		if property ~= "Parent" then
			(instance :: any)[property] = value
		end
	end
	if properties.Parent ~= nil then
		instance.Parent = properties.Parent
	end
	return instance
end

return instantiate
