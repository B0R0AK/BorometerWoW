local ns = BoroUI_NS
local L = ns.L

-- The hits of the settings search (Settings:Search), grouped by page: name, place, "hin". A row of a
-- flat page brings its control along, so the value can be changed right in the list.
local Settings, UI, Theme = ns.Settings, ns.UI, ns.Theme
local C, R = Theme.color, Theme.radius
local W, ROW, HEAD = 660, 28, 18
local GO_W, FIELD_W = 44, 170

-- The control a hit stands for: the one in its row, or a switch on its own (page head, table). Nil: only "hin".
local function controlOf(e)
    if not (e.f and e.obj) then return nil end
    local cell = e.f.CellOf(e.obj)
    if cell.full then return nil end
    local c = cell.sec and cell.control or cell
    -- A source without choices is a colour: it needs its picker, so only "hin".
    if c and (c.step or c.source and c.source.choices or c.isChoice or c.box and c.get) then return c, cell.sec and cell end
end

-- The window whose value shows: the picked one, or the first that has the row.
local function windowOf(f, cell)
    if not cell or ns.FlatRow.Allowed(cell, f.area) then return f.area end
    for _, a in ipairs(f.areas) do if cell.only[a.key] then return a.key end end
end

-- A second control on the same value, built when the hit first shows. It runs the row's own getter,
-- setter and follow-up, each as if e.at were the picked window.
local function fieldOf(e, c)
    if e.field then return e.field end
    local f, src = e.f, c.source or c
    local function get() return f.At(e.at, src.get) end
    local function set(v) f.At(e.at, function() src.set(v) end) end
    local function changed()
        if src.onChange then f.At(e.at, src.onChange) end
        f.Refresh()
        Settings.RefreshNav()
        Settings.searchResults:Refresh()
    end
    local x
    if c.step then x = UI.Stepper(Settings.searchResults, get, set, c.min, c.max, c.step, c.fmt, changed)
    elseif c.source then x = UI.Dropdown(Settings.searchResults, 150, src.choices, get, set, changed, src.font)
    elseif c.isChoice then
        x = UI.Choice(Settings.searchResults, c.choices, get, set, changed)
        x:FitTo(FIELD_W)
    else
        x = UI.Check(Settings.searchResults, 26, "", get, set, changed)
        x.note:Hide()
    end
    x.undoLabel = e.page .. " › " .. e.text
    e.field = x
    return x
end

