local _, ns = ...
local L = ns.L

-- BoroUI's own quest tracker: settings, layout and events. Blizzard's tracker is hidden while this
-- one is on, except in scenarios.
local M = ns:NewModule("QuestTracker")
ns.QuestTrackerModule = M
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("questtracker", {
    enabled = true, hideBlizzard = true,
    width = 270, maxHeight = 520,
    glass = true, glassAlpha = 0.5,          -- kept for old profiles; `background` decides now
    headSize = 15, titleSize = 13, lineSize = 12,
    difficultyColor = true, collapsed = false, yieldToQuestie = true,
    calm = true,             -- calm look: level without plate, no bullets, a finished quest is one line with a check
    doneLast = true,         -- quests ready to hand in stand together at the end ("Abgeben")
    titleColor = false,      -- the quest's title in its difficulty colour
    tagIcon = true,          -- symbol before the title of dungeon and raid quests, "+" at the level of group quests
    dividers = false,        -- hairline between the quests of a section
    background = "card",     -- card | glass | head (only the head band has a plate) | none
    bgAlpha = 0.85,
    showLevel = true,        -- the level plate before the title
    progressBars = false,    -- thin tracks under objectives with a count (3/8)
    hideFinished = true,     -- finished objectives left out
    onlyZone = false,        -- only quests on the current map
    sort = "watch",          -- watch (Blizzard's order) | level | distance
    combat = "show",         -- show | fade | hide
    combatAlpha = 0.35,
    folded = {},             -- [questID] = true: only the title
    style = "list",          -- list | focus (the next quest in full, the others one line each) | thread (no plate, a dot per quest)
    density = "airy",        -- airy | compact: line heights and the gap between quests
    wrap = true,             -- long titles and objectives wrap; false: shortened, in full in the tooltip
    keepBlizzardInScenario = true,  -- scenario, delve, Mythic+: Blizzard's tracker shows, BoroUI's steps aside
    showWorld = true,        -- section "Weltquests" (in the area and watched ones)
    showBonus = true,        -- section "Bonusziele" (task quests of the area)
    group = "none",          -- none | campaign (campaigns first, with their chapter) | zone (quest log headers)
    sectionFolded = {},      -- [section key] = true: only the section's head
    showDistance = false,    -- distance to the quest, quiet at the right of the title
    autoUntrackDone = false, -- a finished quest leaves the watch list (once per quest)
    collapseInstance = false, collapsePvp = false, collapseBoss = false,  -- fold the tracker there by itself
    -- Font and outline keys; "all" follows the look.
    titleFont = "all", titleEdge = "all", lineFont = "all", lineEdge = "all",
    wheelScroll = true,      -- the mouse wheel scrolls a list longer than the highest height (Scroll.lua)
    flashProgress = true,
    rewardTooltip = true,    -- rewards in the tooltip of a quest row (Rewards.lua)    -- an objective that made progress glows once (Glow.lua)
    ownScenario = false,     -- own block for scenario, delve, Mythic+ (Scenario.lua, Keystone.lua)
    -- Sections without quests.
    showAchievements = true, showRecipes = true, showCollections = true, showActivities = true,
})

local function cfg() return ns.Config:Get("questtracker") end

-- Profiles from before the calm look take its values once; every switch can be set back.
function M.Migrate()
    local o = cfg()
    if o.lookVersion == 2 then return end
    o.lookVersion = 2
    o.titleColor, o.dividers, o.progressBars, o.hideFinished = false, false, false, true
end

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

-- While Questie's tracker is on, BoroUI's steps aside.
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

-- Sections, each { key, head, note, quests }.
function M.Sections(list) return Data.Sections(cfg(), list) end

-- The quest item button beside the title.
local function itemOf(q, combat)
    if combat or q.kind ~= "quest" or type(GetQuestLogSpecialItemInfo) ~= "function" then return nil end
    return GetQuestLogSpecialItemInfo(q.index)
end

local ctx = {}

-- Paints quest q into row r; returns the height.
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
    -- Glow on progress.
    if ctx.objectives and not q.extra then ns.QuestTrackerGlow.Check(r, q.id, ctx.objectives, o.flashProgress ~= false) end
    return h
end

-- Look "Fokus": picks the next quest (the one the game's arrow points to, else the first that is
-- not ready to hand in) and puts it first, in a section of its own.
local focusSec = { quests = {} }
function M.Focus(o, sections)
    ctx.focus = nil
    if o.style ~= "focus" then return end
    local si, qi
    for s, sec in ipairs(sections) do
        for i, q in ipairs(sec.quests) do
            if not q.extra and q.kind == "quest" then
                if q.id == ctx.tracked then si, qi = s, i end
                -- A secret answer (hidden from addons in combat) counts as not ready.
                local ready = C_QuestLog.ReadyForTurnIn and C_QuestLog.ReadyForTurnIn(q.id)
                if not si and not (ns.IsPlain(ready) and ready) then si, qi = s, i end
            end
        end
        if si and sections[si].quests[qi].id == ctx.tracked then break end
    end
    if not si then return end
    local sec = sections[si]
    local q = table.remove(sec.quests, qi)
    if #sec.quests == 0 then table.remove(sections, si) end
    ctx.focus = q.id
    focusSec.quests[1] = q
    -- After the sections that always stand on top (scenario and the like).
    local at = 1
    while sections[at] and sections[at].top do at = at + 1 end
    table.insert(sections, at, focusSec)
end

-- Layout. Frozen in combat while an item button shows: rows are repainted in place, new quests wait.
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

-- Running state of one layout.
local st = {}

-- Pop-up hints.
local function drawPopups(popups)
    for i, p in ipairs(popups) do
        local b, bh = Rows.Popup(i, content, p, st.o, st.width)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", content, "TOPLEFT", Rows.PAD, st.y)
        st.y = st.y - bh - st.d.questGap
    end
    return true
end

-- A section: head and entries, minus what scrolling leaves out.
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
            r.ruled = st.ruleSec == si  -- not the first row of its section
            st.ruleSec = si
            r.sec = si
            local link, icon = itemOf(q, st.combat)
            -- A folded quest and a one-line quest (look "Fokus") have no room for it.
            if link and not q.extra and (o.folded[q.id] or (o.style == "focus" and ctx.focus ~= q.id)) then link, icon = nil, nil end
            local h = paint(r, q, o, link ~= nil)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", content, "TOPLEFT", 2, y)
            r:SetPoint("RIGHT", content, "RIGHT", -2, 0)
            r:SetHeight(h)
            if link then
                local iy = y + r.titleTop - r.titleLine - Rows.ITEM_GAP  -- under the title line
                if Items.Place(st.ni + 1, frame, q, link, icon, 2 + Rows.PAD, iy, combatAlpha()) then st.ni = st.ni + 1 end
            end
            -- Quests are further apart than objectives.
            st.y = y - h - st.d.questGap
        end
    end
end

local requestLayout

local function layout()
    if not frame then return end
    local o = cfg()
    local combat = InCombatLockdown()
    -- Questie's or Blizzard's tracker shows instead.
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
    M.Focus(o, sections)
    local total = 0
    for _, sec in ipairs(sections) do total = total + #sec.quests end
    ui.count:SetText(("%d"):format(total))
    ui.glyph:SetText(collapsed and "+" or "–")
    Card.Paint(ui, o)

    local d = Rows.Density(o)
    st.o, st.d, st.width, st.combat, st.maxH = o, d, width, combat, o.maxHeight
    st.y, st.nr, st.nh, st.ni = -(HEAD + math.floor(d.questGap / 2) + 2), 0, 0, 0
    st.ruleSec = nil
    Scroll.Begin()
    local popups = Data.Popups()
    -- Order: Mythic+ panel and scenario, pop-up hints, the rest.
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
    -- Pin the place by the top edge once the height is known.
    if not combat and total > 0 then ns.Mover:PinTop("QuestTracker") end
end
M.Layout = layout

local scheduled = false
local function runLayout()
    scheduled = false
    -- Auto-untrack finished quests.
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

-- Hides Blizzard's tracker again when the game shows it. In combat the game blocks hiding it
-- (combat lockdown), so it is made invisible at once and hidden after the fight.
local function hideAgain(t)
    ns.HideBase(t)
    t:SetAlpha(1)
end
local function hideBlizzard()
    local t = ObjectiveTrackerFrame
    if not t or not cfg().hideBlizzard then return end
    if not M.blizzHooked then
        M.blizzHooked = true
        t:HookScript("OnShow", function(self)
            if cfg().enabled and cfg().hideBlizzard and not Mode.Wanted() then
                if InCombatLockdown() then self:SetAlpha(0) end
                ns.Combat:Defer(hideAgain, self)
            end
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
    -- The place is kept by the top edge.
    ns.Mover:KeepTop("QuestTracker")
    -- Item buttons follow a move or a new scale on the next layout.
    hooksecurefunc(frame, "SetPoint", requestLayout)
    hooksecurefunc(frame, "SetScale", requestLayout)
    frame:HookScript("OnHide", function()
        if not InCombatLockdown() then Items.HideFrom(1) end
    end)
end

local EVENTS = { "QUEST_WATCH_LIST_CHANGED", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED",
    "QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD",
    -- Zone events for "only this zone".
    "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS" }

-- An invisible tracker takes no mouse: clicks and the wheel reach the world behind it.
-- Protected children (item buttons, locked in combat) are left alone.
local muted, unwheeled = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local function mouse(f, off)
    if InCombatLockdown() and f:IsProtected() then return end
    if off then
        if f:IsMouseEnabled() then muted[f] = true f:EnableMouse(false) end
        if f:IsMouseWheelEnabled() then unwheeled[f] = true f:EnableMouseWheel(false) end
    else
        if muted[f] then muted[f] = nil f:EnableMouse(true) end
        if unwheeled[f] then unwheeled[f] = nil f:EnableMouseWheel(true) end
    end
    for _, child in ipairs({ f:GetChildren() }) do
        if not child:IsProtected() then mouse(child, off) end
    end
end

-- Combat: fade or hide. Item buttons are hidden at PLAYER_REGEN_DISABLED, before the lockdown.
local function setCombat(on)
    inCombat = on
    if not frame then return end
    local a = combatAlpha()
    frame:SetAlpha(a)
    mouse(frame, a == 0)
    if on and cfg().combat == "hide" and not InCombatLockdown() then
        Items.HideFrom(1)
    else
        Items.SetAlpha(a)
    end
end

function M:OnEnable()
    if frame or not cfg().enabled then return end
    M.Migrate()
    build()
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, self, requestLayout) end
    -- Other addons set the game's arrow again and again: only a new quest under it is drawn.
    ns.Events:Register("SUPER_TRACKING_CHANGED", self, function()
        if superTracked() ~= ctx.tracked then requestLayout() end
    end)
    ns.Events:Register("PLAYER_REGEN_ENABLED", self, function()
        setCombat(false)
        layout()  -- buttons hidden for the fight come back, a frozen layout catches up
    end)
    ns.Events:Register("PLAYER_REGEN_DISABLED", self, function() setCombat(true) end)
    ns.Events:Register("BAG_UPDATE_COOLDOWN", self, Items.Cooldowns)
    ns.QuestTrackerExtras.Enable(requestLayout)
    -- Auto-complete quests: the hint row.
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

-- /boro perf: measured only while the profiler runs.
ns.Perf:Site("Tracker", "Tracker-Layout", function() return layout end, function(fn) layout = fn end)
