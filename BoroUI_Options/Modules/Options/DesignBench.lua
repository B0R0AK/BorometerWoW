local ns = BoroUI_NS
local L = ns.L

-- The workbench of the designers: pills, state buttons, the glass boxes over the parts, the tool
-- bar with grips at the picked part, and the window that holds them (K.Bench).
local K, Theme = ns.DesignKit, ns.Theme
local C = Theme.color
local GAP, BAR_H = 8, 32

-- Pills in a row. list: { { key, label }, ... }; the first stands at x, y of `parent`, or right of
-- the region `after`. pills.Light(key) lights one.
function K.Pills(parent, list, choose, x, y, after)
    local pills, at = {}, 0
    for i, e in ipairs(list) do
        local b = K.Pill(parent, e[2], function() choose(e[1]) end)
        if after then b:SetPoint("LEFT", after, "RIGHT", 18 + at, 3) else b:SetPoint("TOPLEFT", x + at, y) end
        b.key = e[1]
        at = at + b.natural + 6
        pills[i] = b
    end
    function pills.Light(key) for _, b in ipairs(pills) do b:SetActive(b.key == key) end end
    return pills
end

-- State buttons in a column at the upper left of the stage. states: { { key, label }, ... }; h: their height.
function K.StateButtons(canvas, states, w, choose, h)
    local head = Theme:Text(canvas, nil, C.dimmer, "hint")
    head:SetPoint("TOPLEFT", 14, -14)
    head:SetText(L("Zustand zeigen"))
    local buttons = {}
    for i, st in ipairs(states) do
        local b = K.Pill(canvas, st[2], function() choose(st[1]) end, h)
        b:SetWidth(w)
        b.state = st[1]
        buttons[i] = b
    end
    -- Lights the state shown; knows(state) false hides a button.
    function buttons.Refresh(now, knows)
        local y = -34
        for _, b in ipairs(buttons) do
            local on = not knows or knows(b.state)
            b:SetShown(on)
            if on then
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", 12, y)
                b:SetActive(b.state == now)
                y = y - (h or 32) - 5
            end
        end
    end
    return buttons
end

-- Glass over a part: clear at rest, a light edge under the pointer, gold when picked.
-- dim: a faint ground, for a part that is dragged or under the pointer.
function K.PaintGlass(b, picked, dim)
    b.plate:SetRing(picked and C.gold or C.ctlEdgeHi, (picked or b.over) and 1 or 0)
    b.plate:SetFill(C.pitch, dim and 0.2 or 0)
    b:EnableMouseWheel(picked)
end

