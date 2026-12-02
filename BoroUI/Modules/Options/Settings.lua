local _, ns = ...
local L = ns.L

-- Borometer's settings window (wish 30.11.2026: one window, categories in a sidebar): left the
-- wordmark and the pages, right the page with its head and a scrolling body. Pages are built on
-- first use; the option dialogs of the modules (meter, minimap, unit frames, XP bar, skins) are
-- embedded as pages (UI.Embed), the other pages are built here as cards (sheet).
-- /bm, the addon compartment, the minimap button and every /bm <page> open it.
local Settings = {}
ns.Settings = Settings
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius

-- The window's frame follows Borometer's app (design revision 02.12.2026, wish: "mir siehts sehr
-- aus wie ElvUI"): a title bar and a status bar on pitch, a rail of symbols on the left (one per
-- group), and the content as one rounded surface with some air to the window's edge. The pages of
-- a group are a row of switches in the surface's head.
local W, H, PAD = 786, 700, 20
local RAIL, TITLE, STATUS, GAP, HEAD = 58, 38, 26, 8, 98
local frame, title, hint, scroll, body, current
local navs, built = {}, {}

-- Pages: key, sidebar label, hint under the title, builder (returns the page frame).
local PAGES

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end

-- Layout helper for pages built here: rows top to bottom, each section a card.
ns.Config:Register("settingsopen", { open = {} })

-- Section cards (redesign 01.12.2026, wish: "es sieht ziemlich wüst aus"): a section is a quiet
-- card (UI.SectionCard) with its head in a darker band; the content sits CARD_PX inside it, the
-- labels in one column, the controls at LABEL_W. Cards are CARD_GAP apart.
local CARD_PX, CARD_GAP, CARD_TOP, CARD_BOTTOM, LABEL_W = 16, 12, 12, 12, 170

