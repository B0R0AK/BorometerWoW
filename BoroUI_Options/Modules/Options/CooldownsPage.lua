local ns = BoroUI_NS
local L = ns.L

-- Settings pages "Abklingzeiten" (looks of Blizzard's Cooldown Manager) and "Swingtimer" (Forever's).
-- Place and size stay Blizzard's.
local P = {}
ns.CooldownsPage = P

P.area = "main"  -- the pick of the page "Swingtimer"
P.bar = "main"   -- its bar; under "Für alle" the one before

local function pt(v) return ("%s pt"):format(v) end
local function cd() return ns.Config:Get("cooldowns") end
local function sw() return ns.Config:Get("swing") end

-- The head's switch of a page that is one skin.
local function skinSwitch(name, label, hint)
    return { label = label, hint = hint, reload = true, onChange = ns.Settings.RefreshNav,
        get = function() return ns.Skin:IsEnabled(name) end, set = function(v) ns.Skin:SetEnabled(name, v) end }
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
    return nil
end
local function numSizeSet(name)
    for key, size in pairs(NUM_SIZES[name]) do cd().numSize[key] = size end
end

local function textureRow(s, f, o, key, apply)
    s.row("Textur", ns.UI.Dropdown(f, 200, function() return ns.Look:BarChoices() end,
        function() return o()[key] end, function(v) o()[key] = v end, apply))
end

function P.Build()
    local UI, CD = ns.UI, ns.CooldownSkin
    local function apply() CD.Apply() end
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body(),
        places = { icons = { nil, "Symbole" }, bars = { nil, "Buff-Balken" } } })
    s.section("Größe und Platz")
    P.editTile = ns.FlatHead.EditMode(s, f, "Platz, Größe, Anzahl und Sichtbarkeit der Anzeigen stellt Blizzard ein")
    if type(_G.SLASH_COOLDOWNMANAGER1) == "string" then
        ns.FlatHead.MacroTile(s, f, "Blizzards Abklingzeiten-Einstellungen", "Welche Zauber und Buffs die Anzeigen zeigen",
            _G.SLASH_COOLDOWNMANAGER1)
    end
    s.section("Anzeigen")
    for _, v in ipairs(CD.VIEWERS) do
        s.check(v.label, function() return cd().show[v.key] ~= false end, function(x) cd().show[v.key] = x and true or false end, apply)
        s.note("Mit BoroUI-Skin. Einschalten wirkt sofort, Ausschalten nach /reload.")
    end
    s.section("Symbole")
    s.row("Form", UI.Choice(f, { { "square", "Eckig" }, { "round", "Rund" } },
        function() return cd().shape end, function(v) cd().shape = v end, apply))
    s.section("Buff-Balken")
    textureRow(s, f, cd, "barTexture", apply)
    P.barColor = colorRow(s, f, "Farbe", function() return cd().barColor end, function(v) cd().barColor = v end,
        function() return cd().barRGB end, function(rgb) cd().barRGB = rgb end, apply)
    s.section("Texte")
    P.numSize = s.row("Größe der Abklingzahlen", UI.Choice(f, { { "small", "Klein" }, { "medium", "Mittel" }, { "large", "Groß" } },
        numSizeGet, numSizeSet, apply))
    sizeRow(s, f, "Größe der Stapelzahl", cd, "stackSize", 8, 24, apply)
    sizeRow(s, f, "Schriftgröße der Balken", cd, "barSize", 8, 24, apply)
    ns.FlatHead.Attach(s, f, { title = "Abklingzeiten",
        switch = skinSwitch("CooldownManager", "Blizzards Cooldown Manager mit BoroUI-Skin",
            "Symbole und Balken von Blizzards Abklingzeiten-Anzeige") })
    return s.finish()
end

-- Page "Swingtimer": a pick per bar, and "Für alle".
function P.BuildSwing()
    local UI, SW, LO = ns.UI, ns.SwingSkin, ns.MeterLayoutOptions
    local function apply() SW.Apply() end
    local function layout() return ns.SwingLayout[P.bar] end
    local areas, bars, all = {}, {}, { "general" }
    for i, b in ipairs(SW.BARS) do areas[i], bars[i] = { b.key, b.label }, b.key end
    areas[#areas + 1] = { "general", "Für alle" }
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body(), areas = areas, area = P.area, shared = "general",
        sharedText = "Für alle Balken: %d ›" })
    f.swing = {}
    P.frame = f
    s.section("Größe und Platz")
    if not SW.Available() then
        s.text("Dieser Client hat Blizzards Swingtimer nicht (es gibt ihn nur in WoW Forever). Die Einstellungen bleiben ohne Wirkung.")
    end
    f.swing.edit = ns.FlatHead.EditMode(s, f, "Die Balken siehst du dort (unter „Expand options“ anhaken) und im Kampf")
    s.only(bars)
    f.swing.write = s.check("In Blizzards Layout schreiben",
        function() return sw().blizzWrite == true end, function(v) sw().blizzWrite = v and true or false end)
    s.note("Aus: die Werte darunter ändert nur der Edit Mode. An: BoroUI schreibt sie in Blizzards aktives Layout, nur außerhalb des Kampfes, nicht bei offenem Edit Mode, ohne Rückgängig.")
    s.search("BoroUI schreibt in Blizzards Layout", f.cells[#f.cells])
    f.swing.status = LO.Status(s, layout)
    LO.Rows(s, f, layout, "swing", f.swing)
    s.fine()
    f.swing.own = LO.OwnButton(s, layout)
    s.fineEnd()

    s.section("Aussehen")
    f.swing.color = colorRow(s, f, "Farbe", function() return sw().colors[P.bar] end,
        function(v) sw().colors[P.bar] = v end, function() return sw().rgb[P.bar] end,
        function(rgb) sw().rgb[P.bar] = rgb end, apply)
    local box = s.row("Eigene Beschriftung", UI.Input(f, 160, "leer = Blizzards Text"))
    s.note("Leeres Feld: Blizzards Text („Main Hand“, „Off Hand“, „Ranged“)")
    box:HookScript("OnTextChanged", function(self, user)
        if not user then return end
        UI.Edit(box, function()
            sw().labels[P.bar] = self:GetText() or ""
            apply()
        end, box)
    end)
    function box:Refresh()
        if not self:HasFocus() then self:SetText(sw().labels[P.bar] or "") end
    end
    f.swing.label = box
    s.only(all)
    textureRow(s, f, sw, "texture", apply)
    s.section("Texte")
    local both = "Erscheint nur, wenn sie auch in Blizzards Layout des Balkens an ist"
    s.check("Beschriftung zeigen", function() return sw().showLabel end, function(v) sw().showLabel = v end, apply)
    s.note(both)
    s.check("Zeit zeigen", function() return sw().showTime end, function(v) sw().showTime = v end, apply)
    s.note(both)
    sizeRow(s, f, "Schriftgröße", sw, "size", 8, 28, apply)

    ns.FlatHead.Attach(s, f, { title = "Swingtimer",
        switch = skinSwitch("SwingTimer", "Blizzards Swingtimer mit BoroUI-Skin", "Blizzards Schlagbalken: Haupthand, Nebenhand, Distanz"),
        onArea = function(k)
            P.area = k
            if k ~= "general" then P.bar = k end
        end })
    return s.finish()
end

-- Layout, combat or Edit Mode changed: the open page follows.
local function changed()
    local f = P.frame
    if f and f:IsVisible() and f.Refresh then f:Refresh() end
end
for _, b in ipairs({ "main", "off", "ranged" }) do ns.SwingLayout[b].Changed = changed end
