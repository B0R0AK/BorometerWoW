local _, ns = ...
local L = ns.L

-- Controls for Borometer's own option windows, after DESIGN.md (Components): forged buttons with
-- one hot button per bar, toggles (Umschalter) on a well, gold checks, a stepper for numbers,
-- dialogs as cards with a head line. No Blizzard templates, nothing to strip.
local UI = {}
ns.UI = UI
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius

-- Secure buttons inside BoroUI's windows (the Edit Mode button and tiles that run a slash command):
-- a frame with a protected child is itself protected in combat, and BoroUI could no longer hide or
-- show its own settings window ("AddOn 'BoroUI' tried to call the protected function
-- 'BorometerSettings:Hide()'", reported 02.12.2026). So they leave the window for the length of
-- the fight: at PLAYER_REGEN_DISABLED (the lockdown starts after it) each one moves to a hidden
-- holder, afterwards it returns to its parent and its anchors. A window first built in combat
-- gets a plain button instead (the command then does not run; the click still closes the window).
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

-- Button: lift-2 plate, cool ring, gold light edge; lift-3 under the pointer. SetHot(true) turns it
-- into the hot button (gold ramp, dark ink).
-- keepRing (redesign of the unit frame page, 02.12.2026): since the cards are lift-2 as well, a
-- quiet button without its ring showed only its light edge ("Vorschau zeigen", "Verschieben" had
-- no visible face). DESIGN.md gives the button its 1-px ring in cool grey (ctl-edge) anyway.
function UI.Button(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 24)
    local plate = Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true,
        lit = true })
    local fs = Theme:Text(b, nil, C.text, "label")
    fs:SetPoint("CENTER", 0, 0)
    fs:SetText(L(text))
    b.label = fs
    b.plate = plate
    b.hot = false
    -- Hover as in Skin.Hover: lift-3, stronger ring, gold hover tint, lite ink.
    local wash = Theme:Plate(b, { radius = R.control, fill = C.pickWash, ring = false, base = 1 })
    wash:SetShown(false)
    function b:SetHot(hot)
        self.hot = hot
        plate:SetFill(hot and Theme.grad.hot or Theme.grad.lift2)
        plate:SetRing(C.ctlEdge, hot and 0 or nil)
        Theme:SetRole(fs, hot and "labelBold" or "label", hot and C.inkOnGold or C.text)
    end
    b:SetScript("OnEnter", function(self)
        if self.hot then return end
        plate:SetFill(Theme.grad.lift3)
        plate:SetRing(C.ctlEdgeHi)
        wash:SetShown(true)
        Theme:SetRole(fs, "label", C.lite)
    end)
    b:SetScript("OnLeave", function(self)
        wash:SetShown(false)
        if self.hot then return end
        plate:SetFill(Theme.grad.lift2)
        plate:SetRing(C.ctlEdge)
        Theme:SetRole(fs, "label", C.text)
    end)
    b:SetScript("OnClick", onClick)
    return b
end

-- Ask for a reload (wish 01.12.2026: after picking a profile "ein Fenster, das man bestätigen
-- oder abbrechen kann"). The change is saved already; "Jetzt neu laden" reloads at once (a click,
-- so it is a hardware event), "Später" leaves it for the next reload or login.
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