local function sheet(width)
    local f = CreateFrame("Frame", nil, body)
    f:SetWidth(width)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        local handler = scroll:GetScript("OnMouseWheel")
        if handler then handler(scroll, delta) end
    end)
    local inner = width - CARD_PX * 2   -- usable width inside a card
    local y, controls = 0, {}
    local cardTop = -2                  -- top of the next card
    local pending  -- the line of a short switch alone in the left half (api.check)
    local api = { inner = inner, labelW = LABEL_W }
    -- Fold-out sections (wish 01.12.2026: "Einstellungen-Seiten auch aufklappbar"): every placed
    -- object is remembered with its line and its section; a click on a section head hides the
    -- section's objects, shrinks its card to the head and moves everything below up. Which
    -- sections are open is kept per profile (by title); the first section of a page is open.
    local items, sections, cur = {}, {}, nil
    f.searchItems = {}  -- labels for the settings search (text, object, section)
    local function track(obj, x, yy)
        items[#items + 1] = { obj = obj, x = x, y = yy, sec = cur }
        return obj
    end
    local function isOpen(sec)
        local o = ns.Config:Get("settingsopen").open
        if o[sec.key] == nil then return sec.index == 1 end
        return o[sec.key]
    end
    local relayout
    function api.section(text, note)
        pending = nil
        if cur then
            cur.y1 = y
            cardTop = y - CARD_BOTTOM - CARD_GAP
        end
        local headH = note and 46 or 30
        local card = ns.UI.SectionCard(f, headH)
        local h = ns.UI.FieldHead(card.inner, text, note)
        h:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PX + 14, -8)
        local sec = { card = card, head = h, y0 = cardTop, headH = headH, key = text, index = #sections + 1 }
        f.searchItems[#f.searchItems + 1] = { text = L(text), hint = note and L(note), obj = h, sec = sec }
        sections[#sections + 1] = sec
        local arrow = ns.UI.Chevron(card.inner, 9)
        arrow:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PX, -11)
        sec.arrow = arrow
        local btn = CreateFrame("Button", nil, f)
        btn:SetPoint("TOPLEFT", card.band, "TOPLEFT")
        btn:SetPoint("BOTTOMRIGHT", card.band, "BOTTOMRIGHT")
        btn:SetScript("OnClick", function()
            ns.Config:Get("settingsopen").open[sec.key] = not isOpen(sec)
            relayout()
        end)
        btn:SetScript("OnEnter", function()
            arrow:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
            Theme:SetRole(h, "labelBold", C.inkHi, Theme.fs.md)
        end)
        btn:SetScript("OnLeave", function()
            arrow:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
            Theme:SetRole(h, "labelBold", C.text, Theme.fs.md)
        end)
        sec.btn = btn
        y = cardTop - headH - CARD_TOP
        cur = sec
    end
    function api.row(label, control, height)
        pending = nil
        -- Field labels in soft ink, not dim (design revision 01.12.2026: easier to scan).
        local fs = Theme:Text(f, nil, C.inkSoft, "label")
        fs:SetText(L(label))
        track(fs, 0, y - 5)
        if label ~= "" then f.searchItems[#f.searchItems + 1] = { text = L(label), obj = fs, sec = cur } end
        track(control, LABEL_W, y)
        if control.Refresh then controls[#controls + 1] = control end
        y = y - (height or 32)
        return control
    end
    -- Switches in two columns (wish 01.12.2026: "die Breite nutzen, bei allen Menüs, wenn es
    -- passt"): a short switch that follows a short one takes the right half of its line; long
    -- labels keep the whole width. Any other item ends the pair.
    local half = math.floor(inner / 2)
    local function short(label) return #L(label) <= 40 end
    function api.check(label, get, set, onChange)
        local pair = pending ~= nil and short(label)
        local c = ns.UI.Check(f, short(label) and half - 16 or inner, label, get, set, function()
            api.refresh()
            if onChange then onChange() end
        end)
        if pair then
            track(c, half, pending)
            pending = nil
        else
            track(c, 0, y)
            pending = short(label) and y or nil
            y = y - 26
        end
        f.searchItems[#f.searchItems + 1] = { text = L(label), obj = c, sec = cur }
        controls[#controls + 1] = c
        return c
    end
    function api.button(text, w, onClick, x)
        pending = nil
        local b = ns.UI.Button(f, text, w, onClick)
        return track(b, x or 0, y)
    end
    function api.skip(dy) pending = nil y = y - dy end
    -- Any region or frame at the current line, full width.
    function api.custom(obj, height)
        pending = nil
        track(obj, 0, y)
        y = y - (height or 24)
        return obj
    end
    function api.note(text)
        pending = nil
        local fs = Theme:Text(f, nil, C.dimmer, "hint")
        fs:SetWidth(inner)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        fs:SetText(L(text))
        track(fs, 0, y)
        y = y - math.max(18, (fs:GetStringHeight() or 14) + 6)
        return fs
    end
    function api.refresh() for _, c in ipairs(controls) do c:Refresh() end end
    relayout = function()
        -- Shift per section: the summed height of the closed cards above it.
        local shift, shiftOf, bottom = 0, {}, y
        for _, sec in ipairs(sections) do
            shiftOf[sec] = shift
            local open = isOpen(sec)
            sec.open = open
            local openH = sec.y0 - (sec.y1 - CARD_BOTTOM)
            sec.card:Layout(0, sec.y0 + shift, width, open and openH or sec.headH, open)
            sec.arrow:SetOpen(open)
            if not open then shift = shift + openH - sec.headH end
            bottom = sec.y1 - CARD_BOTTOM
        end
        for _, it in ipairs(items) do
            local sec = it.sec
            local obj = it.obj
            if sec and not sec.open then
                if not it.folded then it.wasShown = obj:IsShown() end
                it.folded = true
                obj:Hide()
            else
                if it.folded then
                    it.folded = false
                    if it.wasShown then obj:Show() end
                end
                obj:ClearAllPoints()
                obj:SetPoint("TOPLEFT", f, "TOPLEFT", it.x + CARD_PX, it.y + (sec and shiftOf[sec] or 0))
            end
        end
        f:SetHeight(-bottom + 10 - shift)
        if ns.Settings and ns.Settings.Relayout then ns.Settings:Relayout(f) end
    end
    -- Settings search: open the section of an item.
    function f.RevealObj(obj)
        for _, it in ipairs(f.searchItems) do
            if it.obj == obj and it.sec and not isOpen(it.sec) then
                ns.Config:Get("settingsopen").open[it.sec.key] = true
                relayout()
                return
            end
        end
    end
    function api.finish()
        if cur then cur.y1 = y end
        f.Refresh = api.refresh
        f.sections = sections  -- tests
        relayout()
        api.refresh()
        return f
    end
    return api, f
end

local CONTENT_W = W - RAIL - GAP - PAD * 2 - 14

-- The general page: language, interface scale, size of BoroUI's windows.
local function buildGeneral()
    local s, f = sheet(CONTENT_W)
    local UI = ns.UI
    s.section("Sprache", "Wirkt nach dem Neuladen")
    local startLang = ns.Config:Get("general").language
    local langNote
    local langChoice = s.row("Sprache", UI.Choice(f, { { "auto", "Automatisch" }, { "de", "Deutsch" }, { "en", "English" } },
        cfgGet("general", "language"), cfgSet("general", "language"), function()
            s.refresh()
            if langNote then langNote:SetShown(ns.Config:Get("general").language ~= startLang) end
        end))
    -- The reload button sits beside the choice, so the card has no empty row for it (tested
    -- 01.12.2026: a gap under the language while the button was hidden).
    local reloadLang = ns.UI.Button(langChoice, "Neu laden", 120, ReloadUI)
    reloadLang:SetHot(true)
    reloadLang:SetPoint("LEFT", langChoice, "RIGHT", 12, 0)
    langNote = reloadLang
    langNote:SetShown(false)

    -- One scale (wish 01.12.2026: "einfach eine allgemeine Skalierungsoption", not three modes):
    -- the value is set straight on the interface, also below Blizzard's 0.64; "Blizzard" in the
    -- button gives the scale back to Blizzard's slider.
    s.section("Oberfläche", "Skalierung der ganzen Benutzeroberfläche")
    local function applyScale()
        if not ns.UIScale then return end
        if ns.Config:Get("uiscale").mode == "off" then ns.UIScale:Release() else ns.UIScale:Apply() end
    end
    s.row("Skalierung", UI.Stepper(f, function()
        local o = ns.Config:Get("uiscale")
        if o.mode == "fixed" then return o.value end
        return math.floor(UIParent:GetScale() * 100 + 0.5) / 100
    end, function(v)
        local o = ns.Config:Get("uiscale")
        o.value, o.mode = v, "fixed"
    end, 0.3, 1, 0.01, function(v) return ("%.2f"):format(v) end, function()
        s.refresh()
        applyScale()
    end, { edit = true }))
    s.button("Blizzards Regler verwenden", 220, function()
        ns.Config:Get("uiscale").mode = "off"
        applyScale()
        s.refresh()
    end, 170)
    s.skip(34)
    local now = s.note("")
    local info = s.note("")
    local refresh1 = s.refresh
    function s.refresh()
        refresh1()
        local blizz = GetCVar("useUiScale") == "1" and tonumber(GetCVar("uiscale")) or nil
        local mode = ns.Config:Get("uiscale").mode
        now:SetText(mode == "off" and L("Jetzt bestimmt Blizzards Regler: %s"):format(blizz and ("%.2f"):format(blizz)
            or L("aus (automatisch)")) or L("Jetzt bestimmt BoroUI: %.2f"):format(UIParent:GetScale()))
        local pp = ns.UIScale and ns.UIScale.PixelPerfect and ns.UIScale.PixelPerfect()
        info:SetText(pp and L("Linien sind immer ein Bildschirmpixel breit. Pixelgenau auf deinem Bildschirm: %.2f, doppelt: %.2f")
            :format(pp, pp * 2) or "")
    end

    s.section("Größe der BoroUI-Fenster", "Minimap, Damage Meter, Einheitenfenster, Buffs und Leisten: im Edit Mode")
    local function sizes() if ns.UIScale then ns.UIScale:ApplyElements() end end
    for _, e in ipairs({ { "settings", "Einstellungen" }, { "tray", "Addon-Tasche" } }) do
        s.row(e[2], UI.Stepper(f, cfgGet("elementScale", e[1]), cfgSet("elementScale", e[1]), 0.5, 2, 0.05, pct,
            sizes))
    end
    return s.finish()
end

-- Tools (menu overhaul 01.12.2026: before, all of it sat on "Allgemein"): moving BoroUI's frames,
-- dragging Blizzard's windows, spell IDs and the commands.
local function buildTools()
    local s, f = sheet(CONTENT_W)
    local UI = ns.UI
    s.section("Rahmen verschieben", "BoroUIs Rahmen; im Edit Mode lassen sie sich ebenso ziehen")
    s.button("Rahmen verschieben", 170, function()
        if ns.Hub then ns.Hub:ToggleMovers() end
    end)
    s.button("Positionen zurücksetzen", 190, function() ns.Mover:ResetAll() end, 180)
    s.skip(34)
    s.note("Rechtsklick auf einen Rahmen öffnet seine Einstellungen.")

    -- Blizzard's windows (Modules/WindowMover): the same settings as /boro windows.
    s.section("Blizzard-Fenster ziehen", "Charakter, Taschen, Weltkarte und andere Fenster mit der Maus verschieben")
    s.row("Ziehen mit", UI.Choice(f, { { "none", "Maus allein" }, { "shift", "Umschalt" }, { "ctrl", "Strg" },
        { "alt", "Alt" } }, cfgGet("windows", "modifier"), cfgSet("windows", "modifier"), function() s.refresh() end))
    s.check("Ort der Fenster merken", cfgGet("windows", "remember"), cfgSet("windows", "remember"))
    s.button("Gemerkte Orte löschen", 190, function()
        local m = ns:GetModule("WindowMover")
        if m and m.Reset then m:Reset() end
    end)
    s.skip(34)

    s.section("Zauber-IDs", "Für die Filter von Zeitleisten, Färbung und Auren; /boro auras listet, was auf dir liegt")
    s.check("IDs in Tooltips zeigen (Auren, Zauber, Gegenstände)", cfgGet("spellids", "tooltips"), cfgSet("spellids", "tooltips"))

    s.section("Befehle")
    s.note("/boro öffnet dieses Fenster, /boro help listet alle Befehle, /rl lädt die Oberfläche neu.")
    s.note("/boro unlock verschiebt BoroUIs Rahmen, /boro skin add gibt dem Fenster unter der Maus den BoroUI-Skin, "
        .. "/boro module <Name> on|off schaltet ein Modul.")
    return s.finish()
end

-- Blizzard parts BoroUI hides or replaces (menu overhaul 01.12.2026: from "Allgemein").
local function buildBlizzardParts()
    local s = sheet(CONTENT_W)
    s.section("Ausblenden", "Teile von Blizzards Oberfläche, die BoroUI verstecken kann")
    local function hidden() if ns.Hub then ns.Hub:ApplyHidden() end end
    s.check("Greifen/Wyvern an der Aktionsleiste", cfgGet("hide", "endCaps"), cfgSet("hide", "endCaps"), hidden)
    s.check("Taschenleiste (Öffnen mit Taste B)", cfgGet("hide", "bagBar"), cfgSet("hide", "bagBar"), hidden)

    s.section("Gruppe und Schlachtzug", "Blizzards Gruppenverwaltung am Bildschirmrand")
    local rcStart = ns.Config:Get("raidcontrol").enabled
    local rc = s.check("Gruppen-Lasche am Rand als Knopf „Gruppe/Raid“", cfgGet("raidcontrol", "enabled"), cfgSet("raidcontrol", "enabled"))
    rc.Refresh0 = rc.Refresh
    function rc:Refresh() self:Refresh0(ns.Config:Get("raidcontrol").enabled ~= rcStart and L("nach /reload") or nil) end
    s.note("Der Knopf lässt sich mit „Rahmen verschieben“ an einen anderen Ort ziehen.")
    return s.finish()
end

-- The look page: fonts, size, accent, surfaces. Takes effect after a reload.
local function buildLook()
    local s, f = sheet(CONTENT_W)
    local UI, Look = ns.UI, ns.Look
    local o = ns.Config:Get("look")
    local start = {}
    for k, v in pairs(o) do start[k] = v end
    local function changed()
        for k, v in pairs(o) do if start[k] ~= v then return true end end
        return false
    end
    local pending

    local function fontOf(key)
        if key == "borometer" then return nil end
        for _, ft in ipairs(Look.FONTS) do if ft[1] == key then return ft[3] end end
        local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
        return lsm and lsm:Fetch("font", key, true)
    end
    local function preview(key, fallback, text)
        local fs = Theme:Text(f, nil, C.inkSoft, "label")
        function fs:Refresh()
            local path = fontOf(o[key]) or fallback
            self:SetFont(path, 15, Theme:Flags(""))
            self:SetText(L(text))
        end
        return fs
    end
    local function onChange()
        s.refresh()
        pending:SetShown(changed())
    end

    s.section("Schrift", "Eigene Schriften anderer Addons erscheinen hier, wenn LibSharedMedia geladen ist")
    local disp = s.row("Überschriften, Zahlen", UI.Dropdown(f, 220, function() return Look:FontChoices() end,
        cfgGet("look", "display"), cfgSet("look", "display"), onChange, fontOf), 30)
    local pd = preview("display", "Interface\\AddOns\\BoroUI\\Media\\Fonts\\Anton.ttf", "BOROUI  466.8k")
    pd:SetPoint("LEFT", disp, "RIGHT", 14, 0)
    s.skip(4)
    local txt = s.row("Text", UI.Dropdown(f, 220, function() return Look:FontChoices() end,
        cfgGet("look", "body"), cfgSet("look", "body"), onChange, fontOf), 30)
    local pb = preview("body", "Interface\\AddOns\\BoroUI\\Media\\Fonts\\BoroSans-Regular.ttf",
        "Schaden, Heilung, Valley of Trials")
    pb:SetPoint("LEFT", txt, "RIGHT", 14, 0)
    s.skip(4)
    s.row("Schriftgröße", UI.Stepper(f, cfgGet("look", "scale"), cfgSet("look", "scale"), 0.8, 1.4, 0.05, pct, onChange))
    -- Previews take part in Refresh.
    local refresh0 = s.refresh
    function s.refresh() refresh0() pd:Refresh() pb:Refresh() end

    s.section("Akzentfarbe", "Gold auf Zahlen, Auswahl und dem heißen Knopf")
    local choices = {}
    for _, a in ipairs(Look.ACCENTS) do choices[#choices + 1] = { a[1], a[2] } end
    s.row("Farbe", UI.Choice(f, choices, cfgGet("look", "accent"), cfgSet("look", "accent"), onChange))

    s.section("Flächen und Rahmen")
    s.row("Deckkraft", UI.Stepper(f, cfgGet("look", "alpha"), cfgSet("look", "alpha"), 0.4, 1, 0.05, pct, onChange))
    s.row("Ecken", UI.Choice(f, { { "round", "Rund" }, { "soft", "Leicht rund" }, { "square", "Eckig" } },
        cfgGet("look", "corners"), cfgSet("look", "corners"), onChange))
    s.check("Rahmenlinien um Flächen", cfgGet("look", "rings"), cfgSet("look", "rings"), onChange)

    s.section("Kontur der Schrift", "Für alle BoroUI-Texte; Slug ist Blizzards schärferer Schriftrenderer")
    -- A dropdown: seven choices side by side would run past the card.
    s.row("Kontur", UI.Dropdown(f, 240, { { "role", "Standard" }, { "none", "Aus" }, { "outline", "Kontur" },
        { "thick", "Dick" }, { "slug", "Slug" }, { "slugthick", "Slug dick" },
        { "slugshadow", "Slug mit Schatten" } },
        cfgGet("look", "outline"), cfgSet("look", "outline"), onChange))
    s.check("Auch Blizzards Schriften (Fenster, Tooltips, Chat)", cfgGet("look", "outlineBlizzard"),
        cfgSet("look", "outlineBlizzard"), onChange)
    s.skip(10)

    local apply = s.button("Übernehmen und neu laden", 220, ReloadUI)
    apply:SetHot(true)
    s.button("Zurücksetzen", 130, function()
        for k, v in pairs(ns.Config:Defaults("look")) do o[k] = v end
        onChange()
    end, 232)
    s.skip(34)
    pending = s.note("Das Aussehen gilt für alles, was BoroUI zeichnet, und wirkt nach dem Neuladen.")
    pending:SetTextColor(C.lite[1], C.lite[2], C.lite[3])
    return s.finish()
end

-- The windows page: look of all skinned windows, one window on its own, dark quest text.
local function buildWindows()
    local s, f = sheet(CONTENT_W)
    local UI = ns.UI
    local Skin = ns.Skin
    local selected = "*"   -- "*" = all windows
    local function target()
        local o = ns.Config:Get("skinLook")
        if selected == "*" then return o end
        o.per[selected] = o.per[selected] or {}
        return o.per[selected]
    end
    local function get(key)
        return function()
            if selected == "*" then return ns.Config:Get("skinLook")[key] end
            return Skin.LookValue(selected, key)
        end
    end
    local function set(key) return function(v) target()[key] = v end end
    local function applyLook() Skin.ApplyAllLooks() s.refresh() end
    local function pct2(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end

    -- Order (menu overhaul 01.12.2026): the look of all windows first, then the windows with
    -- settings of their own. Chat and world map have their own pages now.
    s.section("Darstellung", "Für alle Fenster oder für eines allein")
    s.row("Fenster", UI.Dropdown(f, 240, function()
        local out = { { "*", "Alle Fenster" } }
        for _, n in ipairs(Skin.WindowNames()) do
            local label = ns.SkinLabels and ns.SkinLabels:Get(n) or n
            out[#out + 1] = { n, label }
        end
        if #out == 1 then out[2] = { "-", "(noch kein Fenster geöffnet)" } end
        return out
    end, function() return selected end, function(v) if v ~= "-" then selected = v end end, function() s.refresh() end))
    s.row("Deckkraft", UI.Stepper(f, get("alpha"), set("alpha"), 0.3, 1, 0.05, pct2, applyLook))
    s.row("Rahmenfarbe", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } },
        get("border"), set("border"), applyLook))
    s.row("Titelgröße", UI.Stepper(f, get("titleSize"), set("titleSize"), 12, 24, 0.5,
        function(v) return ("%s pt"):format(v) end, applyLook))
    s.row("Kontrast", UI.Choice(f, { { "normal", "Normal" }, { "high", "Hoch" } },
        cfgGet("skinLook", "contrast"), cfgSet("skinLook", "contrast"), applyLook))
    s.button("Wie alle Fenster", 170, function()
        if selected ~= "*" then ns.Config:Get("skinLook").per[selected] = nil end
        applyLook()
    end)
    s.skip(34)
    s.note("Die Liste zeigt die Fenster, die seit dem Laden einmal offen waren. Welche Fenster einen Skin "
        .. "bekommen, steht auf der Seite „Skins“.")

    s.section("Quest- und Gesprächsfenster")
    s.check("Dunkel mit heller Schrift (statt Pergament)", cfgGet("skinLook", "questDark"), cfgSet("skinLook", "questDark"),
        function() Skin.ApplyQuestDark() end)
    s.check("BoroUI-Schrift in Questtexten (Ausschalten wirkt nach dem Neuladen)", cfgGet("skinLook", "questFont"),
        cfgSet("skinLook", "questFont"), function() Skin.ApplyQuestFonts() end)
    s.note("Nutzt Blizzards Barrierefreiheits-Einstellung „Questtext-Kontrast“; ausgeschaltet kehrt dein alter Wert zurück. "
        .. "Fenster, die schon offen waren, zeigen den Hintergrund nach dem Neuladen richtig.")

    s.section("Charakterfenster")
    local function character() if Skin.ApplyCharacter then Skin.ApplyCharacter() end end
    s.check("Rahmen der Ausrüstung in Qualitätsfarbe", cfgGet("character", "qualityRing"), cfgSet("character", "qualityRing"),
        character)
    s.check("Gegenstandsstufe auf der Ausrüstung", cfgGet("character", "itemLevel"), cfgSet("character", "itemLevel"),
        character)

    s.section("Fenster anderer Addons", "Dungeon Journal, Auctionator, Chattynator und andere")
    s.note("Maus über das Fenster halten und /boro skin add eingeben: das Fenster bekommt den BoroUI-Skin, "
        .. "auch nach dem Neuladen. /boro skin remove zeigt die Liste, /boro skin remove <Name> nimmt eines heraus.")
    return s.finish()
end

-- Chat (menu overhaul 01.12.2026: from "Fenster-Aussehen"): Blizzard's chat in BoroUI's look.
local function buildChat()
    local s, f = sheet(CONTENT_W)
    local Skin = ns.Skin
    local function chat() if Skin.ApplyChat then Skin.ApplyChat() end end
    s.section("Chatfenster", "Blizzards Chatfenster im BoroUI-Look")
    s.row("Deckkraft", ns.UI.Stepper(f, cfgGet("chatskin", "alpha"), cfgSet("chatskin", "alpha"), 0, 1, 0.05, pct, chat))
    s.check("Kopfband mit den Reitern", cfgGet("chatskin", "head"), cfgSet("chatskin", "head"), chat)
    s.check("BoroUI-Schrift (Ausschalten wirkt nach dem Neuladen)", cfgGet("chatskin", "font"), cfgSet("chatskin", "font"), chat)
    s.note("Ort: „Rahmen verschieben“ (Chat), Größe: Blizzards Griff unten rechts. Ob der Chat einen Skin bekommt, steht auf der Seite „Skins“.")
    return s.finish()
end

-- World map (menu overhaul 01.12.2026: from "Fenster-Aussehen"), Modules/WorldMap/MapExtras.lua.
local function buildWorldMap()
    local s = sheet(CONTENT_W)
    local function mapx() local m = ns:GetModule("MapExtras") if m then m:Apply() end end
    s.section("Weltkarte", "Zusätze auf Blizzards Weltkarte")
    s.check("Dungeoneingänge zeigen (Blizzards Kartensymbole)", cfgGet("worldmap", "dungeons"), cfgSet("worldmap", "dungeons"), mapx)
    s.check("Angrenzende Gebiete an der Grenze beschriften (Klick öffnet sie)", cfgGet("worldmap", "neighbors"),
        cfgSet("worldmap", "neighbors"), mapx)
    s.note("Mit Leatrix Maps oder Leatrix Plus zeichnet BoroUI beides nicht selbst: Leatrix zeigt Eingänge und "
        .. "Übergänge genauer. Blizzards eigene Eingangssymbole schaltest du auf der Weltkarte im Filtermenü oben rechts.")
    return s.finish()
end

-- Action bars: Borometer's layout of Blizzard's action buttons (Modules/ActionBars).
local function buildActionBars()
    local s, f = sheet(CONTENT_W)
    local UI = ns.UI
    local AB = ns.ActionBarsModule
    local selected = 1
    local function bar() return AB.BarConfig(selected) end
    local function get(k) return function() return bar()[k] end end
    local function set(k) return function(v) bar()[k] = v end end
    local function relayout() AB:Layout(selected) s.refresh() end
    local startTake = ns.Config:Get("actionbars").takeover

    s.section("BoroUI-Aktionsleisten", "Blizzards Knöpfe, Tasten und Seitenwechsel bleiben; BoroUI ordnet sie an")
    local take = s.check("Aktionsleisten von BoroUI anordnen", cfgGet("actionbars", "takeover"),
        cfgSet("actionbars", "takeover"))
    take.Refresh0 = take.Refresh
    function take:Refresh() self:Refresh0(ns.Config:Get("actionbars").takeover ~= startTake and L("nach /reload") or nil) end
    -- A dropdown: nine bars side by side ran past the card (tested 01.12.2026).
    s.row("Leiste", UI.Dropdown(f, 220, { { 1, "Leiste 1" }, { 2, "Leiste 2" }, { 3, "Leiste 3" }, { 4, "Leiste 4" },
        { 5, "Leiste 5" }, { 6, "Leiste 6" }, { 7, "Leiste 7" }, { 8, "Leiste 8" }, { 9, "Haltungsleiste" } },
        function() return selected end, function(v) selected = v end, function() s.refresh() end))
    s.check("Diese Leiste anordnen (aus: Blizzards Platz nach /reload)", get("enabled"), set("enabled"), relayout)
    s.row("Knöpfe", UI.Stepper(f, get("count"), set("count"), 1, 12, 1, function(v) return ("%d"):format(v) end,
        relayout))
    s.row("Spalten", UI.Stepper(f, get("columns"), set("columns"), 1, 12, 1, function(v) return ("%d"):format(v) end,
        relayout))
    s.row("Knopfgröße", UI.Stepper(f, get("size"), set("size"), 20, 64, 1, function(v) return ("%d\194\160px"):format(v) end,
        relayout))
    s.row("Abstand", UI.Stepper(f, get("spacing"), set("spacing"), 0, 16, 1, function(v) return ("%d\194\160px"):format(v) end,
        relayout))
    s.row("Deckkraft", UI.Stepper(f, get("alpha"), set("alpha"), 0.1, 1, 0.05, pct, relayout))
    s.check("Erst bei Maus darüber zeigen", get("fade"), set("fade"), relayout)

    s.section("Mikromenü", "Ort und Größe: Seite „Blizzard-Rahmen“ oder „Verschieben“")
    local function micro() if ns.Skin.ApplyMicroMenu then ns.Skin.ApplyMicroMenu() end s.refresh() end
    s.row("Stil", UI.Choice(f, { { "buttons", "Knöpfe" }, { "icons", "Nur Symbole" } },
        cfgGet("micromenu", "style"), cfgSet("micromenu", "style"), micro))
    s.check("Mikromenü erst bei Maus darüber zeigen", cfgGet("micromenu", "fade"), cfgSet("micromenu", "fade"), micro)

    s.section("Schrift auf den Knöpfen", "Für alle Leisten")
    local function text() if ns.Skin.ApplyActionText then ns.Skin.ApplyActionText() end s.refresh() end
    local function pt(v) return ("%s pt"):format(v) end
    s.check("Tastenbelegung zeigen", cfgGet("actionbars", "showHotkey"), cfgSet("actionbars", "showHotkey"), text)
    s.row("Tastenbelegung", UI.Stepper(f, cfgGet("actionbars", "hotkeySize"), cfgSet("actionbars", "hotkeySize"), 8, 20, 0.5, pt, text))
    s.row("Anzahl", UI.Stepper(f, cfgGet("actionbars", "countSize"), cfgSet("actionbars", "countSize"), 9, 22, 0.5, pt, text))
    s.check("Makronamen zeigen", cfgGet("actionbars", "showMacroName"), cfgSet("actionbars", "showMacroName"), text)
    s.button("Verschieben", 140, function()
        if ns.Hub then ns.Hub:ToggleMovers() end
    end)
    s.skip(34)
    s.note("Leiste 1 ist die Hauptleiste mit Seitenwechsel (Gestalten, Fahrzeuge). Leisten 2–8 erscheinen nur, "
        .. "wenn sie in Blizzards Edit Mode eingeschaltet sind. Anordnen geht außerhalb des Kampfes.")
    return s.finish()
end

-- Borometer's own quest tracker (Modules/QuestTracker).
local function buildQuestTracker()
    local s, f = sheet(CONTENT_W)
    local UI = ns.UI
    local QT = ns.QuestTrackerModule
    local function apply() if QT and QT.Apply then QT:Apply() end s.refresh() end
    local function g(k) return cfgGet("questtracker", k) end
    local function st(k) return cfgSet("questtracker", k) end
    local start = ns.Config:Get("questtracker").enabled
    local function pt(v) return ("%s pt"):format(v) end
    local function px(v) return ("%d\194\160px"):format(v) end

    s.section("BoroUI-Quest-Tracker", "Klick öffnet die Quest, Umschalt+Klick lässt den Pfeil ihr folgen, Rechtsklick nimmt sie heraus, Klick auf die Stufe klappt sie ein")
    local on = s.check("Eigenen Quest-Tracker zeigen", g("enabled"), st("enabled"))
    on.Refresh0 = on.Refresh
    function on:Refresh() self:Refresh0(ns.Config:Get("questtracker").enabled ~= start and L("nach /reload") or nil) end
    s.check("Blizzards Tracker ausblenden (Einschalten nach /reload)", g("hideBlizzard"), st("hideBlizzard"))
    s.check("Questtitel in Schwierigkeitsfarbe", g("difficultyColor"), st("difficultyColor"), apply)
    s.check("Questies Tracker hat Vorrang (wenn er in Questie an ist)", g("yieldToQuestie"), st("yieldToQuestie"), apply)

    s.section("Größe")
    s.row("Breite", UI.Stepper(f, g("width"), st("width"), 180, 420, 10, px, apply))
    s.row("Höchste Höhe", UI.Stepper(f, g("maxHeight"), st("maxHeight"), 200, 1000, 20, px, apply))
    s.row("Überschrift", UI.Stepper(f, g("headSize"), st("headSize"), 11, 22, 0.5, pt, apply))
    s.row("Questtitel", UI.Stepper(f, g("titleSize"), st("titleSize"), 9, 18, 0.5, pt, apply))
    s.row("Ziele", UI.Stepper(f, g("lineSize"), st("lineSize"), 9, 16, 0.5, pt, apply))

    s.section("Aussehen")
    s.row("Hintergrund", UI.Choice(f, { { "card", "BoroUI-Karte" }, { "glass", "Dunkles Glas" }, { "none", "Ohne" } },
        g("background"), st("background"), apply))
    s.row("Deckkraft", UI.Stepper(f, g("bgAlpha"), st("bgAlpha"), 0.1, 1, 0.05, pct, apply))
    s.check("Stufe als Plakette vor dem Titel", g("showLevel"), st("showLevel"), apply)
    s.check("Fortschrittsbalken unter Zielen mit Zähler", g("progressBars"), st("progressBars"), apply)
    s.check("Erledigte Ziele ausblenden", g("hideFinished"), st("hideFinished"), apply)

    s.section("Auswahl und Reihenfolge")
    s.check("Nur Quests der aktuellen Zone", g("onlyZone"), st("onlyZone"), apply)
    s.row("Sortieren", UI.Choice(f, { { "watch", "Wie verfolgt" }, { "level", "Stufe" }, { "distance", "Nähe" } },
        g("sort"), st("sort"), apply))
    s.button("Alle Quests aufklappen", 200, function()
        wipe(ns.Config:Get("questtracker").folded)
        ns.Config:Get("questtracker").collapsed = false
        apply()
    end)
    s.skip(34)

    s.section("Im Kampf")
    s.row("Tracker", UI.Choice(f, { { "show", "Zeigen" }, { "fade", "Abdunkeln" }, { "hide", "Ausblenden" } },
        g("combat"), st("combat"), apply))
    s.row("Abgedunkelt", UI.Stepper(f, g("combatAlpha"), st("combatAlpha"), 0.1, 0.9, 0.05, pct, apply))
    s.section("Blizzards Tracker", "Aussehen, wenn der eigene Tracker aus ist oder Questies Vorrang hat")
    local function tracker() if ns.Skin.ApplyTracker then ns.Skin.ApplyTracker() end end
    s.check("Dunkle Glasfläche unter den Abschnitten", cfgGet("tracker", "glass"), cfgSet("tracker", "glass"), tracker)
    s.row("Deckkraft", UI.Stepper(f, cfgGet("tracker", "glassAlpha"), cfgSet("tracker", "glassAlpha"), 0.1, 0.9, 0.05,
        pct, tracker))
    s.row("Abschnittstitel", UI.Stepper(f, cfgGet("tracker", "headSize"), cfgSet("tracker", "headSize"), 11, 22, 0.5,
        function(v) return ("%s pt"):format(v) end, tracker))
    local function auto(v) return v == 0 and L("Automatisch") or ("%s pt"):format(v) end
    s.row("Questtitel", UI.Stepper(f, cfgGet("tracker", "titleSize"), cfgSet("tracker", "titleSize"), 0, 20, 0.5,
        auto, tracker))
    s.row("Ziele", UI.Stepper(f, cfgGet("tracker", "lineSize"), cfgSet("tracker", "lineSize"), 0, 18, 0.5,
        auto, tracker))

    s.button("Verschieben", 140, function()
        if ns.Hub then ns.Hub:ToggleMovers() end
    end)
    s.skip(34)
    s.note("Erfolge, Szenarien und Weltquests zeigt nur Blizzards Tracker; wer sie braucht, lässt ihn eingeschaltet.")
    return s.finish()
end

-- Blizzard frames in Borometer frames (Core/Holder.lua): one row per frame.
local function buildHolders()
    local s, f = sheet(CONTENT_W)
    local UI = ns.UI
    local H = ns.Holder
    s.section("Blizzard-Rahmen in BoroUI", "Ort über „Rahmen verschieben“ oder den Edit Mode; Blizzard rechnet weiter alles")
    for _, e in ipairs(H:Entries()) do
        local c = H:Config(e.key)
        local start = c.enabled
        -- Superseded by Borometer's own frames (own unit frames, own buff windows): said in the label.
        local spec = e.spec
        local replaced = spec and spec.skipIf and spec.skipIf()
        local label = replaced and (L(e.label) .. " " .. L("(ersetzt durch BoroUIs eigene)")) or e.label
        local check = s.check(label, function() return H:Config(e.key).enabled end,
            function(v) H:Config(e.key).enabled = v end)
        check.Refresh0 = check.Refresh
        function check:Refresh() self:Refresh0(H:Config(e.key).enabled ~= start and L("nach /reload") or nil) end
        s.row("   " .. L("Skalierung"), UI.Stepper(f, function() return H:Config(e.key).scale end,
            function(v) H:Config(e.key).scale = v end, 0.4, 2.5, 0.05, pct, function() H:Apply(e.key) s.refresh() end))
    end
    s.button("Verschieben", 140, function()
        if ns.Hub then ns.Hub:ToggleMovers() end
    end)
    s.skip(34)
    s.note("Größe und Inhalt der Rahmen selbst (Symbolgröße der Buffs, Breite des Meters, Rahmengröße der "
        .. "Einheitenfenster) bleiben Einstellungen von Blizzards Edit Mode. Einheitenfenster werden nur außerhalb "
        .. "des Kampfes verschoben.")
    return s.finish()
end

-- Buffs and debuffs: Borometer's own windows (Modules/Auras/PlayerAuras.lua) with grid, time,
-- sorting, filters and expiry per kind; the shared look (ring, timer ink, crop) also styles
-- Blizzard's buttons when the own windows are off (Skins/Auras.lua).
local function buildAuraLook()
    local s, f = sheet(CONTENT_W)
    local UI = ns.UI
    local PA = ns.PlayerAurasModule
    local kind = "buffs"
    local function apply()
        if ns.Skin.ApplyAuras then ns.Skin.ApplyAuras() end
        if PA then PA:Apply() end
        s.refresh()
    end
    local function g(k) return cfgGet("auralook", k) end
    local function st(k) return cfgSet("auralook", k) end
    local function kg(k) return function() return PA.KindConfig(kind)[k] end end
    local function ks(k) return function(v) PA.KindConfig(kind)[k] = v end end
    local function pt(v) return ("%s pt"):format(v) end
    local function px(v) return ("%d\194\160px"):format(v) end
    local function n(v) return ("%d"):format(v) end
    local start = ns.Config:Get("playerauras").enabled

    s.section("BoroUI-Buff-Fenster", "Eigene Fenster für Buffs und Debuffs; Blizzard ordnet, filtert und aktualisiert sie auch im Kampf")
    local on = s.check("Eigene Buff- und Debuff-Fenster (Blizzards aus)", cfgGet("playerauras", "enabled"), cfgSet("playerauras", "enabled"))
    on.Refresh0 = on.Refresh
    function on:Refresh() self:Refresh0(ns.Config:Get("playerauras").enabled ~= start and L("nach /reload") or nil) end
    s.row("Fenster", UI.Choice(f, { { "buffs", "Buffs" }, { "debuffs", "Debuffs" }, { "highlight", "Hervorgehoben" } },
        function() return kind end, function(v) kind = v end, function() s.refresh() end))
    local hl = s.check("Hervorgehobene Buffs: kurze eigene Buffs (Procs) zusätzlich groß", cfgGet("playerauras", "highlightOn"),
        cfgSet("playerauras", "highlightOn"))
    local hlStart = ns.Config:Get("playerauras").highlightOn
    hl.Refresh0 = hl.Refresh
    function hl:Refresh() self:Refresh0(ns.Config:Get("playerauras").highlightOn ~= hlStart and L("nach /reload") or nil) end
    s.row("Hervorgehoben bis", UI.Stepper(f, function() return PA.KindConfig("highlight").maxDur end,
        function(v) PA.KindConfig("highlight").maxDur = v end, 5, 300, 5,
        function(v) return ("%d\194\160s"):format(v) end, apply))

    s.section("Größe und Raster")
    s.row("Symbolgröße", UI.Stepper(f, kg("size"), ks("size"), 16, 64, 1, px, apply))
    s.row("Pro Reihe", UI.Stepper(f, kg("perRow"), ks("perRow"), 1, 24, 1, n, apply))
    s.row("Höchstens", UI.Stepper(f, kg("max"), ks("max"), 1, 40, 1, n, apply))
    s.row("Abstand", UI.Stepper(f, kg("spacing"), ks("spacing"), 0, 20, 1, px, apply))
    s.row("Reihenabstand", UI.Stepper(f, kg("rowSpacing"), ks("rowSpacing"), 0, 30, 1, px, apply))
    s.row("Wachsen nach", UI.Choice(f, { { "left", "Links" }, { "right", "Rechts" } }, kg("growX"), ks("growX"), apply))
    s.row("Neue Reihe", UI.Choice(f, { { "down", "Unten" }, { "up", "Oben" } }, kg("growY"), ks("growY"), apply))

    s.section("Zeit und Stapel")
    s.check("Restzeit zeigen", kg("timer"), ks("timer"), apply)
    s.row("Restzeit", UI.Choice(f, { { "below", "Unter dem Symbol" }, { "on", "Auf dem Symbol" } }, kg("timerPos"), ks("timerPos"), apply))
    s.row("Größe der Zeit", UI.Stepper(f, kg("timerSize"), ks("timerSize"), 8, 20, 0.5, pt, apply))
    s.row("Stapelzahl", UI.Choice(f, { { "BOTTOMRIGHT", "Unten rechts" }, { "TOPRIGHT", "Oben rechts" },
        { "CENTER", "Mitte" } }, kg("countPos"), ks("countPos"), apply))
    s.row("Größe der Stapel", UI.Stepper(f, kg("countSize"), ks("countSize"), 9, 24, 0.5, pt, apply))

    s.section("Schrift und Format")
    local function fontChoices()
        local out = { { "body", "Text (BoroUI)" }, { "display", "Zahlen (Anton)" } }
        for _, c in ipairs(ns.Look:FontChoices()) do if c[1] ~= "borometer" then out[#out + 1] = c end end
        return out
    end
    local EDGES = { { "outline", "Kontur" }, { "thick", "Dick" }, { "shadow", "Schatten" }, { "none", "Ohne" } }
    s.row("Schrift der Zeit", UI.Dropdown(f, 220, fontChoices, kg("timerFont"), ks("timerFont"), apply))
    s.row("Rand der Zeit", UI.Choice(f, EDGES, kg("timerEdge"), ks("timerEdge"), apply))
    s.row("Zeitformat", UI.Choice(f, { { "short", "Kurz (45s, 2m)" }, { "long", "Lang (1 Min 30 Sek)" } },
        kg("timerFormat"), ks("timerFormat"), apply))
    s.row("Schrift der Stapel", UI.Dropdown(f, 220, fontChoices, kg("countFont"), ks("countFont"), apply))
    s.row("Rand der Stapel", UI.Choice(f, EDGES, kg("countEdge"), ks("countEdge"), apply))
    s.check("Restzeit-Balken am unteren Rand", kg("bar"), ks("bar"), apply)
    s.row("Höhe des Balkens", UI.Stepper(f, kg("barHeight"), ks("barHeight"), 1, 8, 1, px, apply))

    s.section("Fläche")
    s.check("Fläche hinter dem Fenster", kg("bg"), ks("bg"), apply)
    s.row("Deckkraft der Fläche", UI.Stepper(f, kg("bgAlpha"), ks("bgAlpha"), 0.1, 1, 0.05, pct, apply))
    s.check("Erst bei Maus darüber zeigen", kg("fade"), ks("fade"), apply)

    s.section("Sortierung und Filter")
    s.row("Sortieren nach", UI.Choice(f, { { "time", "Restzeit" }, { "name", "Name" }, { "default", "Blizzard" } },
        kg("sort"), ks("sort"), apply))
    s.check("Umgekehrt", kg("reverse"), ks("reverse"), apply)
    s.check("Nur eigene (von dir oder deinem Begleiter)", kg("ownOnly"), ks("ownOnly"), apply)
    s.check("Dauerhafte ausblenden (ohne Ablaufzeit)", kg("hidePermanent"), ks("hidePermanent"), apply)

    s.section("Rand und Ablauf")
    s.check("Rand in der Farbe des Typs (Magie, Fluch, Gift, Krankheit)", kg("dispel"), ks("dispel"), apply)
    -- Look of the type (also the group auras and the designer's aura elements).
    s.row("Debuff-Typ als", UI.Choice(f, ns.DispelLook.STYLES, cfgGet("dispellook", "style"), cfgSet("dispellook", "style"),
        function() ns.DispelLook.RefreshAll() s.refresh() end))
    s.check("Ablauf-Spirale", kg("swipe"), ks("swipe"), apply)
    s.check("Kurz vor Ablauf golden pulsieren", kg("expiry"), ks("expiry"), apply)

    s.section("Für Buffs und Debuffs gemeinsam", "Gilt auch für Blizzards Symbole, wenn die eigenen Fenster aus sind")
    s.row("Rahmenfarbe", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "none", "Ohne" } },
        g("border"), st("border"), apply))
    s.row("Farbe der Zeit", UI.Choice(f, { { "soft", "Hell" }, { "accent", "Akzent" }, { "white", "Weiß" } },
        g("durationColor"), st("durationColor"), apply))
    s.check("Symbole eckig zuschneiden", g("crop"), st("crop"), apply)
    s.note("Rechtsklick auf einen Buff bricht ihn ab. Waffenverzauberungen stehen bei den Buffs. Änderungen am Aussehen "
        .. "wirken außerhalb des Kampfes. Ort: „Verschieben“. Ohne eigene Fenster gelten Rahmen, Zeit und Zuschnitt für Blizzards Symbole, "
        .. "Größe und Reihen dann im Edit Mode.")
    s.button("Verschieben", 140, function() if ns.Hub then ns.Hub:ToggleMovers() end end)
    s.skip(34)
    return s.finish()
end

-- Borometer's own unit frames (Modules/OwnFrames).
local function buildOwnFrames()
    local s, f = sheet(CONTENT_W)
    local UI = ns.UI
    local OF = ns.OwnFramesModule
    local selected = "player"
    local function fc() return OF.FrameConfig(selected) end
    local function apply() OF:Apply() s.refresh() end
    local start = ns.Config:Get("ownframes").enabled
    local function px(v) return ("%d\194\160px"):format(v) end

    s.section("BoroUI-Einheitenfenster", "Spieler, Ziel, Ziel des Ziels, Fokus: sieben Designs, Klassenfarbe, Absorbschild")
    local on = s.check("Eigene Einheitenfenster (Blizzards aus)", cfgGet("ownframes", "enabled"), cfgSet("ownframes", "enabled"))
    on.Refresh0 = on.Refresh
    function on:Refresh() self:Refresh0(ns.Config:Get("ownframes").enabled ~= start and L("nach /reload") or nil) end
    s.row("Design", UI.Choice(f, { { "flat", "Flach" }, { "portrait", "Mit Porträt" }, { "metal", "Glühendes Metall" },
        { "glass", "Glas" }, { "compact", "Kompakt" }, { "round", "Rund" }, { "blizzard", "Blizzard" } },
        cfgGet("ownframes", "style"), cfgSet("ownframes", "style"), apply))
    s.row("Lebenstext", UI.Choice(f, { { "percent", "Prozent" }, { "value", "Zahl" }, { "both", "Beides" },
        { "none", "Aus" } }, cfgGet("ownframes", "text"), cfgSet("ownframes", "text"), apply))
    -- Preview: all frames show with the player's values, so they can be set up without a target
    -- (wish 01.12.2026). Ends with combat and when the settings close.
    local previewButton
    local function previewText() return OF.IsPreview and OF.IsPreview() and "Vorschau aus" or "Vorschau zeigen" end
    previewButton = s.button(previewText(), 160, function()
        if OF.SetPreview then OF.SetPreview(not OF.IsPreview()) end
    end)
    OF.onPreview = function(on)
        previewButton.label:SetText(L(previewText()))
        previewButton:SetHot(on)
    end
    s.button("Verschieben", 140, function() if ns.Hub then ns.Hub:ToggleMovers() end end, 170)
    s.skip(30)
    s.note("Die Vorschau zeigt alle Fenster mit deinen eigenen Werten und ihrem Namen, bis zum Kampf oder bis die Einstellungen zugehen.")

    s.section("Auren am Ziel und Fokus", "Blizzards Aurenanzeige unter BoroUIs Fenster; Anzahl und Reihen wie bei Blizzard")
    local function ag(k) return function() return ns.Config:Get("ownframes").auras[k] end end
    local function as(k) return function(v) ns.Config:Get("ownframes").auras[k] = v end end
    s.check("Am Ziel zeigen", ag("target"), as("target"), apply)
    s.check("Am Fokus zeigen", ag("focus"), as("focus"), apply)
    s.row("Symbolgröße", UI.Stepper(f, ag("size"), as("size"), 14, 40, 1, px, apply))

    -- Phase A (02.12.2026): tooltip, state of the unit, target and hover edges (Status.lua).
    s.section("Tooltip und Zustand", "Tooltip beim Überfahren, Tot und Geist, Wiederbelebung, Beschwörung, Phase, Ziel-Rahmen")
    local function og0(k) return cfgGet("ownframes", k) end
    local function os0(k) return cfgSet("ownframes", k) end
    s.check("Tooltip beim Überfahren", og0("tooltip"), os0("tooltip"), apply)
    s.check("Tooltip im Kampf", og0("tooltipCombat"), os0("tooltipCombat"), apply)
    s.check("„Tot“ und „Geist“ statt Leben", og0("statusText"), os0("statusText"), apply)
    s.check("Symbole für Wiederbelebung, Beschwörung und andere Phase (Gruppe, Ziel, Fokus)", og0("statusIcons"),
        os0("statusIcons"), apply)
    s.check("Aktuelles Ziel in Gruppe und Boss hell umranden", og0("targetBorder"), os0("targetBorder"), apply)
    s.check("Gruppe und Boss beim Überfahren hervorheben", og0("hover"), os0("hover"), apply)

    -- Blizzard's class resources and totems under BoroUI's player frame (ClassPower.lua).
    s.section("Klassenressourcen", "Blizzards Leisten (Combopunkte, Runen, Heilige Kraft, Totems …) am Spielerfenster")
    local function cpApply() if OF.ClassPower then OF.ClassPower.Apply() end s.refresh() end
    s.check("Klassenressourcen und Totems zeigen", og0("classPower"), os0("classPower"), cpApply)
    -- "Frei": a place of its own in the move mode (ClassPower.lua, 02.12.2026).
    s.row("Ort", UI.Choice(f, { { "below", "Unter dem Spielerfenster" }, { "above", "Über dem Spielerfenster" },
        { "free", "Frei" } }, og0("classPowerPos"), os0("classPowerPos"), cpApply))
    s.note("„Frei“: die Leisten bekommen im Verschiebemodus einen eigenen Platz, z. B. zwischen Spieler- und Zielfenster.")

    -- Cast bars: places, designer and colours (Modules/OwnFrames/CastOptions.lua, 02.12.2026).
    if ns.CastLayout and ns.CastLayout.BuildOptions then ns.CastLayout.BuildOptions(s, f) end

    s.section("Farben")
    local function og(k) return cfgGet("ownframes", k) end
    local function os_(k) return cfgSet("ownframes", k) end
    s.row("Lebensfarbe", UI.Choice(f, { { "class", "Klasse" }, { "reaction", "Reaktion" }, { "fixed", "Fest" },
        { "gradient", "Nach Leben" } }, function() return OF.ColorMode() end, os_("colorMode"), apply))
    s.row("Feste Farbe", UI.Choice(f, { { "jade", "Jade" }, { "gold", "Gold" }, { "frost", "Frost" }, { "crimson", "Karmin" },
        { "smoke", "Rauch" }, { "dark", "Dunkel" } }, og("fixedColor"), os_("fixedColor"), apply))
    s.row("Hintergrund", UI.Choice(f, { { "comb", "Dunkel" }, { "pitch", "Schwarz" }, { "loss", "Verlust (rot)" } },
        og("lane"), os_("lane"), apply))
    local function swatch(field, onPick)
        return UI.ColorSwatch(f, function() return ns.Config:Get("ownframes")[field] end, function(rgb)
            ns.Config:Get("ownframes")[field] = rgb
            if onPick then onPick() end
        end, function() apply() s.refresh() end, function() return ns.Config:Get("ownframes")[field] ~= nil end)
    end
    s.row("", swatch("laneRGB", function() ns.Config:Get("ownframes").lane = "custom" end))
    s.row("Kraftfarbe", UI.Choice(f, { { "type", "Nach Art" }, { "accent", "Akzent" } }, og("powerColor"), os_("powerColor"), apply))
    s.row("Namensfarbe", UI.Choice(f, { { "text", "Hell" }, { "class", "Klasse" } }, og("nameColor"), os_("nameColor"), apply))
    s.row("Balkentextur", UI.Dropdown(f, 220, function() return ns.Look:BarChoices() end, og("barTexture"),
        os_("barTexture"), apply))

    s.check("Heilvorhersage: eingehende Heilung (eigene kräftiger) und Heilabsorption", og("healPrediction"),
        os_("healPrediction"), apply)
    s.check("Aggro als farbiger Rand (gelb, orange, rot)", og("threat"), os_("threat"), apply)
    s.check("Aggro auch an Ziel, Fokus und Boss zeigen", og("threatEnemy"), os_("threatEnemy"), apply)

    -- Textures and colours of every layer (wish 01.12.2026: "Texturen der Einheitenfenster,
    -- Schilde, Absorbschilde, Leben, Hintergrund").
    s.section("Texturen und Schilde", "Leben, Hintergrund, Schild, Heilabsorption und eingehende Heilung")
    local bars = function() return ns.Look:BarChoices() end
    s.row("Hintergrundtextur", UI.Dropdown(f, 220, bars, og("laneTexture"), os_("laneTexture"), apply))
    s.row("Schild", UI.Dropdown(f, 220, bars, og("shieldTexture"), os_("shieldTexture"), apply))
    s.check("Schild gestreift (wie Blizzards Raidfenster)", og("shieldStripes"), os_("shieldStripes"), apply)
    s.row("Schild-Deckkraft", UI.Stepper(f, function() return ns.Config:Get("ownframes").shieldAlpha or 0.7 end,
        os_("shieldAlpha"), 0.2, 1, 0.05, function(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end, apply))
    s.row("Schildfarbe", swatch("shieldRGB"))
    s.row("Heilabsorption", UI.Dropdown(f, 220, bars, og("healAbsorbTexture"), os_("healAbsorbTexture"), apply))
    s.row("Heilabsorption-Farbe", swatch("healAbsorbRGB"))
    s.row("Eingehende Heilung", UI.Dropdown(f, 220, bars, og("healTexture"), os_("healTexture"), apply))
    s.row("Heilungsfarbe", swatch("healRGB"))
    s.button("Farben zurücksetzen", 170, function()
        local o = ns.Config:Get("ownframes")
        o.shieldRGB, o.healAbsorbRGB, o.healRGB, o.laneRGB = nil, nil, nil, nil
        if o.lane == "custom" then o.lane = "comb" end
        apply()
        s.refresh()
    end, 170)
    s.skip(34)

    s.section("Je Fenster", "Größe und Texte; die vier Gruppenfenster und die fünf Bossfenster teilen sich eine Einstellung")
    -- Designer (Modules/OwnFrames/Designer.lua): elements of each frame in an enlarged preview.
    local designerBtn = s.button("Designer öffnen", 160, function() if OF.Designer then OF.Designer.Open() end end)
    designerBtn:SetHot(false)
    s.skip(32)
    -- A dropdown: seven windows side by side ran past the card (tested 01.12.2026).
    -- With the raid tiers (Raid.lua, 02.12.2026): their number and limits can change.
    local function windows()
        local list = { { "player", "Spieler" }, { "target", "Ziel" }, { "tot", "Ziel d. Ziels" },
            { "focus", "Fokus" }, { "pet", "Begleiter" }, { "party", "Gruppe" }, { "boss", "Boss" } }
        if OF.Raid and OF.Raid.IsActive() then
            for _, c in ipairs(OF.Raid.Choices()) do list[#list + 1] = c end
        end
        return list
    end
    s.row("Fenster", UI.Dropdown(f, 220, windows, function()
        if selected:find("^raid") and not OF.Raid.IsTier(selected) then selected = "player" end
        return selected
    end, function(v) selected = v end, function() s.refresh() end))
    -- Scale per frame, 50-200 % (wish 01.12.2026); sizes in px, typed in or with - and +.
    local typed = { edit = true }
    s.row("Skalierung", UI.Stepper(f, function() return fc().scale or 1 end, function(v) fc().scale = v end, 0.5, 2, 0.05,
        function(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end, apply,
        { edit = true, toShown = function(v) return math.floor(v * 100 + 0.5) end, fromShown = function(n) return n / 100 end }))
    s.row("Breite", UI.Stepper(f, function() return fc().width end, function(v) fc().width = v end, 40, 600, 1, px, apply, typed))
    s.row("Lebensbalken", UI.Stepper(f, function() return fc().health end, function(v) fc().health = v end, 6, 120, 1, px,
        apply, typed))
    s.row("Kraftbalken", UI.Stepper(f, function() return fc().power end, function(v) fc().power = v end, 0, 40, 1,
        function(v) return v == 0 and L("Aus") or px(v) end, apply, typed))
    -- Design "Blizzard" (Styles.lua, 02.12.2026): fixed sizes; the note says so while it is chosen.
    local fixedNote = s.note("")
    s.skip(16)
    local refreshFixed = s.refresh
    function s.refresh()
        refreshFixed()
        local note = OF.FixedSizeNote and OF.FixedSizeNote()
        fixedNote:SetText(note and L(note) or "")
    end
    local function fg(k) return function() return fc()[k] end end
    local function fs_(k) return function(v) fc()[k] = v end end
    s.check("Name", fg("showName"), fs_("showName"), apply)
    s.check("Leben als Text", fg("showHealth"), fs_("showHealth"), apply)
    s.check("Stufe", fg("showLevel"), fs_("showLevel"), apply)
    s.check("Kraft als Text (ab 8 px Kraftbalken)", fg("showPower"), fs_("showPower"), apply)
    -- The window's own health text, or the one for all (frames[<key>].text, 02.12.2026).
    s.row("Lebenstext", UI.Choice(f, { { "all", "Wie alle" }, { "percent", "Prozent" }, { "value", "Zahl" },
        { "both", "Beides" }, { "none", "Aus" } }, function() return fc().text or "all" end,
        function(v) fc().text = v ~= "all" and v or nil end, apply))
    s.row("Anordnung", UI.Choice(f, { { "split", "Name links" }, { "reverse", "Name rechts" }, { "center", "Mitte" }, { "tile", "Kachel" } },
        fg("layout"), fs_("layout"), apply))
    s.row("Schriftgröße", UI.Stepper(f, fg("textSize"), fs_("textSize"), 0, 20, 0.5,
        function(v) return v == 0 and L("Auto") or ("%s pt"):format(v) end, apply))
    -- Colour by a buff (Modules/OwnFrames/BuffTint.lua): the frame takes a colour while the chosen
    -- buff is on the unit; a dispellable debuff's colour lies above it.
    local function tint()
        local o = fc()
        o.bufftint = o.bufftint or { enabled = false, mine = true, color = "gold", mode = "fill", alpha = 0.3 }
        return o.bufftint
    end
    local function tg(k) return function() return tint()[k] end end
    local function ts(k) return function(v) tint()[k] = v end end
    s.check("Färben durch einen Buff oder eigenen Debuff (Entfernbares färbt darüber)", tg("enabled"), ts("enabled"), apply)
    s.row("Art", UI.Choice(f, OF.BUFFBAR_KINDS or {}, function() return tint().kind or "buff" end, ts("kind"), apply))
    local spellBox = UI.Input(f, 220, "Zauber-ID oder Name, Enter")
    local spellNote = Theme:Text(spellBox, nil, C.dimmer, "hint")
    spellNote:SetPoint("LEFT", spellBox, "RIGHT", 10, 0)
    function spellBox:Refresh()
        local id = tint().spell
        if not self:HasFocus() then self:SetText(id and tostring(id) or "") end
        local note = id and OF.SpellLabel and OF.SpellLabel(id) or ""
        if tint().kind == "debuff" and (selected == "player" or selected == "pet" or OF.IsGroupKey(selected)) then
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
            s.refresh()
        elseif id then
            tint().spell = id
            tint().enabled = true
            apply()
            s.refresh()
        else
            spellNote:SetText(L("Unbekannt: ID eingeben"))
        end
        self:ClearFocus()
    end)
    s.row("Buff", spellBox)
    s.check("Nur meiner", function() return tint().mine ~= false end, ts("mine"), apply)
    s.check("Bei Debuff: jeder eigene Debuff (auf dir und der Gruppe der einzige Weg)", tg("anyOwn"), ts("anyOwn"), apply)
    s.row("Farbe", UI.Choice(f, OF.BUFFBAR_COLORS or {}, tg("color"), ts("color"), apply))
    s.row("", UI.ColorSwatch(f, function() return tint().rgb end, function(rgb) tint().rgb, tint().color = rgb, "custom" end,
        function() apply() s.refresh() end, function() return tint().color == "custom" end))
    s.row("Färbt", UI.Choice(f, OF.TINT_MODES or {}, tg("mode"), ts("mode"), apply))

    -- Order (menu revision 01.12.2026): which frames exist, how the group is laid out, its auras,
    -- the dispel colour, then bosses. Before, all of it sat under "Weitere Fenster".
    s.section("Fenster an und aus", "Ein- und Ausschalten wirkt nach /reload")
    s.check("Begleiter", og("pet"), os_("pet"))
    s.check("Gruppe (ich und 1–4)", og("party"), os_("party"))
    s.check("Mich in der Gruppe zeigen", og("partySelf"), os_("partySelf"))
    s.check("Gruppenfenster immer zeigen, auch allein (mit mir)", og("partyAlways"), os_("partyAlways"))
    s.check("Gruppe auch im Schlachtzug zeigen", og("partyInRaid"), os_("partyInRaid"))
    s.check("Bossfenster (1–5)", og("boss"), os_("boss"))

    s.section("Gruppe", "Liste oder Kacheln wie Blizzards Raidfenster")
    s.row("Gruppe als", UI.Choice(f, { { "list", "Liste" }, { "tiles", "Kacheln" } }, og("partyStyle"), os_("partyStyle"), apply))
    s.row("Kacheln", UI.Choice(f, { { "horizontal", "Nebeneinander" }, { "vertical", "Untereinander" } },
        og("partyDir"), os_("partyDir"), apply))
    s.row("Je Reihe", UI.Stepper(f, og("partyPerRow"), os_("partyPerRow"), 1, 5, 1, tostring, apply))
    s.row("Abstand", UI.Stepper(f, function() local o = ns.Config:Get("ownframes") return o.partyGap or o.groupGap or 8 end,
        os_("partyGap"), 0, 60, 1, px, apply, { edit = true }))
    s.button("Wie Blizzards Raidfenster", 200, function() OF.ApplyTilePreset() s.refresh() end)
    s.skip(34)

    -- BoroUI's raid frames and their tiers (Modules/OwnFrames/RaidOptions.lua, 02.12.2026).
    if OF.Raid and OF.Raid.BuildOptions then OF.Raid.BuildOptions(s, f) end

    -- Debuffs and buffs beside the party rows (Modules/OwnFrames/GroupAuras.lua).
    s.section("Auren an der Gruppe", "Neben jeder Gruppenzeile; im Designer lassen sie sich frei setzen und filtern")
    local function gg(k) return cfgGet("groupdebuffs", k) end
    local function gs(k) return cfgSet("groupdebuffs", k) end
    local function gApply() if OF.GroupAuras then OF.GroupAuras.Apply() end s.refresh() end
    s.check("Debuffs an der Gruppe zeigen", gg("enabled"), gs("enabled"), gApply)
    s.row("Welche Debuffs", UI.Choice(f, { { "all", "Alle" }, { "dispellable", "Alle entfernbaren" },
        { "mine", "Nur meine Klasse" } }, function()
            local o = ns.Config:Get("groupdebuffs")
            return o.mode or (o.onlyDispel and "mine" or "all")
        end, gs("mode"), gApply))
    s.row("Debuffs je Zeile", UI.Stepper(f, gg("max"), gs("max"), 1, 8, 1, tostring, gApply))
    -- A grid of several rows (wish 02.12.2026); "Oben" over the frame or tile.
    s.row("Debuff-Reihen", UI.Stepper(f, gg("rows"), gs("rows"), 1, 4, 1, tostring, gApply))
    s.row("Debuff-Größe", UI.Stepper(f, gg("size"), gs("size"), 12, 36, 1, px, gApply))
    s.row("Debuffs an der Seite", UI.Choice(f, { { "right", "Rechts" }, { "left", "Links" }, { "inside", "Innen" },
        { "above", "Oben" } }, gg("side"), gs("side"), gApply))
    s.row("Debuff-Reihen wachsen", UI.Choice(f, { { "down", "Nach unten" }, { "up", "Nach oben" } }, gg("grow"), gs("grow"), gApply))
    local function bg(k) return cfgGet("groupbuffs", k) end
    local function bs(k) return cfgSet("groupbuffs", k) end
    s.check("Buffs an der Gruppe zeigen", bg("enabled"), bs("enabled"), gApply)
    s.check("Nur meine Buffs (HoTs, Schilde)", bg("onlyMine"), bs("onlyMine"), gApply)
    s.row("Buffs je Zeile", UI.Stepper(f, bg("max"), bs("max"), 1, 8, 1, tostring, gApply))
    s.row("Buff-Reihen", UI.Stepper(f, bg("rows"), bs("rows"), 1, 4, 1, tostring, gApply))
    s.row("Buff-Größe", UI.Stepper(f, bg("size"), bs("size"), 12, 36, 1, px, gApply))
    -- Longest duration (wish 01.12.2026): e.g. 60 s keeps HoTs and cooldowns, hides raid buffs.
    s.row("Buffs bis", UI.Stepper(f, function() return ns.Config:Get("groupbuffs").maxDur or 0 end, bs("maxDur"), 0, 3600, 10,
        function(v)
            if v <= 0 then return L("Aus") end
            return v >= 60 and ("%d\194\160min"):format(math.floor(v / 60 + 0.5)) or ("%d\194\160s"):format(v)
        end, gApply, { edit = true }))
    s.note("„Buffs bis“ blendet längere Buffs aus, z. B. 60 s: HoTs und Schaden-Cooldowns bleiben, Mal der Wildnis oder Seelenstärke verschwinden. Aus = alle mit Dauer.")
    s.row("Buffs an der Seite", UI.Choice(f, { { "left", "Links" }, { "right", "Rechts" }, { "inside", "Innen" },
        { "above", "Oben" } }, bg("side"), bs("side"), gApply))
    s.row("Buff-Reihen wachsen", UI.Choice(f, { { "down", "Nach unten" }, { "up", "Nach oben" } }, bg("grow"), bs("grow"), gApply))
    s.note("„Oben“ setzt die Reihe über das Gruppenfenster oder die Kachel; die Gruppe rückt dafür auseinander. Mehrere Reihen wachsen neben dem Fenster nach unten oder oben, über dem Fenster immer nach oben. In Raidkacheln bleiben die Auren innen in einer Reihe.")

    -- Frames coloured by a dispellable debuff (Modules/OwnFrames/DispelGlow.lua).
    s.section("Debuff-Färbung", "Fenster nehmen die Farbe eines entfernbaren Debuffs an; sie liegt über der Buff-Färbung")
    local function dg(k) return cfgGet("dispelglow", k) end
    local function ds(k) return cfgSet("dispelglow", k) end
    local function dApply() if OF.DispelGlow then OF.DispelGlow.Apply() end s.refresh() end
    s.check("Fenster färben sich nach entfernbarem Debuff", dg("enabled"), ds("enabled"), dApply)
    s.row("Färben bei", UI.Choice(f, { { "mine", "Nur meine Klasse" }, { "dispellable", "Alle entfernbaren" } },
        dg("mode"), ds("mode"), dApply))
    s.check("Auch Blizzards Schlachtzugsfenster färben", dg("raid"), ds("raid"), dApply)
    s.row("Randstärke", UI.Stepper(f, function() return ns.Config:Get("dispelglow").edge or 2 end, ds("edge"), 1, 4, 1, px,
        dApply))
    s.row("Farbe auf", UI.Choice(f, { { "health", "Lebensbalken" }, { "frame", "Ganzes Fenster" } },
        dg("area"), ds("area"), dApply))
    -- The strength belongs to the area: on the health fill stronger, over the whole frame faint.
    local function washKey() return ns.Config:Get("dispelglow").area == "frame" and "wash" or "healthWash" end
    s.row("Deckkraft der Farbe", UI.Stepper(f, function()
        local o = ns.Config:Get("dispelglow")
        return o[washKey()] or (washKey() == "wash" and 0.22 or 0.6)
    end, function(v) ns.Config:Get("dispelglow")[washKey()] = v end, 0, 1, 0.02,
        function(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end, dApply))
    s.note("Gilt für alle BoroUI-Einheitenfenster und Blizzards Schlachtzugsfenster. Auf dem Lebensbalken färbt sich nur das verbleibende Leben, seine Länge bleibt lesbar. In der Vorschau zeigen die Fenster eine Magie-Probe; Schilde liegen darüber. Fläche und Deckkraft wirken nach /reload.")

    -- Debuffs beside the boss frames (Modules/OwnFrames/BossAuras.lua, 02.12.2026).
    if OF.BuildBossAuraOptions then OF.BuildBossAuraOptions(s, f) end

    s.section("Boss und Ort", "Bossfenster und das Verschieben aller Einheitenfenster")
    s.row("Abstand der Bossfenster", UI.Stepper(f, og("groupGap"), os_("groupGap"), 0, 60, 1, px, apply, { edit = true }))
    s.button("Verschieben", 140, function()
        if ns.Hub then ns.Hub:ToggleMovers() end
    end)
    s.skip(34)
    s.note("Linksklick wählt das Ziel, Rechtsklick öffnet Blizzards Menü. Größe und Ort ändern sich nur außerhalb "
        .. "des Kampfes. Ausgeschaltet kommen Blizzards Fenster nach /reload zurück, mit den Einstellungen der Seite „Einheitenfenster“.")
    return s.finish()
end

-- Profiles (wish 01.12.2026): which profile this character uses, new, copy, delete, export and
-- import. Changes that swap the settings reload the interface (the modules read them at start).
local function buildProfiles()
    local s, f = sheet(CONTENT_W)
    local UI = ns.UI
    local Cfg = ns.Config
    local status = Theme:Text(f, nil, C.lite, "label")
    local REASONS = { name = "Bitte einen Namen angeben (höchstens 40 Zeichen).",
        exists = "Diesen Namen gibt es schon.", used = "Ein anderer Charakter nutzt dieses Profil.",
        empty = "Kein Text eingefügt.", size = "Der Text ist zu lang.", prefix = "Das ist kein BoroUI-Profil (BORO1:…).",
        broken = "Der Text ist beschädigt oder unvollständig.", noencoder = "Dieser Client kann keine Profile kodieren.",
        encode = "Export fehlgeschlagen.", missing = "Dieses Profil gibt es nicht mehr." }
    local function say(key) status:SetText(L(REASONS[key] or key or "")) end

    s.section("Profil dieses Charakters", "Jeder Charakter nutzt ein Profil. Wechseln, Kopieren und Importieren laden neu.")
    s.row("Aktives Profil", UI.Dropdown(f, 220, function()
        local out = {}
        for _, n in ipairs(Cfg:ProfileList()) do out[#out + 1] = { n, n } end
        return out
    end, function() return Cfg:ProfileName() end, function(v)
        if v ~= Cfg:ProfileName() and Cfg:UseProfile(v) then UI.AskReload("Das Profil ist gewechselt. Damit es wirkt, muss die Oberfläche neu geladen werden.") end
    end))

    -- Base profiles (Modules/Welcome/Welcome.lua): healer, damage, tank, shared by role.
    s.section("Basisprofile", "Fertige Profile je Rolle; alle Charaktere mit derselben Rolle teilen sie")
    s.button("Heiler", 120, function() if ns.Welcome then ns.Welcome.Choose("healer") end end, 0)
    s.button("Schaden", 120, function() if ns.Welcome then ns.Welcome.Choose("dps") end end, 128)
    s.button("Tank", 120, function() if ns.Welcome then ns.Welcome.Choose("tank") end end, 256)
    s.button("Willkommen zeigen", 170, function() if ns.Welcome then ns.Welcome.Open() end end, 384)
    s.skip(34)

    -- One place for every action on a profile (wish 01.12.2026: rename, copy): pick a profile,
    -- type a name where the action needs one.
    s.section("Profile verwalten", "Profil wählen, dann umbenennen, kopieren, übernehmen oder löschen")
    local other = Cfg:ProfileName()
    local pick = s.row("Profil", UI.Dropdown(f, 220, function()
        local out = {}
        for _, n in ipairs(Cfg:ProfileList()) do
            out[#out + 1] = { n, n == Cfg:ProfileName() and (n .. " (" .. L("aktiv") .. ")") or n }
        end
        return out
    end, function() return other end, function(v) other = v end))
    local newName = s.row("Neuer Name", UI.Input(f, 220, "z. B. Heiler"))
    local function typed()
        local n = newName:GetText()
        if not Cfg.ValidProfileName(n) then say("name") return nil end
        return n
    end
    s.button("Umbenennen", 130, function()
        local n = typed()
        if not (n and other) then return end
        local ok, why = Cfg:RenameProfile(other, n)
        if ok then
            other = n
            newName:SetText("")
            s.refresh()
            say("Umbenannt.")
        else say(why) end
    end, 170)
    s.button("Kopieren als", 130, function()
        local n = typed()
        if not (n and other) then return end
        local ok, why = Cfg:DuplicateProfile(other, n)
        if ok then
            newName:SetText("")
            s.refresh()
            say("Kopie angelegt.")
        else say(why) end
    end, 306)
    s.skip(34)
    s.button("In aktives übernehmen", 170, function()
        if other and other ~= Cfg:ProfileName() and Cfg:CopyProfile(other) then UI.AskReload("Das Profil ist gewechselt. Damit es wirkt, muss die Oberfläche neu geladen werden.") end
    end, 170)
    local armed = false
    local del
    del = s.button("Löschen", 120, function()
        if not other then return end
        if not armed then
            armed = true
            del.label:SetText(L("Wirklich löschen?"))
            return
        end
        armed = false
        del.label:SetText(L("Löschen"))
        local ok, why = Cfg:DeleteProfile(other)
        if ok then other = Cfg:ProfileName() s.refresh() say("Gelöscht.") else say(why or "used") end
    end, 346)
    s.skip(34)
    s.note("Übernehmen ersetzt die Einstellungen des aktiven Profils. Löschen geht nur bei Profilen, die kein Charakter nutzt.")

    s.section("Neues Profil", "Leer oder als Kopie des aktiven; dieser Charakter wechselt dann dorthin")
    local name = s.row("Name", UI.Input(f, 220, "z. B. Heiler"))
    local function create(asCopy)
        local n = name:GetText()
        if not Cfg.ValidProfileName(n) then return say("name") end
        if Cfg:NewProfile(n, asCopy) then UI.AskReload("Das Profil ist gewechselt. Damit es wirkt, muss die Oberfläche neu geladen werden.") else say("exists") end
    end
    s.button("Leer anlegen", 140, function() create(false) end, 170)
    s.button("Als Kopie anlegen", 160, function() create(true) end, 320)
    s.skip(34)

    s.section("Export", "Kurz wie im Edit Mode: nur, was vom Standard abweicht. Anklicken, Strg+C")
    local out = UI.TextArea(f, s.inner, 70)
    local scope = "all"
    -- A dropdown: five scopes side by side ran past the card (tested 01.12.2026).
    s.row("Bereich", UI.Dropdown(f, 220, Cfg.EXPORT_SCOPES, function() return scope end, function(v) scope = v end))
    s.button("Text erzeugen", 140, function()
        local ok, str, why = pcall(Cfg.ExportProfile, Cfg, scope)
        if not ok then return say(L("Export fehlgeschlagen: ") .. tostring(str)) end
        if not str then return say(why) end
        out:SetText(str)
        out.box:SetFocus()
        say(L("Text erzeugt (%d Zeichen)."):format(#str))
    end)
    s.skip(32)
    s.custom(out, 80)

    s.section("Import", "Text einfügen (Strg+V). Als neues Profil oder ins aktive: dort ändert sich nur, was der Text enthält")
    local inp = UI.TextArea(f, s.inner, 70)
    s.custom(inp, 80)
    local iname = s.row("Name", UI.Input(f, 220, "z. B. Von Freund"))
    s.button("Als neues Profil", 160, function()
        local ok, why = Cfg:ImportProfile(inp.box:GetText(), iname:GetText())
        if ok then UI.AskReload("Das Profil ist gewechselt. Damit es wirkt, muss die Oberfläche neu geladen werden.") else say(why) end
    end, 170)
    s.button("In aktives übernehmen", 180, function()
        local ok, why = Cfg:MergeIntoCurrent(inp.box:GetText())
        if ok then UI.AskReload("Das Profil ist gewechselt. Damit es wirkt, muss die Oberfläche neu geladen werden.") else say(why) end
    end, 336)
    s.skip(34)
    s.custom(status, 20)
    return s.finish()
end

-- Modules (wish 01.12.2026: "einzelne Module ausschalten, damit man andere Addons oder Blizzards
-- Standardfenster nutzen kann"). A module that is off does not start at the next login: what it
-- would replace stays Blizzard's (or another addon's). The switch is the profile's module list
-- (Config:SetModuleEnabled, also /boro module <name> on|off).
local MODULES = {
    { "OwnFrames", "Einheitenfenster (BoroUI)", "Spieler, Ziel, Fokus, Gruppe, Boss; aus: Blizzards Fenster" },
    { "CastBar", "Zauberleisten", "An BoroUIs Einheitenfenstern" },
    { "UnitFrames", "Skin für Blizzards Einheitenfenster", "Wenn BoroUIs eigene Fenster aus sind" },
    { "PlayerAuras", "Buffs und Debuffs", "Eigene Buff-Fenster; aus: Blizzards Buff-Leiste" },
    { "ActionBars", "Aktionsleisten", "Aus: Blizzards Leisten (oder Bartender, Dominos)" },
    { "Minimap", "Minimap", "Form, Kopfleiste, Knöpfe" },
    { "MapExtras", "Weltkarte", "Dungeon-Eingänge und Wege in andere Gebiete" },
    { "QuestTracker", "Quest-Tracker", "Aus: Blizzards Tracker (oder Questie, Kaliel's Tracker)" },
    { "XPBar", "Erfahrungsbalken", "Eigener Balken für Erfahrung, Ruf und Ehre" },
    { "DamageMeterSkin", "Damage-Meter-Skin", "Blizzards Meter im BoroUI-Design" },
    { "MeterVisibility", "Damage Meter: Sichtbarkeit", "Ein- und Ausblenden, Kopf bei Mausberührung" },
    { "Holders", "Blizzard-Rahmen", "Ort und Skalierung für Blizzards Fenster" },
    { "RaidControl", "Raid-Steuerung", "Blizzards Gruppenverwaltung als ein Knopf" },
    { "WindowMover", "Fenster verschieben", "Blizzards Fenster ziehen und ihren Ort merken" },
    { "UIScale", "UI-Skalierung", "Skalierung unter Blizzards Grenze" },
    { "Skins", "Skins", "Alle Fenster-Skins, auch Chat, Taschen und Details" },
}
Settings.MODULES = MODULES

local startedOn = {}
local function buildModules()
    local s, f = sheet(CONTENT_W)
    local Cfg = ns.Config
    s.section("Module", "Aus = BoroUI lässt diesen Teil in Ruhe; es gilt Blizzards Standard oder ein anderes Addon")
    -- Two columns, the description as a tooltip (wish 01.12.2026: "Warum eine lange Liste? Die
    -- Breite nutzen, den kleinen Text bei Mouseover anzeigen").
    local list = {}
    local known = {}
    for _, m in ipairs(MODULES) do
        if ns.modules[m[1]] then list[#list + 1] = m; known[m[1]] = true end
    end
    local rest = {}
    for name in pairs(ns.modules) do if not known[name] and name ~= "Dummy" then rest[#rest + 1] = name end end
    table.sort(rest)
    for _, name in ipairs(rest) do list[#list + 1] = { name, name, "" } end

    local COLS, ROW_H = 2, 30
    local colW = math.floor(s.inner / COLS)
    local rows = math.ceil(#list / COLS)
    local grid = CreateFrame("Frame", nil, f)
    grid:SetSize(s.inner, rows * ROW_H)
    local checks = {}
    for i, m in ipairs(list) do
        local name, label, desc = m[1], m[2], m[3]
        if startedOn[name] == nil then startedOn[name] = Cfg:IsModuleEnabled(name) end
        local c
        c = ns.UI.Check(grid, colW - 16, label, function() return Cfg:IsModuleEnabled(name) end,
            function(v) Cfg:SetModuleEnabled(name, v) end, function() c:Refresh() end)
        c.Refresh0 = c.Refresh
        function c:Refresh() self:Refresh0(Cfg:IsModuleEnabled(name) ~= startedOn[name] and L("nach /reload") or nil) end
        local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
        c:SetPoint("TOPLEFT", col * colW, -row * ROW_H)
        if desc ~= "" then
            c:HookScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(L(label), 1, 1, 1)
                GameTooltip:AddLine(L(desc), nil, nil, nil, true)
                GameTooltip:Show()
            end)
            c:HookScript("OnLeave", function() GameTooltip:Hide() end)
        end
        f.searchItems[#f.searchItems + 1] = { text = L(label), hint = desc ~= "" and L(desc) or nil, obj = c }
        c:Refresh()
        checks[#checks + 1] = c
    end
    function grid:Refresh() for _, c in ipairs(checks) do c:Refresh() end end
    s.custom(grid, rows * ROW_H + 6)
    s.note("Mit der Maus über einen Eintrag zeigt, was er tut. Änderungen wirken nach dem Neuladen.")
    s.skip(6)
    s.button("Neu laden", 140, ReloadUI)
    s.skip(34)
    return s.finish()
end

-- Pages in three groups (menu overhaul 01.12.2026, wish: "Funktionen passend sortieren"): the
-- basics of BoroUI, BoroUI's displays (own frames and the Blizzard displays they dress), windows
-- and Blizzard's parts. The keys stay what the slash commands, the movers (Core/Mover.lua) and
-- the module dialogs open.
PAGES = {
    { header = "Grundlagen", icon = "gear" },
    { "general", "Allgemein", "Sprache, Skalierung, Größe der BoroUI-Fenster", buildGeneral },
    { "look", "Aussehen", "Schrift, Kontur, Akzentfarbe, Flächen (nach dem Neuladen)", buildLook },
    { "profiles", "Profile", "Profil je Charakter, kopieren, Import und Export", buildProfiles },
    { "modules", "Module", "Teile von BoroUI an- und ausschalten", buildModules },
    { "tools", "Werkzeuge", "Rahmen verschieben, Fenster ziehen, Zauber-IDs, Befehle", buildTools },
    { header = "Kampf", icon = "bars" },
    { "ownframes", "Einheitenfenster", "BoroUIs Spieler-, Ziel- und Fokusfenster", buildOwnFrames ,
        module = "OwnFrames", addons = { "ElvUI", "ShadowedUnitFrames", "PitBull4", "UnhaltedUnitFrames" } },
    { "auras", "Buffs und Debuffs", "Eigene Fenster: Raster, Zeit, Sortierung, Filter", buildAuraLook ,
        module = "PlayerAuras", addons = { "ElvUI" } },
    { "actionbars", "Aktionsleisten", "Ort, Spalten, Größe, Abstand, Schrift", buildActionBars ,
        module = "ActionBars", addons = { "Bartender4", "Dominos", "ElvUI" } },
    { "meter", "Damage Meter", "Darstellung des Blizzard-Meters, Fenster koppeln",
        function() return ns.MeterOptions and ns.MeterOptions:Frame() end ,
        module = "DamageMeterSkin", addons = {} },
    { header = "Karte und Welt", icon = "compass" },
    { "minimap", "Minimap", "Form, Kopfleiste, Knöpfe", function() return ns.MinimapOptions and ns.MinimapOptions:Frame() end ,
        module = "Minimap", addons = { "SexyMap", "BasicMinimap", "ElvUI" } },
    { "worldmap", "Weltkarte", "Dungeon-Eingänge und Wege in andere Gebiete", buildWorldMap,
        module = "MapExtras", addons = {} },
    { "questtracker", "Quest-Tracker", "Eigener Tracker und Blizzards Tracker", buildQuestTracker ,
        module = "QuestTracker", addons = { "Questie", "!KalielsTracker", "KalielsTracker" } },
    { "chat", "Chat", "Blizzards Chatfenster im BoroUI-Look", buildChat, module = "Skins", addons = {} },
    { "xpbar", "Erfahrungsbalken", "Größe, Text, Farbe", function() return ns.XPBarOptions and ns.XPBarOptions:Frame() end ,
        module = "XPBar", addons = {} },
    { header = "Fenster und Blizzard", icon = "window" },
    { "windows", "Fenster-Aussehen", "Fläche, Rand, Titel, Kontrast, Quest- und Charakterfenster", buildWindows ,
        module = "Skins", addons = {} },
    { "skins", "Skins", "Jedes Fenster einzeln an- und ausschalten",
        function() return ns.SkinsPanel and ns.SkinsPanel:Frame() end },
    { "holders", "Blizzard-Rahmen", "Blizzards Rahmen mit Ort und Skalierung von BoroUI", buildHolders ,
        module = "Holders", addons = {} },
    { "unitframes", "Blizzard-Einheitenfenster", "Skin für Blizzards Fenster, wenn die eigenen aus sind",
        function() return ns.UnitFrameOptions and ns.UnitFrameOptions:Frame() end ,
        module = "UnitFrames", addons = { "ElvUI", "ShadowedUnitFrames", "PitBull4", "UnhaltedUnitFrames" } },
    { "blizzard", "Blizzard ausblenden", "Greifen, Taschenleiste, Gruppen-Lasche", buildBlizzardParts },
}
-- The group of each page (the rail's symbol and the title above the page switches).
local GROUPS = {}
do
    local group
    for _, p in ipairs(PAGES) do
        if p.header then
            group = { name = p.header, icon = p.icon, pages = {} }
            GROUPS[#GROUPS + 1] = group
        else
            p.group = group.name
            group.pages[#group.pages + 1] = p
        end
    end
end
Settings.GROUPS = GROUPS  -- tests
Settings.PAGES = PAGES  -- tests
Settings.PAGE_W = CONTENT_W  -- width of a page; UI.Foldify makes its cards this wide

local function page(key)
    for _, p in ipairs(PAGES) do if p[1] == key then return p end end
end

-- Builds a page on first use (hidden until shown).
local function ensurePage(p)
    local f = built[p[1]]
    if f then return f end
    f = p[4]()
    if not f then return nil end
    if f:GetParent() ~= body then ns.UI.Embed(f, body) else f:SetPoint("TOPLEFT", 0, 0) end
    built[p[1]] = f
    f:Hide()
    return f
end

-- Gate (wish 01.12.2026: "Settings ausblenden, wenn Questie oder andere Addons die Aufgabe
-- übernehmen", and for modules that are off): instead of the page a short card says why, with
-- the way out ("Trotzdem anzeigen" for this session, switch the module on or off).
local shownAnyway = {}
local function addonTitle(name)
    local t = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(name, "Title")
    t = type(t) == "string" and t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or name
    return t
end
local function gateReason(p)
    if shownAnyway[p[1]] then return nil end
    if p.module and ns.modules[p.module] and not ns.Config:IsModuleEnabled(p.module) then
        return "off"
    end
    for _, a in ipairs(p.addons or {}) do
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(a) then
            -- Questie only takes over while its own tracker is on.
            local qt = ns.QuestTrackerModule
            if not (a == "Questie" and qt and qt.QuestieOwns and not qt.QuestieOwns()) then return "addon", a end
        end
    end
    return nil
end
Settings.GateReason = gateReason  -- tests
function Settings.Page(key) return built[key] end  -- tests

local gate
local function showGate(p, reason, addon)
    if not gate then
        -- A card like the sections of a page (redesign 01.12.2026).
        gate = CreateFrame("Frame", nil, body)
        gate:SetSize(CONTENT_W, 200)
        Theme:Plate(gate, { radius = R.popover, grad = Theme.grad.lift2, ring = C.hair, keepRing = true, lit = true })
        gate.head = Theme:Text(gate, Theme.fs.md, C.text, "labelBold")
        gate.head:SetPoint("TOPLEFT", 16, -14)
        gate.text = Theme:Text(gate, nil, C.inkSoft, "body")
        gate.text:SetPoint("TOPLEFT", 16, -40)
        gate.text:SetWidth(CONTENT_W - 32)
        gate.text:SetJustifyH("LEFT")
        gate.text:SetWordWrap(true)
        gate.a = ns.UI.Button(gate, "", 260, function() if gate.onA then gate.onA() end end)
        gate.b = ns.UI.Button(gate, "", 200, function() if gate.onB then gate.onB() end end)
        built.__gate = gate
    end
    local label = L(p[2])
    if reason == "off" then
        gate.head:SetText(L("Modul aus"))
        gate.text:SetText(L("Das Modul „%s“ ist aus. BoroUI lässt diesen Teil in Ruhe; es gilt Blizzards Standard oder ein anderes Addon."):format(label))
        gate.a:SetText(L("Modul einschalten und neu laden"))
        gate.onA = function() ns.Config:SetModuleEnabled(p.module, true) ns.UI.AskReload() end
    else
        gate.head:SetText(L("Ein anderes Addon übernimmt"))
        gate.text:SetText(L("%s ist geladen und übernimmt „%s“. BoroUIs Einstellungen dafür sind ausgeblendet; stell es in %s ein. Damit sich nichts doppelt, kannst du BoroUIs Modul ausschalten."):format(addonTitle(addon), label, addonTitle(addon)))
        gate.a:SetText(L("BoroUI-Modul ausschalten und neu laden"))
        gate.onA = function() ns.Config:SetModuleEnabled(p.module, false) ns.UI.AskReload() end
    end
    gate.b:SetText(L("Trotzdem anzeigen"))
    gate.onB = function() shownAnyway[p[1]] = true Settings:Open(p[1]) end
    local th = math.max(20, gate.text:GetStringHeight() or 20)
    gate.a:ClearAllPoints()
    gate.a:SetPoint("TOPLEFT", 16, -40 - th - 16)
    gate.b:ClearAllPoints()
    gate.b:SetPoint("LEFT", gate.a, "RIGHT", 8, 0)
    gate:SetHeight(40 + th + 16 + 24 + 16)
    gate:SetPoint("TOPLEFT", 0, -2)
    gate:Show()
    body:SetHeight(th + 120)
    scroll:SetVerticalScroll(0)
end

-- Sidebar entries of pages that are gated (module off, another addon takes over) in quiet ink.
local function refreshNav()
    for _, p in ipairs(PAGES) do
        local nav = not p.header and navs[p[1]]
        if nav then nav:SetMuted(gateReason(p) ~= nil) end
    end
end

local showGroup  -- below, with the rail
local function showPage(key)
    local p = page(key) or PAGES[2]
    current = p[1]
    refreshNav()
    for k, nav in pairs(navs) do nav:SetActive(k == current) end
    if showGroup then showGroup(p.group, p[1]) end
    title:SetText(L(p.group or ""))
    hint:SetText(L(p[3]))
    for _, f in pairs(built) do f:Hide() end
    local reason, addon = gateReason(p)
    if reason then showGate(p, reason, addon) return end
    local f = ensurePage(p)
    if not f then return end
    f:Show()
    if f.Refresh then f:Refresh() end
    if f.embedded and f.OnPage then f:OnPage() end
    local h = (f:GetHeight() or 0) - (f.embedded and not f.keepHead and 46 or 0)
    body:SetHeight(math.max(1, h))
    scroll:SetVerticalScroll(0)
end

-- Search (wish 01.12.2026: "ein kleines Suchfenster, um Einstellungen zu finden"). The index is
-- built once, on the first search: every page is built (hidden) and its labels collected - the
-- sheet pages list theirs (rows, switches, section heads), the module pages give their section
-- heads and switches (searchText). A hit opens the page, unfolds the section, scrolls to the item
-- and lights it up briefly. Nothing runs while the field is empty.
local index
local function collect(obj, out, depth)
    if depth > 7 or not obj then return end
    if obj.searchText then out[#out + 1] = { text = obj.searchText, hint = obj.searchHint, obj = obj } end
    if type(obj.GetRegions) == "function" then
        for _, rg in ipairs({ obj:GetRegions() }) do
            if rg.searchText then out[#out + 1] = { text = rg.searchText, hint = rg.searchHint, obj = rg } end
        end
    end
    if type(obj.GetChildren) == "function" then
        for _, ch in ipairs({ obj:GetChildren() }) do collect(ch, out, depth + 1) end
    end
end

local function buildIndex()
    index = {}
    for _, p in ipairs(PAGES) do
        if not p.header then
            index[#index + 1] = { key = p[1], page = L(p[2]), text = L(p[2]), hint = L(p[3]), isPage = true }
            local ok, f = pcall(ensurePage, p)
            if ok and f then
                local list = f.searchItems
                if not list then
                    list = {}
                    collect(f, list, 0)
                end
                local seen = {}
                for _, it in ipairs(list) do
                    local t = type(it.text) == "string" and it.text or nil
                    if t and #t > 1 and not seen[t] then
                        seen[t] = true
                        index[#index + 1] = { key = p[1], page = L(p[2]), text = t, hint = it.hint, obj = it.obj }
                    end
                end
            end
        end
    end
    return index
end
Settings.BuildIndex = buildIndex  -- tests

-- Hits for a query: whole words first, then starts of words, then anywhere; pages before items.
function Settings:Search(query)
    query = (query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if #query < 2 then return {} end
    if not index then buildIndex() end
    local hits = {}
    for _, e in ipairs(index) do
        local t = e.text:lower()
        local pos = t:find(query, 1, true)
        local inHint = not pos and e.hint and e.hint:lower():find(query, 1, true)
        if pos or inHint then
            local score = pos and (pos == 1 and 0 or (t:sub(pos - 1, pos - 1):match("[%s%-/(„]") and 1 or 2)) or 3
            if e.isPage then score = score - 0.5 end
            hits[#hits + 1] = { entry = e, score = score }
        end
    end
    table.sort(hits, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        return a.entry.text < b.entry.text
    end)
    local out = {}
    for i = 1, math.min(9, #hits) do out[i] = hits[i].entry end
    return out
end

local flash
local function lightUp(obj)
    if not flash then
        flash = CreateFrame("Frame", nil, body)
        flash.plate = Theme:Plate(flash, { radius = R.nest, fill = C.pickWash, ring = C.gold })
        local ag = flash:CreateAnimationGroup()
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1)
        a:SetToAlpha(0)
        a:SetDuration(0.9)
        a:SetStartDelay(1.1)
        ag:SetScript("OnFinished", function() flash:Hide() end)
        flash.anim = ag
    end
    flash:ClearAllPoints()
    flash:SetPoint("TOPLEFT", body, "TOPLEFT", -6, 0)
    flash:SetPoint("RIGHT", body, "RIGHT", 4, 0)
    flash:SetPoint("TOP", obj, "TOP", 0, 5)
    flash:SetPoint("BOTTOM", obj, "BOTTOM", 0, -5)
    flash:SetFrameLevel(body:GetFrameLevel() + 1)
    flash:SetAlpha(1)
    flash:Show()
    flash.anim:Stop()
    flash.anim:Play()
end

-- Opens a hit: page, section, scroll position, light.
function Settings:GoTo(e)
    if not e then return end
    self:Open(e.key)
    local f = built[e.key]
    if not (f and e.obj) then return end
    if f.RevealObj then f.RevealObj(e.obj) end
    local bt, ot = body:GetTop(), e.obj:GetTop()
    if bt and ot then
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        local range = scroll:GetVerticalScrollRange() or 0
        scroll:SetVerticalScroll(math.max(0, math.min(range, bt - ot - 40)))
        local handler = scroll:GetScript("OnScrollRangeChanged")
        if handler then handler(scroll) end
    end
    lightUp(e.obj)
end

local function buildSearch(side)
    local UI = ns.UI
    local box = UI.Input(side, 240, "Einstellung suchen")
    local results = CreateFrame("Frame", nil, frame)
    results:SetWidth(380)
    results:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -4)
    results:SetFrameLevel(frame:GetFrameLevel() + 30)
    Theme:Plate(results, { radius = R.popover, grad = Theme.grad.lift2, ring = C.hairStrong, lit = true })
    results:Hide()
    local rows = {}
    local none = Theme:Text(results, nil, C.dim, "label")
    none:SetPoint("TOPLEFT", 12, -10)
    none:SetText(L("Nichts gefunden"))
    local hits = {}
    local function row(i)
        if rows[i] then return rows[i] end
        local b = CreateFrame("Button", nil, results)
        b:SetSize(364, 36)
        b:SetPoint("TOPLEFT", 8, -6 - (i - 1) * 37)
        local wash = Theme:Plate(b, { radius = R.nest, fill = C.pickWash, ring = false })
        wash:SetShown(false)
        b.t = Theme:Text(b, nil, C.text, "labelBold")
        b.t:SetPoint("TOPLEFT", 8, -4)
        b.t:SetWidth(348)
        b.t:SetJustifyH("LEFT")
        b.p = Theme:Text(b, nil, C.dim, "hint")
        b.p:SetPoint("TOPLEFT", b.t, "BOTTOMLEFT", 0, -2)
        b.p:SetWidth(348)
        b.p:SetJustifyH("LEFT")
        b:SetScript("OnEnter", function() wash:SetShown(true) end)
        b:SetScript("OnLeave", function() wash:SetShown(false) end)
        b:SetScript("OnClick", function()
            box:ClearFocus()
            results:Hide()
            Settings:GoTo(b.entry)
        end)
        rows[i] = b
        return b
    end
    local function show()
        hits = Settings:Search(box:GetText())
        local q = box:GetText() or ""
        if #q:gsub("%s", "") < 2 then results:Hide() return end
        for i, e in ipairs(hits) do
            local b = row(i)
            b.entry = e
            b.t:SetText(e.text)
            b.p:SetText(e.isPage and L("Seite") or e.page)
            b:Show()
        end
        for i = #hits + 1, #rows do rows[i]:Hide() end
        none:SetShown(#hits == 0)
        results:SetHeight(math.max(36, #hits * 37 + 12))
        results:Show()
    end
    box:HookScript("OnTextChanged", show)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        results:Hide()
        if hits[1] then Settings:GoTo(hits[1]) end
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
        results:Hide()
    end)
    frame:HookScript("OnHide", function() results:Hide() end)
    Settings.searchBox, Settings.searchResults = box, results
    return box
end

-- Page switch (design revision 02.12.2026): the pages of a group stand as a row of switches on a
-- well in the surface's head (DESIGN.md, Umschalter): at rest only the label in smoke; under the
-- pointer a gold wash; the open page on the surf-on plate with lite ink (the selection carries
-- the gold). Pages that are gated show their label in ash.
local NAV_H = 26
local function navButton(parent, label, key)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(80, NAV_H)
    local on = Theme:Plate(b, { radius = R.control, grad = Theme.grad.surfOn, ring = C.ctlEdge, keepRing = true, lit = true })
    local wash = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = false, base = 1 })
    local fs = Theme:Text(b, nil, C.dim, "label")
    fs:SetPoint("CENTER", 0, 0)
    fs:SetText(L(label))
    -- As wide as its label (the bold one, so the row stands still when the choice changes).
    Theme:SetRole(fs, "labelBold", C.dim)
    local tw = fs.GetStringWidth and fs:GetStringWidth() or 0
    if not tw or tw < 8 then tw = #L(label) * 7 end
    b.natural = math.floor(tw + 0.5) + 22
    b:SetWidth(b.natural)
    wash:SetShown(false)
    local active, muted = false, false
    local function ink()
        if active then return C.lite end
        return muted and C.dimmer or C.dim
    end
    function b:SetActive(state)
        active = state
        on:SetShown(state)
        Theme:SetRole(fs, state and "labelBold" or "label", ink())
    end
    function b:SetMuted(state)
        muted = state and true or false
        Theme:SetRole(fs, active and "labelBold" or "label", ink())
    end
    b:SetScript("OnEnter", function()
        if active then return end
        wash:SetShown(true)
        Theme:SetRole(fs, "label", C.inkHi)
    end)
    b:SetScript("OnLeave", function()
        wash:SetShown(false)
        Theme:SetRole(fs, active and "labelBold" or "label", ink())
    end)
    b:SetScript("OnClick", function() wash:SetShown(false) showPage(key) end)
    b:SetActive(false)
    return b
end

-- Rail button (DESIGN.md, Symbolleiste): 42 x 42, the group's symbol in smoke; under the pointer a
-- wash and the name as a bubble beside it; the open group on a tint with its symbol in lite ink
-- and the 3 x 16 edge in gold at the window's left edge.
local MEDIA = "Interface\\AddOns\\BoroUI\\Media\\"
local function railButton(parent, group, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(42, 42)
    local on = Theme:Plate(b, { radius = R.popover, fill = C.tint, ring = false })
    local wash = Theme:Plate(b, { radius = R.popover, fill = C.tintSoft, ring = false, base = 1 })
    wash:SetShown(false)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(MEDIA .. "nav-" .. group.icon .. ".tga")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER")
    local edge = b:CreateTexture(nil, "ARTWORK")
    edge:SetTexture(Theme.bar)
    edge:SetSize(3, 16)
    edge:SetPoint("RIGHT", b, "LEFT", -5, 0)
    edge:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    local tip = CreateFrame("Frame", nil, b)
    tip:SetFrameLevel(b:GetFrameLevel() + 40)
    tip:SetPoint("LEFT", b, "RIGHT", 10, 0)
    Theme:Plate(tip, { radius = R.popover, grad = Theme.grad.surfTip, ring = C.hairStrong, keepRing = true, lit = true })
    local tfs = Theme:Text(tip, nil, C.text, "label")
    tfs:SetPoint("CENTER")
    tfs:SetText(L(group.name))
    local tw = tfs.GetStringWidth and tfs:GetStringWidth() or 0
    if not tw or tw < 8 then tw = #L(group.name) * 7 end
    tip:SetSize(tw + 22, 26)
    tip:Hide()
    local active = false
    local function paint(hover)
        local c = active and C.lite or (hover and C.inkHi or C.dim)
        icon:SetVertexColor(c[1], c[2], c[3], 1)
    end
    function b:SetActive(state)
        active = state
        on:SetShown(state)
        edge:SetShown(state)
        paint(false)
    end
    b:SetScript("OnEnter", function() wash:SetShown(not active) tip:Show() paint(true) end)
    b:SetScript("OnLeave", function() wash:SetShown(false) tip:Hide() paint(false) end)
    b:SetScript("OnClick", function() wash:SetShown(false) tip:Hide() onClick() end)
    b.icon, b.tip = icon, tip
    b:SetActive(false)
    return b
end

local function pixelLine(owner, horizontal)
    local t = owner:CreateTexture(nil, "ARTWORK")
    t:SetTexture(Theme.bar)
    local c = C.hairStrong
    t:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    Theme:PixelLine(t, horizontal)
    return t
end

local function build()
    local UI = ns.UI
    frame = CreateFrame("Frame", "BorometerSettings", UIParent)
    frame:SetSize(W, H)
    frame:SetPoint("CENTER")
    frame:SetScale(ns.ElementScale and ns.ElementScale("settings") or 1)
    frame:SetFrameStrata("DIALOG")
    -- Not clamped: with a larger UI scale ("Fest", "Blizzard") the scrolled page reaches past the
    -- screen, and clamping held the content still (tested 30.11.2026: scrolling worked only with
    -- "Pixelgenau"). The window opens centred; dragging stops at the screen edge (OnDragStop).
    frame:SetClampedToScreen(false)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        -- Keep the head on screen without clamping the whole frame.
        local top, left = self:GetTop(), self:GetLeft()
        local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
        if top and left and sw and sh then
            local x = math.max(-W + 120, math.min(sw - 120, left))
            local y = math.max(80, math.min(sh, top))
            self:ClearAllPoints()
            self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        end
    end)
    frame:Hide()
    frame:SetScript("OnHide", function()
        local OF = ns.OwnFramesModule
        if OF and OF.IsPreview and OF.IsPreview() then OF.SetPreview(false) end
    end)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BorometerSettings") end
    -- The ground is pitch (title bar, rail and status bar lie on it, the darkest step).
    Theme:Plate(frame, { radius = R.surface, fill = C.pitch, ring = C.hairStrong, keepRing = true, lit = true })

    -- The content: one rounded surface with some air to the window's edge, a step lighter than
    -- the ground, with the light edge on top.
    local surface = CreateFrame("Frame", nil, frame)
    surface:SetPoint("TOPLEFT", frame, "TOPLEFT", RAIL, -TITLE)
    surface:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -GAP, STATUS)
    surface:SetFrameLevel(frame:GetFrameLevel() + 1)
    Theme:Plate(surface, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hair, keepRing = true, lit = true })
    Settings.surface = surface

    -- Everything drawn on the window lies on `over`, above the surface; it takes no mouse, so the
    -- window still drags by any free spot.
    local over = CreateFrame("Frame", nil, frame)
    over:SetAllPoints(frame)
    over:SetFrameLevel(frame:GetFrameLevel() + 3)
    local headLine = pixelLine(over, true)
    headLine:SetVertexColor(C.hair[1], C.hair[2], C.hair[3], C.hair[4] or 1)
    headLine:SetPoint("TOPLEFT", surface, "TOPLEFT", 1, -HEAD)
    headLine:SetPoint("TOPRIGHT", surface, "TOPRIGHT", -1, -HEAD)

    -- Title bar: the word mark, the search in the middle, on the right reload, Edit Mode, close.
    local side = CreateFrame("Frame", nil, frame)
    side:SetAllPoints(frame)
    side:SetFrameLevel(frame:GetFrameLevel() + 3)
    local word = Theme:Display(side, "wordmark", C.dim)
    word:SetPoint("LEFT", frame, "TOPLEFT", 16, -TITLE / 2)
    word:SetText("BOROUI")
    local search = buildSearch(side)
    search:SetPoint("TOP", frame, "TOP", -40, -(TITLE - 24) / 2)
    local close = UI.Glyph(over, "×", function() frame:Hide() end)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -(TITLE - 24) / 2)
    local edit = UI.EditModeButton(over, 96, function() frame:Hide() end)
    edit:SetPoint("RIGHT", close, "LEFT", -8, 0)
    local reload = UI.Button(over, "Neu laden", 88, ReloadUI)
    reload:SetPoint("RIGHT", edit, "LEFT", -6, 0)

    -- Status bar: the profile and the short help on the left, the build on the right.
    local foot = Theme:Text(side, nil, C.dimmer, "hint")
    foot:SetPoint("LEFT", frame, "BOTTOMLEFT", 16, STATUS / 2 + 1)
    foot:SetText(L("/boro help · /rl"))
    local buildText = Theme:Text(side, nil, C.dimmer, "hint")
    buildText:SetPoint("RIGHT", frame, "BOTTOMRIGHT", -GAP - 6, STATUS / 2 + 1)
    buildText:SetText(L("Build %s"):format(ns.build or "?"))

    -- Surface head: the group as the title, its pages as a row of switches on a well, and the
    -- open page's hint under them.
    title = Theme:Display(over, "section", C.text)
    title:SetPoint("TOPLEFT", surface, "TOPLEFT", PAD, -13)
    local well = CreateFrame("Frame", nil, surface)
    well:SetPoint("TOPLEFT", surface, "TOPLEFT", PAD - 3, -39)
    well:SetSize(100, NAV_H + 4)
    well:SetFrameLevel(frame:GetFrameLevel() + 3)
    Theme:Plate(well, { radius = R.nest, fill = C.well, ring = C.hair, keepRing = true })
    hint = Theme:Text(over, nil, C.dim, "hint")
    hint:SetPoint("TOPLEFT", surface, "TOPLEFT", PAD, -77)
    hint:SetPoint("RIGHT", surface, "RIGHT", -PAD, 0)
    hint:SetJustifyH("LEFT")
    for _, g in ipairs(GROUPS) do
        for _, p in ipairs(g.pages) do
            local b = navButton(well, p[2], p[1])
            b:Hide()
            navs[p[1]] = b
        end
    end

    -- Rail: one symbol per group; a click opens the page last seen in that group.
    local rails, lastIn = {}, {}
    for i, g in ipairs(GROUPS) do
        local b = railButton(side, g, function() showPage(lastIn[g.name] or g.pages[1][1]) end)
        b:SetPoint("TOPLEFT", frame, "TOPLEFT", (RAIL - 42) / 2, -TITLE - 4 - (i - 1) * 48)
        rails[g.name] = b
    end
    Settings.rails = rails  -- tests
    local shownGroup
    showGroup = function(name, key)
        lastIn[name] = key
        if shownGroup == name then return end
        shownGroup = name
        local avail = W - RAIL - GAP - PAD * 2 + 6
        for _, g in ipairs(GROUPS) do
            rails[g.name]:SetActive(g.name == name)
            local total = 0
            for _, p in ipairs(g.pages) do total = total + navs[p[1]].natural end
            -- A row wider than the surface: every switch gives up the same share.
            local squeeze = total + 4 > avail and (total + 4 - avail) / #g.pages or 0
            local x = 2
            for _, p in ipairs(g.pages) do
                local b = navs[p[1]]
                b:SetShown(g.name == name)
                if g.name == name then
                    b:SetWidth(b.natural - squeeze)
                    b:ClearAllPoints()
                    b:SetPoint("LEFT", well, "LEFT", x, 0)
                    x = x + b.natural - squeeze
                end
            end
            if g.name == name then well:SetWidth(x + 2) end
        end
    end

    -- Scrolling body: mouse wheel, and a thin thumb in smoke on the right.
    scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", surface, "TOPLEFT", PAD, -HEAD - 12)
    scroll:SetPoint("BOTTOMRIGHT", surface, "BOTTOMRIGHT", -PAD - 6, 10)
    scroll:SetFrameLevel(frame:GetFrameLevel() + 3)
    body = CreateFrame("Frame", nil, scroll)
    body:SetSize(CONTENT_W, 1)
    body:SetClampedToScreen(false)
    scroll:SetScrollChild(body)
    scroll:EnableMouseWheel(true)
    local thumb = over:CreateTexture(nil, "ARTWORK")
    thumb:SetTexture(Theme.bar)
    thumb:SetWidth(3)
    local t = C.thumb
    thumb:SetVertexColor(t[1], t[2], t[3], 1)
    local function placeThumb()
        local range = scroll:GetVerticalScrollRange() or 0
        local view = scroll:GetHeight() or 1
        thumb:SetShown(range > 1)
        if range <= 1 then return end
        local hgt = math.max(30, view * view / (view + range))
        -- A page that got shorter (a card folded) leaves the scroll past its end: back into the
        -- range, so the thumb stays inside the window (tested 01.12.2026: it ran past the bottom).
        local cur = scroll:GetVerticalScroll() or 0
        if cur > range then
            cur = range
            scroll:SetVerticalScroll(cur)
        end
        local pos = cur / range * (view - hgt)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 10, -pos)
        thumb:SetHeight(hgt)
    end
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange() or 0
        self:SetVerticalScroll(math.max(0, math.min(range, (self:GetVerticalScroll() or 0) - delta * 40)))
        placeThumb()
    end)
    scroll:SetScript("OnScrollRangeChanged", placeThumb)
    thumb:Hide()
end

function Settings:Open(key)
    if not frame then build() end
    frame:Show()
    showPage(key or current or "general")
end

function Settings:Toggle(key)
    if frame and frame:IsShown() and (key == nil or key == current) then
        frame:Hide()
        return
    end
    self:Open(key)
end

function Settings:IsShown() return frame and frame:IsShown() end

-- A page changed its height (fold-out sections): the scroll body follows, the scroll position
-- stays where it is.
function Settings:Relayout(f)
    if not (body and f and built[current] == f) then return end
    local h = (f:GetHeight() or 0) - (f.embedded and not f.keepHead and 46 or 0)
    body:SetHeight(math.max(1, h))
end

-- /bm settings debug: scroll state of the open page, for diagnosis in the game.
function Settings:Report()
    local P = ns.Debug.Print
    if not frame then P("Einstellungen: nicht gebaut.") return end
    local f = current and built[current]
    P(L("Seite %s: Bereich %.0f, gescrollt %.0f, Ansicht %.0f, Inhalt %.0f"):format(tostring(current),
        scroll:GetVerticalScrollRange() or -1, scroll:GetVerticalScroll() or -1, scroll:GetHeight() or -1,
        body:GetHeight() or -1))
    P(L("  Fenster oben %.0f, Inhalt oben %.0f, Seite oben %s, geklemmt: Fenster %s, Seite %s, Skala %.3f"):format(
        frame:GetTop() or -1, body:GetTop() or -1, f and f:GetTop() and ("%.0f"):format(f:GetTop()) or "-",
        tostring((frame:IsClampedToScreen())), tostring((f and f:IsClampedToScreen())), UIParent:GetScale()))
end
