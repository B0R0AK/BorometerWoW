local ns = BoroUI_NS
local L = ns.L

-- A flat settings page: open sections one under the other, rows of equal width in two columns.
-- It has the same functions as the older sheet with folding cards (Settings.lua), so the builders
-- of a page work with either. More than there: s.only, s.more, s.reload, s.rows, s.join, s.text, s.wide,
-- s.mark.
local S = {}
ns.FlatSheet = S
local Theme = ns.Theme
local C = Theme.color
local Row = ns.FlatRow

S.INNER = 500                -- width of whole blocks (tiles, filter lists), fits every window size

-- A quiet line of text that can be clicked.
local function link(parent, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(18)
    local fs = Theme:Text(b, nil, C.dim, "hint")
    fs:SetPoint("LEFT", 0, 0)
    function b:SetText(text)
        fs:SetText(text)
        self.text = text
        self:SetWidth(math.max(40, fs:GetStringWidth() or #text * 6))
    end
    b:SetScript("OnEnter", function() Theme:SetRole(fs, "hint", C.inkHi) end)
    b:SetScript("OnLeave", function() Theme:SetRole(fs, "hint", C.dim) end)
    b:SetScript("OnClick", onClick)
    b:Hide()
    return b
end

S.Link = link

-- opts.areas = { { key, "Name" }, ... }: what the picker in the page's head offers.
-- opts.shared: the area with the settings for all the others.
function S.Sheet(opts)
    opts = opts or {}
    local f = CreateFrame("Frame", nil, opts.parent)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) ns.Settings.Wheel(delta) end)
    local api = { inner = S.INNER, labelW = 170, flat = true }
    local sections, cells, watched = {}, {}, {}
    f.flat, f.sections, f.cells, f.inner = true, sections, cells, S.INNER
    f.items, f.fines, f.freeAreas, f.searchItems, f.areas = {}, {}, {}, {}, {}
    local nameOf = {}
    for _, a in ipairs(opts.areas or {}) do
        f.areas[#f.areas + 1] = { key = a[1], label = a[2] }
        nameOf[a[1]] = a[2]
    end
    f.area = opts.area or (f.areas[1] and f.areas[1].key)
    f.sheetW = 640

    -- What the next rows get.
    local cur, last, only, pred, reason, peers, more, join

    local layout, refresh

    local function search(text, obj, hint)
        local cell = obj and obj.flatCell or obj
        local set, area, n = only, nil, 0
        for k in pairs(set or {}) do area, n = k, n + 1 end
        local label = n == 1 and nameOf[area] and L(nameOf[area]) or nil
        f.searchItems[#f.searchItems + 1] = { text = text, hint = hint, obj = obj, cell = cell, sec = cur, areaLabel = label }
    end
    function api.search(text, obj, hint) search(L(text), obj, hint and L(hint)) end
    local function words(control)
        local out = {}
        for _, c in ipairs(type(control.choices) == "table" and control.choices or {}) do out[#out + 1] = L(tostring(c[2])) end
        return #out > 0 and table.concat(out, " · ") or nil
    end

    -- Rows -------------------------------------------------------------------------------
    local function reset(cell)
        ns.UI.Edit(cell.control, function()
            local redraw = Row.PutDefault(cell, f.area)
            if redraw then redraw() end
            refresh()
        end)
    end
    local function add(name)
        if not cur then api.section("") end
        local cell = Row.Cell(f, name, reset)
        cell.sec, cell.only, cell.more, cell.pred, cell.reason = cur, only, more, pred, reason
        cells[#cells + 1] = cell
        cur.cells[#cur.cells + 1] = cell
        last = cell
        return cell
    end
    local function item(obj, cell)
        obj.flatCell, obj.undoSec = cell, cell.sec
        f.items[#f.items + 1] = { obj = obj, sec = cell.sec, cell = cell, x = 0, y = 0 }
    end
    local function put(cell, control, label)
        Row.Fill(cell, control, label)
        cell.counts = true
        if label then item(cell.label, cell) end
        item(control, cell)
        -- Dependent rows follow a changed value at once.
        if control.changed == nil then control.changed = function() refresh() end end
        if peers and control.get and control.set then
            cell.peer = ns.ApplyAll.Button(cell, control, peers, function() refresh() end)
            cell.peer.undoName = L("Auf alle anwenden") .. ": " .. cell.name
            item(cell.peer, cell)
        end
    end
    function api.row(label, control)
        local cell = add(L(label))
        control.undoName = cell.name
        put(cell, control, label)
        search(cell.name, cell, words(control))
        return control
    end
    function api.check(label, get, set, onChange)
        local cell = add(L(label))
        local c = ns.UI.Check(cell, 200, label, get, set, function()
            if onChange then onChange() end
            refresh()
        end)
        put(cell, c)
        cell.redraw = onChange
        search(cell.name, c)
        return c
    end
    function api.button(text, w, onClick)
        local cell = add(L(text))
        local b = ns.UI.Button(cell, text, w, onClick)
        Row.Fill(cell, b)
        cell.src, cell.name = nil, L(text)
        item(b, cell)
        search(L(text), b)
        return b
    end
    -- The sentence beside a button of the older sheet is its tooltip here.
    function api.action(text, w, hint, onClick)
        local b = api.button(text, w, onClick)
        if hint and hint ~= "" then api.note(hint) end
        b.hintText = Row.HintText(last)
        return b
    end
    -- An explaining sentence: tooltip of the row built last.
    function api.note(text)
        if not (last and last.sec == cur) then return nil end
        if last.full and not last.isSub then  -- a block has no tooltip: the sentence stands under it
            local box = CreateFrame("Frame", nil, f)
            local fs = Theme:Text(box, nil, C.dimmer, "hint")
            fs:SetPoint("TOPLEFT", 0, 0)
            fs:SetWidth(S.INNER)
            fs:SetJustifyH("LEFT")
            fs:SetWordWrap(true)
            fs:SetText(L(text))
            local h = math.max(18, (fs:GetStringHeight() or 14) + 8)
            box:SetSize(S.INNER, h)
            return api.custom(box, h)
        end
        last.help = (last.help and last.help .. "\n" or "") .. L(text)
        local s = f.searchItems[#f.searchItems]
        if s and s.cell == last then s.hint = (s.hint and s.hint .. " " or "") .. L(text) end
        return last
    end
    -- A line of text that stays in sight: a state, the answer of a button. Empty, it takes no room.
    function api.text(text, ink)
        local box = CreateFrame("Frame", nil, f)
        local fs = Theme:Text(box, nil, ink or C.dim, "hint")
        fs:SetPoint("TOPLEFT", 0, -2)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        box.fs, box.minWidth = fs, 0
        function box:DynHeight()
            local t = fs:GetText()
            return (t == nil or t == "") and 1 or math.max(14, fs:GetStringHeight() or 14) + 10
        end
        function box:FitWidth(w) fs:SetWidth(w) end
        function box:GetText() return fs:GetText() or "" end
        function box:SetText(t)
            local was = self:DynHeight()
            fs:SetText(t)
            if self.flatCell and f.laidOut and self:DynHeight() ~= was then layout() end
        end
        box:FitWidth(S.INNER)
        fs:SetText(L(text or ""))
        box:SetSize(S.INNER, 20)
        api.custom(box)
        return box
    end
    -- A whole block (tiles, a list, a table) over the full width.
    function api.custom(obj, height)
        local cell = add("")
        cell.full, cell.height, cell.name = true, height or obj:GetHeight(), nil
        obj:SetParent(cell)
        obj:ClearAllPoints()
        obj:SetPoint("TOPLEFT", 0, 0)
        cell.control, cell.min = obj, obj.minWidth or obj:GetWidth()
        cell:EnableMouse(false)
        item(obj, cell)
        -- Tiles that pick one value have their own get and set; a list of switches has none.
        if obj.Refresh then watched[#watched + 1] = obj end
        return obj
    end
    function api.sub(text)
        local cell = add(L(text))
        cell.full, cell.isSub, cell.height = true, true, 26
        cell.label = Theme:Text(cell, nil, C.dim, "labelBold")
        cell.label:SetPoint("BOTTOMLEFT", 0, 4)
        cell.label:SetText(L(text))
        item(cell.label, cell)
        search(L(text), cell)
        return cell.label
    end
    -- Rows from a list shared with the quick settings (SizeRows.lua).
    function api.rows(list)
        for _, r in ipairs(list) do
            local before = only
            if r.only then api.only(r.only) end
            pred, reason = r.when, r.needs and L(r.needs) or nil
            local apply = function() if r.apply then r.apply() end refresh() end
            if r.kind == "stepper" then
                api.row(r.label, ns.UI.Stepper(f, r.get, r.set, r.min, r.max, r.step, r.fmt, apply))
            elseif r.kind == "check" then
                api.check(r.label, r.get, r.set, r.apply)
            else
                api.row(r.label, ns.UI.Choice(f, r.choices, r.get, r.set, apply))
            end
            if r.help then api.note(r.help) end
            if r.more then last.more = true end
            last.redraw = r.apply
            pred, reason, only = nil, nil, before
        end
    end

    -- What holds for the next rows -------------------------------------------------------
    -- s.only({ "player", "target" }): rows that exist only for these windows; nil: for all.
    function api.only(keys)
        only = nil
        if keys then
            only = {}
            for _, k in ipairs(keys) do only[k] = true end
        end
    end
    -- s.more(true): rows that show only under "Alles".
    function api.more(on) more = on or nil end
    -- s.needs(pred, "Name"): rows that work only while pred() is true; the name of the setting they
    -- need stands in the tooltip. Without a name it is the switch right above.
    function api.needs(fn, name)
        pred = fn
        reason = fn and (name and L(name) or last and last.switch and last.name) or nil
    end
    function api.peers(spec) peers = spec end
    -- The row built last works only after a reload.
    function api.reload() last.reload = true end
    -- The row built last takes the whole line.
    function api.wide() last.wide = true end
    -- What the mark "changed" of the row built last goes by ({ get, set }), nil: it has none.
    function api.mark(src) last.src = src end
    -- s.join(true): the cards of a shared builder become subheads of the open section.
    function api.join(on) join = on end
    -- What the older sheet hides behind a cogwheel is a row of "Alles" here.
    local before
    function api.fine() before, more = more, true end
    function api.fineEnd() more, before = before, nil end
    function api.bare() end
    function api.area() end
    function api.skip() end
    function api.enable(obj, fn)
        if obj.flatCell then obj.flatCell.pred = fn end
        return obj
    end
    function api.watch(obj) watched[#watched + 1] = obj return obj end

    -- Sections ---------------------------------------------------------------------------
    local function footer(sec)
        sec.moreLink = link(f, function() ns.SettingsWindow.SetAll(true) end)
        sec.sharedLink = link(f, function()
            f.SetArea(opts.shared)
            f.ShowSection(sec)
        end)
    end
    function api.section(text, note)
        if join and cur then
            pred, reason, peers = nil, nil, nil
            api.sub(text)
            if note then api.note(note) end
            return cur
        end
        pred, reason, peers, before, more, last = nil, nil, nil, nil, nil, nil
        for _, sec in ipairs(sections) do
            if sec.key == text then cur = sec return sec end
        end
        local sec = { key = text, title = L(text), index = #sections + 1, cells = {}, area = nil }
        sections[#sections + 1] = sec
        cur = sec
        local head = CreateFrame("Frame", nil, f)
        head:SetHeight(24)
        head.isTile = true
        sec.head = head
        head.text = Theme:Text(head, nil, C.text, "headline")
        head.text:SetPoint("LEFT", 0, 0)
        head.text:SetText(Theme.Upper(sec.title))
        head.count = Theme:Text(head, nil, C.gold, "hint")
        head.count:SetPoint("LEFT", head.text, "RIGHT", 10, -1)
        Theme:Hairline(head, head, "bottom", C.hairStrong)
        footer(sec)
        if text ~= "" then
            local kept = only
            only = nil
            search(sec.title, head, note and L(note))
            only = kept
        end
        return sec
    end

    layout = function() ns.FlatLayout.Place(f, opts) f.laidOut = true end
    refresh = function()
        for _, cell in ipairs(cells) do
            if Row.Allowed(cell, f.area) then
                if cell.control and cell.control.Refresh and not (cell.full and cell.min) then cell.control:Refresh() end
                Row.Paint(cell, f.area)
            end
        end
        for _, o in ipairs(watched) do o:Refresh() end
        ns.FlatLayout.Count(f, opts)
    end
    api.refresh = refresh
    function f.Refresh() refresh() end
    f.Relayout = function() layout() end

    -- The window's size or mode changed.
    function f.SetSheetWidth(w, small)
        if f.sheetW == w and f.small == small and f.laidAll == ns.SettingsWindow.All() then return end
        f.sheetW, f.small, f.laidAll = w, small, ns.SettingsWindow.All()
        layout()
    end
    -- The picker: another window. A key the page does not have is ignored.
    function f.SetArea(key)
        if not nameOf[key] or f.area == key then return end
        f.area = key
        for _, sec in ipairs(sections) do sec.areaLabel = #f.areas > 1 and L(nameOf[key]) or nil end
        if f.onArea then f.onArea(key) end
        refresh()
        layout()
    end
    -- Runs fn as if that window were picked: getters and setters follow the picked one.
    function f.At(key, fn)
        local was = f.area
        if key == nil or key == was then return fn() end
        f.area = key
        if f.onArea then f.onArea(key) end
        local ok, v = pcall(fn)
        f.area = was
        if f.onArea then f.onArea(was) end
        if not ok then error(v, 0) end
        return v
    end
    -- Scrolls to a section and marks it in the list at the right.
    function f.ShowSection(sec)
        if type(sec) == "string" then
            local key = sec
            sec = nil
            for _, other in ipairs(sections) do if other.key == key then sec = other end end
        end
        if not (sec and sec.exists) then return end
        if f.small then
            f.smallSec = sec
            layout()
        end
        f.marked = sec
        ns.Settings.ScrollTo(-(sec.y or 0) - 4, sec.head)
        if f.onCount then f.onCount() end
    end
    -- The section at the top of the view.
    function f.SectionAt(scroll)
        local found
        for _, sec in ipairs(sections) do
            if sec.visible and (not found or -sec.y <= scroll + 30) then found = sec end
        end
        return found
    end
    -- The row an object belongs to; for a part of a block (a tile, a line of a list) the block's.
    function f.CellOf(obj)
        local o = obj
        while o and o ~= f do
            if o.flatCell or o.sec and o.defaults then return o.flatCell or o end
            o = o.GetParent and o:GetParent()
        end
        return obj
    end
    -- Search: picks a window that has the row, switches to "Alles" if it needs that.
    function f.RevealObj(obj)
        local cell = f.CellOf(obj)
        if not cell.sec then
            for _, sec in ipairs(sections) do if sec.head == obj then f.smallSec = sec end end
            if f.small then layout() end
            return
        end
        if not Row.Allowed(cell, f.area) then
            for _, a in ipairs(f.areas) do if Row.Allowed(cell, a.key) then f.SetArea(a.key) break end end
        end
        f.smallSec, f.marked = cell.sec, cell.sec
        if cell.more and not ns.SettingsWindow.All() then ns.SettingsWindow.SetAll(true) else layout() end
    end
    -- Puts every changed row of the open window back, or those of one section. One step to undo.
    function f.ResetRows(control, sec)
        ns.UI.Edit(control, function()
            local redraw = {}
            for _, cell in ipairs(cells) do
                if (sec == nil or cell.sec == sec) and Row.Allowed(cell, f.area) and cell.changed then
                    local fn = Row.PutDefault(cell, f.area)
                    if fn then redraw[fn] = true end
                end
            end
            for fn in pairs(redraw) do fn() end
            refresh()
        end)
    end
    -- The gate of a switched-off module (Settings.lua) covers the whole page.
    function f.HasFree() return false end

    function api.finish()
        for _, sec in ipairs(sections) do sec.areaLabel = #f.areas > 1 and nameOf[f.area] and L(nameOf[f.area]) or nil end
        refresh()
        layout()
        return f
    end
    return api, f
end
