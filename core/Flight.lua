local _, ns = ...
ns.routes = {}
local Flight = {}
ns.Flight = Flight

function Flight.Estimate(learned, baseline, from, to, hops)
    local observed = learned[from] and learned[from][to]
    if type(observed) == "number" and observed >= 1 and observed <= 3600 then
        return observed, "observed"
    end
    local seeded = baseline[from] and baseline[from][to]
    if seeded then return seeded, "baseline" end
    if not hops then return end

    local total = 0
    local previous = from
    for _, nextNode in ipairs(hops) do
        local seconds = baseline[previous] and baseline[previous][nextNode]
        if not seconds then return end
        total = total + seconds
        previous = nextNode
    end
    if previous == to and total > 0 then return total, "multi-hop" end
end

function Flight.FormatTime(seconds)
    seconds = math.max(0, math.floor(seconds))
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end
