local _, ns = ...
local L = ns.L

-- Cards of the unit frame page that more than one area uses. Builders take the sheet api `s`,
-- the frame `f` and, per window, `key` (a frame key or a function giving one).
local B = {}
ns.OwnFramesBlocks = B
local Theme = ns.Theme
local C = Theme.color

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local px = ns.Theme.Px
local pct = ns.Theme.Pct
local function keyOf(key) return type(key) == "function" and key() or key end

-- Designs with a short sentence each.
B.DESIGNS = ns.OwnFramesModule.DESIGNS

-- Size and texts of one window.
function B.FrameBlock(s, f, key)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local function fc() return OF.FrameConfig(keyOf(key)) end
    local function apply() OF:ApplyChanged() s.refresh() end
    local function fg(k) return function() return fc()[k] end end
    local function fs_(k) return function(v) fc()[k] = v end end
    local typed = { edit = true }
    s.section("Größe, Texte und Farben", "Gilt nur für dieses Fenster")
    s.sub("Größe")
    -- Scale and sizes, the same fields as in the designer.
    for _, field in ipairs(OF.SizeFields(keyOf(key))) do
        -- The portrait's own size counts only in the design "Rund".
        s.needs(field[1] == "portraitSize" and function() return OF.StyleFor(keyOf(key)).round end or nil)
        s.row(field[2], OF.SizeStepper(UI, f, function() return keyOf(key) end, field, apply))
    end
    s.needs(nil)
    -- Two sizes multiply; the line says what comes out.
    local result = s.note(" ")
    function result:Refresh() self:SetText(OF.SizeResult(keyOf(key)) or "") end
    s.watch(result)
    result:Refresh()
    s.sub("Texte")
    s.check("Name", fg("showName"), fs_("showName"), apply)
    s.check("Leben als Text", fg("showHealth"), fs_("showHealth"), apply)
    s.check("Stufe", fg("showLevel"), fs_("showLevel"), apply)
    s.check("Kraft als Text (ab 8 px Kraftbalken)", fg("showPower"), fs_("showPower"), apply)
    -- Health text: own or as all.
    s.row("Lebenstext", UI.Choice(f, { { "all", "Wie alle" }, { "percent", "Prozent" }, { "value", "Zahl" },
        { "both", "Beides" }, { "none", "Aus" } }, function() return fc().text or "all" end,
        function(v) fc().text = v ~= "all" and v or nil end, apply))
    s.sub("Farben und Anordnung")
    -- Health colour: own or as all.
    s.row("Lebensfarbe", UI.Dropdown(f, 220, function()
        return { { "all", L("Wie alle") }, { "class", L("Klasse") }, { "reaction", L("Reaktion") }, { "fixed", L("Fest") },
            { "gradient", L("Nach Leben") } }
    end, function() return fc().colorMode or "all" end, function(v) fc().colorMode = v ~= "all" and v or nil end, apply))
    s.needs(function() return OF.FrameColorMode(keyOf(key)) == "fixed" end)
    s.row("Feste Farbe", UI.Dropdown(f, 220, function()
        return { { "all", L("Wie alle") }, { "jade", L("Jade") }, { "gold", L("Gold") }, { "frost", L("Frost") },
            { "crimson", L("Karmin") }, { "smoke", L("Rauch") }, { "dark", L("Dunkel") } }
    end, function() return fc().fixedColor or "all" end, function(v) fc().fixedColor = v ~= "all" and v or nil end, apply))
    s.needs(nil)
    -- Lane (missing health): own or as all.
    s.row("Hintergrund", UI.Dropdown(f, 220, function()
        return { { "all", L("Wie alle") }, { "comb", L("Dunkel") }, { "pitch", L("Schwarz") }, { "loss", L("Verlust (rot)") },
            { "custom", L("Eigene Farbe") } }
    end, function() return fc().lane or "all" end, function(v) fc().lane = v ~= "all" and v or nil end, apply))
    s.row("", UI.ColorSwatch(f, function() return fc().laneRGB end, function(rgb) fc().laneRGB, fc().lane = rgb, "custom" end,
        function() apply() end, function() return fc().lane == "custom" and fc().laneRGB ~= nil end))
    s.row("Anordnung", UI.Choice(f, { { "split", "Name links" }, { "reverse", "Name rechts" }, { "center", "Mitte" },
        { "tile", "Kachel" } }, fg("layout"), fs_("layout"), apply))
    s.row("Schriftgröße", UI.Stepper(f, fg("textSize"), fs_("textSize"), 0, 20, 0.5,
        function(v) return v == 0 and L("Auto") or ("%s pt"):format(v) end, apply))
