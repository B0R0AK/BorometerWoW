local ns = BoroUI_NS

-- Page "Charakter und Talente": the character window, the inspect window and the talent window.
local O = {}
ns.CharacterOptions = O

local function get(key) return function() return ns.Config:Get("character")[key] end end
local function set(key) return function(v) ns.Config:Get("character")[key] = v end end

-- One choice for the state (durability) and its threshold (durabilityLow, a share of 1).
O.DURABILITY = { { "off", "Aus" }, { "low", "Unter 50 %" }, { "always", "Immer" } }
function O.SetDurability(v)
    local o = ns.Config:Get("character")
    o.durability = v
    if v == "low" then o.durabilityLow = 0.5 end
end

-- Retail's character window has one half. The rebuilt layout, names, tabs, head and set bar need the
-- two halves of WoW Forever's window.
local function retail()
    local win = rawget(_G, "CharacterFrame")
    return ns.Skin.IsWidget(win) and not ns.Skin.IsWidget(win.LeftPaneHost)
end

local function character(s, f)
    local UI, Skin, MP = ns.UI, ns.Skin, ns.ModulesPage
    local forever = not retail()
    local function apply()
        if ns.CharacterBuild then ns.CharacterBuild.Place() end
        if Skin.ApplyCharacter then Skin.ApplyCharacter() end
        if ns.CharacterSlots then ns.CharacterSlots.Refresh() end
        if ns.InspectSkin and ns.InspectSkin.open then ns.InspectSkin.Paint() end
        s.refresh()
    end
    -- Rows that do nothing in the chosen layout are dimmed.
    local function skinOn() return MP.FeatureOn("CharacterFrame") end
    local function rebuilt() return forever and get("rebuilt")() end
    local function old() return skinOn() and not rebuilt() end
    local function named() return old() and not get("stage")() end

    s.area("character", "Charakter und Talente")
    s.section("Aufbau")
    MP.Switch(s, "CharacterFrame", "Charakterfenster mit BoroUI-Skin")
    s.note("Aus: Blizzards Fenster, und die Zeilen darunter tun nichts.")
    s.needs(skinOn, "Charakterfenster mit BoroUI-Skin")
    if forever then
        s.check("Neuer Aufbau", get("rebuilt"), set("rebuilt"), apply)
        s.also("Charakterfenster neu aufgebaut")
        s.note("Stufe und Haltbarkeit stehen neben jedem Platz, die durchschnittliche Gegenstandsstufe über der Figur, "
            .. "rechts eine eigene Wertespalte, die Reiter als Pillen im Kopf. Aus: der bisherige Aufbau. Im Kampf "
            .. "umgeschaltet, rücken die Plätze erst nach dem Kampf an ihren Ort.")
    end
    s.check("Design „Bühne“", get("stage"), set("stage"), apply)
    s.note(forever and "Neu aufgebaut ändert es nur den Hintergrund der Figur. Im bisherigen Aufbau auch die Plätze: kein "
        .. "farbiger Rand, die Qualität als Strich unter dem Symbol, der Name beim Überfahren; dazu Werte als dunkle Kacheln."
        or "Die Plätze ohne farbigen Rand, die Qualität als Strich unter dem Symbol, die Werte als dunkle Kacheln.")

    s.section("Ausrüstungsplätze")
    s.needs(skinOn, "Charakterfenster mit BoroUI-Skin")
    s.check("Gegenstandsstufe", get("itemLevel"), set("itemLevel"), apply)
    s.also("Gegenstandsstufe auf der Ausrüstung")
    s.row("Haltbarkeit", UI.Choice(f, O.DURABILITY, get("durability"), O.SetDurability, apply))
    s.note(forever and "Eine feine Spur zeigt, wie viel Haltbarkeit bleibt; unter 20 % wird sie rot. Im neuen Aufbau gilt "
        .. "„Unter 50 %“ nur für die Waffen: Neben den anderen Plätzen steht die Spur auch dann immer."
        or "Eine feine Spur zeigt, wie viel Haltbarkeit bleibt; unter 20 % wird sie rot.")
    s.needs(function() return skinOn() and (rebuilt() or not get("stage")()) end, "der neue Aufbau oder „Bühne“ aus")
    s.check("Rand in Qualitätsfarbe", get("qualityRing"), set("qualityRing"), apply)
    s.also("Rand der Ausrüstung in Qualitätsfarbe")
    if forever then
        s.section("Kopf und Sets")
        s.needs(skinOn, "Charakterfenster mit BoroUI-Skin")
        s.check("Durchschnitt und Reparatur zeigen", get("average"), set("average"), apply)
        s.also("Gegenstandsstufe, Haltbarkeit und Reparaturkosten im Kopf des Charakter-Reiters")
        s.note("Gegenstandsstufe, Haltbarkeit und Reparaturkosten im Kopf des Charakter-Reiters. Im neuen Aufbau steht die "
            .. "Gegenstandsstufe über der Figur, Haltbarkeit und Reparatur stehen in der Wertespalte.")
        s.check("Leiste der Ausrüstungssets", get("setBar"), set("setBar"), apply)
        s.also("Leiste der Ausrüstungssets unter den Waffen")
        s.note("Unter den Waffen. Ein Klick auf ein Set legt es an, das angelegte trägt den goldenen Rand. „+“ speichert die "
            .. "angelegte Ausrüstung als neues Set. Im Kampf wechselt BoroUI kein Set.")

        s.section("Bisheriger Aufbau", "Wirkt nur, wenn „Neuer Aufbau“ aus ist")
        s.more(true)
        s.needs(named, "der bisherige Aufbau ohne „Bühne“")
        s.check("Name und Stufe neben dem Platz", get("names"), set("names"), apply)
        s.also("Name und Stufe neben dem Ausrüstungsplatz")
        s.needs(function() return named() and get("names")() end, "Name und Stufe neben dem Platz")
        s.check("Verzauberung neben dem Platz", get("enchants"), set("enchants"), apply)
        s.also("Verzauberung neben dem Platz nennen")
        s.note("Die Stufe steht dann neben dem Platz statt auf dem Symbol. Liegt sie deutlich unter deinem Schnitt, "
            .. "ist sie bernsteinfarben.")
        s.needs(old, "der bisherige Aufbau")
        s.row("Reiter des Fensters", UI.Choice(f, { { "bottom", "Unten als Text" }, { "side", "Seitlich als Bild" } },
            get("tabs"), set("tabs"), apply))
    end

    s.section("Betrachten-Fenster")
    s.needs(function() return MP.FeatureOn("InspectFrame") end, "der Skin „Inspizieren“")
    s.check("Qualitätsrand, Stufe und Durchschnitt", get("inspect"), set("inspect"), apply)
    s.also("Betrachten-Fenster: Qualitätsrand, Stufe je Platz und Durchschnitt")
    s.note("Bei der Ausrüstung anderer Spieler. Der Skin des Fensters heißt auf der Seite „Blizzards Fenster“ „Inspizieren“.")
