local _, ns = ...

-- Conversion of the old sections "groupdebuffs" / "groupbuffs" into aura elements
-- (AuraModel.lua), once per profile and frame setting (marker groupAuras).
local OF = ns.OwnFramesModule

-- Old defaults: max was the icons per row.
local OLD = {
    debuffs = { enabled = true, size = 20, max = 4, spacing = 2, onlyDispel = false,
        side = "right", timer = false, rows = 1, grow = "down" },
    buffs = { enabled = true, size = 16, max = 5, spacing = 2, onlyMine = true,
        side = "left", timer = false, rows = 1, grow = "down" },
}
local SECTION = { debuffs = "groupdebuffs", buffs = "groupbuffs" }
ns.Config:Register("groupdebuffs", OLD.debuffs)
ns.Config:Register("groupbuffs", OLD.buffs)

local M = {}
OF.GroupAuras = M

local function whole(v, default) return math.max(1, math.floor(tonumber(v) or default)) end

-- One old section as an element entry. Raid tiles: always inside, one row.
function M.FromOld(kind, o, raid)
    local d = OLD[kind]
    o = type(o) == "table" and o or d
    local function v(k) if o[k] ~= nil then return o[k] end return d[k] end
    local per, rows, side = whole(v("max"), d.max), whole(v("rows"), 1), v("side")
    if raid then per, rows, side = math.min(per, 3), 1, "inside" end
    local e = { show = v("enabled") and true or false, size = v("size"), spacing = v("spacing"),
        perRow = per, max = per * rows }
    if v("timer") then e.time = true end
    if kind == "debuffs" then
        e.filter = o.mode or (o.onlyDispel and "mine" or "all")
    else
        e.filter = v("onlyMine") and "own" or "timed"
        if (tonumber(o.maxDur) or 0) > 0 then e.maxDur = o.maxDur end
    end
    if side ~= "left" and side ~= "above" and side ~= "inside" then side = "right" end
    OF.SetAuraSide(e, kind, side)
    if side == "left" or side == "right" then
        if v("grow") == "up" then e.growY = "up" end
        if rows > 1 then e.align = "edge" end
    end
    return e
end

-- Defaults of a group or raid setting.
function OF.GroupAuraDefault(kind, raid) return M.FromOld(kind, OLD[kind], raid) end

-- Seeds once per setting table; an element the designer already had stays.
function OF.SeedGroupAuras(t, raid, old)
    if t.groupAuras then return end
    t.groupAuras = true
    if type(t.elements) ~= "table" then t.elements = {} end
    for kind, section in pairs(SECTION) do
        if t.elements[kind] == nil then
            local o
            if old then o = old[section] else o = ns.Config:Get(section) end
            t.elements[kind] = M.FromOld(kind, o, raid)
        end
    end
end

-- Config migration 3: the party setting and every raid tier of one profile.
function OF.MigrateGroupAuras(p)
    local frames = type(p.ownframes) == "table" and p.ownframes.frames
    if type(frames) ~= "table" then return end
    for k, t in pairs(frames) do
        if type(k) == "string" and type(t) == "table" and (k == "party" or k:find("^raid")) then
            OF.SeedGroupAuras(t, k ~= "party", p)
        end
    end
end

-- Adapters for older callers.
M.RoomAbove = function(key) return OF.AuraRoomAbove(key) end
function M.Apply() OF:Apply() end
