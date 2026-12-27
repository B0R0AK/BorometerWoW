local ns = BoroUI_NS

-- Sections of the page "Komfort": helpers at merchant, loot, trainer and gossip windows.
local O = {}
ns.NpcOptions = O

local function get(key) return function() return ns.Npc.Cfg()[key] end end
local function set(key) return function(v) ns.Npc.Cfg()[key] = v end end

local function merchant(s, f)
    s.section("Händler", "Plunder verkaufen und reparieren")
    s.check("Knopf „Plunder verkaufen“", get("junkButton"), set("junkButton"), function() ns.Junk.Place() end)
    s.note("Knopf „Plunder verkaufen“ im Händlerfenster")
    s.note("Verkauft werden nur graue Gegenstände mit Verkaufswert, nie etwas Höherwertiges. Zeigt das Spiel "
        .. "selbst einen Knopf dafür, bekommt der den BoroUI-Skin und BoroUI setzt keinen zweiten dazu. "
        .. "Zurückkaufen geht wie immer über Blizzards Reiter „Rückkauf“ (die letzten zwölf Gegenstände).")
    s.check("Plunder automatisch verkaufen", get("junkAuto"), set("junkAuto"))
    s.note("Plunder beim Öffnen eines Händlers automatisch verkaufen")
    s.row("Automatisch reparieren", ns.UI.Choice(f, ns.Repair.MODES, get("repair"), set("repair")))
    s.note("Repariert beim Öffnen eines Händlers, der reparieren kann, und nennt die Kosten im Chat. „Gildenbank "
        .. "zuerst“ nimmt das Gold der Gilde, wenn sie es erlaubt und es für alles reicht, sonst dein eigenes.")
    s.more(true)
    s.check("Verkauf im Chat melden", get("junkReport"), set("junkReport"))
    s.note("Verkaufte Anzahl und Summe im Chat melden")
    s.more(false)
end

-- All about loot in one section: BoroUI's window, its place, the frames for rolling.
local function loot(s, f)
    local MP, BP = ns.ModulesPage, ns.BlizzardPage
    s.section("Beute", "Das Beutefenster und die Rahmen zum Würfeln")
    MP.Switch(s, "LootFrame", "BoroUIs eigenes Beutefenster")
    s.note("Jede Beute liegt auf einer eigenen Platte, ohne Fenster darum. Aus: Blizzards Beutefenster.")
    s.check("Beutefenster an der Maus öffnen", function() return ns.LootMouse.Get() end,
        function(v) ns.LootMouse.Set(v) end)
    s.mark(nil)  -- Blizzard's own setting
    s.note("Blizzards eigene Einstellung (auch unter Optionen → Steuerung). Aus: Das Fenster öffnet an seinem festen "
        .. "Platz, dem aus BoroUIs Bearbeitungsmodus, wenn BoroUI es platziert, sonst dem aus Blizzards Edit Mode. "
        .. "Im Kampf umgestellt, wirkt es nach dem Kampf.")
    s.more(true)
    BP.HolderRows(s, f, "loot", {})
    s.more(false)
    s.sub("Würfeln um Beute")
    MP.Switch(s, "LootRoll", "Würfelrahmen mit BoroUI-Skin")
    s.more(true)
    BP.HolderRows(s, f, "rolls", {})
    s.more(false)
end

local function trainer(s)
    s.section("Lehrer und Gespräch", "Hilfen an den Fenstern von NPCs")
    s.sub("Lehrer")
    s.check("Knopf „Alles lernen“", get("trainAll"), set("trainAll"), function() ns.TrainAll.Paint() end)
    s.note("Knopf „Alles lernen“ mit den Gesamtkosten beim Klassenlehrer")
    s.note("Der erste Klick fragt nach, der zweite lernt eines nach dem anderen und nennt die Summe im Chat. Reicht das "
        .. "Gold nicht mehr oder schließt das Fenster, hört es auf. Berufe bleiben bei Blizzards Knopf „Lernen“ mit "
        .. "seiner Rückfrage; bei Berufslehrern gibt es den Knopf nicht.")
    s.sub("Gespräch")
    s.check("Gespräch mit Tasten wählen", get("gossipKeys"), set("gossipKeys"), function() ns.GossipKeys.Refresh() end)
    s.note("Optionen nummerieren und mit den Tasten 1 bis 9 und 0 wählen")
    s.note("Solange das Gesprächsfenster offen ist, wählen die Zifferntasten die Option mit dieser Nummer statt der "
        .. "Aktionsleiste. Optionen mit Kosten oder Rückfrage zeigen weiter Blizzards Dialog. Im Kampf bleiben die "
        .. "Tasten bei der Aktionsleiste.")
end

function O.Build(s, f)
    merchant(s, f)
    loot(s, f)
    trainer(s)
end
