local ns = BoroUI_NS
local L = ns.L

-- Settings page "Quest-Tracker", a flat page: size, background and font, what the quests show,
-- behaviour, and Blizzard's own tracker.
local P = {}
ns.QuestTrackerPage = P

-- Mover ids to areas.
function P.AreaOf(id)
    if id == "QuestTracker" then return "look" end
end

local function cfg() return ns.Config:Get("questtracker") end
local function g(k) return function() return cfg()[k] end end
local function st(k) return function(v) cfg()[k] = v end end
local function pt(v) return ("%s pt"):format(v) end
local pct = ns.Theme.Pct

local function apply() if ns.QuestTrackerModule then ns.QuestTrackerModule:Apply() end end
-- The mode of the tracker: which tracker shows, folded or not.
local function sync(what)
    return function()
        local QT = ns.QuestTrackerModule
        if ns.QuestTrackerMode and QT and QT:IsActive() then ns.QuestTrackerMode[what]() end
        apply()
    end
end

local function look(s, f)
    local UI = ns.UI
    local size = ns.SizeRows.QuestTracker()
    local opacity = table.remove(size)
    s.area("look", "Aussehen")
    s.section("Größe und Platz")
    s.steps(size.steps)
    s.rows(size)

    s.section("Hintergrund", "Die Karte hinter den Quests, oder nur hinter dem Kopf")
    s.row("Hintergrund", UI.Choice(f, { { "card", "BoroUI-Karte" }, { "glass", "Dunkles Glas" }, { "head", "Nur Kopf" },
        { "none", "Ohne" } }, g("background"), st("background"), apply))
    s.note("„Nur Kopf“: nur das Kopfband mit „Quests“ hat eine Fläche, die Quests stehen frei über der Spielwelt.")
    s.more(true)
    s.rows({ opacity })
    s.more(false)

    s.section("Schrift")
    -- The three sizes grow together: the others keep their distance to the quest title.
    s.row("Schriftgröße", UI.Stepper(f, g("titleSize"), function(v)
        local o = cfg()
        local d = v - o.titleSize
        o.titleSize = v
        o.headSize = math.max(11, math.min(24, o.headSize + d))
        o.lineSize = math.max(9, math.min(20, o.lineSize + d))
    end, 10, 22, 0.5, pt, apply))
    s.note("Die Zahl ist die Größe der Questtitel; Überschrift und Ziele wachsen mit. Schriftart und Kontur kommen aus "
        .. "„Aussehen für alles“.")
    s.more(true)
    s.row("Lange Zeilen", UI.Choice(f, { { "wrap", "Umbrechen" }, { "trim", "Kürzen" } },
        function() return cfg().wrap == false and "trim" or "wrap" end, function(v) cfg().wrap = v ~= "trim" end, apply))
    s.note("Gekürzte Titel und Ziele stehen ganz im Tooltip der Quest.")
end

