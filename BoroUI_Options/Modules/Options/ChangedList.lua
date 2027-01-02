local ns = BoroUI_NS
local L = ns.L

-- The settings that differ from the start of the profile (ProfileStart.lua), over all flat pages; the overview lists them. What
-- counts as changed is the rule of the rows (FlatRow.lua).
local X = {}
ns.ChangedList = X
local Theme, Row = ns.Theme, ns.FlatRow
local C = Theme.color

X.FIRST = 5             -- rows shown before "alle … zeigen"
local LINE = 24

-- Only a built page has rows to ask. The pages still missing are built one at a time while the
-- overview is open, so opening it stays quick.
local tried, task = {}, nil
local function nextPage()
    for _, p in ipairs(ns.Settings.PAGES) do
        if not p.header and not tried[p[1]] and not (p.hide and p.hide()) and not ns.Settings.Page(p[1]) then return p end
    end
end
function X.Complete() return nextPage() == nil end
function X.Step()
    local p = nextPage()
    if p then
        tried[p[1]] = true  -- a page that fails is not built again and again
        local ok, err = pcall(ns.Settings.EnsurePage, p)
        if not ok then ns.Debug.Print("|cffff5555Error|r in settings page " .. p[1] .. ": " .. tostring(err)) end
    end
    return p ~= nil
end
-- done(): after each page.
function X.Watch(shown, done)
    if task or X.Complete() then return end
    task = ns.Scheduler:Every(0.15, function()
        if InCombatLockdown() then return end
        if not (shown() and X.Step()) or X.Complete() then
            ns.Scheduler:Cancel(task)
            task = nil
        end
        done()
    end, X)
end

-- Changed rows per built page, for the sidebar.
X.counts = {}

-- Runs fn(cell, area, i) for every changed row of a page over all its windows, then for the changed values
-- of its parts (PartValues.lua), and counts them.
local function count(f, fn)
    local n = 0
    for i = 1, math.max(1, #f.areas) do
        local area = f.areas[i] and f.areas[i].key or f.area
        f.At(area, function()
            for _, cell in ipairs(f.cells) do
                -- A row for all windows counts once.
                if cell.src and (cell.only and cell.only[area] or not cell.only and i == 1) and Row.IsChanged(cell, area) then
                    n = n + 1
                    if fn then fn(cell, area, i) end
                end
            end
            for _, cell in ipairs(f.parts and f.parts.Changed(area) or {}) do
                n = n + 1
                if fn then fn(cell, area, i) end
            end
        end)
    end
    X.counts[f.key] = n
end
local function each(f, fn) ns.ProfileStart.Hold(count, f, fn) end

-- A page read its values again: its dot in the sidebar follows a moment later, once for many changes.
local due, waiting = {}, false
function X.Soon(f)
    if not f.key then return end
    due[f.key] = f
    if waiting then return end
    waiting = true
    C_Timer.After(0.2, function()
        waiting = false
        for key, page in pairs(due) do
            due[key] = nil
            each(page)
        end
        ns.Settings.PaintCounts()
    end)
end

-- { f, key, cell, area } for every changed row, in the order of the sidebar.
function X.Rows()
    local out = {}
    for _, p in ipairs(ns.Settings.PAGES) do
        local f = not p.header and ns.Settings.Page(p[1])
        if f and f.flat then
            each(f, function(cell, area, i)
                out[#out + 1] = { f = f, key = p[1], cell = cell, area = area, page = L(p[2]),
                    window = #f.areas > 1 and (cell.only or cell.part) and L(f.areas[i].label) or nil, value = Row.ValueText(cell) }
            end)
            due[p[1]] = nil
        end
    end
    ns.Settings.PaintCounts()
    return out
end

function X.PutBack(button, e)
    ns.UI.Edit(button, function()
        e.f.At(e.area, function()
            local redraw = Row.PutDefault(e.cell, e.area)
            if redraw then redraw() end
        end)
        e.f.Refresh()
    end)
end

-- Opens the row; for the value of a part its page with the part picked.
function X.GoTo(e)
    ns.Settings:GoTo({ key = e.key, area = #e.f.areas > 0 and e.area or nil, obj = e.cell, part = e.cell.part, view = e.cell.view })
end

-- The list as a block of a flat page.
function X.Build(s, f)
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(s.inner, LINE)
    box.minWidth = 470
    local rows, all, list, height = {}, false, {}, LINE
    local state = Theme:Text(box, nil, C.dim, "hint")
    state:SetPoint("TOPLEFT", 0, -2)
    local toggle = ns.FlatSheet.Link(box, function()
        all = not all
        box:Refresh()
    end)
    local function row(i)
        if rows[i] then return rows[i] end
        local r = CreateFrame("Frame", nil, box)
        r:SetHeight(LINE)
        r:SetPoint("TOPLEFT", 0, -i * LINE)
        r:SetPoint("RIGHT", box, "RIGHT", 0, 0)
        r.go = ns.FlatSheet.Link(r, function() X.GoTo(r.entry) end)
        r.go:SetText(L("hin"))
        r.go:SetPoint("RIGHT", 0, 0)
        r.back = ns.FlatSheet.Link(r, function(self)
            X.PutBack(self, r.entry)
            f.Refresh()
        end)
        r.back:SetText(L("zurück"))
        r.back:SetPoint("RIGHT", r.go, "LEFT", -12, 0)
        local function text(ink, role)
            local fs = Theme:Text(r, nil, ink, role)
            fs:SetJustifyH("LEFT")
            fs:SetWordWrap(false)
            return fs
        end
        r.page, r.name, r.value = text(C.dim, "hint"), text(C.text, "label"), text(C.gold, "labelBold")
        r.page:SetPoint("LEFT", 0, 0)
        r.page:SetWidth(150)
        r.name:SetPoint("LEFT", 158, 0)
        r.name:SetWidth(190)
        r.value:SetPoint("LEFT", 356, 0)
        r.value:SetPoint("RIGHT", r.back, "LEFT", -8, 0)
        r.go:Show()
        r.back:Show()
        rows[i] = r
        return r
    end
    function box:FitWidth(w) self:SetWidth(w) end
    function box:DynHeight() return height end
    function box:Refresh()
        list = X.Rows()
        local n = all and #list or math.min(X.FIRST, #list)
        local text = #list == 0 and L("Alles steht auf der Vorgabe.") or #list == 1 and L("1 Wert") or L("%d Werte"):format(#list)
        if not X.Complete() then text = text .. " · " .. L("es wird noch gezählt …") end
        state:SetText(text)
        for i = 1, n do
            local r, e = row(i), list[i]
            r.entry = e
            r.page:SetText(e.window and e.page .. " › " .. e.window or e.page)
            r.name:SetText(e.cell.name)
            r.value:SetText(e.value)
            r.back.undoLabel = e.page .. " › " .. e.cell.name
            r:Show()
        end
        for i = n + 1, #rows do rows[i]:Hide() end
        toggle:SetShown(#list > X.FIRST)
        toggle:SetText(all and L("weniger zeigen") or L("alle %d zeigen …"):format(#list))
        toggle:SetPoint("TOPLEFT", 0, -(n + 1) * LINE - 2)
        local was = height
        height = (n + 1) * LINE + (#list > X.FIRST and LINE or 0)
        if height ~= was and f.laidOut then f.Relayout() end
    end
    box.rows, box.state, box.toggle = rows, state, toggle  -- tests
    return box
end
