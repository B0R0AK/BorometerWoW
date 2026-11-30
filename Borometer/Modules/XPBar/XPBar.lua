local _, ns = ...
local L = ns.L

-- Experience bar in Borometer style: a rounded lane (well), the fill as forged metal (gradient,
-- light top edge, glow at its end), rested XP as a pale overlay, optional ticks, and the text
-- either inside the bar (level left, numbers centre, percent right in gold: Glut-Regel, gold on
-- numbers) or as one line beside it. Options: /bm xp. Own frame, placed with ns.Mover; Blizzard's
-- bars are hidden through their manager (see hideBlizzard), Edit Mode containers are never moved.
local M = ns:NewModule("XPBar")
ns.XPBar = M
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("xpbar", {
    width = 520, height = 16, hideBlizzard = true,
    text = "always",      -- always | hover | off
    textPos = "inside",   -- inside | outside (beside the bar, towards the screen centre)
    show = { level = true, numbers = true, percent = true, rested = true },
    ticks = 10,           -- 0 | 10 | 20
    color = "glut",       -- glut | class | classic
    hideInCombat = false,
    -- Added 30.11.2026 (wish: more settings):
    atMax = "rep",        -- at max level: rep (the watched reputation) | hide
    texture = "metal",    -- metal (gradient with sheen) | flat | a LibSharedMedia status bar
    textFont = "body", textSize = 0, textEdge = "shadow",   -- size 0 = from the bar height; outline | shadow | none
    levelColor = "text", percentColor = "accent",           -- text | accent
    numberFormat = "full",  -- full (12,345) | short (12.3k)
    restedBar = true, glow = true,
    plateAlpha = 1, borderColor = "hair",                   -- hair | accent | class
    -- Added 30.11.2026 (wish: reputation/honour mode, vertical, text position, tooltip):
    mode = "auto",          -- auto (XP, at max level as atMax says) | xp | rep | honor
    orientation = "horizontal", -- horizontal | vertical
    secondBar = "none",     -- none | rep | honor: a thin second bar under (beside) the main bar
    secondHeight = 5,
    tooltip = true,         -- details, XP per hour and time to the next level on hover
})

local INSIDE_MIN = 14  -- below this height the text goes beside the bar

local holder, lane, bar, rested, restMark, glow, spark, sheen
local line, left, mid, right
local ticks = {}
local hidden = false

local function cfg() return ns.Config:Get("xpbar") end

local function atMax()
    if IsXPUserDisabled and IsXPUserDisabled() then return true end
    if GameRulesUtil and GameRulesUtil.IsPlayerAtEffectiveMaxLevel then
        return GameRulesUtil.IsPlayerAtEffectiveMaxLevel()
    end
    return false
end

local function vertical() return cfg().orientation == "vertical" end

local function inside()
    local o = cfg()
    return not vertical() and o.textPos == "inside" and o.height >= INSIDE_MIN
end

-- XP of this session, for XP per hour and the time to the next level (tooltip).
local session = { start = nil, gained = 0, lastCur = nil, lastMax = nil }
local function trackXP()
    local cur, max = UnitXP("player"), UnitXPMax("player")
    if ns.IsSecret(cur) or ns.IsSecret(max) then return end
    if not session.start then session.start = GetTime() end
    if session.lastCur then
        local d = cur - session.lastCur
        if d < 0 and session.lastMax then d = session.lastMax - session.lastCur + cur end  -- level up
        if d > 0 then session.gained = session.gained + d end
    end
    session.lastCur, session.lastMax = cur, max
end
M._session = session

