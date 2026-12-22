local _, ns = ...
local L = ns.L

-- Settings page "Infoleiste und Ruhe": info bar and rest mode. Both are off until the player switches them on.
local P = {}
ns.HudPage = P

P.AREAS = { { "info", "Infoleiste" }, { "rest", "Ruhemodus" } }
P.area = "info"

-- Mover ids to areas.
function P.AreaOf(id)
    if id == "InfoBar" then return "info" end
end

-- A field of the info bar on or off. false, not nil: an empty place would take the default
-- again at the next login.
function P.SetField(key, on)
    ns.Config:Get("infobar").fields[key] = on and true or false
end

local px, pct, sec = ns.Theme.Px, ns.Theme.Pct, ns.Theme.Sec
local function pt(v) return ("%s pt"):format(v) end

function P.Build()
    local UI = ns.UI
    local Head = ns.PageHead
    local s, f
    -- Getter, setter and "apply" for one config section and its module.
    local function kit(section, module)
        local function o() return ns.Config:Get(section) end
        return function(k) return function() return o()[k] end end,
            function(k) return function(v) o()[k] = v end end,
            function() module:Apply() if s then s.refresh() end end,
            function() return o().enabled end
    end
    s, f = Head.Sheet({
        page = "hud", areas = P.AREAS,
        get = function() return P.area end, set = function(k) P.area = k end,
        tiles = {
            ns.BlizzardPage.MoveTile("Infoleiste verschieben", "Die Leiste an ihren Platz ziehen", "InfoBar"),
        },
    })

    -- Infoleiste.
    local g, st, apply, on = kit("infobar", ns.InfoBar)
    s.area("info", "Infoleiste")
    s.section("Infoleiste", "Gold, Taschen, Haltbarkeit und mehr als kleine Marken an einem festen Platz")
    s.check("Infoleiste zeigen", g("enabled"), st("enabled"), apply)
    s.note("Die Felder sind dieselben wie an der Minimap: ein Klick auf ein Feld öffnet, was dazugehört.")
    s.section("Felder", "Was in der Leiste steht")
    s.needs(on)
    for _, key in ipairs(ns.InfoBar.Keys()) do
        local def = ns.MinimapFields.DEFS[key]
        s.check(def.label, function() return ns.Config:Get("infobar").fields[key] == true end,
            function(v) P.SetField(key, v) end, apply)
    end
    s.needs(nil)
    s.action("Reihenfolge ändern …", 200, "Die Reihenfolge gilt für Infoleiste und Minimap und steht auf der Seite „Minimap“",
        function() ns.Settings:Open("minimap", "fields") end)
    s.section("Aussehen")
    s.needs(on)
    s.row("Schriftgröße", UI.Stepper(f, g("size"), st("size"), 9, 18, 1, pt, apply))
    s.row("Höhe", UI.Stepper(f, g("height"), st("height"), 16, 40, 2, px, apply))
    s.row("Abstand der Marken", UI.Stepper(f, g("space"), st("space"), 0, 20, 1, px, apply))
    s.check("Untereinander statt nebeneinander", g("vertical"), st("vertical"), apply)
    s.check("Fläche unter den Marken", g("plate"), st("plate"), apply)
    s.row("Deckkraft", UI.Stepper(f, g("alpha"), st("alpha"), 0.1, 1, 0.05, pct, apply))
    s.note("Warnfarben: Taschen fast voll, Rüstung unter 50 % oder Latenz über 200 ms färben Rand und Text hell, "
        .. "volle Taschen, Rüstung unter 25 % oder Latenz über 400 ms rot.")

    -- Ruhemodus.
    g, st, apply, on = kit("restmode", ns.RestMode)
    s.area("rest", "Ruhemodus")
    s.section("Ruhemodus", "Außerhalb des Kampfs werden BoroUIs Teile durchscheinend; nichts verschiebt sich")
    s.check("Ruhemodus einschalten", g("enabled"), st("enabled"), apply)
    s.needs(on)
    s.row("Deckkraft in Ruhe", UI.Stepper(f, g("alpha"), st("alpha"), 0.1, 0.9, 0.05, pct, apply))
    s.row("Wartezeit", UI.Stepper(f, g("delay"), st("delay"), 0, 30, 1, sec, apply))
    s.check("Ein Ziel holt alles zurück", g("target"), st("target"), apply)
    s.check("Die Maus über einem Teil holt alles zurück", g("mouse"), st("mouse"), apply)
    s.check("Auch Blizzards Chatfenster", g("chat"), st("chat"), apply)
    s.note("Der Kampf holt immer alles zurück. Teile, die schon selbst ausgeblendet oder durchscheinend sind, "
        .. "fasst der Ruhemodus nicht an.")

    return Head.Finish(s, f, P.area)
end
