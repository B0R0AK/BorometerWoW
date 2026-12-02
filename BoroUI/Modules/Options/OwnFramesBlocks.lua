local _, ns = ...
local L = ns.L

-- Cards of the unit frame page "Boro Frames" (OwnFramesPage.lua) that more than one area uses:
-- size and texts of a window, colouring by a buff, the auras and the debuff colouring of the group,
-- and the cards of "Allgemein" (design, colours, shields, display). Each builder takes the page's
-- sheet api `s`, its frame `f` and, where it belongs to a window, `key` (a frame key or a function
-- giving one: an area with a small switch hands its choice).
local B = {}
ns.OwnFramesBlocks = B
local Theme = ns.Theme
local C = Theme.color

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local function px(v) return ("%d\194\160px"):format(v) end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end
local function keyOf(key) return type(key) == "function" and key() or key end

-- Designs with a short sentence each (the tiles of "Allgemein").
B.DESIGNS = {
    { "flat", "Flach", "Schlichte Balken, Texte im Balken" },
    { "portrait", "Mit Porträt", "Bild der Einheit neben den Balken" },
    { "metal", "Glühendes Metall", "Geschmiedete Platte, Name darüber" },
    { "glass", "Glas", "Durchscheinend, Texte über dem Balken" },
    { "compact", "Kompakt", "Schmal und ohne Rand" },
    { "round", "Rund", "Rundes Porträt im Metallring" },
    { "blizzard", "Blizzard", "Blizzards Rahmenbilder, feste Größe" },
}

-- Size and texts of one window (before 02.12.2026 the card "Je Fenster" with a window dropdown).
function B.FrameBlock(s, f, key)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local function fc() return OF.FrameConfig(keyOf(key)) end
    local function apply() OF:Apply() s.refresh() end
    local function fg(k) return function() return fc()[k] end end
    local function fs_(k) return function(v) fc()[k] = v end end
    local typed = { edit = true }
    s.section("Größe und Texte", "Gilt nur für dieses Fenster")
    s.sub("Größe")
    -- Scale per frame, 50-200 % (wish 01.12.2026); sizes in px, typed in or with - and +.
    s.row("Skalierung", UI.Stepper(f, function() return fc().scale or 1 end, function(v) fc().scale = v end, 0.5, 2, 0.05,
        pct, apply, { edit = true, toShown = function(v) return math.floor(v * 100 + 0.5) end,
            fromShown = function(n) return n / 100 end }))
    s.row("Breite", UI.Stepper(f, fg("width"), fs_("width"), 40, 600, 1, px, apply, typed))
    s.row("Lebensbalken", UI.Stepper(f, fg("health"), fs_("health"), 6, 120, 1, px, apply, typed))
    s.row("Kraftbalken", UI.Stepper(f, fg("power"), fs_("power"), 0, 40, 1,
        function(v) return v == 0 and L("Aus") or px(v) end, apply, typed))
    -- Design "Blizzard" (Styles.lua, 02.12.2026): fixed sizes; the note says so while it is chosen.
    local fixed = s.note("")
    function fixed:Refresh()
        local note = OF.FixedSizeNote and OF.FixedSizeNote()
        self:SetText(note and L(note) or "")
    end
    s.watch(fixed)
    s.sub("Texte")
    s.check("Name", fg("showName"), fs_("showName"), apply)
    s.check("Leben als Text", fg("showHealth"), fs_("showHealth"), apply)
    s.check("Stufe", fg("showLevel"), fs_("showLevel"), apply)
    s.check("Kraft als Text (ab 8 px Kraftbalken)", fg("showPower"), fs_("showPower"), apply)
    -- The window's own health text, or the one for all (frames[<key>].text, 02.12.2026).
    s.row("Lebenstext", UI.Choice(f, { { "all", "Wie alle" }, { "percent", "Prozent" }, { "value", "Zahl" },
        { "both", "Beides" }, { "none", "Aus" } }, function() return fc().text or "all" end,
        function(v) fc().text = v ~= "all" and v or nil end, apply))
    -- The window's own health colour, or the one for all (frames[<key>].colorMode, 02.12.2026).
    s.row("Lebensfarbe", UI.Dropdown(f, 220, function()
        return { { "all", L("Wie alle") }, { "class", L("Klasse") }, { "reaction", L("Reaktion") }, { "fixed", L("Fest") },
            { "gradient", L("Nach Leben") } }
    end, function() return fc().colorMode or "all" end, function(v) fc().colorMode = v ~= "all" and v or nil end, apply))
    s.row("Feste Farbe", UI.Dropdown(f, 220, function()
        return { { "all", L("Wie alle") }, { "jade", L("Jade") }, { "gold", L("Gold") }, { "frost", L("Frost") },
            { "crimson", L("Karmin") }, { "smoke", L("Rauch") }, { "dark", L("Dunkel") } }
    end, function() return fc().fixedColor or "all" end, function(v) fc().fixedColor = v ~= "all" and v or nil end, apply))
    -- The window's own lane (the missing health), or the one for all (frames[<key>].lane).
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

