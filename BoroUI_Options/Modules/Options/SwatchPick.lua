local ns = BoroUI_NS
local L = ns.L

-- A choice shown as small pictures to click: bar textures, fonts, designs. For a settings row it works
-- like UI.Dropdown (get, set, source, Refresh, SetEnabled, FitTo).
local UI, Theme = ns.UI, ns.Theme
local C, R = Theme.color, Theme.radius
local W, GAP, NAME_H = 84, 6, 18   -- width of a picture, room between two, room for the name under it
local HEIGHT = { bar = 22, font = 28, plan = 44 }
local LINES = 2                    -- more entries than fit in two lines stand behind "Alle …"
local GRID_COLS, GRID_ROWS = 4, 6

-- What a picture shows -----------------------------------------------------------------
local SHOW = {}
function SHOW.bar(tile, value)
    local dir, from, to, a = "VERTICAL", C.amber, C.amber, 1
    if value == "metal" then from, to = Theme.grad.hot[2], Theme.grad.hot[1] end  -- the experience bar's own
    if value == "fade" then dir, a = "HORIZONTAL", 0.2 end                        -- the meter's own
    tile.bar:SetTexture(ns.Look:BarPath(value))
    tile.bar:SetGradient(dir, CreateColor(from[1], from[2], from[3], 1), CreateColor(to[1], to[2], to[3], a))
end
function SHOW.font(tile, value, look)
    Theme:SetRole(tile.sample, "label", C.text)
    pcall(tile.sample.SetFont, tile.sample, look(value), Theme.fs.md, "")  -- a broken font file keeps ours
    tile.sample:SetText("Ag 12")
end
-- Draws boxes { x, y, w, h, ink, alpha, round, file } on a frame: x to the right and y down from (left, top),
-- k times as large. Later boxes lie on top. round: a circle; file: a picture instead of the plain white one.
local LAYERS = { "BORDER", "ARTWORK", "OVERLAY" }  -- 16 levels each
function UI.DrawPlan(owner, parts, boxes, left, top, k)
    for i, b in ipairs(boxes) do
        local t = parts[i] or owner:CreateTexture(nil, LAYERS[math.min(3, math.ceil(i / 16))], nil, (i - 1) % 16 - 8)
        parts[i] = t
        t:SetTexture(b[8] or b[7] and Theme.shape.round.fill or Theme.bar)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", left + b[1] * k, -top - b[2] * k)
        t:SetSize(b[3] * k, b[4] * k)
        t:SetVertexColor(b[5][1], b[5][2], b[5][3], b[6] or 1)
    end
    for i, t in ipairs(parts) do t:SetShown(boxes[i] ~= nil) end
end
-- A design is drawn from boxes, in a field of 76 x 36.
function SHOW.plan(tile, value, look) UI.DrawPlan(tile, tile.parts, look[value] or {}, 4, 4, 1) end

local function ring(tile)
    tile.plate:SetRing(tile.active and C.gold or tile.over and C.ctlEdgeHi or C.ctlEdge)
end

-- click(tile): what a left click does. tile.row is the control it belongs to.
local function newTile(parent, kind, click)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(W, HEIGHT[kind])
    b.plate = Theme:Plate(b, { radius = R.control, fill = C.wellDeep, ring = C.ctlEdge, keepRing = true, quiet = true })
    b.parts = {}
    if kind == "bar" then
        b.bar = b:CreateTexture(nil, "ARTWORK")
        b.bar:SetPoint("TOPLEFT", 4, -4)
        b.bar:SetPoint("BOTTOMRIGHT", -4, 4)
    elseif kind == "font" then
        b.sample = Theme:Text(b, nil, C.text, "label")
        b.sample:SetPoint("CENTER")
    end
    b.name = Theme:Text(b, nil, C.dim, "hint")
    b.name:SetPoint("TOP", b, "BOTTOM", 0, -2)
    b.name:SetWidth(W + GAP - 2)
    b:SetScript("OnEnter", function()
        b.over = true
        ring(b)
        GameTooltip:SetOwner(b, "ANCHOR_TOP")
        GameTooltip:SetText(b.title)
        if b.row:GetParent().changed == true then
            Theme:TipLine(GameTooltip, L("Geändert. Rechtsklick stellt die Vorgabe wieder her."), true)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        b.over = false
        ring(b)
        GameTooltip:Hide()
    end)
    b:SetScript("OnMouseUp", function(_, mouse)
        local reset = mouse == "RightButton" and b.row:GetParent().Reset  -- the settings row's (FlatRow.lua)
        if reset then reset() end
    end)
    b:SetScript("OnClick", function() click(b) end)
    return b
