local _, ns = ...
local L = ns.L

-- Settings page "Quest-Tracker": areas Aussehen, Quests, Verhalten, Blizzards Tracker.
local P = {}
ns.QuestTrackerPage = P

P.AREAS = { { "look", "Aussehen" }, { "quests", "Quests" }, { "behavior", "Verhalten" },
    { "blizzard", "Blizzards Tracker" } }
P.area = "look"

-- Mover ids to areas.
function P.AreaOf(id)
    if id == "QuestTracker" then return "look" end
end

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local px = ns.Theme.Px
local function pt(v) return ("%s pt"):format(v) end
local pct = ns.Theme.Pct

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
        -- One state with the switch on the page "Module" (ModulesPage.FEATURES).
        switch = { label = "BoroUI-Quest-Tracker (statt Blizzards)",
            get = function() return ns.ModulesPage.FeatureOn("QuestTracker") end,
            set = function(v) ns.ModulesPage.SetFeature("QuestTracker", v) end,
            hint = "Die verfolgten Quests in BoroUIs Karte mit Stufe, Zielen und Fortschritt. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            ns.BlizzardPage.MoveTile("Tracker verschieben", "Den Tracker an seinen Platz ziehen", "QuestTracker"),
            { "unfold", "Alle Quests aufklappen", "Eingeklappte Quests, Abschnitte und den ganzen Tracker wieder öffnen",
                function()
                    wipe(ns.Config:Get("questtracker").folded)
                    wipe(ns.Config:Get("questtracker").sectionFolded)
                    ns.Config:Get("questtracker").collapsed = false
                    apply()
                end },
        },
    })

    -- Aussehen.
    s.area("look", "Aussehen")
    s.section("Größe", "Der Tracker wächst mit den Quests bis zur höchsten Höhe")
    s.row("Breite", UI.Stepper(f, g("width"), st("width"), 180, 420, 10, px, apply))
    s.row("Höchste Höhe", UI.Stepper(f, g("maxHeight"), st("maxHeight"), 200, 1000, 20, px, apply))
    s.section("Aufbau", "Wie die Quests dastehen")
    s.row("Aufbau", UI.Choice(f, { { "list", "Liste" }, { "focus", "Fokus" }, { "thread", "Faden" } }, g("style"), st("style"), apply))
    s.note("Fokus: die nächste Quest steht ganz da, alle anderen je in einer Zeile mit ihrem Stand; ein Klick auf eine "
        .. "Zeile macht sie zur nächsten. Faden: ohne Fläche, ein Punkt je Quest in ihrer Schwierigkeitsfarbe.")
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
    -- Font and outline; "Wie alle" is stored as "all".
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
    s.section("Hintergrund", "Die Karte hinter den Quests, oder nur hinter dem Kopf")
    s.row("Hintergrund", UI.Choice(f, { { "card", "BoroUI-Karte" }, { "glass", "Dunkles Glas" }, { "head", "Nur Kopf" },
        { "none", "Ohne" } }, g("background"), st("background"), apply))
    s.note("„Nur Kopf“: nur das Kopfband mit „Quests“ hat eine Fläche, die Quests stehen frei über der Spielwelt.")
    s.needs(function() return ns.Config:Get("questtracker").background ~= "none" end)
    s.row("Deckkraft", UI.Stepper(f, g("bgAlpha"), st("bgAlpha"), 0.1, 1, 0.05, pct, apply))

    -- Quests.
    s.area("quests", "Quests")
    s.section("Je Quest", "Was jede Zeile des Trackers zeigt")
    s.check("Ruhiges Aussehen: Stufe ohne Plakette, keine Punkte, fertige Quest als eine Zeile mit Haken", g("calm"), st("calm"), apply)
    s.check("Abgabebereite Quests gesammelt am Ende („Abgeben“)", g("doneLast"), st("doneLast"), apply)
    s.check("Stufe als Plakette vor dem Titel", g("showLevel"), st("showLevel"), apply)
    s.check("Stufe in Schwierigkeitsfarbe", g("difficultyColor"), st("difficultyColor"), apply)
    s.check("Questname in Schwierigkeitsfarbe", g("titleColor"), st("titleColor"), apply)
    s.check("Symbol bei Dungeon- und Raidquests, „+“ an der Stufe bei Gruppenquests", g("tagIcon"), st("tagIcon"), apply)
    s.check("Feine Linie zwischen den Quests", g("dividers"), st("dividers"), apply)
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
    -- The game's own CVar autoQuestWatch; BoroUI adds nothing of its own.
    s.check("Neue Quests automatisch verfolgen (Einstellung des Spiels)",
        function() return GetCVar("autoQuestWatch") == "1" end,
        function(v) SetCVar("autoQuestWatch", v and "1" or "0") end)
    s.check("Fertige Quests aus dem Tracker nehmen", g("autoUntrackDone"), st("autoUntrackDone"), apply)
    s.note("Klick öffnet die Quest, Umschalt+Klick lässt den Pfeil ihr folgen (bei offener Chat-Eingabe: "
        .. "Quest-Link in den Chat), Rechtsklick öffnet ein Menü, Klick auf die Stufe klappt die Quest ein.")

    -- Verhalten.
    s.area("behavior", "Verhalten")
    s.section("Im Kampf", "Den Tracker abdunkeln oder ausblenden")
    s.row("Zeigen", UI.Choice(f, { { "show", "Normal" }, { "fade", "Abdunkeln" }, { "hide", "Ausblenden" } },
        g("combat"), st("combat"), apply))
    s.needs(function() return ns.Config:Get("questtracker").combat == "fade" end)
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
    s.check("Blizzards Tracker ausblenden (Einschalten wirkt nach /reload)", g("hideBlizzard"), st("hideBlizzard"))
    s.needs(g("hideBlizzard"))
    s.check("Blizzards Tracker in Szenarien behalten (Szenario, Tiefe, Dungeon mit Zielen, Mythisch+)",
        g("keepBlizzardInScenario"), st("keepBlizzardInScenario"), function()
            if ns.QuestTrackerMode and QT and QT:IsActive() then ns.QuestTrackerMode.Sync() end
            apply()
        end)
    s.needs(nil)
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

    -- Blizzards Tracker: works without the own tracker (free under the gate).
    s.area("blizzard", "Blizzards Tracker", { free = true })
    s.section("Blizzards Tracker", "Aussehen, wenn der eigene Tracker aus ist oder Questies Vorrang hat")
    local function tracker() if ns.Skin.ApplyTracker then ns.Skin.ApplyTracker() end end
    -- The skin's own switch (also listed on the page "Blizzard-Fenster").
    local Skin = ns.Skin
    local skinStart = Skin:IsEnabled("ObjectiveTracker")
    local function skinOn() return Skin:IsEnabled("ObjectiveTracker") end
    local sk = s.check("Blizzards Tracker im BoroUI-Look", skinOn, function(v) Skin:SetEnabled("ObjectiveTracker", v) end)
    sk.Refresh0 = sk.Refresh
    function sk:Refresh() self:Refresh0(skinOn() ~= skinStart and L("nach /reload") or nil) end
    P.skinCheck = sk  -- tests
    s.skip(0)  -- the master alone on its line
    s.needs(skinOn)
    s.check("Dunkle Glasfläche unter den Abschnitten", cfgGet("tracker", "glass"), cfgSet("tracker", "glass"), tracker)
    s.needs(function() return skinOn() and ns.Config:Get("tracker").glass end)
    s.row("Deckkraft", UI.Stepper(f, cfgGet("tracker", "glassAlpha"), cfgSet("tracker", "glassAlpha"), 0.1, 0.9, 0.05,
        pct, tracker))
    s.sub("Schriftgrößen")
    s.needs(skinOn)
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
