local _, ns = ...

-- One model for the buffs and debuffs of every BoroUI unit frame (02.12.2026): the entries
-- ownframes.frames[<setting>].elements.debuffs / .buffs. The designer, the settings cards
-- (AuraOptions.lua) and the containers (AuraElements.lua) all read these entries and nothing else;
-- the group, the raid tiers and the bosses get theirs once per profile (GroupAuras.lua,
-- BossAuras.lua). Pure functions on plain settings: no frames, no aura data.
--   show            false = off (no container is built or kept bound)
--   size, spacing   icon size and gap
--   perRow, max     icons per row and in total; the rows follow (max / perRow)
--   filter          debuffs: all | dispellable | mine | own; buffs: all | own | timed
--   maxDur          buffs: longest duration shown, in seconds
--   grow, growY     right | left and down (nil) | up: where the block fills from
--   side            left | right | above | inside: the block follows the frame's size
--   align           "edge" with side left | right: from the frame's top (bottom when growing up)
--                   instead of centred on its height
--   x, y            a free place from the designer; wins over side
--   time            remaining time on the icons
--   only, without   spell lists
local OF = ns.OwnFramesModule

OF.AURA_ELEMENTS = {
    { key = "debuffs", label = "Debuffs" },
    { key = "buffs", label = "Buffs" },
}
OF.AURA_FILTERS = {
    debuffs = { { "all", "Alle" }, { "dispellable", "Entfernbare" }, { "mine", "Meine Klasse" }, { "own", "Von mir" } },
    buffs = { { "all", "Alle" }, { "own", "Von mir" }, { "timed", "Mit Dauer" } },
}
OF.AURA_GROW = { { "right", "Nach rechts" }, { "left", "Nach links" } }
-- A grid of several rows (wish 02.12.2026): the horizontal direction (grow) and the vertical one
-- (growY, "down" by default) as one choice.
OF.AURA_GROW_GRID = { { "right", "Nach rechts, unten" }, { "left", "Nach links, unten" },
    { "right_up", "Nach rechts, oben" }, { "left_up", "Nach links, oben" } }
OF.AURA_SIDES = { { "right", "Rechts" }, { "left", "Links" }, { "inside", "Innen" }, { "above", "Oben" } }

-- Defaults: debuffs under the frame on the left, buffs under them.
local DEF = { debuffs = { size = 20, max = 6, perRow = 6, filter = "all" },
    buffs = { size = 16, max = 8, perRow = 8, filter = "own" },
    -- Private auras (PrivateAuras.lua): in the middle of the frame, like Blizzard's raid frames.
    private = { size = 24, max = 2, perRow = 2 } }
function OF.AuraDefault(key, w, h)
    local d = DEF[key]
    if key == "private" then
        local bw = d.max * (d.size + 2)
        return math.floor((w - bw) / 2 + 0.5), -math.floor((h - d.size) / 2 + 0.5), d.size, d.max, d.perRow
    end
    local y = key == "debuffs" and -(h + 4) or -(h + 4 + DEF.debuffs.size + 4)
    return 0, y, d.size, d.max, d.perRow
end

local function value(e, key, field)
    if type(e) == "table" and e[field] ~= nil then return e[field] end
    return DEF[key][field]
end
OF.AuraValue = value

-- Rows of an element: as many as its count needs at its icons per row.
local function rowsOf(e, key)
    return math.max(1, math.ceil(value(e, key, "max") / math.max(1, value(e, key, "perRow"))))
end
OF.AuraRows = rowsOf

-- Width of the block, height of its icons, height of its holder (one gap more).
local function block(e, key)
    local sz, per, sp = value(e, key, "size"), math.max(1, value(e, key, "perRow")), value(e, key, "spacing") or 2
    local rows = rowsOf(e, key)
    return per * (sz + sp), rows * (sz + sp) - sp, rows * (sz + sp)
end
OF.AuraBlock = block

