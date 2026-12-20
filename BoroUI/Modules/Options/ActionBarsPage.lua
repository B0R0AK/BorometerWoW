local _, ns = ...
local L = ns.L

-- Settings page "Aktionsleisten": areas Knöpfe, Texte, Leisten, Sonderleisten, Mikromenü.
local P = {}
ns.ActionBarsPage = P

P.AREAS = { { "buttons", "Knöpfe" }, { "texts", "Texte" }, { "bars", "Leisten" }, { "special", "Sonderleisten" },
    { "micro", "Mikromenü und Taschen" } }
P.area = "buttons"
P.bar = 1   -- the bar shown in "Leisten"

-- The bars to choose from: 1 to 8, stance bar, pet bar.
local BARS = { { 1, "1" }, { 2, "2" }, { 3, "3" }, { 4, "4" }, { 5, "5" }, { 6, "6" }, { 7, "7" }, { 8, "8" },
    { 9, "Haltung" }, { 10, "Begleiter" } }
P.BARS = BARS
P.copyTo = "all"  -- target of "Übertragen"

-- Mover ids to areas; a bar is chosen too.
function P.AreaOf(id)
    if type(id) ~= "string" then return nil end
    if id == "Holder_micromenu" or id == "Holder_bagbar" then return "micro" end
    local i = tonumber(id:match("^ActionBar(%d+)$") or "")
    if i and i >= 1 and i <= 10 then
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
function P.Most(i) return ns.ActionBarsModule.Most(i) end
-- A stepper of a bar value by P.LIMITS.
function P.Stepper(parent, key, get, set, most, fmt, onChange)
    local l = P.LIMITS[key]
    return ns.UI.Stepper(parent, get, set, l[2], l[3] or most, l[4], fmt, onChange, nil), l[1]
end

-- Bars are arranged only with "Leisten anordnen" on.
local function arranging() return ns.ModulesPage.FeatureOn("ActionBars") end

