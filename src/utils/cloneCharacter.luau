--[[
Clones a character to preview it elsewhere, pivoted to the origin and without its scripts
]]
const function cloneCharacter(character: Model): Model
	const archivable = character.Archivable
	character.Archivable = true
	const clone = character:Clone()
	character.Archivable = archivable

	clone:PivotTo(CFrame.identity)
	return clone
end

return cloneCharacter