-- Tool bar and grips of the picked part. o: { step(dir), align(where), hide() }.
function K.ToolBar(canvas, parent, o)
    -- Four small golden squares on the corners of the picked part.
    local grips = CreateFrame("Frame", nil, parent)
    grips.dots = {}
    for i, p in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local t = grips:CreateTexture(nil, "OVERLAY")
        t:SetTexture(Theme.bar)
        t:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        t:SetSize(6, 6)
        t:SetPoint("CENTER", grips, p, 0, 0)
        grips.dots[i] = t
    end
    local bar = CreateFrame("Frame", nil, canvas)
    bar:SetHeight(BAR_H)
    bar:EnableMouse(true)
    bar:SetFrameLevel(canvas:GetFrameLevel() + 90)
    Theme:Plate(bar, { radius = Theme.radius.pill, grad = Theme.grad.lift2, ring = C.hairStrong, keepRing = true, lit = true })
    local function tool(text, x, w, fn)
        local b = ns.UI.Button(bar, text, w, fn)
        b:SetPoint("LEFT", x, 0)
        b.searchText = nil
        return b
    end
    bar.less = tool("A–", 6, 30, function() o.step(-1) end)
    bar.more = tool("A+", 38, 30, function() o.step(1) end)
    bar.align = {}
    for i, a in ipairs({ { "left", "Links" }, { "hcenter", "Mitte" }, { "right", "Rechts" } }) do
        local b = K.Pill(bar, a[2], function() o.align(a[1]) end, 24)
        b.where = a[1]
        bar.align[i] = b
    end
    bar.hide = tool("Ausblenden", 0, 86, function() o.hide() end)

    -- Stands at `box`; nil hides both. s: x, y, w, h of the box on the stage, top (lowest y of the
    -- free strip above), text ("A" on the buttons), step, hide (false: no such button),
    -- aligned(where) (nil: no align buttons).
    function bar.Place(box, s)
        local on = box ~= nil and box:IsShown()
        bar:SetShown(on)
        grips:SetShown(on)
        if not on then return end
        grips:SetFrameLevel(box:GetFrameLevel() + 20)
        grips:ClearAllPoints()
        grips:SetPoint("TOPLEFT", box, "TOPLEFT", -box.pad, box.pad)
        grips:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", box.pad, -box.pad)
        local step, hide = s.step ~= false, s.hide ~= false
        bar.less:SetShown(step)
        bar.more:SetShown(step)
        bar.less.label:SetText(s.text and "A–" or "–")
        bar.more.label:SetText(s.text and "A+" or "+")
        local w = step and 74 or 6
        for _, b in ipairs(bar.align) do
            b:SetShown(s.aligned ~= nil)
            if s.aligned then
                b:SetPoint("LEFT", w, 0)
                b:SetActive(s.aligned(b.where))
                w = w + b.natural + 4
            end
        end
        bar.hide:SetShown(hide)
        if hide then
            bar.hide:SetPoint("LEFT", w, 0)
            w = w + 86 + 6
        end
        bar:SetShown(w > 6)
        bar:SetWidth(w)
        -- Above the part, below it where the stage ends; always inside the stage.
        local top = s.y + box.pad + GAP + BAR_H
        if top > -s.top then top = s.y - s.h - box.pad - GAP end
        top = math.max(-canvas:GetHeight() + 40, math.min(-s.top, top))
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", canvas, "TOPLEFT",
            math.max(8, math.min(canvas:GetWidth() - w - 8, s.x + (s.w - w) / 2)), top)
    end
    return bar, grips
end

-- Boxes on an enlarged sample ------------------------------------------------------------------------------
-- Edges of a region in its own units, nil while it has no place (or a secret one: hidden from addons).
function K.Rect(r)
    local l, rt, t, b = r:GetLeft(), r:GetRight(), r:GetTop(), r:GetBottom()
    if not (ns.IsPlain(l) and ns.IsPlain(rt) and ns.IsPlain(t) and ns.IsPlain(b)) then return nil end
    return { l = l, r = rt, t = t, b = b, cx = (l + rt) / 2, cy = (t + b) / 2 }
end

-- The anchor of `ref` nearest to a dropped box, and the box's offset from it.
function K.NearestAnchor(box, ref)
    local w, h = ref.r - ref.l, ref.t - ref.b
    local horiz = box.cx < ref.l + w / 3 and "LEFT" or box.cx > ref.r - w / 3 and "RIGHT" or ""
    local vert = box.cy > ref.t - h / 3 and "TOP" or box.cy < ref.b + h / 3 and "BOTTOM" or ""
    local x = horiz == "LEFT" and box.l - ref.l or horiz == "RIGHT" and box.r - ref.r or box.cx - ref.cx
    local y = vert == "TOP" and box.t - ref.t or vert == "BOTTOM" and box.b - ref.b or box.cy - ref.cy
    local point = vert .. horiz
    return point == "" and "CENTER" or point, math.floor(x + 0.5), math.floor(y + 0.5)
end

-- Is a text anchored at `point` on that side?
function K.OnSide(point, where)
    point = point or "CENTER"
    if where == "left" then return point:find("LEFT$") ~= nil end
    if where == "right" then return point:find("RIGHT$") ~= nil end
    return not (point:find("LEFT$") or point:find("RIGHT$"))
end

-- A box as large as the letters of a text: the text's own field can be much wider.
local function sideOf(fs)
    local j = fs.GetJustifyH and fs:GetJustifyH()
    return (j == "RIGHT" or j == "CENTER") and j or "LEFT"
