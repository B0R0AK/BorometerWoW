local _, ns = ...

-- Model of the aura entries (ownframes.frames[<setting>].elements.debuffs / .buffs).
-- Pure functions on plain settings: no frames, no aura data.
--   show, size, spacing, perRow, max, filter, maxDur, grow, growY, side, align, x, y, time,
--   more (further filters shown as well, { name = true }), hide (filters taken out of the block, { name = true }), only, without, sort, reverse, ownSize, count, swipe, tipCombat, cancel, mouse
local OF = ns.OwnFramesModule

OF.AURA_ELEMENTS = {
    { key = "debuffs", label = "Debuffs" },
    { key = "buffs", label = "Buffs" },
}
OF.AURA_FILTERS = {
    debuffs = { { "all", "Alle" }, { "dispellable", "Entfernbare" }, { "mine", "Von mir entfernbar" }, { "own", "Von mir" },
        { "groupdispel", "Von der Gruppe entfernbar" }, { "cc", "Kontrollverlust" }, { "boss", "Boss-Auren" } },
    buffs = { { "all", "Alle" }, { "own", "Von mir, mit Dauer" }, { "timed", "Mit Dauer" },
        { "hots", "Meine Heilungen über Zeit" }, { "defensive", "Große Verteidigung" },
        { "external", "Verteidigung von anderen" }, { "important", "Wichtige" }, { "stealable", "Raubbare" },
        { "canapply", "Die ich wirken kann" } },
}
-- One plain sentence per filter: what it shows and who it is for.
OF.AURA_FILTER_HELP = {
    debuffs = {
        all = "Jeder Debuff auf dem Spieler. Zeigt nichts zu wenig, wird aber schnell voll.",
        dispellable = "Magie, Fluch, Gift, Krankheit und Blutung: alles, was irgendeine Klasse entfernen kann.",
        mine = "Nur was du mit deiner Klasse entfernen kannst. Für Heiler meist die beste Wahl.",
        own = "Debuffs von dir oder deinem Begleiter. Sinnvoll an Gegnern: deine Schadenszauber über Zeit.",
        groupdispel = "Was ein Spieler entfernen kann, auch wenn du selbst es nicht kannst.",
        cc = "Betäubung, Furcht, Verwandlung und Ähnliches: der Spieler kann gerade nicht handeln.",
        boss = "Debuffs, die ein Boss gewirkt hat. Meist die, auf die es im Kampf ankommt.",
    },
    buffs = {
        all = "Jeder Buff, auch dauerhafte wie Haltungen oder Essen. Wird schnell voll.",
        own = "Buffs von dir oder deinem Begleiter, die ablaufen. Dauerhafte fehlen.",
        timed = "Alle Buffs, die ablaufen, egal von wem. Dauerhafte fehlen.",
        hots = "Deine Buffs, die Blizzards Raidfenster im Kampf zeigt: vor allem Heilungen über Zeit.",
        defensive = "Starke eigene Schutzzauber des Spielers, z. B. Schildwall oder Eisblock.",
        external = "Schutzzauber, die ein anderer auf den Spieler gewirkt hat, z. B. Schmerzunterdrückung.",
        important = "Was Blizzard selbst als wichtig markiert hat. Die Liste pflegt Blizzard.",
        stealable = "Buffs, die sich stehlen oder bannen lassen. Sinnvoll an Gegnern.",
        canapply = "Buffs, die deine Klasse selbst verteilen kann, z. B. dein Gruppenbuff.",
    },
}
-- Suggestions: one click ticks these filters.
OF.AURA_PRESETS = {
    debuffs = { { "Heiler", { "mine", "boss" } }, { "Das Wichtige", { "dispellable", "cc", "boss" } }, { "Alles", { "all" } } },
    buffs = { { "Heiler", { "hots", "defensive", "external" } }, { "Nur Schutz", { "defensive", "external" } },
        { "Alles mit Dauer", { "timed" } } },
}
-- Order of the icons; "auto" is Blizzard's unit frame order for debuffs, time left for buffs.
OF.AURA_SORTS = { { "auto", "Standard" }, { "time", "Nach Restzeit" }, { "name", "Nach Name" },
    { "blizzard", "Wie Blizzard" } }
-- What the mouse does on an icon.
OF.AURA_MOUSE = { { "full", "Tooltip und Klick" }, { "tip", "Nur Tooltip, Klicks gehen durch" },
    { "none", "Keine Maus" } }
-- Text of the size of larger own debuffs (0 = off).
function OF.AuraOwnText(v) return v <= 0 and ns.L("Aus") or ns.Theme.Px(v) end
OF.AURA_GROW = { { "right", "Nach rechts" }, { "left", "Nach links" } }
-- Grid directions: horizontal (grow) and vertical (growY) as one choice.
OF.AURA_GROW_GRID = { { "right", "Nach rechts, unten" }, { "left", "Nach links, unten" },
    { "right_up", "Nach rechts, oben" }, { "left_up", "Nach links, oben" } }
