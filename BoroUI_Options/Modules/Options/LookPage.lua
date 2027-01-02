local ns = BoroUI_NS
local L = ns.L

-- Settings page "Aussehen für alles": theme, fonts, accent, surfaces, and the look of Blizzard's
-- windows with BoroUI's skin. BoroUI's own look is applied at login, so changes show after /reload;
-- the sample in the head shows them now.
local P = {}
ns.LookPage = P

local function from(section, key) return function() return ns.Config:Get(section)[key] end end
local function to(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local function cfgGet(key) return from("look", key) end
local function cfgSet(key) return to("look", key) end
local pct = ns.Theme.Pct

local PREVIEW_W, PREVIEW_H = 372, 140

-- Something differs from what is in use since login.
function P.Pending()
    local o, used = ns.Config:Get("look"), ns.Look.inUse or P.start
    if not used then return false end
    for k, v in pairs(o) do if used[k] ~= v then return true end end
    for k, v in pairs(used) do if o[k] ~= v then return true end end
    return false
end

-- The test profile "Ruhig": a HUD almost without plates, on top of a copy of the current profile.
-- Its button stands on the page "Profile".
P.TEST_NAME = "Ruhig"
function P.TestData()
    local bars = {}
    for i = 1, 8 do bars[i] = { spacing = 2 } end
    return {
        chatskin = { surface = "none" },
        questtracker = { background = "none" },
        tracker = { glass = false },
        minimap = ns.MinimapLook and ns.MinimapLook.PresetData("bare") or nil,
        meter = { numberFont = "body", sheen = false },
        actionbars = { frame = "hair", bars = bars },
        xpbar = { height = 8, textPos = "above" },
        ownframes = { style = "flat", barTexture = "flat" },
    }
end

-- The sample, and beside it whether something waits for a reload.
local function sample(head, page)
    local Theme = ns.Theme
    local C = Theme.color
    local box = CreateFrame("Frame", nil, head)
    local pv = ns.LookPreview.Build(box, PREVIEW_W, PREVIEW_H)
    pv:SetPoint("TOPLEFT", 0, 0)
    ns.LookPreview.Link(box, pv, page)
    local function text(ink, y)
        local fs = Theme:Text(box, nil, ink, "hint")
        fs:SetPoint("TOPLEFT", pv, "TOPRIGHT", 20, y)
        fs:SetPoint("RIGHT", 0, 0)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        return fs
    end
    text(C.dimmer, -4):SetText(L("So sieht BoroUI mit diesen Werten aus. Die ganze Oberfläche folgt nach /reload."))
    local state = text(C.inkSoft, -58)
    P.reload = ns.UI.Button(box, "Neu laden", 120, ReloadUI)
    P.reload:SetPoint("BOTTOMLEFT", pv, "BOTTOMRIGHT", 20, 0)
    function box:Refresh()
        pv:Refresh(ns.Config:Get("look"))
        local waiting = P.Pending()
        P.reload:SetHot(waiting)  -- hot only while a change waits
        state:SetText(L(waiting and "Änderungen warten auf /reload." or "Alles wirkt schon."))
    end
    function box:Fit(w)
        self:SetSize(w, PREVIEW_H)
        return PREVIEW_H
    end
    P.preview, P.state = pv, state  -- tests
    return box
end

local function theme(s, f, changed)
    local UI, Look, K = ns.UI, ns.Look, ns.DesignKit
    s.section("Thema", "Karten, Fenster und Knöpfe von BoroUI")
    local surfaces = {}
    for _, e in ipairs(Look.SURFACES) do surfaces[#surfaces + 1] = { e[1], e[2] } end
    s.row("Farbthema", UI.Choice(f, surfaces, cfgGet("surface"), cfgSet("surface"), changed))
    s.note("Die Grundfarbe aller Flächen. Schrift und Akzentfarbe bleiben.")
    s.row("Stil der Fenster", UI.Choice(f, { { "plain", "Wie bisher" }, { "poster", "Plakat" } }, cfgGet("windows"),
        cfgSet("windows"), changed))
    s.note("„Plakat“: großer Titel in Großbuchstaben über einer schräg geschnittenen Linie, Reiter und Knöpfe als Wörter "
        .. "ohne Kasten, kein Rahmen. Wichtige Zahlen stehen groß und golden im Kopf. Gilt für BoroUIs Fenster und Blizzards Fenster mit BoroUI-Skin.")
    s.more(true)
    -- With a backup, and also what no row shows.
    P.reset = s.action("Auf Vorgabe zurücksetzen", 200, "Schriften, Kontur, Akzentfarbe und Flächen gehen auf BoroUIs Vorgabe zurück.", function()
        if P.reset.confirm.Click() then return end
        P.reset.confirm.Arm(L("Wirklich alles auf die Vorgabe?"), function()
            ns.Config:Backup("vor: Aussehen zurücksetzen")
            local o = ns.Config:Get("look")
            for k, v in pairs(ns.Config:Defaults("look")) do o[k] = v end
            changed()
        end)
    end)
    P.reset.confirm = K.Confirm(P.reset, "Auf Vorgabe zurücksetzen", 6)
    s.more(false)
end

local function fonts(s, f, changed)
    local UI, Look = ns.UI, ns.Look
    s.section("Schriften", "Eigene Schriften anderer Addons erscheinen hier, wenn LibSharedMedia geladen ist")
    s.row("Überschriften und Zahlen", UI.SwatchPick(f, "font", function() return Look:FontChoices() end,
        cfgGet("display"), cfgSet("display"), changed, function(k) return Look.FaceFile(k, "display") end))
    s.note("Eigene Schriften anderer Addons erscheinen hier, wenn LibSharedMedia geladen ist")
    s.row("Text", UI.SwatchPick(f, "font", function() return Look:FontChoices() end, cfgGet("body"), cfgSet("body"),
        changed, function(k) return Look.FaceFile(k, "body") end))
    s.row("Schriftgröße", UI.Stepper(f, cfgGet("scale"), cfgSet("scale"), 0.8, 1.4, 0.05, pct, changed))
    s.row("Kontur", UI.Dropdown(f, 240, function()
        local out = { { "role", "Wie im Design" } }
        for _, c in ipairs(Look:OutlineChoices()) do out[#out + 1] = c end
        return out
    end, cfgGet("outline"), cfgSet("outline"), changed))
    s.note("„Wie im Design“: Zahlen mit Kontur, Überschriften und Text mit schmalem Schatten. Über heller Welt hilft "
        .. "eine Kontur oder ein dicker Schatten.")
    s.note("Für alle BoroUI-Texte; Slug ist Blizzards schärferer Schriftrenderer")
    s.more(true)
    s.check("Kontur auch für Blizzards Schriften", cfgGet("outlineBlizzard"), cfgSet("outlineBlizzard"), changed)
    s.note("Auch Blizzards Schriften (Fenster, Tooltips, Chat)")
    s.check("Schadenszahlen in der Schrift für Zahlen", cfgGet("damageFont"), cfgSet("damageFont"), changed)
    s.note("Schadenszahlen über Gegnern in der Schrift für Zahlen")
    s.note("Wirkt erst nach dem Ausloggen zur Charakterauswahl und neuem Einloggen; Neuladen reicht nicht. "
        .. "Farbe und Bewegung der Zahlen bestimmt das Spiel.")
    s.more(false)
end

local function colours(s, f, changed)
    local choices = {}
    for _, a in ipairs(ns.Look.ACCENTS) do choices[#choices + 1] = { a[1], a[2] } end
    s.section("Farben", "Gold auf Zahlen, Auswahl und dem heißen Knopf")
    s.row("Akzentfarbe", ns.UI.Choice(f, choices, cfgGet("accent"), cfgSet("accent"), changed))
    s.note("Gold auf Zahlen, Auswahl und dem heißen Knopf")
    s.note("„Klasse“ nimmt die Farbe deiner Klasse, auf jedem Charakter seine.")
end

local function surfaces(s, f, changed)
    local UI = ns.UI
    s.section("Flächen und Ecken", "Flächen und Ränder von Karten, Fenstern und Knöpfen")
    s.row("Ecken", UI.Choice(f, { { "round", "Rund" }, { "soft", "Leicht rund" }, { "square", "Eckig" } },
        cfgGet("corners"), cfgSet("corners"), changed))
    s.check("Rand um Flächen", cfgGet("rings"), cfgSet("rings"), changed)
    s.more(true)
    s.row("Deckkraft", UI.Stepper(f, cfgGet("alpha"), cfgSet("alpha"), 0.4, 1, 0.05, pct, changed))
    s.more(false)
end

-- The look of Blizzard's windows with BoroUI's skin (the switch per window: page "Blizzards Fenster").
local function windows(s, f)
    local UI, Skin = ns.UI, ns.Skin
    local ON = "Fenster mit BoroUI-Skin"
    local function apply() Skin.ApplyAllLooks() s.refresh() end
    local function on() return ns.Config:IsModuleEnabled("Skins") end
    s.section("Blizzards Fenster", "Fläche, Rand und Titel jedes Fensters mit BoroUI-Skin")
    s.needs(on, ON)
    s.row("Deckkraft der Fenster", UI.Stepper(f, from("skinLook", "alpha"), to("skinLook", "alpha"), 0.3, 1, 0.05, pct, apply))
    s.note("Alle Blizzard-Fenster")
    s.row("Rand der Fenster", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } },
        from("skinLook", "border"), to("skinLook", "border"), apply))
    s.note("Alle Blizzard-Fenster")
    s.check("Questtexte dunkel mit heller Schrift", from("skinLook", "questDark"), to("skinLook", "questDark"),
        function() Skin.ApplyQuestDark() end)
    s.note("Quest- und Gesprächsfenster: dunkel statt Pergament. Questtext, Gespräche mit NPCs, Bücher und Briefe.")
    s.note("Nutzt Blizzards Barrierefreiheits-Einstellung „Questtext-Kontrast“; ausgeschaltet kehrt dein alter Wert zurück. "
        .. "Fenster, die schon offen waren, zeigen den Hintergrund nach /reload richtig.")
    s.more(true)
    s.check("Questtexte in BoroUI-Schrift", from("skinLook", "questFont"), to("skinLook", "questFont"),
        function() Skin.ApplyQuestFonts() end)
    s.note("BoroUI-Schrift in Questtexten (Ausschalten wirkt nach /reload)")
    s.check("Qualität als Strich unter dem Symbol", from("skinLook", "qualityStroke"), to("skinLook", "qualityStroke"))
    s.note("Gegenstände: ein Strich in der Farbe der Qualität statt eines farbigen Randes. Gilt in Taschen, Bank, Händler, Post und Beute.")
    s.reload()
    -- Only old profiles hold values per window; such a window does not follow this page until they are cleared.
    local function per() return ns.Config:Get("skinLook").per end
    if next(per()) then
        P.clearOwn = s.action("Eigene Werte löschen", 170, "Fenster mit eigener Deckkraft, eigenem Rand oder Titel folgen wieder dieser Karte",
            function()
                wipe(per())
                apply()
            end)
        s.enable(P.clearOwn, function() return on() and next(per()) ~= nil end)
    end
    s.more(false)
    s.needs(nil)
    s.action("Fenster einzeln schalten …", 200, "Welche Fenster den BoroUI-Skin tragen: Seite „Blizzards Fenster“",
        function() ns.Settings:Open("windows", "blizzard") end)
end

function P.Build()
    if not ns.Look.inUse then P.start = ns.Copy(ns.Config:Get("look")) end
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    local function changed()
        s.refresh()
        ns.Settings.RefreshNav()  -- "Neu laden" in the title bar
    end
    theme(s, f, changed)
    fonts(s, f, changed)
    colours(s, f, changed)
    surfaces(s, f, changed)
    windows(s, f)
    local head = ns.FlatHead.Attach(s, f, { title = "Aussehen für alles", preview = sample })
    s.watch(head.preview)
    s.search("Vorschau", head.preview, "So sieht BoroUI mit diesen Werten aus. Die ganze Oberfläche folgt nach /reload.")
    return s.finish()
end
