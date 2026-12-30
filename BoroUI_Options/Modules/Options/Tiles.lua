local ns = BoroUI_NS
local L = ns.L

-- Larger controls for a page: action tiles and the chips that pick a window.
local UI = ns.UI
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius

-- Action tile: title and one sentence. tile:SetOn(on, state) marks it; opts.macro makes it a
-- secure button (the game trusts its click) running that slash command.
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
    local plate = Theme:Plate(b, { radius = R.popover, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true,
        lit = true, control = true })
    local t = Theme:Text(b, Theme.fs.md, C.text, "labelBold")
    t:SetPoint("TOPLEFT", 14, -11)
    t:SetText(L(title))
    local d = Theme:Text(b, nil, C.dim, "hint")
    d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -4)
    d:SetPoint("RIGHT", b, "RIGHT", -12, 0)
    d:SetJustifyH("LEFT")
    d:SetJustifyV("TOP")
    d:SetWordWrap(true)
    d:SetText(L(text))
    local state = Theme:Text(b, nil, C.dimmer, "labelBold")
    state:SetPoint("TOPRIGHT", -12, -12)
    state:Hide()
    b.title, b.text, b.state, b.plate = t, d, state, plate
    b.searchText, b.searchHint = L(title), L(text)
    local on = false
    local function paint(hover)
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
    -- Hooks, not scripts: a secure tile keeps its template's click handler.
    b:HookScript("OnEnter", function() paint(true) end)
    b:HookScript("OnLeave", function() paint(false) end)
    if opts.macro then
        if onClick then b:HookScript("OnClick", function() onClick(b) end) end
    else
        b:SetScript("OnClick", function() if onClick then UI.Edit(b, function() onClick(b) end) end end)
    end
    b.macro = opts.macro
    paint(false)
    return b
end

-- Chips that pick one of a page's windows, wrapping, painted by UI.Segment.
-- items = { { key, "Label" }, ... }; get() the picked one, set(key).
function UI.Chips(parent, width, items, get, set)
    local row = CreateFrame("Frame", nil, parent)
    Theme:Plate(row, { radius = R.nest, fill = C.well, ring = false, control = true })
    local H, PADX = UI.SEG_H, 3
    local chips = {}
    local x, line = PADX, 0
    for _, it in ipairs(items) do
        local b = UI.Segment(row, it[2])
        b.key = it[1]
        b:SetScript("OnClick", function()
            set(it[1])
            row:Refresh()
        end)
        local w = b.natural
        if x + w > width - PADX and x > PADX then x, line = PADX, line + 1 end
        b:SetPoint("TOPLEFT", row, "TOPLEFT", x, -PADX - line * (H + 2))
        x = x + w + 2
        chips[#chips + 1] = b
    end
    row.chips = chips
    row:SetSize(line == 0 and (x - 2 + PADX) or width, PADX * 2 + (line + 1) * H + line * 2)
    function row:Refresh()
        local v = get()
        for _, b in ipairs(chips) do b:SetActive(b.key == v) end
    end
    return row
end
