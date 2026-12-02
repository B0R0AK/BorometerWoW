local _, ns = ...
local L = ns.L

-- Experience bar in Borometer style: a rounded lane (well), the fill as forged metal (gradient,
-- light top edge, a quiet glow at its end), and behind the fill the parts still to come: quest XP
-- (ready to turn in) as cooled bronze, optionally every quest of the log fainter still, rested XP
-- in a cool tone with a fine end mark. Optional ticks. Text inside the bar (level left, numbers
-- centre, percent right in gold: Glut-Regel, gold on numbers) or as one line beside it, either
-- from the switches under "Teile" or from a template (Text.lua). Options: /boro xp. Own frame,
-- placed with ns.Mover; Blizzard's bars are hidden through their manager (see hideBlizzard).
-- Files: Data.lua (quest XP, session, pace), Text.lua (templates), Bar.lua (frames, look, Apply),
-- Modes.lua (reputation, honour, second bar), Tooltip.lua (tooltip, menu), Gain.lua (the
-- "+1,250" on a gain).
local M = ns:NewModule("XPBar")
ns.XPBar = M
local Theme = ns.Theme
local D, XT = ns.XPData, ns.XPText

ns.Config:Register("xpbar", {
    width = 520, height = 16, hideBlizzard = true,
    text = "always",      -- always | hover | off
    textPos = "inside",   -- inside | outside (beside the bar, towards the screen centre) | above | below | left | right
    show = { level = true, numbers = true, percent = true, rested = true, quest = true },
    ticks = 10,           -- 0 | 10 | 20
    color = "glut",       -- glut | class | classic
    hideInCombat = false,
    atMax = "rep",        -- at max level: rep (the watched reputation) | hide
    texture = "metal",    -- metal (gradient with sheen) | flat | a LibSharedMedia status bar
    textFont = "body", textSize = 0, textEdge = "shadow",   -- size 0 = from the bar height; textEdge: a key of Look.OUTLINE_LIST
    levelColor = "text", percentColor = "accent",           -- text | accent
    numberFormat = "full",  -- full (12,345) | short (12.3k)
    restedBar = true, glow = true,
    plateAlpha = 1, borderColor = "hair",                   -- hair | accent | class
    mode = "auto",          -- auto (XP, at max level as atMax says) | xp | rep | honor
    orientation = "horizontal", -- horizontal | vertical
    secondBar = "none",     -- none | rep | honor: a thin second bar under (beside) the main bar
    secondHeight = 5,
    tooltip = true,         -- details, XP per hour and time to the next level on hover
    -- Added 02.12.2026 (wish: "EP durch abgeschlossene Quests"): quest XP behind the fill, the
    -- text kit, the note on a gain.
    questBar = true,        -- XP of quests ready to turn in, as its own part of the bar
    questAll = false,       -- also every other quest of the log, fainter
    textPreset = "parts",   -- parts (the switches under "Teile") | a key of XPText.PRESETS | custom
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

local function vertical() return cfg().orientation == "vertical" end
M.Vertical = vertical

function M.Fmt()
    return cfg().numberFormat == "short" and Theme.Short or BreakUpLargeNumbers
end

M._session = D.session

-- A 1 px mark across the lane at `value` of `max` (plain numbers only).
local function mark(t, value, max)
    local w, h = cfg().width - 4, W.holder
    local at = 2 + w * value / max
    t:ClearAllPoints()
    if vertical() then
        t:SetPoint("LEFT", h, "BOTTOMLEFT", 2, at)
        t:SetPoint("RIGHT", h, "BOTTOMRIGHT", -2, at)
        t:SetHeight(1)
    else
        t:SetPoint("TOP", h, "TOPLEFT", at, -2)
        t:SetPoint("BOTTOM", h, "BOTTOMLEFT", at, 2)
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

local vals = {}
local NBSP = "\194\160"

local function partsText(o, cur, max, level, exhaust, quest, fmt)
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
    -- XP is not on the secret list; if it ever is, the values go to the engine unchanged and
    -- everything Lua would have to compute is left out.
    if ns.IsSecret(cur) or ns.IsSecret(max) or ns.IsSecret(exhaust) then
        M.ClearExtras()
        W.line:SetFormattedText("%s / %s", cur, max)
        W.left:SetText("")
        W.mid:SetFormattedText("%s / %s", cur, max)
        W.right:SetText("")
        return
    end
    exhaust = D.Num(exhaust) or 0
    local level = D.Num(UnitLevel("player")) or 0
    local q = D.quest
    local restTo = math.min(max, cur + exhaust)
    W.rested:SetValue(o.restedBar and restTo or 0)
    W.restMark:SetShown(o.restedBar and exhaust > 0 and max > 0 and restTo < max)
    local qTo, aTo = math.min(max, cur + q.done), math.min(max, cur + q.all)
    W.quest:SetValue(o.questBar and qTo or 0)
    W.questAll:SetValue((o.questBar and o.questAll) and aTo or 0)
    W.questMark:SetShown(o.questBar and q.done > 0 and max > 0 and qTo < max)
    if max > 0 then
        mark(W.restMark, restTo, max)
        mark(W.questMark, qTo, max)
    end

    local fmt = M.Fmt()
    local tpl = XT.Template(o)
    if tpl then
        vals.cur, vals.max, vals.level, vals.rested = cur, max, level, exhaust
        vals.quest, vals.questAll, vals.session = q.done, q.all, D.session.gained
        vals.perHour, vals.eta = D.PerHour(now), D.Duration(D.Eta(cur, max, now))
        vals.after = D.After(cur, max, level, q.done)
        local text = XT.Expand(tpl, vals, fmt)
        W.line:SetText(text)
        W.left:SetText("")
        W.mid:SetText(text)
        W.right:SetText("")
    else
        partsText(o, cur, max, level, exhaust, q.done, fmt)
    end
    if gain and gain > 0 and M.Gain then M.Gain(gain) end
end
M.Update = update

-- Beside the bar: on the side facing the screen centre (tested 30.11.2026: at the top edge the
-- text above the bar was cut off).
function M.Upper()
    local _, y = W.holder:GetCenter()
    local top = UIParent:GetHeight()
    return y and top and y > top / 2
end
-- Blizzard's own XP/reputation bars. Fading by alpha does not hold: the containers fade back in
-- through their own FadeInAnimation (tested 30.11.2026, Forever: the bar came back at the top).
-- So the manager that parents both containers is hidden, its events unregistered, and hidden
-- again whenever something shows it. The manager is not protected; Blizzard's calls on it
-- (UpdateBarsShown …) keep working on a hidden frame.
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
