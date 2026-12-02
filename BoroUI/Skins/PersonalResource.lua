local _, ns = ...

-- The personal resource display (Blizzard_PersonalResourceDisplay, the same file in Retail and
-- WoW Forever: PersonalResourceDisplayFrame, in 12.x an Edit Mode system of its own with health,
-- power, an alternate power bar and the class resource). Wish 02.12.2026: "Personalresource
-- display auch" - the bars in BoroUI's bar picture.
-- Each bar (PersonalResourceStatusBar, a TextStatusBar): Blizzard's background atlas turns
-- invisible and BoroUI's dark lane with a hairline lies under the bar; health and power get the
-- theme's flat fill; the three texts (TextString, LeftText, RightText) are set in Anton.
-- What stays Blizzard's: every value and text (the client fills the bars and writes the numbers;
-- nothing is read or compared here), the colours (health green or class colour, power by type:
-- both are Edit Mode's and the game's meaning), heal prediction, absorbs, the cost preview, the
-- spark animations, the alternate power bar's fill (its atlas is set again by its class mixin)
-- and the class resource (combo points and the like: Blizzard's own art, not restyled).
-- Width, heights, spacing, scale, opacity and what is hidden are Edit Mode's settings; the lanes
-- are anchored to the bars and follow them.
-- Nothing is written into Blizzard's tables, no script, no hook, none of its Lua methods called.
-- The look is set once: none of Blizzard's updates sets the texture, the alpha or the font again,
-- so nothing listens and nothing ticks.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain

local PR = {}
ns.PersonalResourceSkin = PR

local BG_ATLAS = "UI-HUD-CoolDownManager-Bar-BG"
local TEXTS = { "TextString", "LeftText", "RightText" }
local lanes = setmetatable({}, { __mode = "k" })  -- Blizzard's bar -> BoroUI's lane
local scratch = {}

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end

-- `host`: the frame the lane is drawn on (the bar itself, or the health bar's container, which
-- keeps its width while the health bar shrinks with a lowered maximum).
local function dress(bar, host, fill)
    if lanes[bar] or not usable(bar) or type(bar.SetStatusBarTexture) ~= "function" then return end
    host = usable(host) and host or bar
    -- The background atlas is the template's one nameless texture; found by its atlas.
    local n = type(bar.GetRegions) == "function" and Skin.Collect(scratch, bar:GetRegions()) or 0
    for i = 1, n do
        local r = scratch[i]
        if usable(r) and type(r.GetAtlas) == "function" then
            local atlas = r:GetAtlas()
            if IsPlain(atlas) and atlas == BG_ATLAS then r:SetAlpha(0) end
        end
    end
    local lane = { host = host }
    lane.plate = Theme:Plate(host, { radius = R.mark, grad = Theme.grad.bar, ring = C.hairStrong, keepRing = true,
        inset = -1 })
    if fill then
        bar:SetStatusBarTexture(Theme.bar)
        lane.fill = true
    end
    for _, key in ipairs(TEXTS) do
        local fs = bar[key]
        if usable(fs) and type(fs.SetFont) == "function" then
            fs:SetFont(Theme.display, Theme.fs.micro, "OUTLINE")
            fs:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
        end
    end
    lanes[bar] = lane
    return lane
end
function PR.LaneOf(bar) return lanes[bar] end  -- tests

Skin:Register("PersonalResource", "Blizzard_PersonalResourceDisplay", function()
    local f = rawget(_G, "PersonalResourceDisplayFrame")
    if PR.on or not usable(f) then return end
    PR.on = true
    local box = f.HealthBarsContainer
    if usable(box) then dress(box.healthBar, box, true) end
    dress(f.PowerBar, nil, true)
    dress(f.AlternatePowerBar, nil, false)
end)
