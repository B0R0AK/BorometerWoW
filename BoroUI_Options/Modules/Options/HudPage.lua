local ns = BoroUI_NS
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

local pct, px, sec = ns.Theme.Pct, ns.Theme.Px, ns.Theme.Sec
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
    s.section("Infoleiste", "Uhr, Gold, Taschen und mehr als kleine dunkle Kacheln an einem festen Platz")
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
    -- Font pickers: each entry of the list is written in its own font.
    local Look = ns.Look
    local function fonts(key)
        return UI.Dropdown(f, 240, function() return Look:TextFontChoices() end, g(key), st(key), apply,
            function(k) return Look:FontPath(k) end)
    end
    s.row("Schrift der Zahl", fonts("valueFont"))
    s.row("Größe der Zahl", UI.Stepper(f, g("size"), st("size"), 9, 24, 1, pt, apply))
    s.row("Schrift der Bezeichnung", fonts("labelFont"))
    s.row("Größe der Bezeichnung", UI.Stepper(f, g("labelSize"), st("labelSize"), 8, 18, 1, pt, apply))
    s.row("Umriss", ns.DesignKit.OutlinePicker(f, 240, function(k) return ns.Config:Get("infobar")[k] end,
        function(k, v) ns.Config:Get("infobar")[k] = v end, apply))
    s.row("Höhe der Kacheln", UI.Stepper(f, g("height"), st("height"), 16, 48, 1, px, apply))
    s.row("Abstand der Kacheln", UI.Stepper(f, g("space"), st("space"), 0, 30, 1, px, apply))
    s.check("Untereinander statt nebeneinander", g("vertical"), st("vertical"), apply)
    local function bar() return ns.Config:Get("infobar") end
    s.row("Hintergrund", UI.Choice(f, { { "off", "Aus" }, { "light", "Leicht" }, { "strong", "Kräftig" } }, function()
        if not bar().plate then return "off" end
        return bar().alpha < 0.65 and "light" or "strong"
    end, function(v)
        bar().plate = v ~= "off"
        if v ~= "off" then bar().alpha = v == "light" and 0.45 or 0.85 end
    end, apply))
    s.note("Warnfarben: Taschen fast voll, Rüstung unter 50 % oder Latenz über 200 ms färben Rand und Text hell, "
        .. "volle Taschen, Rüstung unter 25 % oder Latenz über 400 ms rot.")
    s.section("Uhr", "Gilt auch für das Uhrfeld an der Minimap; deren eigene Uhr bleibt, wie sie ist")
    s.needs(function()
        return on() and ns.Config:Get("infobar").fields.clock == true or ns.MinimapFields.Place("clock") ~= "off"
    end)
    local function clock() apply() ns.MinimapFields.Update("clock") end
    s.row("Zeit", UI.Choice(f, { { "blizz", "Wie Blizzard" }, { "local", "Ortszeit" }, { "server", "Serverzeit" } },
        g("clockTime"), st("clockTime"), clock))
    s.row("Format", UI.Choice(f, { { "blizz", "Wie Blizzard" }, { "24", "24\194\160h" }, { "12", "12\194\160h" } },
        g("clockFormat"), st("clockFormat"), clock))

    -- Ruhemodus.
    g, st, apply, on = kit("restmode", ns.RestMode)
    s.area("rest", "Ruhemodus")
    s.section("Ruhemodus", "Außerhalb des Kampfs werden BoroUIs Teile durchscheinend; nichts verschiebt sich")
    s.check("Ruhemodus einschalten", g("enabled"), st("enabled"), apply)
    s.needs(on)
    s.fine()
    s.row("Wartezeit", UI.Stepper(f, g("delay"), st("delay"), 0, 30, 1, sec, apply))
    s.check("Auch Blizzards Chatfenster", g("chat"), st("chat"), apply)
    s.fineEnd()
    s.row("Deckkraft in Ruhe", UI.Stepper(f, g("alpha"), st("alpha"), 0.1, 0.9, 0.05, pct, apply))
    local function rest() return ns.Config:Get("restmode") end
    s.row("Zurückholen bei", UI.Choice(f, { { "combat", "Kampf" }, { "target", "Auch Ziel" },
        { "mouse", "Auch Ziel und Maus" } }, function()
        local o = rest()
        if o.mouse then return o.target and "mouse" or nil end
        return o.target and "target" or "combat"
    end, function(v) rest().target, rest().mouse = v ~= "combat", v == "mouse" end, apply))
    s.note("Der Kampf holt immer alles zurück. Teile, die schon selbst ausgeblendet oder durchscheinend sind, "
        .. "fasst der Ruhemodus nicht an.")

    return Head.Finish(s, f, P.area)
end