-- An element that shows and follows a side (no free place).
local function onSide(e, side)
    return type(e) == "table" and e.show ~= false and not e.x and e.side == side
end

-- Where an element sits (frame units from the frame's top left, the top left of its holder):
-- its own x, y (designer), else on a side of the frame, else the default under the frame.
-- els: the frame's elements; buffs on the same side as the debuffs sit after (above: over) them.
function OF.AuraPlace(key, e, w, h, els)
    if type(e) == "table" and e.x then return e.x, e.y or 0 end
    local side = type(e) == "table" and e.side
    if not side then return OF.AuraDefault(key, w, h) end
    local blockW, blockH, holderH = block(e, key)
    local left, up = e.grow == "left", e.growY == "up"
    local d = key == "buffs" and type(els) == "table" and els.debuffs
    local stacked = d and onSide(d, side)
    if side == "left" or side == "right" then
        local off = tonumber(e.gap) or 4
        if stacked then off = off + block(d, "debuffs") + 4 end
        local y
        if e.align == "edge" then
            y = up and (holderH - h) or 0
        else
            y = -math.floor((h - blockH) / 2 + 0.5)
        end
        if side == "left" then return -(off + blockW), y end
        return w + off, y
    elseif side == "above" then
        local lift = 2
        if stacked then lift = lift + select(2, block(d, "debuffs")) + 2 end
        return left and (w - blockW) or 0, lift + holderH
    elseif side == "inside" then
        -- The corner the block fills from: debuffs bottom left, buffs top right by default.
        return left and (w - 3 - blockW) or 3, up and (3 + holderH - h) or -3
    end
    return OF.AuraDefault(key, w, h)
end

-- A side for an element: the place follows the frame again (a designer x, y is dropped) and the
-- block fills away from the frame, or from its usual corner inside.
function OF.SetAuraSide(e, key, side)
    e.side, e.x, e.y = side, nil, nil
    if side == "left" or side == "right" then
        e.grow = side
    elseif side == "above" then
        e.grow, e.growY = "right", "up"
    elseif side == "inside" then
        if key == "debuffs" then e.grow, e.growY = "right", "up" else e.grow, e.growY = "left", nil end
    end
end

-- The aura entry of a frame setting; make = a table to fill when it is missing (the caller's
-- defaults, see OF.AuraFresh).
function OF.AuraEntry(frameKey, key, make)
    local o = OF.FrameConfig(frameKey)
    local els = type(o.elements) == "table" and o.elements or nil
    local e = els and els[key]
    if type(e) == "table" then return e end
    if not make then return nil end
    if not els then
        els = {}
        o.elements = els
    end
    e = OF.AuraFresh(frameKey, key)
    els[key] = e
    return e
end

-- What a frame gets when an element is switched on or reset: the bosses and the group have their
-- own defaults (BossAuras.lua, GroupAuras.lua), the others the element's.
function OF.AuraFresh(frameKey, key)
    if frameKey:find("^boss") and key == "debuffs" and OF.BossAuraDefault then return OF.BossAuraDefault() end
    if OF.IsGroupKey(frameKey) and OF.GroupAuraDefault then return OF.GroupAuraDefault(key, frameKey:find("^raid") ~= nil) end
    return { show = true }
end
-- Frames whose aura elements come back with their defaults on a reset in the designer.
function OF.AuraHasDefault(frameKey, key)
    if frameKey:find("^boss") then return key == "debuffs" end
    return OF.IsGroupKey(frameKey)
end

-- Room a party row needs above it for the blocks on the side "above" (PlaceInGroup).
function OF.AuraRoomAbove(frameKey)
    local els = OF.FrameConfig(frameKey).elements
    if type(els) ~= "table" then return 0 end
    local room = 0
    for _, el in ipairs(OF.AURA_ELEMENTS) do
        local e = els[el.key]
        if onSide(e, "above") then room = room + select(2, block(e, el.key)) + 2 end
    end
    return room
end
