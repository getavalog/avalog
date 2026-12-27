local RunService = game:GetService("RunService")

local constants = require("@src/constants")

const function isAnalyticsEnabled(): boolean
	return not RunService:IsStudio() or constants.cloud.isDevelopmentSession
end

return isAnalyticsEnabled