-- Colour by a buff (Modules/OwnFrames/BuffTint.lua): the frame takes a colour while the chosen buff
-- is on the unit; a dispellable debuff's colour lies above it.
function B.BuffTint(s, f, key)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local function apply() OF:Apply() s.refresh() end
    local function tint()
        local o = OF.FrameConfig(keyOf(key))
        o.bufftint = o.bufftint or { enabled = false, mine = true, color = "gold", mode = "fill", alpha = 0.3 }
        return o.bufftint
    end
    local function tg(k) return function() return tint()[k] end end
    local function ts(k) return function(v) tint()[k] = v end end
    s.section("Färbung durch einen Buff", "Das Fenster nimmt eine Farbe an, solange der Buff liegt; Debuffs färben darüber")
    s.check("Färben durch einen Buff oder eigenen Debuff (Entfernbares färbt darüber)", tg("enabled"), ts("enabled"), apply)
    s.row("Art", UI.Choice(f, OF.BUFFBAR_KINDS or {}, function() return tint().kind or "buff" end, ts("kind"), apply))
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
    s.row("Färbt", UI.Choice(f, OF.TINT_MODES or {}, tg("mode"), ts("mode"), apply))
end

-- Debuffs and buffs beside the party rows (Modules/OwnFrames/GroupAuras.lua).
function B.GroupAuras(s, f)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local function gg(k) return cfgGet("groupdebuffs", k) end
    local function gs(k) return cfgSet("groupdebuffs", k) end
    local function bg(k) return cfgGet("groupbuffs", k) end
    local function bs(k) return cfgSet("groupbuffs", k) end
    local function apply() if OF.GroupAuras then OF.GroupAuras.Apply() end s.refresh() end
    local SIDES = { { "right", "Rechts" }, { "left", "Links" }, { "inside", "Innen" }, { "above", "Oben" } }
    local GROW = { { "down", "Nach unten" }, { "up", "Nach oben" } }
    s.section("Auren an der Gruppe", "Neben jeder Gruppenzeile; im Designer lassen sie sich frei setzen und filtern")
    s.sub("Debuffs")
    s.check("Debuffs an der Gruppe zeigen", gg("enabled"), gs("enabled"), apply)
    s.row("Welche", UI.Choice(f, { { "all", "Alle" }, { "dispellable", "Alle entfernbaren" },
        { "mine", "Nur meine Klasse" } }, function()
            local o = ns.Config:Get("groupdebuffs")
            return o.mode or (o.onlyDispel and "mine" or "all")
        end, gs("mode"), apply))
    s.row("Je Reihe", UI.Stepper(f, gg("max"), gs("max"), 1, 8, 1, tostring, apply))
    -- A grid of several rows (wish 02.12.2026); "Oben" over the frame or tile.
    s.row("Reihen", UI.Stepper(f, gg("rows"), gs("rows"), 1, 4, 1, tostring, apply))
    s.row("Größe", UI.Stepper(f, gg("size"), gs("size"), 12, 36, 1, px, apply))
    s.row("Seite", UI.Choice(f, SIDES, gg("side"), gs("side"), apply))
    s.row("Reihen wachsen", UI.Choice(f, GROW, gg("grow"), gs("grow"), apply))
    s.sub("Buffs")
    s.check("Buffs an der Gruppe zeigen", bg("enabled"), bs("enabled"), apply)
    s.check("Nur meine Buffs (HoTs, Schilde)", bg("onlyMine"), bs("onlyMine"), apply)
    s.row("Je Reihe", UI.Stepper(f, bg("max"), bs("max"), 1, 8, 1, tostring, apply))
    s.row("Reihen", UI.Stepper(f, bg("rows"), bs("rows"), 1, 4, 1, tostring, apply))
    s.row("Größe", UI.Stepper(f, bg("size"), bs("size"), 12, 36, 1, px, apply))
    -- Longest duration (wish 01.12.2026): e.g. 60 s keeps HoTs and cooldowns, hides raid buffs.
    s.row("Buffs bis", UI.Stepper(f, function() return ns.Config:Get("groupbuffs").maxDur or 0 end, bs("maxDur"), 0, 3600, 10,
        function(v)
            if v <= 0 then return L("Aus") end
            return v >= 60 and ("%d\194\160min"):format(math.floor(v / 60 + 0.5)) or ("%d\194\160s"):format(v)
        end, apply, { edit = true }))
    s.note("„Buffs bis“ blendet längere Buffs aus, z. B. 60 s: HoTs und Schaden-Cooldowns bleiben, Mal der Wildnis oder Seelenstärke verschwinden. Aus = alle mit Dauer.")
    s.row("Seite", UI.Choice(f, { { "left", "Links" }, { "right", "Rechts" }, { "inside", "Innen" }, { "above", "Oben" } },
        bg("side"), bs("side"), apply))
    s.row("Reihen wachsen", UI.Choice(f, GROW, bg("grow"), bs("grow"), apply))
    s.note("„Oben“ setzt die Reihe über das Gruppenfenster oder die Kachel; die Gruppe rückt dafür auseinander. Mehrere Reihen wachsen neben dem Fenster nach unten oder oben, über dem Fenster immer nach oben. In Raidkacheln bleiben die Auren innen in einer Reihe.")
