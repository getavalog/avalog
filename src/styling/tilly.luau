local Tilly = require("@src/vendor/tilly")
local config = require("@src/config")
local defaultTheme = require("@src/brand/defaultTheme")
local mergeTokensets = require("@src/vendor/tilly/util/mergeTokensets")

const theme = (mergeTokensets :: any)({ defaultTheme, config.themeTokens }) :: typeof(defaultTheme)

return Tilly.new(theme)
