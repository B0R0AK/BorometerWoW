local ns = BoroUI_NS
local L = ns.L

-- Settings page "Infoleiste" and the section "Ruhemodus" of the page "Komfort". Both parts are off
-- until the player switches them on.
local P = {}
ns.HudPage = P

P.AREAS = { { "info", "Infoleiste" } }

-- Mover ids to areas.
function P.AreaOf(id)
    if id == "InfoBar" then return "info" end
end

-- A field of the info bar on or off. false, not nil: an empty place would take the default
-- again at the next login.
function P.SetField(key, on)
    ns.Config:Get("infobar").fields[key] = on and true or false
end

local pct, sec = ns.Theme.Pct, ns.Theme.Sec
local function pt(v) return ("%s pt"):format(v) end

-- Getter, setter and "apply" for one config section and its module.
local function kit(section, module, sheet)
    local function o() return ns.Config:Get(section) end
    return function(k) return function() return o()[k] end end,
        function(k) return function(v) o()[k] = v end end,
        function() module:Apply() sheet.refresh() end,
        function() return o().enabled end
end

function P.Build()
    local UI, Look = ns.UI, ns.Look
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body(), areas = P.AREAS })
    local g, st, apply, on = kit("infobar", ns.InfoBar, s)
    local ON = "Infoleiste zeigen"
    local function bar() return ns.Config:Get("infobar") end

    s.section("Größe und Platz")
    local size = ns.SizeRows.InfoBar()
    s.steps(size.steps)
    s.rows(size)

    s.section("Felder", "Was in der Leiste steht")
    local fields = ns.FieldTable.Build(f, on, P.SetField, function() apply() ns.MinimapOptions.Apply() end)
    s.custom(fields, fields:GetHeight())
    f.fieldTable = fields  -- tests
    -- The search finds every field in the table.
    for _, key in ipairs(ns.InfoBar.Keys()) do s.search(ns.MinimapFields.DEFS[key].label, fields) end
    s.action("Infofelder der Minimap …", 220, "Kopf- oder Fußleiste je Feld und was einzelne Felder zeigen: Seite „Minimap“",
        function() ns.Settings:Open("minimap", "fields") end)

    s.section("Schrift")
    s.needs(on, ON)
    -- Each picture is written in its own font.
    local function fonts(key)
        return UI.SwatchPick(f, "font", function() return Look:TextFontChoices() end, g(key), st(key), apply,
            function(k) return Look:FontPath(k) end)
    end
    s.row("Schrift der Zahl", fonts("valueFont"))
    s.row("Größe der Zahl", UI.Stepper(f, g("size"), st("size"), 9, 24, 1, pt, apply))
    s.more(true)
    s.row("Schrift der Bezeichnung", fonts("labelFont"))
    s.row("Größe der Bezeichnung", UI.Stepper(f, g("labelSize"), st("labelSize"), 8, 18, 1, pt, apply))
    s.row("Umriss", ns.DesignKit.OutlinePicker(f, 240, function(k) return bar()[k] end,
        function(k, v) bar()[k] = v end, apply))
    s.more(false)

    s.section("Aussehen")
    s.needs(on, ON)
    s.row("Hintergrund", UI.SwatchPick(f, "plan", { { "off", "Aus" }, { "light", "Leicht" }, { "strong", "Kräftig" } }, function()
        if not bar().plate then return "off" end
        return bar().alpha < 0.65 and "light" or "strong"
    end, function(v)
        bar().plate = v ~= "off"
        if v ~= "off" then bar().alpha = v == "light" and 0.45 or 0.85 end
    end, apply, UI.PLANS.info))
    s.note("Warnfarben: Taschen fast voll, Rüstung unter 50 % oder Latenz über 200 ms färben Rand und Text hell, "
        .. "volle Taschen, Rüstung unter 25 % oder Latenz über 400 ms rot.")

    s.section("Uhr", "Gilt auch für das Uhrfeld an der Minimap; deren eigene Uhr bleibt, wie sie ist")
    s.needs(function() return on() and bar().fields.clock == true or ns.MinimapFields.Place("clock") ~= "off" end,
        "das Feld „Uhr“ in Leiste oder Minimap")
    local function clock() apply() ns.MinimapFields.Update("clock") end
    s.row("Zeit", UI.Choice(f, { { "blizz", "Wie Blizzard" }, { "local", "Ortszeit" }, { "server", "Serverzeit" } },
        g("clockTime"), st("clockTime"), clock))
    s.row("Format", UI.Choice(f, { { "blizz", "Wie Blizzard" }, { "24", "24\194\160h" }, { "12", "12\194\160h" } },
        g("clockFormat"), st("clockFormat"), clock))

    ns.FlatHead.Attach(s, f, {
        title = "Infoleiste",
        switch = { label = ON, get = g("enabled"), set = function(v) st("enabled")(v) ns.InfoBar:Apply() end,
            onChange = ns.Settings.RefreshNav,
            hint = "Uhr, Gold, Taschen und mehr als kleine dunkle Kacheln an einem festen Platz. Ein Klick auf ein Feld öffnet, was dazugehört." },
        buttons = { { "move", "Verschieben", 84, function() ns.BlizzardPage.MoveOne("InfoBar") end, "Die Leiste an ihren Platz ziehen" } },
        preview = ns.InfoBarPreview.Build,
    })
    return s.finish()
end

-- The section "Ruhemodus" of the page "Komfort".
function P.Rest(s, f)
    local UI = ns.UI
    local ON = "Ruhemodus einschalten"
    local g, st, apply, on = kit("restmode", ns.RestMode, s)
    s.section("Ruhemodus", "Außerhalb des Kampfs werden BoroUIs Teile durchscheinend; nichts verschiebt sich")
    s.check(ON, g("enabled"), st("enabled"), apply)
    s.note("Außerhalb des Kampfs werden BoroUIs Teile durchscheinend; nichts verschiebt sich")
    s.needs(on, ON)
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
    s.more(true)
    s.row("Wartezeit", UI.Stepper(f, g("delay"), st("delay"), 0, 30, 1, sec, apply))
    s.check("Auch Blizzards Chatfenster", g("chat"), st("chat"), apply)
    s.more(false)
end
