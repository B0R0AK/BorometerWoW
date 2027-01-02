local _, ns = ...
local L = ns.L

-- Experience bar in Borometer style.
local M = ns:NewModule("XPBar")
ns.XPBar = M
local Theme = ns.Theme
local D, XT = ns.XPData, ns.XPText

ns.Config:Register("xpbar", {
    width = 520, height = 16, hideBlizzard = true,
    design = "bar",       -- bar | line (a thin slanted line without a box, Line.lua)
    lineHeight = 4,       -- thickness of the line; `height` stays the bar's
    text = "always",      -- always | hover | off
    textPos = "inside",   -- inside | outside | above | below | left | right
    show = { level = true, numbers = true, percent = true, rested = true, quest = true },
    ticks = 10,           -- 0 | 10 | 20
    color = "glut",       -- glut | class | classic
    hideInCombat = false,
    atMax = "rep",        -- at max level: rep (the watched reputation) | hide
    texture = "metal",    -- metal (gradient with sheen) | flat | a LibSharedMedia status bar
    textFont = "body", textSize = 0, textEdge = "shadow",   -- size 0 = from the bar height
    levelColor = "text", percentColor = "accent",           -- text | accent
    numberFormat = "full",  -- full (12,345) | short (12.3k)
    restedBar = true, glow = true,
    plateAlpha = 1, borderColor = "hair",                   -- hair | accent | class | none (neither ground nor border)
    mode = "auto",          -- auto (XP, at max level as atMax says) | xp | rep | honor
    orientation = "horizontal", -- horizontal | vertical
    secondBar = "none",     -- none | rep | honor: a thin second bar under (beside) the main bar
    secondHeight = 5,
    tooltip = true,         -- details, XP per hour and time to the next level on hover
    -- Quest XP behind the fill, the text kit, the note on a gain.
    questBar = true,        -- XP of quests ready to turn in, as its own part of the bar
    questAll = false,       -- also every other quest of the log, fainter
    textPreset = "parts",   -- parts (what `show` names) | a key of XPText.PRESETS | custom
    textCustom = "{prozent}  ·  {quest}",
    gainText = true,        -- "+1,250" rising from the bar on a gain
})

local W = {}   -- the widgets (Bar.lua builds them; Modes, Tooltip and Gain use them)
M.w = W
local hidden = false

local function cfg() return ns.Config:Get("xpbar") end
M.cfg = cfg

local function atMax()
    if IsXPUserDisabled and IsXPUserDisabled() then return true end
    if GameRulesUtil and GameRulesUtil.IsPlayerAtEffectiveMaxLevel then
        return GameRulesUtil.IsPlayerAtEffectiveMaxLevel()
    end
    return false
end
M.AtMax = atMax

local function vertical() return cfg().orientation == "vertical" end
M.Vertical = vertical
function M.IsLine() return cfg().design == "line" end
function M.Thick() return M.IsLine() and cfg().lineHeight or cfg().height end

function M.Fmt()
    return cfg().numberFormat == "short" and Theme.Short or BreakUpLargeNumbers
end

M._session = D.session

-- A 1 px mark across the lane at `value` of `max` (plain numbers only). bar: the widgets of the picture on the
-- settings page; without it the real bar.
local function mark(t, value, max, bar)
    bar = bar or W
    local gap = M.IsLine() and 0 or 2  -- the box is 2 px thick
    local w, h = (bar.length or cfg().width) - gap * 2, bar.holder
    local at = gap + w * value / max
    t:ClearAllPoints()
    if vertical() then
        t:SetPoint("LEFT", h, "BOTTOMLEFT", gap, at)
        t:SetPoint("RIGHT", h, "BOTTOMRIGHT", -gap, at)
        t:SetHeight(1)
    else
        t:SetPoint("TOP", h, "TOPLEFT", at, -gap)
        t:SetPoint("BOTTOM", h, "BOTTOMLEFT", at, gap)
        t:SetWidth(1)
    end
end
M.Mark = mark

-- Reputation and honour (and secret XP) show no parts behind the fill.
function M.ClearExtras()
    W.rested:SetValue(0)
    W.quest:SetValue(0)
    W.questAll:SetValue(0)
    W.restMark:Hide()
    W.questMark:Hide()
end

-- Rested XP, quest XP and their marks behind the fill.
function M.ShowExtras(W, cur, max, exhaust, done, all)
    local o = cfg()
    local restTo = math.min(max, cur + exhaust)
    W.rested:SetValue(o.restedBar and restTo or 0)
    W.restMark:SetShown(o.restedBar and exhaust > 0 and max > 0 and restTo < max)
    local qTo, aTo = math.min(max, cur + done), math.min(max, cur + all)
    W.quest:SetValue(o.questBar and qTo or 0)
    W.questAll:SetValue((o.questBar and o.questAll) and aTo or 0)
    W.questMark:SetShown(o.questBar and done > 0 and max > 0 and qTo < max)
    if max > 0 then
        mark(W.restMark, restTo, max, W)
        mark(W.questMark, qTo, max, W)
    end
end

local vals = {}
local NBSP = "\194\160"

