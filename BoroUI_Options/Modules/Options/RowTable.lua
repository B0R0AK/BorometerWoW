local ns = BoroUI_NS
local L = ns.L

-- A table of controls for a flat page (FlatSheet.lua): one line per thing, its name at the left, its
-- controls in columns at the right. Replaces long lists of rows that all ask the same.
local T = {}
ns.RowTable = T
local Theme = ns.Theme
local C = Theme.color
local HEAD, ROW, GAP, NAME = 24, 30, 10, 130
local WIDEST = 640
local NONE = "\0none"  -- stands for nil in the list of values

-- Whether two values are the same; steps of a number may differ by a hair.
local function same(a, b)
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 0.0001 end
    return a == b
end
local function sourceOf(c) return c.source or c end

-- o.first: caption of the names; o.cols: { { "Caption", width, extra = true }, ... } (extra: hidden while
-- the table is narrow); o.apply: runs after a table was put back as a whole.
-- o.rows: { { label = "Name", help = "Satz", also = "old words", [column] = function(line) return control,
-- pred end }, ... }. pred: the control works only while it is true.
-- Adds the table to the sheet s with the page frame f and returns it.
function T.Add(s, f, o)
    local t = CreateFrame("Frame", nil, f)
    t.rows = {}
    local controls, heads = {}, {}
    -- From the right: the left edge of each column, once with all columns, once without the extra ones.
    local function places(all)
        local at, x = {}, 0
        for i = #o.cols, 1, -1 do
            if all or not o.cols[i].extra then
                at[i] = x
                x = x + o.cols[i][2] + GAP
            end
        end
        return at, x + NAME
    end
    local _, full = places(true)
    local _, least = places(false)
    t.minWidth = least

    local function caption(text)
        local fs = Theme:Text(t, nil, C.dimmer, "hint")
        fs:SetText(L(text))
        return fs
    end
    caption(o.first):SetPoint("TOPLEFT", 8, -4)
    for i, col in ipairs(o.cols) do heads[i] = caption(col[1]) end

    for n, spec in ipairs(o.rows) do
        local r = CreateFrame("Button", nil, t)
        r:SetHeight(ROW)
        r.isTile = true  -- the search lights up the line
        r:SetPoint("TOPLEFT", t, "TOPLEFT", 0, -HEAD - (n - 1) * ROW)
        r:SetPoint("RIGHT", t, "RIGHT", 0, 0)
        if n % 2 == 1 then
            local band = r:CreateTexture(nil, "BACKGROUND")
            band:SetTexture(Theme.bar)
            band:SetAllPoints(r)
            band:SetVertexColor(1, 1, 1, 0.035)
        end
        r.mark = r:CreateTexture(nil, "ARTWORK")
        r.mark:SetTexture(Theme.bar)
        r.mark:SetSize(3, 14)
        r.mark:SetPoint("LEFT", 0, 0)
        r.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        r.name = Theme:Text(r, nil, C.inkSoft, "label")
        r.name:SetPoint("LEFT", 8, 0)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.name:SetText(L(spec.label))
        r.undoName = L(spec.label)
        r.cells = {}
        if spec.help then
            r:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
                GameTooltip:SetText(L(spec.label))
                Theme:TipLine(GameTooltip, L(spec.help), true)
                GameTooltip:Show()
            end)
            r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        for i, col in ipairs(o.cols) do
            local make = spec[i]
            if make then
                local c, pred = make(r)
                c:SetParent(r)
                if c.FitTo then c:FitTo(col[2]) end
                if c.box then  -- a switch: only its box, in the middle of the column
                    c.label:Hide()
                    c:SetWidth(26)
                    c.box:ClearAllPoints()
                    c.box:SetPoint("LEFT", 0, 0)
                end
                c.pred = pred
                c.undoLabel = function()
                    local page = ns.Settings.Current()
                    return (page and L(page[2]) .. " › " or "") .. L(spec.label) .. " › " .. L(col[1])
                end
                c.changed = function() s.refresh() end
                r.cells[i] = c
                controls[#controls + 1] = c
                c.line, c.at = r, #controls
            end
        end
        t.rows[n] = r
    end

    function t:FitWidth(w)
        w = math.min(w, WIDEST)
        self:SetWidth(w)
        local at, used = places(w >= full)
        for i, col in ipairs(o.cols) do
            heads[i]:SetShown(at[i] ~= nil)
            if at[i] then
                heads[i]:ClearAllPoints()
                heads[i]:SetPoint("TOP", self, "TOPRIGHT", -at[i] - col[2] / 2 - 4, -4)
            end
        end
        for _, r in ipairs(self.rows) do
            r.name:SetWidth(NAME + w - used - 12)
            for i, col in ipairs(o.cols) do
                local c = r.cells[i]
                if c then
                    c:SetShown(at[i] ~= nil)
                    c:ClearAllPoints()
                    if at[i] then c:SetPoint("CENTER", r, "RIGHT", -at[i] - col[2] / 2 - 4, 0) end
                end
            end
        end
    end
    -- All values as one list: marked, counted and put back like the value of a row.
    t.source = {
        get = function()
            local out = {}
            for i, c in ipairs(controls) do
                local v = sourceOf(c).get()
                if v == nil then v = NONE end
                out[i] = v
            end
            return out
        end,
        set = function(list)
            for i, c in ipairs(controls) do
                local now = sourceOf(c).get()
                if list[i] ~= NONE and not same(now, list[i]) then sourceOf(c).set(list[i]) end
            end
        end,
        onChange = o.apply,
    }
    local ok, defaults, of
    function t:Refresh()
        local now = ns.ProfileStart.Now()
        if of ~= now then of, ok, defaults = now, ns.ProfileStart.Read(self.source.get) end
        for _, r in ipairs(self.rows) do r.mark:Hide() end
        for i, c in ipairs(controls) do
            c:Refresh()
            c:SetEnabled(not c.pred or c.pred() and true or false)
            local v = sourceOf(c).get()
            if v == nil then v = NONE end
            if ok and defaults[i] ~= NONE and not same(v, defaults[i]) then c.line.mark:Show() end
        end
    end

    t:SetSize(math.max(least, ns.FlatSheet.INNER), HEAD + #o.rows * ROW + 6)
    t:FitWidth(t:GetWidth())
    s.custom(t, t:GetHeight())
    local cell = t.flatCell
    for n, spec in ipairs(o.rows) do
        local r = t.rows[n]
        local function enlist(obj)
            obj.flatCell, obj.flatRow, obj.undoSec = cell, r, cell.sec
            f.items[#f.items + 1] = { obj = obj, sec = cell.sec, cell = cell, x = 0, y = 0 }
        end
        enlist(r.name)
        for i = 1, #o.cols do if r.cells[i] then enlist(r.cells[i]) end end
        s.search(spec.label, r.name, spec.help)
        for i, col in ipairs(o.cols) do if r.cells[i] then s.also(col[1]) end end
        if spec.also then s.also(spec.also) end
    end
    return t
end
