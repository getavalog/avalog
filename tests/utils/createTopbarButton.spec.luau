const j = require("@devPackages/JestGlobals")
local avalogModule = require("../support/avalogModule")

local icon: any
j.jest.mock((avalogModule :: any).Parent.topbarplus, function()
	return {
		new = function()
			return icon
		end,
	}
end)

const function createFakeIcon(): any
	const fakeIcon = {
		isSelected = false,
		image = nil :: string?,
		listeners = {} :: { [string]: (icon: any) -> () },
		destroy = j.jest.fn(),
	}

	function fakeIcon.setName(self: any)
		return self
	end

	function fakeIcon.setCaption(self: any)
		return self
	end

	function fakeIcon.setImage(self: any, image: string)
		self.image = image
		return self
	end

	function fakeIcon.setImageScale(self: any)
		return self
	end

	function fakeIcon.bindEvent(self: any, eventName: string, listener: (icon: any) -> ())
		self.listeners[eventName] = listener
		return self
	end

	function fakeIcon.select(self: any)
		if not self.isSelected then
			self.isSelected = true
			self.listeners.selected(self)
		end
	end

	function fakeIcon.deselect(self: any)
		if self.isSelected then
			self.isSelected = false
			self.listeners.deselected(self)
		end
	end

	return fakeIcon
end

j.describe("createTopbarButton", function()
	local avalogState: any
	local destroyButton: () -> ()

	j.beforeEach(function()
		j.jest.resetModules()
		icon = createFakeIcon()
		const v = require("@packages/vide")
		avalogState = require("@src/state/avalogState")
		const createTopbarButton = require("@src/utils/createTopbarButton")
		destroyButton = v.root(function()
			createTopbarButton()
		end)
		return nil
	end)

	j.afterEach(function()
		destroyButton()
		return nil
	end)

	j.it("shows the Avalog logo", function()
		const assets = require("@src/assets")
		j.expect(icon.image).toBe(assets.icons["avalog.svg"])
	end)

	j.it("opens and closes the menu", function()
		icon:select()
		j.expect(avalogState.open()).toBe(true)
		icon:deselect()
		j.expect(avalogState.open()).toBe(false)
	end)

	j.it("follows the menu when it's opened or closed elsewhere", function()
		avalogState.setOpen(true)
		j.expect(icon.isSelected).toBe(true)
		avalogState.setOpen(false)
		j.expect(icon.isSelected).toBe(false)
	end)

	j.it("doesn't stay selected when clicked while locked", function()
		avalogState.setLocked(true)
		icon:select()
		j.expect(icon.isSelected).toBe(false)
		j.expect(avalogState.open()).toBe(false)
		avalogState.setLocked(false)
		icon:select()
		j.expect(icon.isSelected).toBe(true)
		j.expect(avalogState.open()).toBe(true)
	end)

	j.it("is removed with its scope", function()
		j.expect(icon.destroy).never.toHaveBeenCalled()
		destroyButton()
		destroyButton = function() end
		j.expect(icon.destroy).toHaveBeenCalledTimes(1)
	end)
end)
