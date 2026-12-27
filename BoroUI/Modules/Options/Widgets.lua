local _, ns = ...
local L = ns.L

-- Controls of BoroUI's option windows: buttons, toggles, checks, steppers, dialogs.
-- No Blizzard templates.
local UI = {}
ns.UI = UI

-- Runs a control's change. The options addon replaces this with one that also records the step for undo.
function UI.Edit(_, fn) fn() end
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius

-- Secure buttons inside BoroUI's windows: a frame with a protected child is protected in
-- combat. So at PLAYER_REGEN_DISABLED each moves to a hidden holder and returns afterwards.
-- A window first built in combat gets a plain button.
local secureKids, limbo = {}, nil
function UI.SecureTemplate()
    if InCombatLockdown and InCombatLockdown() then return nil end
    return "SecureActionButtonTemplate"
end
function UI.SecureGuard(b)
    if not limbo then
        limbo = CreateFrame("Frame", nil, UIParent)
        limbo:Hide()
        ns.Events:Register("PLAYER_REGEN_DISABLED", secureKids, function()
            for kid in pairs(secureKids) do
                local st = { parent = kid:GetParent(), points = {}, shown = kid:IsShown() }
                for i = 1, kid:GetNumPoints() do st.points[i] = { kid:GetPoint(i) } end
                kid.secureHome = st
                kid:SetParent(limbo)
                kid:ClearAllPoints()
            end
        end)
        ns.Events:Register("PLAYER_REGEN_ENABLED", secureKids, function()
            for kid in pairs(secureKids) do
                local st = kid.secureHome
                if st then
                    kid.secureHome = nil
                    kid:SetParent(st.parent)
                    kid:ClearAllPoints()
                    for _, pt in ipairs(st.points) do kid:SetPoint(pt[1], pt[2], pt[3], pt[4], pt[5]) end
                    kid:SetShown(st.shown)
                end
            end
        end)
    end
    secureKids[b] = true
end

-- Disabled controls: half alpha, no mouse, ash ink.
local DIM = 0.5
UI.DIM = DIM

-- Label on an inner face that sinks 1 px while the mouse is held down.
local function face(b)
    local f = CreateFrame("Frame", nil, b)
    f:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    f:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
    local held = false
    local function sink(down)
        if held == down then return end
        held = down
        local dy = down and -1 or 0
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", b, "TOPLEFT", 0, dy)
        f:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, dy)
    end
    b:HookScript("OnMouseDown", function() sink(true) end)
    b:HookScript("OnMouseUp", function() sink(false) end)
    b:HookScript("OnHide", function() sink(false) end)
    b.face = f
    return f
end

-- Rest, hover and disabled of a plain button; the hot button keeps its own look. Hover: the
-- surface one step up, a tint wash, bright ink; no gold.
local function paintButton(b)
    local plate, wash, fs = b.plate, b.wash, b.label
    local off = b.disabled
    if b.hot and not off then
        plate:SetFill(Theme.grad.hot)
        plate:SetRing(C.ctlEdge, 0)
        wash:SetShown(false)
        Theme:SetRole(fs, "labelBold", C.inkOnGold)
        return
    end
    local hover = b.hover and not off
    plate:SetFill(hover and Theme.grad.lift3 or Theme.grad.lift2)
    plate:SetRing(hover and C.ctlEdgeHi or C.ctlEdge)
    wash:SetShown(hover and true or false)
    Theme:SetRole(fs, b.hot and "labelBold" or "label", off and C.dimmer or (hover and C.inkHi or C.text))
end

-- Button; SetHot(true) makes it the hot button, SetEnabled(false) greys it out.
function UI.Button(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 24)
    local plate = Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true,
        lit = true })
    local wash = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = false, base = 1 })
    wash:SetShown(false)
    local fs = Theme:Text(face(b), nil, C.text, "label")
    fs:SetPoint("CENTER", 0, 0)
    fs:SetText(L(text))
    b.label, b.plate, b.wash = fs, plate, wash
    b.undoText = L(text)  -- Undo.lua
    b.hot = false
    function b:SetHot(hot)
        self.hot = hot
        paintButton(self)
    end
    -- keepAlpha: the caller dims a whole row itself.
    function b:SetEnabled(on, keepAlpha)
        on = on ~= false
        self.disabled = not on
        if not on then self.hover = false end
        if not keepAlpha then self:SetAlpha(on and 1 or DIM) end
        self:EnableMouse(on)
        paintButton(self)
    end
    b:SetScript("OnEnter", function(self)
        self.hover = true
        paintButton(self)
    end)
    b:SetScript("OnLeave", function(self)
        self.hover = false
        paintButton(self)
    end)
    -- UI.Edit (Undo.lua): what the click changes is one step of the settings window's undo.
    if onClick then
        b:SetScript("OnClick", function(self, ...)
            local mouse, down = ...
            UI.Edit(self, function() onClick(self, mouse, down) end)
        end)
    end
    return b
end

