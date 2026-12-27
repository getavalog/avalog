-- Wally packages files at their repo paths, so this stages darklua's output as src/
-- in dist/wally/ and publishes from there. Pass --list to print the packaged files
-- instead of publishing.

local fs = require("@lune/fs")
local process = require("@lune/process")

local licenses = require("./lib/licenses")
local sourcemap = require("./lib/sourcemap")

local STAGING = "dist/wally"
local STAGED_FILES = { "wally.toml", "wally.lock", "default.project.json" }

local function run(program: string, args: { string })
	local result = process.exec(program, args, {
		env = process.env,
		stdio = "forward",
	})
	if not result.ok then
		process.exit(result.code)
	end
end

if not sourcemap.generate() then
	process.exit(1)
end
run("zap", {})
run("darklua", { "process", "--config", ".darklua.json", "src/", `{STAGING}/src/` })

fs.copy("network", `{STAGING}/network`, true)
for _, file in STAGED_FILES do
	fs.copy(file, `{STAGING}/{file}`, true)
end
for _, file in licenses.files do
	fs.copy(file, `{STAGING}/{file}`, true)
end
licenses.writeModules(`{STAGING}/licenses`)

if table.find(process.args, "--list") then
	run("wally", { "package", "--list", "--project-path", STAGING })
else
	run("wally", { "publish", "--project-path", STAGING })
end
