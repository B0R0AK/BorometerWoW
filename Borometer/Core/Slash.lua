local _, ns = ...

SLASH_BOROMETER1 = "/borometer"
SLASH_BOROMETER2 = "/bm"

-- /rl reloads the interface (wish 30.11.2026), like /reload. Another addon that also claims /rl
-- may win; then /reload still works.
SLASH_BOROMETERRELOAD1 = "/rl"
SlashCmdList.BOROMETERRELOAD = function() ReloadUI() end

local help = {
    "/bm ring [demo] - Auswertung (Glutring) zeigen, demo = Testdaten",
    "/bm unlock - eigene Frames (XP-Balken, Auswertung) verschieben an/aus",
    "/bm scale <0.4-1.15|auto|off> - UI-Skalierung, auto = pixelgenau",
    "/bm - Borometer-Menü, /bm help - diese Liste, /rl - Oberfläche neu laden",
    "/bm meter - Darstellung des Damage Meters (Farben, eigene Zeile, Schrift, Kopf)",
    "/bm frames - Spieler-, Ziel- und Ziel-des-Ziels-Fenster",
    "/bm xp - Erfahrungsbalken: Größe, Text, Farbe",
    "/bm minimap - Form der Minimap und ihre Knöpfe (/bm minimap debug: Maße für die Fehlersuche, /bm minimap pins: Addon-Markierungen)",
    "/bm tray - Inhalt der Addon-Tasche auflisten (Fehlersuche)",
    "/bm bars - Buff-Zeitleisten und Buff-Färbung prüfen; /bm bars test all|spell|mine|off - Filter testweise lockern",
    "/bm skins - Skins einzeln an/aus (Fenster), /bm skins list - Liste im Chat",
    "/bm skin <name> on|off - einen Skin schalten (wirkt nach /reload)",
    "/bm skin add - Fenster unter der Maus bekommt den Borometer-Skin (auch fremde Addons), /bm skin remove <name>",
    "/bm windows reset - gemerkte Fensterpositionen löschen",
    "/bm windows mod <none|shift|ctrl|alt> - Taste zum Ziehen von Fenstern",
    "/bm module <name> on|off - Modul schalten",
    "/bm modules - Module auflisten",
    "/bm resetpos - Positionen zurücksetzen",
    "/bm reset - Profil zurücksetzen (lädt neu)",
}

SlashCmdList.BOROMETER = function(msg)
    local cmd, a, b = strsplit(" ", strtrim(msg or ""))
    cmd = (cmd or ""):lower()
    if cmd == "" and ns.Hub then
        ns.Hub:Toggle()
    elseif cmd == "unlock" then
        ns.Mover:Toggle()
    elseif cmd == "ring" and ns.Ring then
        ns.Ring:Toggle(a == "demo")
    elseif cmd == "skin" and a == "add" then
        ns.Skin.AddCustom()
    elseif cmd == "skin" and a == "remove" then
        ns.Skin.RemoveCustom(b)
    elseif cmd == "settings" and a == "debug" then
        ns.Settings:Report()
    elseif cmd == "version" then
        ns.Debug.Print(ns.L("Build %s"):format(ns.build or "?"))
    elseif cmd == "xp" and ns.XPBarOptions then
        ns.XPBarOptions:Toggle()
    elseif cmd == "frames" and ns.UnitFrameOptions then
        ns.UnitFrameOptions:Toggle()
    elseif cmd == "bars" and ns.OwnFramesModule and ns.OwnFramesModule.ReportBuffs then
        ns.OwnFramesModule.ReportBuffs(a == "test" and b or nil)
    elseif cmd == "map" then
        local m = ns:GetModule("MapExtras")
        if m then m:Report() end
    elseif cmd == "minimap" and a == "pins" then
        ns:GetModule("Minimap"):ReportPins()
    elseif cmd == "minimap" and a == "debug" then
        ns:GetModule("Minimap"):Report()
    elseif cmd == "minimap" and ns.MinimapOptions then
        ns.MinimapOptions:Toggle()
    elseif cmd == "tray" and ns.MinimapTray then
        ns.MinimapTray:Report()
    elseif cmd == "meter" and ns.MeterOptions then
        ns.MeterOptions:Toggle()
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
        ns.Mover:ResetAll()
    elseif cmd == "reset" then
        ns.Config:Reset()
    elseif cmd == "modules" then
        for name, m in pairs(ns.modules) do
            ns.Debug.Print(name, m:IsEnabled() and ("|cff8cc169" .. ns.L("an") .. "|r") or ("|cffe0644f" .. ns.L("aus") .. "|r"))
        end
    elseif cmd == "module" and a and ns.modules[a] and (b == "on" or b == "off") then
        ns.Config:SetModuleEnabled(a, b == "on")
    else
        for _, line in ipairs(help) do ns.Debug.Print(line) end
    end
end