-- Asks for a reload: now or later.
local askWin
function UI.AskReload(message)
    if not askWin then
        askWin = UI.Dialog("Neu laden", nil, 420, 170, true)
        askWin:SetFrameStrata("FULLSCREEN_DIALOG")
        askWin:SetToplevel(true)
        askWin.text = Theme:Text(askWin, nil, C.inkSoft, "label")
        askWin.text:SetPoint("TOPLEFT", 20, -62)
        askWin.text:SetWidth(380)
        askWin.text:SetJustifyH("LEFT")
        askWin.text:SetWordWrap(true)
        local go = UI.Button(askWin, "Jetzt neu laden", 170, function() ReloadUI() end)
        go:SetHot(true)
        go:SetPoint("BOTTOMRIGHT", -20, 18)
        local later = UI.Button(askWin, "Später", 110, function() askWin:Hide() end)
        later:SetPoint("RIGHT", go, "LEFT", -8, 0)
        askWin.go = go
    end
    askWin.text:SetText(L(message or "Damit die Änderung wirkt, muss die Oberfläche neu geladen werden."))
    askWin:ClearAllPoints()
    askWin:SetPoint("CENTER")
    askWin:Show()
    askWin:Raise()
    return askWin
end

-- Quiet glyph button.
function UI.Glyph(parent, text, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(24, 24)
    local fs = Theme:Text(b, Theme.fs.lg, C.dim, "label")
    fs:SetPoint("CENTER")
    fs:SetText(text)
    b:SetScript("OnEnter", function() Theme:SetRole(fs, "label", C.inkHi, Theme.fs.lg) end)
    b:SetScript("OnLeave", function() Theme:SetRole(fs, "label", C.dim, Theme.fs.lg) end)
    b:SetScript("OnClick", onClick)
    b.sign = fs
    return b
end

-- Check. get() returns the state, set(v) stores it; t:Refresh(note) redraws.
function UI.Check(parent, width, label, get, set, onChange)
    local t = CreateFrame("Button", nil, parent)
    t:SetSize(width, 22)
    -- A small switch: the knob sits right and glows while it is on.
    local box = CreateFrame("Frame", nil, t)
    box:SetSize(26, 14)
    box:SetPoint("LEFT", 0, 0)
    -- keepRing: a switch that is off keeps its edge.
    local off = Theme:Plate(box, { radius = R.control, fill = C.wellDeep, ring = C.ctlEdge, keepRing = true })
    local on = Theme:Plate(box, { radius = R.control, fill = C.gold, alpha = 0.28, ring = false, base = 1 })
    local knob = CreateFrame("Frame", nil, box)
    knob:SetSize(10, 10)
    local dot = Theme:Plate(knob, { radius = R.control, round = true, fill = C.dimmer, ring = false })
    -- One ink checked or not, like the row labels; ash only when disabled.
    local fs = Theme:Text(t, nil, C.inkSoft, "label")
    fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
    fs:SetText(L(label))
    t.label = fs
    t.searchText = L(label)  -- the settings search finds it
    local note = Theme:Text(t, nil, C.dimmer, "hint")
    note:SetPoint("LEFT", fs, "RIGHT", 6, 0)
    t.note = note
    function t:Refresh(noteText)
        local state = get() and true or false
        on:SetShown(state)
        knob:ClearAllPoints()
        knob:SetPoint(state and "RIGHT" or "LEFT", state and -2 or 2, 0)
        dot:SetFill(state and C.gold or C.dimmer)
        off:SetRing(state and C.gold or C.ctlEdge, state and 0.4 or nil)
        t.checked = state
        Theme:SetRole(fs, "label", t.disabled and C.dimmer or C.inkSoft)
        note:SetText(L(noteText or ""))
    end
    function t:SetEnabled(state)
        state = state ~= false
        t.disabled = not state
        t:SetAlpha(state and 1 or DIM)
        t:EnableMouse(state)
        Theme:SetRole(fs, "label", t.disabled and C.dimmer or C.inkSoft)
    end
    t:SetScript("OnClick", function()
        UI.Edit(t, function()
            set(not get())
            if onChange then onChange() end
            if t.changed then t.changed() end
        end)
    end)
    t:SetScript("OnEnter", function() off:SetRing(C.ctlEdgeHi) end)
    t:SetScript("OnLeave", function() off:SetRing(t.checked and C.gold or C.ctlEdge, t.checked and 0.4 or nil) end)
    t.box, t.knob = box, knob  -- tests
    t.get, t.set, t.onChange = function() return get() and true or false end, set, onChange  -- ApplyAll.lua
    return t
end

-- One segment of a segmented control (UI.Choice, UI.Chips, the page switch): 26 px; active a
-- raised plate with a ring and the ink of the selection, hover a tint wash and bright ink.
local SEG_H, SEG_PAD = 26, 24
UI.SEG_H = SEG_H
local function paintSegment(b)
    local active, off = b.active, b.disabled
    local hover = b.hover and not active and not off
    b.on:SetShown(active and true or false)
    b.wash:SetShown(hover and true or false)
    local ink = off and C.dimmer or (active and C.lite or (hover and C.inkHi or (b.muted and C.dimmer or C.dim)))
    Theme:SetRole(b.fs, active and "labelBold" or "label", ink)
end
function UI.Segment(parent, text, minW)
    local b = CreateFrame("Button", nil, parent)
    b.on = Theme:Plate(b, { radius = R.control, grad = Theme.grad.surfOn, ring = C.ctlEdge, keepRing = true, lit = true })
    b.wash = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = false, base = 1 })
    local fs = Theme:Text(b, nil, C.dim, "label")
    fs:SetPoint("CENTER")
    fs:SetText(L(text))
    -- Measured bold, so the row stands still when the active one turns bold.
    Theme:SetRole(fs, "labelBold", C.dim)
    local tw = fs.GetStringWidth and fs:GetStringWidth() or 0
    if not tw or tw < 8 then tw = #L(text) * 7 end
    b.natural = math.max(minW or 0, math.floor(tw + 0.5) + SEG_PAD)
    b:SetSize(b.natural, SEG_H)
    b.fs = fs
    b.searchText = L(text)
    function b:SetActive(v)
        self.active = v and true or false
        paintSegment(self)
    end
    function b:SetMuted(v)
        self.muted = v and true or false
        paintSegment(self)
    end
    function b:SetEnabled(v)
        self.disabled = v == false
        if self.disabled then self.hover = false end
        self:EnableMouse(not self.disabled)
        paintSegment(self)
    end
    b:SetScript("OnEnter", function(self)
        self.hover = true
        paintSegment(self)
    end)
    b:SetScript("OnLeave", function(self)
        self.hover = false
        paintSegment(self)
    end)
    paintSegment(b)
    return b