end
function K.HugText(b, fs)
    local side, w, h, room = sideOf(fs), fs:GetStringWidth(), fs:GetStringHeight(), fs:GetWidth()
    -- A cut-off text ends where its field ends.
    if w and ns.IsPlain(room) and room > 0 then w = math.min(w, room) end
    b:ClearAllPoints()
    b:SetPoint(side, fs, side, 0, 0)
    b:SetSize(math.max(8, w or 30), math.max(8, h or 12))
end

-- A glass box on `parent`, the frame laid over the enlarged sample. o: { pick(), hover(on), wheel(dir),
-- region() (the part that moves along), drop(self, moved) }; without `drop` the box cannot be dragged.
function K.GlassBox(parent, o)
    local b = CreateFrame("Button", nil, parent)
    b:RegisterForClicks("LeftButtonUp")
    b.pad = 3
    -- The edge lies on a child in normal scale, so it stays thin on the enlarged sample.
    b.glass = CreateFrame("Frame", nil, b)
    b.glass:SetAllPoints(b)
    b.plate = Theme:Plate(b.glass, { radius = Theme.radius.control, fill = C.pitch, alpha = 0, ring = C.ctlEdge,
        keepRing = true, inset = -b.pad })
    b:SetHitRectInsets(-1, -1, -1, -1)
    b:SetScript("OnEnter", function() o.hover(true) end)
    b:SetScript("OnLeave", function() o.hover(false) end)
    b:SetScript("OnMouseWheel", function(_, dir) o.wheel(dir) end)
    if not o.drop then
        b:SetScript("OnClick", o.pick)
        return b
    end
    b:SetMovable(true)
    b:SetClampedToScreen(true)
    b:SetScript("OnMouseDown", function(self, button)
        if button == "RightButton" then return end
        self.dragging = true
        o.pick()
        self.downX, self.downY = self:GetLeft(), self:GetTop()
        -- The box hung on its part. It gets a place of its own, then the part hangs on the box.
        local r, p = K.Rect(self), K.Rect(parent)
        if r and p then
            self:ClearAllPoints()
            self:SetPoint("TOPLEFT", parent, "TOPLEFT", r.l - p.l, r.t - p.t)
            self:SetSize(r.r - r.l, r.t - r.b)
        end
        self:StartMoving()
        local part = o.region()
        local side = part:IsObjectType("FontString") and sideOf(part) or "CENTER"
        part:ClearAllPoints()
        part:SetPoint(side, self, side, 0, 0)
    end)
    b:SetScript("OnMouseUp", function(self)
        if not self.dragging then return end
        self:StopMovingOrSizing()
        self.dragging = false
        -- A click without movement writes nothing.
        local x, y = self:GetLeft(), self:GetTop()
        local still = x and self.downX and math.abs(x - self.downX) < 0.5 and math.abs(y - self.downY) < 0.5
        o.drop(self, not still)
    end)
    return b
end

-- The bench ----------------------------------------------------------------------------------------------------
-- List of parts, stage with position bar, card with the fields; the same measures as in the unit
-- frame designer: 1320 wide fits a screen of 1920 x 1080 at UI scale 1.
local W, PAD, LIST_W, CANVAS_W, CARD_W, CARD_PAD, TOP = 1320, 20, 190, 726, 340, 16, 56
local X0 = PAD + LIST_W + 12
K.FIELD_W, K.INNER_W = 200, CARD_W - 2 * CARD_PAD