local function quests(s, f)
    local UI = ns.UI
    s.area("quests", "Quests")
    s.section("Je Quest", "Was jede Zeile des Trackers zeigt")
    s.row("Stufe und Titel", UI.Choice(f, { { "calm", "Ruhig" }, { "plate", "Plakette" },
        { "color", "In Schwierigkeitsfarbe" } }, function()
        local o = cfg()
        if o.titleColor then return "color" end
        if o.showLevel == false then return nil end  -- no level shown: no step fits
        return o.calm ~= false and "calm" or "plate"
    end, function(v)
        local o = cfg()
        o.calm, o.titleColor = v ~= "plate", v == "color"
        o.showLevel, o.difficultyColor = true, true
    end, apply))
    s.note("Ruhig: Stufe rechts ohne Plakette, keine Punkte, eine fertige Quest als eine Zeile mit Haken. In Schwierigkeitsfarbe: "
        .. "wie Ruhig, der Questname trägt die Farbe der Schwierigkeit.")
    s.check("Abgabebereite Quests am Ende", g("doneLast"), st("doneLast"), apply)
    s.also("Abgabebereite Quests gesammelt am Ende („Abgeben“)")
    s.check("Entfernung zeigen", g("showDistance"), st("showDistance"), apply)
    s.also("Entfernung rechts am Titel zeigen")
    s.check("Erledigte Ziele ausblenden", g("hideFinished"), st("hideFinished"), apply)
    s.more(true)
    s.check("Fortschrittsspur je Ziel", g("progressBars"), st("progressBars"), apply)
    s.also("Fortschrittsspur unter Zielen mit Zähler")
    s.note("In der Liste ersetzen die Spuren je Ziel die eine Spur je Quest; der Faden zeigt immer den Ring.")
    s.check("Symbole für Dungeon, Raid, Gruppe", g("tagIcon"), st("tagIcon"), apply)
    s.also("Symbol bei Dungeon- und Raidquests, „+“ an der Stufe bei Gruppenquests")
    s.note("Bei Gruppenquests steht ein „+“ an der Stufe.")

    s.section("Abschnitte", "Was außer den verfolgten Quests im Tracker steht")
    local function part(label, key, note, old)
        s.check(label, g(key), st(key), apply)
        s.note(note)
        s.also(old)
    end
    part("Weltquests", "showWorld", "Die im Gebiet und die verfolgten, mit Restzeit", "Weltquests (im Gebiet und verfolgte), mit Restzeit")
    part("Bonusziele", "showBonus", "Die des Gebiets, in dem du stehst", "Bonusziele des Gebiets, in dem man steht")
    s.more(true)
    part("Erfolge", "showAchievements", "Verfolgte, mit offenen Kriterien", "Erfolge (verfolgte, mit offenen Kriterien)")
    part("Rezepte", "showRecipes", "Verfolgte, Reagenzien mit Besitz und Bedarf", "Rezepte (verfolgte, Reagenzien mit Besitz und Bedarf)")
    part("Sammlungen", "showCollections", "Verfolgte Vorlagen, Reittiere und Einrichtung", "Sammlungen (verfolgte Vorlagen, Reittiere, Einrichtung)")
    part("Reiseprotokoll", "showActivities", "Verfolgte Aktivitäten", "Reiseprotokoll (verfolgte Aktivitäten)")

    s.section("Auswahl und Reihenfolge")
    s.check("Nur Quests der aktuellen Zone", g("onlyZone"), st("onlyZone"), apply)
    s.row("Sortieren nach", UI.Choice(f, { { "watch", "Wie verfolgt" }, { "level", "Stufe" }, { "distance", "Nähe" } },
        g("sort"), st("sort"), apply))
    s.row("Gruppieren", UI.Choice(f, { { "none", "Keine" }, { "campaign", "Kampagne zuerst" }, { "zone", "Nach Gebiet" } },
        g("group"), st("group"), apply))
    s.note("„Kampagne zuerst“ zeigt je Kampagne einen Abschnitt mit „Kapitel x/y“. Ein Klick auf einen "
        .. "Abschnittskopf klappt den Abschnitt ein.")
    -- The game's own CVar autoQuestWatch; BoroUI adds nothing of its own.
    s.check("Neue Quests automatisch verfolgen", function() return GetCVar("autoQuestWatch") == "1" end,
        function(v) SetCVar("autoQuestWatch", v and "1" or "0") end)
    s.note("Einstellung des Spiels")
    s.also("Neue Quests automatisch verfolgen (Einstellung des Spiels)")
    s.also("Verfolgen")
    s.more(true)
    s.check("Fertige Quests herausnehmen", g("autoUntrackDone"), st("autoUntrackDone"), apply)
    s.also("Fertige Quests aus dem Tracker nehmen")
end

local function behaviour(s, f)
    local UI = ns.UI
    s.area("behavior", "Verhalten")
    s.section("Verhalten")
    s.row("Im Kampf", UI.Choice(f, { { "show", "Normal" }, { "fade", "Abdunkeln" }, { "hide", "Ausblenden" } },
        g("combat"), st("combat"), apply))
    s.also("Kampf und Instanzen")
    s.row("Automatisch einklappen", UI.Choice(f, { { "never", "Nie" }, { "instance", "In Instanzen und PvP" },
        { "boss", "Nur im Bosskampf" } }, function()
        local o = cfg()
        if o.collapseInstance ~= o.collapsePvp then return nil end  -- the two differ: no step fits
        return o.collapseInstance and "instance" or o.collapseBoss and "boss" or "never"
    end, function(v)
        local o = cfg()
        o.collapseInstance, o.collapsePvp, o.collapseBoss = v == "instance", v == "instance", v == "boss"
    end, sync("UpdateAuto")))
    s.note("Der Tracker klappt dort von selbst ein; der Knopf im Kopf öffnet ihn trotzdem.")
    s.more(true)
    s.needs(function() return cfg().combat == "fade" end, "„Abdunkeln“ im Kampf")
    s.row("Deckkraft, wenn abgedunkelt", UI.Stepper(f, g("combatAlpha"), st("combatAlpha"), 0.1, 0.9, 0.05, pct, apply))

    s.section("Andere Tracker", "Blizzards Tracker und Questie neben dem eigenen")
    s.check("Blizzards Tracker ausblenden", g("hideBlizzard"), st("hideBlizzard"))
    s.reload()
    s.also("Blizzards Tracker ausblenden (Einschalten wirkt nach /reload)")
    s.check("Eigener Block für Szenarien", g("ownScenario"), st("ownScenario"), sync("Sync"))
    s.also("Eigener Block für Szenario, Tiefe und Mythisch+")
    s.note("Stufe und Ziele des Szenarios oben im Tracker, in Mythisch+ mit Dungeon, Stufe, Zeit und Grenzen für +3, +2 und "
        .. "+1, Toden und Affixen; Blizzards Tracker bleibt dann auch dort aus.")
    s.more(true)
    s.needs(g("hideBlizzard"), "Blizzards Tracker ausblenden")
    s.check("Blizzards Tracker in Szenarien behalten", g("keepBlizzardInScenario"), st("keepBlizzardInScenario"), sync("Sync"))
    s.also("Blizzards Tracker in Szenarien behalten (Szenario, Tiefe, Dungeon mit Zielen, Mythisch+)")
    s.note("Gilt ohne den eigenen Block. Ist beides aus, zeigt BoroUI den Block trotzdem.")
    s.needs(nil)
    s.check("Questies Tracker hat Vorrang", g("yieldToQuestie"), st("yieldToQuestie"), apply)
    s.also("Questies Tracker hat Vorrang (wenn er in Questie an ist)")
    s.note("Wenn er in Questie eingeschaltet ist")
