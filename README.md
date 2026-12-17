# RGX | Travel Timers

A standalone WoW Forever and Classic Era addon for flight-path countdowns. It uses RGX-Framework for options, chat, saved settings and the minimap launcher.

Download from [GitHub Releases](https://github.com/RGXMods/RGXTravelTimers/releases/latest), [CurseForge](https://www.curseforge.com/wow/addons/rgx-travel-timers), or [Wago Addons](https://addons.wago.io/addons/rgx-travel-timers).

## Flight paths

The movable HUD appears while the client reports that the character is on a taxi. It uses your character's completed trips for known routes. After a confirmed direct flight on a supported build, it can also estimate unflown routes using Blizzard waypoint distances and the pace measured on that flight. All legs need usable coordinates for a multi-hop estimate. Until then, or when an estimate expires, the HUD shows elapsed time.

Only uninterrupted flights with a recognized route and a confirmed landing teach the timer. A UI reload can restore an airborne countdown; after signing in during an existing flight, elapsed time starts when the addon sees the taxi. The client does not report an authoritative ETA. Waypoint distances approximate the flown path, and speed changes can affect both observed and calibrated estimates.

## Installation and controls

Install RGX-Framework 2.28.7 or newer and place `RGXTravelTimers` in the client’s `Interface/AddOns/` folder. Open options with `/rtt`, the minimap button, or the addon’s Blizzard Settings entry. Drag the HUD to reposition it; **Lock timer position** prevents dragging. The header bug icon switches between the in-panel Debug page and travel settings. Diagnostics start off.

Dock-only boat and zeppelin status is tracked separately in [#2](https://gitlab.dicematrix.cloud/rgxmods/warcraft/RGXTravelTimers/-/work_items/2).

## Data and development

Travel Timers derives geometry from Blizzard's `TaxiPath` and `TaxiPathNode` client tables for Forever `1.60.1.71427` and Classic Era `1.15.9.71313`. The generator sums consecutive 3D waypoint distances and skips ambiguous routes, cross-continent transitions, flagged waypoints, and delays. Geometry applies only to the exact build it was generated from. The addon measures flight times itself; it bundles no timing table.

To regenerate the geometry, export both tables from `https://wago.tools/db2/<table>/csv?build=<build>`. Put the CSV text in a JSON object keyed by `<build>/<table>`. The generated file records the SHA-256 of each export.

```sh
python3 tools/derive-flight-geometry.py taxi-exports.json > data/geometry.lua
lua5.1 tests/flight.lua
```

For dock research, also export `TaxiNodes` and `GameObjects` for the same
build. `python3 tools/inspect-dock-candidates.py dock-exports.json <build>`
lists delayed Blizzard waypoints and their nearest named signposts on the
same world map. The report records its input hashes. These are QA candidates:
nearby signs can mark different berths, and waypoint delays do not establish
the running schedule or identify a route. The report is not loaded by the addon.

### Client evidence

- Forever **1.60.1.71427**, `Gethe/wow-ui-source@28a0b3411eda`: `Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua:11–24,128–136`; `SystemDocumentation.lua:134–146`; `LossOfControlDocumentation.lua:132`; `UnitDocumentation.lua:2570`. Legacy globals and taxi events are indexed in Forever dump **1.60.1.71139** `@bac27281b3ee`, `Resources/GlobalAPI.lua:5693,5923,5928,6613,6634–6642,6744,6785` and `Resources/Events.lua:1293,1821,1845–1846`.
- Classic Era **1.15.9.71313**, `Gethe/wow-ui-source@7ad9be457306`: `Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua:11–23,111–119`; `SystemDocumentation.lua:112–124`; `LossOfControlDocumentation.lua:126`. Legacy globals and taxi events are indexed in Era dump **1.15.9.69109** `@1f1dec331d23`, `Resources/GlobalAPI.lua:3776,4040,4044,4781,4802–4810,4909,4944` and `Resources/Events.lua:1024,1439,1455–1456`.
- Source and offline tests do not verify client event ordering, early-landing hook delivery, speed modifiers, or window placement. See [flight acceptance (#1)](https://gitlab.dicematrix.cloud/rgxmods/warcraft/RGXTravelTimers/-/work_items/1).
