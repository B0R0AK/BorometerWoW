local _, ns = ...
local L = ns.L

-- Area "Module" of the page "Werkzeuge": a row per module with switch, state and a button to its
-- settings. A module that is off does not start at the next login. A name that is no module is a skin
-- (BoroUI's look for one Blizzard window) and is switched like one.
local P = {}
ns.ModulesPage = P

-- name, label, sentence, page, area.
P.MODULES = {
    { "OwnFrames", "Einheitenfenster (BoroUI)", "Spieler, Ziel, Fokus, Gruppe, Raid und Boss als BoroUI-Fenster; aus: Blizzards Fenster", "ownframes" },
    { "CastBar", "Zauberleisten", "Zauberleisten an BoroUIs Einheitenfenstern", "castbars" },
    { "PlayerAuras", "Buffs und Debuffs", "Eigene Fenster für deine Buffs und Debuffs; aus: Blizzards Buff-Leiste", "auras" },
    { "ActionBars", "Aktionsleisten anordnen", "BoroUI ordnet Blizzards Leisten an; aus: Blizzard ordnet sie, Knöpfe, Texte und Mikromenü behalten den BoroUI-Skin", "actionbars" },
    { "MicroMenu", "Mikromenü", "BoroUIs eigene Menüknöpfe; aus: Blizzards Mikromenü", "actionbars", "micro" },
    { "DamageMeterSkin", "Damage-Meter-Skin", "Blizzards Damage Meter mit BoroUI-Skin", "meter" },
    { "MeterVisibility", "Damage Meter: Sichtbarkeit", "Meter ein- und ausblenden, Kopf erst bei Mausberührung", "meter", "general" },
    { "Minimap", "Minimap", "Form, Kopfleiste und Knöpfe der Minimap", "minimap" },
    { "MapExtras", "Weltkarte", "Dungeoneingänge und Wege in andere Gebiete auf der Karte", "worldmap" },
    { "QuestTracker", "Quest-Tracker", "BoroUIs Quest-Tracker; aus: Blizzards Tracker (oder Questie, Kaliel's Tracker)", "questtracker" },
    { "XPBar", "Erfahrungsbalken", "Eigener Balken für Erfahrung, Ruf und Ehre", "xpbar" },
    { "Skins", "Skins", "Blizzards Fenster und die anderer Addons mit BoroUI-Skin, auch Chat und Taschen", "windows" },
    { "CharacterFrame", "Charakterfenster", "Ausrüstung, Werte, Ruf und Währungen; aus: Blizzards Fenster", "character" },
    { "Talents", "Talentfenster", "Talentbäume und Spezialisierung; aus: Blizzards Fenster", "character" },
    { "LootFrame", "Beutefenster", "BoroUIs eigenes Beutefenster; aus: Blizzards Fenster", "comfort" },
    { "Holders", "Blizzards Teile platzieren", "Platz und Größe für Blizzards Leisten, Menüs, Buffs und Chat", "move" },
    { "UnitFrames", "Skin für Blizzards Einheitenfenster", "Blizzards Spieler, Ziel und Fokus mit BoroUI-Skin, wenn BoroUIs eigene aus sind", "unitframes" },
    { "RaidControl", "Raid-Steuerung", "Gruppen-Steuerung als Knopf mit eigener Karte", "groupframes", "party" },
    { "WindowMover", "Fenster verschieben", "Blizzards Fenster mit der Maus ziehen und ihren Platz merken", "move" },
    { "UIScale", "UI-Skalierung", "Skalierung der Oberfläche, auch unter Blizzards Grenze", "general" },
}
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
    if not ns.modules[name] then return ns.Config:IsModuleEnabled("Skins") and ns.Skin:IsEnabled(name) end
    if not ns.Config:IsModuleEnabled(name) then return false end
    local k = P.FEATURES[name]
    local sec = k and ns.Config:Get(k[1])
    return not (type(sec) == "table" and sec[k[2]] == false)
end
function P.SetFeature(name, on)
    on = on and true or false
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

P.filter = ""      -- lower case
P.started = {}     -- module -> on at login (or when the page was first built)

local ROW = 46

-- A module's page and the addon that takes it over, if any.
local function takenBy(m)
    local p = ns.Settings.PageEntry and ns.Settings.PageEntry(m[4])
    local addon = p and ns.Settings.TakenBy and ns.Settings.TakenBy(p)
    return addon and ns.Settings.AddonTitle(addon) or nil
end

local function matches(m)
    local q = P.filter
    if q == "" then return true end
    for _, t in ipairs({ L(m[2]), L(m[3] or ""), m[1], takenBy(m) or "" }) do
        if t:lower():find(q, 1, true) then return true end
    end
    return false
end

-- Any switch differs from how the modules started.
function P.Pending()
    for name, on in pairs(P.started) do
        if P.FeatureOn(name) ~= on then return true end
    end
    return false
end

-- The rows of one group; rows that do not match the filter hide.
local function moduleList(s, f, list, onChange)
    local UI, Theme = ns.UI, ns.Theme
    local C = Theme.color
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(s.inner, ROW)
    local rows = {}
    for _, m in ipairs(list) do
        local name = m[1]
        local row = CreateFrame("Frame", nil, box)
        row:SetSize(s.inner, ROW)
        local open = UI.Button(row, "Einstellungen öffnen", 160, function() ns.Settings:Open(m[4], m[5]) end)
        open:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, -2)
        local c = UI.Check(row, s.inner - 176, m[2], function() return P.FeatureOn(name) end,
            function(v) P.SetFeature(name, v) end, onChange)
        c:SetPoint("TOPLEFT", 0, 0)
        c.Refresh0 = c.Refresh
        function c:Refresh()
            local note
            if P.FeatureOn(name) ~= P.started[name] then note = L("nach /reload")
            else
                local other = takenBy(m)
                if other then note = L("anderes Addon übernimmt: %s"):format(other) end
            end
            self.stateNote = note
            self:Refresh0(note)
        end
        local d = Theme:Text(row, nil, C.dimmer, "hint")
        d:SetPoint("TOPLEFT", 22, -24)
        d:SetPoint("RIGHT", open, "LEFT", -12, 0)
        d:SetJustifyH("LEFT")
        d:SetWordWrap(false)
        d:SetText(L(m[3] or ""))
        row.module, row.check, row.open, row.sentence = m, c, open, d
        rows[#rows + 1] = row
        s.search(m[2], c, m[3])
    end
    local none = Theme:Text(box, nil, C.dimmer, "hint")
    none:SetPoint("TOPLEFT", 0, -2)
    none:SetText(L("Kein Modul dieser Gruppe passt zum Filter."))
    local height = ROW
    function box.Filter()
        local n = 0
        for _, row in ipairs(rows) do
            local show = matches(row.module)
            row:SetShown(show)
            if show then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -n * ROW)
                n = n + 1
            end
        end
        none:SetShown(n == 0)
        height = n == 0 and 22 or n * ROW
        box:SetHeight(height)
        box.matches = n
    end
    function box:DynHeight() return height end
    function box:Refresh() for _, row in ipairs(rows) do row.check:Refresh() end end
    box.rows = rows  -- tests
    box.Filter()
    local full = height
    if P.filter ~= "" then
        local q = P.filter
        P.filter = ""
        box.Filter()
        full = height
        P.filter = q
        box.Filter()
    end
    return box, full