end

-- Colour by a buff.
function B.BuffTint(s, f, key)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local function apply() OF:ApplyChanged() s.refresh() end
    local function tint()
        local o = OF.FrameConfig(keyOf(key))
        o.bufftint = o.bufftint or { enabled = false, mine = true, color = "gold", mode = "fill", alpha = 0.3 }
        return o.bufftint
    end
    local function tg(k) return function() return tint()[k] end end
    local function ts(k) return function(v) tint()[k] = v end end
    s.section("Färbung durch einen Buff", "Das Fenster nimmt eine Farbe an, solange der Buff liegt; Debuffs färben darüber")
    s.check("Färben durch einen Buff oder eigenen Debuff (Entfernbares färbt darüber)", tg("enabled"), ts("enabled"), apply)
    s.needs(tg("enabled"))
    s.row("Auslöser", UI.Choice(f, OF.BUFFBAR_KINDS or {}, function() return tint().kind or "buff" end, ts("kind"), apply))
    local spellBox = UI.Input(f, 220, "Zauber-ID oder Name, Enter")
    local spellNote = Theme:Text(spellBox, nil, C.dimmer, "hint")
    spellNote:SetPoint("LEFT", spellBox, "RIGHT", 10, 0)
    function spellBox:Refresh()
        local id = tint().spell
        if not self:HasFocus() then self:SetText(id and tostring(id) or "") end
        local note = id and OF.SpellLabel and OF.SpellLabel(id) or ""
        local k = keyOf(key)
        if tint().kind == "debuff" and (k == "player" or k == "pet" or OF.IsGroupKey(k)) then
            note = L("Hier zählt kein Zauber, nur „jeder eigene Debuff“")
        end
        spellNote:SetText(note)
    end
    spellBox:SetScript("OnEnterPressed", function(self)
        local text = self:GetText() or ""
        local id = OF.ResolveSpell and OF.ResolveSpell(text)
        if not id and not text:find("%S") then
            tint().spell, tint().spells, tint().spellsOf = nil, nil, nil
            apply()
        elseif id then
            tint().spell = id
            tint().enabled = true
            apply()
        else
            spellNote:SetText(L("Unbekannt: ID eingeben"))
        end
        self:ClearFocus()
    end)
    s.row("Zauber", spellBox)
    s.check("Nur meiner", function() return tint().mine ~= false end, ts("mine"), apply)
    s.check("Bei Debuff: jeder eigene Debuff (auf dir und der Gruppe der einzige Weg)", tg("anyOwn"), ts("anyOwn"), apply)
    s.row("Farbe", UI.Choice(f, OF.BUFFBAR_COLORS or {}, tg("color"), ts("color"), apply))
    s.row("", UI.ColorSwatch(f, function() return tint().rgb end, function(rgb) tint().rgb, tint().color = rgb, "custom" end,
        function() apply() end, function() return tint().color == "custom" end))
    s.row("Farbe liegt auf", UI.Choice(f, OF.TINT_MODES or {}, tg("mode"), ts("mode"), apply))
end

-- Debuffs and buffs of the party rows.
function B.GroupAuras(s, f)
    local OF = ns.OwnFramesModule
    if OF.BuildGroupAuraOptions then OF.BuildGroupAuraOptions(s, f) end
end

