local ns = BoroUI_NS
local L = ns.L

-- BoroUI's settings window: a sidebar with groups and their pages, a scrolling body. Pages are built
-- on first use.
local Settings = {}
ns.Settings = Settings
local Motion = ns.SettingsMotion
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius

-- Padding; the window's size is SettingsWindow.lua's. PAGE: width of the card that stands in for a
-- page (the gate). RAIL: width of the sidebar with its gap.
local PAGE, PAD = 666, 20
local RAIL, TITLE, STATUS, GAP, HEAD = 218, 38, 26, 8, 66
local frame, titleBox, title, hint, scroll, body, current
local navs, built = {}, {}

-- Pages: key, label, hint, builder (returns the page frame, a flat sheet of FlatSheet.lua).
local PAGES

-- Size, place and view of the window (SettingsWindow.lua), per profile.
ns.Config:Register("settingsopen", {})


-- Pages in groups; the keys are what slash commands and movers open. part: what the page sets up, when
-- that is not its module (ModulesPage.lua); while it is off the page's line in the sidebar says so.
-- under: the page has no line of its own but a tab at the page it names (FamilyTabs.lua), which stands before it.
-- nav: the family's name in the sidebar; tab: a name for the tab where the page's own is too long.
PAGES = {
    { header = "Start" },
    { "overview", "Übersicht", "Alle Teile von BoroUI mit Stand und Schalter, und was auf dich wartet",
        function() return ns.OverviewPage and ns.OverviewPage.Build() end },
    { "profiles", "Profile", "Profil je Charakter, wechseln, kopieren, Basisprofile, Import und Export",
        function() return ns.ProfilesPage and ns.ProfilesPage.Build() end,
        moved = { this = { "profiles", "Dieses Profil" }, others = { "profiles", "Wechseln und kopieren" },
            base = { "profiles", "Basisprofile" }, share = { "profiles", "Import und Export" } } },
    -- moved: areas that became sections or pages of their own; old links still find them.
    { "look", "Aussehen für alles", "Thema, Schriften, Akzentfarbe, Flächen und das Aussehen von Blizzards Fenstern",
        function() return ns.LookPage and ns.LookPage.Build() end, moved = { general = { "general" } } },
    { header = "Auf dem Bildschirm" },
    { "ownframes", "Spieler, Ziel, Fokus", "BoroUIs Einheitenfenster: Spieler, Ziel, Fokus, Begleiter, Boss",
        function() return ns.OwnFramesPage and ns.OwnFramesPage.Build() end,
        nav = "Einheitenfenster", module = "OwnFrames", addons = { "ElvUI", "ShadowedUnitFrames", "PitBull4", "UnhaltedUnitFrames" },
        -- gateLink: a page worth opening while the module is off.
        gateLink = { "Blizzards Fenster einstellen", "unitframes" },
        moved = { party = { "groupframes", "party" }, raid = { "groupframes", "raid" }, cast = { "castbars" } },
        areaOf = function(id) return ns.OwnFramesPage and ns.OwnFramesPage.AreaOf(id) end },
    { "castbars", "Zauberleisten", "Zauberleisten an BoroUIs Einheitenfenstern: zeigen, Platz und Aussehen",
        function() return ns.OwnFramesPage and ns.OwnFramesPage.BuildCast() end,
        under = "ownframes", module = "CastBar", addons = {},
        areaOf = function(id) return ns.OwnFramesPage and ns.OwnFramesPage.CastAreaOf(id) end },
    -- Blizzard's own unit frames. headSwitch: no gate when the module is off, the holders work anyway.
    { "unitframes", "Blizzard-Einheitenfenster", "Spieler, Ziel und Fokus von Blizzard, wenn BoroUIs eigene aus sind",
        function() return ns.UnitFrameOptions and ns.UnitFrameOptions.Build() end,
        module = "UnitFrames", headSwitch = true, under = "ownframes", addons = { "ElvUI", "ShadowedUnitFrames", "PitBull4", "UnhaltedUnitFrames" },
        areaOf = function(id) return ns.UnitFrameOptions and ns.UnitFrameOptions.AreaOf(id) end },
    { "groupframes", "Gruppe und Raid", "Gruppenfenster, Raidfenster je Raidgröße, ihre Auren und die Raid-Steuerung",
        function() return ns.OwnFramesPage and ns.OwnFramesPage.BuildGroup() end,
        module = "OwnFrames", addons = { "ElvUI", "ShadowedUnitFrames", "PitBull4", "UnhaltedUnitFrames" },
        areaOf = function(id) return ns.OwnFramesPage and ns.OwnFramesPage.AreaOf(id) end },
    { "actionbars", "Aktionsleisten", "Aussehen der Knöpfe, Texte, Raster, Sichtbarkeit",
        function() return ns.ActionBarsPage and ns.ActionBarsPage.Build() end,
        -- headSwitch: "Leisten von BoroUI anordnen" is the module's switch; the skin parts work without it.
        nav = "Leisten", module = "ActionBars", headSwitch = true, addons = { "Bartender4", "Dominos", "ElvUI" },
        moved = { special = { "actionbars", "buttons" }, micro = { "micromenu" } },
        areaOf = function(id) return ns.ActionBarsPage and ns.ActionBarsPage.AreaOf(id) end },
    -- headSwitch: the bag bar works without BoroUI's own menu.
    { "micromenu", "Mikromenü und Taschen", "BoroUIs Menüknöpfe und Blizzards Taschenleiste",
        function() return ns.MicroPage and ns.MicroPage.Build() end,
        under = "actionbars", module = "Skins", headSwitch = true, part = "MicroMenu", addons = {} },
    { "xpbar", "Erfahrungsbalken", "Balken, Text, Inhalt und Verhalten", function() return ns.XPBarOptions and ns.XPBarOptions:Frame() end,
        under = "actionbars", module = "XPBar", addons = {} },
    { "hud", "Infoleiste", "Gold, Taschen, Uhr und mehr in einer Leiste, die überall stehen kann",
        function() return ns.HudPage and ns.HudPage.Build() end, moved = { layout = { "general", "Layout-Vorlagen" }, rest = { "comfort", "Ruhemodus" } },
        under = "actionbars", part = "InfoBar",
        areaOf = function(id) return ns.HudPage and ns.HudPage.AreaOf(id) end },
    { "auras", "Buffs und Debuffs", "Eigene Fenster: Raster, Zeit, Sortierung, Filter",
        function() return ns.AurasPage and ns.AurasPage.Build() end,
        -- headSwitch: border and colours style Blizzard's icons as well.
        nav = "Auren und Abklingzeiten", module = "PlayerAuras", headSwitch = true, addons = { "ElvUI" }, areaOf = function(id) return ns.AurasPage and ns.AurasPage.AreaOf(id) end },
    { "cooldowns", "Abklingzeiten", "Blizzards Cooldown Manager: Symbole, Balken, Schrift",
        function() return ns.CooldownsPage and ns.CooldownsPage.Build() end, under = "auras", module = "Skins", part = "CooldownManager", addons = {},
        moved = { swing = { "swing" } } },
    -- hide: no tab where the client has no swing timer (it exists in WoW Forever only).
    { "swing", "Swingtimer", "Blizzards Schlagbalken: Haupthand, Nebenhand, Distanz",
        function() return ns.CooldownsPage and ns.CooldownsPage.BuildSwing() end, under = "auras", module = "Skins", part = "SwingTimer", addons = {},
        hide = function() return not (ns.SwingSkin and ns.SwingSkin.Available()) end },
    { "meter", "Damage Meter", "Darstellung des Blizzard-Meters, Fenster koppeln",
        function() return ns.MeterOptions and ns.MeterOptions:Frame() end ,
        module = "DamageMeterSkin", addons = {},
        areaOf = function(id) return ns.MeterOptions and ns.MeterOptions.AreaOf(id) end },
    { "minimap", "Minimap", "Form und Größe, Kopfleiste, Knöpfe, Infofelder, Zoom, Verhalten",
        function() return ns.MinimapOptions and ns.MinimapOptions:Frame() end,
        nav = "Karte und Quests", module = "Minimap", addons = { "SexyMap", "BasicMinimap", "ElvUI" },
        -- The module stands back for these addons; "Trotzdem anzeigen" starts it.
        takenBy = function() local m = ns:GetModule("Minimap") return m and m.OtherAddon and m.OtherAddon() end,
        anyway = function() local m = ns:GetModule("Minimap") if m and m.ShowBeside then m.ShowBeside() end end,
        areaOf = function(id) return ns.MinimapOptions and ns.MinimapOptions.AreaOf(id) end },
    { "worldmap", "Weltkarte", "Dungeon-Eingänge und Wege in andere Gebiete",
        function() return ns.WorldMapPage and ns.WorldMapPage.Build() end, under = "minimap", module = "MapExtras", addons = {} },
    { "questtracker", "Quest-Tracker", "Eigener Tracker und Blizzards Tracker",
        function() return ns.QuestTrackerPage and ns.QuestTrackerPage.Build() end,
        under = "minimap", module = "QuestTracker", addons = { "Questie", "!KalielsTracker", "KalielsTracker" },
        areaOf = function(id) return ns.QuestTrackerPage and ns.QuestTrackerPage.AreaOf(id) end },
    -- takenBy: BoroUI draws no plates beside another nameplate addon.
    { "nameplates", "Namensplaketten", "Plaketten über Gegnern: vier Designs, Texte, Ziel, Zauberleiste, Bedrohung",
        function() return ns.NameplatesPage and ns.NameplatesPage.Build() end, part = "Nameplates",
        takenBy = function() return ns.Nameplates.Other() end },
    { "chat", "Chat", "Fläche, Schrift, Teile ein- und ausblenden, Eingabe",
        function() return ns.ChatPage and ns.ChatPage.Build() end, nav = "Chat und Tooltips", module = "Skins", part = "Chat", addons = {},
        areaOf = function(id) return ns.ChatPage and ns.ChatPage.AreaOf(id) end },
    { "tooltips", "Tooltips", "Fläche, Schrift, Lebensbalken, Platz an der Maus oder an fester Stelle",
        function() return ns.TooltipsPage and ns.TooltipsPage.Build() end, under = "chat", module = "Skins", part = "Tooltips", addons = {},
        areaOf = function(id) return ns.TooltipsPage and ns.TooltipsPage.AreaOf(id) end },
    { header = "System" },
    { "windows", "Blizzards Fenster", "Blizzards Fenster und die anderer Addons mit BoroUI-Skin",
        function() return ns.WindowsPage and ns.WindowsPage.Build() end, module = "Skins", addons = {},
        moved = { look = { "look", "Blizzards Fenster" } } },
    { "character", "Charakter und Talente", "Charakterfenster, Betrachten-Fenster und Talentfenster",
        function() return ns.CharacterOptions and ns.CharacterOptions.Page() end, under = "windows", module = "Skins", addons = {} },
    -- No module gate: the helpers at merchants and NPCs have none.
    { "comfort", "Komfort", "Händler, Beute, Lehrer, Gespräch mit NPCs und der Ruhemodus",
        function() return ns.ComfortPage and ns.ComfortPage.Build() end },
    { "general", "Allgemein", "Skalierung, Sprache, Bearbeitungsmodus, Blizzards Teile, Befehle und Diagnose",
        function() return ns.GeneralPage and ns.GeneralPage.Build() end,
        areaOf = function(id) return id:find("^Holder_") and "Blizzards Teile" or "Bearbeitungsmodus" end },
}
-- The group of each page.
local GROUPS = {}
do
    local group
    for _, p in ipairs(PAGES) do
        if p.header then
            group = { name = p.header, icon = p.icon, pages = {} }
            GROUPS[#GROUPS + 1] = group
        else
            p.group = group.name
            group.pages[#group.pages + 1] = p
        end
    end
end
Settings.GROUPS = GROUPS  -- tests
Settings.PAGES = PAGES  -- tests

-- Old page keys that became an area or a section of another page; areas: where its areas went.
local ALIASES = {
    modules = { "overview" },           -- the list of modules became the overview's tiles
    skins = { "windows", "blizzard" },  -- the skin switches
    blizzard = { "micromenu" },  -- hidden Blizzard parts
    holders = { "micromenu" },   -- the page "Blizzard-Rahmen" was shared out (05.12.2026)
    move = { "general", "Bearbeitungsmodus" },
    tools = { "general", "Befehle", areas = { move = { "general", "Bearbeitungsmodus" }, modules = { "overview" } } },
    rest = { "comfort", "Ruhemodus" },
}
Settings.ALIASES = ALIASES
local function resolve(key, area)
    local a = key and ALIASES[key]
    if a and a.areas and a.areas[area] then return a.areas[area][1], a.areas[area][2], true end
    if a then return a[1], a[2] end
    -- An area that became a page of its own.
    for _, p in ipairs(PAGES) do
        local m = p[1] == key and p.moved and p.moved[area]
        if m then return m[1], m[2], true end
    end
    return key, nil
end
Settings.Resolve = resolve

local function page(key)
    key = resolve(key)
    for _, p in ipairs(PAGES) do if p[1] == key then return p end end
end
Settings.PageEntry = page

-- The area of a page that holds a mover's element.
function Settings.AreaOf(key, id)
    local p = page(key)
    local area = p and p.areaOf and type(id) == "string" and p.areaOf(id) or nil
    return area or select(2, resolve(key))
end

-- Builds a page on first use, hidden.
local function ensurePage(p)
    local f = built[p[1]]
    if f then return f end
    f = p[4]()
    if not f then return nil end
    f:SetPoint("TOPLEFT", 0, 0)
    built[p[1]], f.key = f, p[1]
    f:Hide()
    return f
end
Settings.EnsurePage = ensurePage

-- Gate: instead of a page a card says why (module off, another addon), with the way out.
local shownAnyway = {}
local function addonTitle(name)
    local t = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(name, "Title")
    t = type(t) == "string" and t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or name
    return t
end
Settings.AddonTitle = addonTitle
-- The addon that takes over a page, or nil.
function Settings.TakenBy(p)
    if p.takenBy then return p.takenBy() or nil end
    for _, a in ipairs(p.addons or {}) do
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(a) then
            -- Questie only takes over while its own tracker is on.
            local qt = ns.QuestTrackerModule
            if not (a == "Questie" and qt and qt.QuestieOwns and not qt.QuestieOwns()) then return a end
        end
    end
end
-- A module with a key of its own counts as on only with both (ModulesPage.FEATURES).
local function moduleOn(name)
    local MP = ns.ModulesPage
    if MP and MP.FeatureOn then return MP.FeatureOn(name) end
    return ns.Config:IsModuleEnabled(name)
end
local function setModule(name, on)
    local MP = ns.ModulesPage
    if MP and MP.SetFeature then return MP.SetFeature(name, on) end
    ns.Config:SetModuleEnabled(name, on)
end
-- Whether the part a page sets up is off.
local function partOff(p)
    local part = p.part or p.module
    return part ~= nil and not moduleOn(part)
end
-- Something changed that works only after a reload: a switch, the look, the language.
function Settings.Waits()
    return ns.ModulesPage.Pending() or ns.LookPage.Pending() or ns.GeneralPage.Pending()
end
local function gateReason(p)
    if shownAnyway[p[1]] then return nil end
    if p.module and not p.headSwitch and ns.modules[p.module] and not moduleOn(p.module) then
        return "off"
    end
    local a = Settings.TakenBy(p)
    if a then return "addon", a end
    return nil
end
Settings.GateReason = gateReason  -- tests
function Settings.Page(key) return built[(resolve(key))] end  -- tests

local gate
-- free: the page shows its free areas under the card. Returns the card's height.
local function showGate(p, reason, addon, free)
    if not gate then
        gate = CreateFrame("Frame", nil, body)
        gate:SetSize(PAGE, 200)
        Theme:Plate(gate, { radius = R.popover, grad = Theme.grad.lift2, ring = C.hair, keepRing = true, lit = true,
            section = true })
        gate.head = Theme:Text(gate, Theme.fs.md, C.text, "labelBold")
        gate.head:SetPoint("TOPLEFT", 16, -14)
        gate.text = Theme:Text(gate, nil, C.inkSoft, "body")
        gate.text:SetPoint("TOPLEFT", 16, -40)
        gate.text:SetWidth(PAGE - 32)
        gate.text:SetJustifyH("LEFT")
        gate.text:SetWordWrap(true)
        gate.a = ns.UI.Button(gate, "", 260, function() if gate.onA then gate.onA() end end)
        gate.b = ns.UI.Button(gate, "", 200, function() if gate.onB then gate.onB() end end)
        gate.link = ns.UI.Button(gate, "", 300, function() Settings:Open(gate.linkTo) end)
        built.__gate = gate
        Settings.gate = gate  -- tests
    end
    local label = L(p[2])
    if reason == "off" then
        gate.head:SetText(L("Modul aus"))
        gate.text:SetText(L("Das Modul „%s“ ist aus. BoroUI lässt diesen Teil in Ruhe; es gilt Blizzards Standard oder ein anderes Addon."):format(label))
        gate.a.label:SetText(L("Modul einschalten und neu laden"))
        gate.onA = function() setModule(p.module, true) ns.UI.AskReload() end
    else
        gate.head:SetText(L("Ein anderes Addon übernimmt"))
        gate.text:SetText(L("%s ist geladen und übernimmt „%s“. BoroUIs Einstellungen dafür sind ausgeblendet; stell es in %s ein. Damit sich nichts doppelt, kannst du BoroUIs Modul ausschalten."):format(addonTitle(addon), label, addonTitle(addon)))
        gate.a.label:SetText(L("BoroUI-Modul ausschalten und neu laden"))
        gate.onA = function() setModule(p.module, false) ns.UI.AskReload() end
    end
    if free then gate.text:SetText(gate.text:GetText() .. " " .. L("Was auch ohne BoroUIs Modul wirkt, steht darunter.")) end
    gate.b.label:SetText(L("Trotzdem anzeigen"))
    gate.onB = function()
        shownAnyway[p[1]] = true
        -- A module that stood back takes its part up again.
        if reason == "addon" and p.anyway then p.anyway() end
        Settings:Open(p[1])
    end
    local th = math.max(20, gate.text:GetStringHeight() or 20)
    gate.a:ClearAllPoints()
    gate.a:SetPoint("TOPLEFT", 16, -40 - th - 16)
    gate.b:ClearAllPoints()
    gate.b:SetPoint("LEFT", gate.a, "RIGHT", 8, 0)
    local gh = 40 + th + 16 + 24 + 16
    local to = p.gateLink
    gate.link:SetShown(to ~= nil)
    if to then
        gate.linkTo = to[2]
        gate.link.label:SetText(L(to[1]))
        gate.link:SetPoint("TOPLEFT", gate.a, "BOTTOMLEFT", 0, -8)
        gh = gh + 32
    end
    gate:SetHeight(gh)
    gate:SetPoint("TOPLEFT", 0, -2)
    gate:Show()
    body:SetHeight(gh + 10)
    Motion.Stop()
    scroll:SetVerticalScroll(0)
    return gh
end

-- The lines of the sidebar and the tabs.
local function eachLink(fn)
    for key, nav in pairs(navs) do fn(key, nav) end
    for key, tab in pairs(ns.FamilyTabs.tabs) do fn(key, tab) end
end

-- Their state: a part that is off or taken over by another addon in quiet ink.
local reloadButton  -- in the title bar
local function refreshNav()
    eachLink(function(key, b)
        local p = page(key)
        b.off = partOff(p)
        b.muted = b.off or gateReason(p) ~= nil
        b:Paint()
    end)
    -- Hot while a switch waits for the reload.
    if reloadButton then reloadButton:SetHot(Settings.Waits()) end
end

Settings.RefreshNav = refreshNav  -- after a switch in a page's head or on the overview

-- The dot at a page with changed settings, of the pages built so far (ChangedList.lua). A line of the
-- sidebar stands for its whole family, a tab only for its page.
function Settings.PaintCounts()
    local counts = ns.ChangedList.counts
    for _, tab in pairs(ns.FamilyTabs.tabs) do tab.changed = 0 end
    for _, nav in pairs(navs) do nav.changed = 0 end
    for _, p in ipairs(PAGES) do
        local n, nav, tab = counts[p[1]] or 0, navs[p.under or p[1]], ns.FamilyTabs.tabs[p[1]]
        if nav and not (p.hide and p.hide()) then nav.changed = nav.changed + n end
        if tab then tab.changed = n end
    end
    eachLink(function(_, b) b:Paint() end)
end

local layoutBar  -- below, with the sidebar
local flat  -- the open page; nil while the gate stands in its place
function Settings.Gated() return flat == nil end
function Settings.Body() return body end

-- Fits sidebar, head and page to the window's size and mode. sizing: the player is dragging its corner.
function Settings.Fit(sizing)
    if not frame then return end
    local Win = ns.SettingsWindow
    local small = Win.IsSmall()
    -- A page with a stage (DesignerPage.lua): it stands left, the page's rows right of it.
    local stage = not small and flat and flat.bench and flat.bench.On() and flat.bench or nil
    if Settings.stage and Settings.stage ~= stage then Settings.stage.Hide() end
    Settings.stage = stage
    Win.need = stage and stage.WIDTH or 0
    if not sizing then Win.Place(flat == nil) end
    Settings.PaintBar(small, flat == nil)
    if not small then layoutBar(Win.h) end
    local left, pad = small and GAP or RAIL, small and 12 or PAD
    Settings.surface:ClearAllPoints()
    Settings.surface:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -TITLE)
    Settings.surface:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -GAP, STATUS)
    local room = Win.w - left - GAP - pad * 2
    local tabsH = ns.FamilyTabs.Fit(room, pad, flat and 44 or HEAD)
    local headH, side, cut, under = HEAD + 12 + tabsH, 0, 0, 0  -- cut, under: what the stage takes left of the rows and over them
    title:SetShown(not flat)
    titleBox:SetShown(not flat)
    hint:SetShown(not flat)
    if flat then
        flat.head:ClearAllPoints()
        flat.head:SetPoint("TOPLEFT", Settings.surface, "TOPLEFT", pad, 0)
        headH = flat.head:Fit(room, small, tabsH)
        side = (small or stage) and 0 or flat.head.side
    end
    if stage then
        stage.Show(pad, headH, room - 8, Win.h - TITLE - STATUS - headH - 10)
        cut, under = room - 8 - stage.CARD, stage.HEAD
    end
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", Settings.surface, "TOPLEFT", pad + cut, -headH - under)
    scroll:SetPoint("BOTTOMRIGHT", Settings.surface, "BOTTOMRIGHT", -pad - 6 - side, 10)
    body:SetWidth(flat and room - 8 - side - cut or PAGE)
    if flat then flat.SetSheetWidth(room - 8 - side - cut, small) end