end

-- Works without the own tracker (free under the gate).
local function blizzard(s, f)
    local Skin = ns.Skin
    local function tracker() if Skin.ApplyTracker then Skin.ApplyTracker() end end
    local function bg(k) return function() return ns.Config:Get("tracker")[k] end end
    s.area("blizzard", "Blizzards Tracker", { free = true })
    s.section("Blizzards Tracker", "Aussehen, wenn der eigene Tracker aus ist oder Questies Vorrang hat")
    -- The skin's own switch (also listed on the page "Blizzards Fenster").
    local function skinOn() return Skin:IsEnabled("ObjectiveTracker") end
    P.skinCheck = s.check("Blizzards Tracker mit BoroUI-Skin", skinOn, function(v) Skin:SetEnabled("ObjectiveTracker", v) end)  -- tests
    s.reload()
    s.needs(skinOn, "Blizzards Tracker mit BoroUI-Skin")
    s.more(true)
    s.check("Dunkle Glasfläche unter den Abschnitten", bg("glass"), function(v) ns.Config:Get("tracker").glass = v end, tracker)
    -- 0 is "Automatisch". The smallest set size is 10, and one step below it is automatic again.
    s.row("Schriftgröße", ns.UI.Stepper(f, bg("titleSize"), function(v)
        local o = ns.Config:Get("tracker")
        if v > 0 and v < 10 then v = o.titleSize == 0 and 10 or 0 end
        o.titleSize, o.headSize, o.lineSize = v, v > 0 and v + 2 or 15, v > 0 and v - 1 or 0
    end, 0, 18, 1, function(v) return v == 0 and L("Automatisch") or pt(v) end, tracker))
    s.note("„Automatisch“ folgt der Textgröße aus Blizzards Edit Mode.")
end

function P.Build()
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    look(s, f)
    quests(s, f)
    behaviour(s, f)
    blizzard(s, f)
    ns.FlatHead.Attach(s, f, {
        title = "Quest-Tracker",
        preview = ns.QuestPreview.Build,
        -- One state with the switch on the overview (ModulesPage.FEATURES).
        switch = { label = "BoroUI-Quest-Tracker (statt Blizzards)", reload = true,
            get = function() return ns.ModulesPage.FeatureOn("QuestTracker") end,
            set = function(v) ns.ModulesPage.SetFeature("QuestTracker", v) end, onChange = ns.Settings.RefreshNav,
            hint = "Die verfolgten Quests in BoroUIs Karte mit Stufe, Zielen und Fortschritt. Ein- und Ausschalten wirkt nach /reload." },
        buttons = {
            { "unfold", "Alle aufklappen", 120, function()
                local o = cfg()
                wipe(o.folded)
                wipe(o.sectionFolded)
                o.collapsed = false
                apply()
            end, "Eingeklappte Quests, Abschnitte und den ganzen Tracker wieder öffnen" },
            { "move", "Verschieben", 84, function() ns.BlizzardPage.MoveOne("QuestTracker") end,
                "Den Tracker an seinen Platz ziehen" },
        },
    })
    return s.finish()
end
