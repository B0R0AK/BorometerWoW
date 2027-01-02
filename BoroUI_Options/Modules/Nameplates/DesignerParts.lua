local ns = BoroUI_NS

-- The picture of the page "Namensplaketten" (Designer.lua): the parts of a plate, the states it can
-- show, how far a part can be made larger or smaller, and the words the search finds a part by.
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
-- The rows of the page that belong to a state: a section, and what its picker "Hervorhebung für" shows.
D.LIGHT = { target = "target", hover = "mouse", focus = "focus" }
D.SECTION = { target = "Hervorhebung", hover = "Hervorhebung", focus = "Hervorhebung", threat = "Bedrohung",
    friendly = "Freundlich und neutral" }
-- What "larger" and "smaller" change, with its limits (those of the settings page).
D.STEP = { health = { "height", 2, 24 }, name = { "size", 7, 24 }, level = { "size", 6, 20 }, percent = { "size", 8, 40 },
    kind = { "size", 6, 24 }, mark = { "size", 10, 40 }, cast = { "height", 2, 16 }, quest = { "size", 8, 24 },
    focus = { "size", 4, 16 }, execute = { "at", 5, 50 }, arrows = { "size", 4, 24 }, loot = { "size", 8, 32 },
    threatValue = { "size", 6, 20 }, threatPercent = { "size", 6, 20 }, combo = { "size", 2, 16 }, questText = { "size", 6, 20 },
    auras = { "size", 10, 48 }, buffs = { "size", 10, 48 }, cc = { "size", 10, 48 }, defensive = { "size", 10, 48 } }
D.TEXT = { name = true, level = true, percent = true, kind = true, quest = true, threatValue = true, threatPercent = true, questText = true }
D.AURAS = {}
for _, key in ipairs(N.AURA_GROUPS) do D.AURAS[key] = true end

-- What the values of each part are called, for the search of the settings.
D.WORDS = {
    health = { "Lebensbalken", "Höhe des Lebensbalkens" }, percent = { "Lebenstext", "Lebenstext zeigen", "Größe des Lebenstexts" },
    absorb = { "Absorbschild zeigen" }, execute = { "Hinrichten-Marke", "Hinrichten-Marke bei" },
    name = { "Texte", "Name zeigen", "Größe des Namens" }, level = { "Stufe zeigen", "Größe der Stufe" },
    kind = { "Elite, Selten und Boss kennzeichnen" },
    quest = { "Quest-Zeichen an Gegnern deiner Quests", "Art des Quest-Zeichens", "Größe des Quest-Zeichens" },
    questText = { "Quest-Fortschritt als Zahl" }, loot = { "Beutezeichen" }, focus = { "Fokus-Zeichen" },
    mark = { "Raid-Symbol zeigen", "Größe des Raid-Symbols" }, combo = { "Combopunkte an der Plakette des Ziels" },
    arrows = { "Form der Pfeile", "Größe der Pfeile", "Abstand der Pfeile zum Balken" },
    cast = { "Zauberleiste", "Zauberleiste zeigen", "Höhe der Zauberleiste", "Schrift der Zauberleiste", "Symbol des Zaubers",
        "Schild-Zeichen: nicht unterbrechbar", "Ziel des Zaubers nennen", "Ziel des Zaubers in Klassenfarbe",
        "Marke, wenn der Zauber auf dich zielt", "Farbe nach deinem Unterbrecher", "Unterbrochene Zauber stehen lassen" },
    threatValue = { "Aggro-Wert als Zahl" }, threatPercent = { "Aggro in Prozent" },
    auras = { "Debuffs und Buffs", "Deine Debuffs an der Plakette", "Welche Debuffs", "Nur diese Zauber", "Diese Zauber nie" },
    buffs = { "Welche Buffs" }, cc = { "Kontrollverlust" }, defensive = { "Schutzzauber" },
}
-- Every aura group has these.
for key in pairs(D.AURAS) do
    for _, word in ipairs({ "Gruppe", "Gruppe zeigen", "Größe der Symbole", "Höchstzahl", "Wächst", "Form der Symbole", "Reihen",
        "Abstand der Symbole", "Restzeit zeigen", "Größe der Restzeit", "Stapelzahl zeigen", "Ablaufschatten über dem Symbol",
        "Reihenfolge", "Restzeit schreiben", "Rand nach Art der Aura" }) do table.insert(D.WORDS[key], word) end
end
