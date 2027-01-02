local _, ns = ...
local L = ns.L

-- Shared building blocks of the stages in the settings (unit frames, nameplates, cast bars, meter rows).
local K = {}
ns.DesignKit = K

-- Two-click question on a button: Arm shows the question, the next click within `seconds`
-- runs the action. Click returns true when it ran. noteFs shows the warning while armed.
function K.Confirm(btn, label, seconds, noteFs)
    local c = { token = 0 }
    function c.Disarm()
        c.token = c.token + 1
        btn.armed, c.action = false, nil
        -- A label that changes is given as a function.
        btn.label:SetText(type(label) == "function" and label() or L(label))
        -- Back from the danger look (only UI.Button has a plate and SetHot).
        if c.danger and btn.plate and btn.SetHot then
            c.danger = false
            if btn.hot then
                btn:SetHot(true)
            else
                btn.plate:SetRing(ns.Theme.color.ctlEdge)
                ns.Theme:SetRole(btn.label, "label", ns.Theme.color.text)
            end
        end
        if noteFs and c.saved ~= nil then
            noteFs:SetText(c.saved)
            c.saved = nil
        end
    end
    function c.Arm(question, action, warning)
        c.Disarm()
        btn.armed, c.action = true, action
        btn.label:SetText(question)
        -- Armed: red ring and label, so the second click reads as a risk.
        if btn.plate and btn.SetHot then
            c.danger = true
            btn.plate:SetRing(ns.Theme.color.danger)
            ns.Theme:SetRole(btn.label, "label", ns.Theme.color.neg)
        end
        if noteFs and warning then
            c.saved = noteFs:GetText() or ""
            noteFs:SetText(warning)
        end
        local token = c.token
        C_Timer.After(seconds or 4, function() if c.token == token and btn.armed then c.Disarm() end end)
    end
    function c.Click()
        if not btn.armed then return false end
        local action = c.action
        c.Disarm()
        if action then action() end
        return true
    end
    btn:HookScript("OnLeave", function() if btn.armed then c.Disarm() end end)
    return c
end

-- Runs fn at most once per engine frame; Flush runs a pending pass at once.
function K.Batch(fn)
    local b = { pending = false }
    function b.Flush()
        if not b.pending then return end
        b.pending = false
        fn()
    end
    function b.Queue()
        if b.pending then return end
        b.pending = true
        C_Timer.After(0, b.Flush)
    end
    return b
end

-- Screen px between grid lines (doubled until 8 px apart).
function K.GridPx(grid, scale)
    local step = grid
    while step * scale < 8 do step = step * 2 end
    return step * scale
end

-- Grid lines over a work area (pooled textures), as large as the area is when they are drawn.
function K.Grid(canvas)
    local g, lines = {}, {}
    function g:Draw(on, left, top, px)
        local w, h = canvas:GetWidth(), canvas:GetHeight()
        for _, t in ipairs(lines) do t:Hide() end
        if not on then return end
        local kl, kt = canvas:GetLeft(), canvas:GetTop()
        if not (left and kl) then return end
        local ox, oy = (left - kl) % px, (kt - top) % px
        local n = 0
        local function line(vertical, at)
            n = n + 1
            local t = lines[n]
            if not t then
                t = canvas:CreateTexture(nil, "BORDER")
                t:SetTexture(ns.Theme.bar)
                lines[n] = t
            end
            local c = ns.Theme.color.hair
            t:SetVertexColor(c[1], c[2], c[3], 0.45)
            t:ClearAllPoints()
            if vertical then
                t:SetPoint("TOPLEFT", canvas, "TOPLEFT", at, 0)
                t:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", at, 0)
            else
                t:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0, -at)
                t:SetPoint("TOPRIGHT", canvas, "TOPRIGHT", 0, -at)
            end
            ns.Theme:PixelLine(t, not vertical)  -- one screen pixel at any scale
            t:Show()
        end
        local x = ox
        while x < w and n < 200 do line(true, x) x = x + px end
        local y = oy
        while y < h and n < 300 do line(false, y) y = y + px end
    end
    g.lines = lines
    return g
