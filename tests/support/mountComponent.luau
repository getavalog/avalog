const v: any = require("@packages/vide")

local destroyRoots: { () -> () } = {}

const mountComponent = {}

--[[
Creates a component in a Vide root that lives until `unmountAll`.
]]
function mountComponent.mount(create: () -> any): any
	const destroyRoot, instance = v.root(create)
	table.insert(destroyRoots, destroyRoot)
	return instance
end

function mountComponent.unmountAll()
	const roots = destroyRoots
	destroyRoots = {}
	for _, destroyRoot in roots do
		destroyRoot()
	end
end

return mountComponent