-- Colour of the fill: top and bottom of a vertical gradient.
local CLASSIC = { 0.30, 0.52, 0.95 }
local function fillColors()
    local mode = cfg().color
    local base
    if mode == "class" then
        local _, class = UnitClass("player")
        local c = class and not ns.IsSecret(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then base = { c.r, c.g, c.b } end
    elseif mode == "classic" then
        base = CLASSIC
    end
    if not base then return Theme.grad.hot[1], Theme.grad.hot[2] end
    local function mix(c, t, a) return { c[1] + (t - c[1]) * a, c[2] + (t - c[2]) * a, c[3] + (t - c[3]) * a } end
    return mix(base, 1, 0.25), mix(base, 0, 0.3)
end

local function paintFill()
    local top, bottom = fillColors()
    local o = cfg()
    local tex = bar:GetStatusBarTexture()
    local file = (o.texture == "metal" or o.texture == "flat" or o.texture == nil) and Theme.bar
        or (ns.Look and ns.Look:BarPath(o.texture)) or Theme.bar
    tex:SetTexture(file)
    rested:GetStatusBarTexture():SetTexture(file)
    if o.texture == "flat" then
        tex:SetVertexColor(top[1] * 0.85 + bottom[1] * 0.15, top[2] * 0.85 + bottom[2] * 0.15, top[3] * 0.85 + bottom[3] * 0.15, 1)
    else
        tex:SetVertexColor(1, 1, 1, 1)
        tex:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], 1), CreateColor(top[1], top[2], top[3], 1))
    end
    sheen:SetShown(o.texture == "metal" or o.texture == nil)
    glow:SetShown(o.glow ~= false)
    spark:SetShown(o.glow ~= false)
    glow:SetGradient("HORIZONTAL", CreateColor(top[1], top[2], top[3], 0), CreateColor(top[1], top[2], top[3], 0.5))
    local r = rested:GetStatusBarTexture()
    r:SetVertexColor(top[1], top[2], top[3], 0.28)
    restMark:SetVertexColor(top[1], top[2], top[3], 0.9)
end

local function setText(fs, ...)
    if fs then fs:SetFormattedText(...) end
end

