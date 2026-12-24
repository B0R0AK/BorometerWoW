local _, ns = ...
local L = ns.L

-- Settings pages "Verschieben" (move mode, Blizzard's parts, dragging windows) and "Werkzeuge" with the
-- areas "Module" (ModulesPage.lua) and "Befehle und Diagnose".
local P = {}
ns.ToolsPage = P


local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end

-- Runs a /boro command as typed.
function P.Run(cmd)
    if SlashCmdList and SlashCmdList.BOROMETER then SlashCmdList.BOROMETER(cmd) end
end

-- Every command: command, meaning.
P.COMMANDS = {
    { "/boro", "Dieses Fenster öffnen oder schließen" },
    { "/boro help", "Alle Befehle im Chat" },
    { "/rl", "Oberfläche neu laden (wie /reload)" },
    { "/boro <Seite> [Bereich]", "Eine Seite gleich öffnen, z. B. /boro chat input; /boro help nennt alle Seiten" },
    { "/boro frames · xp · skins", "Einheitenfenster, Erfahrungsbalken, Skins" },
    { "/boro unlock", "BoroUIs Bearbeitungsmodus an und aus: Rahmen verschieben" },
    { "/boro pick", "Ein Element im Spiel anklicken und seine Einstellungen öffnen" },
    { "/boro scale <0.3–1|auto|off>", "Skalierung; auto pixelgenau, off Blizzards Regler" },
    { "/boro module <Name> on|off", "Ein Modul schalten; /boro modules listet sie" },
    { "/boro skin add", "Das Fenster unter der Maus bekommt den BoroUI-Skin" },
    { "/boro skin remove <Name>", "Ein so hinzugefügtes Fenster vergessen" },
    { "/boro skin <Name> on|off", "Einen Skin schalten (nach /reload)" },
    { "/boro windows reset", "Gemerkte Plätze der Blizzard-Fenster löschen" },
    { "/boro windows mod <none|shift|ctrl|alt>", "Taste zum Ziehen der Blizzard-Fenster" },
    { "/boro auras [target|focus|party1]", "Auren mit ihrer ID im Chat" },
    { "/boro ids", "Was beim letzten Tooltip geschah" },
    { "/boro bars [test all|spell|mine|off]", "Buff-Zeitleisten und Färbung prüfen" },
    { "/boro layouts", "Plätze je Edit-Mode-Layout auflisten" },
    { "/boro meterlayout", "Blizzards Meter-Werte im aktiven Layout" },
    { "/boro minimap debug|pins", "Maße der Minimap, Addon-Markierungen" },
    { "/boro tray", "Inhalt der Addon-Tasche" },
    { "/boro way [Gebiet] x y", "Wegpunkt setzen; /boro way clear entfernt ihn" },
    { "/boro note <Text>", "Notiz auf der Weltkarte an deinem Standort" },
    { "/boro copy [Zeilen]", "Chat als markierbaren Text öffnen (Strg+C kopiert)" },
    { "/boro map", "Zusätze der Weltkarte prüfen" },
    { "/boro perf [start|stop|reset|combat]", "Leistung messen; ohne Zusatz der Bericht" },
    { "/boro welcome", "Das Willkommen-Fenster mit den Basisprofilen" },
    { "/boro version", "Build von BoroUI" },
    { "/boro resetpos", "Alle Plätze zurücksetzen (zweimal eingeben)" },
    { "/boro reset", "Profil zurücksetzen, lädt neu (zweimal eingeben)" },
}

-- Diagnosis buttons: label, command, hint.
P.DIAGNOSIS = {
    { "Plätze je Layout prüfen", "layouts", "Welche Plätze BoroUI für welches Edit-Mode-Layout hat" },
    { "Meter-Layout prüfen", "meterlayout", "Blizzards Meter-Einstellungen im aktiven Layout" },
    { "Buff-Leisten prüfen", "bars", "Zeitleisten und Färbung durch Buffs an den Einheitenfenstern" },
    { "Minimap prüfen", "minimap debug", "Maße und Form der Minimap" },
    { "Addon-Tasche auflisten", "tray", "Welche Knöpfe in der Addon-Tasche liegen" },
    { "Einstellungsfenster prüfen", "settings debug", "Scrollstand und Maße dieses Fensters" },
    { "Leistung messen", "perf toggle", "Startet die Messung; ein zweiter Klick beendet sie und zeigt den Bericht im Chat" },
    { "Jeden Kampf messen", "perf combat", "Misst jeden Kampf von Anfang bis Ende und meldet danach; noch ein Klick schaltet es aus" },
}

-- A button that asks first.
local function guarded(s, label, w, hint, question, warning, action)
    local b
    b = s.action(label, w, hint, function()
        if b.confirm.Click() then return end
        b.confirm.Arm(L(question), action, L(warning))
    end)
    b.confirm = ns.DesignKit.Confirm(b, label, 6, b.hintText)
    return b
end

local CMD_W, LINE = 300, 22

-- The commands as a two-column list.
local function commandList(s, f)
    local Theme = ns.Theme
    local C = Theme.color
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(s.inner, #P.COMMANDS * LINE)
    box.rows = {}
    for i, c in ipairs(P.COMMANDS) do
        local row = CreateFrame("Frame", nil, box)
        row:SetSize(s.inner, LINE)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * LINE)
        row.cmd = Theme:Text(row, nil, C.inkHi, "labelBold")
        row.cmd:SetPoint("LEFT", 0, 0)
        row.cmd:SetWidth(CMD_W)
        row.cmd:SetJustifyH("LEFT")
        row.cmd:SetText(L(c[1]))
        row.what = Theme:Text(row, nil, C.dim, "hint")
        row.what:SetPoint("LEFT", CMD_W + 12, 0)
        row.what:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        row.what:SetJustifyH("LEFT")
        row.what:SetText(L(c[2]))
        box.rows[i] = row
        s.search(c[1], row, c[2])
    end
    return box
end

local function moveCards(s, f)
    local UI = ns.UI
    -- One area: the cards keep the fold state they had on the page "Werkzeuge".
    s.area("move", "Verschieben")
    -- The edit bar's switches, same state (EditBar.lua).
    local function mo() return ns.Config:Get("moverOptions") end
    s.section("Bearbeitungsmodus", "Dieselben Schalter wie in der Leiste, die dabei oben im Bild steht")
    P.perLayout = s.check("Plätze je Layout", function() return ns.MoverLayouts.Mode() == "layout" end,
        function(v) ns.MoverLayouts:SetMode(v and "layout" or "profile") end)
    s.note("BoroUI merkt die Plätze für jedes Layout von Blizzards Edit Mode einzeln und wechselt sie mit dem Layout. "
        .. "Aus: ein Stand je BoroUI-Profil. Beim Umschalten geht nichts verloren, beide Stände bleiben gespeichert.")
    P.snap = s.check("Einrasten", function() return mo().snap end, function(v) mo().snap = v end)
    P.grid = s.check("Raster", function() return mo().grid end, function(v) mo().grid = v end,
        function() ns.Mover.UpdateGrid() end)
    s.needs(function() return mo().grid end)
    s.row("Rastergröße", UI.Stepper(f, function() return mo().gridSize or 16 end, function(v) mo().gridSize = v end,
        4, 64, 4, function(v) return ("%d\194\160px"):format(v) end, function() ns.Mover.UpdateGrid() end))
    s.needs(nil)

    s.sub("BoroUIs Rahmen")
    P.resetPlaces = guarded(s, "Alle Plätze zurücksetzen", 200, "Jeder BoroUI-Rahmen geht an seinen Platz aus der Vorgabe",
        "Wirklich zurücksetzen?", "Noch einmal klicken: die Plätze aller BoroUI-Rahmen gehen verloren (im Profil bzw. Layout, das gerade gilt).",
        function() ns.Mover:ResetAll() end)

    -- Ready arrangements of BoroUI's parts (LayoutPresets.lua).
    local LP = ns.LayoutPresets
    s.section("Layout-Vorlagen", "Ein Klick rückt BoroUIs Teile an die mittlere 16:9-Fläche eines breiten Bildschirms")
    local function preset(key, label, hint)
        s.action(label, 200, hint, function()
            LP.Apply(key)
            s.refresh()
        end)
    end
    preset("wings", "Flügel", "Chat unten links an den Rand der mittleren Fläche, das Damage Meter unten rechts")
    preset("center", "Mitte", "Wie Flügel, dazu Minimap, Buffs, Debuffs und Quest-Tracker oben rechts in die mittlere Fläche")
    preset("arc", "Bogen", "Spieler und Ziel links und rechts neben die Figur; Chat und Minimap bleiben")
    s.note("Bewegt werden nur Teile, die BoroUI selbst platziert. Was Blizzards Edit Mode platziert, bleibt stehen. "
        .. "Nicht im Kampf.")
    s.action("Rückgängig", 200, "Stellt die Plätze vor der letzten Vorlage wieder her", function()
        LP.Undo()
        s.refresh()
    end)
    s.note("Rückgängig geht bis zum nächsten /reload. Auf einem 16:9-Bildschirm ändern Flügel und Mitte fast nichts.")

    -- Every part of Blizzard's screen that BoroUI can place instead of the Edit Mode.
    s.section("Blizzards Teile und Edit Mode", "BoroUI platziert sie statt Blizzards Edit Mode; Ein- und Ausschalten wirkt nach /reload")
    ns.ModulesPage.Switch(s, "Holders", "BoroUI darf Blizzards Teile platzieren")
    local parts, partsH = ns.BlizzardPage.PartsList(s, f)
    s.custom(parts, partsH)
    P.parts = parts  -- tests
    s.note("Aus: Der Teil steht wieder dort, wo Blizzards Edit Mode ihn hat. „Beute an der Maus öffnen“ aus den "
        .. "Spieloptionen hat Vorrang vor dem Platz des Beutefensters. Das Damage Meter bleibt besser aus: von BoroUI "
        .. "platziert kamen im Kampf Fehler aus Blizzards Meter-Code.")

    -- The Edit Mode skin's switch.
    s.sub("Blizzards Edit Mode")
    local emStart = ns.Skin:IsEnabled("EditMode")
    local em = s.check("Blizzards Edit Mode mit BoroUI-Skin", function() return ns.Skin:IsEnabled("EditMode") end,
        function(v) ns.Skin:SetEnabled("EditMode", v) end)
    em.Refresh0 = em.Refresh
    function em:Refresh() self:Refresh0(ns.Skin:IsEnabled("EditMode") ~= emStart and L("nach /reload") or nil) end
    s.note("Blizzards Edit Mode zeigt nur Blizzards Rahmen. BoroUIs Rahmen haben eine eigene Bearbeitung mit Leiste, "
        .. "Speichern und Verwerfen; der Knopf „BoroUI bearbeiten“ unter Blizzards Fenster führt dorthin.")

    -- Dragging Blizzard's windows.
    s.section("Blizzard-Fenster ziehen", "Charakter, Taschen, Weltkarte und andere Fenster mit der Maus verschieben")
    ns.ModulesPage.Switch(s, "WindowMover", "Blizzards Fenster lassen sich ziehen")
    s.needs(function() return ns.ModulesPage.FeatureOn("WindowMover") end)
    s.row("Ziehen mit", UI.Choice(f, { { "none", "Maus allein" }, { "shift", "Umschalt" }, { "ctrl", "Strg" },
        { "alt", "Alt" } }, cfgGet("windows", "modifier"), cfgSet("windows", "modifier"), function() s.refresh() end))
    s.check("Platz der Fenster merken", cfgGet("windows", "remember"), cfgSet("windows", "remember"))
    s.needs(nil)
    P.forgetPlaces = guarded(s, "Gemerkte Plätze löschen", 200, "Blizzards Fenster öffnen wieder an Blizzards Standardplatz",
        "Wirklich löschen?", "Noch einmal klicken: die gemerkten Plätze aller Blizzard-Fenster gehen verloren.",
        function()
            local m = ns:GetModule("WindowMover")
            if m and m.Reset then m:Reset() end
        end)
end

local function helpArea(s, f)
    s.area("help", "Befehle und Diagnose")
    s.section("Zauber-IDs", "Für die Filter von Zeitleisten, Färbung und Auren")
    s.action("IDs in Tooltips …", 200, "Der Schalter steht auf der Seite „Tooltips“ unter „Auren und IDs“",
        function() ns.Settings:Open("tooltips", "auras") end)
    s.action("Auren auflisten", 200, "Buffs und Debuffs auf dir mit ihrer ID, im Chat (außerhalb des Kampfes)",
        function() P.Run("auras") end)

    s.section("Befehle", "Im Chat eingeben; /boro help listet sie auch dort")
    local list = commandList(s, f)
    s.custom(list, #P.COMMANDS * LINE + 4)
    P.commandList = list  -- tests

    s.section("Diagnose", "Für die Fehlersuche; die Ausgabe steht im Chat")
    P.diag = {}
    for _, d in ipairs(P.DIAGNOSIS) do
        local cmd = d[2]
        P.diag[cmd] = s.action(d[1], 200, d[3], function() P.Run(cmd) end)
    end
end

-- Page "Verschieben".
function P.BuildMove()
    local Head = ns.PageHead
    local s, f = Head.Sheet({
        page = "move",
        tiles = {
            { "move", "Rahmen verschieben", "BoroUIs Bearbeitungsmodus: Rahmen an ihren Platz ziehen, dann speichern oder verwerfen",
                function() if ns.Hub then ns.Hub:ToggleMovers() end end },
            { "editmode", "Edit Mode öffnen", "Blizzards Rahmen anordnen; BoroUIs Rahmen haben ihre eigene Bearbeitung",
                function() Head.CloseSettings() end, macro = _G.SLASH_EDITMODE1 or "/editmode" },
        },
    })
    moveCards(s, f)
    return Head.Finish(s, f, "move")
end

-- Page "Befehle und Diagnose".
function P.Build()
    local Head = ns.PageHead
    local s, f = Head.Sheet({ page = "tools" })
    helpArea(s, f)
    return Head.Finish(s, f, "help")
end

-- Page "Module".
function P.BuildModules()
    local Head = ns.PageHead
    local s, f = Head.Sheet({ page = "modules" })
    s.area("modules", "Module")
    ns.ModulesPage.Sections(s, f)
    local done = Head.Finish(s, f, "modules")
    -- A search hit among the modules: the filter must not hide it.
    local reveal = f.RevealObj
    function f.RevealObj(obj)
        ns.ModulesPage.ClearFilter()
        reveal(obj)
    end
    return done
end
