local _, ns = ...

-- Settings page "Aktionsleisten": areas Knöpfe, Texte, Leisten, Sonderleisten, Mikromenü.
local P = {}
ns.ActionBarsPage = P

P.AREAS = { { "buttons", "Knöpfe" }, { "texts", "Texte" }, { "bars", "Leisten" }, { "special", "Sonderleisten" },
    { "micro", "Mikromenü und Taschen" } }
P.area = "buttons"
P.bar = 1   -- the bar shown in "Leisten"

-- Bars 1-8 as tiles.
local BARS = { { 1, "Leiste 1", "Hauptleiste mit Seitenwechsel" }, { 2, "Leiste 2", "Blizzard: unten links" },
    { 3, "Leiste 3", "Blizzard: unten rechts" }, { 4, "Leiste 4", "Blizzard: rechts" },
    { 5, "Leiste 5", "Blizzard: links daneben" }, { 6, "Leiste 6", "Zusatzleiste" }, { 7, "Leiste 7", "Zusatzleiste" },
    { 8, "Leiste 8", "Zusatzleiste" } }
P.BARS = BARS

-- Mover ids to areas; a bar is chosen too.
function P.AreaOf(id)
    if type(id) ~= "string" then return nil end
    if id == "Holder_micromenu" or id == "Holder_bagbar" then return "micro" end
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
local px = ns.Theme.Px
local function pt(v) return ("%s pt"):format(v) end
local function n(v) return ("%d"):format(v) end
local pct = ns.Theme.Pct

