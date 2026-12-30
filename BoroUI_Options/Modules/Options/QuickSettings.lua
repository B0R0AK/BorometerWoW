local ns = BoroUI_NS
local L = ns.L

-- The card beside the selected element in the edit mode: its name, its few most important settings
-- as sliders, "Alles …" (the element's settings page) and "Position zurücksetzen". Changes apply at once
-- and are steps of the settings window's undo.
local Q = {}
ns.QuickSettings = Q
local Theme = ns.Theme
local C = Theme.color

local function choice(label, choices, get, set, apply)
    return { kind = "choice", label = label, choices = choices, get = get, set = set, apply = apply }
end
local function button(label, onClick) return { kind = "button", label = label, onClick = onClick } end

-- Settings page of an element; moved pages are named before the move mode's own list.
local MOVED = { Holder_player = "unitframes", Holder_target = "unitframes", Holder_focus = "unitframes",
    RaidControl = "groupframes", FightReport = "meter" }
local function pageOf(id)
    if MOVED[id] then return MOVED[id] end
    local key = ns.Mover.PageOf and ns.Mover.PageOf(id)
    if key then return key end
    if id:find("^CastBar_") then return "castbars" end
end
Q.PageOf = pageOf

local function castDesigner(key)
    return button("Zauberleiste gestalten …", function()
        if ns.CastDesigner then
            Q.Close()
            ns.CastDesigner.Open(key)
        end
    end)
end

-- The designer of a window's cast bar, for windows that have one.
local function withCast(rows, key)
    local CL = ns.CastLayout
    local ck = key and CL and CL.Norm(key)
    if ck and CL.LABELS[ck] and ns.CastBarModule and ns.CastBarModule.IsOn(ck) then rows[#rows + 1] = castDesigner(ck) end
    return rows
end

-- Rows per element id (pattern -> function(id, captures) -> title, rows). Elements whose page has a
-- section "Größe und Platz" take that section's rows instead (SizeRows.lua).
local KINDS = {
    -- Class resources on their own place.
    { "^Unit_classpower$", function()
        local o = ns.Config:Get("ownframes")
        local OF = ns.OwnFramesModule
        local def = ns.OwnFramesPage.CLASSPOWER_POS
        return {
            choice(def[1], def[2], function() return o.classPowerPos end, function(v) o.classPowerPos = v end,
                function() if OF and OF.ClassPower then OF.ClassPower.Apply() end end),
        }
    end },
}

function Q.RowsFor(id)
    local ok, rows = pcall(ns.SizeRows.For, id)
    if ok and rows then return withCast(rows, id:match("^Unit_(%l+)") or id:match("^CastBar_(%l+)")) end
    for _, k in ipairs(KINDS) do
        local cap = { id:match(k[1]) }
        if #cap > 0 or id:match(k[1]) then
            local ok, rows = pcall(k[2], id, cap[1])
            if ok then return rows or {} end
            return {}
        end
    end
    return {}
end

-- The rows of the card: switch and design first, then the sizes, those of "Alles" last. Q.MOST at most;
-- .steps: the ready sizes, .buttons: what opens something else.
Q.MOST = 5
function Q.CardRows(id)
    local rows = Q.RowsFor(id)
    local out = { steps = rows.steps, buttons = {} }
    local function take(r) if r and #out < Q.MOST then out[#out + 1] = r end end
    take(rows.switch)
    take(rows.design)
    for _, more in ipairs({ false, true }) do
        for _, r in ipairs(rows) do
            if r.kind == "button" then
                if not more then out.buttons[#out.buttons + 1] = r end
            elseif (r.more or false) == more then take(r) end
        end
    end
    return out
end

local win, body, title, built = nil, nil, nil, {}
-- Rows with a condition: { control, label, pred }, checked again after every change.
local gated = {}
-- Rows with a value: { mark, get, default }. The gold mark shows a value that a new profile does not have.
local marked = {}
local function refresh()
    for _, c in ipairs(built) do if c.Refresh then c:Refresh() end end  -- a ready size changes other rows, and they change it
    for _, g in ipairs(gated) do
        local on = g[3]() and true or false
        g[1]:SetEnabled(on)
        local ink = on and C.inkSoft or C.dimmer
        if g[2] then g[2]:SetTextColor(ink[1], ink[2], ink[3]) end
    end
    for _, m in ipairs(marked) do
        local ok, now = pcall(m[2])
        m[1]:SetShown(ok and not ns.FlatRow.Same(now, m[3]))
    end
end
local current
-- After a change the element may have another size: its handle follows at once and twice
-- later. Only the newest change plans the later placings.
local followTurn = 0
local function follow(apply)
    return function(...)
        if apply then apply(...) end
        refresh()
        -- The open settings window shows the new value and its mark.
        local settings = rawget(_G, "BorometerSettings")
        if settings and settings:IsShown() then ns.Settings.Follow() end
        local id = type(current) == "table" and current.id or current
        if not (id and ns.Mover and ns.Mover.Resized) then return end
        ns.Mover:Resized(id, 0, 0)
        followTurn = followTurn + 1
        local mine = followTurn
        local function again()
            if mine == followTurn then ns.Mover:Resized(id, 0, 0) end
        end
        C_Timer.After(0.1, again)
        C_Timer.After(0.4, again)
    end
end
local anchor            -- the overlay the card stands beside
local placedAs  -- last anchoring: points are set only on a change
local held      -- a slider is being dragged: the card stays where it is
local GAP, W, LABEL, SLIDE = 8, 300, 130, 156

local function close()
    if win then win:Hide() end
    current, anchor, held = nil, nil, nil
    if placedAs then placedAs[1] = nil end
end
Q.Close = close

-- Where a window of w x h stands beside an element (l, r, t) on a screen sw x sh: right,
-- else left, else on its right half; kept on screen. Returns point, relativePoint, x, y.
function Q.Beside(l, r, t, w, h, sw, sh)
    local point, rel, x = "TOPLEFT", "TOPRIGHT", GAP
    if r + GAP + w > sw then
        if l - GAP - w >= 0 then
            point, rel, x = "TOPRIGHT", "TOPLEFT", -GAP
        else
            point, rel, x = "TOPRIGHT", "TOPRIGHT", math.min(-GAP, sw - r - GAP)
        end
    end
    local y = 0
    if t > sh then y = sh - t end
    if t + y - h < 0 then y = y + (h - (t + y)) end
    return point, rel, x, y
end

local function stand()
    local o = anchor
    if not (win and o) or held then return end
    local l, r, t = o:GetLeft(), o:GetRight(), o:GetTop()
    local sw, sh = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
    local point, rel, x, y = "TOPLEFT", "TOPRIGHT", GAP, 0
    if l and r and t then point, rel, x, y = Q.Beside(l, r, t, win:GetWidth() or W, win:GetHeight() or 100, sw, sh) end
    -- Called every frame of a drag: points set only on a change.
    x, y = math.floor(x + 0.5), math.floor(y + 0.5)
    local as = placedAs
    if as and as[1] == point and as[2] == rel and as[3] == x and as[4] == y then return end
    as = as or {}
    as[1], as[2], as[3], as[4] = point, rel, x, y
    placedAs = as
    win:ClearAllPoints()
    win:SetPoint(point, o, rel, x, y)
end

-- A slider that changes the element's size would pull the card away under the mouse: while it is
-- dragged the card is pinned to the screen, afterwards it stands beside the element again.
local function hold(on)
    if not on then
        held = nil
        if placedAs then placedAs[1] = nil end
        return stand()
    end
    local l, t = win:GetLeft(), win:GetTop()
    if not (l and t) then return end
    held = true
    win:ClearAllPoints()
    win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
end
Q.Hold = hold  -- tests

-- Keeps the card beside its element.
function Q.Follow()
    if win and win:IsShown() and anchor then stand() end
end
function Q.Current() return anchor end

local function build()
    local UI = ns.UI
    win = CreateFrame("Frame", "BorometerQuickSettings", UIParent)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetSize(W, 100)
    Theme:Plate(win, { radius = Theme.radius.popover, grad = Theme.grad.surfTip, ring = C.hairStrong, keepRing = true,
        lit = true, window = true })
    win.all = ns.FlatSheet.Link(win, function()
        local id = current and current.id
        close()
        if id then
            local key = pageOf(id)
            local area = key and ns.Settings and ns.Settings.AreaOf and ns.Settings.AreaOf(key, id) or nil
            if key and ns.Settings then ns.Settings:Open(key, area) end
        end
    end)
    win.all:SetText(L("Alles …"))
    win.all:SetPoint("TOPRIGHT", -12, -9)
    title = Theme:Text(win, nil, C.text, "headline")
    title:SetPoint("TOPLEFT", 14, -11)
    title:SetPoint("RIGHT", win.all, "LEFT", -8, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    win.title = title
    if not Theme:OwnHead(win, win, 36, title) then
        local line = win:CreateTexture(nil, "ARTWORK")
        line:SetTexture(Theme.bar)
        line:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], C.hairStrong[4] or 1)
        line:SetPoint("TOPLEFT", 10, -34)
        line:SetPoint("TOPRIGHT", -10, -34)
        Theme:PixelLine(line, true)
    end
    body = CreateFrame("Frame", nil, win)
    body:SetPoint("TOPLEFT", 0, -40)
    body:SetPoint("BOTTOMRIGHT", 0, 0)
    win.reset = UI.Button(win, "Position zurücksetzen", 136, function()
        if current then ns.Mover:ResetOne(current.id) end
    end)
    -- Undo in the settings window changes values: the open card shows them.
    hooksecurefunc(ns.Settings, "Follow", function() if win:IsShown() then refresh() end end)
    win:Hide()
end

-- Opens the card for an overlay's element. Not in combat: the game locks many frames then
-- ("combat lockdown"), and a changed size could not be applied.
function Q.Open(o)
    if not o or not o.entry or InCombatLockdown() then return end
    if not win then build() end
    local UI, Row = ns.UI, ns.FlatRow
    current, held = o.entry, nil
    for _, c in ipairs(built) do c:Hide() end
    for _, m in ipairs(marked) do m[1]:Hide() end
    wipe(built)
    wipe(gated)
    wipe(marked)
    local name = L(o.entry.label)
    title:SetText(Theme.Upper(name))
    local y, w, sliders = -6, W, {}
    local rows = Q.CardRows(o.entry.id)
    local function text(label)
        local fs = Theme:Text(body, nil, C.inkSoft, "label")
        fs:SetPoint("TOPLEFT", 14, y - 6)
        fs:SetText(L(label))
        built[#built + 1] = fs
        return fs
    end
    -- Takes a finished control into the card; plain: no mark for a changed value (the ready sizes repeat the rows).
    local function add(r, control, label, plain)
        control.undoLabel = name .. " › " .. L(r.label)  -- the step's name in the undo list
        if r.when then gated[#gated + 1] = { control, label, r.when } end
        built[#built + 1] = control
        -- Wide enough for the widest control beside a label.
        if label then w = math.max(w, LABEL + (control:GetWidth() or 0) + 14) end
        local ok, def = false, nil
        if r.get and not plain then ok, def = Row.Default(r.get) end
        if ok and not (def == nil and r.choices) then
            local m = body:CreateTexture(nil, "ARTWORK")
            m:SetTexture(Theme.bar)
            m:SetSize(3, 14)
            m:SetPoint("TOPLEFT", 6, y - 6)
            m:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
            marked[#marked + 1] = { m, r.get, def }
        end
        y = y - 32
    end
    if rows.steps then
        local r = rows.steps
        local label = text(r.label)
        local control = ns.SizeSteps.Control(body, r, follow(r.apply), true)
        control:SetPoint("TOPLEFT", LABEL, y)
        add(r, control, label, true)
    end
    for _, r in ipairs(rows) do
        local control, label
        if r.kind == "check" then
            control = UI.Check(body, W - 28, r.label, r.get, r.set, follow(r.apply))
            control:SetPoint("TOPLEFT", 14, y - 2)
        elseif r.kind == "stepper" then
            label = text(r.label)
            control = UI.Stepper(body, r.get, r.set, r.min, r.max, r.step, r.fmt, follow(r.apply))
            control:SetWidth(SLIDE)
            control:SetPoint("TOPLEFT", LABEL, y)
            Row.Number(control)  -- slider, wheel, and a click on the number to type it
            sliders[#sliders + 1] = control
            if control.slider then
                control.slider:HookScript("OnMouseDown", function() hold(true) end)
                control.slider:HookScript("OnMouseUp", function() hold(false) end)
            end
        else
            label = text(r.label)
            control = UI.Choice(body, r.choices, r.get, r.set, follow(r.apply))
            -- A long list (the minimap's shapes) becomes a dropdown, as on the page.
            control:FitTo(240)
            control:SetPoint("TOPLEFT", LABEL, y)
        end
        add(r, control, label)
    end
    for _, r in ipairs(rows.buttons) do
        local b = UI.Button(body, r.label, 200, r.onClick)
        b:SetPoint("TOPLEFT", 14, y)
        built[#built + 1] = b
        y = y - 32
    end
    if #built == 0 then
        local note = Theme:Text(body, nil, C.dim, "hint")
        note:SetPoint("TOPLEFT", 14, y - 4)
        note:SetText(L("Ziehen zum Verschieben, Pfeiltasten für einzelne Pixel."))
        built[#built + 1] = note
        y = y - 24
    end
    refresh()
    win.reset:ClearAllPoints()
    win.reset:SetPoint("TOPLEFT", body, "TOPLEFT", 14, y - 8)
    win.all:SetShown(pageOf(o.entry.id) ~= nil)
    win:SetHeight(40 - y + 8 + 26 + 14)
    win:SetWidth(w)
    for _, c in ipairs(sliders) do c:SetWidth(w - LABEL - 14) end  -- all sliders end at the card's right edge
    anchor = o
    if placedAs then placedAs[1] = nil end
    stand()
    win:Show()
    win:Raise()
end

function Q.IsOpen() return win and win:IsShown() end
function Q.Built() return built end  -- tests
-- How many rows show the mark of a changed value (tests).
function Q.Marked()
    local n = 0
    for _, m in ipairs(marked) do if m[1]:IsShown() then n = n + 1 end end
    return n
end
