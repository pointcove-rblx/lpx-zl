--!strict
-- LPX [ZL] StateManager
-- Owns the canonical state for every loop, validates inputs, fires change
-- signals, mirrors live state as attributes on each loop folder
-- (LPX_Enabled, LPX_Dim, LPX_RGB), and bridges to the per-loop Loop
-- BindableEvent so fixtures and panels stay in sync.
--
-- Loop addressing strategy:
--   Each loop is assigned a stable string ID at init. The ID is derived from
--   the loop's display name (text before the first "|", lowercased, spaces to
--   hyphens). If multiple loops share a name (e.g. two loops named "Kitchen"),
--   duplicates get suffixes: "kitchen-1", "kitchen-2", etc.

local Config = require(script.Parent.Config)

local StateManager = {}

-- ============================================================================
-- internal state
-- ============================================================================

local loopsRoot: Instance?  -- LPX [ZL] First Edition.Loops
local loopsById: { [string]: Instance } = {}
local idByLoop: { [Instance]: string } = {}
local indexById: { [string]: number } = {}
local stateById: { [string]: { Enabled: boolean, RGB: Color3, Dim: number } } = {}
local listenersAny: { (string, any, string) -> () } = {}
local listenersById: { [string]: { (string, any, string) -> () } } = {}
local initialized = false

-- ============================================================================
-- helpers
-- ============================================================================

local function dbg(...: any)
	if Config.DebugLogging then
		print("[LPX:StateManager]", ...)
	end
end

local function copyState(s: { Enabled: boolean, RGB: Color3, Dim: number })
	return {
		Enabled = s.Enabled,
		RGB = s.RGB,
		Dim = s.Dim,
	}
end

local function slugify(name: string): string
	-- "1-1 | Receiving" -> "1-1"
	-- "Kitchen" -> "kitchen"
	-- "4-3 | Gate Accent" -> "4-3"
	local prefix = name:match("^([^|]+)") or name
	prefix = prefix:gsub("^%s+", ""):gsub("%s+$", "")
	return prefix:lower():gsub("%s+", "-")
end

local function clamp(n: number, lo: number, hi: number): number
	if n < lo then return lo end
	if n > hi then return hi end
	return n
end

-- Validate and normalize a partial state patch. Returns (ok, normalizedPatch | errorMsg).
local function validatePatch(patch: any): (boolean, any)
	if type(patch) ~= "table" then
		return false, "patch must be a table"
	end
	local out: any = {}
	if patch.Enabled ~= nil then
		if type(patch.Enabled) ~= "boolean" then
			return false, "Enabled must be a boolean"
		end
		out.Enabled = patch.Enabled
	end
	if patch.RGB ~= nil then
		if typeof(patch.RGB) ~= "Color3" then
			return false, "RGB must be a Color3"
		end
		out.RGB = patch.RGB
	end
	if patch.Dim ~= nil then
		if type(patch.Dim) ~= "number" or patch.Dim ~= patch.Dim then
			return false, "Dim must be a number"
		end
		out.Dim = clamp(patch.Dim, Config.DimMin, Config.DimMax)
	end
	if next(out) == nil then
		return false, "patch must contain at least one of Enabled/RGB/Dim"
	end
	return true, out
end

local function ensureInitialized()
	if not initialized then
		StateManager.Init(script.Parent.Parent :: Instance)
	end
end

-- Resolve any of: Instance | id string | full name | numeric index
local function resolveLoopRef(ref: any): (Instance?, string?)
	ensureInitialized()
	if typeof(ref) == "Instance" and ref.Parent == loopsRoot then
		return ref, idByLoop[ref]
	end
	if type(ref) == "number" and loopsRoot then
		local children = loopsRoot:GetChildren()
		local loop = children[ref]
		if loop then
			return loop, idByLoop[loop]
		end
		return nil, nil
	end
	if type(ref) == "string" then
		if loopsById[ref] then
			return loopsById[ref], ref
		end
		local lower = ref:lower()
		if loopsById[lower] then
			return loopsById[lower], lower
		end
		for id, loop in pairs(loopsById) do
			if loop.Name == ref then
				return loop, id
			end
		end
	end
	return nil, nil
end

local function fireLoopEvent(loop: Instance, body: any)
	local loopBE = loop:FindFirstChild("Loop")
	if loopBE and loopBE:IsA("BindableEvent") then
		loopBE:Fire({ header = "SetLoopData", body = copyState(body) })
	else
		warn("[LPX:StateManager] Loop BindableEvent missing on " .. loop:GetFullName())
	end
end

local function writeLoopAttributes(loop: Instance, state: { Enabled: boolean, RGB: Color3, Dim: number })
	loop:SetAttribute("LPX_Enabled", state.Enabled)
	loop:SetAttribute("LPX_RGB", state.RGB)
	loop:SetAttribute("LPX_Dim", state.Dim)
end

local function readInitialState(loop: Instance): { Enabled: boolean, RGB: Color3, Dim: number }
	local out = {
		Enabled = Config.Defaults.Enabled,
		RGB = Config.Defaults.RGB,
		Dim = Config.Defaults.Dim,
	}
	local settingsMod = loop:FindFirstChild("Settings")
	if settingsMod and settingsMod:IsA("ModuleScript") then
		local ok, cfg = pcall(require, settingsMod)
		if ok and type(cfg) == "table" then
			local c = cfg :: any
			if type(c.defaultEnabled) == "boolean" then out.Enabled = c.defaultEnabled end
			if typeof(c.defaultRGB) == "Color3" then out.RGB = c.defaultRGB end
			if type(c.defaultDim) == "number" then out.Dim = clamp(c.defaultDim, Config.DimMin, Config.DimMax) end
		end
	end
	return out