end

local function talents(s)
    local MP = ns.ModulesPage
    s.section("Talentfenster")
    MP.Switch(s, "Talents", "Talentfenster mit BoroUI-Skin")
    if retail() then return end
    s.needs(function() return MP.FeatureOn("Talents") end, "Talentfenster mit BoroUI-Skin")
    s.check("Talente im neuen Aufbau", function() return ns.Config:Get("talents").rebuilt end,
        function(v) ns.Config:Get("talents").rebuilt = v end,
        function() if ns.TalentsSkin then ns.TalentsSkin.watch.Refresh() end end)
    s.also("Talentfenster neu aufgebaut")
    s.note("Jeder Baum liegt auf einer eigenen Karte mit Name, Punkten und Fortschrittsstrich, die freien "
        .. "Punkte stehen in der Fußleiste. „Übersicht“ klappt rechts neben dem Fenster die Verteilung und die Liste "
        .. "der gewählten Talente aus. Aus: der bisherige Aufbau.")
end

function O.Page()
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    character(s, f)
    talents(s)
    ns.FlatHead.Attach(s, f, {
        title = "Charakter und Talente",
        buttons = { { "open", "Im Spiel zeigen", 110, function()
            ns.FlatHead.CloseSettings()
            if ToggleCharacter then ns.Combat:Defer(ToggleCharacter, "PaperDollFrame") end
        end, "Öffnet das Charakterfenster" } },
    })
    s.search("Charakterfenster öffnen", f.head.buttons.open)
    return s.finish()
end