end

-- Scrolling, also for the rows and lists of a flat page.
function Settings.Scroll() return scroll and scroll:GetVerticalScroll() or 0 end
local function scrolled()
    local handler = scroll:GetScript("OnScrollRangeChanged")
    if handler then handler(scroll) end
    if flat and flat.onScroll then flat.onScroll() end
end
function Settings.Wheel(delta)
    if not scroll then return end
    Settings.wheelAt = GetTime()
    if flat then flat.marked = nil end
    -- Quick turns add up.
    Settings.ScrollTo((Motion.Goal() or Settings.Scroll()) - delta * 60)
end
-- y: from the top of the page; obj, if given, lights up.
function Settings.ScrollTo(y, obj)
    if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
    Motion.Scroll(scroll, math.max(0, math.min(scroll:GetVerticalScrollRange() or 0, y)), scrolled)
    if obj then Motion.Flash(body, obj) end
end
-- At once, for another page.
local function toTop()
    Motion.Stop()
    scroll:SetVerticalScroll(0)
end
local function showPage(key)
    if Settings.searchResults then Settings.searchResults:Hide() end
    local p = page(key) or PAGES[2]
    if current ~= p[1] then Motion.FadeIn(body) end
    current = p[1]
    for k, nav in pairs(navs) do nav.active = k == (p.under or current) end
    ns.FamilyTabs.Show(p)
    refreshNav()
    title:SetText(Theme.Upper(L(p[2])))
    hint:SetText(L(p[3]))
    if Settings.stage then Settings.stage.Hide() end  -- opened again it shows the whole frame
    Settings.stage = nil
    for _, f in pairs(built) do
        f:Hide()
        if f.flat then f.head:Hide() end  -- not the gate's card
    end
    flat = nil
    local reason, addon = gateReason(p)
    if reason then
        -- Areas that work without the module stay reachable under the card.
        local ok, f = pcall(ensurePage, p)
        f = ok and f and f.HasFree() and f or nil
        Settings.Fit()
        local gh = showGate(p, reason, addon, f ~= nil)
        if not f then return end
        f.SetGated(true)
        f.gateOffset = gh + 14
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", 0, -f.gateOffset)
        f:Show()
        if f.Refresh then f:Refresh() end
        body:SetHeight(math.max(1, (f:GetHeight() or 0) + f.gateOffset))
        return
    end
    local f = ensurePage(p)
    if not f then return end
    if f.gateOffset then
        f.SetGated(false)
        f.gateOffset = nil
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", 0, 0)
    end
    f:Show()
    flat = f
    f.marked = nil
    f.head:Show()
    Settings.Fit()
    if f.Refresh then f:Refresh() end
    if ns.SettingsWindow.Only() then f.Relayout() end  -- its rows may have changed since
    Settings:Relayout(f)
    toTop()
