local _, ns = ...
local L = ns.L

-- Borometer's own quest tracker (wish 30.11.2026: own tracker, Blizzard's hidden). It lists the
-- watched quests (C_QuestLog watch list). Quest items get secure buttons (SecureActionButtonTemplate,
-- type "item"): created and placed out of combat only; a layout change in combat waits for its end
-- (text updates do not). Blizzard's tracker (quests, achievements, scenarios, world quests) is
-- hidden while this one is on; switch it off to get Blizzard's back (after /reload). Quest data is
-- not secret.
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
})

local function cfg() return ns.Config:Get("questtracker") end

local HEAD = 28   -- height of the head band
local PAD = 10    -- inner side padding

local frame, content, card, cardPlate, band, bandLine, head, countText, glyph
local items = {}
local pendingLayout = false
local inCombat = false
local Rows = ns.QuestTrackerRows

-- Secure item buttons: only out of combat.
local function itemButton(i)
    local b = items[i]
    if not b then
        -- Parent UIParent, no anchor on the tracker: a protected child or anchor would make the
        -- tracker itself protected, and showing or resizing it in combat would be blocked.
        b = CreateFrame("Button", "BorometerQuestItem" .. i, UIParent, "SecureActionButtonTemplate")
        b:SetFrameStrata("MEDIUM")
        b:SetSize(22, 22)
        b:RegisterForClicks("AnyUp", "AnyDown")
        b:SetAttribute("type", "item")
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("TOPLEFT", 1, -1)
        b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, ring = C.hairStrong, keepRing = true, inset = -1 })
        b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
        b.cooldown:SetAllPoints(b.icon)
        b:SetScript("OnEnter", function(self)
            if self.link then
                GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                GameTooltip:SetHyperlink(self.link)
                GameTooltip:Show()
            end
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        items[i] = b
    end
    return b
end

-- Data -------------------------------------------------------------------------------------------
local function superTracked()
    return C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID() or nil
end

local function watched()
    local out = {}
    local n = C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetNumQuestWatches() or 0
    for i = 1, n do
        local id = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        if id then out[#out + 1] = id end
    end
    return out
end

-- The watched quests with their log info, filtered and sorted by the settings.
local function quests()
    local o, out = cfg(), {}
    for n, id in ipairs(watched()) do
        local index = C_QuestLog.GetLogIndexForQuestID(id)
        local info = index and C_QuestLog.GetInfo(index)
        if info and not (o.onlyZone and info.isOnMap == false) then
            local q = { id = id, index = index, info = info, order = n, level = info.level or 0 }
            if o.sort == "distance" and C_QuestLog.GetDistanceSqToQuest then
                q.dist = C_QuestLog.GetDistanceSqToQuest(id) or math.huge
            end
            out[#out + 1] = q
        end
    end
    if o.sort == "level" then
        table.sort(out, function(a, b) if a.level ~= b.level then return a.level < b.level end return a.order < b.order end)
    elseif o.sort == "distance" then
        table.sort(out, function(a, b)
            local da, db = a.dist or math.huge, b.dist or math.huge
            if da ~= db then return da < db end
            return a.order < b.order
        end)
    end
    return out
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

-- Sections: today one without a head (no grouping yet). A later grouping (zone, kind) returns
-- several, each { head = "text", quests = {...} }; the layout draws the heads.
local SINGLE, ONE = {}, {}
function M.Sections(list)
    SINGLE.head, SINGLE.quests = nil, list
    ONE[1] = SINGLE
    return ONE
end

-- The quest item beside the title: a secure button placed absolutely (out of combat only).
local function itemOf(q, combat)
    if combat or type(GetQuestLogSpecialItemInfo) ~= "function" then return nil end
    return GetQuestLogSpecialItemInfo(q.index)
end

local function placeItem(n, q, link, icon, rowTop, lineH)
    n = n + 1
    local b = itemButton(n)
    b.link = link
    b:SetAttribute("item", link)
    b.icon:SetTexture(icon)
    b:ClearAllPoints()
    local right, ftop = frame:GetRight(), frame:GetTop()
    if right and ftop then
        b:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right - Rows.PAD,
            ftop + rowTop - math.max(0, math.floor((lineH - Rows.ITEM) / 2)))
        b:SetAlpha(combatAlpha())
        b:Show()
    end
    if type(GetQuestLogSpecialItemCooldown) == "function" then
        local start, dur, enable = GetQuestLogSpecialItemCooldown(q.index)
        if start and dur and enable and enable ~= 0 then b.cooldown:SetCooldown(start, dur) end
    end
    return n
end

local ctx = {}

-- Layout -------------------------------------------------------------------------------------------
local function layout()
    if not frame then return end
    local o = cfg()
    local combat = InCombatLockdown()
    if questieOwns() then
        if frame:IsShown() then ns.Combat:Defer(frame.Hide, frame) end
        return
    end
    local width = o.width
    frame:SetWidth(width)
    content:SetWidth(width)
    Rows.HideAll()
    if not combat then for _, b in ipairs(items) do b:Hide() end end

    local list = quests()
    countText:SetText(("%d"):format(#list))
    glyph:SetText(o.collapsed and "+" or "–")
    paintCard()

    local d = Rows.Density(o)
    local y = -(HEAD + math.floor(d.questGap / 2) + 2)
    local nr, nh, ni = 0, 0, 0
    local maxH = o.maxHeight
    ctx.tracked = superTracked()
    ctx.width = width - 4
    if not o.collapsed then
        for _, sec in ipairs(M.Sections(list)) do
            if -y >= maxH then break end
            if sec.head then
                nh = nh + 1
                local h, hh = Rows.Head(nh, content, sec.head, o, width)
                h:ClearAllPoints()
                h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
                y = y - hh
            end
            for _, q in ipairs(sec.quests) do
                if -y >= maxH then break end
                nr = nr + 1
                local r = Rows.Row(nr, content)
                ctx.ready = C_QuestLog.ReadyForTurnIn and C_QuestLog.ReadyForTurnIn(q.id) or false
                local link, icon = itemOf(q, combat)
                ctx.item = link ~= nil
                ctx.objectives = (not ctx.ready and not o.folded[q.id]) and C_QuestLog.GetQuestObjectives(q.id) or nil
                local h = Rows.Quest(r, q, o, ctx)
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", content, "TOPLEFT", 2, y)
                r:SetPoint("RIGHT", content, "RIGHT", -2, 0)
                r:SetHeight(h)
                if link then ni = placeItem(ni, q, link, icon, y + r.titleTop, r.titleLine) end
                -- Quests are further apart than objectives (the rhythm of the density).
                y = y - h - d.questGap
            end
        end
    end
    local height = math.max(HEAD, -y + 2)
    frame:SetHeight(o.collapsed and HEAD or height)
    content:SetHeight(height)
    frame:SetShown(#list > 0 or #watched() > 0)
    frame:SetAlpha(combatAlpha())
    pendingLayout = combat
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

function M:Apply()
    if not frame then return end
    Theme:SetRole(head, "headline", C.text, cfg().headSize)
    Theme:SetRole(countText, "headline", C.dim, math.max(Theme.fs.micro, cfg().headSize - 2))
    layout()
end

-- Blizzard's tracker: hidden (also its Edit Mode box); OnShow hides it again out of combat
-- (it holds secure item buttons, so not while fighting).
local function hideBlizzard()
    local t = ObjectiveTrackerFrame
    if not t or not cfg().hideBlizzard then return end
    ns.Combat:Defer(t.Hide, t)
    if not M.blizzHooked then
        M.blizzHooked = true
        t:HookScript("OnShow", function(self)
            if cfg().enabled and cfg().hideBlizzard then ns.Combat:Defer(self.Hide, self) end
        end)
    end
end

local function build()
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
    -- Item buttons are placed absolutely; after a move they follow on the next layout.
    hooksecurefunc(frame, "SetPoint", function() if not InCombatLockdown() then C_Timer.After(0, layout) end end)
    frame:HookScript("OnHide", function()
        if not InCombatLockdown() then for _, b in ipairs(items) do b:Hide() end end
    end)
end

local EVENTS = { "QUEST_WATCH_LIST_CHANGED", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED",
    "QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD", "SUPER_TRACKING_CHANGED", "ZONE_CHANGED_NEW_AREA" }

-- Combat: fade or hide (alpha only: no protected frame is shown or hidden).
local function setCombat(on)
    inCombat = on
    if not frame then return end
    local a = combatAlpha()
    frame:SetAlpha(a)
    for _, b in ipairs(items) do b:SetAlpha(a) end
end

function M:OnEnable()
    if frame or not cfg().enabled then return end
    build()
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, self, requestLayout) end
    ns.Events:Register("PLAYER_REGEN_ENABLED", self, function()
        setCombat(false)
        if pendingLayout then layout() end
    end)
    ns.Events:Register("PLAYER_REGEN_DISABLED", self, function() setCombat(true) end)
    ns.Events:Register("ADDON_LOADED", self, function(_, _, addon)
        if addon == "Blizzard_ObjectiveTracker" then hideBlizzard() end
    end)
    hideBlizzard()
    self:Apply()
end

function M:IsActive() return frame ~= nil end
M._setCombat = setCombat  -- tests

function M:OnDisable()
    ns.Debug.Print("QuestTracker: Ausschalten wirkt nach /reload.")
end
