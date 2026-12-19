local _, ns = ...
local L = ns.L

-- Settings page "Aussehen": fonts, outline, accent, surfaces. Applied at login, so changes
-- show after /reload; a sample shows them now. Second area: language and scale (GeneralPage.lua).
local P = {}
ns.LookPage = P

P.area = "look"

local function cfgGet(key) return function() return ns.Config:Get("look")[key] end end
local function cfgSet(key) return function(v) ns.Config:Get("look")[key] = v end end
local pct = ns.Theme.Pct

local PREVIEW_W, PREVIEW_H, SIDE_X, HEAD_H = 372, 140, 392, 160

-- Something differs from what is in use since login.
function P.Pending()
    local o, used = ns.Config:Get("look"), ns.Look.inUse or P.start
    if not used then return false end
    for k, v in pairs(o) do if used[k] ~= v then return true end end
    for k, v in pairs(used) do if o[k] ~= v then return true end end
    return false
end

-- The test look "Schiefer": what it changes on top of a copy of the current profile.
P.TEST_NAME = "Schiefer"
function P.TestData()
    local bars = {}
    for i = 1, 8 do bars[i] = { spacing = 2 } end
    return {
        look = { surface = "slate", corners = "square", grain = false, rings = true },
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

function P.Build()
    local UI, Head, Look, K = ns.UI, ns.PageHead, ns.Look, ns.DesignKit
    local Theme = ns.Theme
    local C = Theme.color
    local o = ns.Config:Get("look")
    if not Look.inUse then
        P.start = {}
        for k, v in pairs(o) do P.start[k] = v end
    end
    local s, f = Head.Sheet({ page = "look" })
    local function onChange() s.refresh() end
    s.area("look", "Schrift und Flächen")

    -- Sample and state.
    s.bare()
    local width = ns.Settings.PAGE_W
    local head = CreateFrame("Frame", nil, f)
    head:SetSize(width, HEAD_H)
    local pv = ns.LookPreview.Build(head, PREVIEW_W, PREVIEW_H)
    pv:SetPoint("TOPLEFT", head, "TOPLEFT", 0, 0)
    local sideW = width - SIDE_X
    local cap = Theme:Text(head, nil, C.text, "labelBold")
    cap:SetPoint("TOPLEFT", head, "TOPLEFT", SIDE_X, -4)
    cap:SetText(L("Vorschau"))
    local expl = Theme:Text(head, nil, C.dimmer, "hint")
    expl:SetPoint("TOPLEFT", cap, "BOTTOMLEFT", 0, -4)
    expl:SetWidth(sideW)
    expl:SetJustifyH("LEFT")
    expl:SetWordWrap(true)
    expl:SetText(L("So sieht BoroUI mit diesen Werten aus. Die ganze Oberfläche folgt nach /reload."))
    local state = Theme:Text(head, nil, C.inkSoft, "label")
    state:SetPoint("TOPLEFT", head, "TOPLEFT", SIDE_X, -58)
    state:SetWidth(sideW)
    state:SetJustifyH("LEFT")
    state:SetWordWrap(true)
    local reload = UI.Button(head, "Neu laden", 120, ReloadUI)
    reload:SetPoint("TOPLEFT", head, "TOPLEFT", SIDE_X, -98)
    local reset
    reset = UI.Button(head, "Auf Vorgabe zurücksetzen", 200, function()
        if reset.confirm.Click() then return end
        reset.confirm.Arm(L("Wirklich alles auf die Vorgabe?"), function()
            for k, v in pairs(ns.Config:Defaults("look")) do o[k] = v end
            onChange()
        end, L("Schriften, Kontur, Akzentfarbe und Flächen gehen auf BoroUIs Vorgabe zurück."))
    end)
    reset:SetPoint("TOPLEFT", head, "TOPLEFT", SIDE_X, -128)
    reset.confirm = K.Confirm(reset, "Auf Vorgabe zurücksetzen", 6, state)
    function head:Refresh()
        pv:Refresh(o)
        if reset.armed then return end
        local waiting = P.Pending()
        -- Hot only while a change waits.
        reload:SetHot(waiting)
        state:SetText(L(waiting and "Änderungen warten auf /reload." or "Alles wirkt schon."))
    end
    s.custom(head, HEAD_H + 6)
    s.search("Vorschau", head, "So sieht BoroUI mit diesen Werten aus. Die ganze Oberfläche folgt nach /reload.")
    s.search("Auf Vorgabe zurücksetzen", reset)
    P.preview, P.reload, P.reset, P.state = pv, reload, reset, state  -- tests

    s.section("Schrift", "Eigene Schriften anderer Addons erscheinen hier, wenn LibSharedMedia geladen ist")
    local function fontOf(key) return Look.FaceFile(key, "body") end
    s.row("Überschriften und Zahlen", UI.Dropdown(f, 240, function() return Look:FontChoices() end,
        cfgGet("display"), cfgSet("display"), onChange, function(k) return Look.FaceFile(k, "display") end))
    s.row("Text", UI.Dropdown(f, 240, function() return Look:FontChoices() end, cfgGet("body"), cfgSet("body"),
        onChange, fontOf))
    s.check("Schadenszahlen über Gegnern in der Schrift für Zahlen", cfgGet("damageFont"), cfgSet("damageFont"), onChange)
    s.note("Wirkt erst nach dem Ausloggen zur Charakterauswahl und neuem Einloggen; Neuladen reicht nicht. "
        .. "Farbe und Bewegung der Zahlen bestimmt das Spiel.")
    s.row("Schriftgröße", UI.Stepper(f, cfgGet("scale"), cfgSet("scale"), 0.8, 1.4, 0.05, pct, onChange))

    -- Outline list.
    s.section("Kontur der Schrift", "Für alle BoroUI-Texte; Slug ist Blizzards schärferer Schriftrenderer")
    s.row("Kontur", UI.Dropdown(f, 240, function()
        local out = { { "role", "Wie im Design" } }
        for _, c in ipairs(Look:OutlineChoices()) do out[#out + 1] = c end
        return out
    end, cfgGet("outline"), cfgSet("outline"), onChange))
    s.note("„Wie im Design“: Zahlen mit Kontur, Überschriften und Text mit schmalem Schatten. Über heller Welt hilft "
        .. "eine Kontur oder ein dicker Schatten.")
    s.check("Auch Blizzards Schriften (Fenster, Tooltips, Chat)", cfgGet("outlineBlizzard"), cfgSet("outlineBlizzard"),
        onChange)

    s.section("Akzentfarbe", "Gold auf Zahlen, Auswahl und dem heißen Knopf")
    local choices = {}
    for _, a in ipairs(Look.ACCENTS) do choices[#choices + 1] = { a[1], a[2] } end
    s.row("Farbe", UI.Choice(f, choices, cfgGet("accent"), cfgSet("accent"), onChange))
    s.note("„Klasse“ nimmt die Farbe deiner Klasse, auf jedem Charakter seine.")

    s.section("Flächen und Rahmen", "Karten, Fenster und Knöpfe von BoroUI")
    local surfaces = {}
    for _, e in ipairs(Look.SURFACES) do surfaces[#surfaces + 1] = { e[1], e[2] } end
    s.row("Farbthema", UI.Choice(f, surfaces, cfgGet("surface"), cfgSet("surface"), onChange))
    s.note("Die Grundfarbe aller Flächen. Schrift und Akzentfarbe bleiben.")
    s.row("Deckkraft", UI.Stepper(f, cfgGet("alpha"), cfgSet("alpha"), 0.4, 1, 0.05, pct, onChange))
    s.row("Ecken", UI.Choice(f, { { "round", "Rund" }, { "soft", "Leicht rund" }, { "square", "Eckig" } },
        cfgGet("corners"), cfgSet("corners"), onChange))
    s.check("Rahmenlinien um Flächen", cfgGet("rings"), cfgSet("rings"), onChange)
    s.check("Metallkörnung auf Fenstern und Karten", cfgGet("grain"), cfgSet("grain"), onChange)
    s.note("Eine feine, gebürstete Körnung über den großen Flächen. Die Vorschau zeigt sie nicht.")

    s.section("Testlook „Schiefer“", "Graue, flache Flächen und ein HUD fast ohne Platten, als eigenes Profil")
    s.action("Testprofil anlegen und laden", 240, "Kopiert dein Profil nach „Schiefer“ und lädt die Oberfläche neu", function()
        if InCombatLockdown() then return end
        if ns.Config:ProfileWith(P.TEST_NAME, P.TestData()) then ReloadUI() end
    end)
    s.note("Dein jetziges Profil bleibt, wie es ist. Zurück geht es auf der Seite Profile: dort dein altes Profil wählen.")
    return Head.Finish(s, f, "look")
end