end

-- Toggle row. choices = { { value, "Label" }, ... }. row:FitTo(maxW) turns a row wider
-- than its room into a dropdown.
function UI.Choice(parent, choices, get, set, onChange)
    local row = CreateFrame("Frame", nil, parent)
    row.well = Theme:Plate(row, { radius = R.nest, fill = C.well, ring = C.hair, keepRing = true })
    row.isChoice = true
    row.choices = choices  -- the settings search reads the values
    row.get, row.set, row.onChange = get, set, onChange  -- ApplyAll.lua
    local x, items = 2, {}
    local function changed()
        if onChange then onChange() end
        if row.changed then row.changed() end
    end
    for _, c in ipairs(choices) do
        local b = UI.Segment(row, c[2], 56)
        b:SetPoint("LEFT", x, 0)
        b.value = c[1]
        b:SetScript("OnClick", function()
            UI.Edit(row, function()
                set(c[1])
                row:Refresh()
                changed()
            end)
        end)
        items[#items + 1] = b
        x = x + b.natural + 2
    end
    row:SetSize(x + 2, SEG_H + 4)
    row.natural = x + 2
    row.items = items
    function row:Refresh()
        if row.dropdown then row.dropdown:Refresh() return end
        local v = get()
        for _, b in ipairs(items) do b:SetActive(b.value == v) end
    end
    function row:SetEnabled(on)
        on = on ~= false
        row.disabled = not on
        row:SetAlpha(on and 1 or DIM)
        if row.dropdown then row.dropdown:SetEnabled(on, true) end
        for _, b in ipairs(items) do b:SetEnabled(on) end
    end
    function row:FitTo(maxW)
        if row.dropdown or not maxW or row.natural <= maxW then return false end
        local w = math.max(120, math.min(240, maxW))
        local dd = UI.Dropdown(row, w, choices, get, set, changed)
        dd:SetPoint("LEFT", 0, 0)
        row.dropdown = dd
        row.well:SetShown(false)
        for _, b in ipairs(items) do b:Hide() end
        row:SetSize(w, 26)
        if row.disabled then dd:SetEnabled(false, true) end
        dd:Refresh()
        return true
    end
    return row
end

-- Stepper for a number; fmt(v) gives the text. opts.edit: the value can be typed;
-- opts.toShown / opts.fromShown convert between stored and typed.
function UI.Stepper(parent, get, set, min, max, step, fmt, onChange, opts)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(opts and opts.edit and 132 or 120, 24)
    local value
    -- by: a finer step than the row's own (the mouse wheel with Shift).
    local function commit(v, by)
        by = by or step
        v = math.floor(v / by + 0.5) * by
        UI.Edit(row, function()
            set(math.min(max, math.max(min, v)))
            row:Refresh()
            if onChange then onChange() end
            if row.changed then row.changed() end
        end)
    end
    local function change(d) commit(get() + d) end
    local minus = UI.Button(row, "–", 24, function() change(-step) end)
    minus:SetPoint("LEFT")
    local plus = UI.Button(row, "+", 24, function() change(step) end)
    plus:SetPoint("RIGHT")
    minus.undoOf, plus.undoOf = row, row
    if opts and opts.edit then
        local toShown = opts.toShown or function(v) return v end
        local fromShown = opts.fromShown or function(v) return v end
        local box = UI.Input(row, 76)
        box:SetPoint("CENTER")
        box:SetJustifyH("CENTER")
        box:SetTextInsets(4, 4, 0, 0)
        box:SetFont(Theme.bodyBold, Theme.fs.sm, "")
        box:SetTextColor(C.lite[1], C.lite[2], C.lite[3])
        box:SetMaxLetters(8)
        box:HookScript("OnEditFocusGained", function(self)
            local n = toShown(get())
            self:SetText(n == math.floor(n) and ("%d"):format(n) or tostring(n))
            self:HighlightText()
        end)
        box:HookScript("OnEditFocusLost", function() row:Refresh() end)
        box:SetScript("OnEnterPressed", function(self)
            local n = tonumber((self:GetText() or ""):gsub(",", "."):match("%-?[%d%.]+") or "")
            if n then commit(fromShown(n)) end
            self:ClearFocus()
        end)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        row.input = box
        function row:Refresh() if not box:HasFocus() then box:SetText(fmt(get())) end end
    else
        value = Theme:Text(row, nil, C.lite, "labelBold")
        value:SetPoint("CENTER")
        function row:Refresh() value:SetText(fmt(get())) end
    end
    -- Disabled: the number in ash, no typing.
    function row:SetEnabled(on)
        on = on ~= false
        row.disabled = not on
        row:SetAlpha(on and 1 or DIM)
        minus:SetEnabled(on, true)
        plus:SetEnabled(on, true)
        local ink = on and C.lite or C.dimmer
        if row.input then
            if not on then row.input:ClearFocus() end
            row.input:EnableMouse(on)
            row.input:SetTextColor(ink[1], ink[2], ink[3])
        else
            Theme:SetRole(value, "labelBold", ink)
        end
    end
    row.Commit = commit
    row.get, row.set, row.onChange = get, set, onChange  -- ApplyAll.lua
    row.min, row.max, row.step, row.fmt, row.value = min, max, step, fmt, value  -- FlatRow.lua
    return row
end

-- Navigation: UI.Go(from, open) hides `from`, opens the next window and remembers the way back.
local from
function UI.Go(origin, open)
    if origin then origin:Hide() end
    from = origin
    open()
    from = nil
end

function UI.AddBack(frame, head)
    local b = CreateFrame("Button", nil, head or frame)
    local fs = Theme:Text(b, nil, C.dim, "label")
    fs:SetPoint("CENTER")
    fs:SetText(L("‹ Zurück"))
    b:SetSize(math.max(60, math.floor((fs:GetStringWidth() or 50) + 12)), 24)
    b:SetScript("OnEnter", function() Theme:SetRole(fs, "label", C.inkHi) end)
    b:SetScript("OnLeave", function() Theme:SetRole(fs, "label", C.dim) end)
    b:SetScript("OnClick", function()
        local prev = frame.prev
        frame:Hide()
        if type(prev) == "table" and prev.Show then
            prev:Show()
        elseif ns.Hub then
            ns.Hub:Show()
        end
    end)
    frame:HookScript("OnShow", function(self) self.prev = from end)
    frame.back = b
    return b
end

-- Dialog card with a head, movable by it. root = true: no way back.
function UI.Dialog(title, hint, width, height, root)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetSize(width, height)
    f:SetPoint("CENTER")
    f:Hide()
    f.plate = Theme:Plate(f, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(46)
    local word = Theme:Display(head, "wordmark", C.dim)
    word:SetPoint("TOPLEFT", 16, -8)
    word:SetText("BoroUI")
    f.head = head
    local t = Theme:Display(head, "section", C.text)
    t:SetPoint("TOPLEFT", word, "BOTTOMLEFT", 0, -1)
    t:SetText(Theme.Upper(L(title)))
    f.titleText = t  -- tests
    if hint then
        local h = Theme:Text(head, nil, C.dim, "hint")
        h:SetPoint("BOTTOMLEFT", t, "BOTTOMRIGHT", 8, 2)
        h:SetText(L(hint))
    end
    local close = UI.Glyph(head, "×", function() f:Hide() end)
    close:SetPoint("RIGHT", head, "RIGHT", -8, 0)
    f.head, f.close = head, close
    if root ~= true then
        UI.AddBack(f, head):SetPoint("RIGHT", close, "LEFT", -4, 0)
    end
    return f
end

-- Shows a dialog as a page of the settings window: card, head and dragging go.
function UI.Embed(f, host)
    f:SetParent(host)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", host, "TOPLEFT", 0, f.keepHead and 0 or 46)
    if f.plate then f.plate:SetShown(false) end
    if f.keepHead then
        for _, k in ipairs({ "word", "title", "close", "back" }) do
            if f[k] then f[k]:Hide() end
        end
    else
        if f.head then f.head:Hide() end
        if f.headLine then f.headLine:Hide() end
    end
    f:SetMovable(false)
    f:RegisterForDrag()
    -- Not clamped as a page (it kept the page from scrolling).
    f:SetClampedToScreen(false)
    -- The wheel scrolls the settings window.
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        local sf = host:GetParent()
        local handler = sf and sf:GetScript("OnMouseWheel")
        if handler then handler(sf, delta) end
    end)
    f.embedded = true
    f:Show()
    return f
end

-- Drop-down list. choices = { { value, "Label" }, ... }; font(value) may return a font path.
local popup
local function popupFrame()
    if popup then return popup end
    popup = CreateFrame("Frame", "BorometerDropdownList", UIParent)
    -- Above every dialog and designer.
    popup:SetFrameStrata("TOOLTIP")
    popup:SetToplevel(true)
    popup:SetClampedToScreen(true)
    popup:EnableMouse(true)
    popup:EnableMouseWheel(true)
    Theme:Plate(popup, { radius = R.popover, grad = Theme.grad.surfTip, ring = C.hairStrong })
    popup.rows = {}
    popup:Hide()
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BorometerDropdownList") end
    return popup
end

-- Colour swatch that opens Blizzard's colour picker. get() returns { r, g, b } or nil;
-- active() rings it gold.
function UI.ColorSwatch(parent, get, set, onChange, active)
    local b = UI.Button(parent, "Eigene Farbe", 130, nil)
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", 30, 0)
    local sw = b:CreateTexture(nil, "OVERLAY")
    sw:SetSize(14, 14)
    sw:SetPoint("LEFT", 9, 0)
    local function current() return get() or { 1, 1, 1 } end
    function b:Refresh()
        local c = current()
        sw:SetColorTexture(c[1], c[2], c[3], 1)
        if b.plate and b.plate.SetRing then
            b.plate:SetRing((active and active()) and C.gold or C.ctlEdge)
        end
    end
    local session  -- one per opening of the picker: dragging in it is one step to undo
    local function take(r, g, bl)
        UI.Edit(b, function()
            set({ r, g, bl })
            b:Refresh()
            if onChange then onChange() end
        end, session)
    end
    b.source = { get = get, set = set, onChange = onChange }  -- FlatRow.lua
    -- The hover paints the ring: the gold ring of the active swatch comes back.
    b:HookScript("OnLeave", function() b:Refresh() end)
    b:SetScript("OnClick", function()
        local P = ColorPickerFrame
        if not (P and P.SetupColorPickerAndShow) then return end
        local c = current()
        session = {}
        P:SetupColorPickerAndShow({
            r = c[1], g = c[2], b = c[3], hasOpacity = false,
            swatchFunc = function() take(P:GetColorRGB()) end,
            cancelFunc = function()
                local r, g, bl = P:GetPreviousValues()
                if r then take(r, g, bl) end
            end,
        })
        -- Above BoroUI's dialogs.
        P:SetFrameStrata("FULLSCREEN_DIALOG")
        P:SetToplevel(true)
        P:Raise()
    end)
    b:Refresh()
    return b
end

-- A drawn chevron; keeps the calls SetText("▾"/"▸") and SetTextColor.
function UI.Chevron(parent, size)
    size = size or 9
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    local a, b = f:CreateTexture(nil, "OVERLAY"), f:CreateTexture(nil, "OVERLAY")
    for _, t in ipairs({ a, b }) do
        t:SetTexture(Theme.bar)
        t:SetSize(size * 0.62, 1.5)
    end
    local q = math.rad(45)
    function f:SetOpen(open)
        a:ClearAllPoints()
        b:ClearAllPoints()
        local d = size * 0.2
        if open then  -- v
            a:SetPoint("CENTER", -d, 0) a:SetRotation(-q)
            b:SetPoint("CENTER", d, 0) b:SetRotation(q)
        else          -- >
            a:SetPoint("CENTER", 0, d) a:SetRotation(-q)
            b:SetPoint("CENTER", 0, -d) b:SetRotation(q)
        end
    end
    function f:SetText(glyph) f:SetOpen(glyph == "▾") end
    function f:SetTextColor(r, g, bl)
        a:SetVertexColor(r, g, bl, 1)
        b:SetVertexColor(r, g, bl, 1)
    end
    f:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
    f:SetOpen(false)
    return f
end

-- Arrow keys on a dialog: nudge(dx, dy) returns true when it used the key. In combat the
-- propagation cannot change: keys then pass.
local ARROW_KEYS = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
function UI.ArrowKeys(frame, nudge)
    frame:EnableKeyboard(true)
    if not InCombatLockdown() then frame:SetPropagateKeyboardInput(true) end
    frame:SetScript("OnKeyDown", function(self, key)
        if InCombatLockdown() then return end
        local a = ARROW_KEYS[key]
        local used = false
        if a then
            local n = IsShiftKeyDown() and 10 or 1
            used = nudge(a[1] * n, a[2] * n) and true or false
        end
        self:SetPropagateKeyboardInput(not used)
    end)
end

function UI.Dropdown(parent, width, choices, get, set, onChange, font)
    local b = UI.Button(parent, "", width, nil)
    local fs = b.label
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", 10, 0)
    fs:SetPoint("RIGHT", -22, 0)
    fs:SetJustifyH("LEFT")
    local arrow = UI.Chevron(b, 9)
    arrow:SetPoint("RIGHT", -9, 0)
    arrow:SetOpen(true)
    local function list() return type(choices) == "function" and choices() or choices end
    if type(choices) == "table" then b.choices = choices end  -- the settings search reads the values
    function b:Refresh()
        local v = get()
        local label = v == nil and L("Eigene Werte") or tostring(v)  -- nil: no entry fits the stored values
        for _, c in ipairs(list()) do if c[1] == v then label = L(c[2]) end end
        fs:SetText(label)
    end
    b.source = { get = get, set = set, onChange = onChange, choices = choices, font = font, width = width }  -- FlatRow.lua, SearchList.lua
    local ROWS, ROW_H = 12, 22
    b:SetScript("OnClick", function(self)
        local p = popupFrame()
        if p:IsShown() and p.owner == self then p:Hide() return end
        p.owner = self
        local items, offset = list(), 0
        local function draw()
            for i = 1, ROWS do
                local row = p.rows[i]
                if not row then
                    row = CreateFrame("Button", nil, p)
                    row:SetHeight(ROW_H)
                    row.fs = Theme:Text(row, nil, C.text, "label")
                    row.fs:SetPoint("LEFT", 10, 0)
                    row.wash = Theme:Plate(row, { radius = R.control, fill = C.pickWash, ring = false })
                    row.wash:SetShown(false)
                    row:SetScript("OnEnter", function(r) r.wash:SetShown(true) end)
                    row:SetScript("OnLeave", function(r) r.wash:SetShown(false) end)
                    p.rows[i] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * ROW_H)
                row:SetPoint("RIGHT", -4, 0)
                local item = items[i + offset]
                row:SetShown(item ~= nil)
                if item then
                    local active = item[1] == get()
                    Theme:SetRole(row.fs, active and "labelBold" or "label", active and C.lite or C.text)
                    local path = font and font(item[1])
                    if path then row.fs:SetFont(path, Theme.fs.sm, Theme:Flags("")) end
                    row.fs:SetText(L(item[2]))
                    row:SetScript("OnClick", function()
                        UI.Edit(b, function()
                            set(item[1])
                            p:Hide()
                            b:Refresh()
                            if onChange then onChange() end
                            if b.changed then b.changed() end
                        end)
                    end)
                end
            end
        end
        p:SetScript("OnMouseWheel", function(_, delta)
            offset = math.max(0, math.min(#items - ROWS, offset - delta))
            draw()
        end)
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
        p:SetSize(math.max(width, 160), 8 + math.min(ROWS, #items) * ROW_H)
        draw()
        p:Show()
    end)
    b:HookScript("OnHide", function(self) if popup and popup.owner == self then popup:Hide() end end)
    -- A disabled dropdown closes its list.
    local setEnabled = b.SetEnabled
    function b:SetEnabled(on, keepAlpha)
        if on == false and popup and popup.owner == self then popup:Hide() end
        setEnabled(self, on, keepAlpha)
    end
    return b
end

-- Section head: capitals in the display font, a short glowing stroke under it, an optional hint.
function UI.FieldHead(parent, text, hint)
    local fs = Theme:Text(parent, nil, C.text, "section")
    fs:SetText(Theme.Upper(L(text)))
    fs.foldKey = text  -- UI.Foldify finds section heads by this
    fs.searchText, fs.searchHint = L(text), hint and L(hint) or nil  -- the settings search
    local rule = parent:CreateTexture(nil, "ARTWORK")
    rule:SetTexture(Theme.bar)
    rule:SetSize(28, 2)
    rule:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -2)
    rule:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 1)
    fs.rule = rule
    -- The stroke shows and hides with its head.
    local show, hide = fs.Show, fs.Hide
    function fs:Show() show(self) rule:Show() end
    function fs:Hide() hide(self) rule:Hide() end
    function fs:SetShown(v) if v then self:Show() else self:Hide() end end
    if hint then
        local h = Theme:Text(parent, nil, C.dim, "hint")
        h:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -7)
        h:SetText(L(hint))
        fs.hint = h
    end
    return fs
end

-- Edit Mode button: a secure button running Blizzard's /editmode, so nothing of Edit Mode
-- is called from addon code (taint). Set up once, out of combat.
function UI.EditModeButton(parent, width, onClick)
    local secure = UI.SecureTemplate()
    local b = CreateFrame("Button", nil, parent, secure)
    b:SetSize(width, 24)
    if secure then
        b:SetAttribute("type", "macro")
        b:SetAttribute("macrotext", (_G.SLASH_EDITMODE1 or "/editmode"))
        b:RegisterForClicks("AnyUp", "AnyDown")
        UI.SecureGuard(b)
    end
    -- Painted like UI.Button; hooks, not scripts: the template keeps its click.
    b.plate = Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true,
        lit = true })
    b.wash = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = false, base = 1 })
    b.wash:SetShown(false)
    local fs = Theme:Text(face(b), nil, C.text, "label")
    fs:SetPoint("CENTER")
    fs:SetText(L("Edit Mode"))
    b.label = fs
    b:HookScript("OnEnter", function(self)
        self.hover = true
        paintButton(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("Blizzards Edit Mode"))
        Theme:TipLine(GameTooltip, L("Blizzards Rahmen verschieben und einstellen"), true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function(self)
        self.hover = false
        paintButton(self)
        GameTooltip:Hide()
    end)
    if onClick then b:HookScript("OnClick", function() onClick() end) end
    return b
end

-- One-line input.
function UI.Input(parent, width, placeholder)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetSize(width, 24)
    box:SetAutoFocus(false)
    box:SetMaxLetters(40)
    box:SetTextInsets(8, 8, 0, 0)
    box:SetFont(Theme.body, Theme.fs.sm, "")
    box:SetTextColor(C.text[1], C.text[2], C.text[3])
    local plate = Theme:Plate(box, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, keepRing = true })
    local hint = Theme:Text(box, nil, C.dimmer, "hint")
    hint:SetPoint("LEFT", 8, 0)
    hint:SetText(L(placeholder or ""))
    local function hintShown() hint:SetShown(box:GetText() == "" and not box:HasFocus()) end
    box:SetScript("OnEditFocusGained", function() plate:SetRing(C.gold) hintShown() end)
    box:SetScript("OnEditFocusLost", function() plate:SetRing(C.hairStrong) hintShown() end)
    box:SetScript("OnTextChanged", hintShown)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    function box:SetEnabled(on)
        on = on ~= false
        if not on then box:ClearFocus() end
        box:SetAlpha(on and 1 or DIM)
        box:EnableMouse(on)
    end
    return box
