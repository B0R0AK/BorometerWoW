local ns = BoroUI_NS
local L = ns.L

-- A flat settings page: open sections one under the other, rows of equal width in two columns.
-- A page's builder fills it through the functions of `api` (s.section, s.row, s.check, s.only, s.more,
-- s.steps, ...). Moving about on the page: FlatNav.lua.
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
-- opts.shared: the area with the settings for all the others; opts.sharedText: the line that leads there.
-- opts.places = { oldArea = { area, "Section" }, ... }: old links to an area that is a section now.
function S.Sheet(opts)
    opts = opts or {}
    local f = CreateFrame("Frame", nil, opts.parent)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) ns.Settings.Wheel(delta) end)
    local api = { inner = S.INNER }
    local sections, cells, watched = {}, {}, {}
    f.flat, f.sections, f.cells, f.inner = true, sections, cells, S.INNER
    f.items, f.freeAreas, f.searchItems, f.areas = {}, {}, {}, {}
    local nameOf = {}
    for _, a in ipairs(opts.areas or {}) do
        f.areas[#f.areas + 1] = { key = a[1], label = a[2] }
        nameOf[a[1]] = a[2]
        f.searchItems[#f.searchItems + 1] = { text = L(a[2]), areaKey = a[1] }  -- the search finds a pick by its name
    end
    f.area = opts.area or (f.areas[1] and f.areas[1].key)
    f.sheetW = 640
    f.places, f.shared = opts.places or {}, opts.shared
    f.spots = {}  -- old name of an area (s.area) -> the first section after it
    local spot

    -- What the next rows get.
    local cur, last, only, pred, reason, peers, more, join
    local blocker  -- the switch the next rows need, when s.needs names none

    local layout, refresh

    local function search(text, obj, hint)
        local cell = obj and obj.flatCell or obj
        local set, area, n = only, nil, 0
        for k in pairs(set or {}) do area, n = k, n + 1 end
        local label = n == 1 and nameOf[area] and L(nameOf[area]) or nil
        f.searchItems[#f.searchItems + 1] = { text = text, hint = hint, obj = obj, cell = cell, sec = cur, areaLabel = label }
    end
    -- Words for a part of the stage (DesignerPage.lua): a hit of the search picks it there. label: its name.
    function api.part(key, label, terms)
        for _, text in ipairs(terms) do
            f.searchItems[#f.searchItems + 1] = { text = L(text), hint = L("Designer: Teil im Bild"), part = key, only = only,
                sec = { key = "part " .. key, title = L(label) } }
        end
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
        if ns.SettingsWindow.Only() then layout() end  -- "Geändert": the row goes
    end
    local function add(name)
        if not cur then api.section("") end
        local cell = Row.Cell(f, name, reset)
        cell.sec, cell.only, cell.more, cell.pred, cell.reason = cur, only, more, pred, reason
        cell.blocker = pred and blocker or nil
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
    -- A button; hint: the sentence in its tooltip.
    function api.action(text, w, hint, onClick)
        local b = api.button(text, w, onClick)
        if hint and hint ~= "" then api.note(hint) end
        b.hintText = Row.HintText(last)
        return b
    end
    -- An explaining sentence: tooltip of the row built last.
    function api.note(text)
        if not (last and last.sec == cur) then return nil end
        -- A block has no tooltip: the sentence stands under it.
        if last.full and not last.isSub then return api.text(text, C.dimmer) end
        last.help = (last.help and last.help .. "\n" or "") .. L(text)
        local s = f.searchItems[#f.searchItems]
        if s and s.cell == last then s.hint = (s.hint and s.hint .. " " or "") .. L(text) end
        return last
    end
    -- Old words for the row built last: the search finds them, the page does not show them.
    function api.also(text)
        local s = f.searchItems[#f.searchItems]
        s.hint = (s.hint and s.hint .. " " or "") .. L(text)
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
        -- A table that can say and set all its values at once is marked and put back like a row.
        if obj.source then
            cell.src, cell.counts, cell.name = obj.source, true, cur.title
            cell.mark:ClearAllPoints()
            cell.mark:SetPoint("TOPLEFT", -9, -5)
        end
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
        for _, r in ipairs(list) do if not r.part then  -- it stands with that part of the stage
            local before = only
            if r.only then api.only(r.only) end
            pred, reason, blocker = r.when, r.needs and L(r.needs) or nil, nil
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
        end end
    end

    -- The ready sizes of a list (SizeSteps.lua). They repeat the rows below: no mark "changed" of their own.
    function api.steps(o)
        pred, reason, blocker = o.when, o.needs and L(o.needs) or nil, nil
        api.row(o.label, ns.SizeSteps.Control(f, o, o.apply))
        last.wide, last.src = true, nil
        pred, reason = nil, nil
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
    -- need stands in the tooltip, and a click on such a row leads to the row of that name (FlatNav.lua).
    -- Without a name it is the switch right above.
    function api.needs(fn, name)
        pred = fn
        blocker = fn and not name and last and last.switch and last or nil
        reason = fn and (name and L(name) or blocker and blocker.name) or nil
    end
    function api.peers(spec) peers = spec end
    -- The row built last works only after a reload.
    function api.reload() last.reload = true end
    -- The row built last shows only in the small window.
    function api.strip() last.strip = true end
    -- The row built last takes the whole line.
    function api.wide() last.wide = true end
    -- What the mark "changed" of the row built last goes by ({ get, set }), nil: it has none.
    function api.mark(src) last.src = src end
    -- The row built last picks a design: its default is the design the profile began with, while the other rows
    -- are compared with what the picked design brings. back(): runs when it is put back.
    function api.design(back) last.design = back or function() end end
    -- s.join(true): the cards of a shared builder become subheads of the open section.
    function api.join(on) join = on end
    -- The rows between s.fine() and s.fineEnd() show only under "Alles".
    local before
    function api.fine() before, more = more, true end
    function api.fineEnd() more, before = before, nil end
    -- s.area("head", "Kopfleiste"): an old name for the next sections; links and commands with that
    -- word scroll there. o.free: they work without the page's module.
    function api.area(key, label, o)
        spot = { key = key, label = label, free = o and o.free }
        if spot.free then f.freeAreas[key] = true end
        f.area = f.area or key
    end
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
            pred, reason, peers, blocker = nil, nil, nil, nil
            api.sub(text)
            if note then api.note(note) end
            return cur
        end
        pred, reason, peers, before, more, last, blocker = nil, nil, nil, nil, nil, nil, nil
        for _, sec in ipairs(sections) do
            if sec.key == text then cur = sec return sec end
        end
        local sec = { key = text, title = L(text), index = #sections + 1, cells = {}, area = spot and spot.key, free = spot and spot.free }
        sections[#sections + 1] = sec
        cur = sec
        -- The card lies under the rows, which are the page's own children.
        local card = CreateFrame("Frame", nil, f)
        card.isTile = true
        Theme:Plate(card, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hairStrong, keepRing = true,
            section = true })
        sec.card = card
        local head = CreateFrame("Frame", nil, f)
        head:SetHeight(24)
        head.isTile = true
        sec.head = head
        head.sign = ns.Signs.New(head, ns.Signs.OfSection(text))
        head.sign:SetPoint("LEFT", 0, 0)
        head.sign:SetInk(C.dim)
        head.text = Theme:Text(head, nil, C.text, "headline")
        head.text:SetPoint("LEFT", 22, 0)
        head.text:SetText(Theme.Upper(sec.title))
        head.count = Theme:Text(head, nil, C.gold, "hint")
        head.count:SetPoint("RIGHT", 0, 0)
        footer(sec)
        if text ~= "" then
            local kept = only
            only = nil
            search(sec.title, head, note and L(note))
            if spot and spot.label then api.also(spot.label) end
            only = kept
        end
        if spot and not f.spots[spot.key] then f.spots[spot.key] = sec end
        return sec
    end

    layout = function() ns.FlatLayout.Place(f, opts) f.laidOut = true end
    local function reread()
        for _, cell in ipairs(cells) do
            if Row.Allowed(cell, f.area) then
                if cell.control and cell.control.Refresh and not (cell.full and cell.min) then cell.control:Refresh() end
                Row.Paint(cell, f.area)
            end
        end
        for _, o in ipairs(watched) do o:Refresh() end
        ns.FlatLayout.Count(f, opts)
        ns.ChangedList.Soon(f)
        -- "Geändert": a row that differs now appears. One that does not any more stays until the page is laid
        -- out again, so a slider never vanishes under the mouse.
        if f.laidOut and ns.SettingsWindow.Only() then
            for _, cell in ipairs(cells) do
                if cell.changed and not cell.wants and Row.Allowed(cell, f.area) then return layout() end
            end
        end
    end
    refresh = function() ns.ProfileStart.Hold(reread) end
    api.refresh = refresh
    function f.Refresh() refresh() end
    f.Relayout = function() layout() end

    -- The window's size or mode changed.
    function f.SetSheetWidth(w, small)
        if f.sheetW == w and f.small == small and f.laidView == ns.SettingsWindow.View() then return end
        f.sheetW, f.small, f.laidView = w, small, ns.SettingsWindow.View()
        layout()
    end
    ns.FlatNav.Attach(f, nameOf, refresh, layout)

    function api.finish()
        for _, sec in ipairs(sections) do sec.areaLabel = #f.areas > 1 and nameOf[f.area] and L(nameOf[f.area]) or nil end
        refresh()
        layout()
        return f
    end
    return api, f
end
