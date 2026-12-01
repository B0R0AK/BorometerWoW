local _, ns = ...
local L = ns.L

-- /bm meter: settings of the damage meter skin. Everything here applies live (no /reload).
-- What Blizzard's Edit Mode already offers (size, bar height, padding, transparency, class color
-- on/off, spec icon, text size) is not repeated; the footer says where to find it.
local Options = {}
ns.MeterOptions = Options
local Theme = ns.Theme
local C = Theme.color
local DMS = ns.DamageMeterSkin

local WIDTH, LABEL_W, PAD, ROW = 500, 130, 16, 30
local panel, controls

local function cfg() return ns.Config:Get("meter") end

local function apply()
    if ns.DamageMeterSkin and ns.DamageMeterSkin.ApplyAll then ns.DamageMeterSkin.ApplyAll() end
end

local function setter(key) return function(v) cfg()[key] = v end end
local function getter(key) return function() return cfg()[key] end end
local function pct(v) return ("%d %%"):format(math.floor(v * 100 + 0.5)) end
local function pt(v) return ("%s pt"):format((v % 1 == 0) and ("%d"):format(v) or ("%.1f"):format(v)) end

-- Details! loaded (then the Blizzard meter's settings are hidden).
local function D_LOADED()
    return (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Details")) and true or false
end
Options.DetailsLoaded = D_LOADED

local function build()
    local UI = ns.UI
    local details = D_LOADED()
    panel = UI.Dialog("Damage Meter", details and "Details! im BoroUI-Skin" or "Darstellung des Blizzard-Meters",
        WIDTH, 100)
    controls = {}
    local widest = WIDTH
    local y = -46 - 12
    local pending  -- line of a short switch alone in the left half

    local function section(title)
        pending = nil
        local h = UI.FieldHead(panel, title)
        h:SetPoint("TOPLEFT", PAD, y)
        y = y - 24
    end
    local function row(label, control)
        pending = nil
        local fs = Theme:Text(panel, nil, C.inkSoft, "label")  -- field labels in soft ink, as on the settings pages
        fs:SetPoint("TOPLEFT", PAD, y - 5)
        fs:SetText(L(label))
        control:SetPoint("TOPLEFT", PAD + LABEL_W, y)
        controls[#controls + 1] = control
        -- Never let a control run past the card (tested 30.11.2026: four choices did).
        widest = math.max(widest, PAD + LABEL_W + (control:GetWidth() or 0) + PAD)
        y = y - ROW
    end
    -- Short switches in pairs (wish 01.12.2026: use the width, as on the other pages).
    local function check(label, key)
        local short = #L(label) <= 30
        local half = math.floor((WIDTH - PAD * 2) / 2)
        local c = UI.Check(panel, short and half - 8 or WIDTH - PAD * 2, label, getter(key), setter(key), function()
            Options:Refresh()
            apply()
        end)
        if pending and short then
            c:SetPoint("TOPLEFT", PAD + half, pending)
            pending = nil
        else
            c:SetPoint("TOPLEFT", PAD, y)
            pending = short and y or nil
            y = y - 24
        end
        controls[#controls + 1] = c
    end
    local function onChange() apply() end

    local function fonts() return ns.Look:FontChoices() end
    local function fontPreview(key) return ns.Look:FontPath(key) end
    local function fontChoices()
        local out = { { "body", "Textschrift" }, { "display", "Überschrift (Anton)" } }
        for _, f in ipairs(fonts()) do
            if f[1] ~= "borometer" then out[#out + 1] = f end
        end
        return out
    end

    -- With Details loaded the meter in use is Details (wish 01.12.2026: "die normalen Settings für
    -- den Blizzard Meter ausblenden, sodass man Änderungen nur in Details macht"): this page then
    -- only carries the Details part.
    if not details then
        section("Balken")
        row("Farbe", UI.Choice(panel, { { "class", "Klasse" }, { "amber", "Akzent" }, { "series", "Reihenfarben" } },
            getter("colorMode"), setter("colorMode"), onChange))
        local function barChoices()
            local out = ns.Look:BarChoices()
            table.insert(out, 3, { "fade", "Auslaufend" })
            return out
        end
        row("Textur", UI.Dropdown(panel, 200, barChoices, getter("barTexture"), setter("barTexture"), onChange))
        row("Füllung", UI.Stepper(panel, getter("fill"), setter("fill"), 0.3, 1, 0.05, pct, onChange))
        row("Helle Farben dämpfen", UI.Stepper(panel, getter("lightCap"), setter("lightCap"), 0.4, 1, 0.05,
            function(v) return v >= 1 and L("Aus") or pct(v) end, onChange))
        row("Bahn", UI.Stepper(panel, getter("laneAlpha"), setter("laneAlpha"), 0, 1, 0.05, pct, onChange))
        row("Bahnfarbe", UI.Choice(panel, { { "comb", "Warm" }, { "pitch", "Schwarz" }, { "row", "Zeilenfarbe" } },
            getter("laneColor"), setter("laneColor"), onChange))
        row("Symbole", UI.Choice(panel, { { "frame", "Mit Rahmen" }, { "round", "Rund" }, { "plain", "Ohne Rahmen" },
            { "hide", "Aus" } },
            getter("iconStyle"), setter("iconStyle"), onChange))
        row("Farbkante", UI.Stepper(panel, getter("edgeWidth"), setter("edgeWidth"), 1, 8, 1,
            function(v) return ("%d\194\160px"):format(v) end, onChange))
        check("Farbkante links zeigen", "edge")
        check("Metallglanz auf der Füllung", "sheen")
        check("Runde Balken", "barRound")
        y = y - 8

        section("Zeilen-Layout")
        local designer = UI.Button(panel, "Zeilen-Designer öffnen", 200, function() DMS.RowDesigner.Open() end)
        designer.Refresh = designer.Refresh or function() end
        row("Anordnung", designer)
        local strip = UI.Button(panel, "Vorlage „Streifen“", 200, function()
            DMS.RowDesigner.Preset("strip")
            Options:Refresh()
        end)
        strip.Refresh = strip.Refresh or function() end
        row("Vorlage", strip)
        y = y - 8

        section("Eigene Zeile")
        row("Hervorheben", UI.Choice(panel, { { "off", "Aus" }, { "edge", "Goldkante" }, { "wash", "Schimmer" },
            { "both", "Beides" } }, getter("self"), setter("self"), onChange))
        y = y - 8

        section("Namen")
        row("Schrift", UI.Dropdown(panel, 200, fontChoices, getter("nameFont"), setter("nameFont"), onChange, fontPreview))
        row("Größe", UI.Stepper(panel, getter("nameSize"), setter("nameSize"), 9, 20, 0.5, pt, onChange))
        row("Farbe", UI.Choice(panel, { { "text", "Hell" }, { "row", "Zeilenfarbe" } },
            getter("nameColor"), setter("nameColor"), onChange))
        y = y - 8

        section("Zahlen")
        row("Schrift", UI.Dropdown(panel, 200, fontChoices,
            function() return cfg().valueFont or (cfg().numberFont == "body" and "body" or "display") end,
            setter("valueFont"), onChange, fontPreview))
        row("Größe", UI.Stepper(panel, getter("valueSize"), setter("valueSize"), 9, 24, 1, pt, onChange))
        row("Farbe", UI.Choice(panel, { { "white", "Weiß" }, { "gold", "Akzent" }, { "row", "Zeilenfarbe" } },
            getter("valueColor"), setter("valueColor"), onChange))
        row("Rand der Schrift", UI.Choice(panel, { { "outline", "Kontur" }, { "thick", "Dick" }, { "shadow", "Schatten" },
            { "none", "Ohne" } }, function() return DMS.TextEdge(cfg()) end, setter("textEdge"), onChange))
        y = y - 8

        section("Kopf")
        row("Hintergrund", UI.Choice(panel, { { "dark", "Dunkel" }, { "clear", "Durchsichtig" } },
            getter("header"), setter("header"), onChange))
        row("Deckkraft", UI.Stepper(panel, getter("headerAlpha"), setter("headerAlpha"), 0.2, 1, 0.05, pct, onChange))
        row("Titelschrift", UI.Choice(panel, { { "display", "Anton" }, { "body", "Textschrift" } },
            getter("titleFont"), setter("titleFont"), onChange))
        row("Titelgröße", UI.Stepper(panel, getter("titleSize"), setter("titleSize"), 11, 21, 0.5, pt, onChange))
        row("Linie unter dem Kopf", UI.Choice(panel, { { "hair", "Fein" }, { "accent", "Akzent" }, { "none", "Ohne" } },
            getter("headLine"), setter("headLine"), onChange))
        check("Feld um die Sitzung (Aktuell, Gesamt)", "sessionPill")
        local function vis() if ns.MeterVisibility then ns.MeterVisibility:Apply() end Options:Refresh() end
        row("Kopfzeile", UI.Choice(panel, { { "always", "Immer" }, { "hover", "Bei Maus darüber" } },
            getter("headMode"), setter("headMode"), vis))
        y = y - 8

        section("Sichtbarkeit")
        row("Zeigen", UI.Choice(panel, { { "always", "Immer" }, { "combat", "Im Kampf" }, { "group", "In Gruppe" },
            { "fade", "Abdunkeln" } }, getter("visibility"), setter("visibility"), vis))
        row("Abgedunkelt", UI.Stepper(panel, getter("fadeAlpha"), setter("fadeAlpha"), 0.1, 0.9, 0.05, pct, vis))
        y = y - 8

        section("Fenster")
        row("Stil", UI.Choice(panel, { { "card", "BoroUI-Karte" }, { "bare", "Nur Kopf" }, { "flat", "Flach" } },
            getter("chrome"), setter("chrome"), onChange))
        row("Deckkraft", UI.Stepper(panel, getter("cardAlpha"), setter("cardAlpha"), 0, 1, 0.05,
            function(v) return v <= 0 and L("Durchsichtig") or pct(v) end, onChange))
        row("Hintergrund", UI.Choice(panel, { { "comb", "Warm" }, { "pitch", "Schwarz" } },
            getter("windowBg"), setter("windowBg"), onChange))
        check("Rahmenlinie ums Fenster", "border")
        row("Rahmenfarbe", UI.Choice(panel, { { "hair", "Fein" }, { "accent", "Akzent" } },
            getter("borderColor"), setter("borderColor"), onChange))
        y = y - 8

        -- The breakdown beside the meter (wish 01.12.2026): its own card and rows; "Wie Meter"
        -- (stored as nil) follows the meter's settings above.
        section("Aufschlüsselung")
        local function opt(key, meterKey)
            return function() local v = cfg()[key] if v == nil then return meterKey and cfg()[meterKey] or "meter" end return v end,
                function(v) cfg()[key] = (v ~= "meter") and v or nil end
        end
        row("Fläche", UI.Choice(panel, { { "card", "Metall" }, { "comb", "Warm" }, { "pitch", "Schwarz" } },
            getter("bdBg"), setter("bdBg"), onChange))
        row("Deckkraft", UI.Stepper(panel, getter("breakdownAlpha"), setter("breakdownAlpha"), 0.3, 1, 0.05, pct,
            onChange))
        row("Rand", UI.Choice(panel, { { "hair", "Fein" }, { "accent", "Akzent" }, { "none", "Ohne" } },
            getter("bdBorder"), setter("bdBorder"), onChange))
        check("Schatten", "bdShadow")
        local g, st = opt("bdColorMode")
        row("Balkenfarbe", UI.Choice(panel, { { "meter", "Wie Meter" }, { "class", "Klasse" }, { "amber", "Akzent" },
            { "series", "Reihenfarben" } }, g, st, onChange))
        local function bdBars()
            local out = { { "meter", "Wie Meter" } }
            for _, c in ipairs(ns.Look:BarChoices()) do out[#out + 1] = c end
            table.insert(out, 4, { "fade", "Auslaufend" })
            return out
        end
        g, st = opt("bdBarTexture")
        row("Textur", UI.Dropdown(panel, 200, bdBars, g, st, onChange))
        g, st = opt("bdIconStyle")
        row("Symbole", UI.Choice(panel, { { "meter", "Wie Meter" }, { "frame", "Mit Rahmen" }, { "plain", "Ohne Rahmen" },
            { "hide", "Aus" } }, g, st, onChange))
        g, st = opt("bdNameSize", "nameSize")
        row("Namen", UI.Stepper(panel, g, st, 9, 20, 0.5, pt, onChange))
        g, st = opt("bdValueSize", "valueSize")
        row("Zahlen", UI.Stepper(panel, g, st, 9, 24, 1, pt, onChange))
        local same = UI.Button(panel, "Wie das Meter", 140, function()
            local o = cfg()
            o.bdColorMode, o.bdBarTexture, o.bdIconStyle, o.bdNameSize, o.bdValueSize = nil, nil, nil, nil, nil
            Options:Refresh()
            apply()
        end)
        same:SetPoint("TOPLEFT", PAD + LABEL_W, y)
        y = y - ROW - 8

        section("Fenster koppeln")
        check("Fenster 1 unten rechts über dem Mikromenü (nur mit BoroUIs Rahmen: Blizzard-Rahmen → Damage Meter)", "corner")
        local SIDE = { { "free", "Frei" }, { "below", "Darunter" }, { "above", "Darüber" }, { "right", "Rechts" },
            { "left", "Links" } }
        for i = 2, 3 do
            row(L("Fenster %d an %d"):format(i, i - 1), UI.Choice(panel, SIDE,
                function() return (cfg().link or {})[i] or "free" end,
                function(v)
                    cfg().link = cfg().link or {}
                    cfg().link[i] = v ~= "free" and v or nil
                end,
                function() if ns.MeterLink then ns.MeterLink:Apply() end end))
        end
        row("Abstand", UI.Stepper(panel, function() return cfg().linkGap or 0 end,
            function(v) cfg().linkGap = v end, 0, 12, 1, function(v) return ("%d\194\160px"):format(v) end,
            function() if ns.MeterLink then ns.MeterLink:Apply() end end))
        y = y - 8

    end
    -- Details! (Skins/Details.lua): the BoroUI skin in Details' own skin list, or for all windows.
    section("Details")
    local skinAll = UI.Button(panel, "BoroUI-Skin auf alle Details-Fenster", 260, function()
        if ns.DetailsSkin and Details then
            ns.DetailsSkin.ApplyToAll()
        else
            ns.Debug.Print(L("Details ist nicht geladen."))
        end
    end)
    skinAll.Refresh = skinAll.Refresh or function() end
    row("Details", skinAll)
    local linked = UI.Button(panel, "Zwei gekoppelte Details-Fenster", 260, function()
        if ns.DetailsSkin and Details then
            ns.DetailsSkin.CreateLinked()
        else
            ns.Debug.Print(L("Details ist nicht geladen."))
        end
    end)
    linked.Refresh = linked.Refresh or function() end
    row("Zwei Fenster", linked)
    row("Hintergrund", UI.Stepper(panel, function() return ns.Config:Get("detailsskin").bgAlpha or 0 end,
        function(v) ns.Config:Get("detailsskin").bgAlpha = v end, 0, 1, 0.05,
        function(v) return v == 0 and L("Durchsichtig") or pct(v) end,
        function() if ns.DetailsSkin then ns.DetailsSkin.ApplyLook() end end))
    y = y - 10

    local rule = panel:CreateTexture(nil, "BORDER")
    rule:SetTexture(Theme.bar)
    rule:SetVertexColor(C.hair[1], C.hair[2], C.hair[3], C.hair[4])
    Theme:PixelLine(rule, true)
    rule:SetPoint("TOPLEFT", 1, y + 6)
    rule:SetPoint("TOPRIGHT", -1, y + 6)
    -- Blizzard's meter only (tested 01.12.2026: read as if it were true for Details too). A fixed
    -- width inside the visible page, wrapped (it ran past the right edge), the reset under it.
    local foot = Theme:Text(panel, nil, C.dimmer, "hint")
    foot:SetPoint("TOPLEFT", PAD, y)
    foot:SetWidth(WIDTH - PAD * 2)
    foot:SetWordWrap(true)
    foot:SetJustifyH("LEFT")
    if details then
        foot:SetText(L("Details ist geladen: Größe, Zeilen, Inhalt, Schriftgrößen und Fenster stellst du in Details' eigenen Optionen ein (/details). BoroUI setzt nur das Aussehen über den Skin; Blizzards Meter-Einstellungen sind ausgeblendet, solange Details läuft."))
    else
    foot:SetText(L("Blizzards Meter: Größe, Balkenhöhe, Abstand, Zahlen, Transparenz, Klassenfarbe, Spec-Icon und "
        .. "Textgröße stellt Blizzards Edit Mode ein (Esc → Bearbeitungsmodus → Damage Meter anklicken). BoroUI "
        .. "schreibt diese Werte bewusst nicht: Blizzards Meter liefe sonst im Kampf mit Addon-Werten und bräche an "
        .. "geheimen Zahlen. Details stellt Größe, Zeilen und Inhalt in seinen eigenen Optionen ein (/details); "
        .. "der BoroUI-Skin setzt nur das Aussehen."))
    end
    y = y - math.max(28, (foot:GetStringHeight() or 28)) - 10
    local reset = UI.Button(panel, "Zurücksetzen", 140, function() Options:Reset() end)
    reset:SetPoint("TOPLEFT", PAD, y)
    y = y - 30
    panel:SetSize(widest, -y + 40)
    -- Fold-out sections like the other settings pages (wish 01.12.2026).
    ns.UI.Foldify(panel)
end

function Options:Refresh()
    if not panel then return end
    for _, c in ipairs(controls) do c:Refresh() end
end

-- Back to the defaults registered in Entries.lua.
function Options:Reset()
    wipe(cfg())
    ns.Config:Register("meter", ns.Config:Defaults("meter"))
    self:Refresh()
    apply()
end

-- As a page of the settings window (Settings.lua).
function Options:Frame()
    if not panel then build() end
    panel.OnPage = function() Options:Refresh() end
    return panel
end

function Options:Toggle()
    ns.Settings:Toggle("meter")
end
