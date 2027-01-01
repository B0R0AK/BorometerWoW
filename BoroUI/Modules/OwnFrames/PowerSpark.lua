local _, ns = ...

-- A light at the end of the player's power fill. It hangs on the fill's own texture, so the game moves it
-- with the bar: no value is read (it may be a secret value, one addons can show but not read in combat)
-- and no script runs per frame.
local OF = ns.OwnFramesModule
local C = ns.Theme.color
local WIDTH = 14

local function build(f)
    if f.key ~= "player" or not f.power then return end
    -- At an empty bar the light would stand out on the left: this frame cuts it off.
    local clip = CreateFrame("Frame", nil, f.power)
    clip:SetAllPoints(f.power)
    clip:SetClipsChildren(true)
    local t = clip:CreateTexture(nil, "OVERLAY")
    t:SetTexture(ns.Theme.bar)
    t:SetBlendMode("ADD")
    t:SetGradient("HORIZONTAL", CreateColor(C.lite[1], C.lite[2], C.lite[3], 0), CreateColor(C.inkHi[1], C.inkHi[2], C.inkHi[3], 0.55))
    t:SetWidth(WIDTH)
    f.powerSpark = t
end

-- Inside the fill, at its right end; the masks of the designs "Rund" and "Plakat" cut it with the fill.
local function layout(f)
    local t = f.powerSpark
    if not t then return end
    local fill = f.power:GetStatusBarTexture()
    t:ClearAllPoints()
    t:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0)
    t:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
    t:SetShown(ns.Config:Get("ownframes").powerSpark ~= false)
end

OF.Elements:Register({ name = "powerSpark", order = 66, buildOrder = 47, layoutOrder = 57, build = build, layout = layout })
