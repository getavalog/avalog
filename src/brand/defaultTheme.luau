--[[
Copyright (c) 2026 Ava Lynch
Covered by the Avalog Brand and Services License (BRAND-AND-SERVICES-LICENSE.md), not the MPL.
]]

const TEXT_SCALE = 1.2 -- roblox renders fonts smaller than figma :<
const defaultTheme = {
	["color-primary"] = Color3.fromHex("3D6BF5"),
	["color-primary-dark"] = Color3.fromHex("2050DF"),

	["color-secondary-light"] = Color3.fromHex("303440"),
	["color-secondary"] = Color3.fromHex("272A34"),
	["color-secondary-dark"] = Color3.fromHex("21232B"),

	["color-danger"] = Color3.fromHex("EF4444"),
	["color-danger-dark"] = Color3.fromHex("DC2626"),

	["color-cosmetic"] = Color3.fromHex("D932FE"),

	["color-background"] = Color3.fromHex("131419"),
	["color-background-light"] = Color3.fromHex("191A20"),

	["font-sans"] = "rbxassetid://12187372629",

	["font-weight-thin"] = Enum.FontWeight.ExtraLight,
	["font-weight-extralight"] = Enum.FontWeight.Light,
	["font-weight-light"] = Enum.FontWeight.Regular,
	["font-weight-normal"] = Enum.FontWeight.Medium,
	["font-weight-medium"] = Enum.FontWeight.SemiBold,
	["font-weight-semibold"] = Enum.FontWeight.Bold,
	["font-weight-bold"] = Enum.FontWeight.ExtraBold,
	["font-weight-extrabold"] = Enum.FontWeight.Heavy,
	["font-weight-black"] = Enum.FontWeight.Heavy,

	["text-xs"] = 12 * TEXT_SCALE,
	["text-sm"] = 14 * TEXT_SCALE,
	["text-base"] = 16 * TEXT_SCALE,
	["text-lg"] = 18 * TEXT_SCALE,
	["text-xl"] = 20 * TEXT_SCALE,
	["text-2xl"] = 24 * TEXT_SCALE,
	["text-3xl"] = 30 * TEXT_SCALE,
	["text-4xl"] = 36 * TEXT_SCALE,
	["text-5xl"] = 48 * TEXT_SCALE,
	["text-6xl"] = 60 * TEXT_SCALE,
	["text-7xl"] = 72 * TEXT_SCALE,
	["text-8xl"] = 96 * TEXT_SCALE,
	["text-9xl"] = 128 * TEXT_SCALE,
}

return defaultTheme
