local _, ns = ...

-- The parts only a row of the form "Feine Linie" has (row.line): the number split into a large and a
-- small one, and a slanted symbol. Amounts can be secret (hidden from addons in combat): they go
-- unread through the game's own AbbreviateLargeNumbers into a text.
local DMS, Theme = ns.DamageMeterSkin, ns.Theme
local C = Theme.color
local plain = ns.IsPlain

local SMALL = 0.46    -- size of the small number, as a share of the large one
local NOTHING = " "   -- the name ends at the small text, and an empty text has no place of its own

-- The two numbers of a row as texts, or nil when Blizzard's single text has to stay.
local function numbers(entry)
    local value, recap = entry.value, entry.deathRecapID
    if not value or (plain(recap) and recap ~= 0) then return end  -- a death shows a time
    local perSecond, first = entry.valuePerSecond, entry.showsValuePerSecondAsPrimary
    local main, second = value, perSecond
    if perSecond and plain(first) and first == true then main, second = perSecond, value end
    if DMS.IsSpellRow(entry) then
        -- The share has to be worked out: only with amounts that may be read.
        local total = entry.sessionTotalValue
        if not (plain(value) and plain(total) and total > 0) then return end
        return AbbreviateLargeNumbers(main), ("%d\194\160%%"):format(math.floor(value / total * 100 + 0.5))
    end
    -- Format chosen in Edit Mode: 0 one number, 1 with the second, 2 with a share too (stays one text).
    local kind = entry.numberDisplayType or 0
    if not plain(kind) or kind > 1 then return end
    local off = entry.suppressValuePerSecond
    if kind == 0 or not second or (plain(off) and off == true) then return AbbreviateLargeNumbers(main), NOTHING end
    return AbbreviateLargeNumbers(main), AbbreviateLargeNumbers(second)
end

-- After Blizzard wrote its text ("12.2K (271)"): the large number there, the other one in ours.
function DMS.SplitValue(entry)
    local r, d = DMS.LayoutOf(entry), DMS._deco[entry]
    if not d.small then return end
    local main, second
    if r.on and r.line then main, second = numbers(entry) end
    if main then
        entry.StatusBar.Value:SetText(main)
    elseif d.split and type(entry.GetValueText) == "function" then
        -- Blizzard's text again. GetValueText only reads; with secret amounts it fails, and Blizzard's
        -- next refresh writes the text.
        local ok, text = pcall(entry.GetValueText, entry)
        if ok then entry.StatusBar.Value:SetText(text) end
    end
    d.small:SetText(second or NOTHING)
    d.split = main ~= nil
end

-- The small text left of the number; nil and hidden in every other layout. scale: Blizzard's text scale.
function DMS.SmallText(entry, r, scale)
    local d, bar = DMS._deco[entry], entry.StatusBar
    if not (r.on and r.line and r.value) then
        if d.small then d.small:Hide() end
        return
    end
    if not d.small then
        d.small = bar:CreateFontString(nil, "OVERLAY")
        Theme:SetRole(d.small, "hint", C.dim)
        DMS.SplitValue(entry)
    end
    if scale and d.small.SetTextScale then d.small:SetTextScale(scale) end
    d.small:ClearAllPoints()
    d.small:SetPoint("BOTTOMRIGHT", bar.Value, "BOTTOMLEFT", -7, 2)
    d.small:SetShown(r.value.show ~= false)
    return d.small
end
function DMS.SmallSize(size) return math.min(size - 1, math.max(10, math.floor(size * SMALL))) end

-- How far a slanted symbol of this layout reaches past its own frame, on each side.
function DMS.IconOut(r, size) return r.icon.slant and ns.SlantIcon.Out(size) or 0 end

-- Gives the symbol of a row the slanted shape; size nil: square again.
function DMS.SlantIcon(d, size)
    if not d.icon or d.slant == size then return end
    d.slant = size
    d.slantParts = d.slantParts or { icon = d.icon, plate = d.iconPlate }
    ns.SlantIcon.Apply(d.iconFrame, d.slantParts, size or 0, size ~= nil, C.pitch, true)
    if not size then d.icon:SetAllPoints(d.iconFrame) end
end
