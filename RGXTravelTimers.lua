local _, ns = ...
local RGX = _G.RGXFramework
if not RGX or type(RGX.RequireContract) ~= "function" then
    error("RGX Travel Timers requires RGX-Framework 2.28.7 or newer.", 0)
end
RGX:RequireContract("RGXTravelTimers", 1, "2.28.7")

local Flight = ns.Flight
local flavor = RGX.isForever and "forever" or RGX.isClassicEra and "classic-era"
local debugIcon = "Interface\\AddOns\\RGX-Framework\\media\\debug.tga"
local landingWindow = 1

local function Debug(self, text)
    if self.db.debugEnabled and self.db.debugFlight then self:Print(text) end
end

local function CaptureTaxiMap(self)
    self.taxiMap = nil
    if not C_TaxiMap or not C_TaxiMap.GetAllTaxiNodes or not GetTaxiMapID then return end
    local mapID = GetTaxiMapID()
    if not mapID then return end
    local map = { slots = {} }
    for _, node in ipairs(C_TaxiMap.GetAllTaxiNodes(mapID) or {}) do
        local slot = node.slotIndex
        if slot and node.nodeID then
            map.slots[slot] = { id = node.nodeID, name = node.name or TaxiNodeName(slot) }
            if TaxiNodeGetType(slot) == "CURRENT" then map.source = node.nodeID end
        end
    end
    self.taxiMap = map
end