local function partsText(W, o, cur, max, level, exhaust, quest, fmt)
    local pct = max > 0 and cur / max * 100 or 0
    local levelText = L("Stufe %d"):format(level)
    local numbers = ("%s / %s"):format(fmt(cur), fmt(max))
    local percent = ("%.1f" .. NBSP .. "%%"):format(pct)
    local restText = (exhaust > 0 and max > 0) and L("erholt %.0f\194\160%%"):format(exhaust / max * 100) or nil
    local questText = (o.show.quest and quest > 0 and max > 0)
        and L("Quests +%.1f\194\160%%"):format(quest / max * 100) or nil
    local parts, centre = {}, {}
    if o.show.level then parts[#parts + 1] = levelText end
    if o.show.numbers then parts[#parts + 1] = numbers; centre[#centre + 1] = numbers end
    if o.show.percent then parts[#parts + 1] = percent end
    if questText then parts[#parts + 1] = questText; centre[#centre + 1] = questText end
    if o.show.rested and restText then parts[#parts + 1] = restText; centre[#centre + 1] = restText end
    W.line:SetText(table.concat(parts, "  ·  "))
    W.left:SetText(o.show.level and levelText or "")
    W.mid:SetText(table.concat(centre, "  ·  "))
    W.right:SetText(o.show.percent and percent or "")
end

-- The texts for these values, by the chosen template.
function M.ShowTexts(W, v)
    local o, fmt = cfg(), M.Fmt()
    local tpl = XT.Template(o)
    if not tpl then return partsText(W, o, v.cur, v.max, v.level, v.rested, v.quest, fmt) end
    local text = XT.Expand(tpl, v, fmt)
    W.line:SetText(text)
    W.left:SetText("")
    W.mid:SetText(text)
    W.right:SetText("")
end

local function update()
    if not W.holder then return end
    local o = cfg()
    if o.hideInCombat and M.inCombat then
        W.holder:Hide()
        return
    end
    local mode = o.mode or "auto"
    M.UpdateSecond()
    if mode == "rep" then
        if not M.ShowReputation() then W.holder:Hide() end
        return
    elseif mode == "honor" then
        if not M.ShowHonor() then W.holder:Hide() end
        return
    elseif mode == "auto" and atMax() then
        if o.atMax == "rep" and M.ShowReputation() then return end
        W.holder:Hide()
        return
    end
    W.holder:Show()
    M.mode = "xp"
    local cur, max, exhaust = UnitXP("player"), UnitXPMax("player"), GetXPExhaustion()
    local now = GetTime()
    local gain = D.Track(cur, max, now)
    W.bar:SetMinMaxValues(0, max)
    W.bar:SetValue(cur)
    W.rested:SetMinMaxValues(0, max)
    W.quest:SetMinMaxValues(0, max)
    W.questAll:SetMinMaxValues(0, max)
    -- XP is not on the secret list.
    if ns.IsSecret(cur) or ns.IsSecret(max) or ns.IsSecret(exhaust) then
        M.ClearExtras()
        M.Percent()
        W.line:SetFormattedText("%s / %s", cur, max)
        W.left:SetText("")
        W.mid:SetFormattedText("%s / %s", cur, max)
        W.right:SetText("")
        return
    end
    M.Percent(cur, max)
    exhaust = D.Num(exhaust) or 0
    local level = D.Num(UnitLevel("player")) or 0
    local q = D.quest
    M.ShowExtras(W, cur, max, exhaust, q.done, q.all)

    vals.cur, vals.max, vals.level, vals.rested = cur, max, level, exhaust
    vals.quest, vals.questAll, vals.session = q.done, q.all, D.session.gained
    vals.perHour, vals.eta = D.PerHour(now), D.Duration(D.Eta(cur, max, now))
    vals.after = D.After(cur, max, level, q.done)
    M.ShowTexts(W, vals)
    if gain and gain > 0 and M.Gain then M.Gain(gain) end
end
M.Update = update

-- Beside the bar: on the side facing the screen centre.
function M.Upper()
    local _, y = W.holder:GetCenter()
    local top = UIParent:GetHeight()
    -- A scaled bar counts in its own units: both sides in the screen's units.
    local scale, uiScale = W.holder:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if y and scale and uiScale and uiScale > 0 then y = y * scale / uiScale end
    return y and top and y > top / 2
end
-- Blizzard's own XP and reputation bars: their manager is hidden, its events unregistered,
-- and hidden again whenever something shows it. The manager is not protected.
local function hideBlizzard()
    local manager = StatusTrackingBarManager
    if not manager then return end
    ns.QuietEvents(manager)
    manager:Hide()
    manager:HookScript("OnShow", manager.Hide)
end

local EVENTS = { "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD",
    "ENABLE_XP_GAIN", "DISABLE_XP_GAIN", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_FACTION",
    "HONOR_XP_UPDATE", "HONOR_LEVEL_UPDATE", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN" }
-- Events after which the quest XP is read again (throttled, Data.lua D.Request).
local RESCAN = { QUEST_LOG_UPDATE = true, QUEST_TURNED_IN = true, PLAYER_LEVEL_UP = true, PLAYER_ENTERING_WORLD = true }

local function onEvent(_, event)
    -- PLAYER_REGEN_DISABLED comes before the lockdown starts, so the event decides.
    if event == "PLAYER_REGEN_DISABLED" then M.inCombat = true
    elseif event == "PLAYER_REGEN_ENABLED" then M.inCombat = false end
    if RESCAN[event] and not atMax() then D.Request(update) end
    -- The quest log changes all the time; the bar follows once, after the scan.
    if event ~= "QUEST_LOG_UPDATE" then update() end
end

function M:OnEnable()
    local o = cfg()
    if not W.holder then M.Build() end
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, self, onEvent) end
    if o.hideBlizzard and not hidden then
        hidden = true
        hideBlizzard()
    end
    D.Request(update)
    self:Apply()
end

function M:OnDisable()
    ns.Events:UnregisterAll(self)
    if W.holder then W.holder:Hide() end
end
