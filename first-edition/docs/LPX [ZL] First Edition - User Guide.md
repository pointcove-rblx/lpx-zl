# LPX [ZL] First Edition - User Guide

LPX [ZL] First Edition is a loop-based architectural lighting system for Roblox. You group lights into loops, control each loop from a wall panel or from your own server scripts, and optionally link servers or external tools over MessagingService.

This guide covers LPX [ZL] First Edition `v1.0.0` (build `26DEC1`).

## What Is in the Folder

Everything ships inside one folder named `LPX [ZL] First Edition`.

```text
LPX [ZL] First Edition (Folder)
  Main (BindableEvent)
  MainRelay (Script)
  FixtureDriver (Script)
  API (Folder)
    Config (ModuleScript)
    StateManager (ModuleScript)
    LPXAPI (ModuleScript)
    Bootstrap (Script)
    Request (BindableFunction)
    LoopChanged (BindableEvent)
  EXTERNAL_FIXTURE_fixedColor (Folder)
    LPXFixtureDriver (Script)
      TargetLoop (ObjectValue)
  EXTERNAL_FIXTURE_RGB (Folder)
    LPXFixtureDriver (Script)
      TargetLoop (ObjectValue)
  Loops (Folder)
    1 | Untitled Loop (Folder)
      Loop (BindableEvent)
      Settings (ModuleScript)
      Lights (Folder)
        LPX-QBAR-W (Model)
        LPX-EXBAR-B (Model)
        LPX-ISQM-W (Model)
        LPX-SQSF-W (Model)
        LPX-SQSFE-W (Model)
      Switches (Folder)
        IOT_DISP_SG (Model)
```

What each top-level object does:

- `Main`: The central `BindableEvent` that wall panels fire when someone presses a button.
- `MainRelay`: Server script that listens on `Main` and forwards `SetLoopData` messages to the target loop's `Loop` event.
- `FixtureDriver`: Shared server script that drives your own custom fixtures inside any loop's `Lights` folder when their parts and lights carry the `LPX_Shared` attribute.
- `API`: Server-side control and sync layer. `Bootstrap` starts it at server boot, `StateManager` holds canonical loop state, `Config` holds settings and topic names, `LPXAPI` is the module interface, `Request` is the `BindableFunction` interface, and `LoopChanged` fires whenever any loop changes.
- `EXTERNAL_FIXTURE_fixedColor` and `EXTERNAL_FIXTURE_RGB`: Templates for lights that have to live outside `Loops`. Each folder holds a `LPXFixtureDriver` script and a `TargetLoop` `ObjectValue`. Leaving the two templates at the root does nothing at runtime because their scripts exit immediately when their parent is not a `BasePart`.
- `Loops`: Holds one folder per lighting loop. The kit comes with one working starter loop named `1 | Untitled Loop` that contains all five included fixture models and one `IOT_DISP_SG` wall panel.

## Installing the System

1. In Roblox Studio, insert the `LPX [ZL] First Edition Starter Pack` model file (`.rbxmx` from Releases) into `Workspace` and move `LPX [ZL] First Edition` directly under `Workspace` (right-click `Workspace` and choose **Insert from File**, or drag the file into the viewport).
2. Leave the `LPX [ZL] First Edition` folder directly under `Workspace` if you want the code examples in this guide to work without path edits. If you prefer to put it under a subfolder such as `Workspace.Building_Systems`, the system's own scripts use relative `script.Parent` paths and will keep working; you only need to adjust the path in your own scripts.
3. Run a playtest. Wait 13.8 seconds for the wall panel to finish its start-up screen, then test the toggle, dim buttons, and color swatches against the five starter fixtures.

All three network flags in `API.Config` (`EnableCrossServerSync`, `EnableExternalCommands`, and `EmitEvents`) default to `false`, so the kit runs cleanly in an unpublished place without MessagingService errors.

## How Signals Move Through the System

There are two entry paths into a loop: a wall panel press (or a raw fire on `Main`), and a call through `API`.

### Path 1: Wall Panel to Fixtures

