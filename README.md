# RGX | Travel Timers

A standalone WoW Forever and Classic Era addon for flight-path countdowns. It uses RGX-Framework for options, chat, saved settings and the minimap launcher.

[Download the latest release](https://github.com/RGXMods/RGXTravelTimers/releases/latest).

## Flight paths

The movable HUD appears while the client reports that the character is on a taxi. It shows an approximate countdown for a known route or elapsed time if the route is unknown or its estimate expires. Known direct routes use either a character's own completed trip or the baseline for that client. A multi-hop estimate requires timings for every leg.

Only uninterrupted flights with a recognized route and a confirmed landing teach the timer. A UI reload can restore an airborne countdown; after signing in during an existing flight, elapsed time starts when the addon sees the taxi. The client does not report an authoritative ETA. Speed changes can affect both observed and baseline estimates.

## Installation and controls

Install RGX-Framework 2.28.7 or newer and place `RGXTravelTimers` in the client’s `Interface/AddOns/` folder. Open options with `/rtt`, the minimap button, or the addon’s Blizzard Settings entry. Drag the HUD to reposition it; **Lock timer position** prevents dragging. The header bug icon switches between the in-panel Debug page and travel settings. Diagnostics start off.

Dock-only boat and zeppelin status is tracked separately in [#2](https://gitlab.dicematrix.cloud/rgxmods/warcraft/RGXTravelTimers/-/work_items/2).

## Data and development

The two route packs use the Classic Era timing overlay and, on Forever, its Forever-specific overrides from `LudiusMaximus/InFlight@38c6a71a612f9dc0b0fa756f985bc518f21d36e4`, `Defaults.lua:21226–22307,22948–23107`. The post-Cataclysm table and unsupported nonnumeric route identifiers are excluded. See `LICENSE.InFlight.txt`.

```sh
lua5.1 tools/import-inflight-data.lua /path/to/pinned/InFlight
lua5.1 tests/flight.lua
```

### Client evidence

- Forever **1.60.1.71427**, `Gethe/wow-ui-source@28a0b3411eda`: `Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua:11–24,128–136`; `SystemDocumentation.lua:134–146`; `LossOfControlDocumentation.lua:132`; `UnitDocumentation.lua:2570`. Legacy globals and taxi events are indexed in Forever dump **1.60.1.71139** `@bac27281b3ee`, `Resources/GlobalAPI.lua:5693,5923,5928,6613,6634–6642,6744,6785` and `Resources/Events.lua:1293,1821,1845–1846`.
- Classic Era **1.15.9.71313**, `Gethe/wow-ui-source@7ad9be457306`: `Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua:11–23,111–119`; `SystemDocumentation.lua:112–124`; `LossOfControlDocumentation.lua:126`. Legacy globals and taxi events are indexed in Era dump **1.15.9.69109** `@1f1dec331d23`, `Resources/GlobalAPI.lua:3776,4040,4044,4781,4802–4810,4909,4944` and `Resources/Events.lua:1024,1439,1455–1456`.
- The legacy hop sequence and reload handling were cross-checked with `InFlight@38c6a71` `InFlight.lua:599–620,1551–1560`. Source and offline tests do not verify client event ordering, early-landing hook delivery, speed modifiers, or window placement. See [flight acceptance (#1)](https://gitlab.dicematrix.cloud/rgxmods/warcraft/RGXTravelTimers/-/work_items/1).