-- Quiet glyph button (close): smoke, bright under the pointer.
function UI.Glyph(parent, text, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(24, 24)
    local fs = Theme:Text(b, Theme.fs.lg, C.dim, "label")
    fs:SetPoint("CENTER")
    fs:SetText(text)
    b:SetScript("OnEnter", function() Theme:SetRole(fs, "label", C.inkHi, Theme.fs.lg) end)
    b:SetScript("OnLeave", function() Theme:SetRole(fs, "label", C.dim, Theme.fs.lg) end)
    b:SetScript("OnClick", onClick)
    return b
end

-- Check (DESIGN.md, Weeklies: gold square with dark ink; open is a well with a hairline).
-- get() returns the state, set(v) stores it; t:Refresh(note) redraws, `note` is a dim hint beside it.
function UI.Check(parent, width, label, get, set, onChange)
    local t = CreateFrame("Button", nil, parent)
    t:SetSize(width, 22)
    local box = CreateFrame("Frame", nil, t)
    box:SetSize(14, 14)
    box:SetPoint("LEFT", 0, 0)
    -- keepRing: an unchecked box keeps its edge (without it the empty well vanished on the dark
    -- cards, tested 01.12.2026).
    local off = Theme:Plate(box, { radius = R.control, fill = C.wellDeep, ring = C.ctlEdge, keepRing = true })
    local on = Theme:Plate(box, { radius = R.control, grad = Theme.grad.hot, ring = false, base = 1 })
    -- Quiet check (design review 01.12.2026: a page of filled gold squares glowed as a pattern):
    -- the box stays a well; checked it gets a fine gold edge and a check in lite ink.
    -- The check mark is drawn (two strokes), not a font glyph (design revision 01.12.2026).
    local check = CreateFrame("Frame", nil, box)
    check:SetAllPoints(box)
    -- Blizzard's check mark picture where the client has it: the two rotated strokes still left a
    -- stray bar beside some boxes, depending on where the box fell on the pixel grid (tested
    -- 01.12.2026). Tinted to lite ink; the strokes stay as the fallback.
    local atlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("common-icon-checkmark")
    if atlas then
        local tx = check:CreateTexture(nil, "OVERLAY")
        tx:SetAtlas("common-icon-checkmark")
        tx:SetSize(12, 12)
        tx:SetPoint("CENTER", 0, 0)
        tx:SetDesaturated(true)
        tx:SetVertexColor(C.lite[1], C.lite[2], C.lite[3], 1)
    end
    for _, st in ipairs(atlas and {} or { { 4.2, -2.4, -0.6, -48 }, { 8, 1.4, 0.6, 52 } }) do
        local tx = check:CreateTexture(nil, "OVERLAY")
        tx:SetTexture(Theme.bar)
        tx:SetSize(st[1], 1.8)
        tx:SetPoint("CENTER", st[2], st[3])
        tx:SetRotation(math.rad(st[4]))
        -- Rotated strokes are not snapped to the pixel grid (snapped, a stroke sometimes stood as
        -- a stray bar beside the box, tested 01.12.2026).
        if tx.SetSnapToPixelGrid then tx:SetSnapToPixelGrid(false) end
        if tx.SetTexelSnappingBias then tx:SetTexelSnappingBias(0) end
        tx:SetVertexColor(C.lite[1], C.lite[2], C.lite[3], 1)
    end
    local fs = Theme:Text(t, nil, C.text, "label")
    fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
    fs:SetText(L(label))
    t.searchText = L(label)  -- the settings search finds it
    local note = Theme:Text(t, nil, C.dimmer, "hint")
    note:SetPoint("LEFT", fs, "RIGHT", 6, 0)
    function t:Refresh(noteText)
        local state = get() and true or false
        on:SetShown(false)
        check:SetShown(state)
        off:SetRing(state and C.gold or C.ctlEdge, state and 0.75 or nil)
        t.checked = state
        Theme:SetRole(fs, "label", state and C.text or C.dim)
        note:SetText(L(noteText or ""))
    end
    t:SetScript("OnClick", function()
        set(not get())
        if onChange then onChange() end
    end)
    t:SetScript("OnEnter", function() off:SetRing(C.ctlEdgeHi) end)
    t:SetScript("OnLeave", function() off:SetRing(t.checked and C.gold or C.ctlEdge, t.checked and 0.75 or nil) end)
    return t
end

-- Toggle row (DESIGN.md, Umschalter): choices on a well; the active one is the surf-on plate with
-- lite ink. choices = { { value, "Label" }, ... }.
-- The well keeps its hairline (keepRing): on a lift-2 card the quiet well read as a smudge.
-- row:FitTo(maxW): a row wider than its room (seven designs ran past the card, 02.12.2026) is drawn
-- as a dropdown with the same choices instead; the row stays the object the page holds.
function UI.Choice(parent, choices, get, set, onChange)
    local row = CreateFrame("Frame", nil, parent)
    row.well = Theme:Plate(row, { radius = R.nest, fill = C.well, ring = C.hair, keepRing = true })
    row.isChoice = true
    local x, items = 2, {}
    for _, c in ipairs(choices) do
        local b = CreateFrame("Button", nil, row)
        local fs = Theme:Text(b, nil, C.dim, "label")
        fs:SetPoint("CENTER")
        fs:SetText(L(c[2]))
        local w = math.max(56, math.floor((fs:GetStringWidth() or 40) + 26))
        b:SetSize(w, 22)
        b:SetPoint("LEFT", x, 0)
        b.plate = Theme:Plate(b, { radius = R.nest, grad = Theme.grad.surfOn, ring = C.ctlEdge })
        b.fs, b.value = fs, c[1]
        b:SetScript("OnClick", function()
            set(c[1])
            row:Refresh()
            if onChange then onChange() end
        end)
        items[#items + 1] = b
        x = x + w + 2
    end
    row:SetSize(x + 2, 26)
    row.natural = x + 2
    function row:Refresh()
        if row.dropdown then row.dropdown:Refresh() return end
        local v = get()
        for _, b in ipairs(items) do
            local active = b.value == v
            b.plate:SetShown(active)
            Theme:SetRole(b.fs, active and "labelBold" or "label", active and C.lite or C.dim)
        end
    end
    function row:FitTo(maxW)
        if row.dropdown or not maxW or row.natural <= maxW then return false end
        local w = math.max(120, math.min(240, maxW))
        local dd = UI.Dropdown(row, w, choices, get, set, function()
            if onChange then onChange() end
        end)
        dd:SetPoint("LEFT", 0, 0)
        row.dropdown = dd
        row.well:SetShown(false)
        for _, b in ipairs(items) do b:Hide() end
        row:SetSize(w, 26)
        dd:Refresh()
        return true
    end
    return row
end

-- Stepper for a number: "–  62 %  +". fmt(v) gives the text.
-- opts.edit (wish 01.12.2026, "die px Zahl direkt eingeben"): the value is an input field; a
-- click shows the plain number, Enter takes it (clamped to min..max, rounded to step), Escape
-- or leaving it restores the shown value. opts.toShown / opts.fromShown convert between the
-- stored value and the typed number (e.g. 1.2 <-> 120 for percent).
function UI.Stepper(parent, get, set, min, max, step, fmt, onChange, opts)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(opts and opts.edit and 132 or 120, 24)
    local value
    local function commit(v)
        v = math.floor(v / step + 0.5) * step
        set(math.min(max, math.max(min, v)))
        row:Refresh()
        if onChange then onChange() end
    end
    local function change(d) commit(get() + d) end
    local minus = UI.Button(row, "–", 24, function() change(-step) end)
    minus:SetPoint("LEFT")
    local plus = UI.Button(row, "+", 24, function() change(step) end)
    plus:SetPoint("RIGHT")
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
    row.Commit = commit  -- tests
    return row
end

-- Navigation between Borometer's windows: every window but the menu has "‹ Zurück" in its head.
-- UI.Go(from, open) hides `from`, opens the next window and remembers `from` as its way back;
-- a window opened any other way (slash command, Edit Mode bar) goes back to the menu.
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

-- Dialog card with a head (wordmark, Anton title, hint, close glyph). Movable by its head.
-- root = true: the menu itself, without a way back.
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
    f.headLine = Theme:Hairline(f, head, "bottom", C.hair)
    local word = Theme:Display(head, "wordmark", C.dim)
    word:SetPoint("TOPLEFT", 16, -8)
    word:SetText("BOROUI")
    f.head = head
    local t = Theme:Display(head, "section", C.text)
    t:SetPoint("TOPLEFT", word, "BOTTOMLEFT", 0, -1)
    t:SetText(L(title))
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

-- A dialog shown as a page of the settings window (Settings.lua): its card, head and dragging go,
-- the settings window gives title and frame. The head is 46 high; the page is shifted up by it.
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
    -- A dialog is clamped to the screen; as a page that kept it from scrolling and shifted it when
    -- the window moved (tested 30.11.2026).
    f:SetClampedToScreen(false)
    -- The wheel over the page scrolls the settings window.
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

-- Drop-down list: a button with the current choice; a click opens the list under it (mouse wheel
-- scrolls long lists). choices = { { value, "Label" }, ... }; font(value) may return a font path
-- for each row's own preview.
local popup
local function popupFrame()
    if popup then return popup end
    popup = CreateFrame("Frame", "BorometerDropdownList", UIParent)
    -- Above every dialog, also the designers (FULLSCREEN_DIALOG, toplevel; tested 01.12.2026: the
    -- list of the row designer opened behind it and could not be picked).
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

-- Free colour (wish 01.12.2026: "Farbe frei wählen"): a swatch button that opens Blizzard's
-- colour picker. get() returns { r, g, b } or nil; set(rgb) stores it; live while dragging,
-- Cancel restores the colour before. The swatch rings gold while the free colour is in use
-- (active() says so).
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
    local function take(r, g, bl)
        set({ r, g, bl })
        b:Refresh()
        if onChange then onChange() end
    end
    b:SetScript("OnClick", function()
        local P = ColorPickerFrame
        if not (P and P.SetupColorPickerAndShow) then return end
        local c = current()
        P:SetupColorPickerAndShow({
            r = c[1], g = c[2], b = c[3], hasOpacity = false,
            swatchFunc = function() take(P:GetColorRGB()) end,
            cancelFunc = function()
                local r, g, bl = P:GetPreviousValues()
                if r then take(r, g, bl) end
            end,
        })
        -- Above Borometer's dialogs (the designer sits on FULLSCREEN_DIALOG).
        P:SetFrameStrata("FULLSCREEN_DIALOG")
        P:SetToplevel(true)
        P:Raise()
    end)
    b:Refresh()
    return b
end

-- A drawn chevron for fold-outs and dropdowns (design revision 01.12.2026: no Unicode glyphs as
-- icons). Two 1.5 px strokes, rotated; open points down, closed points right. Keeps the calls
-- of the old glyph text: SetText("▾"/"▸") and SetTextColor for the hover.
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

-- Arrow keys on a dialog (wish 01.12.2026: move the picked element of a designer by 1 px, with
-- Shift by 10). `nudge(dx, dy)` returns true when it used the key; every other key (and arrows
-- without a pick) goes on to the game. In combat the propagation cannot change: keys then pass.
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
    function b:Refresh()
        local v, label = get(), tostring(get())
        for _, c in ipairs(list()) do if c[1] == v then label = L(c[2]) end end
        fs:SetText(label)
    end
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
                        set(item[1])
                        p:Hide()
                        b:Refresh()
                        if onChange then onChange() end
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
    return b
end

-- Field head inside a dialog (Anton 15) with an optional hint under it.
function UI.FieldHead(parent, text, hint)
    -- Section heads in Source Sans semibold (design revision 01.12.2026): Anton on every section of
    -- a dense settings page shouted; it stays for page titles, the word mark and numbers.
    local fs = Theme:Text(parent, Theme.fs.md, C.text, "labelBold")
    fs:SetText(L(text))
    fs.foldKey = text  -- UI.Foldify finds section heads by this
    fs.searchText, fs.searchHint = L(text), hint and L(hint) or nil  -- the settings search
    if hint then
        local h = Theme:Text(parent, nil, C.dim, "hint")
        h:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -2)
        h:SetText(L(hint))
        fs.hint = h
    end
    return fs
end

-- Edit Mode button (wish 30.11.2026). A secure action button running Blizzard's own /editmode
-- command: Blizzard's code opens the Edit Mode, nothing of it is called from addon code (that
-- would taint the Edit Mode). Set up once, out of combat; in combat Blizzard refuses by itself.
-- onClick runs after the click (e.g. to close Borometer's window).
function UI.EditModeButton(parent, width, onClick)
    local secure = UI.SecureTemplate()
    local b = CreateFrame("Button", nil, parent, secure)
    b:SetSize(width, 26)
    if secure then
        b:SetAttribute("type", "macro")
        b:SetAttribute("macrotext", (_G.SLASH_EDITMODE1 or "/editmode"))
        b:RegisterForClicks("AnyUp", "AnyDown")
        UI.SecureGuard(b)
    end
    local plate = Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true,
        lit = true })
    local fs = Theme:Text(b, nil, C.text, "label")
    fs:SetPoint("CENTER")
    fs:SetText(L("Edit Mode"))
    b:HookScript("OnEnter", function(self)
        plate:SetFill(Theme.grad.lift3)
        plate:SetRing(C.ctlEdgeHi)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("Blizzards Bearbeitungsmodus"))
        GameTooltip:AddLine(L("Rahmen von Blizzard und BoroUI verschieben und einstellen"), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function()
        plate:SetFill(Theme.grad.lift2)
        plate:SetRing(C.ctlEdge)
        GameTooltip:Hide()
    end)
    if onClick then b:HookScript("OnClick", function() onClick() end) end
    return b
