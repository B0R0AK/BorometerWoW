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
-- with a head band (title, count, fold button) like the minimap and the chat; each quest a row with
-- an edge in its difficulty colour (gold for the quest the arrow follows: selection carries gold),
-- a level plate, the title, its objectives with thin progress bars and a wash under the pointer.
-- Clicks: left opens the quest, Shift+left lets the arrow follow it, right untracks, a click on the
-- level plate folds the quest. Settings: background, level plate, title colour, progress bars,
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
    difficultyColor = true, collapsed = false, yieldToQuestie = true,
    -- Added 01.12.2026 (redesign):
    background = "card",     -- card | glass | none
    bgAlpha = 0.85,
    showLevel = true,        -- the level plate before the title
    progressBars = true,     -- thin bars under objectives with a count (3/8)
    hideFinished = false,    -- finished objectives left out
    onlyZone = false,        -- only quests on the current map
    sort = "watch",          -- watch (Blizzard's order) | level | distance
    combat = "show",         -- show | fade | hide
    combatAlpha = 0.35,
    folded = {},             -- [questID] = true: only the title
})

local function cfg() return ns.Config:Get("questtracker") end

local HEAD = 28   -- height of the head band
local PAD = 10    -- inner side padding

local frame, content, card, cardPlate, band, bandLine, head, countPill, countText, glyph
local rows, lines, bars, items = {}, {}, {}, {}
local pendingLayout = false
local inCombat = false

-- Pools ------------------------------------------------------------------------------------------
local function line(i)
    local f = lines[i]
    if not f then
        f = Theme:Text(content, nil, C.text, "label")
        f:SetJustifyH("LEFT")
        f:SetWordWrap(true)
        lines[i] = f
    end
    f:Show()
    return f
end

local function bar(i)
    local b = bars[i]
    if not b then
        b = CreateFrame("Frame", nil, content)
        b:SetHeight(3)
        b.track = b:CreateTexture(nil, "BACKGROUND")
        b.track:SetTexture(Theme.bar)
        b.track:SetAllPoints()
        b.fill = b:CreateTexture(nil, "ARTWORK")
        b.fill:SetTexture(Theme.bar)
        b.fill:SetPoint("TOPLEFT")
        b.fill:SetPoint("BOTTOMLEFT")
        bars[i] = b
    end
    b:Show()
    return b
end

local function questClick(self, button)
    local id = self.questID
    if not id then return end
    if button == "RightButton" then
        if C_QuestLog.RemoveQuestWatch then C_QuestLog.RemoveQuestWatch(id) end
    elseif IsShiftKeyDown() and C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
        C_SuperTrack.SetSuperTrackedQuestID(id)
    elseif type(QuestMapFrame_OpenToQuestDetails) == "function" then
        QuestMapFrame_OpenToQuestDetails(id)
    elseif type(ToggleQuestLog) == "function" then
        ToggleQuestLog()
    end
end