end

-- An offset after a drop: snapped to its anchor or the grid.
function K.SnapOffset(v, snapOn, gridOn, near, grid)
    if not snapOn then return v end
    if math.abs(v) <= near then return 0 end
    if gridOn then return math.floor(v / grid + 0.5) * grid end
    return v
end

-- Within `near` of a candidate: that one and true; else v and false.
function K.SnapNear(v, list, near)
    for _, c in ipairs(list) do if math.abs(v - c) <= near then return math.floor(c + 0.5), true end end
    return v, false
end

-- Aligns a text anchored by point and offset.
function K.AlignPoint(e, where, default)
    local p = e.point or default or "CENTER"
    local v = p:match("^TOP") or p:match("^BOTTOM") or ""
    local h = p:match("LEFT$") or p:match("RIGHT$") or ""
    if where == "left" then h, e.x = "LEFT", 4
    elseif where == "hcenter" then h, e.x = "", 0
    elseif where == "right" then h, e.x = "RIGHT", -4
    elseif where == "top" then v, e.y = "TOP", 0
    elseif where == "vcenter" then v, e.y = "", 0
    elseif where == "bottom" then v, e.y = "BOTTOM", 0 end
    p = v .. h
    e.point = p == "" and "CENTER" or p
end

-- Keys of a stage: arrows, Delete, Tab. Out of combat only. k: { nudge(dx, dy), delete(), tab(dir) };
-- Ctrl+Z and Ctrl+Y go on to the settings window.
function K.Keys(win, k)
    ns.UI.ArrowKeys(win, k.nudge)
    local arrows = win:GetScript("OnKeyDown")
    win:SetScript("OnKeyDown", function(self, key)
        if not InCombatLockdown() then
            if key == "DELETE" and k.delete and k.delete() then
                self:SetPropagateKeyboardInput(false)
                return
            end
            -- tab() returns false when it did not use the key: Tab then stays the game's (next target).
            if key == "TAB" and k.tab and k.tab(IsShiftKeyDown and IsShiftKeyDown() and -1 or 1) ~= false then
                self:SetPropagateKeyboardInput(false)
                return
            end
        end
        if arrows then arrows(self, key) end
    end)
    -- In a fight the game does not let a window decide who gets a key: all go to the game before it starts.
    ns.Events:Register("PLAYER_REGEN_DISABLED", win, function() win:SetPropagateKeyboardInput(true) end)
end

-- The plain frame of a stage inside `host`, the settings window.
function K.Host(host)
    local win = CreateFrame("Frame", nil, host)
    win:SetFrameLevel(host:GetFrameLevel() + 3)
    win:Hide()
    return win
end

-- A round button that can stay lit: gold edge and bright ink. b.natural: the width its text needs.
-- Fully round only at its usual height of 32; with a smaller `height` it has the corners of a button.
function K.Pill(parent, text, onClick, height)
    local Theme, C = ns.Theme, ns.Theme.color
    local b = CreateFrame("Button", nil, parent)
    b.plate = Theme:Plate(b, { radius = height and Theme.radius.control or Theme.radius.pill, fill = C.ridge,
        ring = C.hairStrong, keepRing = true, grain = false, control = true })
    b.fs = Theme:Text(b, nil, C.dim, Theme:WordRole("labelBold"))  -- measured bold: lit it is not wider
    b.fs:SetPoint("CENTER")
    b.fs:SetText(L(text))
    local w = b.fs:GetStringWidth() or 0
    if w < 8 then w = #L(text) * 7 end  -- font not loaded yet
    b.natural = math.floor(w + 0.5) + 24
    b:SetSize(b.natural, height or 32)
    local function paint()
        local lit = b.active or b.hover
        b.plate:SetFill(b.active and C.pickWash or C.ridge, not b.active and (b.hover and 0.6 or 0.25) or nil)
        b.plate:SetRing(b.active and C.gold or (b.hover and C.ctlEdgeHi or C.hairStrong))
        Theme:SetRole(b.fs, Theme:WordRole(b.active and "labelBold" or "label"), b.active and C.lite or (lit and C.inkHi or C.dim))
    end
    function b:SetActive(on)
        b.active = on and true or false
        paint()
    end
    b:SetScript("OnEnter", function() b.hover = true paint() end)
    b:SetScript("OnLeave", function() b.hover = false paint() end)
    b:SetScript("OnClick", onClick)
    paint()
    return b