end

-- named: the name shows also while the picture is not the chosen one.
local function paint(tile, row, entry, named)
    tile.row, tile.value, tile.title = row, entry[1], L(entry[2])
    tile.active = entry[1] == row.get()
    SHOW[row.kind](tile, entry[1], row.look)
    ring(tile)
    tile.name:SetText(tile.title)
    tile.name:SetShown(named or tile.active)
    Theme:SetRole(tile.name, "hint", tile.active and C.lite or C.dim)
    tile:Show()
end

-- The grid behind "Alle …": one window for every control ---------------------------------
local grid
local function closeGrid(row) if grid and grid.owner == row then grid:Hide() end end

local function choose(tile)
    local row = tile.row
    UI.Edit(row, function()
        row.set(tile.value)
        closeGrid(row)
        row:Refresh()
        if row.onChange then row.onChange() end
        if row.changed then row.changed() end
    end)
end

local function drawGrid()
    local row, items = grid.owner, grid.items
    local tiles = grid.tiles[row.kind] or {}
    grid.tiles[row.kind] = tiles
    for _, list in pairs(grid.tiles) do for _, t in ipairs(list) do t:Hide() end end
    local pitch = HEIGHT[row.kind] + NAME_H
    for i = 1, math.min(GRID_COLS * GRID_ROWS, #items - grid.from) do
        local t = tiles[i] or newTile(grid, row.kind, choose)
        tiles[i] = t
        t:SetPoint("TOPLEFT", 10 + (i - 1) % GRID_COLS * (W + GAP), -10 - math.floor((i - 1) / GRID_COLS) * pitch)
        paint(t, row, items[i + grid.from], true)
    end
    local lines = math.ceil(#items / GRID_COLS)
    grid:SetSize(GRID_COLS * (W + GAP) - GAP + 20, math.min(lines, GRID_ROWS) * pitch + 16)
end

local function openGrid(row, anchor, items)
    if not grid then
        grid = CreateFrame("Frame", "BorometerSwatchGrid", UIParent)
        grid:SetFrameStrata("TOOLTIP")  -- above every dialog, like the lists of UI.Dropdown
        grid:SetToplevel(true)
        grid:SetClampedToScreen(true)
        grid:EnableMouse(true)
        grid:EnableMouseWheel(true)
        Theme:Plate(grid, { radius = R.popover, grad = Theme.grad.surfTip, ring = C.hairStrong })
        grid.tiles = {}
        grid:Hide()
        grid:SetScript("OnMouseWheel", function(_, delta)
            local last = math.max(0, math.ceil(#grid.items / GRID_COLS) - GRID_ROWS) * GRID_COLS
            grid.from = math.max(0, math.min(last, grid.from - delta * GRID_COLS))
            drawGrid()
        end)
        if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BorometerSwatchGrid") end  -- Escape closes it
    end
    if grid:IsShown() and grid.owner == row then return grid:Hide() end
    grid.owner, grid.items, grid.from = row, items, 0
    grid:ClearAllPoints()
    grid:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
    drawGrid()
    grid:Show()
end

-- The control -----------------------------------------------------------------------------
-- kind "bar": texture keys; "font": look(value) gives the font file; "plan": look[value] the boxes.
function UI.SwatchPick(parent, kind, choices, get, set, onChange, look)
    local row = CreateFrame("Frame", nil, parent)
    row.kind, row.look, row.get, row.set, row.onChange = kind, look, get, set, onChange
    row.isPictures = true  -- FlatRow.lua
    row.source = { get = get, set = set, onChange = onChange, choices = choices, font = kind == "font" and look or nil }
    if type(choices) == "table" then row.choices = choices end  -- the settings search reads the values
    row.items = {}  -- the pictures in sight
    local tiles, all, room, drawn = {}, nil, 0, false
    local pitch = HEIGHT[kind] + NAME_H

    -- The entries, and the place of the chosen one. A stored value that is not on offer (a texture of an
    -- addon that is off) gets a picture of its own.
    local function list()
        local out, at, v = {}, nil, get()
        for i, c in ipairs(type(choices) == "function" and choices() or choices) do
            out[i] = c
            if c[1] == v then at = i end
        end
        if v ~= nil and not at then
            at = #out + 1
            out[at] = { v, tostring(v) }
        end
        return out, at
    end
    local function measure(items)
        local cols = math.max(2, math.floor((room + GAP) / (W + GAP)))
        local lines = math.min(LINES, math.ceil(#items / cols))
        row:SetSize(room, lines * pitch)
        return cols
    end
    local function place(obj, i, cols)
        obj:ClearAllPoints()
        obj:SetPoint("TOPLEFT", (i - 1) % cols * (W + GAP), -math.floor((i - 1) / cols) * pitch)
    end
    local function draw()
        local items, at = list()
        local cols = measure(items)
        local n, more = #items, #items > cols * LINES
        if more then n = cols * LINES - 1 end
        wipe(row.items)
        for i = 1, n do
            local t = tiles[i] or newTile(row, kind, choose)
            tiles[i], row.items[i] = t, t
            place(t, i, cols)
            -- The chosen one is always in sight: it takes the last place if need be.
            paint(t, row, items[i == n and at and at > n and at or i], kind == "plan")
            t:EnableMouse(not row.disabled)
        end
        for i = n + 1, #tiles do tiles[i]:Hide() end
        if more and not all then
            all = UI.Button(row, "Alle …", W)
            all:SetHeight(HEIGHT[kind])
            all:SetScript("OnClick", function() openGrid(row, all, (list())) end)
            all:SetEnabled(not row.disabled, true)
            row.all = all
        end
        if all then
            all:SetShown(more)
            place(all, n + 1, cols)
        end
    end
    function row:Refresh()
        drawn = true
        draw()
    end
    function row:FitTo(w)
        room = w
        if drawn then draw() else measure((list())) end
    end
    function row:SetEnabled(on)
        on = on ~= false
        row.disabled = not on
        row:SetAlpha(on and 1 or UI.DIM)
        for _, t in ipairs(tiles) do t:EnableMouse(on) end
        if all then all:SetEnabled(on, true) end
        if not on then closeGrid(row) end
    end
    row:SetScript("OnHide", closeGrid)
    row:FitTo(300)
    return row
end

-- Lays out its settings row: the label above, the pictures below over the whole width. Returns the height.
function UI.ArrangePictures(cell, w, badge)
    local control = cell.control
    cell.label:ClearAllPoints()
    cell.label:SetPoint("TOPLEFT", 0, -4)
    cell.label:SetWidth(w - badge)
    cell.mark:ClearAllPoints()
    cell.mark:SetPoint("TOPLEFT", -9, -5)
    if cell.plate then cell.plate:SetPoint("TOPRIGHT", -ns.FlatRow.SLOT, -4) end
    control:FitTo(w)
    control:ClearAllPoints()
    control:SetPoint("TOPLEFT", 0, -24)
    local h = 24 + control:GetHeight() + 8
    cell:SetHeight(h - 6)
    return h
end
