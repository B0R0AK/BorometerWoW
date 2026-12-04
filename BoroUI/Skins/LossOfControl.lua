local _, ns = ...

-- Loss of control (stun, silence, ...): no background, icon with a fine edge, own inks and faces.
-- Blizzard's shadow and red lines only turn invisible; no hook, no field, no script.
local Skin, Theme = ns.Skin, ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local LC = {}
ns.LossOfControlSkin = LC

function LC.Apply()
    local f = rawget(_G, "LossOfControlFrame")
    if not isWidget(f) or (type(f.IsForbidden) == "function" and f:IsForbidden()) or not Skin.Once(f) then return end
    Skin.Hide(f.blackBg)
    Skin.Hide(f.RedLineTop)
    Skin.Hide(f.RedLineBottom)

    if isWidget(f.Icon) then
        f.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local edge = CreateFrame("Frame", nil, f)
        edge:SetPoint("TOPLEFT", f.Icon, "TOPLEFT", -1, 1)
        edge:SetPoint("BOTTOMRIGHT", f.Icon, "BOTTOMRIGHT", 1, -1)
        Theme:Plate(edge, { radius = R.control, fill = C.comb, alpha = 0, ring = C.hairStrong, keepRing = true })
    end
    local cd = f.Cooldown
    if isWidget(cd) and type(cd.SetSwipeColor) == "function" then cd:SetSwipeColor(0, 0, 0, 0.62) end

    -- Name in the display face, the number in gold, the unit quiet; a shadow carries them over the world.
    local t = f.TimeLeft
    local texts = { { f.AbilityName, "section", C.text } }
    if isWidget(t) then
        texts[2] = { t.NumberText, "section", C.gold }
        texts[3] = { t.SecondsText, "label", C.text }
    end
    for _, e in ipairs(texts) do
        -- Blizzard's own size stays: a smaller face would be scaled up and turn blocky.
        local size
        if isWidget(e[1]) and type(e[1].GetFont) == "function" then
            local _, was = e[1]:GetFont()
            local role = Theme.roles[e[2]]
            if type(was) == "number" and role and was > role[2] then size = was end
        end
        if size and type(e[1].SetFont) == "function" then
            Theme:SetRole(e[1], e[2], e[3], size)
        else
            Skin.Font(e[1], e[2], e[3])
        end
        if isWidget(e[1]) and type(e[1].SetShadowOffset) == "function" then Theme:ApplyShadow(e[1], 1, 0.9) end
    end
    LC.done = true
end

Skin:Register("LossOfControl", nil, LC.Apply)