end

-- Text area for export strings; a click selects all.
function UI.TextArea(parent, width, height)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(width, height)
    Theme:Plate(holder, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, keepRing = true })
    local scroll = CreateFrame("ScrollFrame", nil, holder)
    scroll:SetPoint("TOPLEFT", 8, -6)
    scroll:SetPoint("BOTTOMRIGHT", -8, 6)
    scroll:EnableMouseWheel(true)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetWidth(width - 16)
    box:SetFont(Theme.body, Theme.fs.xs, "")
    box:SetTextColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3])
    box:SetMaxLetters(0)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    scroll:SetScrollChild(box)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, box:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - delta * 20)))
    end)
    holder:SetScript("OnMouseDown", function() box:SetFocus() end)
    holder:EnableMouse(true)
    holder.box = box
    -- New text starts at the top.
    function holder:SetText(text)
        box:SetText(text or "")
        box:SetCursorPosition(0)
        scroll:SetVerticalScroll(0)
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
    end
    return holder
end

-- Section card: a soft dark plate without an edge; the head and its chevron lie on card.inner.
-- card:Layout(x, y, w, h) places it; closed it is just its head.
function UI.SectionCard(parent, headH)
    local card = CreateFrame("Frame", nil, parent)
    card:SetSize(10, headH)
    card.plate = Theme:Plate(parent, { anchor = card, radius = R.popover, fill = C.pitch, alpha = 0.42, ring = false })
    local band = CreateFrame("Frame", nil, parent)
    band:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
    band:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, 0)
    band:SetHeight(headH)
    local inner = CreateFrame("Frame", nil, band)
    inner:SetAllPoints(card)
    card.band, card.inner = band, inner
    -- Plate and band are shown and hidden with the card.
    function card:SetVisible(v)
        v = v and true or false
        self:SetShown(v)
        band:SetShown(v)
        self.plate:SetShown(v)
    end
    function card:Layout(x, y, w, h)
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        self:SetSize(w, h)
    end
    return card
