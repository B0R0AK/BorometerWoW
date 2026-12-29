local ns = BoroUI_NS

-- Settings page "Aktionsleisten": a pick per bar, and "Für alle" for buttons and texts.
local P = {}
ns.ActionBarsPage = P

-- The bars to choose from: 1 to 8, stance bar, pet bar. As a pick each has its number as text.
local BARS = { { 1, "1" }, { 2, "2" }, { 3, "3" }, { 4, "4" }, { 5, "5" }, { 6, "6" }, { 7, "7" }, { 8, "8" },
    { 9, "Haltung" }, { 10, "Begleiter" } }
P.BARS = BARS
P.AREAS = {}
local KEYS, ALL = {}, { "general" }
for i, b in ipairs(BARS) do P.AREAS[i], KEYS[i] = { tostring(b[1]), b[2] }, tostring(b[1]) end
P.AREAS[#P.AREAS + 1] = { "general", "Für alle" }
P.area = "1"
P.bar = 1   -- the picked bar; under "Für alle" the one before
P.copyTo = "all"  -- target of "Übertragen"
-- Areas of the older page and what they are now.
local PLACES = { buttons = { "general", "Knöpfe" }, texts = { "general", "Texte" }, bars = { nil, "Größe und Platz" } }

-- Mover ids to areas.
function P.AreaOf(id)
    local i = type(id) == "string" and tonumber(id:match("^ActionBar(%d+)$") or "")
    return i and BARS[i] and tostring(i) or nil
end

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local function pt(v) return ("%s pt"):format(v) end
local function text(s)
    return function()
        if ns.Skin.ApplyActionText then ns.Skin.ApplyActionText() end
        s.refresh()
    end
end

-- Bars are arranged only with the module on.
local function arranging() return ns.ModulesPage.FeatureOn("ActionBars") end
local OWN, THIS = "Leisten von BoroUI anordnen", "Diese Leiste anordnen"

-- The bar the rows write to, and the button for all bars of the page (ApplyAll.lua).
local function barPeers(i)
    return ns.ApplyAll.Peers("Aktionsleisten", i, function()
        local stored, out = ns.Config:Get("actionbars").bars, {}
        for _, b in ipairs(BARS) do if stored[b[1]] then out[#out + 1] = b[1] end end
        return out
    end)
end

-- The rows of one bar (i: a function giving the bar's number).
local function barRows(s, f, i)
    local UI = ns.UI
    local AB, V = ns.ActionBarsModule, ns.ActionBarVisibility
    local peers
    i, peers = barPeers(i)
    -- The rows lay out their own bar only: after "apply to all" every bar follows.
    local each = peers.each
    function peers.each(run)
        each(run)
        AB:Layout()
    end
    local function g(k) return function() return AB.BarConfig(i())[k] end end
    local function st(k) return function(v) AB.BarConfig(i())[k] = v end end
    local function visible()
        V.Apply()
        s.refresh()
    end
    local function on() return arranging() and AB.BarConfig(i()).enabled and true or false end
    s.only(KEYS)
    s.section("Größe und Platz")
    local rows = ns.SizeRows.ActionBar(i)
    s.peers(peers)
    s.steps(rows.steps)
    s.peers(nil)
    s.needs(arranging, OWN)
    s.check(THIS, g("enabled"), st("enabled"), function() AB:Layout(i()) s.refresh() end)
    s.reload()
    s.note("Aus: Blizzards Platz. Leiste 1 ist die Hauptleiste mit Seitenwechsel; Leisten 2–8 erscheinen nur, wenn sie in Blizzards Edit Mode eingeschaltet sind.")
    s.peers(peers)
    s.rows(rows)
    s.section("Texte")  -- they belong to the look and work without the arrangement
    s.peers(peers)
    local function isOn(k) return function() return AB.BarConfig(i())[k] ~= false end end
    local help = "Größe und Platz der Texte stehen unter „Für alle“; was dort aus ist, bleibt aus"
    s.check("Tastenbelegung", isOn("hotkey"), st("hotkey"), text(s))
    s.note(help)
    s.check("Makroname", isOn("macro"), st("macro"), text(s))
    s.note(help)
    s.check("Anzahl", isOn("counts"), st("counts"), text(s))
    s.note(help)

    s.section("Verhalten")
    s.needs(on, THIS)
    s.peers(peers)
    s.row("Zeigen", UI.Choice(f, V.MODES, function() return V.Mode(AB.BarConfig(i())) end,
        function(v) V.SetMode(AB.BarConfig(i()), v) end, visible))
    s.note("Ausgeblendete Knöpfe bleiben klickbar")
    s.check("Hintergrund hinter der Leiste", g("plate"), st("plate"), visible)
    s.fine()
    -- Out of combat: its own value once set, else the same as in combat.
    s.row("Deckkraft außerhalb Kampf", UI.Stepper(f, function()
        local o = AB.BarConfig(i())
        return o.alphaOOC or o.alpha
    end, st("alphaOOC"), 0, 1, 0.05, ns.Theme.Pct, visible))
    s.peers(nil)
    -- Coupled bars show together under the pointer.
    local partners = { { 0, "Keiner" } }
    for _, b in ipairs(BARS) do partners[#partners + 1] = b end
    s.needs(function() return on() and V.Mode(AB.BarConfig(i())) == "hover" end, "Zeigen: Maus darüber")
    s.row("Mit dieser Leiste einblenden", UI.Dropdown(f, 160, partners, function() return AB.BarConfig(i()).with or 0 end, function(v)
        AB.BarConfig(i()).with = (v ~= 0 and v ~= i()) and v or nil
    end, visible))
    s.note("Die Maus über einer der beiden Leisten zeigt beide")
    s.sub("Übertragen")
    local targets = { { "all", "Alle Leisten 1–8" } }
    for _, b in ipairs(BARS) do targets[#targets + 1] = { b[1], b[1] <= 8 and ("Leiste " .. b[2]) or b[2] } end
    s.needs(nil)
    s.row("Übertragen auf", UI.Dropdown(f, 160, targets, function() return P.copyTo end, function(v) P.copyTo = v end))
    s.action("Einstellungen übertragen", 200, "Überträgt Raster, Sichtbarkeit, Texte und leere Plätze dieser Leiste; Platz und „anordnen“ bleiben", function()
        if P.copyTo == "all" then
            for t = 1, 8 do AB.Copy(P.bar, t) end
        else
            AB.Copy(P.bar, P.copyTo)
        end
        AB:Layout()
        text(s)()
    end)
    s.fineEnd()
end

-- Ready arrangements: one button each, side by side.
local function presetRows(s, f)
    local UI, AB = ns.UI, ns.ActionBarsModule
    s.section("Größe und Platz")
    s.needs(arranging, OWN)
    s.sub("Vorlagen")
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(s.inner, 24)
    box.minWidth = 300
    box.buttons = {}
    for n, pr in ipairs(AB.PRESETS) do
        box.buttons[n] = UI.Button(box, pr[2], 100, function()
            if not arranging() then return end
            AB.Preset(pr[1])
            s.refresh()
        end)
        s.search(pr[2], box)
    end
    function box:FitWidth(w)
        w = math.min(w, s.inner)
        self:SetWidth(w)
        local bw = math.floor((w - 3 * 8) / 4)
        for n, b in ipairs(self.buttons) do
            b:SetWidth(bw)
            b:SetPoint("TOPLEFT", self, "TOPLEFT", (n - 1) * (bw + 8), 0)
        end
    end
    box:FitWidth(s.inner)
    s.custom(box, 32)
    local back = s.action("Vorlage zurücknehmen", 200, "Eine Vorlage setzt für die Leisten 1 bis 5 nur Knöpfe je Reihe und Platz; Größe und Abstand bleiben", function()
        AB.UndoPreset()
        s.refresh()
    end)
    s.enable(back, function() return arranging() and AB.CanUndoPreset() end)
    s.needs(nil)
    P.editTile = ns.FlatHead.EditMode(s, f, "Leisten 2–8 ein- und ausschalten; welche Leisten es gibt, bestimmt Blizzard")
end

-- The look "sharp" in one click: black edge, tight rows, no bar ground, own proc ring.
function P.SetSharp()
    local o = ns.Config:Get("actionbars")
    o.frame, o.shape, o.crop, o.procGlow = "sharp", "square", true, "ember"
    for _, bar in pairs(o.bars) do
        if type(bar) == "table" then bar.spacing, bar.plate = 3, false end
    end
    local AB = ns.ActionBarsModule
    if AB and ns.Config:IsModuleEnabled("ActionBars") then AB:Layout() end
    if ns.ActionBarSkin then ns.ActionBarSkin.Apply() end
    if ns.ActionStateSkin then ns.ActionStateSkin.Sync() end
end

-- The golden flash at the end of a cooldown: one choice for its switch (cdFlash) and the
-- shortest cooldown that flashes (cdFlashMin, seconds).
P.FLASHES = { { "off", "Aus" }, { "long", "Ab 8 s" }, { "always", "Immer" } }
function P.Flash()
    local o = ns.Config:Get("actionbars")
    if not o.cdFlash then return "off" end
    return (tonumber(o.cdFlashMin) or 0) < 4 and "always" or "long"  -- the nearest step of a stored value
end
function P.SetFlash(v)
    local o = ns.Config:Get("actionbars")
    o.cdFlash = v ~= "off"
    if v ~= "off" then o.cdFlashMin = v == "long" and 8 or 0 end
end

-- Rows of one text. key: hotkey | count | name | cd; show: its switch; get, set: another way to its switch.
local function textRows(s, f, key, title, show, get, set)
    local UI = ns.UI
    s.sub(title)
    s.needs(nil)
    s.check(title .. " zeigen", get or cfgGet("actionbars", show), set or cfgSet("actionbars", show), text(s))
    s.needs(function() return ns.Config:Get("actionbars")[show] ~= false end, title .. " zeigen")
    -- The macro name stays at the foot of its button.
    if key ~= "name" then
        s.row("Platz", UI.Choice(f, ns.ActionTextSkin.PLACES, cfgGet("actionbars", key .. "Pos"), cfgSet("actionbars", key .. "Pos"), text(s)))
    end
    s.fine()
    s.row("Schriftgröße", UI.Stepper(f, cfgGet("actionbars", key .. "Size"), cfgSet("actionbars", key .. "Size"), 7, 26, 0.5, pt, text(s)))
    s.fineEnd()
end

-- Buttons and texts of all bars. They work with BoroUI's arrangement off too.
local function lookRows(s, f)
    local UI, AS = ns.UI, ns.ActionButtonSkin
    -- Blizzard's buttons follow out of combat, the samples at once.
    local function look()
        if ns.ActionBarSkin then ns.ActionBarSkin.Apply() end
        s.refresh()
    end
    local function on(key) return function() return ns.Config:Get("actionbars")[key] ~= false end end
    s.section("Knöpfe")
    s.row("Form", UI.SwatchPick(f, "plan", AS.SHAPES, cfgGet("actionbars", "shape"), cfgSet("actionbars", "shape"), look, UI.PLANS.slots))
    s.note("„Schräg“ passt zum Design „Plakat“. Die Knöpfe rücken optisch etwas auseinander, weil an beiden Seiten eine Ecke fehlt; ein kleinerer Abstand gleicht das aus. Blizzards eigene Effekte (Proc-Leuchten, Zauber-Animation, Rand angelegter Gegenstände) bleiben eckig.")
    s.row("Rand", UI.Choice(f, AS.FRAMES, cfgGet("actionbars", "frame"), cfgSet("actionbars", "frame"), look))
    s.note("Auch für Haltungs-, Begleiter- und Besitzleiste")
    s.row("Leere Plätze", UI.Choice(f, AS.EMPTY, cfgGet("actionbars", "empty"), cfgSet("actionbars", "empty"), look))
    s.note("Ausgeblendete leere Plätze erscheinen, solange ein Zauber am Zeiger hängt. Ob leere Knöpfe überhaupt da sind, stellt Blizzards Edit Mode ein („Immer Knöpfe zeigen“).")
    s.action("Aussehen „Scharf“ einstellen", 220, "Eckige Knöpfe mit schwarzem Rand, 3 px Abstand, keine Fläche, Glutrand bei Procs", function()
        P.SetSharp()
        s.refresh()
    end)
    s.section("Reichweite und Procs")
    local function states() ns.ActionStateSkin.Sync() end
    s.check("Rot, wenn das Ziel außer Reichweite ist", on("rangeTint"), cfgSet("actionbars", "rangeTint"), states)
    s.row("Glühen bei Procs", UI.Choice(f, ns.ActionStateSkin.GLOWS, cfgGet("actionbars", "procGlow"), cfgSet("actionbars", "procGlow"), states))
    s.check("Goldener Rand, wenn eine Fähigkeit nutzbar wird", on("readyGlow"),
        cfgSet("actionbars", "readyGlow"), function() ns.ActionStateSkin.SyncUsable() end)
    s.note("Etwa Rache nach einem Block oder Hinrichten unter 20 %: Der Rand pulsiert im Kampf ein paar Sekunden. Fehlt nur Wut oder Mana, bleibt er aus.")
    s.section("Abklingzeit")
    local function cooldowns() ns.ActionCooldownSkin.Sync() end
    s.check("Symbol grau, solange die Fähigkeit abklingt", cfgGet("actionbars", "cdDesaturate"), cfgSet("actionbars", "cdDesaturate"), cooldowns)
    s.row("Blitz am Ende", UI.Choice(f, P.FLASHES, P.Flash, P.SetFlash, cooldowns))
    s.note("Die globale Abklingzeit zählt nicht. Die Dauer misst BoroUI selbst, vom Beginn bis zum Ende; eine verkürzte Abklingzeit zählt mit ihrer wirklichen Länge.")

    s.section("Texte")
    textRows(s, f, "hotkey", "Tastenbelegung", "showHotkey")
    s.needs(on("showHotkey"), "Tastenbelegung zeigen")
    s.fine()
    s.check("Tasten kurz schreiben", cfgGet("actionbars", "shortKeys"), cfgSet("actionbars", "shortKeys"), text(s))
    s.note("C1 statt c-1. Kurz: C, S, A für Strg, Umschalt, Alt; M4 für Maustaste 4, MU und MD für das Mausrad, N7 für den Ziffernblock.")
    s.fineEnd()
    textRows(s, f, "count", "Anzahl und Ladungen", "showCount")
    textRows(s, f, "name", "Makronamen", "showMacroName")
    textRows(s, f, "cd", "Abklingzeit-Zahlen", "showCooldown", function() return ns.ActionStateSkin.CooldownNumbers() end,
        function(v) ns.ActionStateSkin.SetCooldownNumbers(v) end)

    s.section("Verzierungen")
    ns.BlizzardPage.EndCaps(s)
    s.check("Verzierung um Extra-Aktionsknopf und Zonenfähigkeit zeigen", cfgGet("actionbars", "extraArt"),
        cfgSet("actionbars", "extraArt"), look)
end

function P.Build()
    if P.area ~= "general" then P.bar = tonumber(P.area) end
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body(), areas = P.AREAS, area = P.area, shared = "general",
        sharedText = "Für alle Leisten: %d ›", places = PLACES })
    s.only(ALL)
    presetRows(s, f)
    lookRows(s, f)
    barRows(s, f, function() return P.bar end)

    local head = ns.FlatHead.Attach(s, f, {
        title = "Aktionsleisten",
        -- One state with the switch on the overview (ModulesPage.FEATURES).
        switch = { label = OWN, reload = true, get = arranging, onChange = ns.Settings.RefreshNav,
            set = function(v) ns.ModulesPage.SetFeature("ActionBars", v) end,
            hint = "Blizzards Knöpfe, Tasten und Seitenwechsel bleiben; BoroUI ordnet sie an. Aussehen und Texte der Knöpfe gehen auch ohne." },
        buttons = {
            { "move", "Verschieben", 84, function() ns.BlizzardPage.MoveOne("ActionBar" .. P.bar) end, "Leisten an ihren Platz ziehen" },
        },
        onArea = function(k)
            P.area = k
            if k ~= "general" then P.bar = tonumber(k) end
        end,
        preview = function(h) return ns.ActionBarsPreview.Build(h, f, function() return P.bar end) end,
    })
    -- A bar Blizzard does not show right now stands back.
    s.watch({ Refresh = function()
        for i, c in ipairs(head.chips.chips) do
            c:SetAlpha((i > #BARS or ns.ActionBarsModule.BarShown(i) or P.area == c.key) and 1 or 0.4)
        end
    end })
    return s.finish()
end
