local ns = BoroUI_NS
local L = ns.L

-- Larger controls for a page head: action tiles, choice tiles, area chips.
local UI = ns.UI
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius

-- Action tile: title and one sentence. opts.hot = the page's one hot button; tile:SetOn(on,
-- state) marks it; opts.macro makes it a secure button running that slash command.
function UI.ActionTile(parent, width, height, title, text, onClick, opts)
    opts = opts or {}
    -- Secure only when built out of combat, and guarded.
    local secure = opts.macro and UI.SecureTemplate() or nil
    local b = CreateFrame("Button", nil, parent, secure)
    b:SetSize(width, height)
    if secure then
        b:SetAttribute("type", "macro")
        b:SetAttribute("macrotext", opts.macro)
        b:RegisterForClicks("AnyUp", "AnyDown")
        UI.SecureGuard(b)
    end
    local plate = Theme:Plate(b, { radius = R.popover, grad = opts.hot and Theme.grad.hot or Theme.grad.lift2,
        ring = C.ctlEdge, keepRing = true, lit = true })
    local ink = opts.hot and C.inkOnGold or C.text
    local t = Theme:Text(b, Theme.fs.md, ink, "labelBold")
    t:SetPoint("TOPLEFT", 14, -11)
    t:SetText(L(title))
    local d = Theme:Text(b, nil, opts.hot and C.inkOnGold or C.dim, "hint")
    d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -4)
    d:SetPoint("RIGHT", b, "RIGHT", -12, 0)
    d:SetJustifyH("LEFT")
    d:SetJustifyV("TOP")
    d:SetWordWrap(true)
    d:SetText(L(text))
    local state = Theme:Text(b, nil, C.dimmer, "labelBold")
    state:SetPoint("TOPRIGHT", -12, -12)
    state:Hide()
    b.title, b.text, b.state, b.plate, b.hot = t, d, state, plate, opts.hot and true or false
    b.searchText, b.searchHint = L(title), L(text)
    local on = false
    local function paint(hover)
        if b.blocked then
            plate:SetFill(Theme.grad.lift2)
            plate:SetRing(C.ctlEdge)
            Theme:SetRole(t, "labelBold", C.dimmer, Theme.fs.md)
            return
        end
        if b.hot then
            plate:SetRing(hover and C.ctlEdgeHi or C.ctlEdge, hover and nil or 0)
            return
        end
        plate:SetFill(on and Theme.grad.surfOn or (hover and Theme.grad.lift3 or Theme.grad.lift2))
        plate:SetRing(on and C.gold or (hover and C.ctlEdgeHi or C.ctlEdge), on and 0.8 or nil)
        Theme:SetRole(t, "labelBold", on and C.lite or (hover and C.inkHi or C.text), Theme.fs.md)
    end
    function b:SetOn(state1, word)
        on = state1 and true or false
        if word then
            state:SetText(L(word))
            Theme:SetRole(state, "labelBold", on and C.gold or C.dimmer)
            state:Show()
        end
        paint(false)
    end
    function b:SetTitle(text1) t:SetText(L(text1)) end
    -- reason: the tile cannot act now; it looks disabled and says why instead of its sentence.
    function b:SetBlocked(reason)
        b.blocked = reason and true or false
        d:SetText(L(reason or text))
        Theme:SetRole(d, "hint", reason and C.dimmer or (opts.hot and C.inkOnGold or C.dim))
        b:SetAlpha(reason and UI.DIM or 1)
        paint(false)
    end
    -- Hooks, not scripts: a secure tile keeps its template's click handler.
    b:HookScript("OnEnter", function() paint(true) end)
    b:HookScript("OnLeave", function() paint(false) end)
    if opts.macro then
        if onClick then b:HookScript("OnClick", function() onClick(b) end) end
    else
        b:SetScript("OnClick", function() if onClick and not b.blocked then UI.Edit(b, function() onClick(b) end) end end)
    end
    b.macro = opts.macro
    paint(false)
    return b
