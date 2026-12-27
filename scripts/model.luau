local fs = require("@lune/fs")
local process = require("@lune/process")
local task = require("@lune/task")

local licenses = require("./lib/licenses")
local sourcemap = require("./lib/sourcemap")

local DARKLUA_ARGS = { "process", "--config", ".darklua.json", "src/", "dist/src/" }

if process.os == "windows" then
	process.exec("taskkill", { "/F", "/IM", "rojo.exe" })
else
	process.exec("pkill", { "-f", "rojo" })
end

if fs.isDir("dist") then
	fs.removeDir("dist")
end
licenses.writeModules("dist/licenses")

-- darklua needs the sourcemap
sourcemap.generate()
process.exec("darklua", DARKLUA_ARGS, {
	env = process.env,
	stdio = "forward",
})

task.spawn(sourcemap.watch)

process.exec("zap", {}, {
	env = process.env,
	stdio = "forward",
})

task.spawn(function()
	local watchArgs = table.clone(DARKLUA_ARGS)
	table.insert(watchArgs, "--watch")
	process.exec("darklua", watchArgs, {
		env = process.env,
		stdio = "forward",
	})
end)

task.spawn(function()
	process.exec("rojo", { "serve", "model.project.json" }, {
		env = process.env,
		stdio = "forward",
	})
end)
