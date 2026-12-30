local TweenService = game:GetService("TweenService")

local function findLoopFolder(inst)
	local cur = inst.Parent
	while cur do
		if cur.Name == "Lights" and cur.Parent and cur.Parent:FindFirstChild("Loop") then
			return cur.Parent
		end
		cur = cur.Parent
	end
	return script.Parent.Parent.Parent.Parent
end

local LoopFolder = findLoopFolder(script)
local Loop = LoopFolder:WaitForChild("Loop")
local LightBrick = script.Parent
local LightEm = LightBrick:FindFirstChildWhichIsA("Light")
local TopBrightness = (LightEm and LightEm.Brightness > 0) and LightEm.Brightness or 1

local fadeOnToggle = false
local settingsMod = LoopFolder:FindFirstChild("Settings")
if settingsMod and settingsMod:IsA("ModuleScript") then
	local ok, cfg = pcall(require, settingsMod)
	if ok and type(cfg) == "table" and cfg.fadeOnToggle == true then
		fadeOnToggle = true
	end
end

local FADE_DIM = TweenInfo.new(0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut)
local FADE_TOGGLE = TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local OFF_COLOR = Color3.fromRGB(35, 35, 35)

-- Keep LED opaque so dimming never vanishes behind a Glass cover.
LightBrick.Transparency = 0

local State = { Enabled = true, RGB = Color3.fromRGB(255, 255, 255), Dim = 100 }
local activeBrickTween = nil
local activeLightTween = nil
local tweenToken = 0
local lastEnabled = nil

local function cancelTweens()
	if activeBrickTween then
		activeBrickTween:Cancel()
		activeBrickTween = nil
	end
	if activeLightTween then
		activeLightTween:Cancel()
		activeLightTween = nil
	end
end

local function apply(isInit)
	local level = math.clamp(State.Dim / 100, 0, 1)
	local base = State.RGB
	local dimmedColor = Color3.new(base.R * level, base.G * level, base.B * level)
	local targetBrightness = TopBrightness * level
	local prevEnabled = lastEnabled
	lastEnabled = State.Enabled

	tweenToken += 1
	local myToken = tweenToken
	cancelTweens()

	if isInit then
		if State.Enabled then
			LightBrick.Material = Enum.Material.Neon
			LightBrick.Color = dimmedColor
			if LightEm then
				LightEm.Color = base
				LightEm.Brightness = targetBrightness
				LightEm.Enabled = true
			end
		else
			LightBrick.Material = fadeOnToggle and Enum.Material.Neon or Enum.Material.SmoothPlastic
			LightBrick.Color = fadeOnToggle and Color3.new(0, 0, 0) or OFF_COLOR
			if LightEm then
				LightEm.Color = base
				LightEm.Brightness = fadeOnToggle and 0 or targetBrightness
				LightEm.Enabled = false
			end
		end
		return
	end

	if not fadeOnToggle then
		if not State.Enabled then
			LightBrick.Material = Enum.Material.SmoothPlastic
			LightBrick.Color = OFF_COLOR
			if LightEm then
				LightEm.Enabled = false
				LightEm.Color = base
				LightEm.Brightness = targetBrightness
			end
			return
		end

		LightBrick.Material = Enum.Material.Neon
		if prevEnabled == false then
			-- Boolean enable: snap straight to the last set brightness and colour.
			LightBrick.Color = dimmedColor
			if LightEm then
				LightEm.Color = base
				LightEm.Brightness = targetBrightness
				LightEm.Enabled = true
			end
		else
			activeBrickTween = TweenService:Create(LightBrick, FADE_DIM, { Color = dimmedColor })
			activeBrickTween:Play()
			if LightEm then
				LightEm.Enabled = true
				activeLightTween = TweenService:Create(LightEm, FADE_DIM, {
					Color = base,
					Brightness = targetBrightness,
				})
				activeLightTween:Play()
			end
		end
		return
	end

	-- Reworked sine fade on toggle: 0 <-> last set brightness.
	if not State.Enabled then
		if prevEnabled == false then
			if LightEm then
				LightEm.Color = base
				LightEm.Brightness = 0
				LightEm.Enabled = false
			end
			LightBrick.Material = Enum.Material.Neon
			LightBrick.Color = Color3.new(0, 0, 0)
			return
		end

		LightBrick.Material = Enum.Material.Neon
		activeBrickTween = TweenService:Create(LightBrick, FADE_TOGGLE, { Color = Color3.new(0, 0, 0) })
		activeBrickTween:Play()

		if LightEm then
			LightEm.Enabled = true
			local lt = TweenService:Create(LightEm, FADE_TOGGLE, { Brightness = 0 })
			activeLightTween = lt
			lt.Completed:Once(function()
				if tweenToken == myToken and not State.Enabled then
					LightEm.Enabled = false
					LightEm.Brightness = 0
				end
			end)
			lt:Play()
		end
		return
	end

	-- State.Enabled == true (fadeOnToggle == true)
	LightBrick.Material = Enum.Material.Neon
	local info = (prevEnabled == false) and FADE_TOGGLE or FADE_DIM
	if prevEnabled == false and LightEm and not LightEm.Enabled then
		LightEm.Brightness = 0
		LightEm.Color = base
		LightEm.Enabled = true
	elseif LightEm then
		LightEm.Enabled = true
	end

	activeBrickTween = TweenService:Create(LightBrick, info, { Color = dimmedColor })
	activeBrickTween:Play()

	if LightEm then
		activeLightTween = TweenService:Create(LightEm, info, {
			Color = base,
			Brightness = targetBrightness,
		})
		activeLightTween:Play()
	end
end

Loop.Event:Connect(function(data)
	if type(data) ~= "table" or data.header ~= "SetLoopData" or type(data.body) ~= "table" then return end
	for key in State do
		if data.body[key] ~= nil then State[key] = data.body[key] end
	end
	apply(false)
end)

local Values = LoopFolder:FindFirstChild("Values")
if Values then
	for key in State do
		local value = Values:FindFirstChild(key)
		if value then State[key] = value.Value end
	end
end
apply(true)
