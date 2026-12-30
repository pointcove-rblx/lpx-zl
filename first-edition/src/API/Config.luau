--!strict
-- LPX [ZL] API Configuration
-- Central config for the LPX [ZL] lighting API layer.
-- All other modules in API/ pull their settings from here.

return {
	Version = "1.0.0",

	-- MessagingService topics (Roblox cross-server + Open Cloud external)
	Topics = {
		Sync     = "LPX_ZL_Sync",     -- in-experience cross-server state sync
		External = "LPX_ZL_Cmd",      -- inbound commands from Open Cloud (external services)
		Events   = "LPX_ZL_Events",   -- outbound state-change events for subscribers
	},

	-- Validation bounds
	DimMin = 0,
	DimMax = 100,

	-- Defaults applied on initialization if a Values folder is missing fields
	Defaults = {
		Enabled = true,
		Dim = 100,
		RGB = Color3.fromRGB(255, 255, 255),
	},

	-- Source tags: every state mutation is tagged with where it came from.
	-- Useful for filtering loops in subscribers (e.g. don't echo external
	-- commands back to Open Cloud, don't re-publish syncs to MessagingService).
	Sources = {
		Local    = "local",     -- direct LPXAPI.SetLoop() call from in-experience server script
		Switch   = "switch",    -- physical IOT switch in the experience
		Sync     = "sync",      -- arrived via MessagingService from another server in this experience
		External = "external",  -- arrived via Open Cloud from outside Roblox
		Init     = "init",      -- initial state load from Values folder
	},

	-- If true, the StateManager prints every state mutation. Leave false in production.
	DebugLogging = false,

	-- If true, the Bootstrap publishes state changes to the Sync topic so that
	-- every server of the experience shows the same lighting. Off by default.
	EnableCrossServerSync = false,

	-- If true, the Bootstrap subscribes to the External topic for commands
	-- arriving via Open Cloud. Off by default: the system only takes orders from
	-- inside the experience until you turn this on.
	EnableExternalCommands = false,

	-- If true, every successful state change is published to the Events topic
	-- so subscribers (external dashboards, web services, etc.) can react. Off by default.
	EmitEvents = false,
}
