-- LPX [ZL] API Bootstrap
-- Server-side script that wires the API to the rest of the world.
-- Runs once at server start.
--
-- Responsibilities:
--   1. Initialize StateManager against the LPX [ZL] system
--   2. Hook the existing Main BindableEvent so switch-driven updates also flow
--      through the API state cache (instead of bypassing it)
--   3. Bridge to MessagingService:
--        - Cross-server sync: publish local state changes to LPX_ZL_Sync
--        - External commands: subscribe to LPX_ZL_Cmd for Open Cloud commands
--        - Outbound events: publish all changes to LPX_ZL_Events for external subscribers

local MessagingService = game:GetService("MessagingService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local zl = script.Parent.Parent  -- API.Parent = LPX [ZL] First Edition
local API = script.Parent
local Config = require(API.Config)
local StateManager = require(API.StateManager)
local LPXAPI = require(API.LPXAPI)

-- This script must run server-side. The API depends on BindableEvent firing
-- and MessagingService, which are server-only.
if not RunService:IsServer() then
	return
end

print("[LPX:Bootstrap] starting v" .. Config.Version)

-- 1. Initialize state from the existing Values folders ----------------------
StateManager.Init(zl)
print("[LPX:Bootstrap] initialized " .. #LPXAPI.ListLoops() .. " loops")

-- 1b. Bindable API ------------------------------------------------------------
-- For server scripts that should not require the modules. Server only: clients
-- cannot call it, so a script that acts for a player must check that player.
--
--   local api = workspace["LPX [ZL] First Edition"]:WaitForChild("API")
--   local ok, result = api:WaitForChild("Request"):Invoke(command, ...)
--
--   Version                                      -> "1.0.0"
--   ListLoops                                    -> { { id, name, index } }
--   GetLoop      loop                            -> { Enabled, RGB, Dim }
--   GetAllLoops                                  -> { [id] = { Enabled, RGB, Dim } }
--   SetLoop      loop, patch, source?            -> the new state
--   SetAllLoops  patch, source?                  -> { [id] = { ok, result } }
--   Toggle       loop, source?                   -> { Enabled, RGB, Dim }
--
-- loop is an id ("1") or the full name. patch holds any of Enabled (boolean),
-- Dim (0 to 100) and RGB (Color3). source is a label handed to subscribers
-- ("local" if left out). When ok is false, result is the reason.
--
--   api:WaitForChild("LoopChanged").Event:Connect(function(id, state, source) end)
--
-- LoopChanged fires for every change: wall panels, this API, sync and Open Cloud.
local function missing(ref)
	return false, "loop not found: " .. tostring(ref)
end

local COMMANDS = {
	Version = function() return true, Config.Version end,
	ListLoops = function() return true, LPXAPI.ListLoops() end,
	GetLoop = function(ref)
		local state = LPXAPI.GetLoop(ref)
		if not state then return missing(ref) end
		return true, state
	end,
	GetAllLoops = function() return true, LPXAPI.GetAllLoops() end,
	SetLoop = function(ref, patch, source) return LPXAPI.SetLoop(ref, patch, source) end,
	SetAllLoops = function(patch, source)
		local ok, err = StateManager.ValidatePatch(patch)
		if not ok then return false, err end
		return true, LPXAPI.SetAllLoops(patch, source)
	end,
	Toggle = function(ref, source)
		if LPXAPI.Toggle(ref, source) == nil then return missing(ref) end
		return true, LPXAPI.GetLoop(ref)
	end,
}

local changed = API:WaitForChild("LoopChanged")
LPXAPI.OnAnyLoopChanged(function(id, state, source)
	changed:Fire(id, state, source)
end)

-- Set before the MessagingService subscriptions below, which yield.
API:WaitForChild("Request").OnInvoke = function(command, ...)
	local handler = COMMANDS[command]
	if not handler then return false, "unknown command: " .. tostring(command) end
	local ran, ok, result = pcall(handler, ...)
	if not ran then return false, tostring(ok) end
	return ok, result
end

-- 2. Intercept the Main BindableEvent so switch updates flow through ---------
-- MainRelay listens on Main and forwards to the per-loop Loop event. We add a
-- parallel listener that updates the StateManager cache, Values folder, and
-- subscribers without re-firing the per-loop Loop BindableEvent.
local main = zl:FindFirstChild("Main")
if main and main:IsA("BindableEvent") then
	main.Event:Connect(function(data)
		if type(data) ~= "table" then return end
		if data.header ~= "SetLoopData" then return end
		if not data.loop or not data.body then return end
		local loops = zl.Loops:GetChildren()
		local loop = loops[data.loop]
		if not loop then return end
		local id = StateManager.GetLoopId(loop)
		if not id then return end
		-- skipLoopEvent = true because MainRelay already forwarded to loop.Loop.
		StateManager.SetLoop(id, data.body, Config.Sources.Switch, true)
	end)
	print("[LPX:Bootstrap] Main BindableEvent intercepted for switch sync")
else
	warn("[LPX:Bootstrap] Main BindableEvent missing; switches won't update API cache")
end

-- 3. MessagingService bridges ------------------------------------------------

local serverId = HttpService:GenerateGUID(false)

-- 3a. Subscribe to external commands (from Open Cloud) ----------------------
if Config.EnableExternalCommands then
	local ok, err = pcall(function()
		MessagingService:SubscribeAsync(Config.Topics.External, function(message)
			local data = message.Data
			if type(data) == "string" then
				local decoded
				local decodeOk, decodeErr = pcall(function()
					decoded = HttpService:JSONDecode(data)
				end)
				if not decodeOk then
					warn("[LPX:Bootstrap] External cmd JSON decode failed:", decodeErr)
					return
				end
				data = decoded
			end
			if type(data) ~= "table" or not data.loop then return end
			local patch = {}
			if data.Enabled ~= nil then patch.Enabled = data.Enabled end
			if data.Dim ~= nil then patch.Dim = data.Dim end
			if data.RGB then
				if type(data.RGB) == "table" then
					patch.RGB = Color3.fromRGB(
						data.RGB[1] or data.RGB.r or 255,
						data.RGB[2] or data.RGB.g or 255,
						data.RGB[3] or data.RGB.b or 255
					)
				end
			end
			local applyOk, applyResult = LPXAPI.SetLoop(data.loop, patch, Config.Sources.External)
			if not applyOk then
				warn("[LPX:Bootstrap] External cmd rejected for " .. tostring(data.loop) .. ": " .. tostring(applyResult))
			end
		end)
	end)
	if ok then
		print("[LPX:Bootstrap] subscribed to external commands on '" .. Config.Topics.External .. "'")
	else
		warn("[LPX:Bootstrap] external subscribe failed:", err)
	end
end

-- 3b. Subscribe to cross-server sync ----------------------------------------
if Config.EnableCrossServerSync then
	local ok, err = pcall(function()
		MessagingService:SubscribeAsync(Config.Topics.Sync, function(message)
			local data = message.Data
			if type(data) ~= "table" then return end
			if data.serverId == serverId then return end -- ignore our own publishes
			if not data.loop or not data.body then return end
			local patch = {}
			if data.body.Enabled ~= nil then patch.Enabled = data.body.Enabled end
			if data.body.Dim ~= nil then patch.Dim = data.body.Dim end
			if data.body.RGB then
				if typeof(data.body.RGB) == "Color3" then
					patch.RGB = data.body.RGB
				elseif type(data.body.RGB) == "table" then
					patch.RGB = Color3.fromRGB(
						data.body.RGB[1] or 255,
						data.body.RGB[2] or 255,
						data.body.RGB[3] or 255
					)
				end
			end
			LPXAPI.SetLoop(data.loop, patch, Config.Sources.Sync)
		end)
	end)
	if ok then
		print("[LPX:Bootstrap] subscribed to cross-server sync on '" .. Config.Topics.Sync .. "'")
	else
		warn("[LPX:Bootstrap] sync subscribe failed:", err)
	end
end

-- 3c. Publish local changes outbound ----------------------------------------
LPXAPI.OnAnyLoopChanged(function(id, state, source)
	local serializable = {
		serverId = serverId,
		loop = id,
		body = {
			Enabled = state.Enabled,
			Dim = state.Dim,
			RGB = {
				math.floor(state.RGB.R * 255 + 0.5),
				math.floor(state.RGB.G * 255 + 0.5),
				math.floor(state.RGB.B * 255 + 0.5),
			},
		},
		source = source,
		timestamp = os.time(),
	}

	if Config.EnableCrossServerSync and source ~= Config.Sources.Sync then
		pcall(function()
			MessagingService:PublishAsync(Config.Topics.Sync, serializable)
		end)
	end

	if Config.EmitEvents then
		pcall(function()
			MessagingService:PublishAsync(Config.Topics.Events, serializable)
		end)
	end
end)

print("[LPX:Bootstrap] ready; serverId=" .. serverId:sub(1, 8))