-- Labels and limits of a bar, shared with the quick settings (QuickSettings.lua): label, min,
-- max (nil: the bar's number of buttons), step.
P.LIMITS = { count = { "Knöpfe", 1, nil, 1 }, columns = { "Je Reihe", 1, nil, 1 }, size = { "Größe", 20, 64, 1 },
    spacing = { "Abstand", 0, 16, 1 }, alpha = { "Deckkraft im Kampf", 0.1, 1, 0.05 } }
function P.Most(i) return i == 9 and 10 or 12 end
-- A stepper of a bar value by P.LIMITS.
function P.Stepper(parent, key, get, set, most, fmt, onChange)
    local l = P.LIMITS[key]
    return ns.UI.Stepper(parent, get, set, l[2], l[3] or most, l[4], fmt, onChange, nil), l[1]
end

-- Bars are arranged only with "Leisten anordnen" on.
local function arranging() return ns.ModulesPage.FeatureOn("ActionBars") end

-- The rows of one bar (index: a number or a function giving it).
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
    local function on() return arranging() and AB.BarConfig(i()).enabled and true or false end
    local function row(key, fmt, apply)
        local c, label = P.Stepper(f, key, g(key), st(key), most, fmt, apply)
        s.row(label, c)
    end
    s.needs(arranging)
    s.check("Diese Leiste anordnen (aus: Blizzards Platz nach /reload)", g("enabled"), st("enabled"), relayout)
    s.sub("Raster")
    s.needs(on)
    row("count", n, relayout)
    row("columns", n, relayout)
    row("size", px, relayout)
    row("spacing", px, relayout)
    s.sub("Sichtbarkeit")
    s.needs(on)
    row("alpha", pct, visible)
    -- Out of combat: its own value once set, else the same as in combat.
    s.row("Deckkraft außerhalb Kampf", UI.Stepper(f, function()
        local o = AB.BarConfig(i())
        return o.alphaOOC or o.alpha
    end, st("alphaOOC"), 0, 1, 0.05, pct, visible))
    s.check("Erst bei Maus darüber zeigen", g("fade"), st("fade"), visible)
    s.check("Platte hinter der Leiste", g("plate"), st("plate"), visible)
end

-- Rows of one text (key: hotkey | count | name | cd).
local function textRows(s, f, key, apply)
    local UI, K = ns.UI, ns.DesignKit
    -- Size, place and font follow the text's switch.
    local show = { hotkey = "showHotkey", count = "showCount", name = "showMacroName", cd = "showCooldown" }
    s.needs(function() return ns.Config:Get("actionbars")[show[key]] ~= false end)
    local function get(field)
        local v = ns.Config:Get("actionbars")[key .. (field == "font" and "Font" or "Edge")]
        return v ~= "all" and v or nil
    end
    local function set(field, v) ns.Config:Get("actionbars")[key .. (field == "font" and "Font" or "Edge")] = v or "all" end
    s.row("Größe", UI.Stepper(f, cfgGet("actionbars", key .. "Size"), cfgSet("actionbars", key .. "Size"), 7, 26, 0.5, pt, apply))
    s.row("Platz", UI.Choice(f, ns.ActionTextSkin.PLACES, cfgGet("actionbars", key .. "Pos"), cfgSet("actionbars", key .. "Pos"), apply))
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
        -- One state with the switch on the page "Module" (ModulesPage.FEATURES).
        switch = { label = "Leisten von BoroUI anordnen (Knöpfe, Texte und Mikromenü gehen auch ohne)",
            get = function() return ns.ModulesPage.FeatureOn("ActionBars") end,
            set = function(v) ns.ModulesPage.SetFeature("ActionBars", v) end,
            hint = "Blizzards Knöpfe, Tasten und Seitenwechsel bleiben; BoroUI ordnet sie an. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            -- The bar of the open area: the chosen bar, the special bar or the micro menu.
            ns.BlizzardPage.MoveTile("Leisten verschieben", "Leisten, Haltungsleiste und Mikromenü an ihren Platz ziehen",
                function()
                    if P.area == "micro" then return "Holder_micromenu" end
                    if P.area == "special" then return "ActionBar9" end
                    return "ActionBar" .. (P.bar or 1)
                end),
            -- Edit Mode through a secure tile.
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
    -- Blizzard's buttons follow out of combat, the samples at once.
    local function look()
        if ns.ActionBarSkin then ns.ActionBarSkin.Apply() end
        s.refresh()
    end
    local function text()
        if ns.Skin.ApplyActionText then ns.Skin.ApplyActionText() end
        s.refresh()
    end

    -- Knöpfe.
    -- Skin parts (Skins/ActionBars, ActionText, MicroMenu): free under the gate.
    s.area("buttons", "Knöpfe", { free = true })
    s.section("Aussehen der Knöpfe", "Für alle Leisten, auch Haltungs-, Begleiter- und Besitzleiste")
    preview()
    s.row("Kante", UI.Choice(f, AS.FRAMES, cfgGet("actionbars", "frame"), cfgSet("actionbars", "frame"), look))
    s.row("Leere Plätze", UI.Choice(f, AS.EMPTY, cfgGet("actionbars", "empty"), cfgSet("actionbars", "empty"), look))
    s.check("Symbole eckig zuschneiden", cfgGet("actionbars", "crop"), cfgSet("actionbars", "crop"), look)
    s.check("Schimmer unter dem Zeiger", cfgGet("actionbars", "hover"), cfgSet("actionbars", "hover"), look)
    s.section("Reichweite und Procs", "Was der Knopf über seinen Zauber zeigt")
    local function states() ns.ActionStateSkin.Sync() end
    s.check("Knopf rot tönen, wenn das Ziel außer Reichweite ist", function() return ns.Config:Get("actionbars").rangeTint ~= false end,
        cfgSet("actionbars", "rangeTint"), states)
    s.row("Glühen bei Procs", UI.Choice(f, ns.ActionStateSkin.GLOWS, cfgGet("actionbars", "procGlow"), cfgSet("actionbars", "procGlow"), states))
    s.check("Goldener Rand, wenn eine Fähigkeit nutzbar wird", function() return ns.Config:Get("actionbars").readyGlow ~= false end,
        cfgSet("actionbars", "readyGlow"), function() ns.ActionStateSkin.SyncUsable() end)
    s.note("Etwa Rache nach einem Block oder Hinrichten unter 20 %: Der Rand pulsiert im Kampf ein paar Sekunden. Fehlt nur Wut oder Mana, bleibt er aus.")
    s.section("Gut zu wissen")
    s.note("Gedrückt zeigt einen goldenen Schein, aktiv (Haltung an, automatischer Angriff) einen goldenen Rand. "
        .. "Die Tönung bei fehlendem Mana, Abklingzeit und Ladungen bleiben Blizzards. Ausgeblendete leere Plätze erscheinen, solange ein Zauber am Zeiger hängt. "
        .. "Ob leere Knöpfe überhaupt da sind, stellt Blizzards Edit Mode ein („Immer Knöpfe zeigen“).")

    -- Texte.
    s.area("texts", "Texte", { free = true })
    s.section("Tastenbelegung", "Oben rechts auf dem Knopf; rot außer Reichweite")
    preview()
    s.check("Tastenbelegung zeigen", cfgGet("actionbars", "showHotkey"), cfgSet("actionbars", "showHotkey"), text)
    s.needs(function() return ns.Config:Get("actionbars").showHotkey ~= false end)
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
    s.check("Abklingzeit-Zahlen zeigen", function() return ns.ActionStateSkin.CooldownNumbers() end,
        function(v) ns.ActionStateSkin.SetCooldownNumbers(v) end, text)
    textRows(s, f, "cd", text)
    s.note("Einschalten stellt auch Blizzards eigene Option an (Optionen, Aktionsleisten, „Abklingzeit anzeigen“), "
        .. "denn das Spiel zeichnet die Zahlen selbst. Ausschalten blendet sie nur auf den Aktionsleisten aus.")

    -- Leisten.
    s.area("bars", "Leisten")
    s.section("Leiste", "Leiste wählen; alles darunter gilt für sie")
    s.custom(UI.ChoiceTiles(f, s.inner, 4, BARS, function() return P.bar end, function(v) P.bar = v end,
        function() s.refresh() end), 120)
    barRows(s, f, function() return P.bar end, 12)
    s.section("Gut zu wissen")
    s.note("Leiste 1 ist die Hauptleiste mit Seitenwechsel (Gestalten, Fahrzeuge). Leisten 2–8 erscheinen nur, "
        .. "wenn sie in Blizzards Edit Mode eingeschaltet sind. Anordnen geht außerhalb des Kampfes. Für Leisten, "
        .. "die BoroUI nicht anordnet, gelten Größe, Abstand und Sichtbarkeit aus dem Edit Mode.")

    -- Sonderleisten.
    s.area("special", "Sonderleisten")
    s.section("Haltungsleiste", "Gestalten, Haltungen und Auren; Blizzard zeigt so viele Knöpfe, wie die Klasse hat")
    barRows(s, f, 9, 10)
    s.section("Begleiter- und Besitzleiste", "Im selben Bild wie die Knöpfe der Leisten")
    s.note("Platz, Größe und Abstand dieser beiden Leisten stellt Blizzards Edit Mode ein.")
    s.section("Extra-Aktionsknopf und Zonenfähigkeit", "Der große Knopf mancher Kämpfe und Gebiete (nur Retail)")
    s.check("Rahmenkunst um den Knopf zeigen", cfgGet("actionbars", "extraArt"), cfgSet("actionbars", "extraArt"), look)

    -- Mikromenü.
    s.area("micro", "Mikromenü und Taschen", { free = true })
    s.section("Mikromenü", "Die kleinen Menüknöpfe für Charakter, Talente, Sammlungen und das Spielmenü")
    local function micro() if ns.Skin.ApplyMicroMenu then ns.Skin.ApplyMicroMenu() end s.refresh() end
    s.row("Stil", UI.Choice(f, { { "buttons", "Kacheln" }, { "bar", "Leiste" }, { "icons", "Nur Symbole" } },
        cfgGet("micromenu", "style"), cfgSet("micromenu", "style"), micro))
    s.check("Erst bei Maus darüber zeigen", cfgGet("micromenu", "fade"), cfgSet("micromenu", "fade"), micro)
    ns.BlizzardPage.Micro(s, f)
    ns.BlizzardPage.Bags(s, f)

    return Head.Finish(s, f, P.area)
end
