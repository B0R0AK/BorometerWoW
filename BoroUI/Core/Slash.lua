local _, ns = ...

-- /boro is the command since the rename to BoroUI.
SLASH_BOROMETER1 = "/boro"
SLASH_BOROMETER2 = "/bm"
SLASH_BOROMETER3 = "/borometer"
SLASH_BOROMETER4 = "/boroui"

-- /rl reloads the interface, like /reload.
SLASH_BOROMETERRELOAD1 = "/rl"
SlashCmdList.BOROMETERRELOAD = function() ReloadUI() end

local help = {
    "/boro unlock - BoroUIs Bearbeitungsmodus an/aus: Rahmen verschieben, oben die Leiste mit Speichern und Verwerfen",
    "/boro pick - ein Element im Spiel anklicken und seine Einstellungen öffnen",
    "/boro scale <0.3-1|auto|off> - UI-Skalierung, auto = pixelgenau, off = Blizzards Regler",
    "/boro - Einstellungen von BoroUI, /boro help - diese Liste, /rl - Oberfläche neu laden",
    "/boro meterlayout - Blizzards Meter-Einstellungen im aktiven Edit-Mode-Layout auflisten (Fehlersuche)",
    "/boro swinglayout - Blizzards Swingtimer-Einstellungen im aktiven Edit-Mode-Layout auflisten (Fehlersuche)",
    "/boro anchors - Anker in Blizzards Edit-Mode-Layouts auflisten, die nicht am Bildschirm hängen (Fehlersuche)",
    "/boro frames - Einheitenfenster (Einstellungen), /boro blizzframes - Blizzard-Einheitenfenster",
    "/boro minimap toggle: Karte ein/aus, /boro minimap debug: Maße für die Fehlersuche, /boro minimap pins: Addon-Markierungen",
    "/boro tray - Inhalt der Addon-Tasche auflisten (Fehlersuche)",
    "/boro bars - Buff-Zeitleisten und Buff-Färbung prüfen; /boro bars test all|spell|mine|off - Filter testweise lockern",
    "/boro auras [target|focus|party1] - Buffs und Debuffs mit ihrer ID auflisten (außerhalb des Kampfes)",
    "/boro skins - Skins einzeln an/aus (Fenster), /boro skins list - Liste im Chat",
    "/boro skin <name> on|off - einen Skin schalten (wirkt nach /reload)",
    "/boro skin add - Fenster unter der Maus bekommt den BoroUI-Skin (auch fremde Addons), /boro skin remove <name>",
    "/boro windows reset - gemerkte Fensterpositionen löschen",
    "/boro windows mod <none|shift|ctrl|alt> - Taste zum Ziehen von Fenstern",
    "/boro layouts - Plätze je Edit-Mode-Layout auflisten (Fehlersuche)",
    "/boro ids - was beim letzten Tooltip geschah (Zauber-IDs, Fehlersuche)",
    "/boro copy [Zeilen] - die letzten Zeilen des Chatfensters als markierbaren Text (Strg+A, Strg+C); Vorgabe 200, 50 bis 1000",
    "/boro map - Zusätze der Weltkarte prüfen (Fehlersuche)",
    "/boro note <Text> - Notiz auf der Weltkarte an deinem Standort; /boro note dungeon|raid|pass <Name> - eigener Punkt; /boro note export - alle als Textzeilen",
    "/boro way x y - Wegpunkt im Gebiet, in dem du stehst; /boro way <Gebiet oder Karten-ID> x y; /boro way clear entfernt ihn",
    "/boro fight - die Karte des letzten Kampfs, /boro history - der Verlauf aller gespeicherten Kämpfe",
    "/boro perf - Leistung messen: /boro perf start, stop (zeigt den Bericht), reset, combat (misst jeden Kampf), record (zeichnet die ganze Sitzung auf und speichert sie), export, clear; ohne Zusatz der Bericht",
    "/boro status - Bericht für Fehlermeldungen zum Kopieren: Version, Client, Auflösung, Module, Einstellungen, andere Addons, letzte Fehler; ohne Namen",
    "/boro welcome - das Willkommen-Fenster mit den Basisprofilen",
    "/boro version - Build von BoroUI",
    "/boro module <name> on|off - Modul schalten",
    "/boro modules - Module auflisten",
    "/boro resetpos - Positionen zurücksetzen (zweimal eingeben)",
    "/boro reset - Profil zurücksetzen (lädt neu; zweimal eingeben)",
}

