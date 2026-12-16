local _, ns = ...
local Flight = {}
ns.Flight = Flight

local function IsDuration(seconds)
    return type(seconds) == "number" and seconds >= 1 and seconds <= 3600
end

function Flight.Estimate(learned, geometry, pace, from, to, hops)
    local observed = learned[from] and learned[from][to]
    if IsDuration(observed) then
        return observed, "observed"
    end
    if not geometry or not hops or type(pace) ~= "number" or not (pace > 0 and pace < math.huge) then
        return
    end

    local distance = 0
    local previous = from
    for _, nextNode in ipairs(hops) do
        local leg = geometry[previous] and geometry[previous][nextNode]
        if not leg then return end
        distance = distance + leg
        previous = nextNode
    end
    local duration = distance / pace
    if previous == to and IsDuration(duration) then return duration, "calibrated" end
end

function Flight.FormatTime(seconds)
    seconds = math.max(0, math.floor(seconds))
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end
