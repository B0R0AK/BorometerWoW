local _, ns = ...

-- The page "Aktionsleisten" (key "actionbars"; redesign 02.12.2026 like "Unitframes", wishes: "dass
-- jeder Button klar ist, was er macht" and "warum muss ich in mehreren Bereichen klicken"): BoroUI's
-- layout of Blizzard's action buttons (Modules/ActionBars). A head with the main switch and two
-- tiles (move, Blizzard's Edit Mode for which bars exist), then areas: "Allgemein" (the text on all
-- buttons), "Leisten" (bars 1-8: pick a bar, everything of it below), "Haltungsleiste" and
-- "Mikromenü". Only the chosen area shows; the choice lasts for the session.
local P = {}
ns.ActionBarsPage = P

P.AREAS = { { "general", "Allgemein" }, { "bars", "Leisten" }, { "stance", "Haltungsleiste" }, { "micro", "Mikromenü" } }
P.area = "general"
P.bar = 1   -- the bar shown in "Leisten"

-- The bars 1-8 as tiles: name and Blizzard's place.
local BARS = { { 1, "Leiste 1", "Hauptleiste mit Seitenwechsel" }, { 2, "Leiste 2", "Blizzard: unten links" },
    { 3, "Leiste 3", "Blizzard: unten rechts" }, { 4, "Leiste 4", "Blizzard: rechts" },
    { 5, "Leiste 5", "Blizzard: links daneben" }, { 6, "Leiste 6", "Zusatzleiste" }, { 7, "Leiste 7", "Zusatzleiste" },
    { 8, "Leiste 8", "Zusatzleiste" } }
P.BARS = BARS

-- Mover ids to areas (right click "Alle Einstellungen" in the move mode); a bar is chosen too.
function P.AreaOf(id)
    if type(id) ~= "string" then return nil end
    if id == "Holder_micromenu" then return "micro" end
    local i = tonumber(id:match("^ActionBar(%d+)$") or "")
    if not i then return nil end
    if i == 9 then return "stance" end
    if i >= 1 and i <= 8 then
        P.bar = i
        return "bars"
    end
end

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local function px(v) return ("%d\194\160px"):format(v) end
local function pt(v) return ("%s pt"):format(v) end
local function n(v) return ("%d"):format(v) end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end

-- Everything of one bar (index: a number or a function giving it).
local function barRows(s, f, index, most)
    local UI = ns.UI
    local AB = ns.ActionBarsModule
    local function i() return type(index) == "function" and index() or index end
    local function g(k) return function() return AB.BarConfig(i())[k] end end
    local function st(k) return function(v) AB.BarConfig(i())[k] = v end end
    local function relayout() AB:Layout(i()) s.refresh() end
    s.check("Diese Leiste anordnen (aus: Blizzards Platz nach /reload)", g("enabled"), st("enabled"), relayout)
    s.sub("Raster")
    s.row("Knöpfe", UI.Stepper(f, g("count"), st("count"), 1, most, 1, n, relayout))
    s.row("Je Reihe", UI.Stepper(f, g("columns"), st("columns"), 1, most, 1, n, relayout))
    s.row("Größe", UI.Stepper(f, g("size"), st("size"), 20, 64, 1, px, relayout))
    s.row("Abstand", UI.Stepper(f, g("spacing"), st("spacing"), 0, 16, 1, px, relayout))
    s.sub("Sichtbarkeit")
    s.row("Deckkraft", UI.Stepper(f, g("alpha"), st("alpha"), 0.1, 1, 0.05, pct, relayout))
    s.check("Erst bei Maus darüber zeigen", g("fade"), st("fade"), relayout)
end

function P.Build()
    local UI = ns.UI
    local Head = ns.PageHead
    local s, f = Head.Sheet({
        page = "actionbars", areas = P.AREAS,
        get = function() return P.area end, set = function(k) P.area = k end,
        switch = { label = "Aktionsleisten von BoroUI anordnen",
            get = cfgGet("actionbars", "takeover"), set = cfgSet("actionbars", "takeover"),
            hint = "Blizzards Knöpfe, Tasten und Seitenwechsel bleiben; BoroUI ordnet sie an. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            { "move", "Leisten verschieben", "Leisten, Haltungsleiste und Mikromenü an ihren Platz ziehen",
                function() if ns.Hub then ns.Hub:ToggleMovers() end end },
            -- Blizzard decides which bars exist (Edit Mode); a secure tile runs its own command.
            { "editmode", "Edit Mode öffnen", "Leisten 2–8 ein- und ausschalten; welche Leisten es gibt, bestimmt Blizzard",
                function() Head.CloseSettings() end, macro = _G.SLASH_EDITMODE1 or "/editmode" },
        },
    })

    -- Allgemein: the text on every button.
    s.area("general", "Allgemein")
    s.section("Schrift auf den Knöpfen", "Für alle Leisten")
    local function text() if ns.Skin.ApplyActionText then ns.Skin.ApplyActionText() end s.refresh() end
    s.sub("Tastenbelegung")
    s.check("Tastenbelegung zeigen", cfgGet("actionbars", "showHotkey"), cfgSet("actionbars", "showHotkey"), text)
    s.row("Größe", UI.Stepper(f, cfgGet("actionbars", "hotkeySize"), cfgSet("actionbars", "hotkeySize"), 8, 20, 0.5, pt, text))
    s.sub("Anzahl")
    s.row("Größe", UI.Stepper(f, cfgGet("actionbars", "countSize"), cfgSet("actionbars", "countSize"), 9, 22, 0.5, pt, text))
    s.sub("Makronamen")
    s.check("Makronamen zeigen", cfgGet("actionbars", "showMacroName"), cfgSet("actionbars", "showMacroName"), text)
    s.section("Gut zu wissen")
    s.note("Leiste 1 ist die Hauptleiste mit Seitenwechsel (Gestalten, Fahrzeuge). Leisten 2–8 erscheinen nur, "
        .. "wenn sie in Blizzards Edit Mode eingeschaltet sind. Anordnen geht außerhalb des Kampfes.")

    -- Leisten: pick one, all of it in the same card.
    s.area("bars", "Leisten")
    s.section("Leiste", "Leiste wählen; alles darunter gilt für sie")
    s.custom(UI.ChoiceTiles(f, s.inner, 4, BARS, function() return P.bar end, function(v) P.bar = v end,
        function() s.refresh() end), 120)
    barRows(s, f, function() return P.bar end, 12)

    -- Haltungsleiste (bar 9): Blizzard shows as many buttons as the class has forms.
    s.area("stance", "Haltungsleiste")
    s.section("Haltungsleiste", "Gestalten, Haltungen und Auren; Blizzard zeigt so viele Knöpfe, wie die Klasse hat")
    barRows(s, f, 9, 10)

    -- Mikromenü (Skins/MicroMenu.lua).
    s.area("micro", "Mikromenü")
    s.section("Mikromenü", "Ort und Größe: „Leisten verschieben“ oder die Seite „Blizzard-Rahmen“")
    local function micro() if ns.Skin.ApplyMicroMenu then ns.Skin.ApplyMicroMenu() end s.refresh() end
    s.row("Stil", UI.Choice(f, { { "buttons", "Kacheln" }, { "bar", "Leiste" }, { "icons", "Nur Symbole" } },
        cfgGet("micromenu", "style"), cfgSet("micromenu", "style"), micro))
    s.check("Erst bei Maus darüber zeigen", cfgGet("micromenu", "fade"), cfgSet("micromenu", "fade"), micro)

    return Head.Finish(s, f, P.area)
end
