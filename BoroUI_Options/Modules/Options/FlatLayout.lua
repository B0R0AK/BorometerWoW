local ns = BoroUI_NS
local L = ns.L

-- Counting and placing the rows of a flat page (FlatSheet.lua).
local P = {}
ns.FlatLayout = P
local Row = ns.FlatRow

local COL, COL_GAP = 290, 28                     -- narrowest column, room between two
local PAD, HEAD_H, CARD_GAP = 12, 38, 12         -- inside a card, its head, room between cards
local PAIR = 8                                   -- cards with at most so many rows may stand side by side

-- Counting ---------------------------------------------------------------------------
-- Per section: rows of the open window, how many of them only "Alles" shows, how many are
-- changed; and the rows that hold for all windows.
function P.Count(f, opts)
    local only = ns.SettingsWindow.Only() and not f.gated
    local all = f.gated or only or ns.SettingsWindow.All()
    for _, sec in ipairs(f.sections) do
        local n = { rows = 0, changed = 0, hidden = 0, hiddenChanged = 0, shared = 0 }
        for _, cell in ipairs(sec.cells) do
            if cell.number and not cell.changed then  -- no part is changed: no list
            elseif Row.Allowed(cell, f.area) then
                n.rows = n.rows + 1
                local hide = cell.more and not all
                if cell.changed then n.changed = n.changed + (cell.number and cell.number() or 1) end
                if hide and not cell.isSub then n.hidden = n.hidden + 1 end
                if hide and cell.changed then n.hiddenChanged = n.hiddenChanged + 1 end
            elseif not only and opts.shared and f.area ~= opts.shared and Row.Allowed(cell, opts.shared) and cell.counts then
                n.shared = n.shared + 1
            end
        end
        sec.n = n
        sec.changed = n.changed
        sec.head.count:SetText(n.changed > 0 and L("%d geändert"):format(n.changed) or "")
        if n.hidden > 0 then
            local text = L("+ %d weitere in „Alles“"):format(n.hidden)
            if n.hiddenChanged > 0 then text = text .. " (" .. L("%d geändert"):format(n.hiddenChanged) .. ")" end
            sec.moreLink:SetText(text)
        end
        if n.shared > 0 then
            sec.sharedLink:SetText(L(opts.sharedText or "Für alle Fenster: %d ›"):format(n.shared))
        end
    end
    if f.onCount then f.onCount() end
end

