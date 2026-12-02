local _, ns = ...
local L = ns.L

-- Larger controls for a page head (redesign of the unit frame page "Boro Frames", 02.12.2026,
-- wish: "dass jeder Button klar ist, was er macht"): action tiles with a title and one sentence,
-- a grid of choice tiles (name and a short sentence), and a row of area chips that wraps.
local UI = ns.UI
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius

local function textWidth(fs, text)
    local w = fs.GetStringWidth and fs:GetStringWidth() or nil
    if not w or w < 8 then w = #L(text) * 7 end
    return math.floor(w + 0.5)
end

-- Action tile: a lift-2 plate with its cool ring and light edge, the title in semibold and one
-- sentence under it; lift-3 and the bright ring under the pointer. opts.hot makes it the page's one
-- hot button (gold ramp, dark ink). tile:SetOn(on, state) marks a switched-on tile (preview): a
-- gold ring (the selection carries the gold) and a state word top right. opts.macro makes it a
-- secure button running that slash command (Blizzard's /editmode, as UI.EditModeButton: Blizzard's
-- code opens it, nothing of it runs from addon code); onClick then runs after the click.
function UI.ActionTile(parent, width, height, title, text, onClick, opts)
    opts = opts or {}
    -- Secure only when built out of combat, and guarded (UI.SecureGuard): see Widgets.lua.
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
    -- Hooks, not scripts: a secure tile keeps its template's click handler.
    b:HookScript("OnEnter", function() paint(true) end)
    b:HookScript("OnLeave", function() paint(false) end)
    if opts.macro then
        if onClick then b:HookScript("OnClick", function() onClick(b) end) end
    else
        b:SetScript("OnClick", function() if onClick then onClick(b) end end)
    end
    b.macro = opts.macro
    paint(false)
    return b
end

-- Choice tiles: a grid of `cols` columns, each tile the choice's name and a short sentence.
-- choices = { { value, "Name", "Satz" }, ... }. At rest a well with a hairline; under the pointer a
-- gold wash; the chosen one on the surf-on plate with a gold ring and its name in lite ink.
function UI.ChoiceTiles(parent, width, cols, choices, get, set, onChange)
    local grid = CreateFrame("Frame", nil, parent)
    local GAP, TH = 8, 52
    local tw = math.floor((width - (cols - 1) * GAP) / cols)
    local tiles = {}
    for i, c in ipairs(choices) do
        local b = CreateFrame("Button", nil, grid)
        b:SetSize(tw, TH)
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        b:SetPoint("TOPLEFT", grid, "TOPLEFT", col * (tw + GAP), -row * (TH + GAP))
        b.plate = Theme:Plate(b, { radius = R.nest, fill = C.well, ring = C.hair, keepRing = true })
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
            set(c[1])
            grid:Refresh()
            if onChange then onChange() end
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
            b.plate:SetRing(active and C.gold or C.hair, active and 0.85 or nil)
            Theme:SetRole(b.name, "labelBold", active and C.lite or C.text)
        end
    end
    return grid
end

-- Area chips: switches for the areas of a page, on a well, wrapping into a second line when the
-- row is wider than `width`. items = { { key, "Label" }, ... }; get() the open area, set(key).
-- The chosen chip is the surf-on plate with lite ink (DESIGN.md, Umschalter).
function UI.Chips(parent, width, items, get, set)
    local row = CreateFrame("Frame", nil, parent)
    Theme:Plate(row, { radius = R.nest, fill = C.well, ring = C.hair, keepRing = true })
    local H, PADX = 26, 3
    local chips = {}
    local x, line = PADX, 0
    for _, it in ipairs(items) do
        local b = CreateFrame("Button", nil, row)
        local fs = Theme:Text(b, nil, C.dim, "label")
        fs:SetPoint("CENTER")
        fs:SetText(L(it[2]))
        Theme:SetRole(fs, "labelBold", C.dim)
        local w = textWidth(fs, it[2]) + 24
        if x + w > width - PADX and x > PADX then
            x, line = PADX, line + 1
        end
        b:SetSize(w, H)
        b:SetPoint("TOPLEFT", row, "TOPLEFT", x, -PADX - line * (H + 2))
        b.on = Theme:Plate(b, { radius = R.control, grad = Theme.grad.surfOn, ring = C.ctlEdge, keepRing = true, lit = true })
        b.wash = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = false, base = 1 })
        b.wash:SetShown(false)
        b.fs, b.key = fs, it[1]
        b.searchText = L(it[2])
        b:SetScript("OnEnter", function(self)
            if self.active then return end
            self.wash:SetShown(true)
            Theme:SetRole(fs, "label", C.inkHi)
        end)
        b:SetScript("OnLeave", function(self)
            self.wash:SetShown(false)
            Theme:SetRole(fs, self.active and "labelBold" or "label", self.active and C.lite or C.dim)
        end)
        b:SetScript("OnClick", function(self)
            self.wash:SetShown(false)
            set(it[1])
            row:Refresh()
        end)
        chips[#chips + 1] = b
        x = x + w + 2
    end
    row:SetSize(line == 0 and (x - 2 + PADX) or width, PADX * 2 + (line + 1) * H + line * 2)
    row.chips = chips
    function row:Refresh()
        local v = get()
        for _, b in ipairs(chips) do
            b.active = b.key == v
            b.on:SetShown(b.active)
            Theme:SetRole(b.fs, b.active and "labelBold" or "label", b.active and C.lite or C.dim)
        end
    end
    return row
end