-- Words that are commands of their own; every other page key opens its page (/boro <page> [area]).
local TAKEN = { unlock = true, pick = true, skin = true, settings = true, version = true, wpicon = true, perf = true, xp = true, status = true,
    frames = true, blizzframes = true, welcome = true, ids = true, meterlayout = true, swinglayout = true,
    anchors = true, layouts = true, auras = true, bars = true, way = true, note = true, copy = true, map = true,
    tray = true, skins = true, scale = true, resetpos = true, reset = true, modules = true, module = true,
    help = true, fight = true, kampf = true, history = true, verlauf = true }
ns.SlashTaken = TAKEN  -- tests

-- One help line for all pages: the keys /boro opens.
local function pageLine()
    local keys = ns.LoadOptions() and ns.Settings.CommandKeys(TAKEN) or {}
    return ns.L("/boro <Seite> [Bereich] - eine Seite der Einstellungen öffnen: %s"):format(table.concat(keys, ", "))
end

local function printHelp()
    for _, line in ipairs(help) do ns.Debug.Print(line) end
    ns.Debug.Print(pageLine())
end

-- A destructive command runs on its second identical call within this many seconds.
local CONFIRM_WINDOW = 10
local armed = {}
local function confirmed(name)
    local now = GetTime()
    if armed[name] and now - armed[name] <= CONFIRM_WINDOW then
        armed[name] = nil
        return true
    end
    armed[name] = now
    ns.Debug.Print(ns.L("Zum Bestätigen noch einmal eingeben: /boro %s"):format(name))
    return false
end

