local process = require("@lune/process")

process.exec("rodeo", { "run", "--place", "94182880077838", "--detach" }, {
	env = process.env,
	stdio = "forward",
})
