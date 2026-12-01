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

-- Button: lift-2 plate, cool ring, gold light edge; lift-3 under the pointer. SetHot(true) turns it
-- into the hot button (gold ramp, dark ink).
function UI.Button(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 24)
    local plate = Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true })
    local fs = Theme:Text(b, nil, C.text, "label")
    fs:SetPoint("CENTER", 0, 0)
    fs:SetText(L(text))
    b.label = fs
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
    local off = Theme:Plate(box, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong })
    local on = Theme:Plate(box, { radius = R.control, grad = Theme.grad.hot, ring = false, base = 1 })
    local check = Theme:Text(box, Theme.fs.sm, C.inkOnGold, "labelBold")
    check:SetPoint("CENTER", 0, 0)
    check:SetText("✓")
    local fs = Theme:Text(t, nil, C.text, "label")
    fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
    fs:SetText(L(label))
    local note = Theme:Text(t, nil, C.dimmer, "hint")
    note:SetPoint("LEFT", fs, "RIGHT", 6, 0)
    function t:Refresh(noteText)
        local state = get() and true or false
        on:SetShown(state)
        check:SetShown(state)
        Theme:SetRole(fs, "label", state and C.text or C.dim)
        note:SetText(L(noteText or ""))
    end
    t:SetScript("OnClick", function()
        set(not get())
        if onChange then onChange() end
    end)
    t:SetScript("OnEnter", function() off:SetRing(C.ctlEdgeHi) end)
    t:SetScript("OnLeave", function() off:SetRing(C.hairStrong) end)
    return t
end

-- Toggle row (DESIGN.md, Umschalter): choices on a well; the active one is the surf-on plate with
-- lite ink. choices = { { value, "Label" }, ... }.
function UI.Choice(parent, choices, get, set, onChange)
    local row = CreateFrame("Frame", nil, parent)
    Theme:Plate(row, { radius = R.nest, fill = C.well, ring = C.hair })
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
    function row:Refresh()
        local v = get()
        for _, b in ipairs(items) do
            local active = b.value == v
            b.plate:SetShown(active)
            Theme:SetRole(b.fs, active and "labelBold" or "label", active and C.lite or C.dim)
        end
    end
    return row
end

-- Stepper for a number: "–  62 %  +". fmt(v) gives the text.
function UI.Stepper(parent, get, set, min, max, step, fmt, onChange)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(120, 24)
    local value = Theme:Text(row, nil, C.lite, "labelBold")
    value:SetPoint("CENTER")
    local function change(d)
        local v = math.floor((get() + d) / step + 0.5) * step
        set(math.min(max, math.max(min, v)))
        row:Refresh()
        if onChange then onChange() end
    end
    local minus = UI.Button(row, "–", 24, function() change(-step) end)
    minus:SetPoint("LEFT")
    local plus = UI.Button(row, "+", 24, function() change(step) end)
    plus:SetPoint("RIGHT")
    function row:Refresh() value:SetText(fmt(get())) end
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
    f:SetFrameStrata("DIALOG")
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
    word:SetText("BOROMETER")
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
    popup:SetFrameStrata("FULLSCREEN_DIALOG")
    popup:SetClampedToScreen(true)
    popup:EnableMouse(true)
    popup:EnableMouseWheel(true)
    Theme:Plate(popup, { radius = R.popover, grad = Theme.grad.surfTip, ring = C.hairStrong })
    popup.rows = {}
    popup:Hide()
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BorometerDropdownList") end
    return popup
end

function UI.Dropdown(parent, width, choices, get, set, onChange, font)
    local b = UI.Button(parent, "", width, nil)
    local fs = b.label
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", 10, 0)
    fs:SetPoint("RIGHT", -22, 0)
    fs:SetJustifyH("LEFT")
    local arrow = Theme:Text(b, nil, C.dim, "label")
    arrow:SetPoint("RIGHT", -8, 0)
    arrow:SetText("▾")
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
    local fs = Theme:Display(parent, "headline", C.text)
    fs:SetText(L(text))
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
    local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    b:SetSize(width, 26)
    -- Attributes of a secure button only out of combat (the window may be built in combat).
    ns.Combat:Defer(function()
        b:SetAttribute("type", "macro")
        b:SetAttribute("macrotext", (_G.SLASH_EDITMODE1 or "/editmode"))
        b:RegisterForClicks("AnyUp", "AnyDown")
    end)
    local plate = Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true })
    local fs = Theme:Text(b, nil, C.text, "label")
    fs:SetPoint("CENTER")
    fs:SetText(L("Edit Mode"))
    b:HookScript("OnEnter", function(self)
        plate:SetFill(Theme.grad.lift3)
        plate:SetRing(C.ctlEdgeHi)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("Blizzards Bearbeitungsmodus"))
        GameTooltip:AddLine(L("Rahmen von Blizzard und Borometer verschieben und einstellen"), 1, 1, 1, true)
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
    return holder
end
