local _, ns = ...

-- Debuffs beside the boss frames (wish 02.12.2026, template picture "boss": the player's own
-- debuffs in two rows left of each boss). No container of its own: it is the designer's debuff
-- element of the boss setting (AuraElements.lua, one Blizzard AuraContainer per boss frame),
-- given once by default and anchored to a side (entry.side) instead of a fixed x, y. The card
-- "Auren an den Bossen" edits the same entry; the designer can still move it freely (its own
-- x, y then win until a side is chosen again there with "Seite"). The card is AuraOptions.lua's.
local OF = ns.OwnFramesModule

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
function OF.BossAuraEntry(make) return OF.AuraEntry("boss", "debuffs", make) end

-- A side beside the frame: the place follows the frame again (a designer x, y is dropped).
function OF.SetBossAuraSide(side) OF.SetAuraSide(OF.BossAuraEntry(true), "debuffs", side) end
