-- dev.project.json points at darklua's output in dist/, but luau-lsp and darklua
-- resolve requires through source paths. This writes sourcemap.project.json, a copy
-- of dev.project.json with dist/ paths mapped back to their sources, and generates
-- sourcemap.json from it. The generated license modules have no source, so they're left out.

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local DIST_PREFIX = "dist/"
local LICENSES_PATH = "dist/licenses"
local PROJECT = "dev.project.json"
local SOURCEMAP_PROJECT = "sourcemap.project.json"

local function rewritePaths(node: { [string]: any })
	for key, value in node do
		if key == "$path" and type(value) == "string" and string.sub(value, 1, #DIST_PREFIX) == DIST_PREFIX then
			node[key] = string.sub(value, #DIST_PREFIX + 1)
		elseif type(value) == "table" and value["$path"] == LICENSES_PATH then
			node[key] = nil
		elseif type(value) == "table" then
			rewritePaths(value)
		end
	end
end

local function writeProject()
	local project = serde.decode("json", fs.readFile(PROJECT))
	rewritePaths(project)
	fs.writeFile(SOURCEMAP_PROJECT, serde.encode("json", project, true))
end

local function args(watch: boolean): { string }
	local result = { "sourcemap", SOURCEMAP_PROJECT, "--output", "sourcemap.json" }
	if watch then
		table.insert(result, "--watch")
	end
	return result
end

return {
	-- Generates sourcemap.json once. Returns whether rojo succeeded.
	generate = function(): boolean
		writeProject()
		print(`\n> rojo {table.concat(args(false), " ")}`)
		return process.exec("rojo", args(false), {
			env = process.env,
			stdio = "forward",
		}).ok
	end,

	-- Regenerates sourcemap.json on every change. Blocks until rojo exits.
	watch = function()
		writeProject()
		process.exec("rojo", args(true), {
			env = process.env,
			stdio = "forward",
		})
	end,
}
