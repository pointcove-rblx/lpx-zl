local module = {

	-- Starting state when the server boots:
	defaultEnabled = true,
	defaultDim = 100,
	defaultRGB = Color3.fromRGB(255, 255, 255),

	-- Fade on toggle:
	-- false = instant boolean on/off (default, original LPX [ZL] behaviour).
	-- true  = smooth 0.5s sine fade between 0 and the last set brightness when
	--         turning the loop off or on.
	fadeOnToggle = false,

	-- Preset Colors:
	-- Add up to 12 colors to the color picker menu on the switch (2 rows of 6).
	-- Swatches are ordered alphabetically by name.
	presetColors = {
		["BrightWhite"] = Color3.fromRGB(255, 255, 255),
		["Blue"] = Color3.fromRGB(0, 38, 255),
		["ButterMilk"] = Color3.fromRGB(255, 250, 179),
		["Cyan"] = Color3.fromRGB(0, 179, 255),
		["Green"] = Color3.fromRGB(89, 255, 0),
		["Purple"] = Color3.fromRGB(192, 2, 255),
		["Red"] = Color3.fromRGB(255, 0, 4),
		["Yellow"] = Color3.fromRGB(255, 255, 0)
	}
}

return module