-- The designer's list: a free place first.
OF.AURA_SIDES_FREE = { { "free", "Frei platziert" }, { "right", "Rechts vom Fenster" }, { "left", "Links vom Fenster" },
    { "inside", "Im Fenster" }, { "above", "Über dem Fenster" } }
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

-- A filter that holds another one: with both ticked, the smaller one is left out.
local HOLDS = {
    debuffs = { dispellable = { mine = true, groupdispel = true }, groupdispel = { mine = true } },
    buffs = { timed = { own = true, hots = true }, own = { hots = true } },
}
OF.AURA_HOLDS = HOLDS
-- Filters the entry takes out of its block (e.hide) as a set.
local function hiddenSet(e)
    local out = {}
    local hide = type(e) == "table" and type(e.hide) == "table" and e.hide or nil
    for name, yes in pairs(hide or {}) do if yes and name ~= "all" then out[name] = true end end
    return out
end
OF.AuraHiddenSet = hiddenSet
-- The same in the order of the list.
function OF.AuraHiddenList(key, e)
    local set, list = hiddenSet(e), {}
    for _, choice in ipairs(OF.AURA_FILTERS[key]) do
        if set[choice[1]] then list[#list + 1] = choice[1] end
    end
    return list
end
-- Main filter and further filters of an entry; a hidden filter does not show.
local function shown(key, e)
    local main, hide = value(e, key, "filter"), hiddenSet(e)
    local more = type(e) == "table" and type(e.more) == "table" and e.more or nil
    if not next(hide) then return main, more end
    local rest
    for name, yes in pairs(more or {}) do
        if yes and not hide[name] then
            rest = rest or {}
            rest[name] = true
        end
    end
    -- A hidden main filter hands over to the next shown one, else to "all".
    if hide[main] then
        main = "all"
        for _, choice in ipairs(OF.AURA_FILTERS[key]) do
            if rest and rest[choice[1]] and main == "all" then main = choice[1] end
        end
    end
    return main, rest
end
-- Every ticked filter of an entry as a set, also the ones another filter holds.
function OF.AuraFilterSet(key, e)
    local main, more = shown(key, e)
    more = more or {}
    if main == "all" or more.all then return { all = true } end
    local set = { [main] = true }
    for name, yes in pairs(more) do if yes then set[name] = true end end
    return set
end
-- Stores a set of filters: the first of the list is the main filter, the others go to "more".
-- hide: the set of hidden filters; without it the stored one stays. A shown filter is never hidden.
function OF.SetAuraFilters(key, e, set, hide)
    local main
    hide = hide or hiddenSet(e)
    e.more, e.hide = nil, nil
    for _, choice in ipairs(OF.AURA_FILTERS[key]) do
        local name = choice[1]
        if set[name] and name ~= "all" and not set.all then
            if main then
                e.more = e.more or {}
                e.more[name] = true
            else
                main = name
            end
        elseif hide[name] and name ~= "all" then
            e.hide = e.hide or {}
            e.hide[name] = true
        end
    end
    e.filter = main or "all"
end
-- Filters of an entry in the order of the list: its main filter and the ones in "more".
function OF.AuraFilterList(key, e)
    local main, more = shown(key, e)
    if main == "all" or not more or more.all then return { more and more.all and "all" or main } end
    local on = { [main] = true }
    for name, yes in pairs(more) do if yes then on[name] = true end end
    local list = {}
    for _, choice in ipairs(OF.AURA_FILTERS[key]) do
        local name, held = choice[1], false
        for big, small in pairs(HOLDS[key]) do
            if on[big] and small[name] then held = true end
        end
        if on[name] and not held then list[#list + 1] = name end
    end
    return list
end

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

-- Place of an element (frame units from the frame's top left): own x, y, else a side, else default.
-- g: the frame's geometry; inside a slanted frame the block keeps off the cut corners.
function OF.AuraPlace(key, e, w, h, els, g)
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
        if g and (g.party or g.stack and g.list) then return OF.Slant.AuraPlace(key, g, blockW, blockH, holderH - blockH, left, up) end
        local cut = g and g.cell and g.lean or 0
        -- The corner the block fills from: debuffs bottom left, buffs top right by default.
        return left and (w - 3 - cut - blockW) or 3 + cut, up and (3 + holderH - h) or -3
    end
    return OF.AuraDefault(key, w, h)
end

-- Sets a side: a designer x, y is dropped, the block fills away from the frame.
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

-- Aura entry of a frame setting; make = table to fill when missing.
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

-- Defaults for an element switched on or reset.
function OF.AuraFresh(frameKey, key)
    if frameKey:find("^boss") and key == "debuffs" and OF.BossAuraDefault then return OF.BossAuraDefault() end
    if OF.IsGroupKey(frameKey) and OF.GroupAuraDefault then return OF.GroupAuraDefault(key, frameKey:find("^raid") ~= nil) end
    return { show = true }
end
-- Frames whose aura elements come back with defaults on a designer reset.
function OF.AuraHasDefault(frameKey, key)
    if frameKey:find("^boss") then return key == "debuffs" end
    return OF.IsGroupKey(frameKey)
end

-- Room a party row needs above it for blocks on the side "above".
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
