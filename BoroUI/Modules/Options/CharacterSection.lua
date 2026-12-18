local _, ns = ...

-- Page "Charakterfenster": extras on slots, head and inspect window.
local O = {}
ns.CharacterOptions = O

local function get(key) return function() return ns.Config:Get("character")[key] end end
local function set(key) return function(v) ns.Config:Get("character")[key] = v end end

O.DURABILITY = { { "low", "Unter Schwelle" }, { "always", "Immer" }, { "off", "Aus" } }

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
        if Skin.ApplyCharacter then Skin.ApplyCharacter() end
        if ns.CharacterSlots then ns.CharacterSlots.Refresh() end
        if ns.InspectSkin and ns.InspectSkin.open then ns.InspectSkin.Paint() end
        s.refresh()
    end
    s.section("Charakterfenster", "Ausrüstungsplätze, Kopf des Charakter-Reiters und das Betrachten-Fenster")
    s.check("Design „Bühne“", get("stage"), set("stage"), apply)
    s.note("Die Figur ist die Hauptsache: Plätze ohne farbigen Rahmen, die Qualität als Strich unter dem Symbol, die "
        .. "Stufe auf dem Symbol, der Name beim Überfahren. Werte als dunkle Kacheln, die Attribute mit einem Balken "
        .. "zum Vergleich. Aus: der bisherige Aufbau mit den Schaltern darunter.")
    -- The look "Bühne" replaces the ring and the names: their switches are dimmed while it is on.
    local function classic() return not get("stage")() end
    s.enable(s.check("Rahmen der Ausrüstung in Qualitätsfarbe", get("qualityRing"), set("qualityRing"), apply), classic)
    s.check("Gegenstandsstufe auf der Ausrüstung", get("itemLevel"), set("itemLevel"), apply)
    s.row("Haltbarkeit je Ausrüstungsplatz", UI.Choice(f, O.DURABILITY, get("durability"), set("durability"), apply))
    s.row("Schwelle der Haltbarkeit", UI.Stepper(f,
        function() return math.floor((ns.Config:Get("character").durabilityLow or 0.5) * 100 + 0.5) end,
        function(v) ns.Config:Get("character").durabilityLow = v / 100 end, 20, 100, 10,
        function(v) return ("%d\194\160%%"):format(v) end, apply))
    s.note("Eine feine Spur am Fuß des Platzes zeigt, wie viel Haltbarkeit bleibt. „Unter Schwelle“ zeigt sie erst, "
        .. "wenn ein Teil darunter fällt. Unter 20 % wird sie rot und nennt die Zahl, auch über der Schwelle.")
    s.enable(s.check("Name und Stufe neben dem Ausrüstungsplatz", get("names"), set("names"), apply), classic)
    s.check("Verzauberung neben dem Platz nennen", get("enchants"), set("enchants"), apply)
    s.note("Die Stufe steht dann neben dem Platz statt auf dem Symbol. Liegt sie deutlich unter deinem Schnitt, "
        .. "ist sie bernsteinfarben.")
    s.row("Reiter des Fensters", UI.Choice(f, { { "bottom", "Unten als Text" }, { "side", "Seitlich als Bild" } },
        get("tabs"), set("tabs"), apply))
    s.check("Rollbalken der Werteliste zeigen", get("statsBar"), set("statsBar"), apply)
    s.check("Trefferchance, Tempo und Waffenkunde auch bei 0 zeigen", get("zeroStats"), set("zeroStats"), apply)
    s.note("Blizzard blendet diese Werte aus, solange sie 0 sind. Abschalten wirkt beim nächsten Öffnen des Fensters.")
    s.check("Gegenstandsstufe, Haltbarkeit und Reparaturkosten im Kopf des Charakter-Reiters", get("average"), set("average"), apply)
    s.check("Leiste der Ausrüstungssets unter den Waffen", get("setBar"), set("setBar"), apply)
    s.note("Ein Klick auf ein Set legt es an, das angelegte trägt den goldenen Rand. „+“ speichert die angelegte "
        .. "Ausrüstung als neues Set. Im Kampf wechselt BoroUI kein Set.")
    s.check("Betrachten-Fenster: Qualitätsrahmen, Stufe je Platz und Durchschnitt", get("inspect"), set("inspect"), apply)
    s.row("Kontur der Zahlen", UI.Dropdown(f, 200, function() return ns.Look:OutlineChoices(true) end,
        get("textEdge"), set("textEdge"), apply))
end