-- Colouring by a dispellable debuff, on the page "Einheitenfenster" under "Allgemein".
function B.DispelGlow(s, f)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local function dg(k) return cfgGet("dispelglow", k) end
    local function ds(k) return cfgSet("dispelglow", k) end
    local function apply() if OF.DispelGlow then OF.DispelGlow.Apply() end s.refresh() end
    s.section("Färbung durch Debuffs", "Entfernbare Debuffs färben das Fenster; gilt für alle Fenster, auch Spieler und Ziel")
    B.dispelSwitch = s.check("Fenster färben sich nach entfernbarem Debuff", dg("enabled"), ds("enabled"), apply)
    s.needs(dg("enabled"))
    s.row("Färben bei", UI.Choice(f, { { "mine", "Nur meine Klasse" }, { "dispellable", "Alle entfernbaren" } },
        dg("mode"), ds("mode"), apply))
    s.check("Auch Blizzards Raidfenster färben", dg("raid"), ds("raid"), apply)
    s.row("Randstärke", UI.Stepper(f, function() return ns.Config:Get("dispelglow").edge or 2 end, ds("edge"), 1, 4, 1, px,
        apply))
    local function look(want) return function() return dg("enabled")() and (ns.Config:Get("dispelglow").look == "blizzard") == want end end
    s.row("Stil", UI.Choice(f, { { "wash", "Tönung" }, { "blizzard", "Wie Blizzard" } }, dg("look"), ds("look"), apply))
    s.note("Wie Blizzard: Verlauf von oben, leuchtender Rand und feine Streifen über dem ganzen Fenster.")
    s.needs(look(true))
    s.check("Pulsieren", dg("pulse"), ds("pulse"), apply)
    s.needs(look(false))
    local function look(want) return function() return dg("enabled")() and (ns.Config:Get("dispelglow").look == "blizzard") == want end end
    s.row("Stil", UI.Choice(f, { { "wash", "Tönung" }, { "blizzard", "Wie Blizzard" } }, dg("look"), ds("look"), apply))
    s.note("Wie Blizzard: Verlauf von oben, leuchtender Rand und feine Streifen über dem ganzen Fenster.")
    s.needs(look(true))
    s.check("Pulsieren", dg("pulse"), ds("pulse"), apply)
    s.needs(look(false))
    s.row("Farbe liegt auf", UI.Choice(f, { { "health", "Lebensbalken" }, { "frame", "Ganzes Fenster" } },
        dg("area"), ds("area"), apply))
    -- The strength belongs to the area.
    local function washKey() return ns.Config:Get("dispelglow").area == "frame" and "wash" or "healthWash" end
    s.row("Deckkraft der Farbe", UI.Stepper(f, function()
        local o = ns.Config:Get("dispelglow")
        return o[washKey()] or (washKey() == "wash" and 0.22 or 0.4)
    end, function(v) ns.Config:Get("dispelglow")[washKey()] = v end, 0, 1, 0.02, pct, apply))
    s.note("Auf dem Lebensbalken färbt sich nur das verbleibende Leben, seine Länge bleibt lesbar. In der Vorschau zeigen die Fenster eine Magie-Probe; Schilde liegen darüber. Fläche und Deckkraft wirken nach /reload.")
    -- The look of the type on aura icons also styles the own buff windows: it stays on their page.
    s.needs(nil)
    s.action("Debuff-Typ an Symbolen …", 200, "Rand oder Blizzards Symbol: Seite „Buffs und Debuffs“, Bereich „Allgemein“",
        function() ns.Settings:Open("auras", "general") end)
end

-- Leads to that card from another page; the card is built with its page, so open first.
function B.DispelLink(s)
    s.bare()
    s.action("Färbung durch Debuffs …", 210, "Gilt für alle Fenster: Seite „Einheitenfenster“, Bereich „Allgemein“", function()
        ns.Settings:Open("ownframes", "general")
        ns.Settings:GoTo({ key = "ownframes", area = "general", obj = B.dispelSwitch })
    end)
end

-- What only the designer sets, with a way there; the search finds each term here.
B.DESIGNER_ONLY = { "Symbole: Rolle, Anführer, Markierung, Bereitschaft, Kampf, Ausruhen", "Freie Texte",
    "Buff-Zeitleisten", "Private Auren", "Porträt", "Ebene, Schrift und Kontur je Text", "Kopieren von …" }
B.DESIGNER_TERMS = { "Rollensymbol", "Anführer", "Zielmarkierung", "Bereitschaft", "Kampfsymbol", "Ausruhen",
    "Freie Texte", "Buff-Zeitleisten", "Private Auren", "Porträt", "Ebene je Text", "Schrift je Text",
    "Kontur je Text", "Kopieren von …" }
function B.DesignerOnly(s, f, open)
    s.section("Nur im Designer", "Das stellt nur der Designer ein, je Fenster")
    local list
    for _, line in ipairs(B.DESIGNER_ONLY) do
        local fs = s.note(line)
        list = list or fs
    end
    for _, term in ipairs(B.DESIGNER_TERMS) do s.search(term, list, "Nur im Designer") end
    s.action("Designer", 160, "Öffnet den Designer mit dem Fenster, das du zuletzt eingestellt hast", open)
end