-- D is the designer: Picked, Pick, Hover, Undo, Redo, Align, Nudge, Remove, ToggleShown, Step(dir, merge).
-- o: { title, height (of the stage), hint, parts = { { key, label } }, pills, choose(key), current(),
-- states, stateW, state(), setState(key), shown(key), fixed = { key = true } (always there),
-- tools(key) -> settings for bar.Place, titleOf(key), history, gridDraw(), pos = { getX, setX, getY, setY, xMin,
-- xMax, yMin, yMax, onChange }, movable(key), posHint(key), host: the frame the bench fills (at least
-- 1320 wide), nil: a window of its own }
function K.Bench(D, o)
    local UI = ns.UI
    local B = { rows = {}, boxes = {}, gridOn = true, snapOn = true, canvasW = CANVAS_W, canvasH = o.height }
    local win = K.Host(o.title, W, TOP + o.height + 44 + PAD, o.host)
    if o.host then win:SetAllPoints(o.host) end
    B.win = win
    K.Keys(win, { nudge = function(dx, dy) return D.Nudge(dx, dy) end, undo = function() D.Undo() end,
        redo = function() D.Redo() end,
        delete = function()
            if not D.Picked() then return false end
            D.Remove(D.Picked())
            return true
        end,
        tab = function(dir)
            local at = 0
            for i, el in ipairs(o.parts) do if el.key == D.Picked() then at = i end end
            at = at == 0 and (dir > 0 and 1 or #o.parts) or (at - 1 + dir) % #o.parts + 1
            D.Pick(o.parts[at].key)
        end })
    B.pills = K.Pills(win, o.pills, function(key) if key ~= o.current() then o.choose(key) end end, PAD, -14, win.titleText)
    -- Undo and redo, left of the close button.
    B.redo = UI.Button(win, "Wiederholen", 100, function() D.Redo() end)
    B.redo:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD - 28, -12)
    B.undo = UI.Button(win, "Rückgängig", 100, function() D.Undo() end)
    B.undo:SetPoint("RIGHT", B.redo, "LEFT", -6, 0)

    -- Stage.
    local canvas = CreateFrame("Frame", nil, win)
    B.canvas = canvas
    canvas:SetPoint("TOPLEFT", X0, -TOP)
    canvas:SetSize(CANVAS_W, o.height)
    canvas:SetClipsChildren(true)
    canvas.well = Theme:Plate(canvas, { radius = Theme.radius.nest, fill = C.wellDeep, ring = false })
    canvas.hint = Theme:Text(canvas, nil, C.dimmer, "hint")
    canvas.hint:SetPoint("BOTTOMLEFT", 14, 10)
    canvas.hint:SetText(L(o.hint))
    B.grid = K.Grid(canvas)
    B.states = K.StateButtons(canvas, o.states, o.stateW, function(key) o.setState(key) end)
    -- The middle of the room beside the state buttons, for the sample; and that room's size.
    B.mid = CreateFrame("Frame", nil, canvas)
    B.mid:SetSize(1, 1)
    B.mid:SetPoint("CENTER", canvas, "CENTER", (o.stateW + 24) / 2, 4)
    B.roomW, B.roomH = CANVAS_W - o.stateW - 60, o.height - 110
    B.bar, B.grips = K.ToolBar(canvas, canvas, { step = function(dir) D.Step(dir) end,
        align = function(where) D.Align(where) end, hide = function() D.Remove(D.Picked()) end })

    -- Parts on the left.
    local list = CreateFrame("Frame", nil, win)
    B.list = list
    list:SetPoint("TOPLEFT", PAD, -TOP)
    list:SetSize(LIST_W, o.height + 44)
    list.card = Theme:Plate(list, { radius = Theme.radius.nest, fill = C.pitch, alpha = 0.42, ring = false, section = true })
    UI.FieldHead(list, "Teile"):SetPoint("TOPLEFT", 10, -8)
    for i, el in ipairs(o.parts) do
        local r = K.ListRow(list, { height = 22, hover = true, tip = true, onDot = function() D.ToggleShown(el.key) end })
        r:SetPoint("TOPLEFT", 6, -36 - (i - 1) * 24)
        r:SetPoint("RIGHT", list, "RIGHT", -6, 0)
        r.fs:SetWordWrap(false)
        r.fs:SetText(L(el.label))
        r.dot:SetShown(not o.fixed[el.key])
        r:SetScript("OnClick", function() D.Pick(el.key) end)
        r:SetScript("OnEnter", function() D.Hover(el.key, true) end)
        r:SetScript("OnLeave", function() D.Hover(el.key, false) end)
        r.key = el.key
        B.rows[i] = r
    end
    K.GridChecks(list, LIST_W - 20, function() return B.gridOn end, function(v) B.gridOn = v end,
        function() return B.snapOn end, function(v) B.snapOn = v end, function() o.gridDraw() end)

    -- Card on the right.
    local card = CreateFrame("Frame", nil, win)
    B.card = card
    card:SetPoint("TOPLEFT", X0 + CANVAS_W + 12, -TOP)
    card:SetSize(CARD_W, o.height + 44)
    Theme:Plate(card, { radius = Theme.radius.nest, fill = C.pitch, alpha = 0.42, ring = false, section = true })
    B.flow = K.Flow(card, CARD_PAD, -14)
    B.title = UI.FieldHead(card, "Element")
    B.flow.Row(36, { B.title })

    local pos = o.pos
    pos.hintRight, pos.align = true, function(where) D.Align(where) end
    B.posBar = K.PosBar(win, X0, -TOP - o.height - 8, CANVAS_W, pos)

    -- Glass box of a part on `over`; region and drop: see K.GlassBox.
    function B.Box(key, over, region, drop)
        local b = K.GlassBox(over, { pick = function() D.Pick(key) end, hover = function(on) D.Hover(key, on) end,
            wheel = function(dir)
                if D.Picked() == key then D.Step(dir > 0 and 1 or -1, "wheel:" .. tostring(o.current()) .. ":" .. key) end
            end, region = region, drop = drop })
        B.boxes[key] = b
        return b
    end

    -- Pointer over a part or its row: both light up.
    local hoverKey
    function B.Hover(key, on)
        hoverKey = on and key or nil
        B.boxes[key].over = on
        B.Paint()
    end
    function B.Paint()
        local picked = D.Picked()
        for key, b in pairs(B.boxes) do
            K.PaintGlass(b, picked == key, b.dragging or picked ~= key and b.over)
        end
        for _, r in ipairs(B.rows) do
            local sel, on = picked == r.key, o.shown(r.key)
            Theme:SetRole(r.fs, sel and "labelBold" or "label", sel and C.lite or (on and C.text or C.dimmer))
            r.sel:SetShown(sel)
            r.hover:SetShown(not sel and hoverKey == r.key)
            r.dotOn:SetShown(on)
        end
    end
    function B.HoverKey() return hoverKey end

    -- After every drawing of the sample. scale: how far it is enlarged.
    function B.Refresh(scale)
        local picked = D.Picked()
        for _, b in pairs(B.boxes) do b.glass:SetScale(1 / scale) end
        B.Paint()
        B.pills.Light(o.current())
        B.states.Refresh(o.state())
        B.title:SetText(Theme.Upper(L(o.titleOf(picked))))
        B.undo:SetAlpha(#o.history.undo > 0 and 1 or 0.4)
        B.redo:SetAlpha(#o.history.redo > 0 and 1 or 0.4)
        -- Position bar.
        local bar, move = B.posBar, picked ~= nil and o.movable(picked)
        for _, part in ipairs(bar.parts) do part:SetShown(move) end
        for _, b in ipairs(bar.align) do b:SetShown(move and o.tools(picked).aligned ~= nil) end
        bar.hint:SetShown(not move)
        bar.hint:SetText(L(o.posHint(picked)))
        if move then bar.posX:Refresh() bar.posY:Refresh() end
        -- Tool bar; out of the way while its part is dragged.
        local box = picked and B.boxes[picked]
        if not box or box.dragging then
            B.bar.Place(nil)
            return
        end
        local s = o.tools(picked)
        -- Sample and stage have different scales: the box's place is counted over to the stage's units.
        local r, c = K.Rect(box), K.Rect(canvas)
        s.x, s.y, s.w, s.h = CANVAS_W / 2, -o.height / 2, 0, 0
        if r and c then
            s.x, s.y, s.w, s.h = r.l * scale - c.l, r.t * scale - c.t, (r.r - r.l) * scale, (r.t - r.b) * scale
        end
        s.top = 10
        B.bar.Place(box, s)
    end
    return B
end
