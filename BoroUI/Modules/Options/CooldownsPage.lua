local _, ns = ...
local L = ns.L

-- Settings page "Abklingzeiten": looks of Blizzard's Cooldown Manager and Forever's swing timer.
-- Place and size stay Blizzard's.
local P = {}
ns.CooldownsPage = P

P.AREAS = { { "icons", "Symbole" }, { "bars", "Buff-Balken" } }
P.area = "icons"
P.bar = "main"   -- the swing timer bar whose Blizzard settings show

local function pt(v) return ("%s pt"):format(v) end
local function cd() return ns.Config:Get("cooldowns") end
local function sw() return ns.Config:Get("swing") end

-- A skin's switch: works after /reload.
local function skinCheck(s, name, label)
    local Skin = ns.Skin
    local start = Skin:IsEnabled(name)
    local c = s.check(label, function() return Skin:IsEnabled(name) end, function(v) Skin:SetEnabled(name, v) end)
    c.Refresh0 = c.Refresh
    function c:Refresh() self:Refresh0(Skin:IsEnabled(name) ~= start and L("nach /reload") or nil) end
    return c
end

local function colorChoices()
    local out = {}
    for i, c in ipairs(ns.CooldownSkin.COLORS) do out[i] = c end
    out[#out + 1] = { "custom", "Eigene Farbe" }
    return out
end

-- Colour of a bar: a Theme colour or a free one.
local function colorRows(s, f, label, get, set, getRGB, setRGB, apply)
    local UI = ns.UI
    s.row(label, UI.Dropdown(f, 180, colorChoices, get, set, function() apply() s.refresh() end))
    return s.row("", UI.ColorSwatch(f, getRGB, function(rgb) setRGB(rgb) set("custom") end,
        function() apply() s.refresh() end, function() return get() == "custom" end))
end

local function fontRows(s, f, o, font, size, edgeKey, apply, min, max)
    local UI = ns.UI
    s.row("Schrift", UI.Dropdown(f, 200, function() return ns.Look:TextFontChoices(false) end,
        function() return o()[font] end, function(v) o()[font] = v end, apply))
    if size then
        s.row("Größe", UI.Stepper(f, function() return o()[size] end, function(v) o()[size] = v end,
            min or 8, max or 24, 0.5, pt, apply))
    end
    s.row("Kontur", UI.Dropdown(f, 200, function() return ns.Look:OutlineChoices(true) end,
        function() return o()[edgeKey] end, function(v) o()[edgeKey] = v end, apply))
end

local function icons(s, f)
    local UI, CD = ns.UI, ns.CooldownSkin
    local function apply() CD.Apply() end
    s.area("icons", "Symbole")
    s.section("Anzeigen", "Welche Anzeigen des Cooldown Managers BoroUI gestaltet")
    for _, v in ipairs(CD.VIEWERS) do
        s.check(v.label, function() return cd().show[v.key] ~= false end, function(x) cd().show[v.key] = x and true or false end, apply)
    end
    s.note("Einschalten wirkt sofort, Ausschalten nach /reload. Welche Zauber die Anzeigen zeigen, wo sie stehen und wie "
        .. "groß sie sind, bestimmt Blizzard: Edit Mode und Blizzards Abklingzeiten-Einstellungen (Kacheln oben).")

    s.section("Symbole", "Wichtige und nützliche Abklingzeiten, verfolgte Buffs, das Symbol der Buff-Balken")
    s.row("Form", UI.Choice(f, { { "square", "Eckig" }, { "round", "Rund" } },
        function() return cd().shape end, function(v) cd().shape = v end, apply))
    s.check("Feiner Rand um die Symbole", function() return cd().border end, function(v) cd().border = v end, apply)
    s.note("Blizzards Leuchten bei einem Proc, die rote Markierung außer Reichweite und der Debuff-Rahmen bleiben, "
        .. "wie sie sind: sie zeigen einen Zustand.")

    s.section("Zahl der Abklingzeit", "Die Sekunden auf dem Symbol")
    fontRows(s, f, cd, "numFont", nil, "numEdge", apply)
    s.sub("Größe je Anzeige")
    for _, v in ipairs(CD.VIEWERS) do
        if not v.bars then
            s.row(v.label, UI.Stepper(f, function() return cd().numSize[v.key] or v.num end,
                function(x) cd().numSize[v.key] = x end, 8, 32, 1, pt, apply))
        end
    end
    s.section("Stapel und Aufladungen", "Die kleine Zahl unten rechts")
    fontRows(s, f, cd, "stackFont", "stackSize", "stackEdge", apply)
end

local function bars(s, f)
    local UI, CD = ns.UI, ns.CooldownSkin
    local function apply() CD.Apply() end
    s.area("bars", "Buff-Balken")
    s.section("Balken", "Blizzards Balken der verfolgten Buffs")
    s.row("Textur", UI.Dropdown(f, 200, function() return ns.Look:BarChoices() end,
        function() return cd().barTexture end, function(v) cd().barTexture = v end, apply))
    P.barColor = colorRows(s, f, "Farbe", function() return cd().barColor end, function(v) cd().barColor = v end,
        function() return cd().barRGB end, function(rgb) cd().barRGB = rgb end, apply)
    s.section("Name und Zeit", "Der Name steht leise links, die Zeit rechts")
    fontRows(s, f, cd, "barFont", "barSize", "barEdge", apply)
    s.note("Ob die Balken Symbol, Name oder beides zeigen und wie breit sie sind, stellst du im Edit Mode ein.")
end

local function swing(s, f)
    local UI, SW, LO = ns.UI, ns.SwingSkin, ns.MeterLayoutOptions
    local function apply() SW.Apply() end
    local function layout() return ns.SwingLayout[P.bar] end
    f.swing = {}
    s.area("swing", "Swingtimer")
    -- Its own switch first: the head switch is the Cooldown Manager's only.
    s.section("Swingtimer", "Eigener Schalter, unabhängig vom Cooldown Manager")
    f.swing.skin = skinCheck(s, "SwingTimer", "Blizzards Swingtimer im BoroUI-Look")
    s.note("Blizzards Schlagbalken in WoW Forever: Haupthand, Nebenhand, Distanz. Ein- und Ausschalten wirkt nach /reload.")
    if not SW.Available() then
        s.note("Dieser Client hat Blizzards Swingtimer nicht (es gibt ihn nur in WoW Forever). Die Einstellungen bleiben ohne Wirkung.")
    end
    s.note("Vorschau: Die Balken siehst du im Edit Mode (dort unter „Expand options“ den Swingtimer anhaken) und im Kampf.")
    s.row("Textur", UI.Dropdown(f, 200, function() return ns.Look:BarChoices() end,
        function() return sw().texture end, function(v) sw().texture = v end, apply))

    s.section("Farbe und Beschriftung je Balken", "Leeres Feld: Blizzards Text („Main Hand“, „Off Hand“, „Ranged“)")
    f.swing.labels, f.swing.colors = {}, {}
    for _, b in ipairs(SW.BARS) do
        local key = b.key
        s.sub(b.label)
        f.swing.colors[key] = colorRows(s, f, "Farbe", function() return sw().colors[key] end,
            function(v) sw().colors[key] = v end, function() return sw().rgb[key] end,
            function(rgb) sw().rgb[key] = rgb end, apply)
        local box = s.row("Eigene Beschriftung", UI.Input(f, 200, "leer = Blizzards Text"))
        box:HookScript("OnTextChanged", function(self, user)
            if not user then return end
            sw().labels[key] = self:GetText() or ""
            apply()
        end)
        function box:Refresh()
            if not self:HasFocus() then self:SetText(sw().labels[key] or "") end
        end
        s.watch(box)
        f.swing.labels[key] = box
    end
    s.note("Die Beschriftung ist ein eigener Text von BoroUI an derselben Stelle; Blizzards Text wird nur unsichtbar. "
        .. "Die Zeit rechts schreibt Blizzard in jedem Bild neu, BoroUI liest sie nicht: Platzhalter wie {zeit} gibt es deshalb nicht.")

    s.section("Schrift", "Beschriftung links und Zeit rechts")
    fontRows(s, f, sw, "font", "size", "edge", apply, 8, 28)
    s.check("Beschriftung zeigen", function() return sw().showLabel end, function(v) sw().showLabel = v end, apply)
    s.check("Zeit zeigen", function() return sw().showTime end, function(v) sw().showTime = v end, apply)

    s.section("Größe und Sichtbarkeit", "Blizzards eigene Einstellungen je Balken, aus dem Edit-Mode-Layout")
    local bars = {}
    for i, b in ipairs(SW.BARS) do bars[i] = { b.key, b.label } end
    f.swing.write = s.check("Blizzards Swingtimer-Einstellungen von BoroUI aus ändern",
        function() return sw().blizzWrite == true end, function(v) sw().blizzWrite = v and true or false end)
    s.row("Balken", UI.Choice(f, bars, function() return P.bar end, function(v) P.bar = v end, function() s.refresh() end))
    f.swing.status = LO.Status(s, layout)
    LO.Rows(s, f, layout, "swing", f.swing)
    s.note("Vorgabe aus: dann ändert sie nur der Edit Mode. Eingeschaltet schreibt BoroUI die Werte in Blizzards aktives "
        .. "Layout, Blizzard wendet es selbst an. Nur außerhalb des Kampfes, nicht bei offenem Edit Mode, ohne Rückgängig. "
        .. "/boro swinglayout zeigt, was BoroUI liest.")
    local own
    own = s.action("Eigenes Layout anlegen", 220,
        "Nur wenn eine Vorlage von Blizzard aktiv ist: kopiert sie als Konto-Layout „BoroUI“ und wählt es aus",
        function()
            local ok, why = layout().CreateOwn()
            local p = ns.Debug.Print
            if ok then p(L("Layout „%s“ angelegt."):format(why))
            elseif why == "own" then p("Das aktive Layout ist schon ein eigenes.")
            elseif why == "full" then p("Blizzard erlaubt keine weiteren Konto-Layouts. Lösche eines im Edit Mode.")
            elseif why == "name" or why == "none" then p("Das ging nicht. Lege das Layout im Edit Mode an.")
            else p(layout().ReasonText(why)) end
            s.refresh()
        end)
    function own:Refresh() self:SetAlpha(layout().Locked() == "preset" and 1 or 0.45) end
    s.watch(own)
    f.swing.own = own
end

function P.Build()
    local Head = ns.PageHead
    local Skin = ns.Skin
    local tiles = {
        { "editmode", "Edit Mode öffnen", "Platz, Größe, Anzahl und Sichtbarkeit der Anzeigen; der Swingtimer zeigt sich dort",
            function() Head.CloseSettings() end, macro = _G.SLASH_EDITMODE1 or "/editmode" },
    }
    -- Blizzard's own cooldown settings through a secure tile.
    if type(_G.SLASH_COOLDOWNMANAGER1) == "string" then
        tiles[#tiles + 1] = { "blizzard", "Blizzards Abklingzeiten-Einstellungen", "Welche Zauber und Buffs die Anzeigen zeigen",
            function() Head.CloseSettings() end, macro = _G.SLASH_COOLDOWNMANAGER1 }
    end
    local s, f = Head.Sheet({
        page = "cooldowns", areas = P.AREAS,
        get = function() return P.area end, set = function(k) P.area = k end,
        switch = { label = "Blizzards Cooldown Manager im BoroUI-Look",
            get = function() return Skin:IsEnabled("CooldownManager") end,
            set = function(v) Skin:SetEnabled("CooldownManager", v) end,
            hint = "Symbole und Balken von Blizzards Abklingzeiten-Anzeige. Ein- und Ausschalten wirkt nach /reload." },
        tiles = tiles,
    })
    icons(s, f)
    bars(s, f)
    return Head.Finish(s, f, P.area)
end

-- Page "Swingtimer".
function P.BuildSwing()
    local Head = ns.PageHead
    local s, f = Head.Sheet({
        page = "swing",
        tiles = {
            { "editmode", "Edit Mode öffnen", "Platz und Größe der Schlagbalken; der Swingtimer zeigt sich dort",
                function() Head.CloseSettings() end, macro = _G.SLASH_EDITMODE1 or "/editmode" },
        },
    })
    swing(s, f)
    P.frame = f
    return Head.Finish(s, f, "swing")
end

-- Layout, combat or Edit Mode changed: the open page follows.
local function changed()
    local f = P.frame
    if f and f:IsVisible() and f.Refresh then f:Refresh() end
end
for _, b in ipairs({ "main", "off", "ranged" }) do ns.SwingLayout[b].Changed = changed end
