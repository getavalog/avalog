local fs = require("@lune/fs")
local process = require("@lune/process")
local task = require("@lune/task")

local licenses = require("./lib/licenses")
local sourcemap = require("./lib/sourcemap")

local DARKLUA_RUNS = {
	{ "process", "--config", ".darklua.json", "src/", "dist/src/" },
	{ "process", "--config", ".darklua.json", "tests/", "dist/tests/" },
}

if process.os == "windows" then
	process.exec("taskkill", { "/F", "/IM", "rojo.exe" })
else
	process.exec("pkill", { "-f", "rojo" })
end

if fs.isDir("dist") then
	fs.removeDir("dist")
end

-- rojo serve needs both dist folders to exist, and darklua creates none for an empty tests/
fs.writeDir("dist/tests")
licenses.writeModules("dist/licenses")

-- darklua needs the sourcemap
sourcemap.generate()
for _, args in DARKLUA_RUNS do
	process.exec("darklua", args, {
		env = process.env,
		stdio = "forward",
	})
end

task.spawn(sourcemap.watch)

process.exec("zap", {}, {
	env = process.env,
	stdio = "forward",
})

for _, args in DARKLUA_RUNS do
	task.spawn(function()
		local watchArgs = table.clone(args)
		table.insert(watchArgs, "--watch")
		process.exec("darklua", watchArgs, {
			env = process.env,
			stdio = "forward",
		})
	end)
end

task.spawn(function()
	process.exec("rojo", { "serve", "dev.project.json" }, {
		env = process.env,
		stdio = "forward",
	})
end)
