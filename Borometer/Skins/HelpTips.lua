local _, ns = ...

-- Blizzard's help tips (HelpTip, Blizzard_SharedXML/HelpTip.xml: HelpTipTemplate on
-- GlowBoxTemplate; wish 30.11.2026). Every hint bubble comes from one pool (HelpTip.framePool), so
-- one skin covers all of them: the yellow glow box off, a dark Borometer card with the gold ring
-- (a hint is the one thing asking for attention), the arrow in gold without its glow, the close
-- button as the quiet glyph, the Okay button as a Borometer button. The text stays Blizzard's
-- white. Frames are pooled and reused: styled once each, after HelpTip:Show.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local function style(tip)
    if not isWidget(tip) or not Skin.Once(tip) then return end
    Skin.StripTextures(tip)
    if isWidget(tip.BG) then tip.BG:SetAlpha(0) end
    Theme:Plate(tip, { radius = Theme.radius.popover, grad = Theme.grad.surfTip, ring = C.gold, lit = true, shadow = true })
    local arrow = tip.Arrow
    if isWidget(arrow) then
        if isWidget(arrow.Glow) then arrow.Glow:SetAlpha(0) end
        if isWidget(arrow.Arrow) then
            Skin.Tint(arrow.Arrow, C.gold, true)
            -- Blizzard's arrow is sized for its glow box; on the slimmer card it read as a heavy
            -- chevron (tested 30.11.2026). Smaller, a little softer.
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
    if isWidget(tip.Text) then Skin.Font(tip.Text, "label", C.text) end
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
