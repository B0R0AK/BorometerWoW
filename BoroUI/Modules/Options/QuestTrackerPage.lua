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
    -- The three sizes grow together: the others keep their distance to the quest title.
    s.row("Schriftgröße", UI.Stepper(f, g("titleSize"), function(v)
        local o = ns.Config:Get("questtracker")
        local d = v - o.titleSize
        o.titleSize = v
        o.headSize = math.max(11, math.min(22, o.headSize + d))
        o.lineSize = math.max(9, math.min(16, o.lineSize + d))
    end, 10, 17, 0.5, pt, apply))
    s.note("Die Zahl ist die Größe der Questtitel; Überschrift und Ziele wachsen mit. Schriftart und Kontur kommen aus "
        .. "„Schrift und Farben“.")
    s.action("Platz und Größe …", 190, "Breite und höchste Höhe stehen neben dem Tracker im Bearbeitungsmodus",
        function() ns.BlizzardPage.MoveOne("QuestTracker") end)
    s.note("Eine längere Liste scrollt mit dem Mausrad; eine schmale Spur am rechten Rand zeigt, dass es weitergeht. "
        .. "Im Kampf mit sichtbarem Questgegenstand steht die Liste still.")
    s.section("Aufbau und Zeilen", "Wie die Quests dastehen und was mit langen Texten geschieht")
    s.row("Aufbau", UI.Choice(f, { { "list", "Liste" }, { "thread", "Faden" } },
        function() return ns.QuestTrackerRows.Style(ns.Config:Get("questtracker")) end, st("style"), apply))
    s.note("Liste: eine Karte, unter jeder Quest eine feine Spur für ihren ganzen Fortschritt. "
        .. "Faden: ohne Fläche, je Quest ein Ring, der sich mit dem Fortschritt füllt.")
    s.row("Dichte", UI.Choice(f, { { "airy", "Luftig" }, { "compact", "Kompakt" } }, g("density"), st("density"), apply))
    s.fine()
    s.row("Lange Zeilen", UI.Choice(f, { { "wrap", "Umbrechen" }, { "trim", "Kürzen" } },
        function() return ns.Config:Get("questtracker").wrap == false and "trim" or "wrap" end,
        function(v) ns.Config:Get("questtracker").wrap = v ~= "trim" end, apply))
    s.note("Gekürzte Titel und Ziele stehen ganz im Tooltip der Quest.")
    s.fineEnd()
    s.section("Hintergrund", "Die Karte hinter den Quests, oder nur hinter dem Kopf")
    s.row("Hintergrund", UI.Choice(f, { { "card", "BoroUI-Karte" }, { "glass", "Dunkles Glas" }, { "head", "Nur Kopf" },
        { "none", "Ohne" } }, g("background"), st("background"), apply))
    s.note("„Nur Kopf“: nur das Kopfband mit „Quests“ hat eine Fläche, die Quests stehen frei über der Spielwelt.")
    s.needs(function() return ns.Config:Get("questtracker").background ~= "none" end)
    s.fine()
    s.row("Deckkraft", UI.Stepper(f, g("bgAlpha"), st("bgAlpha"), 0.1, 1, 0.05, pct, apply))
    s.fineEnd()

    -- Quests.
    s.area("quests", "Quests")
    s.section("Je Quest", "Was jede Zeile des Trackers zeigt")
    s.row("Stufe und Titel", UI.Choice(f, { { "calm", "Ruhig" }, { "plate", "Plakette" },
        { "color", "In Schwierigkeitsfarbe" } }, function()
        local o = ns.Config:Get("questtracker")
        if o.titleColor then return "color" end
        if o.showLevel == false then return nil end  -- no level shown: no step fits
        return o.calm ~= false and "calm" or "plate"
    end, function(v)
        local o = ns.Config:Get("questtracker")
        o.calm, o.titleColor = v ~= "plate", v == "color"
        o.showLevel, o.difficultyColor = true, true
    end, apply))
    s.note("Ruhig: Stufe rechts ohne Plakette, keine Punkte, eine fertige Quest als eine Zeile mit Haken. In Schwierigkeitsfarbe: "
        .. "wie Ruhig, der Questname trägt die Farbe der Schwierigkeit.")
    s.fine()
    s.check("Symbol bei Dungeon- und Raidquests, „+“ an der Stufe bei Gruppenquests", g("tagIcon"), st("tagIcon"), apply)
    s.fineEnd()
    s.check("Abgabebereite Quests gesammelt am Ende („Abgeben“)", g("doneLast"), st("doneLast"), apply)
    s.check("Entfernung rechts am Titel zeigen", g("showDistance"), st("showDistance"), apply)
    s.check("Fortschrittsspur unter Zielen mit Zähler", g("progressBars"), st("progressBars"), apply)
    s.note("In der Liste ersetzen die Spuren je Ziel die eine Spur je Quest; der Faden zeigt immer den Ring.")
    s.check("Erledigte Ziele ausblenden", g("hideFinished"), st("hideFinished"), apply)
    s.section("Abschnitte", "Was außer den verfolgten Quests im Tracker steht")
    s.check("Weltquests (im Gebiet und verfolgte), mit Restzeit", g("showWorld"), st("showWorld"), apply)
    s.check("Bonusziele des Gebiets, in dem man steht", g("showBonus"), st("showBonus"), apply)
    s.check("Erfolge (verfolgte, mit offenen Kriterien)", g("showAchievements"), st("showAchievements"), apply)
    s.check("Rezepte (verfolgte, Reagenzien mit Besitz und Bedarf)", g("showRecipes"), st("showRecipes"), apply)
    s.check("Sammlungen (verfolgte Vorlagen, Reittiere, Einrichtung)", g("showCollections"), st("showCollections"), apply)
    s.check("Reiseprotokoll (verfolgte Aktivitäten)", g("showActivities"), st("showActivities"), apply)
    s.section("Auswahl und Reihenfolge")
    s.check("Nur Quests der aktuellen Zone", g("onlyZone"), st("onlyZone"), apply)
    s.row("Sortieren nach", UI.Choice(f, { { "watch", "Wie verfolgt" }, { "level", "Stufe" }, { "distance", "Nähe" } },
        g("sort"), st("sort"), apply))
    s.row("Gruppieren", UI.Choice(f, { { "none", "Keine" }, { "campaign", "Kampagne zuerst" }, { "zone", "Nach Gebiet" } },
        g("group"), st("group"), apply))
    s.note("„Kampagne zuerst“ zeigt je Kampagne einen Abschnitt mit „Kapitel x/y“. Ein Klick auf einen "
        .. "Abschnittskopf klappt den Abschnitt ein.")
    s.section("Verfolgen", "Welche Quests von selbst in den Tracker kommen und ihn verlassen")
    -- The game's own CVar autoQuestWatch; BoroUI adds nothing of its own.
    s.check("Neue Quests automatisch verfolgen (Einstellung des Spiels)",
        function() return GetCVar("autoQuestWatch") == "1" end,
        function(v) SetCVar("autoQuestWatch", v and "1" or "0") end)
    s.check("Fertige Quests aus dem Tracker nehmen", g("autoUntrackDone"), st("autoUntrackDone"), apply)
    s.note("Klick öffnet die Quest, Umschalt+Klick lässt den Pfeil ihr folgen (bei offener Chat-Eingabe: "
        .. "Quest-Link in den Chat), Rechtsklick öffnet ein Menü, Klick auf Stufe oder Entfernung klappt die Quest ein.")

    -- Verhalten.
    s.area("behavior", "Verhalten")
    s.section("Kampf und Instanzen", "Den Tracker abdunkeln, ausblenden oder einklappen")
    s.row("Im Kampf", UI.Choice(f, { { "show", "Normal" }, { "fade", "Abdunkeln" }, { "hide", "Ausblenden" } },
        g("combat"), st("combat"), apply))
    s.fine()
    s.needs(function() return ns.Config:Get("questtracker").combat == "fade" end)
    s.row("Deckkraft, wenn abgedunkelt", UI.Stepper(f, g("combatAlpha"), st("combatAlpha"), 0.1, 0.9, 0.05, pct, apply))
    s.fineEnd()
    s.needs(nil)
    local function auto() if ns.QuestTrackerMode and QT and QT:IsActive() then ns.QuestTrackerMode.UpdateAuto() end apply() end
    s.row("Automatisch einklappen", UI.Choice(f, { { "never", "Nie" }, { "instance", "In Instanzen und PvP" },
        { "boss", "Nur im Bosskampf" } }, function()
        local o = ns.Config:Get("questtracker")
        if o.collapseInstance ~= o.collapsePvp then return nil end  -- the two differ: no step fits
        return o.collapseInstance and "instance" or o.collapseBoss and "boss" or "never"
    end, function(v)
        local o = ns.Config:Get("questtracker")
        o.collapseInstance, o.collapsePvp, o.collapseBoss = v == "instance", v == "instance", v == "boss"
    end, auto))
    s.note("Der Tracker klappt dort von selbst ein; der Knopf im Kopf öffnet ihn trotzdem.")
    s.section("Andere Tracker", "Blizzards Tracker und Questie neben dem eigenen")
    s.check("Blizzards Tracker ausblenden (Einschalten wirkt nach /reload)", g("hideBlizzard"), st("hideBlizzard"))
    s.needs(g("hideBlizzard"))
    s.fine()
    s.check("Blizzards Tracker in Szenarien behalten (Szenario, Tiefe, Dungeon mit Zielen, Mythisch+)",
        g("keepBlizzardInScenario"), st("keepBlizzardInScenario"), function()
            if ns.QuestTrackerMode and QT and QT:IsActive() then ns.QuestTrackerMode.Sync() end
            apply()
        end)
    s.fineEnd()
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
    local sk = s.check("Blizzards Tracker mit BoroUI-Skin", skinOn, function(v) Skin:SetEnabled("ObjectiveTracker", v) end)
    sk.Refresh0 = sk.Refresh
    function sk:Refresh() self:Refresh0(skinOn() ~= skinStart and L("nach /reload") or nil) end
    P.skinCheck = sk  -- tests
    s.skip(0)  -- the master alone on its line
    s.needs(skinOn)
    s.check("Dunkle Glasfläche unter den Abschnitten", cfgGet("tracker", "glass"), cfgSet("tracker", "glass"), tracker)
    -- 0 is "Automatisch". The smallest set size is 10, and one step below it is automatic again.
    s.row("Schriftgröße", UI.Stepper(f, cfgGet("tracker", "titleSize"), function(v)
        local o = ns.Config:Get("tracker")
        if v > 0 and v < 10 then v = o.titleSize == 0 and 10 or 0 end
        o.titleSize, o.headSize, o.lineSize = v, v > 0 and v + 2 or 15, v > 0 and v - 1 or 0
    end, 0, 18, 1, function(v) return v == 0 and L("Automatisch") or pt(v) end, tracker))
    s.note("„Automatisch“ folgt der Textgröße aus Blizzards Edit Mode.")

    return Head.Finish(s, f, P.area)
end