SlashCmdList.BOROMETER = function(msg)
    local cmd, a, b = strsplit(" ", strtrim(msg or ""))
    cmd = (cmd or ""):lower()
    -- Everything after the first word, as typed (zone names and note texts keep their spaces).
    local rest = strtrim(msg or ""):match("^%S+%s+(.*)$") or ""
    if cmd == "" then
        ns.Hub:Toggle()
    elseif cmd == "unlock" then
        if ns.Mover:IsUnlocked() then ns.Mover:Toggle() else ns.Hub:ToggleMovers() end
    elseif cmd == "pick" then
        ns.WithOptions(function() ns.Hub:Pick() end)
    elseif cmd == "skin" and a == "add" then
        ns.Skin.AddCustom()
    elseif cmd == "skin" and a == "remove" then
        ns.Skin.RemoveCustom(b)
    elseif cmd == "settings" and a == "debug" then
        ns.WithOptions(function() ns.Settings:Report() end)
    elseif cmd == "version" then
        ns.Debug.Print(ns.L("Build %s"):format(ns.build or "?"))
    elseif cmd == "wpicon" and ns.WaypointUISkin then
        ns.WaypointUISkin.Report()
    elseif cmd == "perf" then
        ns.Perf.Command(a and a:lower())
    elseif cmd == "fight" or cmd == "kampf" then
        ns.FightReport.ToggleCard()
    elseif cmd == "history" or cmd == "verlauf" then
        ns.FightReport.ToggleHistory()
    elseif cmd == "status" then
        ns.StatusReport.Show()
    elseif cmd == "xp" then
        ns.WithOptions(function() ns.XPBarOptions:Toggle() end)
    elseif cmd == "frames" then
        ns.WithOptions(function() ns.Settings:Open("ownframes") end)
    elseif cmd == "blizzframes" then
        ns.WithOptions(function() ns.UnitFrameOptions:Toggle() end)
    elseif cmd == "welcome" then
        ns.WithOptions(function() ns.Welcome.Open() end)
    elseif cmd == "ids" and ns.SpellIDs then
        ns.SpellIDs.ReportLast()
    elseif cmd == "meterlayout" and ns.MeterLayout then
        ns.MeterLayout.Report()
    elseif cmd == "swinglayout" and ns.SwingLayout then
        if not (ns.SwingSkin and ns.SwingSkin.Available()) then ns.Debug.Print("Blizzards Swingtimer gibt es in diesem Client nicht.") end
        for _, b in ipairs(ns.SwingSkin.BARS) do
            ns.Debug.Print(b.label)
            ns.SwingLayout[b.key].Report()
        end
    elseif cmd == "anchors" and ns.EditAnchors then
        ns.EditAnchors.Report()
    elseif cmd == "layouts" and ns.MoverLayouts then
        ns.MoverLayouts.Report()
    elseif cmd == "auras" and ns.SpellIDs then
        ns.SpellIDs.Report(a)
    elseif cmd == "bars" and ns.OwnFramesModule and ns.OwnFramesModule.ReportBuffs then
        ns.OwnFramesModule.ReportBuffs(a == "test" and b or nil)
    elseif cmd == "way" and ns.Waypoint then
        ns.Waypoint.Command(rest)
    elseif cmd == "note" and ns.MapNotes then
        ns.MapNotes.Command(rest)
    elseif cmd == "copy" and ns.ChatCopy then
        ns.ChatCopy.Command(a)
    elseif cmd == "map" then
        local m = ns:GetModule("MapExtras")
        if m then m:Report() end
    elseif cmd == "minimap" and a == "pins" then
        ns:GetModule("Minimap"):ReportPins()
    elseif cmd == "minimap" and a == "toggle" and ns.MinimapVisibility then
        ns.MinimapVisibility.Toggle()
    elseif cmd == "minimap" and a == "debug" then
        ns:GetModule("Minimap"):Report()
    elseif cmd == "minimap" then
        ns.WithOptions(function()
            if a then ns.Settings.OpenPage("minimap", a:lower()) else ns.MinimapOptions:Toggle() end
        end)
    elseif cmd == "tray" and ns.MinimapTray then
        ns.MinimapTray:Report()
    elseif cmd == "meter" then
        ns.WithOptions(function()
            if a then ns.Settings.OpenPage("meter", a:lower()) else ns.MeterOptions:Toggle() end
        end)
    elseif cmd == "skins" and a == "list" then
        ns.SkinsPanel:PrintList()
    elseif cmd == "skins" then
        ns.SkinsPanel:Toggle()
    elseif cmd == "skin" and a and (b == "on" or b == "off") then
        ns.SkinsPanel:Set(a, b == "on")
    elseif cmd == "scale" and ns.UIScale then
        ns.UIScale:Set(a and a:lower())
    elseif cmd == "windows" and a == "reset" then
        ns:GetModule("WindowMover"):Reset()
    elseif cmd == "windows" and a == "mod" and (b == "none" or b == "shift" or b == "ctrl" or b == "alt") then
        ns.Config:Get("windows").modifier = b
    elseif cmd == "resetpos" then
        if confirmed("resetpos") then ns.Mover:ResetAll() end
    elseif cmd == "reset" then
        if confirmed("reset") then ns.Config:Reset() end
    elseif cmd == "modules" then
        for name, m in pairs(ns.modules) do
            ns.Debug.Print(name, m:IsEnabled() and ("|cff8cc169" .. ns.L("an") .. "|r") or ("|cffe0644f" .. ns.L("aus") .. "|r"))
        end
    elseif cmd == "module" and a and ns.modules[a] and (b == "on" or b == "off") then
        ns.Config:SetModuleEnabled(a, b == "on")
        -- Switching on also sets the feature's own key (one switch per feature, ModulesPage.lua).
        if b == "on" then ns.ModulesPage.SetFeature(a, true) end
    elseif TAKEN[cmd] then
        printHelp()
    else
        -- Any other word may be a page of the settings; without the options only the help is left.
        local ok = ns.WithOptions(function()
            if not ns.Settings.OpenPage(cmd, a and a:lower()) then printHelp() end
        end)
        if ok == false then printHelp() end
    end
end