end

-- The open page's entry in PAGES.
function Settings.Current() return current and page(current) end

-- Values changed from outside the open page (Undo.lua): it shows them, or its gate.
function Settings.Follow()
    if not (frame and current) then return end
    refreshNav()
    if Settings.searchResults:IsShown() then Settings.searchResults:Refresh() end
    local f = built[current]
    if (gateReason(page(current)) ~= nil) ~= (gate ~= nil and gate:IsShown()) then showPage(current)
    elseif f and f.Refresh then f:Refresh() end
end

-- Search: the index is built once, on the first search (every page built hidden, labels
-- collected). SearchList.lua shows the hits. A hit opens page and section, scrolls and lights the item.
local index

local function buildIndex()
    index = {}
    for _, p in ipairs(PAGES) do
        -- Not a page this client does not have (the swing timer outside Forever).
        if not p.header and not (p.hide and p.hide()) then
            index[#index + 1] = { key = p[1], page = L(p[2]), text = L(p[2]), hint = L(p[3]), isPage = true }
            local ok, f = pcall(ensurePage, p)
            if ok and f then
                -- The same label in two areas is two hits; an area named like its first section is one.
                local seen, areaHit = {}, {}
                for _, it in ipairs(f.searchItems) do
                    local t = type(it.text) == "string" and it.text or nil
                    -- The full path: page › area › section, so labels of the same name can be told apart.
                    local where = it.areaLabel and (L(p[2]) .. " › " .. it.areaLabel) or L(p[2])
                    local sec = it.sec and it.sec.title
                    if sec and sec ~= t and sec ~= it.areaLabel then where = where .. " › " .. sec end
                    local id = t and (t .. "\0" .. where .. "\0" .. (it.sec and it.sec.key or ""))
                    local same = t and areaHit[t .. "\0" .. where]
                    if same and not same.obj then
                        same.obj = it.obj
                        same.hint = (same.hint or "") .. " " .. (it.hint or "")
                    elseif t and #t > 1 and not seen[id] then
                        seen[id] = true
                        local e = { key = p[1], page = where, text = t, hint = it.hint, obj = it.obj, area = it.areaKey,
                            f = f, sec = sec, part = it.part, only = it.only }
                        index[#index + 1] = e
                        if it.areaKey then areaHit[t .. "\0" .. where] = e end
                    end
                end
            end
        end
    end
    return index
end
Settings.BuildIndex = buildIndex  -- tests

-- Rows of the result list (SearchList.lua); more would pass the window's foot.
Settings.MAX_HITS = 12

-- Lower case; Lua's own lower leaves the German capitals Ä, Ö, Ü as they are.
local function low(text)
    return (text:lower():gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"))
end

-- Words that mean the same to a player, German and English. A search for one also finds the others.
local SAME = {
    { "modules", "module", "übersicht", "overview" }, { "loot", "beute", "plündern" }, { "itemlevel", "item level", "ilvl", "gegenstandsstufe" },
    { "bags", "bag", "taschen", "inventory", "inventar" },
    { "castbar", "cast bar", "zauberleiste" }, { "unitframes", "unit frames", "einheitenfenster" },
    { "raidframes", "raid frames", "raidfenster" }, { "partyframes", "party frames", "group frames", "gruppenfenster" },
    { "buffs", "debuffs", "auras", "auren" }, { "minimap", "minikarte" }, { "tooltip", "mouseover", "überfahren" },
    { "micromenu", "micro menu", "mikromenü" }, { "talents", "talente", "skill tree", "talentbaum" },
    { "durability", "haltbarkeit", "repair", "reparatur", "reparieren" },
    { "edit mode", "editmode", "bearbeitungsmodus", "verschiebemodus", "verschieben", "bewegen", "move" },
    { "font", "schrift", "schriftart" }, { "scale", "skalierung", "größe", "size" },
    { "profile", "profil", "import", "export" }, { "xp", "experience", "erfahrung", "erfahrungsbalken" },
    { "meter", "dps", "damage meter", "recount", "schadensmeter", "kampfbericht", "fight report" },
    { "action bars", "actionbars", "aktionsleisten" }, { "cooldowns", "cooldown", "abklingzeit" },
    { "keybinds", "hotkeys", "keybinding", "tastenbelegung", "tastenkürzel" },
    { "quests", "quest tracker", "questlog", "objectives" }, { "vendor", "merchant", "händler" },
    { "junk", "plunder", "grey items", "verkaufen" }, { "threat", "aggro", "bedrohung" },
    { "skin", "look", "aussehen", "theme", "design" }, { "color", "colour", "farbe" },
    { "character", "charakter", "paperdoll" }, { "stats", "werte", "wertespalte", "attribute" },
}

-- A search word and what else it may be called. Three letters or fewer count only as a whole word.
local function meanings(word)
    local out = { word }
    for _, group in ipairs(SAME) do
        local hit = false
        for _, w in ipairs(group) do hit = hit or w == word or #word > 3 and w:sub(1, #word) == word end
        -- Short ones ("xp") would be found inside other words.
        if hit then for _, w in ipairs(group) do if w ~= word and #w > 3 then out[#out + 1] = w end end end
    end
    return out
end

-- Hits: whole words first, then starts of words, then anywhere; pages before items.
-- Several words: each must stand in the label, its hint or the page's name ("chat schrift").
-- skip: how many hits to leave out, for the next part of a long list.
-- Second return: how many entries matched in all.
function Settings:Search(query, skip)
    query = low(query or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #query < 2 then return {}, 0 end
    if not index then buildIndex() end
    -- Per word its meanings; two words that are one name ("item level") stay together.
    local words = {}
    local whole = meanings(query)
    if #whole > 1 then words[1] = whole
    else for w in query:gmatch("%S+") do words[#words + 1] = meanings(w) end end
    local hits = {}
    for _, e in ipairs(index) do
        -- Lower case once per entry.
        if not e.low then
            e.low = low(e.text)
            e.hintLow = e.hint and low(e.hint) or ""
            e.pageLow = low(e.page or "")
        end
        local t = e.low
        -- The whole query in the label counts best; else every word somewhere.
        local pos = t:find(query, 1, true)
        local all, other = pos ~= nil, false
        if not all then
            all = true
            for _, list in ipairs(words) do
                local found = false
                for i, w in ipairs(list) do
                    local at = t:find(w, 1, true)
                    if at or e.hintLow:find(w, 1, true) or e.pageLow:find(w, 1, true) then
                        found, pos, other = true, pos or at, other or i > 1
                        break
                    end
                end
                if not found then all = false break end
            end
        end
        if all then
            local score = pos and (pos == 1 and 0 or (t:sub(pos - 1, pos - 1):match("[%s%-/(„]") and 1 or 2)) or 3
            if e.isPage then score = (score == 3 and 0 or score) - 0.5 end  -- its sentence says what it holds
            if other then score = score + 0.2 end  -- the player's own word comes first
            hits[#hits + 1] = { entry = e, score = score }
        end
    end
    table.sort(hits, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        return a.entry.text < b.entry.text
    end)
    local out = {}
    skip = skip or 0
    for i = skip + 1, math.min(skip + Settings.MAX_HITS, #hits) do out[#out + 1] = hits[i].entry end
    return out, #hits
end

-- Opens a hit.
function Settings:GoTo(e)
    if not e then return end
    self:Open(e.key, e.area)
    local f = built[e.key]
    if f and e.part then return f.bench.Reveal(e) end
    if not (f and e.obj) then return end
    f.RevealObj(e.obj)
    -- flatRow: its line in a table; one tile or line, not the whole block.
    local obj = e.obj.flatRow or f.CellOf(e.obj)
    if obj.full and not obj.isSub then obj = e.obj end
    local bt, ot = body:GetTop(), obj:GetTop()
    if bt and ot then Settings.ScrollTo(bt - ot - 40, obj) else Motion.Flash(body, obj) end
end

-- The grey dot of a page with changed settings.
function Settings.Dot(parent)
    local dot = parent:CreateTexture(nil, "ARTWORK")
    dot:SetTexture("Interface\\AddOns\\BoroUI\\Media\\micro-dot.tga")
    dot:SetSize(6, 6)
    dot:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 1)
    return dot
end
-- Tooltip of a line or a tab: name, off or taken over, number of changed settings. Nothing to say: none.
function Settings.StateTip(b, p, name)
    local addon = Settings.TakenBy(p)
    if b.changed == 0 and not b.off and not addon and not b.fs:IsTruncated() then return end
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:SetText(name)
    if b.off then Theme:TipLine(GameTooltip, L("aus"), true)
    elseif addon then Theme:TipLine(GameTooltip, L("%s übernimmt"):format(addonTitle(addon)), true) end
    if b.changed > 0 then Theme:TipLine(GameTooltip, L("%d geändert"):format(b.changed), true) end
    GameTooltip:Show()
end

-- Sidebar row of a page: sign, name, at the right a dot (it has changed settings) or "aus". It only
-- leads to the page; the switches are on the overview and in the page's head.
local NAV_W, NAV_H, NAV_MAX, GROUP_GAP = RAIL - GAP * 2 - 12, 19, 26, 12
local function navButton(parent, p)
    local name, b = L(p.nav or p[2]), CreateFrame("Button", nil, parent)
    b:SetWidth(NAV_W)
    -- The open page: a quiet gold field with a short stroke at its left.
    b.on = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = false })
    b.mark = b:CreateTexture(nil, "ARTWORK")
    b.mark:SetTexture(Theme.bar)
    b.mark:SetSize(3, NAV_H - 9)
    b.mark:SetPoint("LEFT", 0, 0)
    b.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    b.wash = Theme:Plate(b, { radius = R.control, fill = C.tintSoft, ring = false, base = 1 })
    b.sign = ns.Signs.New(b, ns.Signs.PAGES[p[1]])
    b.sign:SetPoint("LEFT", 7, 0)
    -- Wide enough for the longest name; a larger font may cut it, then the tooltip has it whole.
    b.fs = Theme:Text(b, nil, C.inkSoft, "label")
    b.fs:SetPoint("LEFT", 26, 0)
    b.fs:SetWidth(NAV_W - 26 - 30)
    b.fs:SetJustifyH("LEFT")
    b.fs:SetWordWrap(false)
    b.fs:SetText(name)
    b.dot = Settings.Dot(b)
    b.dot:SetPoint("RIGHT", -9, 0)
    b.state = Theme:Text(b, nil, C.dimmer, "hint")
    b.state:SetPoint("RIGHT", -8, 0)
    b.state:SetText(L("aus"))
    b.changed = 0
    function b:Paint()
        local ink = self.active and C.lite or (self.hover and C.inkHi or (self.muted and C.dimmer or C.inkSoft))
        self.on:SetShown(self.active and not Theme:Poster() or false)
        self.mark:SetShown(self.active and true or false)
        self.wash:SetShown(self.hover and not self.active or false)
        Theme:SetRole(self.fs, self.active and "labelBold" or "label", ink)
        self.sign:SetInk(ink)
        self.state:SetShown(self.off and true or false)
        self.dot:SetShown(self.changed > 0 and not self.off)
    end
    b:SetScript("OnEnter", function(self)
        self.hover = true
        self:Paint()
        Settings.StateTip(self, p, name)
    end)
    b:SetScript("OnLeave", function(self)
        self.hover = false
        self:Paint()
        GameTooltip:Hide()
    end)
    -- Back to the tab that was open last.
    b:SetScript("OnClick", function() showPage(ns.FamilyTabs.last[p[1]] or p[1]) end)
    b:Paint()
    return b
end

local function build()
    local UI = ns.UI
    frame = CreateFrame("Frame", "BorometerSettings", UIParent)
    frame:SetScale(ns.ElementScale and ns.ElementScale("settings") or 1)
    -- Above Edit Mode's panel and the move handles.
    frame:SetFrameStrata("FULLSCREEN")
    -- Not clamped: clamping held the scrolled content still at larger UI scales.
    frame:SetClampedToScreen(false)
    frame:EnableMouse(true)
    frame:Hide()
    frame:SetScript("OnHide", function()
        local OF = ns.OwnFramesModule
        if OF and OF.IsPreview and OF.IsPreview() then OF.SetPreview(false) end
    end)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BorometerSettings") end
    -- Ground: pitch.
    Theme:Plate(frame, { radius = R.surface, fill = C.pitch, ring = C.hairStrong, keepRing = true, lit = true,
        window = true })

    -- Size, place and dragging.
    ns.SettingsWindow.Setup(frame)
    ns.SettingsWindow.Place(false)

    -- Content surface.
    local surface = CreateFrame("Frame", nil, frame)
    surface:SetPoint("TOPLEFT", frame, "TOPLEFT", RAIL, -TITLE)
    surface:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -GAP, STATUS)
    surface:SetFrameLevel(frame:GetFrameLevel() + 1)
    Theme:Plate(surface, { radius = R.surface, grad = Theme.grad.lift1, ring = false })
    Settings.surface = surface

    -- `over` carries everything drawn above the surface; it takes no mouse.
    local over = CreateFrame("Frame", nil, frame)
    over:SetAllPoints(frame)
    over:SetFrameLevel(frame:GetFrameLevel() + 3)

    reloadButton = Settings.BuildBar(frame, over, Settings.BuildSearch, STATUS, TITLE)

    -- Surface head: page title and hint.
    titleBox = CreateFrame("Frame", nil, over)
    titleBox:SetAllPoints(surface)
    title = Theme:Display(titleBox, "section", C.text)
    Theme:SetRole(title, "section", C.text, Theme.fs.xl)
    title:SetPoint("TOPLEFT", surface, "TOPLEFT", PAD, -11)
    hint = Theme:Text(over, nil, C.dim, "hint")
    local poster = Theme:OwnHead(titleBox, surface, 42, title, PAD)
    hint:SetPoint("TOPLEFT", surface, "TOPLEFT", PAD, poster and -50 or -41)
    hint:SetPoint("RIGHT", surface, "RIGHT", -PAD, 0)
    hint:SetJustifyH("LEFT")

    -- Sidebar: every group with its pages as a list, set apart by room and a small heading.
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", GAP, -TITLE)
    bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", RAIL - GAP, STATUS)
    bar:SetFrameLevel(frame:GetFrameLevel() + 3)
    Theme:Plate(bar, { radius = R.surface, fill = Theme:Poster() and C.pitch or C.comb, ring = false })
    Settings.bar = bar
    local heads, lines = {}, #GROUPS
    for _, g in ipairs(GROUPS) do
        heads[g.name] = Theme:Text(bar, Theme.fs.micro, C.dimmer, "labelBold")
        heads[g.name]:SetText(Theme.Upper(L(g.name)))
        for _, p in ipairs(g.pages) do
            -- A page under another has a tab there instead.
            if not p.under and not (p.hide and p.hide()) then
                navs[p[1]], lines = navButton(bar, p), lines + 1
            end
        end
    end
    Settings.navHeads, Settings.navs = heads, navs  -- tests
    -- A higher window gives the lines more room.
    layoutBar = function(windowH)
        local room = windowH - TITLE - STATUS - 12 - (#GROUPS - 1) * GROUP_GAP
        local h, y = math.max(NAV_H, math.min(NAV_MAX, math.floor(room / lines))), -4
        for _, g in ipairs(GROUPS) do
            heads[g.name]:ClearAllPoints()
            heads[g.name]:SetPoint("LEFT", bar, "TOPLEFT", 13, y - h / 2)
            y = y - h
            for _, p in ipairs(g.pages) do
                local b = navs[p[1]]
                if b then
                    b:SetHeight(h)
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", bar, "TOPLEFT", 6, y)
                    y = y - h
                end
            end
            y = y - GROUP_GAP
        end
    end

    -- Scrolling body with a thin thumb.
    scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetFrameLevel(frame:GetFrameLevel() + 3)
    body = CreateFrame("Frame", nil, scroll)
    body:SetSize(PAGE, 1)
    body:SetClampedToScreen(false)
    scroll:SetScrollChild(body)
    scroll:EnableMouseWheel(true)
    local thumb = over:CreateTexture(nil, "ARTWORK")
    thumb:SetTexture(Theme.bar)
    thumb:SetWidth(3)
    local t = C.thumb
    thumb:SetVertexColor(t[1], t[2], t[3], 1)
    local function placeThumb()
        local range = scroll:GetVerticalScrollRange() or 0
        local view = scroll:GetHeight() or 1
        thumb:SetShown(range > 1)
        if range <= 1 then return end
        local hgt = math.max(30, view * view / (view + range))
        -- A page that got shorter: the scroll goes back into its range.
        local cur = scroll:GetVerticalScroll() or 0
        if cur > range then
            cur = range
            scroll:SetVerticalScroll(cur)
        end
        local pos = cur / range * (view - hgt)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 10, -pos)
        thumb:SetHeight(hgt)
    end
    scroll:SetScript("OnMouseWheel", function(_, delta) Settings.Wheel(delta) end)
    scroll:SetScript("OnScrollRangeChanged", placeThumb)
    thumb:Hide()
end

-- Opens a page; area: an area of it.
function Settings:Open(key, area)
    local alias, moved
    key, alias, moved = resolve(key, area)
    if moved then area = alias else area = area or alias end
    if not frame then build() end
    frame:Show()
    showPage(key or current or "overview")
    local f = area and built[current]
    if f then
        toTop()  -- first: the page may scroll on to a section
        f.SetArea(area)
        if not (f.spots[area] or f.places[area]) then f.ShowSection(area) end  -- ignored when the area is a window
    end
end

-- /boro <page> [area]: opens a page by its key, the area only if the page has it. An old key
-- (alias) opens the area it became.
function Settings.OpenPage(key, area)
    if type(key) ~= "string" or not page(key) then return false end
    if ALIASES[key] then
        Settings:Open(resolve(key, area))
        return true
    end
    local k, a, moved = resolve(key, area)
    if moved then key, area = k, a end
    Settings:Open(key)
    local f = built[current]
    if not (area and f) then return true end
    if moved then f.ShowSection(area) end
    if f.spots[area] or f.places[area] then
        f.SetArea(area)
    else
        for _, a in ipairs(f.areas) do
            if a.key == area then
                f.SetArea(area)
                toTop()
                break
            end
        end
    end
    return true
end

-- Page keys that /boro opens: all but those that are commands of their own.
function Settings.CommandKeys(taken)
    local out = {}
    for _, p in ipairs(PAGES) do
        if not p.header and not (taken and taken[p[1]]) then out[#out + 1] = p[1] end
    end
    return out
end

function Settings:Toggle(key)
    if frame and frame:IsShown() and (key == nil or resolve(key) == current) then
        frame:Hide()
        return
    end
    self:Open(key)
end

function Settings:IsShown() return frame and frame:IsShown() end

-- A page changed its height: the scroll body follows.
function Settings:Relayout(f)
    if not (body and f and built[current] == f) then return end
    body:SetHeight(math.max(1, Settings.stage and Settings.stage.Height() or (f:GetHeight() or 0) + (f.gateOffset or 0)))
end

-- /boro settings debug: scroll state of the open page.
function Settings:Report()
    local P = ns.Debug.Print
    if not frame then P("Einstellungen: nicht gebaut.") return end
    local f = current and built[current]
    P(L("Seite %s: Bereich %.0f, gescrollt %.0f, Ansicht %.0f, Inhalt %.0f"):format(tostring(current),
        scroll:GetVerticalScrollRange() or -1, scroll:GetVerticalScroll() or -1, scroll:GetHeight() or -1,
        body:GetHeight() or -1))
    P(L("  Fenster oben %.0f, Inhalt oben %.0f, Seite oben %s, geklemmt: Fenster %s, Seite %s, Skala %.3f"):format(
        frame:GetTop() or -1, body:GetTop() or -1, f and f:GetTop() and ("%.0f"):format(f:GetTop()) or "-",
        tostring((frame:IsClampedToScreen())), tostring((f and f:IsClampedToScreen())), UIParent:GetScale()))
end
