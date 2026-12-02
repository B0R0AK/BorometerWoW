local _, ns = ...

-- Debuffs and buffs on the group and raid frames (wishes 01.12.2026). Until 02.12.2026 this file
-- drew them itself: two Blizzard AuraContainers on every party row and raid member, from the
-- sections "groupdebuffs" and "groupbuffs", beside the designer's aura elements. Now there is one
-- source: the designer elements of the frame setting (AuraModel.lua, AuraElements.lua). What is
-- left here is the way over:
--   the old sections stay registered (their values are read once, never written again);
--   once per profile and frame setting (party, every raid tier) they become the elements
--   debuffs and buffs (Config migration 3 and, for settings made later, FrameConfig; marker
--   groupAuras, like bossAuras: a removed element stays removed);
--   the same conversion gives the defaults of a new tier, a reset and the base profiles.
local OF = ns.OwnFramesModule

-- max was the icons per row; rows and grow (down | up) made a grid. Side "above": a row over the
-- frame or tile, the party column makes room for it (OwnFrames.lua, PlaceInGroup).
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

-- One old section as an element entry, nothing lost:
--   enabled -> show, max -> perRow, max x rows -> max, timer -> time, size, spacing
--   debuffs: mode (or the older onlyDispel) -> filter all | dispellable | mine
--   buffs: onlyMine -> filter own, else timed (permanent buffs were always hidden); maxDur
--   side left | right: beside the frame, one row centred, several from its top (grow up: bottom)
--   side above: over the frame, rows upwards; side inside: debuffs bottom left, buffs top right
-- Raid tiles stood side by side: always inside, one row of three at most.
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

-- The defaults of a group or raid setting (a new entry from the card, a reset in the designer).
function OF.GroupAuraDefault(kind, raid) return M.FromOld(kind, OLD[kind], raid) end

-- Once per profile and setting table (marker groupAuras). From the migration below for every
-- stored profile, and from FrameConfig when a setting is first used (a new raid tier, an imported
-- profile). An element the designer already had stays: it was the one shown (the old rows stepped
-- aside for it). old: the profile's sections; by default those of the profile in use.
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

-- Config migration 3 (Core/Config.lua): the party setting and every raid tier of one stored
-- profile. Settings that do not exist yet are converted when they are first used.
function OF.MigrateGroupAuras(p)
    local frames = type(p.ownframes) == "table" and p.ownframes.frames
    if type(frames) ~= "table" then return end
    for k, t in pairs(frames) do
        if type(k) == "string" and type(t) == "table" and (k == "party" or k:find("^raid")) then
            OF.SeedGroupAuras(t, k ~= "party", p)
        end
    end
end

-- Adapters for the callers of the old drawing path.
M.RoomAbove = function(key) return OF.AuraRoomAbove(key) end
function M.Apply() OF:Apply() end