-- The rows of one bar (index: a function giving the bar's number).
local function barRows(s, f, i)
    local UI = ns.UI
    local AB, V = ns.ActionBarsModule, ns.ActionBarVisibility
    local function g(k) return function() return AB.BarConfig(i())[k] end end
    local function st(k) return function(v) AB.BarConfig(i())[k] = v end end
    local function relayout() AB:Layout(i()) s.refresh() end
    local function visible()
        V.Apply()
        s.refresh()
    end
    local function on() return arranging() and AB.BarConfig(i()).enabled and true or false end
    -- The limit of count and columns follows the bar: its stepper asks each time.
    local function row(key, fmt, apply)
        local l = P.LIMITS[key]
        local c = UI.Stepper(f, g(key), function(v)
            if not l[3] then v = math.min(v, AB.Most(i())) end
            AB.BarConfig(i())[key] = v
        end, l[2], l[3] or 12, l[4], fmt, apply)
        s.row(l[1], c)
    end
    s.needs(arranging)
    s.check("Diese Leiste anordnen (aus: Blizzards Platz nach /reload)", g("enabled"), st("enabled"), relayout)
    s.sub("Raster")
    s.needs(on)
    row("count", n, relayout)
    row("columns", n, relayout)
    row("size", px, relayout)
    row("spacing", px, relayout)
    s.row("Wachsen nach", UI.Choice(f, AB.GROWS, function() return AB.BarConfig(i()).grow or "right_down" end,
        st("grow"), relayout))
    s.sub("Sichtbarkeit")
    s.needs(on)
    s.row("Zeigen", UI.Choice(f, V.MODES, function() return V.Mode(AB.BarConfig(i())) end,
        function(v) V.SetMode(AB.BarConfig(i()), v) end, visible))
    row("alpha", pct, visible)
    -- Out of combat: its own value once set, else the same as in combat.
    s.row("Deckkraft außerhalb Kampf", UI.Stepper(f, function()
        local o = AB.BarConfig(i())
        return o.alphaOOC or o.alpha
    end, st("alphaOOC"), 0, 1, 0.05, pct, visible))
    s.row("Einblenden", UI.Stepper(f, function() return tonumber(AB.BarConfig(i()).fadeTime) or 0.2 end, st("fadeTime"),
        0, 1, 0.05, function(v) return v <= 0 and L("Sofort") or ("%.2f\194\160s"):format(v) end, visible))
    -- Coupled bars show together under the pointer.
    local partners = { { 0, "Keiner" } }
    for _, b in ipairs(BARS) do partners[#partners + 1] = b end
    s.row("Zusammen mit", UI.Dropdown(f, 160, partners, function() return AB.BarConfig(i()).with or 0 end, function(v)
        AB.BarConfig(i()).with = (v ~= 0 and v ~= i()) and v or nil
    end, visible))
    s.check("Hintergrund hinter der Leiste", g("plate"), st("plate"), visible)
    s.check("Zeigen, solange ein Zauber am Zeiger hängt", function() return AB.BarConfig(i()).gridShow ~= false end,
        st("gridShow"), visible)
    s.note("„Zusammen mit“ gilt bei „Maus darüber“: Die Maus über einer der beiden Leisten zeigt beide. Ausgeblendete Knöpfe bleiben klickbar.")
end

-- The look "sharp" in one click: black edge, tight rows, no bar ground, own proc ring.
function P.SetSharp()
    local o = ns.Config:Get("actionbars")
    o.frame, o.crop, o.procGlow = "sharp", true, "ember"
    for _, bar in pairs(o.bars) do
        if type(bar) == "table" then bar.spacing, bar.plate = 3, false end
    end
    local AB = ns.ActionBarsModule
    if AB and ns.Config:IsModuleEnabled("ActionBars") then AB:Layout() end
    if ns.ActionBarSkin then ns.ActionBarSkin.Apply() end
    if ns.ActionStateSkin then ns.ActionStateSkin.Sync() end
end

-- Texts and empty slots of one bar: free under the gate, they belong to the look.
local function barLook(s, f, i)
    local UI = ns.UI
    local AB = ns.ActionBarsModule
    local function isOn(k) return function() return AB.BarConfig(i())[k] ~= false end end
    local function st(k) return function(v) AB.BarConfig(i())[k] = v end end
    local function text()
        if ns.Skin.ApplyActionText then ns.Skin.ApplyActionText() end
        s.refresh()
    end
    s.sub("Texte auf dieser Leiste")
    s.check("Tastenbelegung", isOn("hotkey"), st("hotkey"), text)
    s.check("Makroname", isOn("macro"), st("macro"), text)
    s.check("Anzahl", isOn("counts"), st("counts"), text)
    s.row("Leere Plätze", UI.Choice(f, { { "all", "Wie alle" }, { "well", "Dunkles Feld" }, { "hidden", "Ausblenden" }, { "ooc", "Nur im Kampf" } },
        function() return AB.BarConfig(i()).empty or "all" end,
        function(v) AB.BarConfig(i()).empty = v ~= "all" and v or nil end,
        function()
            if ns.ActionBarSkin then ns.ActionBarSkin.Apply() end
            s.refresh()
        end))
    s.note("Größe, Schrift und Platz der Texte gelten für alle Leisten (Bereich „Texte“). Ein Text, der dort aus ist, bleibt aus.")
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
    s.action("Aussehen „Scharf“ einstellen", 220, "Eckige Knöpfe mit schwarzem Rand, 3 px Abstand, keine Fläche, Glutrand bei Procs", function()
        P.SetSharp()
        s.refresh()
    end)
    s.note("„Scharf“: ein schwarzer Pixel als Rand, kein Metall, kein Schatten. Der Knopf oben stellt dazu Abstand, Fläche und Procs passend ein; jede Zeile lässt sich danach einzeln ändern.")
    s.section("Reichweite und Procs", "Was der Knopf über seinen Zauber zeigt")
    local function states() ns.ActionStateSkin.Sync() end
    s.check("Knopf rot tönen, wenn das Ziel außer Reichweite ist", function() return ns.Config:Get("actionbars").rangeTint ~= false end,
        cfgSet("actionbars", "rangeTint"), states)
    s.row("Glühen bei Procs", UI.Choice(f, ns.ActionStateSkin.GLOWS, cfgGet("actionbars", "procGlow"), cfgSet("actionbars", "procGlow"), states))
    s.check("Goldener Rand, wenn eine Fähigkeit nutzbar wird", function() return ns.Config:Get("actionbars").readyGlow ~= false end,
        cfgSet("actionbars", "readyGlow"), function() ns.ActionStateSkin.SyncUsable() end)
    s.note("Etwa Rache nach einem Block oder Hinrichten unter 20 %: Der Rand pulsiert im Kampf ein paar Sekunden. Fehlt nur Wut oder Mana, bleibt er aus.")
    s.section("Abklingzeit", "Was der Knopf zeigt, solange seine Fähigkeit nicht bereit ist")
    local function cooldowns() ns.ActionCooldownSkin.Sync() end
    s.check("Symbol grau, solange die Fähigkeit abklingt", cfgGet("actionbars", "cdDesaturate"), cfgSet("actionbars", "cdDesaturate"), cooldowns)
    s.check("Goldener Blitz, wenn die Abklingzeit endet", cfgGet("actionbars", "cdFlash"), cfgSet("actionbars", "cdFlash"), cooldowns)
    s.row("Blitz ab einer Abklingzeit von", UI.Stepper(f, cfgGet("actionbars", "cdFlashMin"), cfgSet("actionbars", "cdFlashMin"),
        0, 60, 2, function(v) return ("%d\194\160s"):format(v) end, cooldowns))
    s.note("Die globale Abklingzeit zählt nicht. Die Dauer misst BoroUI selbst, vom Beginn bis zum Ende; eine verkürzte Abklingzeit zählt mit ihrer wirklichen Länge.")
    s.note("Gedrückt zeigt einen goldenen Schein, aktiv (Haltung an, automatischer Angriff) einen goldenen Rand. "
        .. "Die Tönung bei fehlendem Mana, Abklingzeit und Ladungen bleiben Blizzards. Ausgeblendete leere Plätze erscheinen, solange ein Zauber am Zeiger hängt. "
        .. "Ob leere Knöpfe überhaupt da sind, stellt Blizzards Edit Mode ein („Immer Knöpfe zeigen“).")

    -- Texte.
    ns.BlizzardPage.EndCaps(s)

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
    local function bar() return P.bar end
    s.section("Deine Leisten", "Klick wählt eine Leiste; blasse Leisten zeigt Blizzard gerade nicht")
    local names = {}
    for i, entry in ipairs(BARS) do names[i] = entry[2] end
    local plan = ns.ActionBarsPlan.Build(f, s.inner, names, bar, function(v) P.bar = v end, function() s.refresh() end)
    s.custom(plan, 38)
    s.sub("Vorlagen")
    s.needs(arranging)
    local AB = ns.ActionBarsModule
    local function arranged()
        plan:Refresh()
        s.refresh()
    end
    -- One button per arrangement, side by side.
    local presets = CreateFrame("Frame", nil, f)
    presets:SetSize(s.inner, 24)
    presets.buttons = {}
    local bw = math.floor((s.inner - 3 * 8) / 4)
    for n, pr in ipairs(AB.PRESETS) do
        local b = UI.Button(presets, pr[2], bw, function()
            if not arranging() then return end
            AB.Preset(pr[1])
            arranged()
        end)
        b:SetPoint("TOPLEFT", presets, "TOPLEFT", (n - 1) * (bw + 8), 0)
        presets.buttons[n] = b
    end
    s.custom(presets, 32)
    local back = s.button("Vorlage zurücknehmen", 200, function()
        AB.UndoPreset()
        arranged()
    end)
    s.enable(back, function() return arranging() and AB.CanUndoPreset() end)
    s.skip(32)
    s.note("Eine Vorlage setzt für die Leisten 1 bis 5 nur Knöpfe je Reihe und Platz; Größe und Abstand bleiben. "
        .. "„H“ ist die Haltungsleiste, „B“ die Begleiterleiste.")
    s.section("Gewählte Leiste", "Raster, Sichtbarkeit und Texte der Leiste, die oben gewählt ist")
    barRows(s, f, bar)
    barLook(s, f, bar)
    s.sub("Übertragen")
    local targets = { { "all", "Alle Leisten 1–8" } }
    for _, b in ipairs(BARS) do targets[#targets + 1] = { b[1], b[1] <= 8 and ("Leiste " .. b[2]) or b[2] } end
    s.row("Übertragen auf", UI.Dropdown(f, 180, targets, function() return P.copyTo end, function(v) P.copyTo = v end))
    s.button("Einstellungen übertragen", 220, function()
        if P.copyTo == "all" then
            for t = 1, 8 do AB.Copy(P.bar, t) end
        else
            AB.Copy(P.bar, P.copyTo)
        end
        AB:Layout()
        if ns.Skin.ApplyActionText then ns.Skin.ApplyActionText() end
        arranged()
    end)
    s.skip(32)
    s.note("Überträgt Raster, Sichtbarkeit, Texte und leere Plätze der gewählten Leiste; Platz und „anordnen“ bleiben. "
        .. "Leiste 1 ist die Hauptleiste mit Seitenwechsel. Leisten 2–8 erscheinen nur, wenn sie in Blizzards Edit Mode "
        .. "eingeschaltet sind. Die Begleiterleiste ordnet BoroUI erst an, wenn sie hier eingeschaltet wird. "
        .. "Anordnen geht außerhalb des Kampfes.")

    -- Sonderleisten.
    s.area("special", "Sonderleisten")
    s.section("Weitere Leisten und Knöpfe", "Im selben Bild wie die Knöpfe der Leisten")
    s.sub("Besitzleiste")
    s.note("Platz, Größe und Abstand der Besitzleiste stellt Blizzards Edit Mode ein. Haltungs- und Begleiterleiste stehen unter „Leisten“.")
    s.sub("Extra-Aktionsknopf und Zonenfähigkeit")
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
