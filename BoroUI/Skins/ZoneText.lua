local _, ns = ...

-- The zone name in the middle of the screen when the zone changes (Blizzard_FrameXML ZoneText.xml:
-- ZoneTextString and PVPInfoTextString in ZoneTextFrame, SubZoneTextString and PVPArenaTextString
-- in SubZoneTextFrame; wish 02.12.2026). Blizzard's ZoneText.lua only sets text and colour (the
-- colour says what kind of ground it is: sanctuary, friendly, hostile, contested), never the font.
-- So the four lines get BoroUI's type once: the zone in the display face, the lines below in the
-- text face. Place, fading and colours stay Blizzard's. No hook, no field, no script.
local Skin = ns.Skin
local Theme = ns.Theme

local Z = {}
ns.ZoneTextSkin = Z

-- line -> face, size, flags
Z.LINES = {
    ZoneTextString = { "display", Theme.fs.x2 + 6 },
    SubZoneTextString = { "display", Theme.fs.xl + 1 },
    PVPInfoTextString = { "bodyBold", Theme.fs.lg },
    PVPArenaTextString = { "bodyBold", Theme.fs.lg },
}

function Z.Apply()
    for name, spec in pairs(Z.LINES) do
        local fs = rawget(_G, name)
        if type(fs) == "table" and type(fs.SetFont) == "function"
            and not (type(fs.IsForbidden) == "function" and fs:IsForbidden()) then
            fs:SetFont(Theme[spec[1]], spec[2], "OUTLINE")
            Theme:ApplyShadow(fs, 1, 0.9)
        end
    end
end

Skin:Register("ZoneText", nil, Z.Apply)
