const PermissionBlocker = require("@src/components/PermissionBlocker")
const constants = require("@src/constants")
const story = require("@src/story")

return story {
	controls = {
		ThirdPartyAssets = false,
		CanVerifyThirdPartyAssets = true,
		Http = false,
		StudioDataStores = true,
		Unsandboxed = false,
	},
	fill = true,
	render = function(controls)
		return PermissionBlocker {
			permissions = {
				thirdPartyAssets = controls.ThirdPartyAssets,
				canVerifyThirdPartyAssets = controls.CanVerifyThirdPartyAssets,
				http = controls.Http,
				studioDataStores = controls.StudioDataStores,
				unsandboxed = controls.Unsandboxed,
			},
			guideUrl = constants.permissionsGuideUrl,
		}
	end,
}
