local _, ns = ...
local L = ns.L

-- Borometer's own quest tracker (wish 30.11.2026: own tracker, Blizzard's hidden). It lists the
-- watched quests (C_QuestLog watch list): title with level in the difficulty colour, objectives
-- with progress, "ready to turn in" when done. Left click opens the quest, right click untracks.
-- Quest items get secure buttons (SecureActionButtonTemplate, type "item"): created and placed
-- out of combat only; a layout change in combat waits for its end (text updates do not).
-- Blizzard's tracker (quests, achievements, scenarios, world quests) is hidden while this one is
-- on; switch it off to get Blizzard's back (after /reload). Quest data is not secret.
local M = ns:NewModule("QuestTracker")
ns.QuestTrackerModule = M
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("questtracker", {
    enabled = true, hideBlizzard = true,
    width = 270, maxHeight = 520,
    glass = true, glassAlpha = 0.5,
    headSize = 15, titleSize = 13, lineSize = 12,
    difficultyColor = true, collapsed = false, yieldToQuestie = true,
})

local function cfg() return ns.Config:Get("questtracker") end

local frame, content, head, headCount, glyph, glass
local titles, lines, items, clickers = {}, {}, {}, {}
local pendingLayout = false

-- Font strings and click areas are reused from simple pools.
local function fs(pool, i, role)
    local f = pool[i]
    if not f then
        f = Theme:Text(content, nil, C.text, role)
        f:SetJustifyH("LEFT")
        f:SetWordWrap(true)
        pool[i] = f
    end
    f:Show()
    return f
end

local function clicker(i)
    local b = clickers[i]
    if not b then
        b = CreateFrame("Button", nil, content)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(self, button)
            local id = self.questID
            if not id then return end
            if button == "RightButton" then
                if C_QuestLog.RemoveQuestWatch then C_QuestLog.RemoveQuestWatch(id) end
            elseif type(QuestMapFrame_OpenToQuestDetails) == "function" then
                QuestMapFrame_OpenToQuestDetails(id)
            elseif type(ToggleQuestLog) == "function" then
                ToggleQuestLog()
            end
        end)
        b:SetScript("OnEnter", function(self)
            if self.title then self.title:SetAlpha(0.8) end
        end)
        b:SetScript("OnLeave", function(self)
            if self.title then self.title:SetAlpha(1) end
        end)
        clickers[i] = b
    end
    b:Show()
    return b
end

-- Secure item buttons: only out of combat.
local function itemButton(i)
    local b = items[i]
    if not b then
        -- Parent UIParent, no anchor on the tracker: a protected child or anchor would make the
        -- tracker itself protected, and showing or resizing it in combat would be blocked.
        b = CreateFrame("Button", "BorometerQuestItem" .. i, UIParent, "SecureActionButtonTemplate")
        b:SetFrameStrata("MEDIUM")
        b:SetSize(24, 24)
        b:RegisterForClicks("AnyUp", "AnyDown")
        b:SetAttribute("type", "item")
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("TOPLEFT", 1, -1)
        b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1 })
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

local function difficulty(level)
    if not cfg().difficultyColor or not level or type(GetQuestDifficultyColor) ~= "function" then return C.text end
    local c = GetQuestDifficultyColor(level)
    return c and { c.r, c.g, c.b } or C.text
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