end

-- Frames coloured by a dispellable debuff (Modules/OwnFrames/DispelGlow.lua).
function B.DispelGlow(s, f)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local function dg(k) return cfgGet("dispelglow", k) end
    local function ds(k) return cfgSet("dispelglow", k) end
    local function apply() if OF.DispelGlow then OF.DispelGlow.Apply() end s.refresh() end
    s.section("Färbung durch Debuffs", "Fenster nehmen die Farbe eines entfernbaren Debuffs an; gilt auch für Raid und alle anderen Fenster")
    s.check("Fenster färben sich nach entfernbarem Debuff", dg("enabled"), ds("enabled"), apply)
    s.row("Färben bei", UI.Choice(f, { { "mine", "Nur meine Klasse" }, { "dispellable", "Alle entfernbaren" } },
        dg("mode"), ds("mode"), apply))
    s.check("Auch Blizzards Schlachtzugsfenster färben", dg("raid"), ds("raid"), apply)
    s.row("Randstärke", UI.Stepper(f, function() return ns.Config:Get("dispelglow").edge or 2 end, ds("edge"), 1, 4, 1, px,
        apply))
    s.row("Farbe auf", UI.Choice(f, { { "health", "Lebensbalken" }, { "frame", "Ganzes Fenster" } },
        dg("area"), ds("area"), apply))
    -- The strength belongs to the area: on the health fill stronger, over the whole frame faint.
    local function washKey() return ns.Config:Get("dispelglow").area == "frame" and "wash" or "healthWash" end
    s.row("Deckkraft der Farbe", UI.Stepper(f, function()
        local o = ns.Config:Get("dispelglow")
        return o[washKey()] or (washKey() == "wash" and 0.22 or 0.6)
    end, function(v) ns.Config:Get("dispelglow")[washKey()] = v end, 0, 1, 0.02, pct, apply))
    s.note("Auf dem Lebensbalken färbt sich nur das verbleibende Leben, seine Länge bleibt lesbar. In der Vorschau zeigen die Fenster eine Magie-Probe; Schilde liegen darüber. Fläche und Deckkraft wirken nach /reload.")
end

