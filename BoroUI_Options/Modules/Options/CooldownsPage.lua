local ns = BoroUI_NS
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

-- Colour of a bar: a Theme colour or a free one; the field for the free one stands beside the
-- list while it is chosen.
local function colorRow(s, f, label, get, set, getRGB, setRGB, apply)
    local UI = ns.UI
    local list = UI.Dropdown(f, 180, colorChoices, get, set, function() apply() s.refresh() end)
    local swatch = UI.ColorSwatch(list, getRGB, setRGB, apply)
    swatch:SetPoint("LEFT", list, "RIGHT", 8, 0)
    local refresh = list.Refresh
    function list:Refresh()
        refresh(self)
        swatch:Refresh()
        swatch:SetShown(get() == "custom")
    end
    list.swatch = swatch  -- tests
    return s.row(label, list)
end

local function sizeRow(s, f, label, o, key, min, max, apply)
    s.row(label, ns.UI.Stepper(f, function() return o()[key] end, function(v) o()[key] = v end, min, max, 0.5, pt, apply))
end

-- One choice for the seconds on all three kinds of symbols; other stored sizes keep working and
-- show no choice.
local NUM_SIZES = {
    small = { essential = 16, utility = 11, buffIcons = 13 },
    medium = { essential = 20, utility = 13, buffIcons = 16 },
    large = { essential = 24, utility = 16, buffIcons = 19 },
}
local function numSizeGet()
    local now = cd().numSize
    for name, sizes in pairs(NUM_SIZES) do
        local same = true
        for key, size in pairs(sizes) do same = same and now[key] == size end
        if same then return name end
    end
end
local function numSizeSet(name)
    for key, size in pairs(NUM_SIZES[name]) do cd().numSize[key] = size end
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
    P.numSize = s.row("Größe der Abklingzahlen", UI.Choice(f, { { "small", "Klein" }, { "medium", "Mittel" }, { "large", "Groß" } },
        numSizeGet, numSizeSet, apply))
    s.fine()
    sizeRow(s, f, "Größe der Stapelzahl", cd, "stackSize", 8, 24, apply)
    s.fineEnd()
    s.note("Blizzards Leuchten bei einem Proc, die rote Markierung außer Reichweite und der Debuff-Rand bleiben, "
        .. "wie sie sind: sie zeigen einen Zustand.")
end

local function bars(s, f)
    local UI, CD = ns.UI, ns.CooldownSkin
    local function apply() CD.Apply() end
    s.area("bars", "Buff-Balken")
    s.section("Balken", "Blizzards Balken der verfolgten Buffs")
    s.row("Textur", UI.Dropdown(f, 200, function() return ns.Look:BarChoices() end,
        function() return cd().barTexture end, function(v) cd().barTexture = v end, apply))
    P.barColor = colorRow(s, f, "Farbe", function() return cd().barColor end, function(v) cd().barColor = v end,
        function() return cd().barRGB end, function(rgb) cd().barRGB = rgb end, apply)
    sizeRow(s, f, "Textgröße", cd, "barSize", 8, 24, apply)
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
    f.swing.skin = skinCheck(s, "SwingTimer", "Blizzards Swingtimer mit BoroUI-Skin")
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
        f.swing.colors[key] = colorRow(s, f, "Farbe", function() return sw().colors[key] end,
            function(v) sw().colors[key] = v end, function() return sw().rgb[key] end,
            function(rgb) sw().rgb[key] = rgb end, apply)
        local box = s.row("Eigene Beschriftung", UI.Input(f, 200, "leer = Blizzards Text"))
        box:HookScript("OnTextChanged", function(self, user)
            if not user then return end
            UI.Edit(box, function()
                sw().labels[key] = self:GetText() or ""
                apply()
            end, box)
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
    sizeRow(s, f, "Größe", sw, "size", 8, 28, apply)
    s.check("Beschriftung zeigen", function() return sw().showLabel end, function(v) sw().showLabel = v end, apply)
    s.check("Zeit zeigen", function() return sw().showTime end, function(v) sw().showTime = v end, apply)

    s.section("Blizzards Layout", "Was Blizzards Edit Mode je Balken speichert")
    local bars = {}
    for i, b in ipairs(SW.BARS) do bars[i] = { b.key, b.label } end
    f.swing.write = s.check("BoroUI schreibt in Blizzards Layout",
        function() return sw().blizzWrite == true end, function(v) sw().blizzWrite = v and true or false end)
    s.row("Balken", UI.Choice(f, bars, function() return P.bar end, function(v) P.bar = v end, function() s.refresh() end))
    f.swing.status = LO.Status(s, layout)
    LO.Rows(s, f, layout, "swing", f.swing)
    s.note("Beschriftung und Zeit gibt es zweimal: Sie erscheinen nur, wenn sie hier und in der Karte „Schrift“ an sind.")
    s.note("Vorgabe aus: dann ändert sie nur der Edit Mode. Eingeschaltet schreibt BoroUI die Werte in Blizzards aktives "
        .. "Layout, Blizzard wendet es selbst an. Nur außerhalb des Kampfes, nicht bei offenem Edit Mode, ohne Rückgängig. "
        .. "/boro swinglayout zeigt, was BoroUI liest.")
    f.swing.own = LO.OwnButton(s, layout)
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
        switch = { label = "Blizzards Cooldown Manager mit BoroUI-Skin",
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
