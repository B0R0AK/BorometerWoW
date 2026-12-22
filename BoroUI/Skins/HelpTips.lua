local _, ns = ...

-- Blizzard's help tips (one pool): a dark card with the gold ring, quiet close, BoroUI button.
-- Pooled frames are styled once each, after HelpTip:Show.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local function style(tip)
    if not isWidget(tip) then return end
    -- Blizzard sets the text colour again each time a tip from the pool is shown.
    if isWidget(tip.Text) then Skin.Font(tip.Text, "label", C.text) end
    if not Skin.Once(tip) then return end
    Skin.StripTextures(tip)
    if isWidget(tip.BG) then tip.BG:SetAlpha(0) end
    Theme:Plate(tip, { radius = Theme.radius.popover, grad = Theme.grad.surfTip, ring = C.gold, lit = true })
    local arrow = tip.Arrow
    if isWidget(arrow) then
        if isWidget(arrow.Glow) then arrow.Glow:SetAlpha(0) end
        if isWidget(arrow.Arrow) then
            Skin.Tint(arrow.Arrow, C.gold, true)
            -- Blizzard's arrow is sized for its glow box: smaller and softer on the card.
            arrow.Arrow:SetScale(0.6)
            arrow.Arrow:SetAlpha(0.85)
        end
    end
    local close = tip.CloseButton
    if isWidget(close) then
        if isWidget(close.Texture) then close.Texture:SetAlpha(0) end
        Skin.CloseButton(close)
    end
    if isWidget(tip.OkayButton) then Skin.Button(tip.OkayButton) end
end

local function styleActive()
    local pool = HelpTip and HelpTip.framePool
    if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
    for tip in pool:EnumerateActive() do ns.Debug.Guard("Skin:HelpTips", style, tip) end
end

Skin:Register("HelpTips", nil, function()
    if type(HelpTip) ~= "table" or type(HelpTip.Show) ~= "function" then return end
    hooksecurefunc(HelpTip, "Show", styleActive)
    styleActive()
end)
