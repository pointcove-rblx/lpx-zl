-- LPX [ZL] external fixture driver, for a light that lives outside the Loops folder.
--   1. Move this script (with its ValuesFolder) into the part that holds the light.
--   2. Set ValuesFolder.Value to the Values folder of the loop that should control it.
-- The light takes the loop's colour.
-- Respects the target loop's Settings.fadeOnToggle.

local TweenService = game:GetService("TweenService")

local LightBrick = script.Parent
if not LightBrick:IsA("BasePart") then return end -- still the unused template

local reference = script:FindFirstChild("ValuesFolder")
local LightEm = LightBrick:FindFirstChildWhichIsA("Light")
if not (reference and reference.Value and LightEm) then
	warn("[LPX] " .. script:GetFullName() .. " needs a light in its part and a ValuesFolder set to a loop's Values")
	return
end

local LoopVal = reference.Value
local TopBrightness = (LightEm.Brightness > 0) and LightEm.Brightness or 1

local fadeOnToggle = false
local loopFolder = LoopVal.Parent
if loopFolder then
	local settingsMod = loopFolder:FindFirstChild("Settings")
	if settingsMod and settingsMod:IsA("ModuleScript") then
		local ok, cfg = pcall(require, settingsMod)
		if ok and type(cfg) == "table" and cfg.fadeOnToggle == true then
			fadeOnToggle = true
		end
	end
end

local FADE_DIM = TweenInfo.new(0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut)
local FADE_TOGGLE = TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local OFF_COLOR = Color3.fromRGB(35, 35, 35)

local activeBrickTween = nil
local activeLightTween = nil
local tweenToken = 0
local lastEnabled = nil

local function cancelTweens()
	if activeBrickTween then activeBrickTween:Cancel(); activeBrickTween = nil end
	if activeLightTween then activeLightTween:Cancel(); activeLightTween = nil end
end

local function apply(isInit)
	local on = LoopVal.Enabled.Value
	local level = math.clamp(LoopVal.Dim.Value / 100, 0, 1)
	local base = LoopVal.RGB.Value
	local targetBrightness = TopBrightness * level
	local dimmedColor = Color3.new(base.R * level, base.G * level, base.B * level)
	local prevEnabled = lastEnabled
	lastEnabled = on

	tweenToken += 1
	local myToken = tweenToken
	cancelTweens()

	if isInit or not fadeOnToggle then
		if on then
			LightBrick.Material = Enum.Material.Neon
			if isInit or prevEnabled == false then
				LightBrick.Color = dimmedColor
				LightEm.Color = base
				LightEm.Brightness = targetBrightness
				LightEm.Enabled = true
			else
				activeBrickTween = TweenService:Create(LightBrick, FADE_DIM, { Color = dimmedColor })
				activeBrickTween:Play()
				LightEm.Enabled = true
				activeLightTween = TweenService:Create(LightEm, FADE_DIM, { Color = base, Brightness = targetBrightness })
				activeLightTween:Play()
			end
		else
			LightBrick.Material = fadeOnToggle and Enum.Material.Neon or Enum.Material.SmoothPlastic
			LightBrick.Color = fadeOnToggle and Color3.new(0, 0, 0) or OFF_COLOR
			LightEm.Color = base
			LightEm.Brightness = fadeOnToggle and 0 or targetBrightness
			LightEm.Enabled = false
		end
		return
	end

	-- fadeOnToggle == true
	if not on then
		if prevEnabled == false then
			LightBrick.Material = Enum.Material.Neon
			LightBrick.Color = Color3.new(0, 0, 0)
			LightEm.Color = base
			LightEm.Brightness = 0
			LightEm.Enabled = false
			return
		end
		LightBrick.Material = Enum.Material.Neon
		activeBrickTween = TweenService:Create(LightBrick, FADE_TOGGLE, { Color = Color3.new(0, 0, 0) })
		activeBrickTween:Play()
		LightEm.Enabled = true
		local lt = TweenService:Create(LightEm, FADE_TOGGLE, { Brightness = 0 })
		activeLightTween = lt
		lt.Completed:Once(function()
			if tweenToken == myToken and not LoopVal.Enabled.Value then
				LightEm.Enabled = false
				LightEm.Brightness = 0
			end
		end)
		lt:Play()
		return
	end

	LightBrick.Material = Enum.Material.Neon
	local info = (prevEnabled == false) and FADE_TOGGLE or FADE_DIM
	if prevEnabled == false and not LightEm.Enabled then
		LightEm.Brightness = 0
		LightEm.Color = base
		LightEm.Enabled = true
	else
		LightEm.Enabled = true
	end
	activeBrickTween = TweenService:Create(LightBrick, info, { Color = dimmedColor })
	activeBrickTween:Play()
	activeLightTween = TweenService:Create(LightEm, info, { Color = base, Brightness = targetBrightness })
	activeLightTween:Play()
end

LoopVal.Enabled.Changed:Connect(function() apply(false) end)
LoopVal.Dim.Changed:Connect(function() apply(false) end)
LoopVal.RGB.Changed:Connect(function() apply(false) end)
apply(true)
