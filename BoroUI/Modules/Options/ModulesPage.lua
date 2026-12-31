local _, ns = ...
local L = ns.L

-- The parts of BoroUI and their switches; the overview shows a tile for each (OverviewPage.lua).
-- A module that is off does not start at the next login. A name that is no module is a skin
-- (BoroUI's look for one Blizzard window) and is switched like one.
local P = {}
ns.ModulesPage = P

-- name (false: no switch of its own), label, sentence, page, area.
P.MODULES = {
    { "OwnFrames", "Einheitenfenster", "Spieler, Ziel, Fokus, Gruppe, Raid und Boss als BoroUI-Fenster; aus: Blizzards Fenster", "ownframes" },
    { false, "Gruppe und Raid", "Gruppenfenster, Raidfenster je Raidgröße, ihre Auren und die Raid-Steuerung", "groupframes" },
    { "RaidControl", "Raid-Steuerung", "Gruppen-Steuerung als Knopf mit eigener Karte", "groupframes", "tab" },
    { "CastBar", "Zauberleisten", "Zauberleisten an BoroUIs Einheitenfenstern", "castbars" },
    { "PlayerAuras", "Buffs und Debuffs", "Eigene Fenster für deine Buffs und Debuffs; aus: Blizzards Buff-Leiste", "auras" },
    { "ActionBars", "Aktionsleisten", "BoroUI ordnet Blizzards Leisten an; aus: Blizzard ordnet sie, Knöpfe, Texte und Mikromenü behalten den BoroUI-Skin", "actionbars" },
    { "MicroMenu", "Mikromenü", "BoroUIs eigene Menüknöpfe; aus: Blizzards Mikromenü", "micromenu" },
    { "CooldownManager", "Abklingzeiten", "Blizzards Cooldown Manager: Symbole, Balken, Schrift", "cooldowns" },
    { "SwingTimer", "Swingtimer", "Blizzards Schlagbalken: Haupthand, Nebenhand, Distanz", "swing" },
    { "DamageMeterSkin", "Damage Meter", "Blizzards Damage Meter mit BoroUI-Skin", "meter" },
    { "MeterVisibility", "Meter-Sichtbarkeit", "Meter ein- und ausblenden, Kopf erst bei Mausberührung", "meter", "visibility" },
    { "FightReport", "Kampfbericht", "Deine Zahlen nach jedem Kampf: eine Karte und ein Verlauf je Gegner", "meter", "fight" },
    { "Nameplates", "Namensplaketten", "Eigene Plaketten über Gegnern in vier Designs; aus: Blizzards Plaketten", "nameplates" },
    { "XPBar", "Erfahrungsbalken", "Eigener Balken für Erfahrung, Ruf und Ehre", "xpbar" },
    { "UnitFrames", "Blizzard-Einheitenfenster", "Blizzards Spieler, Ziel und Fokus mit BoroUI-Skin, wenn BoroUIs eigene aus sind", "unitframes" },
    { "Minimap", "Minimap", "Form, Kopfleiste und Knöpfe der Minimap", "minimap" },
    { "MapExtras", "Weltkarte", "Dungeoneingänge und Wege in andere Gebiete auf der Karte", "worldmap" },
    { "QuestTracker", "Quest-Tracker", "BoroUIs Quest-Tracker; aus: Blizzards Tracker (oder Questie, Kaliel's Tracker)", "questtracker" },
    { "Skins", "Skins", "Blizzards Fenster und die anderer Addons mit BoroUI-Skin, auch Chat und Taschen", "windows" },
    { "Bags", "Taschen", "Rucksack und Taschen mit BoroUI-Skin", "windows", "blizzard" },
    { "CharacterFrame", "Charakterfenster", "Ausrüstung, Werte, Ruf und Währungen; aus: Blizzards Fenster", "character" },
    { "Talents", "Talentfenster", "Talentbäume und Spezialisierung; aus: Blizzards Fenster", "character" },
    { "Chat", "Chat", "Fläche, Schrift, Teile ein- und ausblenden, Eingabe", "chat" },
    { "Tooltips", "Tooltips", "Fläche, Schrift, Lebensbalken, Platz an der Maus oder an fester Stelle", "tooltips" },
    { "InfoBar", "Infoleiste", "Uhr, Gold, Taschen und mehr als kleine dunkle Kacheln an einem festen Platz", "hud", "info" },
    { "RestMode", "Ruhemodus", "Außerhalb des Kampfs werden BoroUIs Teile durchscheinend; nichts verschiebt sich", "comfort", "Ruhemodus" },
    { false, "Komfort", "Händler, Lehrer, Beute und Gespräch mit NPCs", "comfort" },
    { "LootFrame", "Beutefenster", "BoroUIs eigenes Beutefenster; aus: Blizzards Fenster", "comfort" },
    { "UIScale", "UI-Skalierung", "Skalierung der Oberfläche, auch unter Blizzards Grenze", "general" },
    { "Holders", "Blizzards Teile platzieren", "Platz und Größe für Blizzards Leisten, Menüs, Buffs und Chat", "general", "Blizzards Teile" },
    { "WindowMover", "Fenster verschieben", "Blizzards Fenster mit der Maus ziehen und ihren Platz merken", "general", "Fenster ziehen" },
}
-- Parts with only a switch in the settings, no module and no skin; they turn on and off at once.
local LIVE = { InfoBar = "infobar", RestMode = "restmode", Nameplates = "nameplates" }
-- Also a module that says so itself (M.live).
local function live(name) return LIVE[name] or ns.modules[name] and ns.modules[name].live end
-- Whether this client has the part.
function P.Known(name) return (LIVE[name] or ns.modules[name] or ns.Skin._byName(name)) and true or false end
-- Features with a module switch and a key of their own: both switches show one state, on
-- only when both are on. Off writes the key (no live disable); on writes both.
P.FEATURES = {
    OwnFrames = { "ownframes", "enabled" },
    PlayerAuras = { "playerauras", "enabled" },
    QuestTracker = { "questtracker", "enabled" },
    ActionBars = { "actionbars", "takeover" },
    RaidControl = { "raidcontrol", "enabled" },
}
function P.FeatureOn(name)
    if LIVE[name] then return ns.Config:Get(LIVE[name]).enabled == true end
    if not ns.modules[name] then return ns.Config:IsModuleEnabled("Skins") and ns.Skin:IsEnabled(name) end
    if not ns.Config:IsModuleEnabled(name) then return false end
    local k = P.FEATURES[name]
    local sec = k and ns.Config:Get(k[1])
    return not (type(sec) == "table" and sec[k[2]] == false)
end
function P.SetFeature(name, on)
    on = on and true or false
    if LIVE[name] then
        ns.Config:Get(LIVE[name]).enabled = on
        ns[name]:Apply()
        return
    end
    if not ns.modules[name] then
        ns.Skin:SetEnabled(name, on)
        if on then ns.Config:SetModuleEnabled("Skins", true) end
        return
    end
    local k = P.FEATURES[name]
    local sec = k and ns.Config:Get(k[1])
    if type(sec) == "table" then sec[k[2]] = on end
    if ns.Config:IsModuleEnabled(name) ~= on and (on or not sec) then ns.Config:SetModuleEnabled(name, on) end
end

P.started = {}     -- module or skin -> on at login
ns.Events:Register("PLAYER_LOGIN", P, function()
    for _, m in ipairs(P.MODULES) do
        local name = m[1]
        if name and not live(name) and P.started[name] == nil and P.Known(name) then P.started[name] = P.FeatureOn(name) end
    end
end)

-- The switch differs from how the part started: the change waits for a reload.
function P.Waits(name)
    return P.started[name] ~= nil and P.FeatureOn(name) ~= P.started[name]
end
function P.Pending()
    for name in pairs(P.started) do if P.Waits(name) then return true end end
    return false
end

-- The switch of a module or skin on the page it belongs to, with the note that it waits for a reload.
function P.Switch(s, name, label)
    if not P.Known(name) then return end
    if P.started[name] == nil and not live(name) then P.started[name] = P.FeatureOn(name) end
    local c = s.check(label, function() return P.FeatureOn(name) end, function(v) P.SetFeature(name, v) end)
    if live(name) then return c end
    s.reload()
    c.Refresh0 = c.Refresh
    function c:Refresh() self:Refresh0(P.Waits(name) and L("nach /reload") or nil) end
    return c
end
