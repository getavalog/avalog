local Tilly = require("@src/vendor/tilly")
local vide = require("@packages/vide")
local tilly = require("@src/styling/tilly")

vide.defaults = false

-- Calling the typed method with non-literal tags makes the AutocompleteTags type function error
const addTags: any = tilly.addTags

--[[
Applies Tilly tags to an element. Reactive tags are swapped out whenever they change.
]]
const function tag<Tags>(tags: Tilly.TagsInput<typeof(tilly:getTokens()), Tags>)
	return vide.action(function(instance)
		if type(tags) ~= "function" then
			addTags(tilly, instance, tags)
			return
		end

		const computeTags: any = tags
		local removeTags: (() -> ())? = nil

		vide.effect(function()
			if removeTags ~= nil then
				removeTags()
			end
			removeTags = addTags(tilly, instance, computeTags())
		end)
	end)
end

return tag
