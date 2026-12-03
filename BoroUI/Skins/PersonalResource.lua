local _, ns = ...

-- The personal resource display: a dark lane under each bar, flat fills, texts in Anton.
-- Values, colours and the class resource stay Blizzard's; nothing is read or compared.
-- No field, script or hook; set once, nothing listens.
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

-- `host`: the frame the lane is drawn on (the bar or the health bar's container).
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
