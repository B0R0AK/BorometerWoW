local _, ns = ...

-- Default debuff element of the boss frames (own debuffs on the left); see AuraElements.lua.
local OF = ns.OwnFramesModule

-- Own debuffs, 2 rows of 6 on the left.
local DEFAULT = { show = true, side = "left", grow = "left", filter = "own", size = 14, perRow = 6, max = 12,
    spacing = 2 }
local function fresh()
    local t = {}
    for k, v in pairs(DEFAULT) do t[k] = v end
    return t
end

-- A fresh copy of the default.
OF.BossAuraDefault = fresh

-- Seeded once per profile (bossAuras marks it done).
function OF.SeedBossAuras(t)
    if t.bossAuras then return end
    t.bossAuras = true
    if type(t.elements) ~= "table" then t.elements = {} end
    if t.elements.debuffs == nil then t.elements.debuffs = fresh() end
end

-- The boss debuff entry; make = create it when missing.
function OF.BossAuraEntry(make) return OF.AuraEntry("boss", "debuffs", make) end

-- Sets a side; a designer x, y is dropped.
function OF.SetBossAuraSide(side) OF.SetAuraSide(OF.BossAuraEntry(true), "debuffs", side) end
