local _, ns = ...

-- The kept fights, per character and outside the profiles:
-- BorometerDB.fightReports[character][enemy] = { name, heal, last, fights = { oldest, ..., newest } }.
-- Only the player's own numbers; no name of another player.
local M = ns.FightReport
local S = { FIGHTS = 30, FOES = 60, AVERAGE = 5 }
M.Store = S

local function foes(make)
    local all = BorometerDB.fightReports
    if not all then
        if not make then return {} end
        all = {}
        BorometerDB.fightReports = all
    end
    if make then all[ns.charKey] = all[ns.charKey] or {} end
    return all[ns.charKey] or {}
end

-- Every enemy with its key, the one fought last first.
function S.Foes()
    local out = {}
    for key, foe in pairs(foes()) do out[#out + 1] = { key = key, foe = foe } end
    table.sort(out, function(a, b)
        if a.foe.last ~= b.foe.last then return a.foe.last > b.foe.last end
        return a.key < b.key
    end)
    return out
end
function S.Get(key) return foes()[key] end

-- Keeps a report; the oldest fights and enemies make room.
function S.Add(report)
    if not report.key then return end
    local all = foes(true)
    local foe = all[report.key] or { name = report.name, fights = {} }
    all[report.key] = foe
    if report.known then foe.name = report.name end
    report.name = foe.name
    foe.heal, foe.last = report.heal or nil, report.fight.at
    foe.fights[#foe.fights + 1] = report.fight
    while #foe.fights > S.FIGHTS do table.remove(foe.fights, 1) end
    local list = S.Foes()
    for i = #list, S.FOES + 1, -1 do all[list[i].key] = nil end
end

function S.Clear()
    if BorometerDB.fightReports then BorometerDB.fightReports[ns.charKey] = nil end
end

-- A kept fight as the card wants it.
function S.Report(key, i)
    local foe = foes()[key]
    return { key = key, name = foe.name, heal = foe.heal or false, fight = foe.fights[i] }
end
function S.Newest()
    local first = S.Foes()[1]
    return first and S.Report(first.key, #first.foe.fights) or nil
end

function S.Best(foe)
    local best
    for _, f in ipairs(foe.fights) do
        if not best or f.ps > best.ps then best = f end
    end
    return best
end

-- What a report is compared with: the fight before, the best one, and per spell the average per second
-- of the last fights before that had it. Nil for the first fight against this enemy.
function S.Compare(report)
    local foe, at = report.key and foes()[report.key], nil
    for i, f in ipairs(foe and foe.fights or {}) do
        if f == report.fight then at = i end
    end
    if not at or at < 2 then return nil end
    local sum, count = {}, {}
    for i = math.max(1, at - S.AVERAGE), at - 1 do
        local f = foe.fights[i]
        for _, s in ipairs(f.spells) do
            sum[s[1]], count[s[1]] = (sum[s[1]] or 0) + s[2] / f.len, (count[s[1]] or 0) + 1
        end
    end
    for id, n in pairs(count) do sum[id] = sum[id] / n end
    return { before = foe.fights[at - 1], best = S.Best(foe), spells = sum, fights = math.min(S.AVERAGE, at - 1) }
end
