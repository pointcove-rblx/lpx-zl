# LPX [ZL] First Edition

![LPX [ZL] Banner](../assets/banner.png)

- Roblox Group: https://www.roblox.com/groups/9161949
- Discord Server: https://discord.gg/FhqJWjTjsb
- Releases (Roblox Studio Package): https://github.com/pointcove-rblx/lpx-zl/releases
- Full Documentation: [LPX [ZL] First Edition - User Guide.md](docs/LPX%20%5BZL%5D%20First%20Edition%20-%20User%20Guide.md)
- License: [LICENSE](../LICENSE) (`[P-URPL] Pointcove Universal Roblox Product License v1.0`)

**Revised:** 12/29/2026  
**Build Code:** `26DEC1` (`v1.0.0`, Production Beta)

### Credits
- `cascada` (modeling, hardware design, UI, software contribution, QC)
- `Lxi099` (software contribution)
- Everyone else at Pointcove giving support
- The community's feedback and support

---

## About

LPX [ZL] First Edition is a loop-based architectural lighting system for Roblox. You group lights into loops, control each loop from an `IOT_DISP_SG` wall panel or from your own server scripts, and optionally link live servers or external Open Cloud tools over MessagingService.

This starter pack includes the `LPX [ZL] First Edition` folder with one working starter loop (`1 | Untitled Loop`), five fixture models (`LPX-QBAR-W`, `LPX-EXBAR-B`, `LPX-ISQM-W`, `LPX-SQSF-W`, `LPX-SQSFE-W`), one `IOT_DISP_SG` wall panel, the shared `FixtureDriver` for your own custom fixtures, two external fixture templates (`EXTERNAL_FIXTURE_fixedColor` and `EXTERNAL_FIXTURE_RGB`), and the server-side `API` folder (`Request`, `LoopChanged`, `LPXAPI`, `Config`).

---

## How to Use

### Installing LPX [ZL] First Edition

