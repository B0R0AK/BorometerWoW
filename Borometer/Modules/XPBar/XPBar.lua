local _, ns = ...

-- Experience bar in Ember style: XP fill, rested overlay, ten-percent ticks, text on hover.
-- Own frame, placed with ns.Mover (/bm unlock). Blizzard's bars are hidden through their manager
-- (see hideBlizzard); the Edit Mode containers themselves are never moved.
local M = ns:NewModule("XPBar")
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("xpbar", { width = 520, height = 10, hideBlizzard = true, alwaysText = false })

local holder, bar, rested, text
local hidden = false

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

-- The text goes on the side facing the screen centre: above the bar in the lower half, below it in
-- the upper half (tested 30.11.2026: dragged to the top edge, the text above was cut off).
local function placeText()
    if not text then return end
    local _, y = holder:GetCenter()
    local top = UIParent:GetHeight()
    text:ClearAllPoints()
    if y and top and y > top / 2 then
        text:SetPoint("TOP", holder, "BOTTOM", 0, -4)
    else
        text:SetPoint("BOTTOM", holder, "TOP", 0, 4)
    end
end

local function build(cfg)
    holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(cfg.width, cfg.height)
    holder:SetFrameStrata("LOW")
    -- DESIGN.md: the lane (Bahn) shows where 100 % lies; a well with a hairline, square (a mark).
    Theme:Plate(holder, { grad = Theme.grad.bar, ring = C.hairStrong })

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
    M._text = text  -- for tests
    placeText()
    text:SetShown(cfg.alwaysText)
    holder:SetClampedToScreen(true)
    holder:EnableMouse(true)
    holder:SetScript("OnEnter", function()
        placeText()
        text:Show()
    end)
    holder:SetScript("OnLeave", function() text:SetShown(cfg.alwaysText) end)

    ns.Mover:Register(holder, "XPBar", { "BOTTOM", "BOTTOM", 0, 6 }, "Erfahrungsbalken")
    -- After a move (Mover re-applies the point) the side of the text may change.
    hooksecurefunc(holder, "SetPoint", placeText)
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
    "ENABLE_XP_GAIN", "DISABLE_XP_GAIN" }

function M:OnEnable()
    local cfg = ns.Config:Get("xpbar")
    if not holder then build(cfg) end
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, self, update) end
    if cfg.hideBlizzard and not hidden then
        hidden = true
        hideBlizzard()
    end
    update()
end

function M:OnDisable()
    ns.Events:UnregisterAll(self)
    if holder then holder:Hide() end
end