-- Placing ----------------------------------------------------------------------------
-- Decides what shows; returns the visible sections.
local function choose(f)
    local only = ns.SettingsWindow.Only() and not f.gated
    local all, small = f.gated or only or ns.SettingsWindow.All(), f.small
    local w, out = f.sheetW - PAD * 2, {}
    if small and not (f.smallSec and f.smallSec.n and f.smallSec.n.rows + f.smallSec.n.shared > 0) then f.smallSec = nil end
    for _, sec in ipairs(f.sections) do
        local n = sec.n
        -- A subhead without a row under it goes too.
        local follows, rows = false, 0
        for i = #sec.cells, 1, -1 do
            local cell = sec.cells[i]
            cell.wants = Row.Allowed(cell, f.area) and (all or not cell.more) and (small or not cell.strip)
            if cell.full and not cell.isSub and cell.wants and cell.min > w then cell.wants = false end
            if cell.number and not cell.changed then cell.wants = false end
            -- "Geändert"; keep: a block that shows changes itself.
            if only and not cell.isSub and not (cell.changed or cell.keep) then cell.wants = false end
            if cell.isSub then
                cell.wants = cell.wants and follows
                follows = false
            elseif cell.wants then follows, rows = true, rows + 1 end
        end
        local exists = n.rows + n.shared > 0 and (not f.gated or sec.free == true) and (not only or rows > 0)
        if small and exists and not f.smallSec then f.smallSec = sec end
        sec.exists, sec.count = exists, rows
        sec.visible = exists and not (small and f.smallSec ~= sec)
        sec.open = sec.visible
        sec.card:SetShown(sec.visible)
        sec.head:SetShown(sec.visible)
        sec.moreLink:SetShown(sec.visible and n.hidden > 0)
        sec.sharedLink:SetShown(sec.visible and n.shared > 0)
        for _, cell in ipairs(sec.cells) do
            cell.wants = cell.wants and sec.visible
            cell:SetShown(cell.wants)
        end
        if sec.visible then out[#out + 1] = sec end
    end
    return out
end

-- Whether a card can stand in half the width: few rows, none of them a wide one.
local function narrow(sec)
    if not sec or sec.count > PAIR then return false end
    for _, cell in ipairs(sec.cells) do if cell.wants and Row.IsWide(cell) then return false end end
    return true
end

-- Places a card and its rows, cardW wide; returns its height.
local function placeCard(f, sec, left, top, cardW)
    local x, w, n = left + PAD, cardW - PAD * 2, sec.n
    local two = w >= COL * 2 + COL_GAP
    local cw = two and math.floor((w - COL_GAP) / 2) or w
    sec.y = top
    sec.head:ClearAllPoints()
    sec.head:SetPoint("TOPLEFT", f, "TOPLEFT", x, top - 8)
    sec.head:SetWidth(w)
    local y = top - HEAD_H
    local right, tall = false, 0  -- the next cell takes the right column
    for _, cell in ipairs(sec.cells) do
        if cell.wants then
            local wide = Row.IsWide(cell) or not two
            if wide and right then right, y = false, y - tall end
            local h = Row.Arrange(cell, wide and w or cw)
            if cell.control and cell.control.FitWidth then cell.control:FitWidth(wide and w or cw) end
            if cell.control and cell.control.DynHeight then h = cell.control:DynHeight() or h end
            if cell.full then cell:SetHeight(h) end
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", f, "TOPLEFT", x + (right and cw + COL_GAP or 0), y)
            if wide then y = y - h
            elseif right then right, y = false, y - math.max(tall, h)
            else right, tall = true, h end
        end
    end
    if right then y = y - tall end
    if n.hidden > 0 or n.shared > 0 then
        y = y - 2
        sec.moreLink:ClearAllPoints()
        sec.moreLink:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
        sec.sharedLink:ClearAllPoints()
        -- Side by side with room for both, else one under the other.
        if n.hidden > 0 and two then
            sec.sharedLink:SetPoint("LEFT", sec.moreLink, "RIGHT", 24, 0)
        else
            if n.hidden > 0 and n.shared > 0 then y = y - 20 end
            sec.sharedLink:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
        end
        y = y - 20
    end
    sec.card:ClearAllPoints()
    sec.card:SetPoint("TOPLEFT", f, "TOPLEFT", left, top)
    sec.card:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))  -- under the rows and the light of a jump
    return top - y + 8
end

function P.Place(f, opts)
    P.Count(f, opts)
    local list = choose(f)
    local half = math.floor((f.sheetW - CARD_GAP) / 2)
    local y, i = 0, 1
    while list[i] do
        local a, b = list[i], list[i + 1]
        -- Two short cards of about the same length share the line, as high as the taller one.
        if half - PAD * 2 >= COL and narrow(a) and narrow(b) and math.abs(a.count - b.count) <= 2 then
            local h = math.max(placeCard(f, a, 0, y, half), placeCard(f, b, half + CARD_GAP, y, half))
            a.card:SetSize(half, h)
            b.card:SetSize(half, h)
            y, i = y - h - CARD_GAP, i + 2
        else
            local h = placeCard(f, a, 0, y, f.sheetW)
            a.card:SetSize(f.sheetW, h)
            y, i = y - h - CARD_GAP, i + 1
        end
    end
    -- "Geändert" with nothing to show: a sentence.
    if #list == 0 and not f.empty then
        f.empty = ns.Theme:Text(f, nil, ns.Theme.color.dim, "body")
        f.empty:SetPoint("TOPLEFT", PAD, -8)
        f.empty:SetText(L("Auf dieser Seite steht alles auf der Vorgabe."))
    end
    if f.empty then f.empty:SetShown(#list == 0 and ns.SettingsWindow.Only()) end
    f:SetWidth(f.sheetW)
    f:SetHeight(math.max(30, -y + 10))
    if ns.Settings.Relayout then ns.Settings:Relayout(f) end
    if f.onLayout then f.onLayout() end
end
