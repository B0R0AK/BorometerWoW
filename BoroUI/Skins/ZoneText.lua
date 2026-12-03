local _, ns = ...

-- The zone name on screen: BoroUI's type once on the four lines. No hook, no field, no script.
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