-- "Allgemein": what holds for every window.
function B.General(s, f)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local function apply() OF:Apply() s.refresh() end
    local function og(k) return cfgGet("ownframes", k) end
    local function os_(k) return cfgSet("ownframes", k) end

    s.section("Design", "Gilt für alle Fenster; der Raid hat ein Design je Stufe")
    s.custom(UI.ChoiceTiles(f, s.inner, 4, B.DESIGNS, og("style"), os_("style"), apply), 120)
    s.row("Lebenstext", UI.Choice(f, { { "percent", "Prozent" }, { "value", "Zahl" }, { "both", "Beides" },
        { "none", "Aus" } }, og("text"), os_("text"), apply))
    s.note("Der Lebenstext gilt für alle Fenster, die unter „Größe und Texte“ „Wie alle“ haben.")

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
    s.row("Feste Farbe", UI.Choice(f, { { "jade", "Jade" }, { "gold", "Gold" }, { "frost", "Frost" }, { "crimson", "Karmin" },
        { "smoke", "Rauch" }, { "dark", "Dunkel" } }, og("fixedColor"), os_("fixedColor"), apply))
    s.row("Balkentextur", UI.Dropdown(f, 220, function() return ns.Look:BarChoices() end, og("barTexture"),
        os_("barTexture"), apply))
    s.sub("Hintergrund")
    s.row("Hintergrund", UI.Choice(f, { { "comb", "Dunkel" }, { "pitch", "Schwarz" }, { "loss", "Verlust (rot)" } },
        og("lane"), os_("lane"), apply))
    s.row("", swatch("laneRGB", function() ns.Config:Get("ownframes").lane = "custom" end))
    s.row("Hintergrundtextur", UI.Dropdown(f, 220, function() return ns.Look:BarChoices() end, og("laneTexture"),
        os_("laneTexture"), apply))
    s.sub("Kraft und Name")
    s.row("Kraftfarbe", UI.Choice(f, { { "type", "Nach Art" }, { "accent", "Akzent" } }, og("powerColor"), os_("powerColor"), apply))
    s.row("Namensfarbe", UI.Choice(f, { { "text", "Hell" }, { "class", "Klasse" } }, og("nameColor"), os_("nameColor"), apply))

    -- Textures and colours of every layer (wish 01.12.2026: "Texturen der Einheitenfenster,
    -- Schilde, Absorbschilde, Leben, Hintergrund").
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
    s.row("Textur", UI.Dropdown(f, 220, bars, og("healAbsorbTexture"), os_("healAbsorbTexture"), apply))
    s.row("Farbe", swatch("healAbsorbRGB"))
    s.sub("Eingehende Heilung")
    s.row("Textur", UI.Dropdown(f, 220, bars, og("healTexture"), os_("healTexture"), apply))
    s.row("Farbe", swatch("healRGB"))
    s.action("Eigene Farben zurücksetzen", 210, "Schild, Heilabsorption, Heilung und Hintergrund wieder in BoroUIs Farben",
        function()
            local o = ns.Config:Get("ownframes")
            o.shieldRGB, o.healAbsorbRGB, o.healRGB, o.laneRGB = nil, nil, nil, nil
            if o.lane == "custom" then o.lane = "comb" end
            apply()
        end)

    -- Phase A (02.12.2026): tooltip, state of the unit, target and hover edges (Status.lua).
    s.section("Aggro, Tooltip und Zustand", "Gilt für alle Fenster")
    s.sub("Aggro")
    s.check("Aggro als farbiger Rand (gelb, orange, rot)", og("threat"), os_("threat"), apply)
    s.check("Aggro auch an Ziel, Fokus und Boss zeigen", og("threatEnemy"), os_("threatEnemy"), apply)
    s.sub("Tooltip")
    s.check("Tooltip beim Überfahren", og("tooltip"), os_("tooltip"), apply)
    s.check("Tooltip im Kampf", og("tooltipCombat"), os_("tooltipCombat"), apply)
    s.sub("Zustand")
    s.check("„Tot“ und „Geist“ statt Leben", og("statusText"), os_("statusText"), apply)
    s.check("Symbole für Wiederbelebung, Beschwörung und andere Phase (Gruppe, Ziel, Fokus)", og("statusIcons"),
        os_("statusIcons"), apply)
    s.check("Aktuelles Ziel in Gruppe und Boss hell umranden", og("targetBorder"), os_("targetBorder"), apply)
    s.check("Gruppe und Boss beim Überfahren hervorheben", og("hover"), os_("hover"), apply)
    s.note("Linksklick wählt das Ziel, Rechtsklick öffnet Blizzards Menü. Größe und Ort ändern sich nur außerhalb des Kampfes.")
end