local function GetHops(map, slot)
    if not GetNumRoutes or not TaxiGetNodeSlot then return end
    local count = GetNumRoutes(slot)
    if not count or count < 2 or count > 20 then return end
    local destinations = {}
    for index = 2, count do
        local node = map.slots[TaxiGetNodeSlot(slot, index, true)]
        if not node then return end
        destinations[#destinations + 1] = node.id
    end
    destinations[#destinations + 1] = map.slots[slot].id
    return destinations
end

local function RouteSelected(self, slot)
    if not self.inWorld or self.flight then return end
    self.selection = nil
    local now = GetTime()
    local map = self.taxiMap
    if not map or (map.closedAt and now - map.closedAt > 0.5) then return end
    local destination = map.slots[slot]
    if not map.source or not destination or map.source == destination.id then return end

    local baseline = ns.routes[flavor][UnitFactionGroup("player")] or {}
    local duration, confidence = Flight.Estimate(self.db.char.flightTimes or {},
        baseline, map.source, destination.id)
    if not duration then
        duration, confidence = Flight.Estimate({}, baseline, map.source, destination.id, GetHops(map, slot))
    end
    self.selection = {
        selectedAt = now, from = map.source, to = destination.id,
        destination = destination.name, duration = duration, confidence = confidence,
    }
    Debug(self, "Taxi selection recorded; waiting for takeoff.")
    self.taxiMap = nil
end

local function ClearFlight(self)
    self.flight = nil
    self.db.char.inFlight = nil
end

local function FinishFlight(self, now)
    local flight = self.flight
    local elapsed = flight.offTaxiAt - flight.startedAt
    if not flight.interrupted and flight.from and flight.to
        and flight.controlAt and math.abs(flight.controlAt - flight.offTaxiAt) <= landingWindow
        and elapsed >= 1 and elapsed <= 3600 and not UnitIsDeadOrGhost("player") then
        local learned = self.db.char.flightTimes or {}
        learned[flight.from] = learned[flight.from] or {}
        learned[flight.from][flight.to] = elapsed
        self.db.char.flightTimes = learned
        Debug(self, "Normal landing recorded: " .. Flight.FormatTime(elapsed) .. ".")
        ClearFlight(self)
    elseif flight.interrupted or now - flight.offTaxiAt > landingWindow then
        Debug(self, "Flight ended without a confirmed normal landing.")
        ClearFlight(self)
    end
end

local function UpdateFlight(self, now, airborne)
    if self.selection and now - self.selection.selectedAt > 5 then self.selection = nil end
    if airborne then
        if self.flight and self.flight.offTaxiAt then
            self.flight.offTaxiAt = nil
            self.flight.controlAt = nil
            self.flight.interrupted = true
        elseif not self.flight then
            self.flight = self.selection or {}
            self.flight.startedAt = now
            self.selection = nil
            self.db.char.inFlight = self.flight
            Debug(self, "Takeoff confirmed.")
        end
    elseif self.flight then
        self.flight.offTaxiAt = self.flight.offTaxiAt or now
        FinishFlight(self, now)
    end
end

local function UpdateHUD(self)
    if not self.inWorld then return end
    local now = GetTime()
    local airborne = UnitOnTaxi("player") == true
    UpdateFlight(self, now, airborne)
    local hud = self.hud
    if not airborne or not self.db.enabled then
        hud:Hide()
        return
    end
    local flight = self.flight
    local elapsed = now - flight.startedAt
    local remaining = flight.duration and flight.duration - elapsed
    hud.title:SetText(flight.destination or "Flight path")
    hud.bar:SetShown(remaining ~= nil and remaining > 0)
    if remaining and remaining > 0 then
        hud.bar:SetMinMaxValues(0, flight.duration)
        hud.bar:SetValue(elapsed)
        hud.time:SetText("~" .. Flight.FormatTime(math.ceil(remaining)) .. " remaining (" .. flight.confidence .. ")")
    else
        hud.time:SetText(Flight.FormatTime(elapsed) .. " elapsed — "
            .. (flight.duration and "estimate expired" or "ETA unknown"))
    end
    hud:Show()
end

local function EnterWorld(self, _, reloading)
    if not self.hud then return end
    if not self.enteredWorld then
        local saved = self.db.char.inFlight
        local now = GetTime()
        if reloading == true and UnitOnTaxi("player") and type(saved) == "table"
            and type(saved.startedAt) == "number" and saved.startedAt <= now
            and now - saved.startedAt <= 3600 and not saved.offTaxiAt then
            self.flight = saved
            -- Reload time is not independently measured; never learn from this trip.
            saved.interrupted = true
            Debug(self, "Airborne timer recovered after UI reload.")
        else
            ClearFlight(self)
        end
    elseif self.flight then
        ClearFlight(self)
    end
    self.enteredWorld = true
    self.inWorld = true
    UpdateHUD(self)
end

local function LeaveWorld(self)
    self.inWorld = false
    self.selection = nil
    self.taxiMap = nil
    if self.hud then self.hud:Hide() end
end

local function PlaceHUD(self)
    self.hud:ClearAllPoints()
    self.hud:SetPoint("CENTER", UIParent, "CENTER", self.db.hudX, self.db.hudY)
end

local function CreateHUD(self)
    local design = RGX:GetDesign()
    local hud = self.brand:Build(function()
        return design:CreateFrame(UIParent, { width = 310, height = 64 })
    end)
    hud:SetClampedToScreen(true)
    hud:SetMovable(true)
    hud:EnableMouse(true)
    hud:RegisterForDrag("LeftButton")
    hud:SetScript("OnDragStart", function()
        if not self.db.lockHUD then hud:StartMoving() end
    end)
    hud:SetScript("OnDragStop", function()
        hud:StopMovingOrSizing()
        local x, y = hud:GetCenter()
        local parentX, parentY = UIParent:GetCenter()
        self.db.hudX, self.db.hudY = x - parentX, y - parentY
        PlaceHUD(self)
    end)
    hud.title = hud:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hud.title:SetPoint("TOPLEFT", 12, -9)
    hud.title:SetPoint("TOPRIGHT", -12, -9)
    hud.title:SetWordWrap(false)
    hud.time = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hud.time:SetPoint("TOP", hud.title, "BOTTOM", 0, -5)
    hud.bar = CreateFrame("StatusBar", nil, hud)
    hud.bar:SetPoint("BOTTOMLEFT", 12, 10)
    hud.bar:SetPoint("BOTTOMRIGHT", -12, 10)
    hud.bar:SetHeight(6)
    hud.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    local function Paint()
        hud.bar:SetStatusBarColor(self.brand:Color("primary"))
        local colors = self.brand:Colors()
        hud:SetPanelColor(colors.surface, colors.border)
    end
    self.brand:OnChange(Paint)
    Paint()
    self.hud = hud
    PlaceHUD(self)
    hud:Hide()
end

local function ConfigureDebug(self)
    local panel = self.panel
    local debugTab = panel:AddTab({
        text = "Debug",
        content = function(frame)
            RGX:GetUI():CreateDebugPage(frame, {
                icon = debugIcon, state = self.db, masterKey = "debugEnabled",
                scopes = {
                    { key = "debugFlight", label = "Flight paths", default = false,
                        description = "Show taxi selection, takeoff and landing decisions." },
                },
            })
            frame:SetContentHeight(174)
        end,
    })
    local tabArea = panel.tabs[1]:GetParent()
    tabArea:SetHeight(1)
    for _, tab in ipairs(panel.tabs) do tab:Hide() end
    panel.headerActionButton:SetScript("OnClick", function()
        panel:SelectTab(panel._activeTab == debugTab and 1 or debugTab)
    end)
end

local function Initialize(self)
    ConfigureDebug(self)
    if not flavor or not UnitOnTaxi then return end
    CreateHUD(self)
    RGX:Hook(_G, "TakeTaxiNode", function(slot) RouteSelected(self, slot) end)
    self.canDetectEarlyLanding = RGX:Hook(_G, "TaxiRequestEarlyLanding", function()
        if self.flight then self.flight.interrupted = true end
    end)
end

RGXAddon "RGXTravelTimers" {
    title = "RGX Travel Timers",
    brand = "8B1538",
    slash = "rtt",
    minimap = true,
    welcome = "loaded — /rtt for options",
    db = { enabled = true, lockHUD = false, hudX = 0, hudY = 180, debugEnabled = false, debugFlight = false },
    options = {
        General = {
            { page = "Travel", grid = 2, cards = {
                { card = "Flight paths", controls = {
                    { toggle = "enabled", label = "Show flight timer" },
                    { toggle = "lockHUD", label = "Lock timer position" },
                } },
            } },
        },
    },
    on = {
        TAXIMAP_OPENED = function(self) if self.hud then CaptureTaxiMap(self) end end,
        TAXIMAP_CLOSED = function(self)
            if self.taxiMap then self.taxiMap.closedAt = GetTime() end
        end,
        PLAYER_ENTERING_WORLD = EnterWorld,
        PLAYER_LEAVING_WORLD = LeaveWorld,
        PLAYER_CONTROL_GAINED = function(self)
            if self.inWorld and self.flight then
                if not self.canDetectEarlyLanding then self.flight.interrupted = true end
                self.flight.controlAt = GetTime()
                UpdateHUD(self)
            end
        end,
    },
    every = { travel = { 0.2, UpdateHUD } },
    onInit = Initialize,
}
