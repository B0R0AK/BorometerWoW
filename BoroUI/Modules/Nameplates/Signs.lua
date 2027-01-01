local _, ns = ...

-- Small signs and numbers on a nameplate (the small frame over a unit): the quest sign, the game's
-- sign on the unit the player would interact with (a bag on loot), and the player's threat as a
-- number and as a percent. Threat numbers can be "secret values" (hidden from addons): they are
-- only formatted by the game, never read.
local M = ns.Nameplates
local Theme = ns.Theme
local C = Theme.color
local Sign = Theme.plateSign
local plain = ns.IsPlain
local place, font, ink = M.Place, M.Font, M.Ink

M.QUEST_STYLES = { { "atlas", "Bild des Spiels" }, { "text", "Schlichtes „!“" }, { "off", "Aus" } }

function M.SignsLayout(f, d)
    local p = d.parts
    -- The text "!" keeps the sign's place (the designer moves it); the game's picture lies over it.
    font(f.quest, Theme.display, p.quest.size, Sign.quest)
    f.quest:SetText("!")
    f.questPic = f.questArt and p.quest.style ~= "text"
    f.quest:SetAlpha(f.questPic and 0 or 1)
    f.quest:Hide()
    f.questIcon:SetSize(p.quest.size + 6, p.quest.size + 6)
    f.questIcon:ClearAllPoints()
    f.questIcon:SetPoint("CENTER", f.quest, "CENTER", 0, 0)
    f.questIcon:Hide()
    -- The quest's progress stands under the quest sign, or at a place of its own.
    font(f.questText, Theme.display, p.questText.size, Sign.quest)
    f.questText:ClearAllPoints()
    if p.questText.point then
        place(f, f.questText, p.questText)
    else
        f.questText:SetPoint("TOP", f.quest, "BOTTOM", p.questText.x or 0, (p.questText.y or 0) - 1)
    end
    f.questText:Hide()
    f.loot:SetSize(p.loot.size, p.loot.size)
    place(f, f.loot, p.loot, "TOPRIGHT", "BOTTOMLEFT", -M.PAD, -M.GAP)
    f.loot:Hide()
    -- The threat numbers stand under the plate, below the room of the cast bar.
    local below = M.GAP + (p.cast.show and p.cast.height + p.cast.size + 2 * M.GAP + 2 or 0)
    font(f.threatValue, Theme.display, p.threatValue.size, C.text)
    font(f.threatPercent, Theme.display, p.threatPercent.size, C.text)
    place(f, f.threatValue, p.threatValue, "TOPLEFT", "BOTTOMLEFT", 0, -below)
    place(f, f.threatPercent, p.threatPercent, "TOPRIGHT", "BOTTOMRIGHT", 0, -below)
    f.threatValue:Hide()
    f.threatPercent:Hide()
end

-- The quest sign: this unit belongs to a quest of the player.
function M.PaintQuest(f, on)
    local d = M.Design()
    local show = on and d ~= nil and d.parts.quest.show and d.parts.quest.style ~= "off" and not f.nameOnly
    f.quest:SetShown(show)
    f.questIcon:SetShown(show and f.questPic)
end

-- The units the game can point at without a click ("soft target"), each with Blizzard's own switch.
-- Only the interaction counts (loot, a quest object): the sword on an enemy says nothing new.
local SOFT = { { "softinteract", "SoftTargetIconInteract" } }
local function switched(cvar)
    local v = C_CVar and C_CVar.GetCVarBool and C_CVar.GetCVarBool(cvar)
    return plain(v) and v == true
end

-- The sign of the interaction, as Blizzard's own plate shows it: the game draws the picture of the
-- mouse cursor for this unit into BoroUI's texture and says whether there is one.
function M.Loot(f)
    local t, on = f.loot, false
    local draw = rawget(_G, "SetUnitCursorTexture")
    if draw and M.Design().parts.loot.show then
        for _, s in ipairs(SOFT) do
            local same = UnitIsUnit(f.unit, s[1])
            if plain(same) and same == true and switched(s[2]) then
                local ok, has = pcall(draw, t, f.unit, nil, nil, true)
                on = ok and plain(has) and has == true
                break
            end
        end
    end
    t:SetShown(on)
end

-- The threat numbers. c: the threat colour or nil; pct and value come unread from the game (value
-- already shortened by it). type() tells a missing one from a hidden one without reading it.
function M.PaintThreatText(f, c, pct, value)
    local p = M.Design().parts
    local bars = not f.nameOnly
    local showPct = bars and p.threatPercent.show and type(pct) ~= "nil"
    local showValue = bars and p.threatValue.show and type(value) ~= "nil"
    f.threatPercent:SetShown(showPct)
    f.threatValue:SetShown(showValue)
    if showPct then
        f.threatPercent:SetFormattedText("%.0f%%", pct)
        ink(f.threatPercent, c or C.text)
    end
    if showValue then
        f.threatValue:SetFormattedText("%s", value)
        ink(f.threatValue, c or C.text)
    end
end