-- "Allgemein": what holds for every window.
function B.General(s, f)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local function apply() OF:ApplyChanged() s.refresh() end
    local function og(k) return cfgGet("ownframes", k) end
    local function os_(k) return cfgSet("ownframes", k) end
    local function round() return OF.DesignName() == "round" end

    s.section("Design", "Gilt für alle Fenster; der Raid hat ein Design je Stufe")
    local designs = UI.ChoiceTiles(f, s.inner, 4, B.DESIGNS, function() return OF.DesignName() end, OF.PickDesign, apply)
    s.custom(designs, designs:GetHeight() + 8)
    s.note("Im Designer verschobene Texte gehören zu dem Design, in dem du sie verschoben hast; ein anderes Design zeigt seine eigenen Plätze.")
    s.action("Textplätze zurücksetzen", 200, "Setzt Name, Leben, Stufe und Ressource aller Fenster auf die Plätze des Designs", function()
        OF.ResetTextPlaces()
        apply()
    end)
    s.row("Größe aller Fenster", UI.Stepper(f, function() return ns.Config:Get("ownframes").allScale or 0.85 end, os_("allScale"), 0.5, 1.5, 0.05, pct, apply))
    s.needs(round)
    s.check("Kennzeichen am Porträtring bei Elite, Selten und Boss", function() return ns.Config:Get("ownframes").crest ~= false end, os_("crest"), apply)
    s.check("Ruhe-Glühen am eigenen Porträt", function() return ns.Config:Get("ownframes").restGlow ~= false end, os_("restGlow"), apply)
    s.needs(nil)
    s.note("Elite trägt einen zweiten Ring, Selten einen Stern, der Boss glüht. Nur im Design „Rund“.")
    s.row("Lebenstext", UI.Choice(f, { { "percent", "Prozent" }, { "value", "Zahl" }, { "both", "Beides" },
        { "none", "Aus" } }, og("text"), os_("text"), apply))
    s.note("Der Lebenstext gilt für alle Fenster, die unter „Größe, Texte und Farben“ „Wie alle“ haben.")

    s.section("Farben", "Gilt für alle Fenster")
    local function swatch(field, onPick)
        return UI.ColorSwatch(f, function() return ns.Config:Get("ownframes")[field] end, function(rgb)
            ns.Config:Get("ownframes")[field] = rgb
            if onPick then onPick() end
        end, function() apply() end, function() return ns.Config:Get("ownframes")[field] ~= nil end)
    end
    s.sub("Leben")
    s.row("Lebensfarbe", UI.Choice(f, { { "class", "Klasse" }, { "reaction", "Reaktion" }, { "fixed", "Fest" },
        { "gradient", "Nach Leben" } }, function() return OF.ColorMode() end, os_("colorMode"), apply))
    s.check("Helle Klassenfarben dämpfen", og("classMuted"), os_("classMuted"), apply)
    -- Also for a single window that is "Fest" and takes its colour from here.
    s.needs(function()
        if OF.ColorMode() == "fixed" then return true end
        for _, o in pairs(ns.Config:Get("ownframes").frames) do
            if type(o) == "table" and o.colorMode == "fixed" and not o.fixedColor then return true end
        end
        return false
    end)
    s.row("Feste Farbe", UI.Choice(f, { { "jade", "Jade" }, { "gold", "Gold" }, { "frost", "Frost" }, { "crimson", "Karmin" },
        { "smoke", "Rauch" }, { "dark", "Dunkel" } }, og("fixedColor"), os_("fixedColor"), apply))
    s.needs(nil)
    s.row("Balkentextur", UI.Dropdown(f, 220, function() return ns.Look:BarChoices() end, og("barTexture"),
        os_("barTexture"), apply))
    s.sub("Hintergrund")
    s.row("Hintergrund", UI.Choice(f, { { "comb", "Dunkel" }, { "pitch", "Schwarz" }, { "loss", "Verlust (rot)" } },
        og("lane"), os_("lane"), apply))
    s.row("", swatch("laneRGB", function() ns.Config:Get("ownframes").lane = "custom" end))
    s.row("Hintergrundtextur", UI.Dropdown(f, 220, function() return ns.Look:BarChoices() end, og("laneTexture"),
        os_("laneTexture"), apply))
    -- Outlines of the designs with a round portrait: light, dark, or a picked colour.
    s.sub("Ränder (Design „Rund“)")
    s.needs(round)
    s.row("Balkenende", UI.Choice(f, { { "soft", "Leicht rund" }, { "full", "Ganz rund" } },
        function() return ns.Config:Get("ownframes").barEnds or "soft" end, os_("barEnds"), apply))
    for _, e in ipairs({ { "barEdge", "Rand der Balken" }, { "ringEdge", "Porträtring" } }) do
        local field = e[1]
        s.row(e[2], UI.Choice(f, { { "light", "Hell" }, { "dark", "Dunkel" } },
            function() return ns.Config:Get("ownframes")[field] or "light" end, os_(field), apply))
        local function o() return ns.Config:Get("ownframes") end
        s.row("", UI.ColorSwatch(f, function() return o()[field .. "RGB"] end, function(rgb)
            o()[field .. "RGB"], o()[field] = rgb, "custom"
        end, function() apply() end, function() return o()[field] == "custom" end))
    end
    s.needs(nil)
    s.sub("Kraft und Name")
    s.row("Kraftfarbe", UI.Choice(f, { { "type", "Nach Art" }, { "accent", "Akzent" } }, og("powerColor"), os_("powerColor"), apply))
    s.row("Namensfarbe", UI.Choice(f, { { "text", "Hell" }, { "class", "Klasse" } }, og("nameColor"), os_("nameColor"), apply))

    -- Shields and healing.
    s.section("Schilde und Heilung", "Absorbschild, Heilabsorption und eingehende Heilung; gilt für alle Fenster")
    local bars = function() return ns.Look:BarChoices() end
    s.check("Heilvorhersage: eingehende Heilung (eigene kräftiger) und Heilabsorption", og("healPrediction"),
        os_("healPrediction"), apply)
    s.sub("Schild")
    s.row("Textur", UI.Dropdown(f, 220, bars, og("shieldTexture"), os_("shieldTexture"), apply))
    s.check("Schild gestreift (wie Blizzards Raidfenster)", og("shieldStripes"), os_("shieldStripes"), apply)
    s.row("Deckkraft", UI.Stepper(f, function() return ns.Config:Get("ownframes").shieldAlpha or 0.7 end,
        os_("shieldAlpha"), 0.2, 1, 0.05, pct, apply))
    s.row("Farbe", swatch("shieldRGB"))
    s.sub("Heilabsorption")
    s.needs(function() return og("healPrediction")() ~= false end)
    s.row("Textur", UI.Dropdown(f, 220, bars, og("healAbsorbTexture"), os_("healAbsorbTexture"), apply))
    s.row("Farbe", swatch("healAbsorbRGB"))
    s.sub("Eingehende Heilung")
    s.row("Textur", UI.Dropdown(f, 220, bars, og("healTexture"), os_("healTexture"), apply))
    s.row("Farbe", swatch("healRGB"))
    s.needs(nil)
    s.action("Eigene Farben zurücksetzen", 210, "Schild, Heilabsorption, Heilung, Hintergrund, Balkenrand und Porträtring wieder in BoroUIs Farben",
        function()
            local o = ns.Config:Get("ownframes")
            o.shieldRGB, o.healAbsorbRGB, o.healRGB, o.laneRGB = nil, nil, nil, nil
            if o.lane == "custom" then o.lane = "comb" end
            for _, field in ipairs({ "barEdge", "ringEdge" }) do
                o[field .. "RGB"] = nil
                if o[field] == "custom" then o[field] = nil end
            end
            apply()
        end)

    -- Aggro, tooltip, state.
    s.section("Aggro, Tooltip und Zustand", "Gilt für alle Fenster")
    s.sub("Aggro")
    s.check("Aggro als farbiger Rand (gelb, orange, rot)", og("threat"), os_("threat"), apply)
    local function threat() return og("threat")() ~= false end
    s.needs(threat)
    s.check("Aggro auch an Ziel, Fokus und Boss zeigen", og("threatEnemy"), os_("threatEnemy"), apply)
    s.needs(function() return threat() and round() end)
    s.row("Aggro im Design „Rund“", UI.Choice(f, { { "ring", "Nur Porträtring" }, { "all", "Ring und Balkenrand" } },
        function() return ns.Config:Get("ownframes").threatRound or "ring" end,
        function(v) ns.Config:Get("ownframes").threatRound = v end, apply))
    s.needs(nil)
    s.sub("Tooltip")
    s.check("Tooltip beim Überfahren", og("tooltip"), os_("tooltip"), apply)
    s.action("Tooltips im Kampf …", 190, "Steht auf der Seite „Tooltips“ unter „Platz“",
        function() ns.Settings:Open("tooltips", "place") end)
    s.sub("Zustand")
    s.check("„Tot“ und „Geist“ statt Leben", og("statusText"), os_("statusText"), apply)
    s.check("AFK, DND und „Unbewusst“ statt Leben", og("statusAway"), os_("statusAway"), apply)
    s.check("Symbole für Wiederbelebung, Beschwörung und andere Phase (Gruppe, Ziel, Fokus)", og("statusIcons"),
        os_("statusIcons"), apply)
    s.check("Aktuelles Ziel in Gruppe und Boss hell umranden", og("targetBorder"), os_("targetBorder"), apply)
    s.check("Gruppe und Boss beim Überfahren hervorheben", og("hover"), os_("hover"), apply)
    s.note("Linksklick wählt das Ziel, Rechtsklick öffnet Blizzards Menü. Größe und Platz ändern sich nur außerhalb des Kampfes.")
end
