local constants = require("@src/constants")

type HomeSection = constants.HomeSection

--[[
Puts the sections named in `ordering` first, in that order, followed by the rest in their default order. Unknown and
repeated ids are ignored, so no section can be hidden or shown twice.
]]
const function orderHomeSections(sections: { HomeSection }, ordering: { string }?): { HomeSection }
	const sectionsById: { [string]: HomeSection } = {}
	for _, section in sections do
		sectionsById[section.id] = section
	end

	const ordered: { HomeSection } = {}
	const isPlaced: { [string]: boolean } = {}
	for _, sectionId in ordering or {} do
		const section = sectionsById[sectionId]
		if section ~= nil and not isPlaced[sectionId] then
			table.insert(ordered, section)
			isPlaced[sectionId] = true
		end
	end
	for _, section in sections do
		if not isPlaced[section.id] then
			table.insert(ordered, section)
		end
	end
	return ordered
end

return orderHomeSections
