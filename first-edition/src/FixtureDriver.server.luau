--!strict
-- LPX [ZL] shared fixture driver (server).
-- Use this for your own fixtures, so that no script has to be copied into them.
-- It drives every part and light under a loop's Lights folder that has the
-- attribute LPX_Shared = true. Fixtures that carry their own LPXFixtureDriver
-- must not be marked.
--
-- The colour, brightness and material a fixture has when the server starts are
-- its "full on" look; the loop's colour and dim level are applied on top.
-- LPX_OffMaterial (string, optional): material to use while off, for things
-- that should stay visible when unlit, such as plant walls.
-- LPX_ReplaceColor (boolean, optional): the loop colour replaces the part's
-- colour instead of tinting it, so white is real white.
--
-- Respects each loop's Settings.fadeOnToggle (false = instant boolean on/off,
-- true = smooth 0.5s sine fade between 0 and last set brightness).

local TweenService = game:GetService("TweenService")

local loops = script.Parent:WaitForChild("Loops")
local FADE_DIM = TweenInfo.new(0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut)
local FADE_TOGGLE = TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local function multiply(a: Color3, b: Color3, level: number): Color3
	return Color3.new(a.R * b.R * level, a.G * b.G * level, a.B * b.B * level)
end

local function wire(loop: Instance)
	local folder = loop:FindFirstChild("Lights")
	local event = loop:FindFirstChild("Loop")
	if not (folder and event and event:IsA("BindableEvent")) then
		return
	end

	local fadeOnToggle = false
	local settingsMod = loop:FindFirstChild("Settings")
	if settingsMod and settingsMod:IsA("ModuleScript") then
		local ok, cfg = pcall(require, settingsMod)
		if ok and type(cfg) == "table" and (cfg :: any).fadeOnToggle == true then
			fadeOnToggle = true
		end
	end

	local parts: { any }, lights: { any } = {}, {}
	for _, item in folder:GetDescendants() do
		if not item:GetAttribute("LPX_Shared") then
			continue
		end
		if item:IsA("BasePart") then
			local offName = item:GetAttribute("LPX_OffMaterial")
			local offMat: Enum.Material? = nil
			if type(offName) == "string" then
				local ok, mat = pcall(function()
					return (Enum.Material :: any)[offName]
				end)
				if ok and typeof(mat) == "EnumItem" then
					offMat = mat :: Enum.Material
				else
					warn("[LPX:FixtureDriver] Invalid LPX_OffMaterial '" .. offName .. "' on " .. item:GetFullName())
				end
			end
			table.insert(parts, {
				part = item,
				color = item.Color,
				material = item.Material,
				replaceColor = item:GetAttribute("LPX_ReplaceColor") == true,
				offMaterial = offMat,
			})
		elseif item:IsA("PointLight") or item:IsA("SpotLight") or item:IsA("SurfaceLight") then
			local light = item :: any
			table.insert(lights, {
				light = light,
				color = light.Color,
				brightness = light.Brightness,
			})
		end
	end
	if #parts == 0 and #lights == 0 then
		return
	end

	local state: any = { Enabled = true, RGB = Color3.new(1, 1, 1), Dim = 100 }
	local values = loop:FindFirstChild("Values")
	if values then
		for key in state do
			local value = values:FindFirstChild(key) :: any
			if value then
				state[key] = value.Value
			end
		end
	end

	local activeTweens: { Tween } = {}
	local tweenToken = 0
	local lastEnabled: boolean? = nil

	local function cancelAll()
		for _, tw in activeTweens do
			tw:Cancel()
		end
		table.clear(activeTweens)
	end

	local function playTween(inst: Instance, info: TweenInfo, props: { [string]: any }): Tween
		local tw = TweenService:Create(inst, info, props)
		table.insert(activeTweens, tw)
		tw:Play()
		return tw
	end

	local function apply(isInit: boolean)
		local dimLevel = math.clamp(state.Dim / 100, 0, 1)
		local prevEnabled = lastEnabled
		lastEnabled = state.Enabled

		tweenToken += 1
		local myToken = tweenToken
		cancelAll()

		local function partOffVisual(entry: any): (Enum.Material, Color3)
			if entry.offMaterial then
				return entry.offMaterial, entry.color
			end
			return entry.material, Color3.new(0, 0, 0)
		end

		local function partOnColor(entry: any): Color3
			local base = if entry.replaceColor then Color3.new(1, 1, 1) else entry.color
			return multiply(base, state.RGB, dimLevel)
		end

		if isInit then
			for _, entry in parts do
				if state.Enabled then
					entry.part.Material = entry.material
					entry.part.Color = partOnColor(entry)
				else
					local mat, col = partOffVisual(entry)
					entry.part.Material = mat
					entry.part.Color = col
				end
			end
			for _, entry in lights do
				entry.light.Color = multiply(entry.color, state.RGB, 1)
				if state.Enabled then
					entry.light.Brightness = entry.brightness * dimLevel
					entry.light.Enabled = true
				else
					entry.light.Brightness = if fadeOnToggle then 0 else entry.brightness * dimLevel
					entry.light.Enabled = false
				end
			end
			return
		end

		if not fadeOnToggle then
			if not state.Enabled then
				for _, entry in parts do
					local mat, col = partOffVisual(entry)
					entry.part.Material = mat
					entry.part.Color = col
				end
				for _, entry in lights do
					entry.light.Enabled = false
					entry.light.Color = multiply(entry.color, state.RGB, 1)
					entry.light.Brightness = entry.brightness * dimLevel
				end
				return
			end

			if prevEnabled == false then
				for _, entry in parts do
					entry.part.Material = entry.material
					entry.part.Color = partOnColor(entry)
				end
				for _, entry in lights do
					entry.light.Color = multiply(entry.color, state.RGB, 1)
					entry.light.Brightness = entry.brightness * dimLevel
					entry.light.Enabled = true
				end
			else
				for _, entry in parts do
					entry.part.Material = entry.material
					playTween(entry.part, FADE_DIM, { Color = partOnColor(entry) })
				end
				for _, entry in lights do
					entry.light.Enabled = true
					playTween(entry.light, FADE_DIM, {
						Color = multiply(entry.color, state.RGB, 1),
						Brightness = entry.brightness * dimLevel,
					})
				end
			end
			return
		end

		-- Reworked sine fade on toggle: 0 <-> last set brightness.
		if not state.Enabled then
			if prevEnabled == false then
				for _, entry in parts do
					local mat, col = partOffVisual(entry)
					entry.part.Material = mat
					entry.part.Color = col
				end
				for _, entry in lights do
					entry.light.Color = multiply(entry.color, state.RGB, 1)
					entry.light.Brightness = 0
					entry.light.Enabled = false
				end
				return
			end

			for _, entry in parts do
				local mat, col = partOffVisual(entry)
				if entry.offMaterial then
					local tw = playTween(entry.part, FADE_TOGGLE, { Color = col })
					tw.Completed:Once(function()
						if tweenToken == myToken and not state.Enabled then
							entry.part.Material = mat
						end
					end)
				else
					entry.part.Material = entry.material
					playTween(entry.part, FADE_TOGGLE, { Color = col })
				end
			end

			for _, entry in lights do
				entry.light.Enabled = true
				local tw = playTween(entry.light, FADE_TOGGLE, { Brightness = 0 })
				tw.Completed:Once(function()
					if tweenToken == myToken and not state.Enabled then
						entry.light.Enabled = false
						entry.light.Brightness = 0
					end
				end)
			end
			return
		end

		-- state.Enabled == true (fadeOnToggle == true)
		local info = if prevEnabled == false then FADE_TOGGLE else FADE_DIM
		for _, entry in parts do
			entry.part.Material = entry.material
			playTween(entry.part, info, { Color = partOnColor(entry) })
		end
		for _, entry in lights do
			local targetColor = multiply(entry.color, state.RGB, 1)
			if prevEnabled == false and not entry.light.Enabled then
				entry.light.Brightness = 0
				entry.light.Color = targetColor
				entry.light.Enabled = true
			else
				entry.light.Enabled = true
			end
			playTween(entry.light, info, {
				Color = targetColor,
				Brightness = entry.brightness * dimLevel,
			})
		end
	end

	event.Event:Connect(function(data: any)
		if type(data) ~= "table" or data.header ~= "SetLoopData" or type(data.body) ~= "table" then
			return
		end
		for key in state do
			if data.body[key] ~= nil then
				state[key] = data.body[key]
			end
		end
		apply(false)
	end)
	apply(true)
end

for _, loop in loops:GetChildren() do
	wire(loop)
end