1. Download the `26DEC1 - v1.0` Starter Pack model from [GitHub Releases](https://github.com/pointcove-rblx/lpx-zl/releases), insert it into Studio, and place the `LPX [ZL] First Edition` folder into `Workspace`.
   - Internal scripts use relative paths, so you can move the whole folder under a container such as `Workspace.Building_Systems`; just update the path in your own scripts.
2. Run a playtest and wait 13.8 seconds for the `IOT_DISP_SG` wall panel bootloader to finish, then test the Toggle button, `-`/`+` dim controls, and color swatches against the five starter fixtures.
3. All three network flags in `API.Config` (`EnableCrossServerSync`, `EnableExternalCommands`, `EmitEvents`) start set to `false`, so the system runs in unpublished places without MessagingService errors.

### Creating Loops and Loop Settings

Duplicate `1 | Untitled Loop` inside `Loops`, rename the copy, place its fixtures in `Lights`, and place its wall panel(s) in `Switches`.

- **Loop IDs**: Derived at server start from the text before the first `|` in the loop folder name, trimmed, lowercased, with spaces turned into hyphens (for example, `1-1 | Receiving` becomes `"1-1"`). Duplicate base names receive `-1`, `-2`, and so on in child order.
- **`Settings` ModuleScript**: Each loop has its own `Settings` module with:
  - `defaultEnabled`, `defaultDim`, `defaultRGB`: Starting state when the server boots (defaults: `true`, `100`, white).
  - `fadeOnToggle`: `false` (default) uses instant boolean on/off; `true` runs a 0.5-second sine fade between `0` and the last set brightness when turning off or on. Dim and color changes while on always tween over 0.5 seconds.
  - `presetColors`: Up to 12 preset color swatches shown on the wall panel (2 rows of 6, sorted alphabetically by key name).
- **Live loop attributes**: At runtime, `StateManager` mirrors each loop's live state onto the loop folder as attributes (`LPX_Enabled`, `LPX_Dim`, `LPX_RGB`).

### Adding Fixtures

- **Included fixtures**: Clone any of the five models in `1 | Untitled Loop.Lights` into a loop's `Lights` folder. Each model's `LPXFixtureDriver` reads `SurfaceLight.Brightness` at server start as its 100% dim output, so you can tune peak brightness directly in Properties.
- **Your own fixtures (shared `FixtureDriver`)**: Place your custom model, parts, or lights inside a loop's `Lights` folder and add the boolean attribute `LPX_Shared = true` to each controlled `BasePart` and `PointLight`/`SpotLight`/`SurfaceLight`. Do not tag included fixtures that already have `LPXFixtureDriver`. Optional attributes on parts:
  - `LPX_OffMaterial` (string): Exact `Enum.Material` name (such as `"SmoothPlastic"`) to keep unlit props visible in their starting color when off.
  - `LPX_ReplaceColor` (boolean): Set to `true` so the loop color replaces the part's starting color instead of tinting it.
- **External fixtures**: For lights that must live outside `Loops`, copy `LPXFixtureDriver` and its child `TargetLoop` `ObjectValue` from `EXTERNAL_FIXTURE_fixedColor` (keeps its own color) or `EXTERNAL_FIXTURE_RGB` (takes loop color) directly into the `BasePart` holding your `Light`, and set `TargetLoop.Value` to the controlling loop folder inside `Loops`.

### Wall Panels (`IOT_DISP_SG`)

Clone `IOT_DISP_SG` into any loop's `Switches` folder. Multiple panels in the same loop stay in sync automatically.

- Bootloader screen runs for 13.8 seconds on server start before controls become active.
- Top-left `Info` / `Hide` toggles the build and credit overlay; top-right shows the auto-generated `PanelID`.
- Center toggle displays the loop name and switches the loop on or off.
- Bottom config panel shows `Dim` (`0%` to `100%`, single click or touch tap steps `1%`, mouse hold waits `0.35s` then repeats every `0.12s`) and `Colors` (swatches from `Settings.presetColors`).

### Scripting API and Sync

Both APIs are server-only. See [LPX [ZL] First Edition - User Guide.md](docs/LPX%20%5BZL%5D%20First%20Edition%20-%20User%20Guide.md) for full reference tables and examples.

- **Bindable API**: Call `workspace["LPX [ZL] First Edition"].API.Request:Invoke(command, ...)` with `Version`, `ListLoops`, `GetLoop`, `GetAllLoops`, `SetLoop`, `SetAllLoops`, or `Toggle`, and listen on `API.LoopChanged`.
- **Module API**: `require(workspace["LPX [ZL] First Edition"].API.LPXAPI)` for `ListLoops`, `GetLoopId`, `GetLoop`, `GetAllLoops`, `SetLoop`, `SetAllLoops`, `Toggle`, `SetDim`, `SetColor`, `SetEnabled`, `OnLoopChanged`, and `OnAnyLoopChanged`.
- **MessagingService**: Enable `EnableCrossServerSync` (`LPX_ZL_Sync`), `EnableExternalCommands` (`LPX_ZL_Cmd` via Open Cloud), or `EmitEvents` (`LPX_ZL_Events`) in `API.Config` in published experiences.

### Known Limits

- Anyone can press a wall panel; there is no built-in whitelist or rank check.
- Loops and `LPX_Shared` fixtures added while the server is running are not picked up until a new server starts.
- Two installs in the same experience share MessagingService topic names unless you change `API.Config.Topics` on one install.

---

## Changelog

### [V1.0, 26DEC1, 12/29/2026]
- Initial Production Beta release of LPX [ZL] First Edition.
- Added per-loop `Settings.fadeOnToggle` (`false` for instant boolean enable, `true` for 0.5s sine fade between `0` and last set brightness) and startup defaults (`defaultEnabled`, `defaultDim`, `defaultRGB`).
- Removed deprecated `Values` folders and `ValueBase` state objects in favor of `Settings` defaults, live loop attributes (`LPX_Enabled`, `LPX_Dim`, `LPX_RGB`), and direct `Loop` `BindableEvent` subscription (`TargetLoop`) on external fixtures.
- Added shared `FixtureDriver` (`LPX_Shared`, `LPX_OffMaterial`, `LPX_ReplaceColor`) and server-side `API` (`Request`, `LoopChanged`, `LPXAPI`, optional MessagingService sync and Open Cloud commands).
- Updated `IOT_DISP_SG` wall panel (dim-hold release/leave and touch tap handling, alphabetical preset swatches, unpublished place `PanelID` support, auto-scaled loop titles).

---

## License

Provided under the `[P-URPL] Pointcove Universal Roblox Product License v1.0`. See [LICENSE](../LICENSE) for the full terms.