function Settings.BuildSearch(side)
    local frame = side:GetParent()
    local box = UI.Input(side, 240, "Einstellung suchen")
    local count = Theme:Text(box, nil, C.dimmer, "hint")
    count:SetPoint("RIGHT", -10, 0)
    local results = CreateFrame("Frame", nil, frame)
    results:SetWidth(W)
    results:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -4)
    results:SetFrameLevel(frame:GetFrameLevel() + 300)  -- above the stage of a page and its tool bar
    results:EnableMouse(true)
    Theme:Plate(results, { radius = R.popover, grad = Theme.grad.lift2, ring = C.hairStrong, lit = true })
    results:Hide()
    Settings.searchBox, Settings.searchResults = box, results
    local rows, heads, hits, from = {}, {}, {}, 0
    local none = Theme:Text(results, nil, C.dim, "label")
    none:SetPoint("TOPLEFT", 12, -10)
    none:SetText(L("Nichts gefunden"))

    local function go(e)
        box:ClearFocus()
        results:Hide()
        Settings:GoTo(e)
    end
    local function text(parent, role, ink, x, w)
        local fs = Theme:Text(parent, nil, ink, role)
        fs:SetPoint("LEFT", x, 0)
        fs:SetWidth(w)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        return fs
    end
    local function row(i)
        if rows[i] then return rows[i] end
        local b = CreateFrame("Button", nil, results)
        b:SetSize(W - 16, ROW - 1)
        local wash = Theme:Plate(b, { radius = R.nest, fill = C.pickWash, ring = false })
        wash:SetShown(false)
        b.t = text(b, "labelBold", C.text, 8, 210)
        b.p = text(b, "hint", C.dim, 226, W - 16 - 226 - FIELD_W - GO_W - 24)
        b.go = text(b, "hint", C.dim, W - 16 - GO_W + 8, GO_W - 12)
        b.go:SetText(L("hin"))
        b:SetScript("OnEnter", function() wash:SetShown(true) Theme:SetRole(b.go, "hint", C.inkHi) end)
        b:SetScript("OnLeave", function() wash:SetShown(false) Theme:SetRole(b.go, "hint", C.dim) end)
        b:SetScript("OnClick", function() go(b.entry) end)
        rows[i] = b
        return b
    end
    local function head(i)
        heads[i] = heads[i] or Theme:Text(results, Theme.fs.micro, C.dimmer, "labelBold")
        return heads[i]
    end

    -- Fills a line: where the row is, and its control with the present value.
    local function paint(b)
        local e = b.entry
        local c, cell = controlOf(e)
        local place = e.isPage and L("Seite") or e.page:sub(#L(Settings.PageEntry(e.key)[2]) + #" › " + 1)
        if c then
            e.at = windowOf(e.f, cell)
            -- With windows to pick from, the place names the one the value belongs to.
            if cell and #e.f.areas > 1 then
                for _, a in ipairs(e.f.areas) do if a.key == e.at then place = L(a.label) .. " › " .. cell.sec.title end end
            end
            if cell and cell.reload then place = place .. " · " .. L("nach /reload") end
            local x = fieldOf(e, c)
            x:SetParent(b)
            x:ClearAllPoints()
            x:SetPoint("RIGHT", -GO_W, 0)
            x:SetEnabled(not (cell and cell.pred and not e.f.At(e.at, cell.pred) or not cell and c.disabled))
            x:Refresh()
            x:Show()
        end
        b.p:SetText(place)
    end
    function results:Refresh() for i = 1, #hits do paint(rows[i]) end end

    -- The hits in groups by page; the page of the best hit first.
    local function grouped(list)
        local out, at = {}, {}
        for _, e in ipairs(list) do
            if not at[e.key] then
                at[e.key] = { key = e.key }
                out[#out + 1] = at[e.key]
            end
            table.insert(at[e.key], e)
        end
        return out
    end
    local more = ns.FlatSheet.Link(results, function() results.Next() end)
    more:SetPoint("BOTTOMLEFT", 16, 7)

    local function show()
        for _, e in ipairs(hits) do if e.field then e.field:Hide() end end
        local q = box:GetText() or ""
        local short, total = #q:gsub("%s", "") < 2, 0
        hits = {}
        if not short then hits, total = Settings:Search(q, from) end
        count:SetText(short and "" or L("%d Treffer"):format(total))
        if short then results:Hide() return end
        local groups, y, n = grouped(hits), -8, 0
        hits = {}
        for g, group in ipairs(groups) do
            local h = head(g)
            h:SetPoint("TOPLEFT", 16, y - 3)
            h:SetText(Theme.Upper(L(Settings.PageEntry(group.key)[2])))
            h:Show()
            y = y - HEAD
            for _, e in ipairs(group) do
                n = n + 1
                hits[n] = e
                local b = row(n)
                b.entry = e
                b.t:SetText(e.text)
                b:SetPoint("TOPLEFT", 8, y)
                paint(b)
                b:Show()
                y = y - ROW
            end
        end
        for i = n + 1, #rows do rows[i]:Hide() end
        for i = #groups + 1, #heads do heads[i]:Hide() end
        none:SetShown(n == 0)
        local rest = total - from - n
        more:SetShown(rest > 0 or from > 0)
        more:SetText(rest > 0 and L("%d weitere …"):format(rest) or L("von vorn"))
        results:SetHeight(math.max(36, -y + 8 + ((rest > 0 or from > 0) and 24 or 0)))
        results.rows, results.more, results.hits = rows, more, hits  -- tests
        results:Show()
    end
    -- The next part of a long list; after the last one the first again.
    function results.Next()
        from = #hits == Settings.MAX_HITS and from + Settings.MAX_HITS or 0
        show()
        if #hits == 0 and from > 0 then results.Next() end
    end
    box:HookScript("OnTextChanged", function()
        from = 0
        show()
    end)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        results:Hide()
        if hits[1] then Settings:GoTo(hits[1]) end
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
        results:Hide()
    end)
    frame:HookScript("OnHide", function() results:Hide() end)
    box:HookScript("OnHide", function() results:Hide() end)  -- the narrow strip has no search
    return box
end
