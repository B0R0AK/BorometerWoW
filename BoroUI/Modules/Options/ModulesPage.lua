local _, ns = ...
local L = ns.L

-- The page "Module" (key "modules"; redesign 02.12.2026 like the other groups, wish: "dass jeder
-- Button klar ist, was er macht"; before: "einzelne Module ausschalten, damit man andere Addons oder
-- Blizzards Standardfenster nutzen kann"). A module that is off does not start at the next login:
-- what it would replace stays Blizzard's (or another addon's). One row per module: its switch, one
-- sentence what it does, its state (waits for /reload, another addon takes over) and a button to
-- its settings. The rows stand in a card per group of the settings window; a filter narrows them;
-- "Neu laden" glows only while a change waits. The switch is the profile's module list
-- (Config:SetModuleEnabled, also /boro module <name> on|off).
local P = {}
ns.ModulesPage = P

-- name, label, sentence, page, area (the page key decides the group).
P.MODULES = {
    { "OwnFrames", "Einheitenfenster (BoroUI)", "Spieler, Ziel, Fokus, Gruppe, Raid und Boss als BoroUI-Fenster; aus: Blizzards Fenster", "ownframes" },
    { "CastBar", "Zauberleisten", "Zauberleisten an BoroUIs Einheitenfenstern", "ownframes", "cast" },
    { "PlayerAuras", "Buffs und Debuffs", "Eigene Fenster für deine Buffs und Debuffs; aus: Blizzards Buff-Leiste", "auras" },
    { "ActionBars", "Aktionsleisten", "BoroUIs Aktionsleisten; aus: Blizzards Leisten (oder Bartender, Dominos)", "actionbars" },
    { "DamageMeterSkin", "Damage-Meter-Skin", "Blizzards Damage Meter im BoroUI-Design", "meter" },
    { "MeterVisibility", "Damage Meter: Sichtbarkeit", "Meter ein- und ausblenden, Kopf erst bei Mausberührung", "meter", "general" },
    { "Minimap", "Minimap", "Form, Kopfleiste und Knöpfe der Minimap", "minimap" },
    { "MapExtras", "Weltkarte", "Dungeoneingänge und Wege in andere Gebiete auf der Karte", "worldmap" },
    { "QuestTracker", "Quest-Tracker", "BoroUIs Quest-Tracker; aus: Blizzards Tracker (oder Questie, Kaliel's Tracker)", "questtracker" },
    { "XPBar", "Erfahrungsbalken", "Eigener Balken für Erfahrung, Ruf und Ehre", "xpbar" },
    { "Skins", "Skins", "Blizzards Fenster und die anderer Addons im BoroUI-Look, auch Chat und Taschen", "windows" },
    { "Holders", "Blizzard-Rahmen", "Ort und Größe für Blizzards Leisten, Menüs, Buffs und Chat", "holders" },
    { "UnitFrames", "Skin für Blizzards Einheitenfenster", "Blizzards Spieler, Ziel und Fokus im BoroUI-Look, wenn BoroUIs eigene aus sind", "unitframes" },
    { "RaidControl", "Raid-Steuerung", "Blizzards Gruppen-Lasche am Rand als ein Knopf", "holders", "bars" },
    { "WindowMover", "Fenster verschieben", "Blizzards Fenster mit der Maus ziehen und ihren Ort merken", "tools", "move" },
    { "UIScale", "UI-Skalierung", "Skalierung der Oberfläche, auch unter Blizzards Grenze", "general" },
}
P.filter = ""      -- lower case
P.started = {}     -- module -> on at login (or when the page was first built)

local ROW = 46

-- The page a module's settings are on, and the addon that takes that page over, if any.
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
        if ns.Config:IsModuleEnabled(name) ~= on then return true end
    end
    return false
end

-- The rows of one group: switch, sentence, state, a button to the settings. Rows that do not match
-- the filter hide (DynHeight: the card follows on the next relayout).
local function moduleList(s, f, list, onChange)
    local UI, Theme, Cfg = ns.UI, ns.Theme, ns.Config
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
        local c = UI.Check(row, s.inner - 176, m[2], function() return Cfg:IsModuleEnabled(name) end,
            function(v) Cfg:SetModuleEnabled(name, v) end, onChange)
        c:SetPoint("TOPLEFT", 0, 0)
        c.Refresh0 = c.Refresh
        function c:Refresh()
            local note
            if Cfg:IsModuleEnabled(name) ~= P.started[name] then note = L("nach /reload")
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

function P.Build()
    local UI, Head, Theme, Cfg = ns.UI, ns.PageHead, ns.Theme, ns.Config
    local C = Theme.color
    local s, f = Head.Sheet({ page = "modules" })

    -- The modules that exist, grouped like the settings window (by the group of their page);
    -- modules this table does not know go to "Weitere".
    local byGroup, known = {}, {}
    for _, m in ipairs(P.MODULES) do
        if ns.modules[m[1]] then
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
            if P.started[m[1]] == nil then P.started[m[1]] = Cfg:IsModuleEnabled(m[1]) end
        end
    end

    -- Filter, state and the reload, without a card.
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
        -- "Neu laden" glows only when there is something to reload: the page's one hot button.
        local pending = P.Pending()
        reload:SetHot(pending)
        state:SetText(L(pending and "Änderungen warten auf /reload." or "Alles wirkt schon."))
    end
    s.custom(top, 36)
    s.note("Aus heißt: BoroUI lässt diesen Teil in Ruhe; es gilt Blizzards Standard oder ein anderes Addon. "
        .. "Ein- und Ausschalten wirkt nach dem Neuladen.")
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
            -- Every group's card starts open (the list is the page; the filter needs it seen).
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
    local done = Head.Finish(s, f, nil)
    local reveal = f.RevealObj
    function f.RevealObj(obj)
        P.ClearFilter()
        reveal(obj)
    end
    return done
end
