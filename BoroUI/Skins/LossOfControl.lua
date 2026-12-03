local _, ns = ...

-- Loss of control (stun, silence, ...): BoroUI's plate behind Blizzard's frame, own inks and faces.
-- Blizzard's shadow and red lines only turn invisible; no hook, no field, no script.
local Skin, Theme = ns.Skin, ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local LC = {}
ns.LossOfControlSkin = LC

local PAD, HEIGHT = 12, 66

function LC.Apply()
    local f = rawget(_G, "LossOfControlFrame")
    if not isWidget(f) or (type(f.IsForbidden) == "function" and f:IsForbidden()) or not Skin.Once(f) then return end
    Skin.Hide(f.blackBg)
    Skin.Hide(f.RedLineTop)
    Skin.Hide(f.RedLineBottom)

    -- The block of icon and texts is centred in the frame: LEFT at the icon and CENTER at the frame
    -- give the plate its width without measuring a text.
    local back = CreateFrame("Frame", nil, f)
    back:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1))
    back:SetHeight(HEIGHT)
    if isWidget(f.Icon) then
        back:SetPoint("LEFT", f.Icon, "LEFT", -PAD, 0)
        back:SetPoint("CENTER", f, "CENTER", 0, 0)
    else
        back:SetPoint("TOPLEFT", f, "TOPLEFT", -PAD, 4)
        back:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", PAD, -4)
    end
    local n = C.neg
    LC.plate = Theme:Plate(back, { radius = R.surface, fill = C.pitch, alpha = 0.84, ring = { n[1], n[2], n[3], 0.55 },
        keepRing = true, shadow = "soft" })
    LC.back = back

    if isWidget(f.Icon) then
        f.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local edge = CreateFrame("Frame", nil, f)
        edge:SetPoint("TOPLEFT", f.Icon, "TOPLEFT", -1, 1)
        edge:SetPoint("BOTTOMRIGHT", f.Icon, "BOTTOMRIGHT", 1, -1)
        Theme:Plate(edge, { radius = R.control, fill = C.comb, alpha = 0, ring = C.hairStrong, keepRing = true })
    end
    local cd = f.Cooldown
    if isWidget(cd) and type(cd.SetSwipeColor) == "function" then cd:SetSwipeColor(0, 0, 0, 0.62) end

    -- Name in the display face, the number in gold, the unit quiet.
    Skin.Font(f.AbilityName, "section", C.text)
    local t = f.TimeLeft
    if isWidget(t) then
        Skin.Font(t.NumberText, "section", C.gold)
        Skin.Font(t.SecondsText, "label", C.inkSoft)
    end
end

Skin:Register("LossOfControl", nil, LC.Apply)
