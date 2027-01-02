local _, ns = ...
local L = ns.L

-- Shared building blocks of the designers (unit frames, cast bars, meter rows).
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

-- Undo and redo: a stack of state copies. Record(merge) keeps one step; the same merge key
-- in a row makes one step. At most `limit` steps.
function K.History(snapshot, restore, copy, limit)
    copy = copy or ns.Copy
    limit = limit or 40
    local h = { undo = {}, redo = {}, last = nil, key = nil, merge = nil }
    function h:Reset(key)
        self.undo, self.redo = {}, {}
        self.key, self.merge = key, nil
        self.last = snapshot()
    end
    function h:Record(merge)
        if ns.UI.previewing then return end  -- a colour that is only tried
        if not (merge and self.merge == merge and #self.undo > 0) then
            self.undo[#self.undo + 1] = self.last or {}
            if #self.undo > limit then table.remove(self.undo, 1) end
        end
        self.redo = {}
        self.last = snapshot()
        self.merge = merge
    end
    local function step(from, to)
        local state = table.remove(from)
        if state == nil then return false end
        to[#to + 1] = snapshot()
        restore(state)
        h.last = copy(state)
        h.merge = nil
        return true
    end
    function h:Undo() return step(self.undo, self.redo) end
    function h:Redo() return step(self.redo, self.undo) end
    return h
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

-- Keys of a designer window: arrows, Ctrl+Z / Ctrl+Y, Delete, Tab. Out of combat only.
-- k: { nudge(dx, dy), undo, redo, delete(), tab(dir) }; without undo and redo Ctrl+Z and Ctrl+Y go on.
function K.Keys(win, k)
    ns.UI.ArrowKeys(win, k.nudge)
    local arrows = win:GetScript("OnKeyDown")
    win:SetScript("OnKeyDown", function(self, key)
        if not InCombatLockdown() then
            local ctrl = IsControlKeyDown and IsControlKeyDown()
            if ctrl and k.undo and (key == "Z" or key == "Y") then
                if key == "Z" then k.undo() else k.redo() end
                self:SetPropagateKeyboardInput(false)
                return
            end
            if key == "DELETE" and k.delete and k.delete() then
                self:SetPropagateKeyboardInput(false)
                return
            end
            if key == "TAB" and k.tab then
                k.tab(IsShiftKeyDown and IsShiftKeyDown() and -1 or 1)
                self:SetPropagateKeyboardInput(false)
                return
            end
        end
        if arrows then arrows(self, key) end
    end)
    -- In a fight the game does not let a window decide who gets a key: all go to the game before it starts.
    ns.Events:Register("PLAYER_REGEN_DISABLED", win, function() win:SetPropagateKeyboardInput(true) end)
end

-- What a designer stands in: a window of its own, or the frame `host` (a page of the settings), which it fills.
function K.Host(title, w, h, host)
    if not host then
        local win = ns.UI.Dialog(title, nil, w, h, true)
        win:SetFrameStrata("FULLSCREEN_DIALOG")  -- above the settings window
        win:SetToplevel(true)
        return win
    end
    local win = CreateFrame("Frame", nil, host)
    win:SetFrameLevel(host:GetFrameLevel() + 3)
    win:Hide()
    return win
end

-- A row of an element list. o: { height, onDot(row), hover, tip }.
function K.ListRow(list, o)
    local Theme, C = ns.Theme, ns.Theme.color
    local r = CreateFrame("Button", nil, list)
    r:SetHeight(o.height or 22)
    -- The picked row: a quiet gold field with a short stroke at its left.
    r.sel = Theme:Plate(r, { radius = Theme.radius.control, fill = C.pickWash, ring = false })
    local mark = r:CreateTexture(nil, "ARTWORK")
    mark:SetTexture(Theme.bar)
    mark:SetPoint("TOPLEFT", 0, -4)
    mark:SetPoint("BOTTOMLEFT", 0, 4)
    mark:SetWidth(3)
    mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    r.sel.mark = mark
    local setShown = r.sel.SetShown
    function r.sel:SetShown(v) setShown(self, v) mark:SetShown(v and true or false) end
    if o.hover then
        r.hover = Theme:Plate(r, { radius = Theme.radius.control, fill = C.pickWash, ring = false })
        r.hover:SetShown(false)
    end
    local dot = CreateFrame("Button", nil, r)
    dot:SetSize(14, 14)
    dot:SetPoint("LEFT", 4, 0)
    -- Round dot: the round fill and ring textures of the minimap shape (no nine-slice for 14 px).
    local round = Theme.minimapShape.round
    local disc = dot:CreateTexture(nil, "BACKGROUND")
    disc:SetTexture(round.fill)
    disc:SetAllPoints()
    disc:SetVertexColor(C.wellDeep[1], C.wellDeep[2], C.wellDeep[3], C.wellDeep[4])
    local edge = dot:CreateTexture(nil, "BORDER")
    edge:SetTexture(round.ring)
    edge:SetAllPoints()
    edge:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], C.hairStrong[4])
    r.dotOn = dot:CreateTexture(nil, "OVERLAY")
    r.dotOn:SetTexture(Theme.bar)
    r.dotOn:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    r.dotOn:SetSize(6, 6)
    r.dotOn:SetPoint("CENTER")
    r.dot = dot
    dot:SetScript("OnClick", function() o.onDot(r) end)
    if o.tip then
        dot:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L("Zeigen oder ausblenden"))
            GameTooltip:Show()
        end)
        dot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    r.fs = Theme:Text(r, nil, C.text, "label")
    r.fs:SetPoint("LEFT", dot, "RIGHT", 8, 0)
    r.fs:SetPoint("RIGHT", r, "RIGHT", -4, 0)
    r.fs:SetJustifyH("LEFT")
    return r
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

-- A column of field rows in a card. A row nothing of which is shown takes no room.
function K.Flow(parent, left, top)
    local F, rows = {}, {}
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
                y = y - h
            end
        end
        return y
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
-- xMax, yMin, yMax, onChange, align(where), hintRight, twoLines (the align buttons under X and Y) }.
function K.PosBar(parent, x, y, w, o)
    local UI, Theme, C = ns.UI, ns.Theme, ns.Theme.color
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    bar:SetSize(w, o.twoLines and 66 or 36)
    Theme:Plate(bar, { radius = Theme.radius.nest, fill = C.wellDeep, ring = false })
    bar.parts, bar.align = {}, {}
    local function part(p) bar.parts[#bar.parts + 1] = p return p end
    bar.hint = Theme:Text(bar, nil, C.dim, "hint")
    bar.hint:SetPoint("LEFT", 12, 0)
    if o.hintRight or o.twoLines then
        bar.hint:SetPoint("RIGHT", -12, 0)
        bar.hint:SetJustifyH("LEFT")
    end
    local function n(v) return ("%d"):format(v) end
    local xl = part(Theme:Text(bar, nil, C.dim, "label"))
    xl:SetPoint("LEFT", 12, o.twoLines and 15 or 0)
    xl:SetText("X")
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
        if o.twoLines and prev == bar.posY then b:SetPoint("LEFT", 12, -15)
        else b:SetPoint("LEFT", prev, "RIGHT", prev == bar.posY and 14 or 4, 0) end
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
