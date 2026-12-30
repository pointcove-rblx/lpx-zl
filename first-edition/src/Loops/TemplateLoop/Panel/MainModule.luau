return function(script_)
	local Loop = script_.Parent.Parent.Parent
	local MainRemote = Loop.Parent.Parent:WaitForChild("Main")
	local Remote = Loop:WaitForChild("Loop")
	local settings_prl = require(Loop:WaitForChild("Settings", 9e9))
	local LoopData = {
		Enabled = (type(settings_prl.defaultEnabled) == "boolean") and settings_prl.defaultEnabled or true,
		RGB = (typeof(settings_prl.defaultRGB) == "Color3") and settings_prl.defaultRGB or Color3.fromRGB(255, 255, 255),
		Dim = (type(settings_prl.defaultDim) == "number") and math.clamp(settings_prl.defaultDim, 0, 100) or 100,
	}

	local LocalDispGUI = script_.Parent.Screen.SurfaceGui
	local LightSwitchGUI = LocalDispGUI.LightSwitchGUI
	local ConfigWindow = LightSwitchGUI.ConfigWindow
	local ToggleBtn = LightSwitchGUI.Toggle

	local digits = {}
	local function NumToLetter(Num)
		return string.char(65 + (Num - 1) % 26) -- 1 is "A", wraps after "Z"
	end
	local function GetIndex(Table, item)
		for index, v in pairs(Table) do
			if v == item then
				return index
			end
		end
	end
	digits[1] = "LPX "
	-- GameId and PlaceId are 0 in a place that has never been published
	digits[2] = NumToLetter(tonumber(tostring(game.GameId):sub(1, 2)) or 0)
	digits[3] = tonumber(tostring(game.PlaceId):sub(3, 4)) or 0
	digits[4] = NumToLetter(tonumber(tostring(game.PlaceId):sub(5, 6)) or 0)
	digits[5] = "-"
	local loopIndex = GetIndex(Loop.Parent:GetChildren(), Loop)
	digits[6] = tostring(loopIndex) .. #Loop.Lights:GetChildren()
	digits[7] = ":"
	digits[8] = tostring(GetIndex(script_.Parent.Parent:GetChildren(), script_.Parent))
	LightSwitchGUI.PanelID.Text = table.concat(digits, "")
	LightSwitchGUI.Toggle.Loop.Text = Loop.Name

	--FUNCTIONS--

	local function setContrast(Color)
		local brightness = math.round(((Color.R * 255 * 299) +
			(Color.G * 255 * 587) +
			(Color.B * 255 * 114)) / 1000)
		return (brightness > 125) and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(255, 255, 255)
	end

	local function shiftDarker(col)
		return Color3.new(
			math.max(0, col.R - 0.4),
			math.max(0, col.G - 0.4),
			math.max(0, col.B - 0.4)
		)
	end

	local adjustment = {}

	adjustment.adjustContrast = function(col)
		local newcol = col or LoopData.RGB
		local contrast = setContrast(newcol)
		LightSwitchGUI.Toggle.Status.TextColor3 = contrast
		LightSwitchGUI.Toggle.Loop.TextColor3 = contrast
		LightSwitchGUI.Toggle.Bar.BackgroundColor3 = contrast
		LightSwitchGUI.Toggle.HandleOff.BackgroundColor3 = contrast
		LightSwitchGUI.Toggle.HandleOn.BackgroundColor3 = contrast
	end

	adjustment.adjustColor = function()
		local newcol = LoopData.RGB
		LightSwitchGUI.OnGradient.Color = ColorSequence.new(newcol, shiftDarker(newcol))
	end

	adjustment.adjustDim = function()
		ConfigWindow.DimSet.DimVal.Text = LoopData.Dim .. "%"
		local col1 = LightSwitchGUI.OnGradient.Color.Keypoints[1].Value
		local h1, s1 = col1:ToHSV()
		col1 = Color3.fromHSV(h1, s1, math.min(1, LoopData.Dim / 50))
		LightSwitchGUI.OnGradient.Color = ColorSequence.new(col1, shiftDarker(col1))
		adjustment.adjustContrast(col1)
	end

	local function GUILightOff()
		ToggleBtn.Status.Text = "Off"
		ToggleBtn.HandleOff.Visible = true
		ToggleBtn.Status.TextColor3 = Color3.fromRGB(255, 255, 255)
		ToggleBtn.Loop.TextColor3 = Color3.fromRGB(255, 255, 255)
		ToggleBtn.HandleOff.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		ToggleBtn.HandleOn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		ToggleBtn.Bar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)

		ToggleBtn.HandleOn.Visible = false
		LightSwitchGUI.OffGradient.Enabled = true
		LightSwitchGUI.OnGradient.Enabled = false
		ConfigWindow.OffMsg.Visible = true
		ConfigWindow.ColorSet.Visible = false
		ConfigWindow.DimSet.Visible = false
	end

	local function GUILightOn()
		ToggleBtn.Status.Text = "On"
		ToggleBtn.HandleOff.Visible = false
		ToggleBtn.HandleOn.Visible = true
		LightSwitchGUI.OffGradient.Enabled = false
		LightSwitchGUI.OnGradient.Enabled = true
		ConfigWindow.OffMsg.Visible = false
		ConfigWindow.ColorSet.Visible = true
		ConfigWindow.DimSet.Visible = true
	end

	adjustment.adjustToggle = function()
		if LoopData.Enabled == true then GUILightOn() end
		if LoopData.Enabled == false then GUILightOff() end
	end

	adjustment.reAdjust = function()
		adjustment.adjustToggle()
		adjustment.adjustColor()
		adjustment.adjustDim()
		if LoopData.Enabled == false then GUILightOff() end
	end

	adjustment.updateRemote = function()
		local data = {
			header = "SetLoopData",
			loop = loopIndex,
			body = {
				Enabled = LoopData.Enabled,
				RGB = LoopData.RGB,
				Dim = LoopData.Dim,
			},
		}
		MainRemote:Fire(data)
	end

	Remote.Event:Connect(function(data)
		if typeof(data) == "table" and data.header == "SetLoopData" and typeof(data.body) == "table" then
			for key in LoopData do
				if data.body[key] ~= nil then LoopData[key] = data.body[key] end
			end
			adjustment.reAdjust()
		end
	end)

	--INITIALIZATION--

	LocalDispGUI.InitializingScreen.Visible = true
	LocalDispGUI.LightSwitchGUI.Visible = false
	task.wait(5)
	LocalDispGUI.InitializingScreen.Status.Text = "Loading File: " .. script.Name .. ".lua"
	task.wait(2)
	LocalDispGUI.InitializingScreen.Status.Text = script.Name .. ".lua has loaded"
	task.wait(1)
	LocalDispGUI.InitializingScreen.Status.Text = "Allowing script to run"
	task.wait(0.5)
	LocalDispGUI.InitializingScreen.Status.Text = "Initializing LPX [ZL]"
	ConfigWindow.DimSet.DimVal.Text = LoopData.Dim .. "%"
	task.wait(2)
	LocalDispGUI.InitializingScreen.Status.Text = "LPX [ZL] loaded, bootloader will close in 3 seconds"
	task.wait(1)
	LocalDispGUI.InitializingScreen.Status.Text = "LPX [ZL] loaded, bootloader will close in 2 seconds"
	task.wait(1)
	LocalDispGUI.InitializingScreen.Status.Text = "LPX [ZL] loaded, bootloader will close in 1 second"
	task.wait(1)
	LocalDispGUI.InitializingScreen.Status.Text = "Closing bootloader"
	task.wait(0.3)
	LocalDispGUI.InitializingScreen.Visible = false
	LocalDispGUI.LightSwitchGUI.Visible = true

	--CONTROLS--

	ToggleBtn.MouseButton1Click:Connect(function()
		LoopData.Enabled = not LoopData.Enabled
		adjustment.updateRemote()
	end)

	local function bindDimButton(btn, delta)
		local holdToken = 0
		local handledByDown = false

		local function step()
			local nextDim = math.clamp(LoopData.Dim + delta, 0, 100)
			if nextDim ~= LoopData.Dim then
				LoopData.Dim = nextDim
				adjustment.updateRemote()
				return true
			end
			return false
		end

		local function stopHold()
			holdToken += 1
		end

		btn.MouseButton1Down:Connect(function()
			handledByDown = true
			holdToken += 1
			local myToken = holdToken
			if not step() then return end
			task.spawn(function()
				task.wait(0.35)
				while holdToken == myToken do
					if not step() then break end
					task.wait(0.12)
				end
			end)
		end)

		btn.MouseButton1Up:Connect(stopHold)
		btn.MouseLeave:Connect(stopHold)

		-- Touch taps on SurfaceGui fire MouseButton1Click without MouseButton1Down
		btn.MouseButton1Click:Connect(function()
			if handledByDown then
				handledByDown = false
				return
			end
			step()
		end)
	end

	bindDimButton(ConfigWindow.DimSet.IncreaseDim, 1)
	bindDimButton(ConfigWindow.DimSet.DecreaseDim, -1)

	adjustment.reAdjust()

	local colors = settings_prl.presetColors
	local colorNames = {}
	for name in pairs(colors) do
		table.insert(colorNames, name)
	end
	table.sort(colorNames)
	for order, name in ipairs(colorNames) do
		local color = colors[name]
		local temp = ConfigWindow.ColorSet.ColorList.Template:Clone()
		temp.BackgroundColor3 = color
		temp.Name = name
		temp.LayoutOrder = order
		temp.MouseButton1Click:Connect(function()
			LoopData.RGB = color
			adjustment.updateRemote()
		end)
		temp.Visible = true
		temp.Parent = ConfigWindow.ColorSet.ColorList
	end

	LightSwitchGUI.InfoBtn.MouseButton1Click:Connect(function()
		LightSwitchGUI.InfoBtn.Text = LightSwitchGUI.InfoBtn.Text == "Info" and "Hide" or "Info"
		LightSwitchGUI.Info.Visible = not LightSwitchGUI.Info.Visible
	end)
end
