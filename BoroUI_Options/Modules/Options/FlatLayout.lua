local ns = BoroUI_NS
local L = ns.L

-- Counting and placing the rows of a flat page (FlatSheet.lua).
local P = {}
ns.FlatLayout = P
local Row = ns.FlatRow

local COL, COL_GAP = 290, 28                     -- narrowest column, room between two
local LEFT, HEAD_H, SEC_GAP = 12, 34, 16

-- Counting ---------------------------------------------------------------------------
-- Per section: rows of the open window, how many of them only "Alles" shows, how many are
-- changed; and the rows that hold for all windows.
function P.Count(f, opts)
    local all = f.gated or ns.SettingsWindow.All()
    for _, sec in ipairs(f.sections) do
        local n = { rows = 0, changed = 0, hidden = 0, hiddenChanged = 0, shared = 0 }
        for _, cell in ipairs(sec.cells) do
            if Row.Allowed(cell, f.area) then
                n.rows = n.rows + 1
                local hide = cell.more and not all
                if cell.changed then n.changed = n.changed + 1 end
                if hide and not cell.isSub then n.hidden = n.hidden + 1 end
                if hide and cell.changed then n.hiddenChanged = n.hiddenChanged + 1 end
            elseif opts.shared and f.area ~= opts.shared and Row.Allowed(cell, opts.shared) and cell.counts then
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
function P.Place(f, opts)
    P.Count(f, opts)
    local all, w = f.gated or ns.SettingsWindow.All(), f.sheetW - LEFT
    local small = f.small
    local two = w >= COL * 2 + COL_GAP
    local cw = two and math.floor((w - COL_GAP) / 2) or w
    local y = -4
    if small and not (f.smallSec and f.smallSec.n and f.smallSec.n.rows + f.smallSec.n.shared > 0) then f.smallSec = nil end
    for _, sec in ipairs(f.sections) do
        local n = sec.n
        local exists = n.rows + n.shared > 0 and (not f.gated or sec.free == true)
        if small and exists and not f.smallSec then f.smallSec = sec end
        sec.exists = exists
        sec.visible = exists and not (small and f.smallSec ~= sec)
        sec.open = sec.visible
        sec.head:SetShown(sec.visible)
        sec.moreLink:SetShown(sec.visible and n.hidden > 0)
        sec.sharedLink:SetShown(sec.visible and n.shared > 0)
        -- A subhead without a row under it goes too.
        local follows = false
        for i = #sec.cells, 1, -1 do
            local cell = sec.cells[i]
            cell.wants = sec.visible and Row.Allowed(cell, f.area) and (all or not cell.more)
            if cell.full and not cell.isSub and cell.wants and cell.min > w then cell.wants = false end
            if cell.isSub then
                cell.wants = cell.wants and follows
                follows = false
            elseif cell.wants then follows = true end
        end
        if sec.visible then
            sec.y = y
            sec.head:ClearAllPoints()
            sec.head:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT, y)
            sec.head:SetWidth(w)
            y = y - HEAD_H
        end
        local right, tall = false, 0  -- the next cell takes the right column
        for _, cell in ipairs(sec.cells) do
            cell:SetShown(cell.wants)
            if cell.wants then
                local wide = Row.IsWide(cell) or not two
                if wide and right then right, y = false, y - tall end
                local h = Row.Arrange(cell, wide and w or cw)
                if cell.control and cell.control.FitWidth then cell.control:FitWidth(wide and w or cw) end
                if cell.control and cell.control.DynHeight then h = cell.control:DynHeight() or h end
                if cell.full then cell:SetHeight(h) end
                cell:ClearAllPoints()
                cell:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT + (right and cw + COL_GAP or 0), y)
                if wide then y = y - h
                elseif right then right, y = false, y - math.max(tall, h)
                else right, tall = true, h end
            end
        end
        if right then y = y - tall end
        if sec.visible then
            if n.hidden > 0 or n.shared > 0 then
                y = y - 2
                sec.moreLink:ClearAllPoints()
                sec.moreLink:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT, y)
                sec.sharedLink:ClearAllPoints()
                -- Side by side with room for both, else one under the other.
                if n.hidden > 0 and two then
                    sec.sharedLink:SetPoint("LEFT", sec.moreLink, "RIGHT", 24, 0)
                else
                    if n.hidden > 0 and n.shared > 0 then y = y - 20 end
                    sec.sharedLink:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT, y)
                end
                y = y - 20
            end
            y = y - SEC_GAP
        end
    end
    f:SetWidth(f.sheetW)
    f:SetHeight(-y + 10)
    if ns.Settings.Relayout then ns.Settings:Relayout(f) end
    if f.onLayout then f.onLayout() end
end