-- Builds the list. Item buttons move only out of combat (else the layout is redone after combat).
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
    for _, p in ipairs({ titles, lines, clickers }) do for _, f in ipairs(p) do f:Hide() end end
    if not combat then for _, b in ipairs(items) do b:Hide() end end

    local ids = watched()
    headCount:SetText(("%d"):format(#ids))
    glyph:SetText(o.collapsed and "+" or "–")
    local y = -30
    local nt, nl, ni = 0, 0, 0
    local maxH = o.maxHeight
    if not o.collapsed then
        for _, id in ipairs(ids) do
            local index = C_QuestLog.GetLogIndexForQuestID(id)
            local info = index and C_QuestLog.GetInfo(index)
            if info and -y < maxH then
                nt = nt + 1
                local t = fs(titles, nt, "labelBold")
                t:SetFont(Theme.bodyBold, o.titleSize, Theme:Flags(""))
                local level = info.level
                local col = difficulty(level)
                t:SetTextColor(col[1], col[2], col[3])
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", content, "TOPLEFT", 8, y)
                t:SetWidth(width - 44)
                t:SetText(level and level > 0 and ("[%d] %s"):format(level, info.title or "") or (info.title or ""))
                local c = clicker(nt)
                c.questID, c.title = id, t
                c:ClearAllPoints()
                c:SetPoint("TOPLEFT", t, "TOPLEFT", -4, 2)
                c:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 4, -2)
                -- Quest item beside the title.
                local link, icon = nil, nil
                if type(GetQuestLogSpecialItemInfo) == "function" then
                    link, icon = GetQuestLogSpecialItemInfo(index)
                end
                if link and not combat then
                    ni = ni + 1
                    local b = itemButton(ni)
                    b.link = link
                    b:SetAttribute("item", link)
                    b.icon:SetTexture(icon)
                    b:ClearAllPoints()
                    local right, top = frame:GetRight(), frame:GetTop()
                    if right and top then
                        b:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right - 6, top + y + 2)
                        b:Show()
                    end
                    if type(GetQuestLogSpecialItemCooldown) == "function" then
                        local start, dur, enable = GetQuestLogSpecialItemCooldown(index)
                        if start and dur and enable and enable ~= 0 then b.cooldown:SetCooldown(start, dur) end
                    end
                end
                y = y - (t:GetStringHeight() or o.titleSize) - 3
                local ready = C_QuestLog.ReadyForTurnIn and C_QuestLog.ReadyForTurnIn(id)
                if ready then
                    nl = nl + 1
                    local l = fs(lines, nl, "label")
                    l:SetFont(Theme.body, o.lineSize, Theme:Flags(""))
                    l:SetTextColor(C.lite[1], C.lite[2], C.lite[3])
                    l:ClearAllPoints()
                    l:SetPoint("TOPLEFT", content, "TOPLEFT", 16, y)
                    l:SetWidth(width - 30)
                    l:SetText(L("Fertig – beim Questgeber abgeben"))
                    y = y - (l:GetStringHeight() or o.lineSize) - 2
                else
                    for _, obj in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
                        if obj.text and obj.text ~= "" then
                            nl = nl + 1
                            local l = fs(lines, nl, "label")
                            l:SetFont(Theme.body, o.lineSize, Theme:Flags(""))
                            local ink = obj.finished and C.dim or C.inkSoft
                            l:SetTextColor(ink[1], ink[2], ink[3])
                            l:ClearAllPoints()
                            l:SetPoint("TOPLEFT", content, "TOPLEFT", 16, y)
                            l:SetWidth(width - 30)
                            l:SetText((obj.finished and "✓ " or "– ") .. obj.text)
                            y = y - (l:GetStringHeight() or o.lineSize) - 2
                        end
                    end
                end
                y = y - 8
            end
        end
    end
    local height = math.max(30, -y + 4)
    frame:SetHeight(o.collapsed and 30 or height)
    content:SetHeight(height)
    if glass then
        glass:SetShown(o.glass and (#ids > 0 or not o.collapsed))
        glass.plate:SetFill(C.pitch, o.glassAlpha)
    end
    frame:SetShown(#ids > 0)
    pendingLayout = combat
end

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
    frame:SetSize(cfg().width, 30)
    frame:SetClampedToScreen(true)
    glass = CreateFrame("Frame", nil, frame)
    glass:SetPoint("TOPLEFT", -4, 4)
    glass:SetPoint("BOTTOMRIGHT", 4, -4)
    glass:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    glass.plate = Theme:Plate(glass, { radius = Theme.radius.popover, fill = C.pitch, alpha = cfg().glassAlpha, ring = C.hair })
    content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT")
    content:SetSize(cfg().width, 30)
    head = Theme:Display(frame, "headline", C.text)
    head:SetPoint("TOPLEFT", 8, -7)
    head:SetText(L("Quests"))
    headCount = Theme:Text(frame, nil, C.dim, "hint")
    headCount:SetPoint("LEFT", head, "RIGHT", 6, 0)
    local toggle = CreateFrame("Button", nil, frame)
    toggle:SetSize(22, 22)
    toggle:SetPoint("TOPRIGHT", -4, -4)
    glyph = Theme:Text(toggle, Theme.fs.lg, C.dim, "label")
    glyph:SetPoint("CENTER", 0, 1)
    toggle:SetScript("OnClick", function()
        cfg().collapsed = not cfg().collapsed
        layout()
    end)
    toggle:SetScript("OnEnter", function() glyph:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3]) end)
    toggle:SetScript("OnLeave", function() glyph:SetTextColor(C.dim[1], C.dim[2], C.dim[3]) end)
    local rule = frame:CreateTexture(nil, "BORDER")
    rule:SetTexture(Theme.bar)
    rule:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], C.hairStrong[4])
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 8, -26)
    rule:SetPoint("TOPRIGHT", -8, -26)
    ns.Mover:Register(frame, "QuestTracker", { "TOPRIGHT", "TOPRIGHT", -40, -260 }, "Quest-Tracker")
    -- Item buttons are placed absolutely; after a move they follow on the next layout.
    hooksecurefunc(frame, "SetPoint", function() if not InCombatLockdown() then C_Timer.After(0, layout) end end)
    frame:HookScript("OnHide", function()
        if not InCombatLockdown() then for _, b in ipairs(items) do b:Hide() end end
    end)
end

local EVENTS = { "QUEST_WATCH_LIST_CHANGED", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED",
    "QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD", "SUPER_TRACKING_CHANGED" }

function M:OnEnable()
    if frame or not cfg().enabled then return end
    build()
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, self, requestLayout) end
    ns.Events:Register("PLAYER_REGEN_ENABLED", self, function() if pendingLayout then layout() end end)
    ns.Events:Register("ADDON_LOADED", self, function(_, _, addon)
        if addon == "Blizzard_ObjectiveTracker" then hideBlizzard() end
    end)
    hideBlizzard()
    self:Apply()
end

function M:IsActive() return frame ~= nil end

function M:OnDisable()
    ns.Debug.Print("QuestTracker: Ausschalten wirkt nach /reload.")
end