end

-- The switch of a module or skin on the page it belongs to, with the note that it waits for a reload.
function P.Switch(s, name, label)
    if not (ns.modules[name] or ns.Skin._byName(name)) then return end
    if P.started[name] == nil then P.started[name] = P.FeatureOn(name) end
    local c = s.check(label, function() return P.FeatureOn(name) end, function(v) P.SetFeature(name, v) end)
    c.Refresh0 = c.Refresh
    function c:Refresh() self:Refresh0(P.FeatureOn(name) ~= P.started[name] and L("nach /reload") or nil) end
    return c
end

-- Adds the cards to the sheet s of the page f.
function P.Sections(s, f)
    local UI, Theme, Cfg = ns.UI, ns.Theme, ns.Config
    local C = Theme.color

    -- Modules grouped like the settings window; unknown ones go to "Weitere".
    local byGroup, known = {}, {}
    for _, m in ipairs(P.MODULES) do
        if ns.modules[m[1]] or ns.Skin._byName(m[1]) then
            local p = ns.Settings.PageEntry(m[4])
            local g = p and p.group or "Weitere"
            byGroup[g] = byGroup[g] or {}
            table.insert(byGroup[g], m)
            known[m[1]] = true
        end
    end
    local rest = {}
    for name in pairs(ns.modules) do if not known[name] and name ~= "Dummy" then rest[#rest + 1] = name end end
    table.sort(rest)
    for _, name in ipairs(rest) do
        byGroup.Weitere = byGroup.Weitere or {}
        table.insert(byGroup.Weitere, { name, name, "", "modules" })
    end
    for _, list in pairs(byGroup) do
        for _, m in ipairs(list) do
            if P.started[m[1]] == nil then P.started[m[1]] = P.FeatureOn(m[1]) end
        end
    end

    -- Filter, state, reload.
    s.bare()
    local top = CreateFrame("Frame", nil, f)
    top:SetSize(ns.Settings.PAGE_W, 30)
    local filter = UI.Input(top, 260, "Module filtern")
    filter:SetPoint("LEFT", 0, 0)
    local reload = UI.Button(top, "Neu laden", 120, ReloadUI)
    reload:SetPoint("RIGHT", top, "RIGHT", 0, 0)
    local state = Theme:Text(top, nil, C.dimmer, "hint")
    state:SetPoint("RIGHT", reload, "LEFT", -12, 0)
    state:SetPoint("LEFT", filter, "RIGHT", 14, 0)
    state:SetJustifyH("RIGHT")
    function top:Refresh()
        -- Hot only while a change waits.
        local pending = P.Pending()
        reload:SetHot(pending)
        state:SetText(L(pending and "Änderungen warten auf /reload." or "Alles wirkt schon."))
    end
    s.custom(top, 36)
    s.note("Aus heißt: BoroUI lässt diesen Teil in Ruhe; es gilt Blizzards Standard oder ein anderes Addon. "
        .. "Ein- und Ausschalten wirkt nach /reload.")
    P.filterBox, P.reload, P.state = filter, reload, state  -- tests

    local lists = {}
    local function onChange() s.refresh() end
    local open = Cfg:Get("settingsopen").open
    local order = {}
    for _, g in ipairs(ns.Settings.GROUPS) do order[#order + 1] = g.name end
    order[#order + 1] = "Weitere"
    for _, g in ipairs(order) do
        local list = byGroup[g]
        if list then
            -- Every card starts open.
            if open[g] == nil then open[g] = true end
            s.section(g, nil)
            local box, full = moduleList(s, f, list, onChange)
            s.custom(box, full)
            lists[#lists + 1] = box
        end
    end
    P.lists = lists  -- tests

    local function apply()
        P.filter = (filter:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        for _, box in ipairs(lists) do box.Filter() end
        if f.Relayout then f.Relayout() end
    end
    filter:HookScript("OnTextChanged", apply)
    P.ClearFilter = function()
        if P.filter == "" then return end
        filter:SetText("")
        apply()
    end
end
