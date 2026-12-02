local _, ns = ...
local L = ns.L

-- Borometer's own quest tracker (wish 30.11.2026: own tracker, Blizzard's hidden). It lists the
-- watched quests (C_QuestLog watch list, Data.lua). Quest items get secure buttons (Items.lua):
-- created and placed out of combat only; while one shows in combat the rows keep their places
-- (frozenLayout), text updates go on. Blizzard's tracker is hidden while this one is on, except in
-- scenarios (Mode.lua); switch this one off to get Blizzard's back (after /reload). Since
-- 02.12.2026 world quests and bonus objectives have their own sections (Tasks.lua) and auto quests
-- their pop-up hints (Data.Popups). Quest data is not secret.
--
-- Redesign 01.12.2026 (wish: "sieht nicht gut aus", plus ways to personalise it): a BoroUI card
-- with a head band (title, count, fold button) like the minimap and the chat. Redesign 02.12.2026
-- (wish "Quest Tracker redesign"): clear rank order and air; the rows themselves are drawn by
-- Rows.lua (title in bright ink, objectives indented, counter on the right, a track under the
-- objective, state edge for selection and "ready to turn in"). Clicks and the right-click menu:
-- Clicks.lua. Files: Card.lua (frame and surface), Data.lua, Tasks.lua and Sections.lua (what is
-- shown), Rows.lua and Heads.lua (how), Items.lua (secure item buttons), Mode.lua (scenarios,
-- folding by itself, slow ticks). This file holds the settings, the layout and the events.
local M = ns:NewModule("QuestTracker")
ns.QuestTrackerModule = M
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("questtracker", {
    enabled = true, hideBlizzard = true,
    width = 270, maxHeight = 520,
    glass = true, glassAlpha = 0.5,          -- kept for old profiles; `background` decides now
    headSize = 15, titleSize = 13, lineSize = 12,
    -- difficultyColor: since 02.12.2026 the level plate's ink, the title stays bright ink.
    difficultyColor = true, collapsed = false, yieldToQuestie = true,
    -- Added 01.12.2026 (redesign):
    background = "card",     -- card | glass | head (only the head band has a plate) | none
    bgAlpha = 0.85,
    showLevel = true,        -- the level plate before the title
    progressBars = true,     -- thin tracks under objectives with a count (3/8)
    hideFinished = false,    -- finished objectives left out
    onlyZone = false,        -- only quests on the current map
    sort = "watch",          -- watch (Blizzard's order) | level | distance
    combat = "show",         -- show | fade | hide
    combatAlpha = 0.35,
    folded = {},             -- [questID] = true: only the title
    -- Added 02.12.2026 (redesign of the rows):
    density = "airy",        -- airy | compact: line heights and the gap between quests
    wrap = true,             -- long titles and objectives wrap; false: shortened, in full in the tooltip
    -- Added 02.12.2026 (gaps to Blizzard's tracker):
    keepBlizzardInScenario = true,  -- scenario, delve, Mythic+: Blizzard's tracker shows, BoroUI's steps aside
    showWorld = true,        -- section "Weltquests" (in the area and watched ones)
    showBonus = true,        -- section "Bonusziele" (task quests of the area)
    -- Added 02.12.2026 (comfort):
    group = "none",          -- none | campaign (campaigns first, with their chapter) | zone (quest log headers)
    sectionFolded = {},      -- [section key] = true: only the section's head
    showDistance = false,    -- distance to the quest, quiet at the right of the title
    autoUntrackDone = false, -- a finished quest leaves the watch list (once per quest)
    collapseInstance = false, collapsePvp = false, collapseBoss = false,  -- fold the tracker there by itself
    -- Font and outline (wish 02.12.2026): keys of Look:TextFontChoices and Look.OUTLINE_LIST, "all" =
    -- "Wie alle" (the text's own face, the look's outline). title*: quest titles and section heads,
    -- line*: objectives, counters and notes. The head "Quests" stays in Anton.
    titleFont = "all", titleEdge = "all", lineFont = "all", lineEdge = "all",
    wheelScroll = true,      -- the mouse wheel scrolls a list longer than the highest height (Scroll.lua)
    flashProgress = true,
    rewardTooltip = true,    -- rewards in the tooltip of a quest row (Rewards.lua)    -- an objective that made progress glows once (Glow.lua)
    ownScenario = false,     -- own block for scenario, delve, Mythic+ (Scenario.lua, Keystone.lua)
    -- Added 02.12.2026 ("Paket 3"): sections without quests (Extras.lua and its files).
    showAchievements = true, showRecipes = true, showCollections = true, showActivities = true,
})

local function cfg() return ns.Config:Get("questtracker") end

local Rows, Data, Items, Mode, Card = ns.QuestTrackerRows, ns.QuestTrackerData, ns.QuestTrackerItems,
    ns.QuestTrackerMode, ns.QuestTrackerCard
local Scroll = ns.QuestTrackerScroll
local HEAD = Card.HEAD

local ui, frame, content
local pendingLayout = false
local inCombat = false

local function superTracked()
    return C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID() or nil
end

-- Questie brings its own tracker; both on the screen lay over each other (tested 30.11.2026).
-- While Questie's tracker is switched on (its profile setting trackerEnabled), Borometer's steps
-- aside; Questie's tracker gets the Borometer look from Skins/Questie.lua.
local function questieOwns()
    if cfg().yieldToQuestie == false then return false end
    local q = rawget(_G, "Questie")
    local p = type(q) == "table" and type(q.db) == "table" and q.db.profile
    return type(p) == "table" and p.trackerEnabled == true
end
M.QuestieOwns = questieOwns

local function combatAlpha()
    local o = cfg()
    if not inCombat or o.combat == "show" then return 1 end
    if o.combat == "hide" then return 0 end
    return o.combatAlpha or 0.35
end

-- Sections, each { key, head, note, quests } (Sections.lua). Tests and later groupings may
-- replace this.
function M.Sections(list) return Data.Sections(cfg(), list) end

-- The quest item beside the title (Items.lua): a secure button, placed out of combat only.
local function itemOf(q, combat)
    if combat or q.kind ~= "quest" or type(GetQuestLogSpecialItemInfo) ~= "function" then return nil end
    return GetQuestLogSpecialItemInfo(q.index)
end

local ctx = {}

-- Paints quest q into row r; returns the row's height.
local function paint(r, q, o, hasItem)
    ctx.auto = Data.AutoComplete(q)
    ctx.ready = ctx.auto or (q.kind == "quest" and C_QuestLog.ReadyForTurnIn and C_QuestLog.ReadyForTurnIn(q.id)) or false
    ctx.item = hasItem
    if q.extra then
        ctx.objectives = q.objectives
    else
        ctx.objectives = (not ctx.ready and not o.folded[q.id]) and C_QuestLog.GetQuestObjectives(q.id) or nil
    end
    local h = Rows.Quest(r, q, o, ctx)
    -- "Aufleuchten bei Fortschritt" (Glow.lua): quests, world quests and bonus objectives.
    if ctx.objectives and not q.extra then ns.QuestTrackerGlow.Check(r, q.id, ctx.objectives, o.flashProgress ~= false) end
    return h
end

-- Layout -------------------------------------------------------------------------------------------
-- In combat with a quest item button on the screen the rows stay where they are (the buttons are
-- protected and cannot follow): every row is painted again in its place and clipped to its
-- height, a quest that left the log loses its row, new quests wait for the end of the fight.
-- Folding the tracker waits as well. Without a visible button the layout is free in combat too.
local function frozenLayout(o)
    for _, r in ipairs(Rows.rows) do
        if r:IsShown() and r.questID then
            local q = Data.Entry(0, r.questID, r.kind)
            q.sub = r.sub  -- recraft, collection type: part of what the entry is
            if Data.Refresh(q) then
                if o.showDistance and q.kind == "quest" then q.note = Data.DistText(Data.Distance(q.id)) end
                r:SetClipsChildren(true)
                paint(r, q, o, r.hasItem)
            else
                r:Hide()
            end
        end
    end
end

-- One layout's running state (no closure per layout: layouts follow every quest event).
local st = {}

-- Pop-up hints: "Quest fertig – klicken zum Abgeben", offered quests.
local function drawPopups(popups)
    for i, p in ipairs(popups) do
        local b, bh = Rows.Popup(i, content, p, st.o, st.width)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", content, "TOPLEFT", Rows.PAD, st.y)
        st.y = st.y - bh - st.d.questGap
    end
    return true
end

-- A section: its head and its entries, each above the visible part or past the highest height
-- left out (Scroll.lua).
local function drawSection(si, sec)
    local o, maxH = st.o, st.maxH
    local folded = sec.key and o.sectionFolded[sec.key] or false
    if sec.head and Scroll.Next(-st.y >= maxH) == "draw" then
        st.nh = st.nh + 1
        local h, hh = Rows.Head(st.nh, content, sec, o, st.width, folded)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, st.y)
        st.y = st.y - hh
    end
    for _, q in ipairs(folded and Rows.NONE or sec.quests) do
        if Scroll.Next(-st.y >= maxH) == "draw" then
            local y = st.y
            st.nr = st.nr + 1
            local r = Rows.Row(st.nr, content)
            r:SetClipsChildren(false)
            r.sec = si
            local link, icon = itemOf(q, st.combat)
            local h = paint(r, q, o, link ~= nil)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", content, "TOPLEFT", 2, y)
            r:SetPoint("RIGHT", content, "RIGHT", -2, 0)
            r:SetHeight(h)
            if link then
                local iy = y + r.titleTop - math.max(0, math.floor((r.titleLine - Items.SIZE) / 2))
                if Items.Place(st.ni + 1, frame, q, link, icon, -Rows.PAD, iy, combatAlpha()) then st.ni = st.ni + 1 end
            end
            -- Quests are further apart than objectives (the rhythm of the density).
            st.y = y - h - st.d.questGap
        end
    end
end

local requestLayout

local function layout()
    if not frame then return end
    local o = cfg()
    local combat = InCombatLockdown()
    -- Questie's tracker or (in a scenario) Blizzard's shows instead: BoroUI's steps aside.
    if questieOwns() or Mode.yielded then
        if frame:IsShown() then ns.Combat:Defer(frame.Hide, frame) end
        Mode.TimeTick(false)
        Mode.DistTick(false)
        ns.QuestTrackerKeystone.Hide()
        return
    end
    local width = o.width
    ctx.tracked = superTracked()
    ctx.width = width - 4
    if combat and Items.AnyShown() then
        Scroll.Freeze()
        frozenLayout(o)
        frame:SetAlpha(combatAlpha())
        pendingLayout = true
        return
    end
    frame:SetWidth(width)
    content:SetWidth(width)
    Rows.HideAll()

    local collapsed = Mode.Collapsed(o)
    local list = Data.Quests(o)
    local sections = M.Sections(list)
    local total = 0
    for _, sec in ipairs(sections) do total = total + #sec.quests end
    ui.count:SetText(("%d"):format(total))
    ui.glyph:SetText(collapsed and "+" or "–")
    Card.Paint(ui, o)

    local d = Rows.Density(o)
    st.o, st.d, st.width, st.combat, st.maxH = o, d, width, combat, o.maxHeight
    st.y, st.nr, st.nh, st.ni = -(HEAD + math.floor(d.questGap / 2) + 2), 0, 0, 0
    Scroll.Begin()
    local popups = Data.Popups()
    -- Order: the Mythic+ panel and the scenario section (top), the pop-up hints, then the rest.
    local hinted = false
    if not collapsed then
        st.y = ns.QuestTrackerKeystone.Place(content, o, width, st.y)
        for si, sec in ipairs(sections) do
            if not sec.top and not hinted then hinted = drawPopups(popups) end
            drawSection(si, sec)
        end
        if not hinted then drawPopups(popups) end
    else
        ns.QuestTrackerKeystone.Hide()
    end
    local y, ni = st.y, st.ni
    if not combat then Items.HideFrom(ni + 1) end
    local height = math.max(HEAD, -y + 2)
    frame:SetHeight(collapsed and HEAD or height)
    content:SetHeight(height)
    frame:SetShown(total > 0 or Data.watchCount > 0 or #popups > 0 or ns.QuestTrackerKeystone.shown)
    if Scroll.Finish(o, height, frame:IsShown() and not collapsed) then return layout() end
    frame:SetAlpha(combatAlpha())
    pendingLayout = combat
    local open = frame:IsShown() and not collapsed
    Mode.TimeTick(Data.timed and open, requestLayout)
    Mode.DistTick((o.sort == "distance" or o.showDistance) and open, Mode.DistanceTick)
    -- A place saved by the centre becomes the same place by the top edge (Mover:PinTop), once the
    -- tracker has its real height: from then on it grows and shrinks downward.
    if not combat and total > 0 then ns.Mover:PinTop("QuestTracker") end
end
M.Layout = layout

local scheduled = false
local function runLayout()
    scheduled = false
    -- "Fertige Quests automatisch entfernen" (the removal asks for the next layout itself).
    if cfg().autoUntrackDone then Data.AutoUntrack() end
    layout()
end
function requestLayout()
    if scheduled then return end
    scheduled = true
    C_Timer.After(0.1, runLayout)
end
M.Request = requestLayout

function M:Apply()
    if not frame then return end
    Card.Fonts(ui, cfg())
    layout()
end

-- Blizzard's tracker: hidden (also its Edit Mode box), except where it is wanted (Mode.lua: in
-- scenarios). OnShow hides it again out of combat (it holds secure item buttons, so not while
-- fighting).
local function hideBlizzard()
    local t = ObjectiveTrackerFrame
    if not t or not cfg().hideBlizzard then return end
    if not M.blizzHooked then
        M.blizzHooked = true
        t:HookScript("OnShow", function(self)
            if cfg().enabled and cfg().hideBlizzard and not Mode.Wanted() then ns.Combat:Defer(ns.HideBase, self) end
        end)
    end
    Mode.Sync()
end

local function build()
    Rows.onChange = requestLayout
    Rows.onFold = function(id)
        local f = cfg().folded
        f[id] = not f[id] or nil
        layout()
    end
    Rows.onSection = function(key)
        local f = cfg().sectionFolded
        f[key] = not f[key] or nil
        layout()
    end
    ui = Card.Build(cfg(), function()
        Mode.Toggle(cfg())
        layout()
    end)
    frame, content = ui.frame, ui.content
    Scroll.Attach(frame, layout)
    M.toggle, M.ui = ui.toggle, ui  -- tests
    ns.Mover:Register(frame, "QuestTracker", { "TOPRIGHT", "TOPRIGHT", -40, -260 }, "Quest-Tracker")
    -- The tracker's height changes with its quests: its place is kept by the top edge.
    ns.Mover:KeepTop("QuestTracker")
    -- Item buttons are placed absolutely; after a move or a new scale they follow on the next
    -- layout (through the throttle: a drag sets the point many times).
    hooksecurefunc(frame, "SetPoint", requestLayout)
    hooksecurefunc(frame, "SetScale", requestLayout)
    frame:HookScript("OnHide", function()
        if not InCombatLockdown() then Items.HideFrom(1) end
    end)
end

local EVENTS = { "QUEST_WATCH_LIST_CHANGED", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED",
    "QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD", "SUPER_TRACKING_CHANGED",
    -- "Nur Quests der aktuellen Zone": the sub zone and indoors count too.
    "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS" }

-- Combat: fade or hide. `on` comes with PLAYER_REGEN_DISABLED, which fires before the lockdown:
-- with "Ausblenden" the item buttons are hidden there (alpha 0 would leave them clickable), with
-- the other settings they only take the tracker's alpha. No protected call in combat.
local function setCombat(on)
    inCombat = on
    if not frame then return end
    local a = combatAlpha()
    frame:SetAlpha(a)
    if on and cfg().combat == "hide" and not InCombatLockdown() then
        Items.HideFrom(1)
    else
        Items.SetAlpha(a)
    end
end

function M:OnEnable()
    if frame or not cfg().enabled then return end
    build()
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, self, requestLayout) end
    ns.Events:Register("PLAYER_REGEN_ENABLED", self, function()
        setCombat(false)
        layout()  -- buttons hidden for the fight come back, a frozen layout catches up
    end)
    ns.Events:Register("PLAYER_REGEN_DISABLED", self, function() setCombat(true) end)
    ns.Events:Register("BAG_UPDATE_COOLDOWN", self, Items.Cooldowns)
    ns.QuestTrackerExtras.Enable(requestLayout)
    -- Auto-complete quests: the hint row (Data.Popups); gone with the quest.
    ns.Events:Register("QUEST_AUTOCOMPLETE", self, function(_, _, id)
        Data.AddPopup(id)
        requestLayout()
    end)
    ns.Events:Register("QUEST_REMOVED", Data, function(_, _, id) Data.Forget(id) end)
    ns.Events:Register("QUEST_TURNED_IN", Data, function(_, _, id) Data.Forget(id) end)
    Mode.Enable(layout)
    ns.Events:Register("ADDON_LOADED", self, function(_, _, addon)
        if addon == "Blizzard_ObjectiveTracker" then hideBlizzard() end
    end)
    hideBlizzard()
    self:Apply()
end

function M:IsActive() return frame ~= nil end
M._setCombat = setCombat  -- tests
function M.PendingLayout() return pendingLayout end

function M:OnDisable()
    ns.Debug.Print("QuestTracker: Ausschalten wirkt nach /reload.")
end

-- /boro perf (Core/Perf.lua): measured while the profiler runs, untouched otherwise.
ns.Perf:Site("Tracker", "Tracker-Layout", function() return layout end, function(fn) layout = fn end)
