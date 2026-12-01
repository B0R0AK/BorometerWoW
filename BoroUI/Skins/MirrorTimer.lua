local _, ns = ...

-- Breath, fatigue and feign death bars (wish 01.12.2026, screenshot of "Breath"). Read from
-- Forever's Blizzard_MirrorTimer/Mainline: MirrorTimerContainer holds three MirrorTimerTemplate
-- frames (mirrorTimers) with a StatusBar, a text box under it (TextBorder), an unnamed background
-- and the cast bar frame art (Border). Setup sets the bar atlas per timer on every start, so a
-- post-hook puts the flat bar and the colour back: breath in shield blue (C.info, water), fatigue
-- amber (a warning), death and feign death dim. The bar and its label become one Borometer card.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local COLORS = { BREATH = "info", EXHAUSTION = "amber", DEATH = "dim", FEIGNDEATH = "dim" }

local function paint(timer)
    local bar = timer.StatusBar
    if not isWidget(bar) then return end
    bar:SetStatusBarTexture(Theme.bar)
    local c = C[COLORS[timer.timer] or "info"]
    bar:SetStatusBarColor(c[1], c[2], c[3], 1)
end

local function skin(timer)
    if not isWidget(timer) or not Skin.Once(timer) then return end
    for i = 1, timer:GetNumRegions() do
        local r = select(i, timer:GetRegions())
        if isWidget(r) and r ~= timer.Text and r:IsObjectType("Texture") then r:SetAlpha(0) end
    end
    Skin.Hide(timer.TextBorder)
    Skin.Hide(timer.Border)
    local bar = timer.StatusBar
    -- The card spans bar and label (TextBorder covers both), the bar sits in a dark well.
    Theme:Plate(timer, { anchor = isWidget(timer.TextBorder) and timer.TextBorder or bar, inset = -4,
        radius = Theme.radius.control, fill = C.comb, alpha = 0.92, ring = C.hairStrong, shadow = "soft" })
    if isWidget(bar) then Theme:Plate(timer, { anchor = bar, fill = C.wellDeep, ring = false, base = 4 }) end
    Skin.Font(timer.Text, "labelBold", C.text)
    if type(timer.Setup) == "function" then hooksecurefunc(timer, "Setup", paint) end
    paint(timer)
end

Skin:Register("MirrorTimer", "Blizzard_MirrorTimer", function()
    local box = MirrorTimerContainer
    if not isWidget(box) then return end
    for _, timer in ipairs(type(box.mirrorTimers) == "table" and box.mirrorTimers or {}) do skin(timer) end
end)
