local ns = BoroUI_NS

-- Cards of the page "Händler und Automatik": helpers at merchant, trainer, loot and gossip windows.
local O = {}
ns.NpcOptions = O

local function get(key) return function() return ns.Npc.Cfg()[key] end end
local function set(key) return function(v) ns.Npc.Cfg()[key] = v end end

local function merchant(s, f)
    s.section("Händler", "Plunder verkaufen und reparieren")
    s.check("Knopf „Plunder verkaufen“ im Händlerfenster", get("junkButton"), set("junkButton"),
        function() ns.Junk.Place() end)
    s.check("Plunder beim Öffnen eines Händlers automatisch verkaufen", get("junkAuto"), set("junkAuto"))
    s.check("Verkaufte Anzahl und Summe im Chat melden", get("junkReport"), set("junkReport"))
    s.note("Verkauft werden nur graue Gegenstände mit Verkaufswert, nie etwas Höherwertiges. Zeigt das Spiel "
        .. "selbst einen Knopf dafür, bekommt der den BoroUI-Skin und BoroUI setzt keinen zweiten dazu. "
        .. "Zurückkaufen geht wie immer über Blizzards Reiter „Rückkauf“ (die letzten zwölf Gegenstände).")
    s.row("Automatisch reparieren", ns.UI.Choice(f, ns.Repair.MODES, get("repair"), set("repair")))
    s.note("Repariert beim Öffnen eines Händlers, der reparieren kann, und nennt die Kosten im Chat. „Gildenbank "
        .. "zuerst“ nimmt das Gold der Gilde, wenn sie es erlaubt und es für alles reicht, sonst dein eigenes.")
end

-- All about loot in one card: BoroUI's window, its place, the frames for rolling.
local function loot(s, f)
    local MP, BP = ns.ModulesPage, ns.BlizzardPage
    s.section("Beute", "Das Beutefenster und die Rahmen zum Würfeln")
    MP.Switch(s, "LootFrame", "BoroUIs eigenes Beutefenster")
    s.note("Jede Beute liegt auf einer eigenen Platte, ohne Fenster darum. Aus: Blizzards Beutefenster.")
    s.check("Beutefenster an der Maus öffnen", function() return ns.LootMouse.Get() end,
        function(v) ns.LootMouse.Set(v) end)
    s.note("Blizzards eigene Einstellung (auch unter Optionen → Steuerung). Aus: Das Fenster öffnet an seinem festen "
        .. "Platz, dem aus BoroUIs Bearbeitungsmodus, wenn BoroUI es platziert, sonst dem aus Blizzards Edit Mode. "
        .. "Im Kampf umgestellt, wirkt es nach dem Kampf.")
    BP.HolderRows(s, f, "loot", {})
    s.sub("Würfeln um Beute")
    MP.Switch(s, "LootRoll", "Würfelrahmen mit BoroUI-Skin")
    BP.HolderRows(s, f, "rolls", {})
end

local function gossip(s)
    s.sub("Gespräch")
    s.check("Optionen nummerieren und mit den Tasten 1 bis 9 und 0 wählen", get("gossipKeys"), set("gossipKeys"),
        function() ns.GossipKeys.Refresh() end)
    s.note("Solange das Gesprächsfenster offen ist, wählen die Zifferntasten die Option mit dieser Nummer statt der "
        .. "Aktionsleiste. Optionen mit Kosten oder Rückfrage zeigen weiter Blizzards Dialog. Im Kampf bleiben die "
        .. "Tasten bei der Aktionsleiste.")
end

local function trainer(s)
    s.sub("Lehrer")
    s.check("Knopf „Alles lernen“ mit den Gesamtkosten beim Klassenlehrer", get("trainAll"), set("trainAll"),
        function() ns.TrainAll.Paint() end)
    s.note("Der erste Klick fragt nach, der zweite lernt eines nach dem anderen und nennt die Summe im Chat. Reicht das "
        .. "Gold nicht mehr oder schließt das Fenster, hört es auf. Berufe bleiben bei Blizzards Knopf „Lernen“ mit "
        .. "seiner Rückfrage; bei Berufslehrern gibt es den Knopf nicht.")
end

function O.Build(s, f)
    merchant(s, f)
    loot(s, f)
    s.section("Lehrer und Gespräch", "Hilfen an den Fenstern von NPCs")
    trainer(s)
    gossip(s)
end
