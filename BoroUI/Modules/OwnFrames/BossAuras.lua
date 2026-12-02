local _, ns = ...

-- Debuffs beside the boss frames (wish 02.12.2026, template picture "boss": the player's own
-- debuffs in two rows left of each boss). No container of its own: it is the designer's debuff
-- element of the boss setting (AuraElements.lua, one Blizzard AuraContainer per boss frame),
-- given once by default and anchored to a side (entry.side) instead of a fixed x, y. The card
-- "Auren an den Bossen" edits the same entry; the designer can still move it freely (its own
-- x, y then win until a side is chosen again here with "Lage").
local OF = ns.OwnFramesModule

local function px(v) return ("%d\194\160px"):format(v) end

-- The default: own debuffs, 2 rows of 6 at 14 px on the left, filling away from the frame.
local DEFAULT = { show = true, side = "left", grow = "left", filter = "own", size = 14, perRow = 6, max = 12,
    spacing = 2 }
local function fresh()
    local t = {}
    for k, v in pairs(DEFAULT) do t[k] = v end
    return t
end

-- A fresh copy of the default (the designer's reset, code review 02.12.2026).
OF.BossAuraDefault = fresh

-- From FrameConfig("boss"), once per profile (bossAuras marks it done: a removed element stays
-- removed; the switch on the card brings it back).
function OF.SeedBossAuras(t)
    if t.bossAuras then return end
    t.bossAuras = true
    if type(t.elements) ~= "table" then t.elements = {} end
    if t.elements.debuffs == nil then t.elements.debuffs = fresh() end
end

-- The boss debuff entry; make = create it (with the defaults) when it is missing.
function OF.BossAuraEntry(make)
    local o = OF.FrameConfig("boss")
    local els = type(o.elements) == "table" and o.elements or nil
    local e = els and els.debuffs
    if type(e) == "table" or not make then return type(e) == "table" and e or nil end
    if not els then
        els = {}
        o.elements = els
    end
    e = fresh()
    els.debuffs = e
    return e
end

-- A side beside the frame: the place follows the frame again (a designer x, y is dropped).
function OF.SetBossAuraSide(side)
    local e = OF.BossAuraEntry(true)
    e.side, e.grow, e.x, e.y = side, side == "left" and "left" or "right", nil, nil
end

function OF.BuildBossAuraOptions(s, f)
    local UI = ns.UI
    local value = OF.AuraValue
    local function apply() OF:Apply() s.refresh() end
    local function get(field) return function() return value(OF.BossAuraEntry(), "debuffs", field) end end
    local function set(field) return function(v) OF.BossAuraEntry(true)[field] = v end end
    local function rows() return OF.AuraRows(OF.BossAuraEntry(), "debuffs") end

    s.section("Auren an den Bossen", "Deine Debuffs neben jedem Bossfenster, in Reihen; im Designer frei setzbar")
    s.check("Debuffs an den Bossen zeigen", function()
        local e = OF.BossAuraEntry()
        return e ~= nil and e.show ~= false
    end, set("show"), apply)
    s.row("Welche", UI.Choice(f, { { "own", "Von mir" }, { "all", "Alle" } }, get("filter"), set("filter"), apply))
    s.row("Symbolgröße", UI.Stepper(f, get("size"), set("size"), 10, 40, 1, px, apply))
    -- Icons per row and rows; the count is both together.
    s.row("Je Reihe", UI.Stepper(f, get("perRow"), function(v)
        local r = rows()
        local e = OF.BossAuraEntry(true)
        e.perRow, e.max = v, v * r
    end, 1, 12, 1, tostring, apply))
    s.row("Reihen", UI.Stepper(f, rows, function(v)
        local e = OF.BossAuraEntry(true)
        e.max = v * value(e, "debuffs", "perRow")
    end, 1, 4, 1, tostring, apply))
    s.row("Lage", UI.Choice(f, { { "left", "Links" }, { "right", "Rechts" } }, function()
        local e = OF.BossAuraEntry()
        return e and e.side or (e and e.x and "free") or "left"
    end, OF.SetBossAuraSide, apply))
    s.row("Reihen wachsen", UI.Choice(f, { { "down", "Nach unten" }, { "up", "Nach oben" } }, function()
        local e = OF.BossAuraEntry()
        return e and e.growY or "down"
    end, set("growY"), apply))
    s.check("Restzeit auf den Symbolen", function() return value(OF.BossAuraEntry(), "debuffs", "time") and true or false end,
        set("time"), apply)
    s.note("Blizzard zeigt die Auren der Bosse auch im Kampf, BoroUI gibt nur Form und Ort vor. Im Designer (Fenster „Boss“) lässt sich der Block frei ziehen und filtern; „Lage“ setzt ihn wieder neben das Fenster.")
end