end

-- Choice tiles in `cols` columns. choices = { { value, "Name", "Satz" }, ... }.
function UI.ChoiceTiles(parent, width, cols, choices, get, set, onChange)
    local grid = CreateFrame("Frame", nil, parent)
    -- High enough for a name and three lines of text.
    local GAP, TH = 8, 64
    local tw = math.floor((width - (cols - 1) * GAP) / cols)
    local tiles = {}
    for i, c in ipairs(choices) do
        local b = CreateFrame("Button", nil, grid)
        b:SetSize(tw, TH)
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        b:SetPoint("TOPLEFT", grid, "TOPLEFT", col * (tw + GAP), -row * (TH + GAP))
        b.plate = Theme:Plate(b, { radius = R.nest, fill = C.well, ring = false })
        b.wash = Theme:Plate(b, { radius = R.nest, fill = C.pickWash, ring = false, base = 1 })
        b.wash:SetShown(false)
        b.name = Theme:Text(b, nil, C.text, "labelBold")
        b.name:SetPoint("TOPLEFT", 10, -8)
        b.name:SetText(L(c[2]))
        b.desc = Theme:Text(b, nil, C.dim, "hint")
        b.desc:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -3)
        b.desc:SetPoint("RIGHT", b, "RIGHT", -8, 0)
        b.desc:SetJustifyH("LEFT")
        b.desc:SetWordWrap(true)
        b.desc:SetText(L(c[3] or ""))
        b.value = c[1]
        b:SetScript("OnEnter", function(self) if not self.active then self.wash:SetShown(true) end end)
        b:SetScript("OnLeave", function(self) self.wash:SetShown(false) end)
        b:SetScript("OnClick", function(self)
            self.wash:SetShown(false)
            UI.Edit(grid, function()
                set(c[1])
                grid:Refresh()
                if onChange then onChange() end
            end)
        end)
        tiles[i] = b
    end
    local rows = math.max(1, math.ceil(#choices / cols))
    grid:SetSize(width, rows * TH + (rows - 1) * GAP)
    grid.tiles = tiles
    function grid:Refresh()
        local v = get()
        for _, b in ipairs(tiles) do
            local active = b.value == v
            b.active = active
            b.plate:SetFill(active and Theme.grad.surfOn or C.well)
            Theme:SetRole(b.name, "labelBold", active and C.lite or C.text)
        end
    end
    return grid
end

-- Area chips, wrapping, painted by UI.Segment. items = { { key, "Label" }, ... }; get() the
-- open area, set(key). row:Only(keys) shows only those chips (nil: all).
function UI.Chips(parent, width, items, get, set)
    local row = CreateFrame("Frame", nil, parent)
    Theme:Plate(row, { radius = R.nest, fill = C.well, ring = false })
    local H, PADX = UI.SEG_H, 3
    local chips = {}
    for _, it in ipairs(items) do
        local b = UI.Segment(row, it[2])
        b.key = it[1]
        b:SetScript("OnClick", function()
            set(it[1])
            row:Refresh()
        end)
        chips[#chips + 1] = b
    end
    row.chips = chips
    function row:Only(keys)
        local x, line = PADX, 0
        for _, b in ipairs(chips) do
            local show = keys == nil or keys[b.key] == true
            b:SetShown(show)
            if show then
                local w = b.natural
                if x + w > width - PADX and x > PADX then x, line = PADX, line + 1 end
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", row, "TOPLEFT", x, -PADX - line * (H + 2))
                x = x + w + 2
            end
        end
        row:SetSize(line == 0 and (x - 2 + PADX) or width, PADX * 2 + (line + 1) * H + line * 2)
    end
    row:Only(nil)
    function row:Refresh()
        local v = get()
        for _, b in ipairs(chips) do b:SetActive(b.key == v) end
    end
    return row
end
