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

function O.Page()
    local Head = ns.PageHead
    local s, f = Head.Sheet({
        page = "character",
        tiles = {
            { "open", "Charakterfenster öffnen", "Das Aussehen gleich am Fenster ansehen",
                function()
                    Head.CloseSettings()
                    if ToggleCharacter then ns.Combat:Defer(ToggleCharacter, "PaperDollFrame") end
                end },
        },
    })
    s.area("character", "Charakter und Talente")
    O.Build(s, f)
    return Head.Finish(s, f, "character")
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

    s.section("Charakterfenster", "Aufbau, Ausrüstungsplätze und der Kopf des Charakter-Reiters")
    MP.Switch(s, "CharacterFrame", "Charakterfenster mit BoroUI-Skin")
    s.note("Aus: Blizzards Fenster, und die Schalter darunter tun nichts.")
    s.needs(skinOn)
    s.sub("Aufbau")
    if forever then
        s.check("Charakterfenster neu aufgebaut", get("rebuilt"), set("rebuilt"), apply)
        s.note("Stufe und Haltbarkeit stehen neben jedem Platz, die durchschnittliche Gegenstandsstufe über der Figur, "
            .. "rechts eine eigene Wertespalte, die Reiter als Pillen im Kopf. Aus: der bisherige Aufbau. Im Kampf "
            .. "umgeschaltet, rücken die Plätze erst nach dem Kampf an ihren Ort.")
    end
    s.check("Design „Bühne“", get("stage"), set("stage"), apply)
    s.note(forever and "Neu aufgebaut ändert es nur den Hintergrund der Figur. Im bisherigen Aufbau auch die Plätze: kein "
        .. "farbiger Rand, die Qualität als Strich unter dem Symbol, der Name beim Überfahren; dazu Werte als dunkle Kacheln."
        or "Die Plätze ohne farbigen Rand, die Qualität als Strich unter dem Symbol, die Werte als dunkle Kacheln.")

    s.sub("Ausrüstungsplätze")
    s.needs(function() return skinOn() and (rebuilt() or not get("stage")()) end)
    s.check("Rand der Ausrüstung in Qualitätsfarbe", get("qualityRing"), set("qualityRing"), apply)
    s.needs(skinOn)
    s.check("Gegenstandsstufe auf der Ausrüstung", get("itemLevel"), set("itemLevel"), apply)
    s.row("Haltbarkeit", UI.Choice(f, O.DURABILITY, get("durability"), O.SetDurability, apply))
    s.note("Eine feine Spur zeigt, wie viel Haltbarkeit bleibt. „Unter 50 %“ zeigt sie erst, wenn ein Teil darunter "
        .. "fällt. Unter 20 % wird sie rot.")
    if forever then
        s.note("Neu aufgebaut gilt „Unter 50 %“ nur für die Waffen: Neben den anderen Plätzen steht die Spur auch bei "
            .. "„Unter 50 %“ immer.")
        s.sub("Kopf und Sets")
        s.check("Gegenstandsstufe, Haltbarkeit und Reparaturkosten im Kopf des Charakter-Reiters", get("average"), set("average"), apply)
        s.note("Neu aufgebaut steht die Gegenstandsstufe über der Figur, Haltbarkeit und Reparatur stehen in der Wertespalte.")
        s.check("Leiste der Ausrüstungssets unter den Waffen", get("setBar"), set("setBar"), apply)
        s.note("Ein Klick auf ein Set legt es an, das angelegte trägt den goldenen Rand. „+“ speichert die angelegte "
            .. "Ausrüstung als neues Set. Im Kampf wechselt BoroUI kein Set.")
        s.sub("Nur im bisherigen Aufbau")
        s.note("Blass, solange „neu aufgebaut“ an ist; Name und Verzauberung auch mit dem Design „Bühne“.")
        s.needs(named)
        s.check("Name und Stufe neben dem Ausrüstungsplatz", get("names"), set("names"), apply)
        s.needs(function() return named() and get("names")() end)
        s.check("Verzauberung neben dem Platz nennen", get("enchants"), set("enchants"), apply)
        s.note("Die Stufe steht dann neben dem Platz statt auf dem Symbol. Liegt sie deutlich unter deinem Schnitt, "
            .. "ist sie bernsteinfarben.")
        s.needs(old)
        s.row("Reiter des Fensters", UI.Choice(f, { { "bottom", "Unten als Text" }, { "side", "Seitlich als Bild" } },
            get("tabs"), set("tabs"), apply))
    end

    s.section("Betrachten-Fenster", "Die Ausrüstung anderer Spieler; der Skin heißt in der Liste „Inspizieren“")
    s.needs(function() return MP.FeatureOn("InspectFrame") end)
    s.check("Betrachten-Fenster: Qualitätsrand, Stufe je Platz und Durchschnitt", get("inspect"), set("inspect"), apply)
end

local function talents(s)
    local MP = ns.ModulesPage
    s.section("Talentfenster", "Skin und Aufbau des Talentfensters")
    MP.Switch(s, "Talents", "Talentfenster mit BoroUI-Skin")
    if retail() then return end
    s.needs(function() return MP.FeatureOn("Talents") end)
    s.check("Talentfenster neu aufgebaut", function() return ns.Config:Get("talents").rebuilt end,
        function(v) ns.Config:Get("talents").rebuilt = v end,
        function() if ns.TalentsSkin then ns.TalentsSkin.watch.Refresh() end end)
    s.note("Jeder Baum liegt auf einer eigenen Karte mit Name, Punkten und Fortschrittsstrich, die freien "
        .. "Punkte stehen in der Fußleiste. „Übersicht“ klappt rechts neben dem Fenster die Verteilung und die Liste "
        .. "der gewählten Talente aus. Aus: der bisherige Aufbau.")
end

function O.Build(s, f)
    character(s, f)
    talents(s)
end
