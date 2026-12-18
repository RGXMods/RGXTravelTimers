local ns = {}
local function Load(path)
    assert(loadfile(path))("RGXTravelTimers", ns)
end
Load("core/Flight.lua")
Load("data/geometry.lua")
Load("data/reference-times.lua")

local checks = 0
local function Equal(actual, expected, label)
    assert(actual == expected or (type(actual) == "number" and type(expected) == "number" and math.abs(actual - expected) < 0.000001), label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
    checks = checks + 1
end

local era = ns.geometry["1.15.9.71313"]
local forever = ns.geometry["1.60.1.71427"]
local reference = ns.referenceTimes.forever.Horde
Equal(reference[10][13], 74, "Forever overrides Classic Era timing")
Equal(ns.referenceTimes["classic-era"].Horde[10][13], 95, "Classic Era timings separate")
Equal(ns.Flight.Estimate({}, forever, nil, 10, 13, { 13 }, reference), 74, "first direct flight has a reference estimate")
Equal(ns.Flight.Estimate({}, forever, nil, 10, 13, { 11, 13 }, reference), 253, "first connecting flight follows actual legs")
Equal(ns.Flight.Estimate({ [10] = { [13] = 72 } }, forever, nil, 10, 13, { 13 }, reference), 72, "recorded time beats reference")
Equal(ns.Flight.Estimate({}, { [1] = { [2] = 120 }, [2] = { [3] = 230 } }, nil, 1, 3, { 2, 3 }, { [1] = { [2] = 12 } }, 10), 35, "missing reference leg estimated by geometry")
Equal(ns.Flight.Estimate({}, nil, nil, 1, 3, { 2, 3 }, { [1] = { [2] = 12 } }), nil, "unknown routes stay unknown")
Equal(ns.Flight.ReferencePace({ [1] = { [2] = 10, [3] = 10, [4] = 10, [5] = 10, [6] = 10 } },
    { [1] = { [2] = 100, [3] = 100, [4] = 100, [5] = 110, [6] = 10000 } }), 10, "median reference pace resists outliers")
Equal(ns.Flight.ReferencePace({ [1] = { [2] = 10 } }, { [1] = { [2] = 100 } }), nil, "not enough calibration samples")
Equal(era[10][13], 2847, "Era geometry for Blizzard path 440")
Equal(forever[10][13], 2868, "Forever geometry for Blizzard path 440")
Equal(ns.Flight.Estimate({}, { [1] = { [2] = 120 }, [2] = { [3] = 230 } }, 10, 1, 3, { 2, 3 }), 35, "all legs present")
Equal(ns.Flight.Estimate({}, { [1] = { [2] = 120 } }, 10, 1, 3, { 2, 3 }), nil, "missing leg")
Equal(ns.Flight.Estimate({}, forever, nil, 10, 13, { 13 }), nil, "geometry alone is not a duration")
Equal(ns.Flight.Estimate({ [10] = { [13] = 72 } }, nil, nil, 10, 13), 72, "keep existing first-party observations")

local methods = {
    SetText = function(self, text) self.text = text end,
    Hide = function(self) self.visible = false end,
    Show = function(self) self.visible = true end,
}
local function Frame()
    return setmetatable({}, { __index = function(_, method) return methods[method] or function() end end })
end
methods.CreateFontString = Frame
CreateFrame = Frame
UIParent = Frame()

local now, airborne, dead = 0, false, false
local to = 13
local build = "71427"
local connecting = false
GetTime = function() return now end
GetBuildInfo = function() return "1.60.1", build end
UnitOnTaxi = function() return airborne end
UnitIsDeadOrGhost = function() return dead end
UnitFactionGroup = function() return "Horde" end
GetNumRoutes = function() return connecting and 2 or 1 end
TaxiGetNodeSlot = function(_, leg, first)
    if leg == 1 then return first and 3 or 1 end
    return first and 3 or 2
end
GetTaxiMapID = function() return 1 end
TaxiNodeGetType = function(slot) return slot == 1 and "CURRENT" or "REACHABLE" end
C_TaxiMap = { GetAllTaxiNodes = function()
    return { { slotIndex = 1, nodeID = 10, name = "The Sepulcher" },
        { slotIndex = 2, nodeID = to, name = "Destination" },
        { slotIndex = 3, nodeID = 11, name = "Intermediate" } }
end }

local hooks = {}
RGXFramework = {
    isForever = true,
    RequireContract = function() end,
    Hook = function(_, _, method, handler) hooks[method] = handler; return true end,
    GetDesign = function() return { CreateFrame = Frame } end,
}
local addon, config
local char = {}
RGXAddon = function()
    return function(opts)
        config = opts
        local tab = { GetParent = Frame, Hide = function() end }
        local db = { char = char }
        for key, value in pairs(opts.db) do db[key] = value end
        addon = {
            db = db,
            panel = { tabs = { tab }, AddTab = function() return 2 end, headerActionButton = Frame() },
            brand = {
                Build = function(_, fn) return fn() end, OnChange = function() end,
                Color = function() return 1, 1, 1 end, Colors = function() return {} end,
            },
        }
        opts.onInit(addon)
    end
end
local function Event(name, ...)
    config.on[name](addon, ...)
end
local function Tick(time, taxi)
    now, airborne = time, taxi
    config.every.travel[2](addon)
end
local function Select()
    Event("TAXIMAP_OPENED")
    Event("TAXIMAP_CLOSED") -- Original selection closed the map before the post-hook.
    hooks.TakeTaxiNode(2)
end

Load("RGXTravelTimers.lua")
Event("PLAYER_ENTERING_WORLD", true, false)
Select()
Tick(1, false)
Equal(addon.hud.visible, false, "no HUD before actual takeoff")
Tick(2, true)
Equal(addon.hud.visible, true, "HUD while taking taxi")
Equal(addon.hud.time.text, "~1:14 remaining", "first flight has a reference estimate")
Tick(74, false)
Equal(addon.hud.visible, false, "HUD hidden immediately on landing")
Equal(char.flightTimes, nil, "wait for landing corroboration")
Event("PLAYER_CONTROL_GAINED")
Equal(char.flightTimes[10][13], 72, "normal landing learns elapsed duration")
Equal(char.flightCalibration.pace, forever[10][13] / 72, "normal direct flight calibrates pace")

Select()
Tick(75, true)
Equal(addon.hud.time.text, "~1:12 remaining", "character observation takes precedence")
hooks.TaxiRequestEarlyLanding()
Tick(85, false)
Event("PLAYER_CONTROL_GAINED")
Equal(char.flightTimes[10][13], 72, "early landing does not overwrite")
Equal(char.flightCalibration.pace, forever[10][13] / 72, "early landing does not recalibrate")

to = 99999
Select()
Tick(88, true)
Tick(93, true)
Equal(addon.hud.time.text, "0:05 elapsed", "unknown destination uses elapsed time")
Event("PLAYER_LEAVING_WORLD")
Equal(addon.hud.visible, false, "leaving the world hides the timer")
airborne = false
Event("PLAYER_ENTERING_WORLD", false, false)
Equal(char.flightTimes[10][to], nil, "world transition cannot teach a route")

to = 13
Select()
Tick(94, true)
Load("RGXTravelTimers.lua")
Event("PLAYER_ENTERING_WORLD", false, true)
Equal(addon.hud.time.text, "~1:12 remaining", "UI reload recovers timer")
Tick(168, true)
Equal(addon.hud.time.text, "1:14 elapsed", "expired estimate falls back to elapsed")
Tick(170, false)
Event("PLAYER_CONTROL_GAINED")
Equal(char.flightTimes[10][13], 72, "reload trip does not overwrite")

Select()
Tick(171, true)
Load("RGXTravelTimers.lua")
Event("PLAYER_ENTERING_WORLD", true, false)
Equal(addon.hud.time.text, "0:00 elapsed", "login does not recover stale countdown")
Tick(180, false)
Event("PLAYER_CONTROL_GAINED")
Equal(char.flightTimes[10][13], 72, "login mid-flight never learns a partial trip")

Select()
Tick(181, true)
dead = true
Tick(210, false)
Event("PLAYER_CONTROL_GAINED")
Tick(212, false)
Equal(char.flightTimes[10][13], 72, "death cannot teach a route")

dead = false
to = 11
Select()
Tick(213, true)
Equal(addon.flight.confidence, "calibrated", "unflown route uses our own calibration")
Tick(214, false)
Tick(216, false)

to = 13
connecting = true
char.flightTimes[10][13] = nil
Select()
Tick(216.1, true)
Equal(addon.flight.duration, (3345 + 4222) / char.flightCalibration.pace, "connecting routes sum the client's legs")
Equal(addon.flight.directDistance, nil, "a connecting route cannot calibrate direct-flight pace")
Tick(216.2, false)

to = 11
connecting = false
build = "99999"
Load("RGXTravelTimers.lua")
Event("PLAYER_ENTERING_WORLD", true, false)
Select()
Tick(217, true)
Equal(addon.flight.confidence, "reference", "fallback to faction timing on an unknown build")
Equal(addon.flight.duration, reference[10][11], "do not use another build's geometry or calibration")

local original = addon.flight.duration
Load("RGXTravelTimers.lua")
Event("PLAYER_ENTERING_WORLD", false, true)
Equal(addon.flight.duration, original, "reload preserves a reference countdown")
char.inFlight = { startedAt = now, duration = 60, confidence = "baseline" }
Load("RGXTravelTimers.lua")
Event("PLAYER_ENTERING_WORLD", false, true)
Equal(addon.hud.time.text, "0:00 elapsed", "discard an old bundled estimate after reload")
print(string.format("Flight timers: %d checks passed", checks))
