local _, ns = ...
local L = ns.L

-- Shared building blocks of the three designers (unit frames: OwnFrames/Designer.lua, cast bars:
-- OwnFrames/CastDesigner.lua + CastInspector.lua, meter rows: DamageMeterSkin/RowDesign.lua).
-- Only what all of them do the same way; each designer keeps its own model and layout.
local K = {}
ns.DesignKit = K

-- Two-click question on a button (code review 02.12.2026: "Alle Elemente zurücksetzen" asks
-- first). Arm turns the label into the question; the next click within `seconds` runs the action,
-- leaving the button or waiting calls it off. Click returns true when it ran an armed action.
-- noteFs (optional, settings pages "Grundlagen" 02.12.2026: say what gets lost): while armed it
-- shows the `warning` given to Arm, afterwards its own text again.
function K.Confirm(btn, label, seconds, noteFs)
    local c = { token = 0 }
    function c.Disarm()
        c.token = c.token + 1
        btn.armed, c.action = false, nil
        btn.label:SetText(L(label))
        if noteFs and c.saved ~= nil then
            noteFs:SetText(c.saved)
            c.saved = nil
        end
    end
    function c.Arm(question, action, warning)
        c.Disarm()
        btn.armed, c.action = true, action
        btn.label:SetText(question)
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

-- Undo and redo ---------------------------------------------------------------------------------
-- A stack of copies of the edited state. snapshot() copies the state now, restore(state) puts a
-- copy back. Record(merge) is called after every change: it keeps the state from before (last)
-- as one undo step; steps with the same merge key while nothing else happens between them make
-- one step together (arrow key nudges, a stepper held down). At most `limit` steps (40).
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

-- Changes that rebuild real frames run at most once per engine frame (code review 02.12.2026:
-- holding an arrow key rebuilt every unit frame on each repeat). Queue marks, Flush runs a
-- pending pass at once (window closes, tests).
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

-- Grid and snapping ------------------------------------------------------------------------------
-- Screen px between grid lines: the grid step in layout units, doubled until lines are 8 px apart.
function K.GridPx(grid, scale)
    local step = grid
    while step * scale < 8 do step = step * 2 end
    return step * scale
end

-- Grid lines over a work area (pooled textures, one screen pixel thick), aligned to an origin
-- given in screen coordinates (left, top).
function K.Grid(canvas, w, h)
    local g, lines = {}, {}
    function g:Draw(on, left, top, px)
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

-- An offset after a drop: within `near` of its anchor it sits on it; with the grid on, on the grid.
function K.SnapOffset(v, snapOn, gridOn, near, grid)
    if not snapOn then return v end
    if math.abs(v) <= near then return 0 end
    if gridOn then return math.floor(v / grid + 0.5) * grid end
    return v
end

-- Within `near` of one of the candidates: that one (rounded) and true; else v and false.
function K.SnapNear(v, list, near)
    for _, c in ipairs(list) do if math.abs(v - c) <= near then return math.floor(c + 0.5), true end end
    return v, false
end

-- Aligning a text anchored by point and offset (cast bars, meter rows): the anchor point moves to
-- the side, the offset becomes a small inset (4 px at the sides, 0 elsewhere).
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

-- Keys of a designer window: arrows nudge (Shift: 10 px), Ctrl+Z / Ctrl+Y undo and redo, Delete
-- and Tab where the designer has them. Out of combat only; unused keys go on to the game.
-- k: { nudge(dx, dy) -> used, undo, redo, delete() -> used, tab(dir) -> used }
function K.Keys(win, k)
    ns.UI.ArrowKeys(win, k.nudge)
    local arrows = win:GetScript("OnKeyDown")
    win:SetScript("OnKeyDown", function(self, key)
        if not InCombatLockdown() then
            local ctrl = IsControlKeyDown and IsControlKeyDown()
            if ctrl and (key == "Z" or key == "Y") then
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
end

-- Pieces of the window ---------------------------------------------------------------------------
-- A row of an element list: the pick plate (gold ring), a dot that shows or hides (filled gold
-- or an empty ring), the label. o: { height, onDot(row), hover (a second, quiet plate), tip }.
function K.ListRow(list, o)
    local Theme, C = ns.Theme, ns.Theme.color
    local r = CreateFrame("Button", nil, list)
    r:SetHeight(o.height or 22)
    r.sel = Theme:Plate(r, { radius = Theme.radius.control, fill = C.pickWash, ring = C.gold })
    if o.hover then
        r.hover = Theme:Plate(r, { radius = Theme.radius.control, fill = C.pickWash, ring = false })
        r.hover:SetShown(false)
    end
    local dot = CreateFrame("Button", nil, r)
    dot:SetSize(14, 14)
    dot:SetPoint("LEFT", 4, 0)
    Theme:Plate(dot, { radius = 7, fill = C.wellDeep, ring = C.hairStrong, keepRing = true })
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

-- Grid and snapping switches at the foot of an element list.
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

-- The position bar under the work area: a hint while nothing fits, X and Y steppers and the six
-- align buttons. o: { getX, setX, getY, setY, xMin, xMax, yMin, yMax, onChange, align(where),
-- hintRight (the hint spans the bar) }. Returns the bar with parts, hint, posX, posY, align.
function K.PosBar(parent, x, y, w, o)
    local UI, Theme, C = ns.UI, ns.Theme, ns.Theme.color
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    bar:SetSize(w, 36)
    Theme:Plate(bar, { radius = Theme.radius.nest, fill = C.wellDeep, ring = C.hair, keepRing = true })
    bar.parts, bar.align = {}, {}
    local function part(p) bar.parts[#bar.parts + 1] = p return p end
    bar.hint = Theme:Text(bar, nil, C.dim, "hint")
    bar.hint:SetPoint("LEFT", 12, 0)
    if o.hintRight then
        bar.hint:SetPoint("RIGHT", -12, 0)
        bar.hint:SetJustifyH("LEFT")
    end
    local function n(v) return ("%d"):format(v) end
    local xl = part(Theme:Text(bar, nil, C.dim, "label"))
    xl:SetPoint("LEFT", 12, 0)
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
        b:SetPoint("LEFT", prev, "RIGHT", prev == bar.posY and 14 or 4, 0)
        b.searchText = nil
        bar.align[#bar.align + 1] = b
        prev = b
    end
    return bar
end

-- Font and outline pickers of a text (Teil 1, wish 02.12.2026): "Wie alle" first, stored as nil.
-- get(field) returns the stored key or nil, set(field, key or nil).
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
