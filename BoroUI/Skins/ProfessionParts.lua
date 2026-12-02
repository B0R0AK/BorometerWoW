local _, ns = ...

-- Shared pieces of the profession skins (Skins/Professions.lua for the window, the side tabs and
-- the overview page, Skins/ProfessionsCrafting.lua for the crafting page): the rank bar, the
-- spell buttons, "unlearn" and the rule under a head.
-- Hookless like Skins/Panels.lua: nothing is written into the Lua tables of Blizzard's frames, no
-- hooksecurefunc, no HookScript, no SetScript; their regions only get widget calls for the look.
-- The spell buttons are protected (SecureFrameTemplate): only their regions are touched, the
-- buttons themselves are never anchored, sized, shown or hidden.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local usable = ns.AuctionParts.Usable

local PP = {}
ns.ProfessionParts = PP

local seen = setmetatable({}, { __mode = "k" })   -- anything styled once
local bars = setmetatable({}, { __mode = "k" })   -- rank bar -> { track, plate, fill, text }
local boxes = setmetatable({}, { __mode = "k" })  -- spell button -> plate
local marks = setmetatable({}, { __mode = "k" })  -- unlearn button -> { rest, warn }

function PP.Once(obj)
    if not isWidget(obj) or seen[obj] then return false end
    seen[obj] = true
    return true
end

local function code(c, text)
    return ("|cff%02x%02x%02x%s|r"):format(c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5, text)
end

-- "Blacksmithing 76/150" or "Fishing 76 (+10)/150", perhaps with a coloured note behind it (the
-- trial cap): name, number, note, and the share the number stands for.
function PP.SplitRank(text)
    if type(text) ~= "string" or text == "" then return nil end
    local name, number, note = text:match("^(.-)%s*(%d+[%d%s%(%)%+]*/%s*%d+)(.*)$")
    if not number then return text end
    local have, of = tonumber(number:match("^(%d+)")), tonumber(number:match("(%d+)$"))
    local share = have and of and of > 0 and math.min(have / of, 1) or nil
    return name, number, note, share
end

-- The rank bar (ProfessionsRankBarTemplate): not a StatusBar but a flame flipbook under a mask,
-- with the text on a frame of a fixed level 5. On the pages of the profession window (level 100)
-- that text frame lies under the bar's own art, so the fill's edge covered the text (screenshot
-- 02.12.2026). BoroUI's track is an own child frame above the art: a dark lane, a quiet bronze
-- fill and the text over it, the number in gold. Blizzard's art and text stay where they are,
-- invisible; the share is read from Blizzard's bar (its `ratio`) or from its text.
local TRACK_H = 16
function PP.RankBar(bar)
    if not usable(bar) then return end
    local s = bars[bar]
    if not s then
        for _, key in ipairs({ "Background", "Border", "Fill" }) do Skin.Hide(bar[key]) end
        -- The flare is blended ADD and Blizzard animates its alpha: black adds nothing.
        if CS.IsTexture(bar.Flare) then bar.Flare:SetVertexColor(0, 0, 0) end
        if isWidget(bar.Rank) then Skin.Hide(bar.Rank.Text) end
        local left = type(bar.overrideFillAnchorLeft) == "number" and bar.overrideFillAnchorLeft or 5
        local track = CreateFrame("Frame", nil, bar)
        track:SetPoint("TOPLEFT", bar, "TOPLEFT", left, -4)
        track:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -(left + 2), -4)
        track:SetHeight(TRACK_H)
        s = { track = track, inset = 2 * left + 2 }
        s.plate = Theme:Plate(track, { radius = R.mark, fill = C.wellDeep, ring = C.hairStrong, keepRing = true })
        s.fill = track:CreateTexture(nil, "ARTWORK")
        s.fill:SetTexture(Theme.bar)
        s.fill:SetVertexColor(C.deep[1], C.deep[2], C.deep[3], 1)
        s.fill:SetPoint("TOPLEFT", track, "TOPLEFT", 1, -1)
        s.fill:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 1, 1)
        s.text = Theme:Text(track, Theme.fs.xs, C.inkSoft, "label")
        s.text:SetPoint("CENTER", track, "CENTER", 0, 0)
        bars[bar] = s
    end
    local raw = isWidget(bar.Rank) and isWidget(bar.Rank.Text) and bar.Rank.Text:GetText()
    local name, number, note, share = PP.SplitRank(raw)
    if number then
        s.text:SetText(code(C.inkSoft, name) .. "  " .. code(C.gold, number) .. (note or ""))
    else
        s.text:SetText(name or "")
    end
    local ratio = type(bar.ratio) == "number" and bar.ratio or share or 0
    local width = (bar:GetWidth() or 0) - s.inset - 2
    s.ratio = ratio
    if ratio > 0 and width > 0 then
        s.fill:SetWidth(math.max(1, width * math.min(ratio, 1)))
        s.fill:Show()
    else
        s.fill:Hide()
    end
end
function PP.BarOf(bar) return bars[bar] end  -- tests

-- A spell button of the overview (ProfessionButtonTemplate, protected): the slot frames go, the
-- symbol sits in one dark box, the pointer shows as the button's own highlight. Blizzard sets the
-- name's colour on every update; the inks come back with every paint.
function PP.SpellButton(b)
    if not usable(b) then return end
    if not boxes[b] then
        Skin.Hide(b.IconBorder)
        Skin.Hide(b.IconTextureOverlay)
        local pushed = type(b.GetPushedTexture) == "function" and b:GetPushedTexture()
        if CS.IsTexture(pushed) then pushed:SetAlpha(0) end
        local h = type(b.GetHighlightTexture) == "function" and b:GetHighlightTexture()
        if CS.IsTexture(h) then Parts.Wash(h, 3) end
        boxes[b] = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = 2, keepRing = true })
    end
    Parts.Ink(b.spellString, "label", C.text)
    Parts.Ink(b.subSpellString, "hint", C.dim)
end
function PP.BoxOf(b) return boxes[b] end  -- tests

-- "Unlearn": Blizzard's red cross becomes a quiet "×" in ash; under the pointer a second glyph in
-- the HIGHLIGHT layer warns (the client shows that layer itself, no script).
function PP.Unlearn(b)
    if not usable(b) or marks[b] then return end
    Skin.Hide(b.Icon)
    Skin.Hide(b.Overlay)
    local rest = Theme:Text(b, 18, C.dimmer, "label")
    rest:SetPoint("CENTER", 0, 1)
    rest:SetText("×")
    local warn = b:CreateFontString(nil, "HIGHLIGHT")
    Theme:SetRole(warn, "label", C.neg, 18)
    warn:SetPoint("CENTER", 0, 1)
    warn:SetText("×")
    marks[b] = { rest = rest, warn = warn }
end
function PP.MarkOf(b) return marks[b] end  -- tests

-- A hairline across a panel, `y` px under its top (the rule under a head).
function PP.Rule(f, y, pad)
    local t = f:CreateTexture(nil, "BORDER")
    t:SetTexture(Theme.bar)
    local c = C.hairStrong
    t:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    Theme:PixelLine(t, true)
    t:SetPoint("TOPLEFT", f, "TOPLEFT", pad or 16, -y)
    t:SetPoint("TOPRIGHT", f, "TOPRIGHT", -(pad or 16), -y)
    return t
end