1. A player presses Toggle, `+`, `-`, or a color swatch on `IOT_DISP_SG`.
2. `LPX_ZL_PrB.MainModule` fires `LPX [ZL] First Edition.Main` with `{ header = "SetLoopData", loop = loopIndex, body = { Enabled = ..., RGB = ..., Dim = ... } }`.
3. `MainRelay` receives the event on `Main`, looks up `Loops:GetChildren()[data.loop]`, and fires that loop's `Loop` `BindableEvent` with `{ header = "SetLoopData", body = data.body }`.
4. Every fixture driver inside `Lights`, the shared `FixtureDriver`, any external fixture pointing `TargetLoop` at this loop, and every `IOT_DISP_SG` panel inside `Switches` listens on that `Loop` event and applies the new state.
5. In parallel, `API.Bootstrap` hears the same `Main` event, resolves the loop's string ID, and calls `StateManager.SetLoop(id, data.body, "switch", true)`. Passing `true` for `skipLoopEvent` updates the state cache, mirrors the state to the loop folder's attributes (`LPX_Enabled`, `LPX_Dim`, `LPX_RGB`), fires `API.LoopChanged` and module subscribers, and publishes to MessagingService (if enabled) without firing `Loop` a second time.

### Path 2: API, Cross-Server Sync, or Open Cloud to Fixtures

1. Your script calls `API.Request:Invoke(...)` or `LPXAPI.SetLoop(...)`, or `API.Bootstrap` receives a MessagingService message.
2. `StateManager.SetLoop` validates the patch, merges any omitted fields (`Enabled`, `RGB`, or `Dim`) with the loop's current state, updates its cache, and mirrors the merged state onto the loop folder's attributes.
3. `StateManager` fires the loop's `Loop` `BindableEvent` directly (bypassing `Main` and `MainRelay`) so all included, shared, and external fixtures and all wall panels update immediately.
4. `StateManager` notifies all `OnLoopChanged` / `OnAnyLoopChanged` callbacks, which also fires `API.LoopChanged` and triggers outbound MessagingService publishes if turned on in `API.Config`.

### Startup State and Live Loop Attributes

LPX [ZL] First Edition does not use legacy `Values` folders (`BoolValue`, `Color3Value`, `NumberValue`). Instead:

1. **Startup state**: Set `defaultEnabled`, `defaultDim`, and `defaultRGB` in the loop's `Settings` `ModuleScript`. `StateManager`, `LPXFixtureDriver`, `FixtureDriver`, external fixtures, and `IOT_DISP_SG` all read those fields when the server boots (falling back to `API.Config.Defaults`: `true`, `100`, white).
2. **Live mirror**: `StateManager` writes `LPX_Enabled` (boolean), `LPX_Dim` (number), and `LPX_RGB` (`Color3`) attributes directly onto each loop folder on startup and on every state change, so you can inspect live loop state in Explorer or from other scripts with `:GetAttribute(...)`.

## Creating, Naming, and Removing Loops

### Creating a Loop

Duplicate `1 | Untitled Loop` inside `Loops`, rename the copy, delete any starter fixtures you do not need from its `Lights` folder, and move its wall panel into place.

If you build a loop from scratch instead of duplicating, `StateManager` treats any child of `Loops` that contains a `BindableEvent` named `Loop` as a loop. A complete loop folder contains:

- `Loop` (`BindableEvent`)
- `Lights` (`Folder`)
- `Switches` (`Folder`)
- `Settings` (`ModuleScript`)

### Loop Settings (`Settings` ModuleScript)

Each loop's `Settings` module controls its starting state, toggle fade behavior, and wall panel preset colors:

```lua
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
```

How `fadeOnToggle` behaves across all included fixtures, shared fixtures, and external fixtures:

- `fadeOnToggle = false` (default): Turning a loop off or on snaps `Light.Enabled` and the lens state immediately. Changing `Dim` or `RGB` while the loop is on still tweens smoothly over 0.5 seconds (`Linear`). Changing `Dim` or `RGB` while the loop is off keeps the lights off and applies the new values the next time the loop turns on.
- `fadeOnToggle = true`: Turning a loop off keeps `Light.Enabled = true` while tweening `Brightness` to `0` and the lens color to black over 0.5 seconds (`Sine`, `InOut`), then sets `Light.Enabled = false` when the fade finishes. Turning a loop on sets `Brightness = 0` before enabling the light, then tweens up to the last set brightness (`TopBrightness * Dim / 100`) over 0.5 seconds (`Sine`, `InOut`). Toggling back on mid-fade cancels the fade-out cleanly and ramps back up from the current brightness.

### Naming Loops and How Loop IDs Work

When the server starts, `StateManager.Init` generates a string ID from each loop's folder name:

1. Take everything before the first `|` character (or the full name if there is no `|`).
2. Trim leading and trailing spaces.
3. Convert to lowercase and replace spaces with `-`.

Examples:

| Folder Name | Derived Loop ID |
| --- | --- |
| `1 \| Untitled Loop` | `"1"` |
| `1-1 \| Receiving` | `"1-1"` |
| `3-22 \| Audi. House Work` | `"3-22"` |
| `Kitchen` | `"kitchen"` |
| `Main Lobby \| West` | `"main-lobby"` |

If two or more loops reduce to the same base slug (for example, two folders named `Kitchen`), `StateManager` registers all unique slugs first and then assigns `-1`, `-2`, and so on to the duplicates in `Loops:GetChildren()` order (`"kitchen-1"`, `"kitchen-2"`), skipping any ID already claimed by a unique loop.

When calling the API, a loop reference can be any of four things: the ID string (`"1-1"`, matched case-insensitively), the exact full folder name (`"1-1 | Receiving"`), the loop `Instance` itself, or its 1-based numeric index in `Loops:GetChildren()`. Use the string ID in scripts so reordering children in `Loops` does not shift your targets.

### Removing a Loop

Delete the loop folder from `Loops` in Studio. If any external fixture in your place has its `TargetLoop` pointing at that loop, repoint or remove that fixture driver so it does not warn on startup. Renaming or deleting loops that share a duplicate base slug will shift their `-1`, `-2` suffixes on the next server start.

## Adding Fixtures

### Included Fixtures

Five fixture models sit inside `1 | Untitled Loop.Lights`. Clone any of them into a loop's `Lights` folder and place them in your build.

| Model | Style | Default `SurfaceLight` Brightness (Class: `SurfaceLight`) | Range (studs) | Angle (deg) |
| --- | --- | --- | --- | --- |
| `LPX-QBAR-W` | White 7.39-stud linear bar with glass diffuser | `1` | `30` | `90` |
| `LPX-EXBAR-B` | Black 7.39-stud deep linear bar with glass diffuser | `1` | `8` | `126` |
| `LPX-ISQM-W` | White 0.5-stud mini recessed square | `0.5` | `12` | `180` |
| `LPX-SQSF-W` | White 1.0-stud square surface mount | `2` | `12` | `135` |
| `LPX-SQSFE-W` | White 1.0-stud extended square with glass cover | `2` | `39` | `180` |

Each model has `LED.LPXFixtureDriver`. At server start, the script reads `SurfaceLight.Brightness` as that fixture's `TopBrightness` (its brightness at 100% dim). To make a specific fixture brighter or dimmer than the rest of the loop, change its `SurfaceLight.Brightness` property directly in Studio. `LPXFixtureDriver` walks up its ancestors to find the loop's `Lights` folder, so you can group fixtures inside sub-models under `Lights` if you want.

`LPXFixtureDriver` keeps `LED.Transparency` locked at `0` and dims by scaling `LED.Color` toward black. That avoids Roblox's transparency sorting issue where a semi-transparent part behind a `Glass` cover turns invisible.

### Your Own Fixtures (Shared `FixtureDriver`)

Instead of copying a script into every custom light you build, use the shared `FixtureDriver` script at the root of `LPX [ZL] First Edition`.

