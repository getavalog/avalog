local v = require("@packages/vide")
local avalogState = require("./avalogState")
local catalogState = require("./catalogState")

type Item = catalogState.Item

const inspectState = {
	item = v.source(nil :: Item?) :: v.Source<Item?>,
}

function inspectState.inspect(item: Item)
	inspectState.item(item)
end

function inspectState.close()
	inspectState.item(nil)
end

const destroyRoot = v.root(function()
	v.effect(function()
		(avalogState.subcategory :: () -> string?)()
		avalogState.category()
		avalogState.query()
		avalogState.open()
		inspectState.close()
	end)
end)

function inspectState.destroy(_self: typeof(inspectState))
	destroyRoot()
end

return inspectState
