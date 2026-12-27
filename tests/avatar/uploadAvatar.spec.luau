const j = require("@devPackages/JestGlobals")
local createAvatarData = require("../support/createAvatarData")
local mockNet = require("../support/mockNet")
local spyOnWarn = require("../support/spyOnWarn")

const net = mockNet()

local uploadAvatar = require("@src/avatar/uploadAvatar")

j.describe("uploadAvatar", function()
	local warnMock: any
	j.beforeEach(function()
		warnMock = spyOnWarn()
		net.updateAvatar.fire.mockReset()
		return nil
	end)

	j.it("sends enums as values and keeps everything else", function()
		uploadAvatar(createAvatarData({
			accessories = {
				{
					AssetId = 1,
					AccessoryType = Enum.AccessoryType.Jacket,
					IsLayered = true,
					Order = 2,
					Puffiness = 0.5,
					Position = Vector3.new(0.125, 0, -0.125),
					Rotation = Vector3.new(10, 20, -30),
					Scale = Vector3.new(1, 0.875, 1.125),
				},
			},
			makeup = {
				{
					AssetId = 2,
					MakeupType = Enum.MakeupType.Eye,
					Order = 1,
				},
			},
			background = 7,
			headShape = "Blockhead",
			staticFacialAnimation = true,
		}))
		const sent = net.updateAvatar.fire.mock.calls[1][1]
		j.expect(sent.accessories).toEqual({
			{
				AssetId = 1,
				AccessoryType = Enum.AccessoryType.Jacket.Value,
				IsLayered = true,
				Order = 2,
				Puffiness = 0.5,
				Position = Vector3.new(0.125, 0, -0.125),
				Rotation = Vector3.new(10, 20, -30),
				Scale = Vector3.new(1, 0.875, 1.125),
			},
		})
		j.expect(sent.makeup[1].MakeupType).toBe(Enum.MakeupType.Eye.Value)
		j.expect(sent.background).toBe(7)
		j.expect(sent.headShape).toBe("Blockhead")
		j.expect(sent.staticFacialAnimation).toBe(true)
	end)

	j.it("always sends a cosmetics list", function()
		const data = createAvatarData()
		data.cosmetics = nil
		uploadAvatar(data)
		j.expect(net.updateAvatar.fire.mock.calls[1][1].cosmetics).toEqual({})
	end)

	j.it("warns instead of sending an avatar that can't be fixed", function()
		const data = createAvatarData()
		data.scale.height = 0 / 0
		uploadAvatar(data)
		j.expect(net.updateAvatar.fire).never.toHaveBeenCalled()
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)
end)
