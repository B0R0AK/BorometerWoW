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
-- objective, state edge for selection and "ready to turn in"). Clicks: left opens the quest,
-- Shift+left lets the arrow follow it, right untracks, a click on the level plate folds the quest.
-- Settings: density, long lines (wrap or shorten), background, level plate, progress tracks,
-- finished objectives, only the current zone, sort order, behaviour in combat.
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
    background = "card",     -- card | glass | none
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
})

local function cfg() return ns.Config:Get("questtracker") end

local HEAD = 28   -- height of the head band
local PAD = 10    -- inner side padding

local frame, content, card, cardPlate, band, bandLine, head, countText, glyph
local pendingLayout = false
local inCombat = false
local Rows, Data, Items, Mode = ns.QuestTrackerRows, ns.QuestTrackerData, ns.QuestTrackerItems, ns.QuestTrackerMode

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

-- Look ---------------------------------------------------------------------------------------------
local function paintCard()
    local o = cfg()
    local bg = o.background or "card"
    card:SetShown(bg ~= "none")
    if bg == "glass" then
        cardPlate:SetFill(C.pitch, o.bgAlpha or 0.85)
        if cardPlate.lit then cardPlate.lit:Hide() end
    else
        cardPlate:SetFill(Theme.grad.lift1, o.bgAlpha or 0.85)
        if cardPlate.lit then cardPlate.lit:Show() end
    end
    band:SetShown(bg ~= "none")
end

local function combatAlpha()
    local o = cfg()
    if not inCombat or o.combat == "show" then return 1 end
    if o.combat == "hide" then return 0 end
    return o.combatAlpha or 0.35
end

-- Sections, each { head = "text" or nil, quests = {...} }: the watched quests without a head, then
-- "Weltquests" and "Bonusziele" (Tasks.lua) when there are any. The layout draws the heads.
local SECTIONS, QUESTS, WORLD, BONUS = {}, {}, {}, {}
function M.Sections(list)
    local o = cfg()
    local world, bonus = Data.Tasks(o)
    local n = 0
    if #list > 0 then
        n = n + 1
        QUESTS.head, QUESTS.quests = nil, list
        SECTIONS[n] = QUESTS
    end
    if #world > 0 then
        n = n + 1
        WORLD.head, WORLD.quests = L("Weltquests"), world
        SECTIONS[n] = WORLD
    end
    if #bonus > 0 then
        n = n + 1
        BONUS.head, BONUS.quests = L("Bonusziele"), bonus
        SECTIONS[n] = BONUS
    end
    for i = n + 1, #SECTIONS do SECTIONS[i] = nil end
    M.timed = #world > 0
    return SECTIONS
end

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
    ctx.objectives = (not ctx.ready and not o.folded[q.id]) and C_QuestLog.GetQuestObjectives(q.id) or nil
    return Rows.Quest(r, q, o, ctx)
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
            if Data.Refresh(q) then
                r:SetClipsChildren(true)
                paint(r, q, o, r.hasItem)
            else
                r:Hide()
            end
        end
    end
end

