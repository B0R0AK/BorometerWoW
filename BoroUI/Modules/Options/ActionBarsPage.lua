local _, ns = ...

-- The page "Aktionsleisten" (key "actionbars"; redesign 02.12.2026 like "Unitframes", wishes: "dass
-- jeder Button klar ist, was er macht" and "warum muss ich in mehreren Bereichen klicken"). A head
-- with the main switch (BoroUI arranges Blizzard's buttons, Modules/ActionBars) and two tiles
-- (move, Blizzard's Edit Mode for which bars exist), then areas:
--   "Knöpfe"         the look of every button (Skins/ActionButton.lua), with a live sample
--   "Texte"          key binding, count, macro name, cooldown numbers (Skins/ActionText.lua)
--   "Leisten"        bars 1-8: pick a bar; its grid and its visibility below
--   "Sonderleisten"  stance bar, pet and possess bar, extra action button and zone ability
--   "Mikromenü"      Skins/MicroMenu.lua
-- Only the chosen area shows; the choice lasts for the session. Look and texts work without the
-- main switch too (they belong to the skin "Aktionsleisten").
local P = {}
ns.ActionBarsPage = P

P.AREAS = { { "buttons", "Knöpfe" }, { "texts", "Texte" }, { "bars", "Leisten" }, { "special", "Sonderleisten" },
    { "micro", "Mikromenü" } }
P.area = "buttons"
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
    if i == 9 then return "special" end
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
    local function visible()
        if ns.ActionBarVisibility then ns.ActionBarVisibility.Apply(i()) end
        s.refresh()
    end
    s.check("Diese Leiste anordnen (aus: Blizzards Platz nach /reload)", g("enabled"), st("enabled"), relayout)
    s.sub("Raster")
    s.row("Knöpfe", UI.Stepper(f, g("count"), st("count"), 1, most, 1, n, relayout))
    s.row("Je Reihe", UI.Stepper(f, g("columns"), st("columns"), 1, most, 1, n, relayout))
    s.row("Größe", UI.Stepper(f, g("size"), st("size"), 20, 64, 1, px, relayout))
    s.row("Abstand", UI.Stepper(f, g("spacing"), st("spacing"), 0, 16, 1, px, relayout))
    s.sub("Sichtbarkeit")
    s.row("Deckkraft im Kampf", UI.Stepper(f, g("alpha"), st("alpha"), 0.1, 1, 0.05, pct, visible))
    -- Out of combat: its own value once set, until then the same as in combat.
    s.row("Deckkraft außerhalb des Kampfes", UI.Stepper(f, function()
        local o = AB.BarConfig(i())
        return o.alphaOOC or o.alpha
    end, st("alphaOOC"), 0, 1, 0.05, pct, visible))
    s.check("Erst bei Maus darüber zeigen", g("fade"), st("fade"), visible)
    s.check("Platte hinter der Leiste", g("plate"), st("plate"), visible)
end

-- Size, place, face, outline and switch of one text (key: hotkey | count | name | cd).
local function textRows(s, f, key, apply)
    local UI, K = ns.UI, ns.DesignKit
    local function get(field)
        local v = ns.Config:Get("actionbars")[key .. (field == "font" and "Font" or "Edge")]
        return v ~= "all" and v or nil
    end
    local function set(field, v) ns.Config:Get("actionbars")[key .. (field == "font" and "Font" or "Edge")] = v or "all" end
    s.row("Größe", UI.Stepper(f, cfgGet("actionbars", key .. "Size"), cfgSet("actionbars", key .. "Size"), 7, 26, 0.5, pt, apply))
    s.row("Ort", UI.Choice(f, ns.ActionTextSkin.PLACES, cfgGet("actionbars", key .. "Pos"), cfgSet("actionbars", key .. "Pos"), apply))
    s.row("Schrift", K.FontPicker(f, 220, get, set, apply))
    s.row("Kontur", K.OutlinePicker(f, 220, get, set, apply))
end

function P.Build()
    local UI = ns.UI
    local Head = ns.PageHead
    local AS = ns.ActionButtonSkin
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
    local previews = {}
    local function preview()
        local pv = ns.ActionBarsPreview.Build(f, s.inner)
        previews[#previews + 1] = pv
        return s.custom(pv, (pv:GetHeight() or 74) + 8)
    end
    -- Blizzard's buttons follow out of combat; the samples at once.
    local function look()
        if ns.ActionBarSkin then ns.ActionBarSkin.Apply() end
        s.refresh()
    end
    local function text()
        if ns.Skin.ApplyActionText then ns.Skin.ApplyActionText() end
        s.refresh()
    end

    -- Knöpfe: the look of every button.
    s.area("buttons", "Knöpfe")
    s.section("Aussehen der Knöpfe", "Für alle Leisten, auch Haltungs-, Begleiter- und Besitzleiste")
    preview()
    s.row("Kante", UI.Choice(f, AS.FRAMES, cfgGet("actionbars", "frame"), cfgSet("actionbars", "frame"), look))
    s.row("Leere Plätze", UI.Choice(f, AS.EMPTY, cfgGet("actionbars", "empty"), cfgSet("actionbars", "empty"), look))
    s.check("Symbole eckig zuschneiden", cfgGet("actionbars", "crop"), cfgSet("actionbars", "crop"), look)
    s.check("Schimmer unter dem Zeiger", cfgGet("actionbars", "hover"), cfgSet("actionbars", "hover"), look)
    s.section("Gut zu wissen")
    s.note("Gedrückt zeigt einen goldenen Schein, aktiv (Haltung an, automatischer Angriff) einen goldenen Rand. "
        .. "Die Tönung bei fehlendem Mana, die rote Taste außer Reichweite, Abklingzeit, Ladungen und das Glühen bei "
        .. "Procs bleiben Blizzards. Ausgeblendete leere Plätze erscheinen, solange ein Zauber am Zeiger hängt. "
        .. "Ob leere Knöpfe überhaupt da sind, stellt Blizzards Edit Mode ein („Immer Knöpfe zeigen“).")

    -- Texte: what stands on a button.
    s.area("texts", "Texte")
    s.section("Tastenbelegung", "Oben rechts auf dem Knopf; rot außer Reichweite")
    preview()
    s.check("Tastenbelegung zeigen", cfgGet("actionbars", "showHotkey"), cfgSet("actionbars", "showHotkey"), text)
    s.check("Kurz schreiben (C1 statt c-1)", cfgGet("actionbars", "shortKeys"), cfgSet("actionbars", "shortKeys"), text)
    textRows(s, f, "hotkey", text)
    s.note("Kurz: C, S, A für Strg, Umschalt, Alt; M4 für Maustaste 4, MU und MD für das Mausrad, N7 für den Ziffernblock.")
    s.section("Anzahl und Ladungen", "Gegenstände im Stapel, Ladungen eines Zaubers")
    s.check("Anzahl zeigen", cfgGet("actionbars", "showCount"), cfgSet("actionbars", "showCount"), text)
    textRows(s, f, "count", text)
    s.section("Makronamen", "Der Name eines Makros auf seinem Knopf")
    s.check("Makronamen zeigen", cfgGet("actionbars", "showMacroName"), cfgSet("actionbars", "showMacroName"), text)
    textRows(s, f, "name", text)
    s.section("Abklingzeit-Zahlen", "Die Restzeit auf dem Symbol")
    s.check("Abklingzeit-Zahlen zeigen", cfgGet("actionbars", "showCooldown"), cfgSet("actionbars", "showCooldown"), text)
    textRows(s, f, "cd", text)
    s.note("Ob es die Zahlen gibt, stellt Blizzard ein (Optionen, Aktionsleisten, „Abklingzeit anzeigen“); "
        .. "hier nur Schrift, Ort und ein Schalter zum Ausblenden.")

    -- Leisten: pick one, all of it in the same card.
    s.area("bars", "Leisten")
    s.section("Leiste", "Leiste wählen; alles darunter gilt für sie")
    s.custom(UI.ChoiceTiles(f, s.inner, 4, BARS, function() return P.bar end, function(v) P.bar = v end,
        function() s.refresh() end), 120)
    barRows(s, f, function() return P.bar end, 12)
    s.section("Gut zu wissen")
    s.note("Leiste 1 ist die Hauptleiste mit Seitenwechsel (Gestalten, Fahrzeuge). Leisten 2–8 erscheinen nur, "
        .. "wenn sie in Blizzards Edit Mode eingeschaltet sind. Anordnen geht außerhalb des Kampfes. Für Leisten, "
        .. "die BoroUI nicht anordnet, gelten Größe, Abstand und Sichtbarkeit aus dem Edit Mode.")

    -- Sonderleisten: stance bar (bar 9), pet and possess bar, extra button, zone ability.
    s.area("special", "Sonderleisten")
    s.section("Haltungsleiste", "Gestalten, Haltungen und Auren; Blizzard zeigt so viele Knöpfe, wie die Klasse hat")
    barRows(s, f, 9, 10)
    s.section("Begleiter- und Besitzleiste", "Im selben Bild wie die Knöpfe der Leisten")
    s.note("Ort, Größe und Abstand dieser beiden Leisten stellt Blizzards Edit Mode ein.")
    s.section("Extra-Aktionsknopf und Zonenfähigkeit", "Der große Knopf mancher Kämpfe und Gebiete (nur Retail)")
    s.check("Rahmenkunst um den Knopf zeigen", cfgGet("actionbars", "extraArt"), cfgSet("actionbars", "extraArt"), look)

    -- Mikromenü (Skins/MicroMenu.lua).
    s.area("micro", "Mikromenü")
    s.section("Mikromenü", "Ort und Größe: „Leisten verschieben“ oder die Seite „Blizzard-Rahmen“")
    local function micro() if ns.Skin.ApplyMicroMenu then ns.Skin.ApplyMicroMenu() end s.refresh() end
    s.row("Stil", UI.Choice(f, { { "buttons", "Kacheln" }, { "bar", "Leiste" }, { "icons", "Nur Symbole" } },
        cfgGet("micromenu", "style"), cfgSet("micromenu", "style"), micro))
    s.check("Erst bei Maus darüber zeigen", cfgGet("micromenu", "fade"), cfgSet("micromenu", "fade"), micro)

    return Head.Finish(s, f, P.area)
end
