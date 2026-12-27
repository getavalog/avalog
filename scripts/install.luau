local process = require("@lune/process")

local sourcemap = require("./lib/sourcemap")

local function run(program: string, args: { string })
	print(`\n> {program} {table.concat(args, " ")}`)
	if not process.exec(program, args, {
		env = process.env,
		stdio = "forward",
	}).ok then
		process.exit(1)
	end
end

run("rokit", { "install" })
run("wally", { "install" })

-- The dev project maps Packages into ReplicatedStorage, so this needs wally install first
if not sourcemap.generate() then
	process.exit(1)
end

run("wally-package-types", { "--sourcemap", "sourcemap.json", "Packages/" })
run("wally-package-types", { "--sourcemap", "sourcemap.json", "DevPackages/" })
