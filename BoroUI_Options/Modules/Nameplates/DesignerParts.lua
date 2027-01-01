local ns = BoroUI_NS

-- Nameplate designer (Designer.lua): the parts of a plate it knows, the states it can show, and how
-- far a part can be made larger or smaller.
local D = {}
ns.NameplateDesigner = D
local N = ns.Nameplates

D.ELEMENTS = { { key = "health", label = "Lebensbalken" }, { key = "name", label = "Name" }, { key = "level", label = "Stufe" },
    { key = "percent", label = "Lebenstext" }, { key = "kind", label = "Elite-Wort" }, { key = "mark", label = "Raid-Symbol" },
    { key = "cast", label = "Zauberleiste" }, { key = "quest", label = "Quest-Zeichen" },
    { key = "questText", label = "Quest-Fortschritt" }, { key = "focus", label = "Fokus-Zeichen" },
    { key = "execute", label = "Hinrichten-Marke" }, { key = "absorb", label = "Absorbschild" },
    { key = "arrows", label = "Pfeile" }, { key = "loot", label = "Beutezeichen" },
    { key = "threatValue", label = "Aggro-Wert" }, { key = "threatPercent", label = "Aggro in Prozent" }, { key = "combo", label = "Combopunkte" },
    { key = "auras", label = "Debuffs" }, { key = "buffs", label = "Buffs" }, { key = "cc", label = "Kontrollverlust" },
    { key = "defensive", label = "Schutzzauber" } }
D.STATES = { { "normal", "Normal" }, { "target", "Ziel" }, { "cast", "Zaubert" }, { "cut", "Unterbrochen" },
    { "threat", "Aggro" }, { "elite", "Elite" },
    { "boss", "Boss" }, { "quest", "Quest" }, { "focus", "Fokus" }, { "hover", "Maus darüber" }, { "friendly", "Freundlich" } }
-- The states whose means of highlighting show on the card, with their key in the settings.
D.LIGHT = { target = "target", hover = "mouse", focus = "focus" }
-- What "larger" and "smaller" change, with its limits (those of the settings page).
D.STEP = { health = { "height", 2, 24 }, name = { "size", 7, 24 }, level = { "size", 6, 20 }, percent = { "size", 8, 40 },
    kind = { "size", 6, 24 }, mark = { "size", 10, 40 }, cast = { "height", 2, 16 }, quest = { "size", 8, 24 },
    focus = { "size", 4, 16 }, execute = { "at", 5, 50 }, arrows = { "size", 4, 24 }, loot = { "size", 8, 32 },
    threatValue = { "size", 6, 20 }, threatPercent = { "size", 6, 20 }, combo = { "size", 2, 16 }, questText = { "size", 6, 20 },
    auras = { "size", 10, 40 }, buffs = { "size", 10, 40 }, cc = { "size", 10, 48 }, defensive = { "size", 10, 40 } }
D.TEXT = { name = true, level = true, percent = true, kind = true, quest = true, threatValue = true, threatPercent = true, questText = true }
D.AURAS = {}
for _, key in ipairs(N.AURA_GROUPS) do D.AURAS[key] = true end
