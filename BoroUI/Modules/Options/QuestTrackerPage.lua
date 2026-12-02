local _, ns = ...
local L = ns.L

-- The page "Quest-Tracker" (key "questtracker"; redesign 02.12.2026 like the pages of "Boroframes",
-- wishes: "dass jeder Button klar ist, was er macht" and "warum muss ich in mehreren Bereichen
-- klicken"): BoroUI's own tracker (Modules/QuestTracker) and the look of Blizzard's tracker
-- (Skins/ObjectiveTracker.lua). A head with the tracker's switch and two tiles (move, unfold all),
-- then areas by the thing edited: Aussehen (size, fonts, surface), Quests (what a quest shows,
-- sections and grouping, which quests and their order, tracking), Verhalten (combat, folding by
-- itself, Blizzard's tracker and Questie), Blizzards
-- Tracker (its look when it shows). Only the chosen area shows; the choice lasts for the session.
-- Rows redesign 02.12.2026: density and long lines (wrap or shorten) under Aussehen; the title stays
-- in bright ink, so the difficulty colour moved to the level plate.
local P = {}
ns.QuestTrackerPage = P

P.AREAS = { { "look", "Aussehen" }, { "quests", "Quests" }, { "behavior", "Verhalten" },
    { "blizzard", "Blizzards Tracker" } }
P.area = "look"

-- Mover ids to areas (right click "Alle Einstellungen" in the move mode).
function P.AreaOf(id)
    if id == "QuestTracker" then return "look" end
end

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local function px(v) return ("%d\194\160px"):format(v) end
local function pt(v) return ("%s pt"):format(v) end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end

function P.Build()
    local UI = ns.UI
    local Head = ns.PageHead
    local QT = ns.QuestTrackerModule
    local s, f
    local function apply() if QT and QT.Apply then QT:Apply() end if s then s.refresh() end end
    local function g(k) return cfgGet("questtracker", k) end
    local function st(k) return cfgSet("questtracker", k) end
    s, f = Head.Sheet({
        page = "questtracker", areas = P.AREAS,
        get = function() return P.area end, set = function(k) P.area = k end,
        switch = { label = "BoroUI-Quest-Tracker (statt Blizzards)", get = g("enabled"), set = st("enabled"),
            hint = "Die verfolgten Quests in BoroUIs Karte mit Stufe, Zielen und Fortschritt. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            { "move", "Tracker verschieben", "Den Tracker an seinen Platz ziehen",
                function() if ns.Hub then ns.Hub:ToggleMovers() end end },
            { "unfold", "Alle Quests aufklappen", "Eingeklappte Quests, Abschnitte und den ganzen Tracker wieder öffnen",
                function()
                    wipe(ns.Config:Get("questtracker").folded)
                    wipe(ns.Config:Get("questtracker").sectionFolded)
                    ns.Config:Get("questtracker").collapsed = false
                    apply()
                end },
        },
    })

    -- Aussehen: size, the three font sizes and the surface.
    s.area("look", "Aussehen")
    s.section("Größe", "Der Tracker wächst mit den Quests bis zur höchsten Höhe")
    s.row("Breite", UI.Stepper(f, g("width"), st("width"), 180, 420, 10, px, apply))
    s.row("Höchste Höhe", UI.Stepper(f, g("maxHeight"), st("maxHeight"), 200, 1000, 20, px, apply))
    s.section("Zeilen", "Luft zwischen den Quests und was mit langen Texten geschieht")
    s.row("Dichte", UI.Choice(f, { { "airy", "Luftig" }, { "compact", "Kompakt" } }, g("density"), st("density"), apply))
    s.row("Lange Zeilen", UI.Choice(f, { { "wrap", "Umbrechen" }, { "trim", "Kürzen" } },
        function() return ns.Config:Get("questtracker").wrap == false and "trim" or "wrap" end,
        function(v) ns.Config:Get("questtracker").wrap = v ~= "trim" end, apply))
    s.note("Gekürzte Titel und Ziele stehen ganz im Tooltip der Quest.")
    s.section("Schriftgrößen")
    s.row("Überschrift", UI.Stepper(f, g("headSize"), st("headSize"), 11, 22, 0.5, pt, apply))
    s.row("Questtitel", UI.Stepper(f, g("titleSize"), st("titleSize"), 9, 18, 0.5, pt, apply))
    s.row("Ziele", UI.Stepper(f, g("lineSize"), st("lineSize"), 9, 16, 0.5, pt, apply))
    -- Font and outline: the shared pickers of the designers (DesignKit.lua); "Wie alle" is stored
    -- as "all" (the text's own face, the outline from Aussehen).
    local K = ns.DesignKit
    local function textGet(fontKey, edgeKey)
        return function(field)
            local v = ns.Config:Get("questtracker")[field == "font" and fontKey or edgeKey]
            return v ~= "all" and v or nil
        end
    end
    local function textSet(fontKey, edgeKey)
        return function(field, v) ns.Config:Get("questtracker")[field == "font" and fontKey or edgeKey] = v or "all" end
    end
    s.section("Schrift der Titel", "Questtitel und Abschnittsköpfe; die Überschrift „Quests“ bleibt in Anton")
    s.row("Schrift", K.FontPicker(f, 220, textGet("titleFont", "titleEdge"), textSet("titleFont", "titleEdge"), apply))
    s.row("Kontur", K.OutlinePicker(f, 220, textGet("titleFont", "titleEdge"), textSet("titleFont", "titleEdge"), apply))
    s.section("Schrift der Ziele", "Ziele, Zähler, Restzeit und Entfernung")
    s.row("Schrift", K.FontPicker(f, 220, textGet("lineFont", "lineEdge"), textSet("lineFont", "lineEdge"), apply))
    s.row("Kontur", K.OutlinePicker(f, 220, textGet("lineFont", "lineEdge"), textSet("lineFont", "lineEdge"), apply))
    s.section("Fläche", "Die Karte hinter den Quests, oder nur hinter dem Kopf")
    s.row("Hintergrund", UI.Choice(f, { { "card", "BoroUI-Karte" }, { "glass", "Dunkles Glas" }, { "head", "Nur Kopf" },
        { "none", "Ohne" } }, g("background"), st("background"), apply))
    s.note("„Nur Kopf“: nur das Kopfband mit „Quests“ hat eine Fläche, die Quests stehen frei über der Spielwelt.")
    s.row("Deckkraft", UI.Stepper(f, g("bgAlpha"), st("bgAlpha"), 0.1, 1, 0.05, pct, apply))

    -- Quests: what each quest shows, which quests and in which order.
    s.area("quests", "Quests")
    s.section("Je Quest", "Was jede Zeile des Trackers zeigt")
    s.check("Stufe als Plakette vor dem Titel", g("showLevel"), st("showLevel"), apply)
    s.check("Stufe in Schwierigkeitsfarbe", g("difficultyColor"), st("difficultyColor"), apply)
    s.check("Fortschrittsspur unter Zielen mit Zähler", g("progressBars"), st("progressBars"), apply)
    s.check("Erledigte Ziele ausblenden", g("hideFinished"), st("hideFinished"), apply)
    s.check("Aufleuchten, wenn ein Ziel Fortschritt macht", g("flashProgress"), st("flashProgress"), apply)
    s.check("Belohnungen im Tooltip (Erfahrung, Gold, Gegenstände, Währungen)", g("rewardTooltip"), st("rewardTooltip"), apply)
    s.section("Abschnitte", "Was außer den verfolgten Quests im Tracker steht")
    s.check("Weltquests (im Gebiet und verfolgte), mit Restzeit", g("showWorld"), st("showWorld"), apply)
    s.check("Bonusziele des Gebiets, in dem man steht", g("showBonus"), st("showBonus"), apply)
    s.check("Erfolge (verfolgte, mit offenen Kriterien)", g("showAchievements"), st("showAchievements"), apply)
    s.check("Rezepte (verfolgte, Reagenzien mit Besitz und Bedarf)", g("showRecipes"), st("showRecipes"), apply)
    s.check("Sammlungen (verfolgte Vorlagen, Reittiere, Einrichtung)", g("showCollections"), st("showCollections"), apply)
    s.check("Reiseprotokoll (verfolgte Aktivitäten)", g("showActivities"), st("showActivities"), apply)
    s.row("Gruppieren", UI.Choice(f, { { "none", "Keine" }, { "campaign", "Kampagne zuerst" }, { "zone", "Nach Gebiet" } },
        g("group"), st("group"), apply))
    s.note("„Kampagne zuerst“ zeigt je Kampagne einen Abschnitt mit „Kapitel x/y“. Ein Klick auf einen "
        .. "Abschnittskopf klappt den Abschnitt ein.")
    s.section("Auswahl und Reihenfolge")
    s.check("Nur Quests der aktuellen Zone", g("onlyZone"), st("onlyZone"), apply)
    s.row("Sortieren nach", UI.Choice(f, { { "watch", "Wie verfolgt" }, { "level", "Stufe" }, { "distance", "Nähe" } },
        g("sort"), st("sort"), apply))
    s.check("Entfernung rechts am Titel zeigen", g("showDistance"), st("showDistance"), apply)
    s.section("Verfolgen", "Welche Quests von selbst in den Tracker kommen und ihn verlassen")
    -- The game's own setting (CVar autoQuestWatch): Blizzard's tracker frame adds an accepted quest
    -- to the watch list even while it is hidden, so BoroUI adds nothing of its own.
    s.check("Neue Quests automatisch verfolgen (Einstellung des Spiels)",
        function() return GetCVar("autoQuestWatch") == "1" end,
        function(v) SetCVar("autoQuestWatch", v and "1" or "0") end)
    s.check("Fertige Quests aus dem Tracker nehmen", g("autoUntrackDone"), st("autoUntrackDone"), apply)
    s.section("Bedienung")
    s.note("Klick öffnet die Quest, Umschalt+Klick lässt den Pfeil ihr folgen (bei offener Chat-Eingabe: "
        .. "Quest-Link in den Chat), Rechtsklick öffnet ein Menü, Klick auf die Stufe klappt die Quest ein.")

    -- Verhalten: in combat, and who shows quests besides BoroUI.
    s.area("behavior", "Verhalten")
    s.section("Im Kampf", "Den Tracker abdunkeln oder ausblenden")
    s.row("Zeigen", UI.Choice(f, { { "show", "Normal" }, { "fade", "Abdunkeln" }, { "hide", "Ausblenden" } },
        g("combat"), st("combat"), apply))
    s.row("Abgedunkelt", UI.Stepper(f, g("combatAlpha"), st("combatAlpha"), 0.1, 0.9, 0.05, pct, apply))
    s.section("Lange Listen", "Wenn die Quests nicht in die höchste Höhe passen")
    s.check("Mit dem Mausrad scrollen", g("wheelScroll"), st("wheelScroll"), apply)
    s.note("Eine schmale Spur am rechten Rand zeigt, dass es weitergeht. Ohne Scrollen endet die Liste an der "
        .. "höchsten Höhe. Im Kampf mit sichtbarem Questgegenstand steht die Liste still.")
    s.section("Automatisch einklappen", "Der Tracker klappt dort von selbst ein; der Knopf im Kopf öffnet ihn trotzdem")
    local function auto() if ns.QuestTrackerMode and QT and QT:IsActive() then ns.QuestTrackerMode.UpdateAuto() end apply() end
    s.check("In Instanzen (Dungeon, Schlachtzug, Szenario)", g("collapseInstance"), st("collapseInstance"), auto)
    s.check("In Arena und Schlachtfeld", g("collapsePvp"), st("collapsePvp"), auto)
    s.check("Im Bosskampf", g("collapseBoss"), st("collapseBoss"), auto)
    s.section("Andere Tracker", "Blizzards Tracker und Questie neben dem eigenen")
    s.check("Blizzards Tracker ausblenden (Einschalten nach /reload)", g("hideBlizzard"), st("hideBlizzard"))
    s.check("Blizzards Tracker in Szenarien behalten (Szenario, Tiefe, Dungeon mit Zielen, Mythisch+)",
        g("keepBlizzardInScenario"), st("keepBlizzardInScenario"), function()
            if ns.QuestTrackerMode and QT and QT:IsActive() then ns.QuestTrackerMode.Sync() end
            apply()
        end)
    s.check("Eigener Block für Szenario, Tiefe und Mythisch+", g("ownScenario"), st("ownScenario"), function()
        if ns.QuestTrackerMode and QT and QT:IsActive() then ns.QuestTrackerMode.Sync() end
        apply()
    end)
    s.note("Eigener Block: Stufe und Ziele des Szenarios oben im Tracker, in Mythisch+ mit Dungeon, Stufe, "
        .. "Zeit und Grenzen für +3, +2 und +1, Toden und Affixen; Blizzards Tracker bleibt dann auch dort aus. "
        .. "Ohne ihn zeigt Blizzards Tracker Szenarien, solange „behalten“ an ist; ist „behalten“ aus, "
        .. "zeigt BoroUI den Block ebenfalls.")
    s.check("Questies Tracker hat Vorrang (wenn er in Questie an ist)", g("yieldToQuestie"), st("yieldToQuestie"), apply)
    s.note("BoroUI zeigt Quests, Weltquests, Bonusziele, verfolgte Erfolge, Rezepte, Sammlungen, Aktivitäten "
        .. "des Reiseprotokolls und die Hinweise auf fertige oder entdeckte Auto-Quests.")

    -- Blizzards Tracker: its look when it shows (own tracker off, Questie first, or not hidden).
    s.area("blizzard", "Blizzards Tracker")
    s.section("Blizzards Tracker", "Aussehen, wenn der eigene Tracker aus ist oder Questies Vorrang hat")
    local function tracker() if ns.Skin.ApplyTracker then ns.Skin.ApplyTracker() end end
    s.check("Dunkle Glasfläche unter den Abschnitten", cfgGet("tracker", "glass"), cfgSet("tracker", "glass"), tracker)
    s.row("Deckkraft", UI.Stepper(f, cfgGet("tracker", "glassAlpha"), cfgSet("tracker", "glassAlpha"), 0.1, 0.9, 0.05,
        pct, tracker))
    s.sub("Schriftgrößen")
    s.row("Abschnittstitel", UI.Stepper(f, cfgGet("tracker", "headSize"), cfgSet("tracker", "headSize"), 11, 22, 0.5,
        pt, tracker))
    local function auto(v) return v == 0 and L("Automatisch") or ("%s pt"):format(v) end
    s.row("Questtitel", UI.Stepper(f, cfgGet("tracker", "titleSize"), cfgSet("tracker", "titleSize"), 0, 20, 0.5,
        auto, tracker))
    s.row("Ziele", UI.Stepper(f, cfgGet("tracker", "lineSize"), cfgSet("tracker", "lineSize"), 0, 18, 0.5,
        auto, tracker))
    s.note("„Automatisch“ folgt der Textgröße aus Blizzards Edit Mode.")

    return Head.Finish(s, f, P.area)
end