local function update()
    if not holder then return end
    if cfg().hideInCombat and M.inCombat then
        holder:Hide()
        return
    end
    local mode = cfg().mode or "auto"
    M.UpdateSecond()
    if mode == "rep" then
        if not M.ShowReputation() then holder:Hide() end
        return
    elseif mode == "honor" then
        if not M.ShowHonor() then holder:Hide() end
        return
    elseif mode == "auto" and atMax() then
        if cfg().atMax == "rep" and M.ShowReputation and M.ShowReputation() then return end
        holder:Hide()
        return
    end
    holder:Show()
    M.mode = "xp"
    trackXP()
    local cur, max, exhaust = UnitXP("player"), UnitXPMax("player"), GetXPExhaustion()
    bar:SetMinMaxValues(0, max)
    bar:SetValue(cur)
    rested:SetMinMaxValues(0, max)
    -- XP is not on the secret list; the guard keeps this from breaking if that ever changes.
    if ns.IsSecret(cur) or ns.IsSecret(max) or ns.IsSecret(exhaust) then
        rested:SetValue(0)
        restMark:Hide()
        line:SetFormattedText("%s / %s", cur, max)
        left:SetText("")
        mid:SetFormattedText("%s / %s", cur, max)
        right:SetText("")
        return
    end
    local o = cfg()
    local restTo = math.min(max, cur + (exhaust or 0))
    rested:SetValue(o.restedBar and restTo or 0)
    local w = o.width - 4
    restMark:SetShown(o.restedBar and exhaust and exhaust > 0 and max > 0 and restTo < max)
    restMark:ClearAllPoints()
    if max > 0 and vertical() then
        restMark:SetPoint("LEFT", lane, "BOTTOMLEFT", 2, 2 + w * restTo / max)
        restMark:SetPoint("RIGHT", lane, "BOTTOMRIGHT", -2, 2 + w * restTo / max)
        restMark:SetHeight(1)
    elseif max > 0 then
        restMark:SetPoint("TOP", lane, "TOPLEFT", 2 + w * restTo / max, -2)
        restMark:SetPoint("BOTTOM", lane, "BOTTOMLEFT", 2 + w * restTo / max, 2)
        restMark:SetWidth(1)
    end

    local pct = max > 0 and cur / max * 100 or 0
    local parts = {}
    local levelText = L("Stufe %d"):format(UnitLevel("player") or 0)
    local fmt = o.numberFormat == "short" and Theme.Short or BreakUpLargeNumbers
    local numbers = ("%s / %s"):format(fmt(cur), fmt(max))
    local percent = ("%.1f\194\160%%"):format(pct)
    local restText = (exhaust and exhaust > 0 and max > 0) and L("erholt %.0f\194\160%%"):format(exhaust / max * 100) or nil
    if o.show.level then parts[#parts + 1] = levelText end
    if o.show.numbers then parts[#parts + 1] = numbers end
    if o.show.percent then parts[#parts + 1] = percent end
    if o.show.rested and restText then parts[#parts + 1] = restText end
    line:SetText(table.concat(parts, "  ·  "))
    left:SetText(o.show.level and levelText or "")
    local centre = {}
    if o.show.numbers then centre[#centre + 1] = numbers end
    if o.show.rested and restText then centre[#centre + 1] = restText end
    mid:SetText(table.concat(centre, "  ·  "))
    right:SetText(o.show.percent and percent or "")
end

-- At max level: the watched reputation (Blizzard's reputation bar is hidden with its manager).
-- Values of reputations are not secret; the guard keeps it safe anyway.
function M.ShowReputation()
    local data = C_Reputation and C_Reputation.GetWatchedFactionData and C_Reputation.GetWatchedFactionData()
    if not data or not data.name then return false end
    local lo, hi, now = data.currentReactionThreshold, data.nextReactionThreshold, data.currentStanding
    if not (lo and hi and now) or ns.IsSecret(now) or ns.IsSecret(hi) then return false end
    holder:Show()
    M.mode = "rep"
    local max, cur = math.max(1, hi - lo), math.max(0, now - lo)
    bar:SetMinMaxValues(0, max)
    bar:SetValue(math.min(cur, max))
    rested:SetValue(0)
    restMark:Hide()
    local o = cfg()
    local fmt = o.numberFormat == "short" and Theme.Short or BreakUpLargeNumbers
    local standing = _G["FACTION_STANDING_LABEL" .. tostring(data.reaction)] or ""
    local numbers = ("%s / %s"):format(fmt(cur), fmt(max))
    local percent = ("%.1f\194\160%%"):format(cur / max * 100)
    line:SetText(table.concat({ data.name, standing, numbers, percent }, "  ·  "))
    left:SetText(data.name)
    mid:SetText(o.show.numbers and ("%s  ·  %s"):format(standing, numbers) or standing)
    right:SetText(o.show.percent and percent or "")
    return true
end

-- Honour (PvP): level and progress. Not secret.
function M.ShowHonor()
    if not UnitHonor then return false end
    local cur, max, lvl = UnitHonor("player"), UnitHonorMax("player"), UnitHonorLevel and UnitHonorLevel("player")
    if not cur or not max or ns.IsSecret(cur) or ns.IsSecret(max) or max <= 0 then return false end
    holder:Show()
    M.mode = "honor"
    bar:SetMinMaxValues(0, max)
    bar:SetValue(math.min(cur, max))
    rested:SetValue(0)
    restMark:Hide()
    local o = cfg()
    local fmt = o.numberFormat == "short" and Theme.Short or BreakUpLargeNumbers
    local title = L("Ehre, Stufe %d"):format(lvl or 0)
    local numbers = ("%s / %s"):format(fmt(cur), fmt(max))
    local percent = ("%.1f\194\160%%"):format(cur / max * 100)
    line:SetText(table.concat({ title, numbers, percent }, "  ·  "))
    left:SetText(title)
    mid:SetText(o.show.numbers and numbers or "")
    right:SetText(o.show.percent and percent or "")
    return true
end

-- The thin second bar: watched reputation or honour under (vertical: beside) the main bar.
function M.UpdateSecond()
    local sb = M.second
    if not sb then return end
    local kind = cfg().secondBar
    local cur, max, col
    if kind == "rep" then
        local d = C_Reputation and C_Reputation.GetWatchedFactionData and C_Reputation.GetWatchedFactionData()
        if d and d.name and d.currentStanding and not ns.IsSecret(d.currentStanding) then
            local lo, hi = d.currentReactionThreshold or 0, d.nextReactionThreshold or 1
            max, cur = math.max(1, hi - lo), math.max(0, d.currentStanding - lo)
            local fc = FACTION_BAR_COLORS and FACTION_BAR_COLORS[d.reaction]
            col = fc and { fc.r, fc.g, fc.b } or C.pos
        end
    elseif kind == "honor" and UnitHonor then
        cur, max = UnitHonor("player"), UnitHonorMax("player")
        if ns.IsSecret(cur) or ns.IsSecret(max) or not max or max <= 0 then cur = nil end
        col = C.neg
    end
    if not cur then sb:Hide() return end
    sb:SetMinMaxValues(0, max)
    sb:SetValue(math.min(cur, max))
    sb:SetStatusBarColor(col[1], col[2], col[3], 1)
    sb:Show()
end

-- Beside the bar: on the side facing the screen centre (tested 30.11.2026: at the top edge the
-- text above the bar was cut off).
local function placeLine()
    if not line then return end
    local _, y = holder:GetCenter()
    local top = UIParent:GetHeight()
    line:ClearAllPoints()
    local pos = cfg().textPos
    if pos == "above" then line:SetPoint("BOTTOM", holder, "TOP", 0, 4) return end
    if pos == "below" then line:SetPoint("TOP", holder, "BOTTOM", 0, -4) return end
    if pos == "left" then line:SetPoint("RIGHT", holder, "LEFT", -6, 0) return end
    if pos == "right" then line:SetPoint("LEFT", holder, "RIGHT", 6, 0) return end
    if y and top and y > top / 2 then
        line:SetPoint("TOP", holder, "BOTTOM", 0, -4)
    else
        line:SetPoint("BOTTOM", holder, "TOP", 0, 4)
    end
end

-- Which text shows now: `hover` is true while the pointer is on the bar.
local function showText(hover)
    local o = cfg()
    local on = o.text == "always" or (o.text == "hover" and hover)
    local inBar = inside()
    line:SetShown(on and not inBar)
    left:SetShown(on and inBar)
    mid:SetShown(on and inBar)
    right:SetShown(on and inBar)
    if on and not inBar then placeLine() end
end

local function layoutTicks()
    local o = cfg()
    local n = o.ticks or 0
    local w = o.width - 4
    for i = 1, math.max(#ticks, n) do
        local t = ticks[i]
        if i < n then
            if not t then
                t = bar:CreateTexture(nil, "OVERLAY")
                t:SetTexture(Theme.bar)
                t:SetWidth(1)
                ticks[i] = t
            end
            t:ClearAllPoints()
            if vertical() then
                t:SetPoint("LEFT", lane, "BOTTOMLEFT", 3, 2 + w * i / n)
                t:SetPoint("RIGHT", lane, "BOTTOMRIGHT", -3, 2 + w * i / n)
                t:SetHeight(1)
            else
                t:SetPoint("TOP", lane, "TOPLEFT", 2 + w * i / n, -3)
                t:SetPoint("BOTTOM", lane, "BOTTOMLEFT", 2 + w * i / n, 3)
                t:SetWidth(1)
            end
            -- Quiet notches: dark on the fill, a hairline on the empty lane.
            t:SetVertexColor(0, 0, 0, 0.35)
            t:Show()
        elseif t then
            t:Hide()
        end
    end
end

local function statusBar(parent, level)
    local sb = CreateFrame("StatusBar", nil, parent)
    sb:SetStatusBarTexture(Theme.bar)
    sb:SetPoint("TOPLEFT", 2, -2)
    sb:SetPoint("BOTTOMRIGHT", -2, 2)
    sb:SetFrameLevel(parent:GetFrameLevel() + level)
    return sb
end

local function build()
    holder = CreateFrame("Frame", nil, UIParent)
    holder:SetFrameStrata("LOW")
    lane = holder
    -- DESIGN.md: the lane (Bahn) shows where 100 % lies; a well with a fine ring.
    M.plate = Theme:Plate(holder, { radius = Theme.radius.control, grad = Theme.grad.bar, ring = C.hairStrong,
        keepRing = true })
    holder:SetSize(cfg().width, cfg().height)

    rested = statusBar(holder, 1)
    bar = statusBar(holder, 2)
    local fill = bar:GetStatusBarTexture()

    -- Metal sheen of the fill: a light top edge.
    sheen = bar:CreateTexture(nil, "ARTWORK")
    sheen:SetTexture(Theme.bar)
    sheen:SetVertexColor(1, 1, 1, 0.35)
    sheen:SetHeight(1)
    sheen:SetPoint("TOPLEFT", fill, "TOPLEFT")
    sheen:SetPoint("TOPRIGHT", fill, "TOPRIGHT")

    -- The glow at the end of the fill (--bar-glow) and a fine bright edge.
    glow = bar:CreateTexture(nil, "OVERLAY")
    glow:SetTexture(Theme.bar)
    glow:SetBlendMode("ADD")
    glow:SetWidth(10)
    glow:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    glow:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    spark = bar:CreateTexture(nil, "OVERLAY")
    local l = C.lite
    spark:SetTexture(Theme.bar)
    spark:SetVertexColor(l[1], l[2], l[3], 1)
    spark:SetWidth(1)
    spark:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    spark:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")

    -- Where the rested XP ends.
    restMark = rested:CreateTexture(nil, "OVERLAY")
    restMark:SetTexture(Theme.bar)
    restMark:SetWidth(1)

    -- Text: on a frame above the fill so the bar never covers it.
    local textLayer = CreateFrame("Frame", nil, holder)
    textLayer:SetAllPoints()
    textLayer:SetFrameLevel(holder:GetFrameLevel() + 5)
    left = Theme:Text(textLayer, nil, C.text, "labelBold")
    left:SetPoint("LEFT", 8, 0)
    right = Theme:Text(textLayer, nil, C.lite, "labelBold")
    right:SetPoint("RIGHT", -8, 0)
    mid = Theme:Text(textLayer, nil, C.text, "label")
    mid:SetPoint("CENTER", 0, 0)
    line = Theme:Text(textLayer, nil, C.inkSoft, "hint")
    M._text = line  -- for tests

    holder:SetClampedToScreen(true)
    holder:EnableMouse(true)
    holder:SetScript("OnEnter", function(self)
        showText(true)
        if cfg().tooltip then M.Tooltip(self) end
    end)
    holder:SetScript("OnLeave", function()
        showText(false)
        GameTooltip:Hide()
    end)

    -- Thin second bar (reputation or honour).
    local sb = CreateFrame("StatusBar", nil, holder)
    sb:SetStatusBarTexture(Theme.bar)
    Theme:Plate(sb, { radius = 0, fill = C.comb, ring = C.hair, inset = -1 })
    sb:Hide()
    M.second = sb

    ns.Mover:Register(holder, "XPBar", { "BOTTOM", "BOTTOM", 0, 6 }, "Erfahrungsbalken")
    -- After a move (Mover re-applies the point) the side of the line may change.
    hooksecurefunc(holder, "SetPoint", placeLine)
end

-- Tooltip: the numbers in full, rested XP, XP per hour of this session and the time to the next
-- level at that pace (only with XP shown).
function M.Tooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    if M.mode == "xp" then
        local cur, max, rest = UnitXP("player"), UnitXPMax("player"), GetXPExhaustion()
        if ns.IsSecret(cur) or ns.IsSecret(max) then GameTooltip:Hide() return end
        GameTooltip:SetText(L("Stufe %d"):format(UnitLevel("player") or 0))
        GameTooltip:AddDoubleLine(L("Erfahrung"), ("%s / %s"):format(BreakUpLargeNumbers(cur), BreakUpLargeNumbers(max)), 1, 1, 1, 1, 1, 1)
        GameTooltip:AddDoubleLine(L("Bis zur nächsten Stufe"), BreakUpLargeNumbers(max - cur), 1, 1, 1, 1, 1, 1)
        if rest and rest > 0 then
            GameTooltip:AddDoubleLine(L("Erholt"), BreakUpLargeNumbers(rest), 1, 1, 1, 0.5, 0.7, 1)
        end
        if session.start and session.gained > 0 then
            local secs = GetTime() - session.start
            local perHour = session.gained / math.max(1, secs) * 3600
            GameTooltip:AddDoubleLine(L("Pro Stunde"), BreakUpLargeNumbers(math.floor(perHour)), 1, 1, 1, 1, 1, 1)
            local eta = (max - cur) / math.max(1, perHour) * 3600
            local eText = SecondsToTime and SecondsToTime(eta) or ("%d min"):format(math.floor(eta / 60))
            GameTooltip:AddDoubleLine(L("Bis zur Stufe (bei diesem Tempo)"), eText, 1, 1, 1, 1, 1, 1)
        end
    elseif M.mode == "rep" then
        local d = C_Reputation and C_Reputation.GetWatchedFactionData and C_Reputation.GetWatchedFactionData()
        if not d then GameTooltip:Hide() return end
        GameTooltip:SetText(d.name or "")
        GameTooltip:AddLine(_G["FACTION_STANDING_LABEL" .. tostring(d.reaction)] or "", 1, 1, 1)
    elseif M.mode == "honor" then
        GameTooltip:SetText(L("Ehre, Stufe %d"):format(UnitHonorLevel and UnitHonorLevel("player") or 0))
    end
    GameTooltip:Show()
end

-- Size, colours, ticks and text after a change in the options.
function M:Apply()
    if not holder then return end
    local o = cfg()
    local vert = vertical()
    if vert then holder:SetSize(o.height, o.width) else holder:SetSize(o.width, o.height) end
    local orient = vert and "VERTICAL" or "HORIZONTAL"
    bar:SetOrientation(orient)
    rested:SetOrientation(orient)
    local sb = M.second
    if sb then
        sb:ClearAllPoints()
        local h = math.max(2, o.secondHeight or 5)
        if vert then
            sb:SetOrientation("VERTICAL")
            sb:SetPoint("TOPLEFT", holder, "TOPRIGHT", 3, 0)
            sb:SetPoint("BOTTOMLEFT", holder, "BOTTOMRIGHT", 3, 0)
            sb:SetWidth(h)
        else
            sb:SetOrientation("HORIZONTAL")
            sb:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -3)
            sb:SetPoint("TOPRIGHT", holder, "BOTTOMRIGHT", 0, -3)
            sb:SetHeight(h)
        end
    end
    local font = (o.textSize and o.textSize > 0) and o.textSize or math.max(10, math.min(Theme.fs.base, o.height - 3))
    local face = ns.Look and ns.Look:FontPath(o.textFont) or Theme.bodyBold
    local flags = o.textEdge == "outline" and "OUTLINE" or ""
    local levelInk = o.levelColor == "accent" and C.lite or C.text
    local pctInk = o.percentColor == "text" and C.text or C.lite
    Theme:SetRole(left, "labelBold", levelInk, font)
    Theme:SetRole(mid, "label", C.text, font)
    Theme:SetRole(right, "labelBold", pctInk, font)
    for _, fs in ipairs({ left, mid, right, line }) do
        fs:SetFont(face, fs == line and math.max(9, font - 1) or font, flags)
        if o.textEdge == "shadow" then
            fs:SetShadowColor(0, 0, 0, 1)
            fs:SetShadowOffset(1, -1)
        else
            fs:SetShadowOffset(0, 0)
        end
    end
    if M.plate then
        M.plate:SetFill(Theme.grad.bar, o.plateAlpha or 1)
        local ring = C.hairStrong
        if o.borderColor == "accent" then ring = C.gold
        elseif o.borderColor == "class" then
            local _, class = UnitClass("player")
            local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
            if c then ring = { c.r, c.g, c.b, 1 } end
        end
        M.plate:SetRing(ring)
    end
    paintFill()
    if vert then
        sheen:Hide()
        glow:Hide()
        spark:Hide()
    end
    layoutTicks()
    showText(holder:IsMouseOver() and true or false)
    update()
end

-- Blizzard's own XP/reputation bars. Fading by alpha does not hold: the containers fade back in
-- through their own FadeInAnimation (tested 30.11.2026, Forever: the bar came back at the top).
-- So the manager that parents both containers is hidden, its events unregistered, and hidden
-- again whenever something shows it. Same approach as other UI packages (ElvUI); the manager is
-- not protected. Blizzard's calls on it (UpdateBarsShown …) keep working on a hidden frame.
local function hideBlizzard()
    local manager = StatusTrackingBarManager
    if not manager then return end
    manager:UnregisterAllEvents()
    manager:Hide()
    manager:HookScript("OnShow", manager.Hide)
end

local EVENTS = { "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD",
    "ENABLE_XP_GAIN", "DISABLE_XP_GAIN", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_FACTION",
    "HONOR_XP_UPDATE", "HONOR_LEVEL_UPDATE" }

function M:OnEnable()
    local o = cfg()
    if not holder then build() end
    for _, e in ipairs(EVENTS) do
        ns.Events:Register(e, self, function(_, event)
            -- PLAYER_REGEN_DISABLED comes before the lockdown starts, so the event decides.
            if event == "PLAYER_REGEN_DISABLED" then M.inCombat = true
            elseif event == "PLAYER_REGEN_ENABLED" then M.inCombat = false end
            update()
        end)
    end
    if o.hideBlizzard and not hidden then
        hidden = true
        hideBlizzard()
    end
    self:Apply()
end

function M:OnDisable()
    ns.Events:UnregisterAll(self)
    if holder then holder:Hide() end
end
