-- Rojo can't sync Markdown as valid ModuleScripts, so this writes each license as a
-- .luau file holding its text in a comment.

local fs = require("@lune/fs")

local LICENSE_FILES = {
	"LICENSE.md",
	"MPL-LICENSE.md",
	"BRAND-AND-SERVICES-LICENSE.md",
}

return {
	files = LICENSE_FILES,

	writeModules = function(directory: string)
		if not fs.isDir(directory) then
			fs.writeDir(directory)
		end
		for _, file in LICENSE_FILES do
			local text = fs.readFile(file)
			assert(not string.find(text, "]==]", 1, true), `{file} contains the comment's closing bracket`)
			fs.writeFile(`{directory}/{file}.luau`, `--[==[\n{text}\n]==]\n\nreturn nil\n`)
		end
	end,
}