end

-- The gold stroke beside a changed field: says so, a click puts the default back.
function K.ChangedMark(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(11, 22)
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetTexture(ns.Theme.bar)
    t:SetSize(3, 14)
    t:SetPoint("CENTER")
    local c = ns.Theme.color.gold
    t:SetVertexColor(c[1], c[2], c[3], 1)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:SetText(self.cell.field)
        ns.Theme:TipLine(GameTooltip, L("Geändert. Ein Klick stellt die Vorgabe wieder her."), true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        GameTooltip:Hide()
        self.reset(self, self.cell)
    end)
    b:Hide()
    return b
end

-- A column of field rows in a card. A row nothing of which is shown takes no room.
function K.Flow(parent, left, top)
    local F, rows = { marks = {} }, {}
    -- h: height of the row, nil = as high as its wrapped text. Parts: { region, x, lower by }.
    function F.Row(h, ...)
        local parts = { ... }
        rows[#rows + 1] = { h = h, parts = parts }
        return parts
    end
    function F.Layout()
        local y = top
        for _, r in ipairs(rows) do
            local on, h = false, r.h
            for _, p in ipairs(r.parts) do on = on or p[1]:IsShown() end
            if on and not h then
                local fs = r.parts[1][1]
                on = (fs:GetText() or "") ~= ""
                h = math.max(14, fs:GetStringHeight() or 14) + 10
            end
            if on then
                for _, p in ipairs(r.parts) do
                    p[1]:ClearAllPoints()
                    p[1]:SetPoint("TOPLEFT", parent, "TOPLEFT", left + (p[2] or 0), y - (p[3] or 0))
                end
                r.y = y
                y = y - h
            end
            r.on = on
        end
        return y
    end
    -- Marks the fields of these changed values (PartValues.lua) by their labels. Call it after Layout.
    function F.Mark(cells, reset)
        for _, m in ipairs(F.marks) do m:Hide() end
        local n = 0
        for _, r in ipairs(rows) do
            for i, p in ipairs(r.on and r.parts or {}) do
                local name = p[1]:IsShown() and (p[1].undoName or p[1].box and p[1].searchText)
                for _, cell in ipairs(name and cells or {}) do
                    if cell.marks[name] then
                        n = n + 1
                        local m = F.marks[n] or K.ChangedMark(parent)
                        F.marks[n], m.cell, m.reset = m, cell, reset
                        -- A field has its label first, a second switch stands further right.
                        m:SetPoint("TOPLEFT", parent, "TOPLEFT", left - 13 + (i > 1 and p[1].box and p[2] or 0), r.y)
                        m:Show()
                    end
                end
            end
        end
    end
    -- A label with its control beside it.
    function F.Field(text, control, x)
        local label = ns.Theme:Text(parent, nil, ns.Theme.color.dim, "label")
        label:SetText(L(text))
        control.undoName = control.undoName or L(text)  -- what the undo button calls it
        F.Row(34, { label, 0, 4 }, { control, x or 108 })
        return label
    end
    -- A text over the card's whole width.
    function F.Text(ink, role, w)
        local fs = ns.Theme:Text(parent, nil, ink, role)
        fs:SetWidth(w)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        F.Row(nil, { fs })
        return fs
    end
    return F
end

-- Grid and snapping switches.
function K.GridChecks(list, width, getGrid, setGrid, getSnap, setSnap, onGrid)
    local UI = ns.UI
    local grid = UI.Check(list, width, "Raster", getGrid, setGrid, onGrid)
    grid:SetPoint("BOTTOMLEFT", 10, 34)
    local snap = UI.Check(list, width, "Einrasten", getSnap, setSnap)
    snap:SetPoint("BOTTOMLEFT", 10, 10)
    grid:Refresh()
    snap:Refresh()
    return grid, snap
end

-- Position bar: hint, X and Y steppers, six align buttons. o: { getX, setX, getY, setY, xMin,
-- xMax, yMin, yMax, onChange, align(where) }; the align buttons stand under X and Y.
function K.PosBar(parent, x, y, w, o)
    local UI, Theme, C = ns.UI, ns.Theme, ns.Theme.color
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    bar:SetSize(w, 66)
    Theme:Plate(bar, { radius = Theme.radius.nest, fill = C.wellDeep, ring = false })
    bar.parts, bar.align = {}, {}
    local function part(p) bar.parts[#bar.parts + 1] = p return p end
    bar.hint = Theme:Text(bar, nil, C.dim, "hint")
    bar.hint:SetPoint("LEFT", 12, 0)
    bar.hint:SetPoint("RIGHT", -12, 0)
    bar.hint:SetJustifyH("LEFT")
    local function n(v) return ("%d"):format(v) end
    local xl = part(Theme:Text(bar, nil, C.dim, "label"))
    xl:SetPoint("LEFT", 12, 15)
    xl:SetText("X")
    bar.mark = K.ChangedMark(bar)  -- PartValues.lua
    bar.mark:SetPoint("LEFT", 0, 15)
    bar.posX = part(UI.Stepper(bar, o.getX, o.setX, o.xMin, o.xMax, 1, n, o.onChange, { edit = true }))
    bar.posX:SetPoint("LEFT", xl, "RIGHT", 6, 0)
    local yl = part(Theme:Text(bar, nil, C.dim, "label"))
    yl:SetPoint("LEFT", bar.posX, "RIGHT", 12, 0)
    yl:SetText("Y")
    bar.posY = part(UI.Stepper(bar, o.getY, o.setY, o.yMin, o.yMax, 1, n, o.onChange, { edit = true }))
    bar.posY:SetPoint("LEFT", yl, "RIGHT", 6, 0)
    local prev = bar.posY
    for _, a in ipairs({ { "left", "Links" }, { "hcenter", "Mitte" }, { "right", "Rechts" }, { "top", "Oben" },
        { "vcenter", "Mitte" }, { "bottom", "Unten" } }) do
        local b = part(UI.Button(bar, a[2], 52, function() o.align(a[1]) end))
        if prev == bar.posY then b:SetPoint("LEFT", 12, -15)
        else b:SetPoint("LEFT", prev, "RIGHT", 4, 0) end
        b.searchText = nil
        bar.align[#bar.align + 1] = b
        prev = b
    end
    return bar
end

-- Font and outline pickers of a text; "Wie alle" is stored as nil.
function K.FontPicker(parent, width, get, set, onChange)
    local Look = ns.Look
    return ns.UI.Dropdown(parent, width, function() return Look:TextFontChoices(true) end,
        function() return get("font") or "all" end, function(v) set("font", v ~= "all" and v or nil) end, onChange,
        function(k) return k ~= "all" and Look:FontPath(k) or nil end)
end
function K.OutlinePicker(parent, width, get, set, onChange)
    return ns.UI.Dropdown(parent, width, function() return ns.Look:OutlineChoices(true) end,
        function() return get("outline") or "all" end, function(v) set("outline", v ~= "all" and v or nil) end, onChange)
end