local function row(i)
    local r = rows[i]
    if not r then
        r = CreateFrame("Button", nil, content)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnClick", questClick)
        -- Wash under the pointer (--pick-wash), the edge on the left.
        r.wash = r:CreateTexture(nil, "BACKGROUND")
        r.wash:SetTexture(Theme.bar)
        r.wash:SetAllPoints()
        r.wash:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.07)
        r.wash:Hide()
        r.edge = r:CreateTexture(nil, "BORDER")
        r.edge:SetTexture(Theme.bar)
        r.edge:SetWidth(2)
        r.edge:SetPoint("TOPLEFT", 0, 0)
        r.edge:SetPoint("BOTTOMLEFT", 0, 0)
        -- Level plate: a click folds the quest.
        r.pill = CreateFrame("Button", nil, r)
        r.pill:SetSize(26, 16)
        r.pill.plate = Theme:Plate(r.pill, { radius = Theme.radius.control, fill = C.wellDeep, ring = C.hairStrong, keepRing = true })
        r.pill.text = Theme:Text(r.pill, nil, C.text, "labelBold")
        r.pill.text:SetPoint("CENTER", 0, 0)
        r.pill:SetScript("OnClick", function(self)
            local id = self:GetParent().questID
            if not id then return end
            local f = cfg().folded
            f[id] = not f[id] or nil
            M.Layout()
        end)
        r.title = Theme:Text(r, nil, C.text, "labelBold")
        r.title:SetJustifyH("LEFT")
        r.title:SetWordWrap(true)
        r:SetScript("OnEnter", function(self)
            self.wash:Show()
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(self.title:GetText() or "", 1, 1, 1, 1, true)
            GameTooltip:AddLine(L("Klick: Quest öffnen · Umschalt+Klick: Pfeil folgt ihr · Rechtsklick: nicht mehr verfolgen"),
                0.8, 0.8, 0.8, true)
            GameTooltip:AddLine(L("Klick auf die Stufe: einklappen"), 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function(self)
            self.wash:Hide()
            GameTooltip:Hide()
        end)
        rows[i] = r
    end
    r:Show()
    return r
end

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
local function difficulty(level)
    if not level or type(GetQuestDifficultyColor) ~= "function" then return C.text end
    local c = GetQuestDifficultyColor(level)
    return c and { c.r, c.g, c.b } or C.text
end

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
    for _, p in ipairs({ rows, lines, bars }) do for _, f in ipairs(p) do f:Hide() end end
    if not combat then for _, b in ipairs(items) do b:Hide() end end

    local list = quests()
    countText:SetText(("%d"):format(#list))
    countPill:SetWidth(math.max(20, (countText:GetStringWidth() or 8) + 12))
    glyph:SetText(o.collapsed and "+" or "–")
    paintCard()

    local y = -(HEAD + 6)
    local nr, nl, nb, ni = 0, 0, 0, 0
    local maxH = o.maxHeight
    local tracked = superTracked()
    if not o.collapsed then
        for _, q in ipairs(list) do
            if -y >= maxH then break end
            local id, info = q.id, q.info
            nr = nr + 1
            local r = row(nr)
            r.questID = id
            local top = y
            -- Level plate.
            local level = info.level
            local col = difficulty(level)
            local x = PAD
            if o.showLevel ~= false and level and level > 0 then
                r.pill:Show()
                r.pill:ClearAllPoints()
                r.pill:SetPoint("TOPLEFT", content, "TOPLEFT", x, y)
                r.pill.text:SetText(level)
                r.pill.text:SetTextColor(col[1], col[2], col[3])
                x = x + 26 + 6
            else
                r.pill:Hide()
            end
            -- Title.
            local t = r.title
            t:SetFont(Theme.bodyBold, o.titleSize, Theme:Flags(""))
            local tc = o.difficultyColor and col or C.text
            t:SetTextColor(tc[1], tc[2], tc[3])
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", content, "TOPLEFT", x, y - 1)
            t:SetWidth(width - x - PAD - 26)
            t:SetText(info.title or "")
            -- Quest item beside the title.
            local link, icon = nil, nil
            if type(GetQuestLogSpecialItemInfo) == "function" then
                link, icon = GetQuestLogSpecialItemInfo(q.index)
            end
            if link and not combat then
                ni = ni + 1
                local b = itemButton(ni)
                b.link = link
                b:SetAttribute("item", link)
                b.icon:SetTexture(icon)
                b:ClearAllPoints()
                local right, ftop = frame:GetRight(), frame:GetTop()
                if right and ftop then
                    b:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right - PAD + 2, ftop + y + 2)
                    b:SetAlpha(combatAlpha())
                    b:Show()
                end
                if type(GetQuestLogSpecialItemCooldown) == "function" then
                    local start, dur, enable = GetQuestLogSpecialItemCooldown(q.index)
                    if start and dur and enable and enable ~= 0 then b.cooldown:SetCooldown(start, dur) end
                end
            end
            y = y - math.max(16, (t:GetStringHeight() or o.titleSize)) - 4
            -- Objectives (not when folded).
            local ready = C_QuestLog.ReadyForTurnIn and C_QuestLog.ReadyForTurnIn(id)
            if not o.folded[id] then
                local lx = x
                if ready then
                    nl = nl + 1
                    local l = line(nl)
                    l:SetFont(Theme.bodyBold, o.lineSize, Theme:Flags(""))
                    l:SetTextColor(C.lite[1], C.lite[2], C.lite[3])
                    l:ClearAllPoints()
                    l:SetPoint("TOPLEFT", content, "TOPLEFT", lx, y)
                    l:SetWidth(width - lx - PAD)
                    l:SetText("✓ " .. L("Fertig – beim Questgeber abgeben"))
                    y = y - (l:GetStringHeight() or o.lineSize) - 3
                else
                    for _, obj in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
                        if obj.text and obj.text ~= "" and not (o.hideFinished and obj.finished) then
                            nl = nl + 1
                            local l = line(nl)
                            l:SetFont(Theme.body, o.lineSize, Theme:Flags(""))
                            local ink = obj.finished and C.dim or C.inkSoft
                            l:SetTextColor(ink[1], ink[2], ink[3])
                            l:ClearAllPoints()
                            l:SetPoint("TOPLEFT", content, "TOPLEFT", lx, y)
                            l:SetWidth(width - lx - PAD)
                            l:SetText((obj.finished and "✓ " or "") .. obj.text)
                            y = y - (l:GetStringHeight() or o.lineSize) - 2
                            -- Progress bar for counted objectives (3/8); finished ones need none.
                            local need, have = obj.numRequired, obj.numFulfilled
                            if o.progressBars ~= false and not obj.finished and type(need) == "number" and need > 1
                                and type(have) == "number" then
                                nb = nb + 1
                                local b = bar(nb)
                                b:ClearAllPoints()
                                b:SetPoint("TOPLEFT", content, "TOPLEFT", lx, y - 1)
                                local bw = width - lx - PAD
                                b:SetWidth(bw)
                                local w = C.wellDeep
                                b.track:SetVertexColor(w[1], w[2], w[3], 0.9)
                                -- A fill without a colour of its own is amber (DESIGN.md).
                                b.fill:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 1)
                                b.fill:SetWidth(math.max(1, bw * math.min(1, math.max(0, have / need))))
                                y = y - 6
                            end
                        end
                    end
                end
            end
            y = y - 8
            -- The row: from its top to here, full width; the edge in the difficulty colour, gold
            -- for the quest the arrow follows.
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", content, "TOPLEFT", 2, top + 3)
            r:SetPoint("RIGHT", content, "RIGHT", -2, 0)
            r:SetHeight(top - y - 2)
            local edge = (tracked == id) and C.gold or col
            r.edge:SetVertexColor(edge[1], edge[2], edge[3], (tracked == id) and 1 or 0.75)
            r.pill.plate:SetRing(tracked == id and C.gold or C.hairStrong)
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
    frame = CreateFrame("Frame", "BorometerQuestTracker", UIParent)
    frame:SetSize(cfg().width, HEAD)
    frame:SetClampedToScreen(true)
    -- The card behind everything, with the head band and its hairline.
    card = CreateFrame("Frame", nil, frame)
    card:SetAllPoints(frame)
    card:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    cardPlate = Theme:Plate(card, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hairStrong,
        keepRing = true, lit = true })
    band = card:CreateTexture(nil, "BORDER")
    band:SetTexture(Theme.bar)
    band:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 0.5)
    band:SetPoint("TOPLEFT", 2, -2)
    band:SetPoint("TOPRIGHT", -2, -2)
    band:SetHeight(HEAD - 2)
    bandLine = card:CreateTexture(nil, "ARTWORK")
    bandLine:SetTexture(Theme.bar)
    bandLine:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], C.hairStrong[4] or 1)
    Theme:PixelLine(bandLine, true)
    bandLine:SetPoint("TOPLEFT", band, "BOTTOMLEFT")
    bandLine:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT")
    content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT")
    content:SetSize(cfg().width, HEAD)
    head = Theme:Display(frame, "headline", C.text)
    head:SetPoint("LEFT", frame, "TOPLEFT", PAD, -HEAD / 2)
    head:SetText(L("Quests"))
    -- The count in a small well (a number: gold, Glut rule).
    countPill = CreateFrame("Frame", nil, frame)
    countPill:SetSize(22, 16)
    countPill:SetPoint("LEFT", head, "RIGHT", 8, 0)
    Theme:Plate(countPill, { radius = Theme.radius.control, fill = C.wellDeep, ring = C.hair, keepRing = true })
    countText = Theme:Text(countPill, nil, C.gold, "labelBold")
    countText:SetPoint("CENTER", 0, 0)
    -- Fold all: a small control.
    local toggle = CreateFrame("Button", nil, frame)
    toggle:SetSize(20, 20)
    toggle:SetPoint("RIGHT", frame, "TOPRIGHT", -6, -HEAD / 2)
    local tp = Theme:Plate(toggle, { radius = Theme.radius.control, grad = Theme.grad.lift2, ring = C.ctlEdge })
    glyph = Theme:Text(toggle, Theme.fs.lg, C.text, "label")
    glyph:SetPoint("CENTER", 0, 1)
    toggle:SetScript("OnClick", function()
        cfg().collapsed = not cfg().collapsed
        layout()
    end)
    toggle:SetScript("OnEnter", function() tp:SetFill(Theme.grad.lift3) tp:SetRing(C.ctlEdgeHi) end)
    toggle:SetScript("OnLeave", function() tp:SetFill(Theme.grad.lift2) tp:SetRing(C.ctlEdge) end)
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