end

local function emitChange(id: string, state: { Enabled: boolean, RGB: Color3, Dim: number }, source: string)
	for _, cb in ipairs(listenersAny) do
		task.spawn(cb, id, copyState(state), source)
	end
	local list = listenersById[id]
	if list then
		for _, cb in ipairs(list) do
			task.spawn(cb, id, copyState(state), source)
		end
	end
end

-- ============================================================================
-- public API
-- ============================================================================

function StateManager.ValidatePatch(patch: any): (boolean, any)
	return validatePatch(patch)
end

function StateManager.Init(zlSystem: Instance)
	if initialized then return end
	local found = zlSystem:FindFirstChild("Loops")
	assert(found, "LPX [ZL] Loops folder missing")
	loopsRoot = found

	local children = found:GetChildren()
	local nameCounts: { [string]: number } = {}
	local validLoops: { { index: number, loop: Instance, base: string } } = {}

	for index, loop in ipairs(children) do
		-- Loops can be Folder or other containers; require a Loop BindableEvent child as the marker.
		if not loop:FindFirstChild("Loop") then continue end
		local base = slugify(loop.Name)
		nameCounts[base] = (nameCounts[base] or 0) + 1
		table.insert(validLoops, { index = index, loop = loop, base = base })
	end

	-- Pass 1: register unique slugs first so auto-suffixed duplicates never clobber a literal ID.
	for _, entry in ipairs(validLoops) do
		if nameCounts[entry.base] == 1 then
			local id = entry.base
			loopsById[id] = entry.loop
			idByLoop[entry.loop] = id
			indexById[id] = entry.index
			local initial = readInitialState(entry.loop)
			stateById[id] = initial
			writeLoopAttributes(entry.loop, initial)
			dbg("registered loop", id, "->", entry.loop.Name)
		end
	end

	-- Pass 2: assign -1, -2, ... suffixes to duplicate slugs, skipping any ID already taken.
	local nameSeen: { [string]: number } = {}
	for _, entry in ipairs(validLoops) do
		if (nameCounts[entry.base] or 0) > 1 then
			local n = (nameSeen[entry.base] or 0) + 1
			local id = entry.base .. "-" .. n
			while loopsById[id] ~= nil do
				n += 1
				id = entry.base .. "-" .. n
			end
			nameSeen[entry.base] = n
			loopsById[id] = entry.loop
			idByLoop[entry.loop] = id
			indexById[id] = entry.index
			local initial = readInitialState(entry.loop)
			stateById[id] = initial
			writeLoopAttributes(entry.loop, initial)
			dbg("registered loop", id, "->", entry.loop.Name)
		end
	end

	initialized = true
end

function StateManager.ListLoops()
	ensureInitialized()
	local out = {}
	for id, loop in pairs(loopsById) do
		table.insert(out, { id = id, name = loop.Name, index = indexById[id] })
	end
	table.sort(out, function(a, b) return a.index < b.index end)
	return out
end

function StateManager.GetLoop(ref: any)
	local _, id = resolveLoopRef(ref)
	if not id then return nil end
	local s = stateById[id]
	if not s then return nil end
	return copyState(s)
end

function StateManager.GetAllLoops()
	ensureInitialized()
	local out = {}
	for id, s in pairs(stateById) do
		out[id] = copyState(s)
	end
	return out
end

function StateManager.SetLoop(ref: any, patch: any, source: string?, skipLoopEvent: boolean?): (boolean, any)
	local loop, id = resolveLoopRef(ref)
	if not loop or not id then
		return false, "loop not found: " .. tostring(ref)
	end
	local ok, normalized = validatePatch(patch)
	if not ok then
		return false, normalized
	end
	local current = stateById[id]
	local enabled = normalized.Enabled
	if enabled == nil then
		enabled = current.Enabled
	end
	local merged = {
		Enabled = enabled,
		RGB = normalized.RGB or current.RGB,
		Dim = if normalized.Dim ~= nil then normalized.Dim else current.Dim,
	}
	stateById[id] = merged
	writeLoopAttributes(loop, merged)
	if not skipLoopEvent then
		fireLoopEvent(loop, merged)
	end
	emitChange(id, merged, source or Config.Sources.Local)
	dbg("SetLoop", id, "src=" .. (source or "local"))
	return true, copyState(merged)
end

function StateManager.OnLoopChanged(ref: any, callback: (string, any, string) -> ())
	local _, id = resolveLoopRef(ref)
	if not id then
		error("OnLoopChanged: unknown loop " .. tostring(ref))
	end
	local list = listenersById[id]
	if not list then
		list = {}
		listenersById[id] = list
	end
	table.insert(list, callback)
	return function()
		for i, cb in ipairs(list) do
			if cb == callback then
				table.remove(list, i)
				return
			end
		end
	end
end

function StateManager.OnAnyLoopChanged(callback: (string, any, string) -> ())
	ensureInitialized()
	table.insert(listenersAny, callback)
	return function()
		for i, cb in ipairs(listenersAny) do
			if cb == callback then
				table.remove(listenersAny, i)
				return
			end
		end
	end
end

function StateManager.GetLoopId(ref: any): string?
	local _, id = resolveLoopRef(ref)
	return id
end

return StateManager
