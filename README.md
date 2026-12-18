# RGX | Travel Timers

See how long your next flight will take in World of Warcraft: Forever and Classic Era. Travel Timers automatically displays a movable countdown and progress bar when you take a flight, then hides it when you land.

Download from [GitHub Releases](https://github.com/RGXMods/RGXTravelTimers/releases/latest), [CurseForge](https://www.curseforge.com/wow/addons/rgx-travel-timers), or [Wago Addons](https://addons.wago.io/addons/rgx-travel-timers).

## Features

- Estimated countdowns, including supported flight paths on your very first flight.
- Flight durations learned from completed trips on your character.
- Estimates for connecting flights and an elapsed-time display when no estimate is available.
- Movable, lockable timer with an automatic display while flying.

Flight times are approximate. Flight-speed perks, route differences and client updates can affect estimates.

## Installation

Install [RGX-Framework](https://www.curseforge.com/wow/addons/rgx-framework) 2.28.7 or newer and place `RGXTravelTimers` in the client’s `Interface/AddOns/` folder. Open settings with `/rtt`, the minimap button, or the game's add-on settings. Drag the timer to reposition it or enable **Lock timer position**.

Dock-only boat and zeppelin status is tracked separately in [#2](https://gitlab.dicematrix.cloud/rgxmods/warcraft/RGXTravelTimers/-/work_items/2).

## Data and development

Travel Timers derives geometry from Blizzard's `TaxiPath` and `TaxiPathNode` client tables for Forever `1.60.1.71427` and `1.60.1.71542`, and Classic Era `1.15.9.71313`. Both verified Forever builds have byte-identical exports. The generator sums consecutive 3D waypoint distances and skips ambiguous routes, cross-continent transitions, flagged waypoints, and delays. Geometry applies only to the verified builds. The first-flight reference durations come from the MIT-licensed InFlight `38c6a71a612f9dc0b0fa756f985bc518f21d36e4` revision. Classic Era uses its Classic table; Forever applies the Forever-specific overrides. Credit: TotalPackage, Deranjata and LudiusMaximus. See [LICENSE.InFlight.txt](LICENSE.InFlight.txt). The RGX timer, geometry calculations, and interface remain independent.

A recorded trip takes priority over geometry calibrated from completed direct flights, then the reference times or distances divided by a median speed calculated from the reference times. Only confirmed, uninterrupted flights are recorded. An expired estimate reverts to elapsed time; UI reloads can restore an active timer, but do not teach it.

To regenerate the reference durations from the pinned licensed revision:

```sh
python3 tools/import-reference-times.py /path/to/InFlight/Defaults.lua > data/reference-times.lua
```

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
