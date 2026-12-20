local _, ns = ...
local Flight = {}
ns.Flight = Flight

local function IsDuration(seconds)
    return type(seconds) == "number" and seconds >= 1 and seconds <= 3600
end

local function IsPace(pace)
    return type(pace) == "number" and pace > 0 and pace < math.huge
end

local function LegDuration(reference, from, to)
    local seconds = reference and reference[from] and reference[from][to]
    if IsDuration(seconds) then return seconds end
end

local function LegDistance(geometry, from, to)
    local distance = geometry and geometry[from] and geometry[from][to]
    if type(distance) == "number" and distance > 0 and distance < math.huge then return distance end
end

-- Derive a conservative first-flight speed from reference timings on known
-- direct paths. The median limits the influence of anomalous timings.
function Flight.ReferencePace(reference, geometry)
    if not reference or not geometry then return end
    local speeds = {}
    for from, legs in pairs(geometry) do
        for to, distance in pairs(legs) do
            local seconds = LegDuration(reference, from, to)
            if seconds and type(distance) == "number" and distance > 0 and distance < math.huge then
                speeds[#speeds + 1] = distance / seconds
            end
        end
    end
    if #speeds < 5 then return end
    table.sort(speeds)
    local middle = math.floor(#speeds / 2)
    if #speeds % 2 == 1 then return speeds[middle + 1] end
    return (speeds[middle] + speeds[middle + 1]) / 2
end

local function SumLegs(from, to, hops, valueForLeg)
    if type(hops) ~= "table" or #hops < 1 then return end
    local total, previous = 0, from
    for _, nextNode in ipairs(hops) do
        local value = valueForLeg(previous, nextNode)
        if not value or nextNode == previous then return end
        total = total + value
        previous = nextNode
    end
    if previous == to then return total end
end

function Flight.Estimate(learned, geometry, pace, from, to, hops, reference, referencePace)
    local observed = learned[from] and learned[from][to]
    if IsDuration(observed) then return observed, "observed" end

    if geometry and IsPace(pace) then
        local distance = SumLegs(from, to, hops, function(a, b)
            return LegDistance(geometry, a, b)
        end)
        local calibrated = distance and distance / pace
        if IsDuration(calibrated) then return calibrated, "calibrated" end
    end

    -- A connecting route can differ from a previously published endpoint
    -- duration; use its actual legs whenever every leg has an estimate.
    local estimated = SumLegs(from, to, hops, function(a, b)
        local seconds = LegDuration(reference, a, b)
        if seconds then return seconds end
        local distance = LegDistance(geometry, a, b)
        local estimate = distance and IsPace(referencePace) and distance / referencePace
        if IsDuration(estimate) then return estimate end
    end)
    if IsDuration(estimated) then return estimated, "reference" end

    -- The endpoint estimate is a fallback if the client cannot identify all
    -- intermediate stops. It is always displayed as approximate.
    local known = LegDuration(reference, from, to)
    if known then return known, "reference" end
end

function Flight.FormatTime(seconds)
    seconds = math.max(0, math.floor(seconds))
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end