1. Put your custom fixture model, parts, or lights inside the target loop's `Lights` folder.
2. Add the boolean attribute `LPX_Shared = true` to every `BasePart` (emissive lens or neon strip) and every `PointLight`, `SpotLight`, or `SurfaceLight` that the loop should drive.
3. Do not add `LPX_Shared` to any fixture that already has its own `LPXFixtureDriver` script.

Whatever `Color`, `Material`, and `Brightness` a marked part or light has when the server starts is treated as its full-on look. The loop's `RGB` and `Dim` multiply on top of that starting look. Even if you leave a marked light `Enabled = false` in Studio Edit mode, the loop will still turn it on when the loop is enabled.

Two optional attributes customize how a marked `BasePart` behaves:

- `LPX_OffMaterial` (string): The exact `Enum.Material` name to apply when the loop is off, such as `"SmoothPlastic"` or `"Fabric"`. When off, the part switches to this material and restores its starting `Color` instead of going black. Use this for lit props or plant walls that should stay visible when unlit. If you type an invalid material name, `FixtureDriver` prints `[LPX:FixtureDriver] Invalid LPX_OffMaterial ...` and skips the off-material override without stopping the rest of the script.
- `LPX_ReplaceColor` (boolean): Set to `true` when you want the loop's `RGB` to replace the part's starting color outright instead of multiplying against it. Use this when a part has a colored tint in Studio at rest, but you still want a white loop setting to render as pure white.

### External Fixtures

When a light has to live outside `LPX [ZL] First Edition.Loops` (for example, inside another rig or building assembly), use one of the two templates at the root of the folder:

- `EXTERNAL_FIXTURE_fixedColor`: Keeps the part's and light's own colors; only `Enabled` and `Dim` follow the loop.
- `EXTERNAL_FIXTURE_RGB`: Follows `Enabled`, `Dim`, and `RGB`.

Setup steps:

1. Copy `LPXFixtureDriver` (with its child `TargetLoop` `ObjectValue`) from the template you want and paste it directly inside the `BasePart` that holds your `Light` (`SurfaceLight`, `PointLight`, or `SpotLight`).
2. Select `TargetLoop` and set its `Value` property to the controlling loop folder inside `Loops` (for example, `1 | Untitled Loop`).
3. Set the `Light`'s `Brightness` property in Studio to its desired 100% output. The script reads that value at server start, subscribes directly to the loop's `Loop` `BindableEvent`, and reads `defaultEnabled`, `defaultDim`, `defaultRGB`, and `fadeOnToggle` from the loop's `Settings`.

## Wall Panels (`IOT_DISP_SG`)

To give a loop a wall switch, clone `IOT_DISP_SG` into that loop's `Switches` folder and mount it on a wall. You can put multiple panels in the same `Switches` folder; they all listen on the loop's `Loop` event and stay in sync with each other and with API changes.

### Start-Up Time

When a server starts, `LPX_ZL_PrB.MainModule` displays `InitializingScreen` (`Images/LPX_Logo` and status text) and hides `LightSwitchGUI` for **13.8 seconds** (`5 + 2 + 1 + 0.5 + 2 + 1 + 1 + 1 + 0.3` seconds) while stepping through its bootloader messages (`Loading File: MainModule.lua`, `Allowing script to run`, `Initializing LPX [ZL]`, and a 3-second countdown). Controls are connected after the bootloader closes. Any loop changes that arrive during boot are still applied to the panel's state so the screen shows accurate values once it opens.

### What Is on the Screen