local function layout()
    if not frame then return end
    local o = cfg()
    local combat = InCombatLockdown()
    -- Questie's tracker or (in a scenario) Blizzard's shows instead: BoroUI's steps aside.
    if questieOwns() or Mode.yielded then
        if frame:IsShown() then ns.Combat:Defer(frame.Hide, frame) end
        Mode.TimeTick(false)
        return
    end
    local width = o.width
    ctx.tracked = superTracked()
    ctx.width = width - 4
    if combat and Items.AnyShown() then
        frozenLayout(o)
        frame:SetAlpha(combatAlpha())
        pendingLayout = true
        return
    end
    frame:SetWidth(width)
    content:SetWidth(width)
    Rows.HideAll()

    local list = Data.Quests(o)
    local sections = M.Sections(list)
    local total = 0
    for _, sec in ipairs(sections) do total = total + #sec.quests end
    countText:SetText(("%d"):format(total))
    glyph:SetText(o.collapsed and "+" or "–")
    paintCard()

    local d = Rows.Density(o)
    local y = -(HEAD + math.floor(d.questGap / 2) + 2)
    local nr, nh, ni, more = 0, 0, 0, 0
    local maxH = o.maxHeight
    local popups = Data.Popups()
    if not o.collapsed then
        -- Pop-up hints first: "Quest fertig – klicken zum Abgeben", offered quests.
        for i, p in ipairs(popups) do
            local b, bh = Rows.Popup(i, content, p, o, width)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", content, "TOPLEFT", Rows.PAD, y)
            y = y - bh - d.questGap
        end
        for _, sec in ipairs(sections) do
            if sec.head and -y < maxH then
                nh = nh + 1
                local h, hh = Rows.Head(nh, content, sec.head, o, width)
                h:ClearAllPoints()
                h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
                y = y - hh
            end
            for _, q in ipairs(sec.quests) do
                if -y >= maxH then
                    more = more + 1   -- the highest height is reached: counted, not drawn
                else
                    nr = nr + 1
                    local r = Rows.Row(nr, content)
                    r:SetClipsChildren(false)
                    local link, icon = itemOf(q, combat)
                    local h = paint(r, q, o, link ~= nil)
                    r:ClearAllPoints()
                    r:SetPoint("TOPLEFT", content, "TOPLEFT", 2, y)
                    r:SetPoint("RIGHT", content, "RIGHT", -2, 0)
                    r:SetHeight(h)
                    if link then
                        local iy = y + r.titleTop - math.max(0, math.floor((r.titleLine - Items.SIZE) / 2))
                        if Items.Place(ni + 1, frame, q, link, icon, -Rows.PAD, iy, combatAlpha()) then ni = ni + 1 end
                    end
                    -- Quests are further apart than objectives (the rhythm of the density).
                    y = y - h - d.questGap
                end
            end
        end
        if more > 0 then
            local n, nh2 = Rows.Note(1, content, L("+%d weitere"):format(more), o, width)
            n:ClearAllPoints()
            n:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
            y = y - nh2 - d.questGap
        end
    end
    if not combat then Items.HideFrom(ni + 1) end
    local height = math.max(HEAD, -y + 2)
    frame:SetHeight(o.collapsed and HEAD or height)
    content:SetHeight(height)
    frame:SetShown(total > 0 or Data.watchCount > 0 or #popups > 0)
    frame:SetAlpha(combatAlpha())
    pendingLayout = combat
    Mode.TimeTick(M.timed and frame:IsShown() and not o.collapsed, M.Request)
    -- A place saved by the centre becomes the same place by the top edge (Mover:PinTop), once the
    -- tracker has its real height: from then on it grows and shrinks downward.
    if not combat and total > 0 then ns.Mover:PinTop("QuestTracker") end
end
M.Layout = layout

local scheduled = false
local function requestLayout()
    if scheduled then return end
    scheduled = true
    C_Timer.After(0.1, function()
        scheduled = false
        layout()
    end)
end

M.Request = requestLayout

function M:Apply()
    if not frame then return end
    Theme:SetRole(head, "headline", C.text, cfg().headSize)
    Theme:SetRole(countText, "headline", C.dim, math.max(Theme.fs.micro, cfg().headSize - 2))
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
            if cfg().enabled and cfg().hideBlizzard and not Mode.Wanted() then ns.Combat:Defer(self.Hide, self) end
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
    frame = CreateFrame("Frame", "BorometerQuestTracker", UIParent)
    frame:SetSize(cfg().width, HEAD)
    frame:SetClampedToScreen(true)
    -- The card behind everything (lift-1, a quiet ring, the light edge on top).
    card = CreateFrame("Frame", nil, frame)
    card:SetAllPoints(frame)
    card:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    cardPlate = Theme:Plate(card, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hair,
        keepRing = true, lit = true })
    -- The head band: a pitch step in the card's own shape, clipped to the band's height (like the
    -- title bar of Skins/Window.lua), and a hairline under it.
    band = CreateFrame("Frame", nil, card)
    band:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    band:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    band:SetHeight(HEAD)
    band:SetClipsChildren(true)
    local inner = CreateFrame("Frame", nil, band)
    inner:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    inner:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    Theme:Plate(inner, { radius = Theme.radius.popover, fill = C.pitch, alpha = 0.45, ring = false, keepRing = true })
    bandLine = Theme:Hairline(band, band, "bottom", C.hair)
    bandLine:ClearAllPoints()
    bandLine:SetPoint("BOTTOMLEFT", band, "BOTTOMLEFT", 1, 0)
    bandLine:SetPoint("BOTTOMRIGHT", band, "BOTTOMRIGHT", -1, 0)
    content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT")
    content:SetSize(cfg().width, HEAD)
    head = Theme:Display(frame, "headline", C.text)
    head:SetPoint("LEFT", frame, "TOPLEFT", PAD, -HEAD / 2)
    head:SetText(L("Quests"))
    -- The count: a quiet number beside the title (not gold: it is no number that counts).
    countText = Theme:Display(frame, "headline", C.dim)
    countText:SetPoint("LEFT", head, "RIGHT", 7, 0)
    -- Fold all: a glyph that shows its plate only under the pointer.
    local toggle = CreateFrame("Button", nil, frame)
    toggle:SetSize(20, 20)
    toggle:SetPoint("RIGHT", frame, "TOPRIGHT", -6, -HEAD / 2)
    local tp = Theme:Plate(toggle, { radius = Theme.radius.control, grad = Theme.grad.lift3, ring = C.ctlEdgeHi })
    tp:SetShown(false)
    glyph = Theme:Text(toggle, Theme.fs.lg, C.inkSoft, "label")
    glyph:SetPoint("CENTER", 0, 1)
    toggle:SetScript("OnClick", function()
        cfg().collapsed = not cfg().collapsed
        layout()
    end)
    toggle:SetScript("OnEnter", function()
        tp:SetShown(true)
        glyph:SetTextColor(C.text[1], C.text[2], C.text[3])
    end)
    toggle:SetScript("OnLeave", function()
        tp:SetShown(false)
        glyph:SetTextColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3])
    end)
    M.toggle = toggle  -- tests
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
    -- Auto-complete quests: the hint row (Data.Popups); gone with the quest.
    ns.Events:Register("QUEST_AUTOCOMPLETE", self, function(_, _, id)
        Data.AddPopup(id)
        requestLayout()
    end)
    ns.Events:Register("QUEST_REMOVED", Data, function(_, _, id) Data.ForgetPopup(id) end)
    ns.Events:Register("QUEST_TURNED_IN", Data, function(_, _, id) Data.ForgetPopup(id) end)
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
