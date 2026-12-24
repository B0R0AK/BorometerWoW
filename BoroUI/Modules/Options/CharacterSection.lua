local _, ns = ...

-- Page "Charakterfenster": extras on slots, head and inspect window.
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
    s.area("character", "Charakterfenster")
    O.Build(s, f)
    return Head.Finish(s, f, "character")
end

function O.Build(s, f)
    local UI, Skin = ns.UI, ns.Skin
    local function apply()
        if ns.CharacterBuild then ns.CharacterBuild.Place() end
        if Skin.ApplyCharacter then Skin.ApplyCharacter() end
        if ns.CharacterSlots then ns.CharacterSlots.Refresh() end
        if ns.InspectSkin and ns.InspectSkin.open then ns.InspectSkin.Paint() end
        s.refresh()
    end
    s.section("Charakterfenster", "Ausrüstungsplätze, Kopf des Charakter-Reiters und das Betrachten-Fenster")
    s.check("Charakterfenster neu aufgebaut", get("rebuilt"), set("rebuilt"), apply)
    s.note("WoW Forever: Stufe und Haltbarkeit stehen neben jedem Platz, die durchschnittliche Gegenstandsstufe über "
        .. "der Figur, rechts eine eigene Wertespalte, die Reiter als Pillen im Kopf. Aus: der bisherige Skin mit den "
        .. "Schaltern darunter. Im Kampf umgeschaltet, rücken die Plätze erst nach dem Kampf an ihren Ort.")
    s.check("Design „Bühne“", get("stage"), set("stage"), apply)
    s.note("Die Figur ist die Hauptsache: Plätze ohne farbigen Rand, die Qualität als Strich unter dem Symbol, die "
        .. "Stufe auf dem Symbol, der Name beim Überfahren. Werte als dunkle Kacheln, die Attribute mit einem Balken "
        .. "zum Vergleich. Aus: der bisherige Aufbau mit den Schaltern darunter.")
    -- The look "Bühne" replaces the ring and the names: their switches are dimmed while it is on.
    -- The rebuilt layout keeps the ring and has no room for names beside the slots.
    local function classic() return not get("stage")() and not get("rebuilt")() end
    local function ringed() return get("rebuilt")() or not get("stage")() end
    s.enable(s.check("Rand der Ausrüstung in Qualitätsfarbe", get("qualityRing"), set("qualityRing"), apply), ringed)
    s.check("Gegenstandsstufe auf der Ausrüstung", get("itemLevel"), set("itemLevel"), apply)
    s.row("Haltbarkeit", UI.Choice(f, O.DURABILITY, get("durability"), O.SetDurability, apply))
    s.note("Eine feine Spur am Fuß des Platzes zeigt, wie viel Haltbarkeit bleibt. „Unter 50 %“ zeigt sie erst, "
        .. "wenn ein Teil darunter fällt. Unter 20 % wird sie rot und nennt die Zahl.")
    s.enable(s.check("Name und Stufe neben dem Ausrüstungsplatz", get("names"), set("names"), apply), classic)
    s.check("Verzauberung neben dem Platz nennen", get("enchants"), set("enchants"), apply)
    s.note("Die Stufe steht dann neben dem Platz statt auf dem Symbol. Liegt sie deutlich unter deinem Schnitt, "
        .. "ist sie bernsteinfarben.")
    s.row("Reiter des Fensters", UI.Choice(f, { { "bottom", "Unten als Text" }, { "side", "Seitlich als Bild" } },
        get("tabs"), set("tabs"), apply))
    s.check("Gegenstandsstufe, Haltbarkeit und Reparaturkosten im Kopf des Charakter-Reiters", get("average"), set("average"), apply)
    s.check("Leiste der Ausrüstungssets unter den Waffen", get("setBar"), set("setBar"), apply)
    s.note("Ein Klick auf ein Set legt es an, das angelegte trägt den goldenen Rand. „+“ speichert die angelegte "
        .. "Ausrüstung als neues Set. Im Kampf wechselt BoroUI kein Set.")
    s.check("Betrachten-Fenster: Qualitätsrand, Stufe je Platz und Durchschnitt", get("inspect"), set("inspect"), apply)
    -- The talent window has no page of its own: its one switch stands here.
    s.section("Talentfenster", "Die drei Talentbäume als Karten und die Übersicht daneben")
    s.check("Talentfenster neu aufgebaut", function() return ns.Config:Get("talents").rebuilt end,
        function(v) ns.Config:Get("talents").rebuilt = v end,
        function() if ns.TalentsSkin then ns.TalentsSkin.watch.Refresh() end end)
    s.note("WoW Forever: jeder Baum liegt auf einer eigenen Karte mit Name, Punkten und Fortschrittsstrich, die freien "
        .. "Punkte stehen in der Fußleiste. „Übersicht“ klappt rechts neben dem Fenster die Verteilung und die Liste "
        .. "der gewählten Talente aus. Aus: der bisherige Skin.")
end
