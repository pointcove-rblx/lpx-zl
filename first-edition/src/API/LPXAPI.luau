--!strict
-- LPXAPI - Public API for the LPX [ZL] lighting system.
-- Use this from any in-experience server script:
--
--   local LPX = require(workspace["LPX [ZL] First Edition"].API.LPXAPI)
--
--   -- Discovery
--   for _, info in ipairs(LPX.ListLoops()) do
--       print(info.id, info.name)
--   end
--
--   -- Read state
--   local state = LPX.GetLoop("1")
--   print(state.Enabled, state.RGB, state.Dim)
--
--   -- Write state (partial updates allowed)
--   local ok, err = LPX.SetLoop("1", {Dim = 75})
--   LPX.SetLoop("1", {Enabled = true, RGB = Color3.fromRGB(255, 100, 0)})
--
--   -- Subscribe to changes
--   local disconnect = LPX.OnLoopChanged("1", function(id, state, source)
--       print("Loop", id, "changed by", source, "to dim=" .. state.Dim)
--   end)
--   -- ...later...
--   disconnect()

local StateManager = require(script.Parent.StateManager)
local Config = require(script.Parent.Config)

local LPXAPI = {}

-- Constants exposed for callers
LPXAPI.Sources = Config.Sources
LPXAPI.Version = Config.Version

-- ----------------------------------------------------------------------------
-- Discovery
-- ----------------------------------------------------------------------------

-- Returns an array of {id, name, index} tables, sorted by Loops folder order.
function LPXAPI.ListLoops()
	return StateManager.ListLoops()
end

-- Returns the stable ID for a loop reference, or nil if not found.
-- Loop reference can be: Folder instance, ID string, full name, or numeric index.
function LPXAPI.GetLoopId(loopRef: any)
	return StateManager.GetLoopId(loopRef)
end

-- ----------------------------------------------------------------------------
-- Read
-- ----------------------------------------------------------------------------

-- Returns {Enabled, RGB, Dim} for a single loop, or nil if not found.
function LPXAPI.GetLoop(loopRef: any)
	return StateManager.GetLoop(loopRef)
end

-- Returns {[id] = {Enabled, RGB, Dim}} for every loop in the system.
function LPXAPI.GetAllLoops()
	return StateManager.GetAllLoops()
end

-- ----------------------------------------------------------------------------
-- Write
-- ----------------------------------------------------------------------------

-- Apply a partial state patch to a single loop.
-- patch may contain any subset of {Enabled, RGB, Dim}; missing fields are kept.
-- Returns (true, mergedState) on success or (false, errorMessage) on failure.
-- The optional `source` tag is propagated to subscribers; defaults to "local".
function LPXAPI.SetLoop(loopRef: any, patch: any, source: string?)
	return StateManager.SetLoop(loopRef, patch, source)
end

-- Apply the same patch to every loop in the system.
-- Returns {[id] = {ok, result}} for each loop.
function LPXAPI.SetAllLoops(patch: any, source: string?)
	local out: { [string]: { ok: boolean, result: any } } = {}
	for _, info in ipairs(StateManager.ListLoops()) do
		local ok, result = StateManager.SetLoop(info.id, patch, source)
		out[info.id] = { ok = ok, result = result }
	end
	return out
end

-- ----------------------------------------------------------------------------
-- Subscribe
-- ----------------------------------------------------------------------------

-- Subscribe to changes on a single loop.
-- Callback signature: (id: string, state: table, source: string)
-- Returns a disconnect function.
function LPXAPI.OnLoopChanged(loopRef: any, callback: (string, any, string) -> ())
	return StateManager.OnLoopChanged(loopRef, callback)
end

-- Subscribe to changes on every loop.
-- Callback signature: (id: string, state: table, source: string)
-- Returns a disconnect function.
function LPXAPI.OnAnyLoopChanged(callback: (string, any, string) -> ())
	return StateManager.OnAnyLoopChanged(callback)
end

-- ----------------------------------------------------------------------------
-- Convenience helpers
-- ----------------------------------------------------------------------------

-- Toggle a loop's Enabled state and return the new value (or nil on error).
function LPXAPI.Toggle(loopRef: any, source: string?): boolean?
	local current = StateManager.GetLoop(loopRef)
	if not current then return nil end
	local ok, result = StateManager.SetLoop(loopRef, { Enabled = not current.Enabled }, source)
	if ok then return result.Enabled end
	return nil
end

-- Set just the dim level (0-100). Convenience wrapper.
function LPXAPI.SetDim(loopRef: any, dim: number, source: string?)
	return StateManager.SetLoop(loopRef, { Dim = dim }, source)
end

-- Set just the color. Accepts Color3 or three numbers (r, g, b 0-255).
function LPXAPI.SetColor(loopRef: any, r: any, g: any, b: any, source: string?)
	local color: Color3
	if typeof(r) == "Color3" then
		color = r
		source = g
	elseif type(r) == "number" and type(g) == "number" and type(b) == "number" then
		color = Color3.fromRGB(r, g, b)
	else
		return false, "SetColor expects a Color3 or three numbers (r, g, b)"
	end
	return StateManager.SetLoop(loopRef, { RGB = color }, source)
end

-- Turn a loop on or off. Convenience wrapper.
function LPXAPI.SetEnabled(loopRef: any, enabled: boolean, source: string?)
	return StateManager.SetLoop(loopRef, { Enabled = enabled }, source)
end

return LPXAPI
