-- Wally packages files at their repo paths, so this stages darklua's output as src/
-- in dist/wally/ and publishes from there. It then drafts a GitHub release with the
-- model attached. Pass --list to print the packaged files instead of publishing.

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local licenses = require("./lib/licenses")
local sourcemap = require("./lib/sourcemap")

local STAGING = "dist/wally"
local MODEL_FILE = "dist/Avalog.rbxm"
local STAGED_FILES = { "wally.toml", "wally.lock", "default.project.json" }

local function run(program: string, args: { string })
	local result = process.exec(program, args, {
		env = process.env,
		stdio = "forward",
	})
	if not result.ok then
		print(`\nFailed: {program} {table.concat(args, " ")}`)
		process.exit(result.code)
	end
end

local function read(program: string, args: { string }): string?
	local result = process.exec(program, args, {
		env = process.env,
	})
	return if result.ok then (string.gsub(result.stdout, "%s+$", "")) else nil
end

local function check(isReady: boolean, message: string)
	if not isReady then
		print(message)
		process.exit(1)
	end
end

local isListing = table.find(process.args, "--list") ~= nil
local version = serde.decode("toml", fs.readFile("wally.toml")).package.version
local commit = read("git", { "rev-parse", "HEAD" })

if not isListing then
	check(commit ~= nil, "Couldn't read the current git commit.")
	check(read("git", { "status", "--porcelain" }) == "", "Commit your changes before publishing.")
	check(
		(read("git", { "branch", "--remotes", "--contains", "HEAD" }) or "") ~= "",
		"Push the current commit before publishing."
	)
	check(read("gh", { "auth", "status" }) ~= nil, "Log in to GitHub with `gh auth login` before publishing.")
	check(read("gh", { "release", "view", version }) == nil, `GitHub release {version} already exists.`)
end

if fs.isDir(STAGING) then
	fs.removeDir(STAGING)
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

if isListing then
	run("wally", { "package", "--list", "--project-path", STAGING })
else
	run("rojo", { "build", "release.project.json", "--output", MODEL_FILE })
	run("wally", { "publish", "--project-path", STAGING })
	run("gh", {
		"release",
		"create",
		version,
		MODEL_FILE,
		"--draft",
		"--generate-notes",
		"--title",
		version,
		"--target",
		commit :: string,
	})
end