- **Top-left `Info` / `Hide` button**: Toggles the `Info` overlay (`Information`, the `LPX_ZL_W` logo, `Build 26DEC1, Revised 12/29/26`, `Scripted and designed by Pointcove`, the `AUFW_25 Logo`, and `LPX [ZL] First Edition, Production Beta`).
- **Top-right `PanelID`**: Generated at server start in the format `LPX <L1><N><L2>-<loopIndex><lightCount>:<switchIndex>`:
  - `<L1>`: Letter `A`-`Z` derived from the first 2 digits of `game.GameId` (`1` = `A`, wraps modulo 26).
  - `<N>`: Digits 3-4 of `game.PlaceId` (`0` if shorter).
  - `<L2>`: Letter `A`-`Z` derived from digits 5-6 of `game.PlaceId`.
  - `<loopIndex>`: 1-based index of the loop in `Loops:GetChildren()`.
  - `<lightCount>`: `#Loop.Lights:GetChildren()`.
  - `<switchIndex>`: 1-based index of this panel in `Switches:GetChildren()`.
  - In an unpublished place (`GameId = 0`, `PlaceId = 0`), `NumToLetter(0)` wraps to `Z`, producing an ID such as `LPX Z0Z-15:1`.
- **Main toggle area**: Shows the loop's full folder name (single-line, auto-scaled up to text size `49`), `On` or `Off`, and a sliding toggle handle. When on, the panel background uses `OnGradient` tinted by the loop's `RGB` (darkening below 50% dim) and automatically picks black or white foreground text based on perceived luminance. Clicking anywhere on the toggle area flips the loop on or off.
- **Bottom `ConfigWindow`**:
  - When the loop is off, displays `"To configure this LPX loop, turn on the lights."` and hides the dim and color controls.
  - When the loop is on, shows `Dim` (`0%` to `100%` with `-` and `+` buttons) and `Colors` (preset swatches from the loop's `Settings.presetColors`).
  - Pressing `-` or `+` steps `Dim` by `1%` immediately. Holding the mouse button down waits `0.35` seconds and then repeats by `1%` every `0.12` seconds until you release, move the cursor off the button, or reach `0%` or `100%`. Touch taps on mobile step by `1%` per tap.
  - `ColorList` is 180x40 pixels with 30x20 cells, which holds up to 12 swatches (2 rows of 6). Swatches are sorted alphabetically by their key name in `Settings.presetColors`.

## Configuration (`API.Config`)

All API settings live in `LPX [ZL] First Edition.API.Config`:

| Setting | Default | Purpose |
| --- | --- | --- |
| `Version` | `"1.0.0"` | Version string returned by `LPXAPI.Version` and `Request:Invoke("Version")`. |
| `Topics.Sync` | `"LPX_ZL_Sync"` | MessagingService topic used for in-experience cross-server sync. |
| `Topics.External` | `"LPX_ZL_Cmd"` | MessagingService topic `Bootstrap` subscribes to for inbound Open Cloud commands. |
| `Topics.Events` | `"LPX_ZL_Events"` | MessagingService topic `Bootstrap` publishes outbound state changes to. |
| `DimMin` | `0` | Minimum allowed `Dim` value; lower numbers are clamped to this. |
| `DimMax` | `100` | Maximum allowed `Dim` value; higher numbers are clamped to this. |
| `Defaults.Enabled` | `true` | Starting `Enabled` value when a loop's `Settings` omits `defaultEnabled`. |
| `Defaults.Dim` | `100` | Starting `Dim` value when a loop's `Settings` omits `defaultDim`. |
| `Defaults.RGB` | `Color3.fromRGB(255, 255, 255)` | Starting `RGB` value when a loop's `Settings` omits `defaultRGB`. |
| `Sources.Local` | `"local"` | Default source tag for `LPXAPI` and `API.Request` calls when you omit `source`. |
| `Sources.Switch` | `"switch"` | Source tag for changes arriving on `Main` (wall panels). |
| `Sources.Sync` | `"sync"` | Source tag for changes arriving from another server over `Topics.Sync`. |
| `Sources.External` | `"external"` | Source tag for commands arriving from Open Cloud over `Topics.External`. |
| `DebugLogging` | `false` | When `true`, `StateManager` prints every loop registration and `SetLoop` call. |
| `EnableCrossServerSync` | `false` | When `true`, mirrors loop changes across all live servers of the experience. |
| `EnableExternalCommands` | `false` | When `true`, accepts Open Cloud MessagingService commands on `Topics.External`. |
| `EmitEvents` | `false` | When `true`, publishes every state change to `Topics.Events`. |

## Scripting API

Both APIs are **server-only**. Clients cannot invoke `API.Request` or `require(API.LPXAPI)` to mutate server lighting. If a player UI triggers a lighting change through your own `RemoteEvent`, check that player's permissions on the server before calling LPX.

Every state table returned by the API has the shape `{ Enabled = boolean, RGB = Color3, Dim = number }` and is a copy, so modifying the returned table will not corrupt `StateManager`.

### Bindable API (`API.Request` and `API.LoopChanged`)

Use the Bindable API when you want loose coupling without `require()`ing LPX modules. Every `Request:Invoke(command, ...)` call returns `ok, result`. When `ok` is `false`, `result` is an error string.

| Command | Arguments | `result` when `ok == true` |
| --- | --- | --- |
| `"Version"` | none | `"1.0.0"` |
| `"ListLoops"` | none | Array of `{ id = string, name = string, index = number }` sorted by `index` |
| `"GetLoop"` | `loopRef` | `{ Enabled, RGB, Dim }` |
| `"GetAllLoops"` | none | `{ [id] = { Enabled, RGB, Dim } }` |
| `"SetLoop"` | `loopRef, patch, source?` | Merged `{ Enabled, RGB, Dim }` |
| `"SetAllLoops"` | `patch, source?` | `{ [id] = { ok = boolean, result = stateOrErr } }` |
| `"Toggle"` | `loopRef, source?` | New `{ Enabled, RGB, Dim }` |

`patch` is a table with at least one of `Enabled` (boolean), `Dim` (number, clamped to `DimMin..DimMax`), or `RGB` (`Color3`). Omitted fields keep their current value. `source` is an optional string tag passed to subscribers (`"local"` if omitted).

`API.LoopChanged` is a `BindableEvent` that fires `(id, state, source)` on every change from wall panels, the API, cross-server sync, and Open Cloud.

#### Bindable API Example

```lua
local api = workspace:WaitForChild("LPX [ZL] First Edition"):WaitForChild("API")
local request = api:WaitForChild("Request")
local loopChanged = api:WaitForChild("LoopChanged")

-- Listen for changes from any source (panels, scripts, sync, Open Cloud)
loopChanged.Event:Connect(function(id, state, source)
	print(string.format("Loop %s -> Enabled=%s Dim=%d source=%s", id, tostring(state.Enabled), state.Dim, source))
end)

-- Inspect loops
local ok, loops = request:Invoke("ListLoops")
if ok then
	for _, info in ipairs(loops) do
		print(info.index, info.id, info.name)
	end
end

-- Set a single loop (partial patches are allowed)
local setOk, state = request:Invoke("SetLoop", "1", {
	Enabled = true,
	Dim = 50,
	RGB = Color3.fromRGB(255, 220, 180),
}, "stage-cue")
if not setOk then
	warn("SetLoop failed:", state)
end

-- Toggle one loop and then bring every loop back up to 100%
request:Invoke("Toggle", "1")
request:Invoke("SetAllLoops", { Enabled = true, Dim = 100 })
```

### Module API (`API.LPXAPI`)

Use `require()` when you want direct Luau calls and per-loop unsubscribe functions. `StateManager` auto-initializes on first use if your script runs before `API.Bootstrap`.

| Member | Arguments | Returns |
| --- | --- | --- |
| `LPX.Version` | constant | `"1.0.0"` |
| `LPX.Sources` | constant | Table of source tag strings from `API.Config.Sources` |
| `LPX.ListLoops()` | none | Array of `{ id, name, index }` |
| `LPX.GetLoopId(loopRef)` | `loopRef` | `string?` (or `nil` if not found) |
| `LPX.GetLoop(loopRef)` | `loopRef` | `{ Enabled, RGB, Dim }?` |
| `LPX.GetAllLoops()` | none | `{ [id] = { Enabled, RGB, Dim } }` |
| `LPX.SetLoop(loopRef, patch, source?)` | `loopRef, patch, source?` | `ok, stateOrErr` |
| `LPX.SetAllLoops(patch, source?)` | `patch, source?` | `{ [id] = { ok, result } }` |
| `LPX.OnLoopChanged(loopRef, callback)` | `loopRef, (id, state, source)` | `disconnect()` function (throws if `loopRef` is unknown) |
| `LPX.OnAnyLoopChanged(callback)` | `(id, state, source)` | `disconnect()` function |
| `LPX.Toggle(loopRef, source?)` | `loopRef, source?` | New `Enabled` boolean (or `nil` if not found) |
| `LPX.SetDim(loopRef, dim, source?)` | `loopRef, number, source?` | `ok, stateOrErr` |
| `LPX.SetColor(loopRef, color3, source?)` | `loopRef, Color3, source?` | `ok, stateOrErr` |
| `LPX.SetColor(loopRef, r, g, b, source?)` | `loopRef, 0-255 x3, source?` | `ok, stateOrErr` |
| `LPX.SetEnabled(loopRef, enabled, source?)` | `loopRef, boolean, source?` | `ok, stateOrErr` |

Note the one return difference between the two APIs: `LPX.Toggle` returns the new `Enabled` boolean (or `nil`), whereas `Request:Invoke("Toggle", ref)` returns `true, { Enabled, RGB, Dim }` (or `false, errorMessage`).

#### Module API Example

```lua
local LPX = require(workspace:WaitForChild("LPX [ZL] First Edition").API.LPXAPI)

local disconnect = LPX.OnLoopChanged("1", function(id, state, source)
	print("Loop", id, "dim is now", state.Dim, "from", source)
end)

local ok, state = LPX.SetLoop("1", { Enabled = true, Dim = 65 })
if ok then
	print("Updated dim:", state.Dim)
end

LPX.SetDim("1", 80)
LPX.SetColor("1", 255, 180, 100)
LPX.SetColor("1", Color3.fromRGB(255, 255, 255))
LPX.SetEnabled("1", false)
local nowOn = LPX.Toggle("1")
print("Toggled back on:", nowOn)

disconnect()
```

## Cross-Server Sync, Open Cloud Commands, and Events

All three MessagingService features require a published experience and are disabled until you flip their flags to `true` in `API.Config`.

### Cross-Server Sync (`EnableCrossServerSync = true`)

When enabled, `API.Bootstrap` subscribes to `Topics.Sync` (`"LPX_ZL_Sync"`) and publishes every state change whose `source` is not `"sync"`. Each server generates a random `serverId` via `HttpService:GenerateGUID(false)` at startup and ignores its own messages so updates do not echo back.

Published payload format:

```json
{
  "serverId": "a1b2c3d4-...",
  "loop": "1",
  "body": {
    "Enabled": true,
    "Dim": 75,
    "RGB": [255, 220, 180]
  },
  "source": "switch",
  "timestamp": 1798570000
}
```

### Open Cloud Commands (`EnableExternalCommands = true`)

When enabled, `API.Bootstrap` subscribes to `Topics.External` (`"LPX_ZL_Cmd"`). Any external tool with an Open Cloud API key granted `universe-messaging-service:publish` can control a loop by calling Roblox's Open Cloud Messaging API:

`POST https://apis.roblox.com/cloud/v2/universes/{universeId}:publishMessage`

Request body (the `message` field is a JSON string decoded by `API.Bootstrap`):

```json
{
  "topic": "LPX_ZL_Cmd",
  "message": "{\"loop\":\"1\",\"Enabled\":true,\"Dim\":60,\"RGB\":[255,180,100]}"
}
```

Rules for the inner JSON object:

- `loop` (required): loop ID string (`"1"`, `"1-1"`) or full folder name.
- `Enabled` (optional): `true` or `false`.
- `Dim` (optional): number `0` to `100`.
- `RGB` (optional): `[r, g, b]` array or `{ "r": 255, "g": 180, "b": 100 }` object (lowercase keys, `0` to `255`).

Inbound Open Cloud commands are applied with source tag `"external"`. If `EnableCrossServerSync` is also `true`, other servers receive the change on `LPX_ZL_Sync` as well.

### Outbound Events (`EmitEvents = true`)

When enabled, `API.Bootstrap` publishes every successful state change (from every source, including `"switch"`, `"local"`, `"sync"`, and `"external"`) to `Topics.Events` (`"LPX_ZL_Events"`) using the same payload shape shown under Cross-Server Sync.

## Troubleshooting

- **Wall panel stays on `"LPX [ZL] device is initializing..."`**: Wait the full 13.8 seconds. If it never switches to `LightSwitchGUI`, check Output for errors about a missing `Settings` module, `Main` event, or `Loop` event.
- **Included or custom fixtures do not react**: Verify the fixture is inside `<Loop>.Lights` and the loop folder contains a `BindableEvent` named `Loop`. For custom fixtures, check that `LPX_Shared = true` is set on the lens parts and light objects, and remove `LPX_Shared` from any included fixture that already has `LPXFixtureDriver`.
- **`LPX_OffMaterial` has no effect**: Check Output for `[LPX:FixtureDriver] Invalid LPX_OffMaterial`. The attribute value must match an exact `Enum.Material` member name (case-sensitive, for example `SmoothPlastic`).
- **External fixture does not respond**: Make sure `LPXFixtureDriver` (and its child `TargetLoop`) is parented directly inside the `BasePart` that contains the `Light`, and that `TargetLoop.Value` points to the controlling loop folder inside `Loops`.
- **Studio Command Bar shows old state from `require(API.LPXAPI)`**: Studio's Command Bar runs in a separate module cache from live Server Scripts. When inspecting or changing live state from the Command Bar during a playtest, use `workspace["LPX [ZL] First Edition"].API.Request:Invoke(...)` instead of `require(API.LPXAPI)`.
- **Panel logos or case mesh do not render for another creator**: LPX uses four external assets: `10809464764` (`Images/LPX_Logo`), `10806722481` (`LPX_ZL_W`), `96344052557968` (`AUFW_25 Logo`), and `133433279025146` (`PointCove_LogoWordingFinal_WT` mesh). If any of them fail to load in another account's place, check Asset Access in Creator Dashboard and set them to Open Use, or swap in your own asset IDs.
- **Cross-server sync or Open Cloud commands do nothing**: Confirm the place is published, the relevant flags in `API.Config` are `true`, the topic strings match, and your Open Cloud key includes the `universe-messaging-service:publish` scope. If holding `+` or `-` on a wall panel with `EnableCrossServerSync = true` drops updates in a 1-player server, you hit Roblox's MessagingService publish rate limit (holding a dim button fires about 8 updates per second).

## Known Limits

- **Anyone can press a wall panel**: `IOT_DISP_SG` handles `SurfaceGui` clicks directly on the server with no player whitelist or rank check. If you want to restrict who can change lights, put panels inside a locked room or cabinet, or drive LPX from your own gated server script instead of placing public panels.
- **Loops added while the server is running are not picked up**: `StateManager.Init` and `FixtureDriver` scan `Loops:GetChildren()` once at server start. Loops or `LPX_Shared` fixtures cloned into `Loops` at runtime are ignored until a new server starts.
- **Two installs share MessagingService topic names**: `API.Config.Topics` defaults to `LPX_ZL_Sync`, `LPX_ZL_Cmd`, and `LPX_ZL_Events`. If you place two `LPX [ZL] First Edition` installs in the same experience and enable any MessagingService flag on both, change the topic names in one install's `API.Config` so their messages do not collide.
- **Raw `Main` events address loops by child index**: `MainRelay` looks up `Loops:GetChildren()[data.loop]`, which depends on Explorer child order. Use the Bindable API or Module API with string IDs in your own scripts.
- **Open Cloud commands target one loop per message**: `Topics.External` only calls `SetLoop`. There is no `SetAllLoops` or `Toggle` command over Open Cloud.
