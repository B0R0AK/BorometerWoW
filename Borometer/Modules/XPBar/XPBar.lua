local _, ns = ...

-- Experience bar in Ember style: XP fill, rested overlay, ten-percent ticks, text on hover.
-- Own frame, placed with ns.Mover (/bm unlock). Blizzard's status bars stay in place and are
-- only faded out (alpha), because they belong to Edit Mode and moving or hiding them taints.
local M = ns:NewModule("XPBar")
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("xpbar", { width = 520, height = 10, hideBlizzard = true, alwaysText = false })

local holder, bar, rested, text

local function atMax()
    if IsXPUserDisabled and IsXPUserDisabled() then return true end
    if GameRulesUtil and GameRulesUtil.IsPlayerAtEffectiveMaxLevel then
        return GameRulesUtil.IsPlayerAtEffectiveMaxLevel()
    end
    return false
end

local function update()
    if atMax() then
        holder:Hide()
        return
    end
    holder:Show()
    local cur, max, exhaust = UnitXP("player"), UnitXPMax("player"), GetXPExhaustion()
    bar:SetMinMaxValues(0, max)
    bar:SetValue(cur)
    rested:SetMinMaxValues(0, max)
    -- XP is not on the secret list; the guard keeps this from breaking if that ever changes.
    if ns.IsSecret(cur) or ns.IsSecret(max) or ns.IsSecret(exhaust) then
        rested:SetValue(0)
        text:SetFormattedText("%s / %s", cur, max)
        return
    end
    rested:SetValue(math.min(max, cur + (exhaust or 0)))
    local pct = max > 0 and cur / max * 100 or 0
    if exhaust and exhaust > 0 then
        text:SetFormattedText("Stufe %d  ·  %s / %s  ·  %.1f%%  ·  erholt %.0f%%", UnitLevel("player"),
            BreakUpLargeNumbers(cur), BreakUpLargeNumbers(max), pct, exhaust / max * 100)
    else
        text:SetFormattedText("Stufe %d  ·  %s / %s  ·  %.1f%%", UnitLevel("player"),
            BreakUpLargeNumbers(cur), BreakUpLargeNumbers(max), pct)
    end
end

local function statusBar(parent, color, alpha, level)
    local sb = CreateFrame("StatusBar", nil, parent)
    sb:SetStatusBarTexture(Theme.bar)
    sb:SetStatusBarColor(color[1], color[2], color[3], alpha or 1)
    sb:SetPoint("TOPLEFT", 1, -1)
    sb:SetPoint("BOTTOMRIGHT", -1, 1)
    sb:SetFrameLevel(parent:GetFrameLevel() + level)
    return sb
end

local function build(cfg)
    holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(cfg.width, cfg.height)
    holder:SetFrameStrata("LOW")
    -- DESIGN.md: the lane (Bahn) shows where 100 % lies; a well with a hairline, square (a mark).
    Theme:Plate(holder, { grad = Theme.grad.bar, ring = C.hairStrong, shadow = true })

    -- Rested under the XP fill, both above the holder's plate.
    rested = statusBar(holder, C.lite, 0.22, 1)
    bar = statusBar(holder, C.amber, 1, 2)

    -- Metal sheen of the fill (--fill-tex-kompakt): a light top edge and a dark bottom edge.
    local fill = bar:GetStatusBarTexture()
    local top = bar:CreateTexture(nil, "ARTWORK")
    top:SetTexture(Theme.bar)
    top:SetVertexColor(1, 1, 1, 0.5)
    top:SetHeight(1)
    top:SetPoint("TOPLEFT", fill, "TOPLEFT")
    top:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    local bottom = bar:CreateTexture(nil, "ARTWORK")
    bottom:SetTexture(Theme.bar)
    bottom:SetVertexColor(0, 0, 0, 0.4)
    bottom:SetHeight(1)
    bottom:SetPoint("BOTTOMLEFT", fill, "BOTTOMLEFT")
    bottom:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")

    -- The glow at the end of the bar (--bar-glow, one of the four allowed glows).
    local glow = bar:CreateTexture(nil, "OVERLAY")
    glow:SetTexture(Theme.bar)
    glow:SetBlendMode("ADD")
    glow:SetWidth(8)
    glow:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    glow:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    local e = C.amber
    glow:SetGradient("HORIZONTAL", CreateColor(e[1], e[2], e[3], 0), CreateColor(e[1], e[2], e[3], 0.55))
    local spark = bar:CreateTexture(nil, "OVERLAY")
    local l = C.lite
    spark:SetTexture(Theme.bar)
    spark:SetVertexColor(l[1], l[2], l[3], 1)
    spark:SetWidth(1)
    spark:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    spark:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")

    local h = C.hairStrong
    for i = 1, 9 do
        local tick = bar:CreateTexture(nil, "OVERLAY")
        tick:SetTexture(Theme.bar)
        tick:SetVertexColor(h[1], h[2], h[3], h[4])
        tick:SetWidth(1)
        tick:SetPoint("TOP", holder, "TOPLEFT", cfg.width * i / 10, -1)
        tick:SetPoint("BOTTOM", holder, "BOTTOMLEFT", cfg.width * i / 10, 1)
    end

    text = Theme:Text(bar, nil, C.inkSoft, "hint")
    text:SetPoint("BOTTOM", holder, "TOP", 0, 4)
    text:SetShown(cfg.alwaysText)
    holder:EnableMouse(true)
    holder:SetScript("OnEnter", function() text:Show() end)
    holder:SetScript("OnLeave", function() text:SetShown(cfg.alwaysText) end)

    ns.Mover:Register(holder, "XPBar", { "BOTTOM", "BOTTOM", 0, 6 })
end

local function fadeBlizzard()
    for _, name in ipairs({ "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }) do
        local f = _G[name]
        if f then f:SetAlpha(0) end
    end
end

local EVENTS = { "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD",
    "ENABLE_XP_GAIN", "DISABLE_XP_GAIN" }

function M:OnEnable()
    local cfg = ns.Config:Get("xpbar")
    if not holder then build(cfg) end
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, self, update) end
    if cfg.hideBlizzard then fadeBlizzard() end
    update()
end

function M:OnDisable()
    ns.Events:UnregisterAll(self)
    if holder then holder:Hide() end
end