end

-- One-line input (profile names): a well, gold edge while typing, Enter and Escape let go.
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
    return box
end

-- Text area for export strings: a scrolling multi-line edit box in a well. Clicking selects all,
-- so Ctrl+C copies the whole string.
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
    -- New text from the top (tested 01.12.2026: after a long export the area stayed scrolled
    -- down, a short text then lay above the view and the field looked empty).
    function holder:SetText(text)
        box:SetText(text or "")
        box:SetCursorPosition(0)
        scroll:SetVerticalScroll(0)
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
    end
    return holder
end


-- Section card of a settings page (redesign 01.12.2026, wish: "es sieht ziemlich wüst aus"): a
-- quiet lift-1 card with a hairline ring and its head in a band one step darker, like the cards of
-- the minimap, chat and quest tracker. The band is a clipping frame of the head's height holding a
-- plate of the card's size and radius, so its top corners follow the card and its foot is straight
-- (as the title band in Skins/Window.lua); the light edge sits on the band, a pixel line under it.
-- The card's own plate lies on `parent`, under the page's labels; band, head text and chevron go on
-- card.inner, one level up (the band only covers the head). card:Layout(x, y, w, h, open) places
-- it on the parent; closed, the card is just its head.
function UI.SectionCard(parent, headH)
    local card = CreateFrame("Frame", nil, parent)
    card:SetSize(10, headH)
    -- One step lighter than the surface they lie on (design revision 02.12.2026), a quiet hairline.
    card.plate = Theme:Plate(parent, { anchor = card, radius = R.popover, grad = Theme.grad.lift2,
        ring = C.hair, keepRing = true })
    local band = CreateFrame("Frame", nil, parent)
    band:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
    band:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, 0)
    band:SetHeight(headH)
    band:SetClipsChildren(true)
    local inner = CreateFrame("Frame", nil, band)
    inner:SetAllPoints(card)
    -- No light edge in the band: under the card's ring it read as a second, shorter top line
    -- (tested 01.12.2026).
    Theme:Plate(inner, { radius = R.popover, fill = C.pitch, alpha = 0.22, ring = false, inset = 1 })
    local line = inner:CreateTexture(nil, "ARTWORK")
    line:SetTexture(Theme.bar)
    local c = C.hair
    line:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    line:SetPoint("BOTTOMLEFT", band, "BOTTOMLEFT", 1, 0)
    line:SetPoint("BOTTOMRIGHT", band, "BOTTOMRIGHT", -1, 0)
    Theme:PixelLine(line, true)
    card.band, card.inner, card.line = band, inner, line
    -- The plate lies on the parent, the band beside the card: both go with it (areas of a page).
    function card:SetVisible(v)
        v = v and true or false
        self:SetShown(v)
        band:SetShown(v)
        self.plate:SetShown(v)
    end
    function card:Layout(x, y, w, h, open)
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        self:SetSize(w, h)
        line:SetShown(open and true or false)
    end
    return card