end

-- Fold-out sections for a page placed by hand: the section heads split the page, each
-- section becomes a card that folds.
function UI.Foldify(page)
    if page.folds then return end
    local function topLeft(obj)
        if type(obj.GetNumPoints) ~= "function" or obj:GetNumPoints() < 1 then return nil end
        local point, rel, relPoint, x, y = obj:GetPoint(1)
        if point ~= "TOPLEFT" or (rel ~= nil and rel ~= page) or (relPoint and relPoint ~= "TOPLEFT") then return nil end
        if type(x) ~= "number" or type(y) ~= "number" then return nil end
        return x, y
    end
    local parts = {}
    for _, obj in ipairs({ page:GetChildren() }) do parts[#parts + 1] = obj end
    for _, obj in ipairs({ page:GetRegions() }) do parts[#parts + 1] = obj end
    local heads, placed, others = {}, {}, {}
    for _, obj in ipairs(parts) do
        local x, y = topLeft(obj)
        if obj.foldKey and y then
            heads[#heads + 1] = { head = obj, key = obj.foldKey, x = x, y = y }
        elseif y then
            placed[#placed + 1] = { obj = obj, x = x, y = y }
        else
            others[#others + 1] = obj
        end
    end
    if #heads == 0 then return end
    table.sort(heads, function(a, b) return a.y > b.y end)
    for i, h in ipairs(heads) do
        h.index = i
        h.y1 = heads[i + 1] and heads[i + 1].y or nil
    end
    local function sectionOf(y)
        local found
        for _, h in ipairs(heads) do if y <= h.y then found = h end end
        return found
    end
    local items = {}
    local byObj = {}
    for _, p in ipairs(placed) do
        p.sec = sectionOf(p.y)
        items[#items + 1] = p
        byObj[p.obj] = p
    end
    -- Parts hanging on other parts are hidden with them; a head's hint stays in the band.
    for _, h in ipairs(heads) do if h.head.hint then byObj[h.head.hint] = { band = true } end end
    for _ = 1, 3 do
        for _, obj in ipairs(others) do
            if not byObj[obj] and type(obj.GetPoint) == "function" and obj:GetNumPoints() > 0 then
                local _, rel = obj:GetPoint(1)
                local owner = rel and byObj[rel]
                if not owner then
                    for _, h in ipairs(heads) do if rel == h.head then owner = { sec = h } end end
                end
                if owner and owner.sec then
                    local d = { obj = obj, sec = owner.sec, follow = true }
                    items[#items + 1] = d
                    byObj[obj] = d
                end
            end
        end
    end
    local lowest = 0
    for _, it in ipairs(items) do if it.y and it.y < lowest then lowest = it.y end end
    for _, h in ipairs(heads) do
        if not h.y1 then h.y1 = lowest - 30 end
        h.headH = h.head.hint and 46 or 30
        local card = UI.SectionCard(page, h.headH)
        h.card = card
        -- Head and hint into the band.
        if type(h.head.SetParent) == "function" then h.head:SetParent(card.inner) end
        if h.head.hint and type(h.head.hint.SetParent) == "function" then h.head.hint:SetParent(card.inner) end
        local arrow = UI.Chevron(card.inner, 9)
        arrow:SetPoint("TOPLEFT", card, "TOPLEFT", h.x, -11)
        h.arrow = arrow
        local btn = CreateFrame("Button", nil, page)
        btn:SetPoint("TOPLEFT", card.band, "TOPLEFT")
        btn:SetPoint("BOTTOMRIGHT", card.band, "BOTTOMRIGHT")
        btn:SetScript("OnEnter", function() arrow:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3]) end)
        btn:SetScript("OnLeave", function() arrow:SetTextColor(C.dim[1], C.dim[2], C.dim[3]) end)
        h.btn = btn
    end
    local function isOpen(h)
        local o = ns.Config:Get("settingsopen").open
        if o[h.key] == nil then return h.index == 1 end
        return o[h.key]
    end
    -- Card geometry.
    local GAP = 12
    -- A row wider than its room becomes a dropdown.
    do
        local width = (ns.Settings and ns.Settings.PAGE_W) or page:GetWidth() or 400
        for _, it in ipairs(items) do
            if it.obj.isChoice and it.obj.FitTo and it.x then it.obj:FitTo(width - it.x - 16) end
        end
    end
    local function relayout()
        local width = (ns.Settings and ns.Settings.PAGE_W) or page:GetWidth() or 400
        local top = heads[1].y + 9
        local dyOf = {}
        for _, h in ipairs(heads) do
            h.open = isOpen(h)
            -- Parts move by dy.
            local dy = top - h.headH - 12 - (h.y - 24)
            dyOf[h] = dy
            local openH = h.y - h.y1 + h.headH - 10
            h.card:Layout(0, top, width, h.open and openH or h.headH, h.open)
            h.head:ClearAllPoints()
            h.head:SetPoint("TOPLEFT", h.card, "TOPLEFT", h.x + 14, -6)
            h.arrow:SetOpen(h.open)
            top = top - (h.open and openH or h.headH) - GAP
        end
        for _, it in ipairs(items) do
            local obj, sec = it.obj, it.sec
            if sec and not sec.open then
                if not it.folded then it.wasShown = obj:IsShown() end
                it.folded = true
                obj:Hide()
            else
                if it.folded then
                    it.folded = false
                    if it.wasShown then obj:Show() end
                end
                if not it.follow then
                    obj:ClearAllPoints()
                    obj:SetPoint("TOPLEFT", page, "TOPLEFT", it.x, it.y + (sec and dyOf[sec] or 0))
                end
            end
        end
        page:SetHeight(math.max(60, -(top + GAP) + 10))
        if ns.Settings and ns.Settings.Relayout then ns.Settings:Relayout(page) end
    end
    for _, h in ipairs(heads) do
        h.btn:SetScript("OnClick", function()
            ns.Config:Get("settingsopen").open[h.key] = not isOpen(h)
            relayout()
        end)
    end
    page.folds = heads
    -- Search: opens the section that holds obj.
    function page.RevealObj(obj)
        local o = obj
        for _ = 1, 8 do
            if not o then break end
            for _, h in ipairs(heads) do
                if h.head == o and not h.open then
                    ns.Config:Get("settingsopen").open[h.key] = true
                    relayout()
                    return
                end
            end
            local it = byObj[o]
            if it and it.sec then
                if not it.sec.open then
                    ns.Config:Get("settingsopen").open[it.sec.key] = true
                    relayout()
                end
                return
            end
            o = type(o.GetParent) == "function" and o:GetParent() or nil
        end
    end
    relayout()
end
