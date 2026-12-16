local ns = {}
local function Load(path)
    assert(loadfile(path))("RGXTravelTimers", ns)
end
Load("core/Flight.lua")
Load("data/classic-era.lua")
Load("data/forever.lua")

local checks = 0
local function Equal(actual, expected, label)
    assert(actual == expected, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
    checks = checks + 1
end

local era = ns.routes["classic-era"].Horde
local forever = ns.routes.forever.Horde
Equal(era[10][13], 95, "Era: The Sepulcher to Tarren Mill")
Equal(forever[10][13], 74, "Forever: The Sepulcher to Tarren Mill")
Equal(era[127], nil, "Era excludes post-Cataclysm source IDs")
Equal(forever[127], nil, "Forever excludes post-Cataclysm source IDs")
Equal(ns.Flight.Estimate({}, { [1] = { [2] = 12 }, [2] = { [3] = 23 } }, 1, 3, { 2, 3 }), 35, "all legs present")
Equal(ns.Flight.Estimate({}, { [1] = { [2] = 12 } }, 1, 3, { 2, 3 }), nil, "missing leg")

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
GetTime = function() return now end
UnitOnTaxi = function() return airborne end
UnitIsDeadOrGhost = function() return dead end
UnitFactionGroup = function() return "Horde" end
GetTaxiMapID = function() return 1 end
TaxiNodeGetType = function(slot) return slot == 1 and "CURRENT" or "REACHABLE" end
C_TaxiMap = { GetAllTaxiNodes = function()
    return { { slotIndex = 1, nodeID = 10, name = "The Sepulcher" },
        { slotIndex = 2, nodeID = to, name = "Destination" } }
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
Equal(addon.hud.time.text, "~1:14 remaining (baseline)", "per-flavor countdown")
Tick(74, false)
Equal(addon.hud.visible, false, "HUD hidden immediately on landing")
Equal(char.flightTimes, nil, "wait for landing corroboration")
Event("PLAYER_CONTROL_GAINED")
Equal(char.flightTimes[10][13], 72, "normal landing learns elapsed duration")

Select()
Tick(75, true)
Equal(addon.hud.time.text, "~1:12 remaining (observed)", "character observation takes precedence")
hooks.TaxiRequestEarlyLanding()
Tick(85, false)
Event("PLAYER_CONTROL_GAINED")
Equal(char.flightTimes[10][13], 72, "early landing does not overwrite")

to = 99999
Select()
Tick(88, true)
Tick(93, true)
Equal(addon.hud.time.text, "0:05 elapsed — ETA unknown", "unknown destination uses elapsed time")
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
Equal(addon.hud.time.text, "~1:12 remaining (observed)", "UI reload recovers timer")
Tick(168, true)
Equal(addon.hud.time.text, "1:14 elapsed — estimate expired", "expired estimate falls back to elapsed")
Tick(170, false)
Event("PLAYER_CONTROL_GAINED")
Equal(char.flightTimes[10][13], 72, "reload trip does not overwrite")

Select()
Tick(171, true)
Load("RGXTravelTimers.lua")
Event("PLAYER_ENTERING_WORLD", true, false)
Equal(addon.hud.time.text, "0:00 elapsed — ETA unknown", "login does not recover stale countdown")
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
print(string.format("Flight timers: %d checks passed", checks))