end

-- Fold-out sections for a finished page (wish 01.12.2026: Minimap, XP bar and damage meter pages
-- too). Those pages place every part by hand (TOPLEFT on the page at x, y); this reads that back:
-- the section heads (UI.FieldHead) split the page by their line, every part anchored to the page
-- belongs to the section above it, and a part anchored to another part goes along with that one.
-- Each section becomes a card (UI.SectionCard) as on the settings window's own pages: the head
-- moves into the card's band, the parts keep their place relative to each other. A click on a head
-- folds its card to the head and moves everything below up. Which sections are open is kept per
-- profile (shared with the settings pages); the first one of a page is open.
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
    -- Parts hanging on other parts: hidden with them (they follow their anchor's moves). A head's
    -- own hint stays with the head in the band.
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
        -- The head and its hint into the band (it lies over the page's own regions).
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
    -- Card geometry: the head sits 8 below the card's top, the first part 12 under the band, the
    -- card ends 12 under the section's last line (the old gap before the next head); 12 between
    -- cards. Cards are as wide as the settings page (Settings.PAGE_W), not the old dialog.
    local GAP = 12
    -- No choice row past the card's edge (02.12.2026): a row wider than its room becomes a dropdown.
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
            -- Parts move by dy: the first part (24 under the old head) lands 12 under the band.
            local dy = top - h.headH - 12 - (h.y - 24)
            dyOf[h] = dy
            local openH = h.y - h.y1 + h.headH - 10
            h.card:Layout(0, top, width, h.open and openH or h.headH, h.open)
            h.head:ClearAllPoints()
            h.head:SetPoint("TOPLEFT", h.card, "TOPLEFT", h.x + 14, -8)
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
    -- Settings search: open the section that holds obj (or one of its parents).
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
