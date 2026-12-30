local _, ns = ...

-- AceGUI widgets of one window in BoroUI's look, and back again (A.Paint, A.Strip).
-- Widgets are pooled across addons: no hook, no field on AceGUI; every change is undone when a widget leaves.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local A = {}
ns.AceWidgets = A

local BAND, MAX_DEPTH = 24, 12
local recs = setmetatable({}, { __mode = "k" })    -- AceGUI widget -> steps that take the picture off
local plates = setmetatable({}, { __mode = "k" })  -- frame -> { key -> plate or card }

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end
local function is(r, kind) return type(r.IsObjectType) == "function" and r:IsObjectType(kind) end
local function plain(v) return ns.IsPlain(v) and type(v) == "number" end
local function call(obj, method)
    if type(obj[method]) == "function" then return obj[method](obj) end
end
-- A piece of a named frame: its key, or the old global name (older copies of AceGUI).
local function piece(f, key)
    local p = f[key]
    if usable(p) then return p end
    local name = call(f, "GetName")
    p = type(name) == "string" and rawget(_G, name .. key)
    return usable(p) and p or nil
end

-- One step back: fn(obj, ...) with the values that stood before.
local function push(rec, fn, obj, ...)
    rec[#rec + 1] = { n = select("#", ...) + 2, fn, obj, ... }
end
local function setAlpha(r, a) r:SetAlpha(a) end
local function alpha(rec, region, value)
    if not usable(region) or type(region.SetAlpha) ~= "function" then return end
    local old = call(region, "GetAlpha")
    push(rec, setAlpha, region, plain(old) and old or 1)
    region:SetAlpha(value)
end
local function setTint(t, r, g, b, a, desat)
    t:SetVertexColor(r, g, b, a)
    t:SetDesaturated(desat)
end
local function tint(rec, tex, color)
    if not usable(tex) or type(tex.GetVertexColor) ~= "function" then return end
    local r, g, b, a = tex:GetVertexColor()
    if not (plain(r) and plain(g) and plain(b)) then return end
    push(rec, setTint, tex, r, g, b, plain(a) and a or 1, call(tex, "IsDesaturated") and true or false)
    Skin.Tint(tex, color, true)
end
local function setText(fs, obj, face, size, flags, r, g, b, a)
    if obj then fs:SetFontObject(obj) elseif face then fs:SetFont(face, size, flags) end
    if r then fs:SetTextColor(r, g, b, a) end
end
local function text(rec, fs, key, size, ink)
    if not usable(fs) or type(fs.SetFont) ~= "function" or type(fs.GetTextColor) ~= "function" then return end
    local face, own, flags = fs:GetFont()
    local r, g, b, a = fs:GetTextColor()
    local obj = call(fs, "GetFontObject")
    push(rec, setText, fs, usable(obj) and obj or false, face or false, own, flags, plain(r) and r or false, g, b, a)
    fs:SetFont(Theme[key], size or (plain(own) and own > 0 and math.max(own, Theme.fs.micro)) or Theme.fs.sm, Theme:Flags(""))
    fs:SetTextColor(ink[1], ink[2], ink[3], 1)
end
local function setBackdrop(f, r, g, b, a, br, bg, bb, ba)
    f:SetBackdropColor(r, g, b, a)
    f:SetBackdropBorderColor(br, bg, bb, ba)
end
local function backdrop(rec, f)
    if not usable(f) or type(f.GetBackdropColor) ~= "function" or type(f.SetBackdropColor) ~= "function" then return end
    local r, g, b, a = f:GetBackdropColor()
    local br, bg, bb, ba = f:GetBackdropBorderColor()
    if not (plain(r) and plain(br)) then return end
    push(rec, setBackdrop, f, r, g, b, a, br, bg, bb, ba)
    f:SetBackdropColor(0, 0, 0, 0)
    f:SetBackdropBorderColor(0, 0, 0, 0)
end
local FONT_SLOTS = { "Normal", "Highlight", "Disabled" }
local function setFonts(b, n, h, d)
    if n then b:SetNormalFontObject(n) end
    if h then b:SetHighlightFontObject(h) end
    if d then b:SetDisabledFontObject(d) end
end
local function fonts(rec, b, n, h, d)
    if type(b.SetNormalFontObject) ~= "function" then return end
    local old = {}
    for i, slot in ipairs(FONT_SLOTS) do old[i] = call(b, "Get" .. slot .. "FontObject") or false end
    push(rec, setFonts, b, old[1], old[2], old[3])
    setFonts(b, n, h, d)
end
local function hidePlate(p) p:SetShown(false) end
local function plate(rec, frame, key, opts)
    local list = plates[frame]
    if not list then
        list = {}
        plates[frame] = list
    end
    local p = list[key]
    if not p then
        p = Theme:Plate(frame, opts)
        list[key] = p
    end
    p:SetShown(true)
    if rec then push(rec, hidePlate, p) end
    return p
end
function A.PlateOf(frame, key) return plates[frame] and plates[frame][key] end  -- tests

local WELL = { radius = R.nest, fill = C.well, ring = C.hair, keepRing = true }
local function well(rec, f)
    if not usable(f) then return end
    backdrop(rec, f)
    plate(rec, f, "well", WELL)
end

-- UIPanelButtonTemplate.
local function button(rec, b)
    if not usable(b) then return end
    for _, key in ipairs({ "Left", "Middle", "Right" }) do alpha(rec, piece(b, key), 0) end
    plate(rec, b, "rest", { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true, control = true })
    local role = Theme:WordRole()
    fonts(rec, b, Theme:FontObject(role, "text"), Theme:FontObject(role, "lite"), Theme:FontObject(role, "dim"))
end

-- UIPanelScrollBarTemplate: knob and arrows in smoke.
local function scrollBar(rec, bar)
    if not usable(bar) then return end
    tint(rec, call(bar, "GetThumbTexture"), C.dim)
    for _, key in ipairs({ "ScrollUpButton", "ScrollDownButton" }) do
        local b = piece(bar, key)
        if b then
            for _, slot in ipairs({ "Normal", "Pushed", "Disabled" }) do tint(rec, call(b, "Get" .. slot .. "Texture"), C.dim) end
        end
    end
end

-- BoroUI's card under a window: plate and title band, its own frames one level below.
local function showCard(o, shown) o.frame:SetShown(shown) end
local function card(rec, f, key)
    local list = plates[f]
    if not list then
        list = {}
        plates[f] = list
    end
    local o = list.card
    if not o then
        local host = CreateFrame("Frame", nil, f)
        host:SetAllPoints(f)
        local p = Theme:Plate(host, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
        local band = CreateFrame("Frame", nil, host)
        band:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
        band:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, 0)
        band:SetHeight(BAND + 1)
        o = { frame = host, plate = p, parts = { host, band }, head = Theme:Band(band, host, BAND + 1) }
        -- Opacity, ring and title size from the page "Fenster", like every skinned window.
        if key and Skin.RegisterWindow then o.entry = Skin.RegisterWindow(key, f, p, nil, false) end
        list.card = o
    end
    local l = call(f, "GetFrameLevel")
    l = math.max(0, (plain(l) and l or 1) - 1)
    for _, part in ipairs(o.parts) do part:SetFrameLevel(l) end
    o.frame:SetShown(true)
    push(rec, showCard, o, false)
    return o
end
function A.CardOf(frame) return plates[frame] and plates[frame].card end  -- tests

-- One dresser per widget type: fn(widget, rec, win). Runs once per stay in the window.
local types = {}

function types.Frame(w, rec, win)
    local f = w.frame
    -- Dialog border, background and the title box are all textures of the frame itself.
    if type(f.GetRegions) == "function" then
        for _, r in ipairs({ f:GetRegions() }) do
            if usable(r) and is(r, "Texture") then alpha(rec, r, 0) end
        end
    end
    local o = card(rec, f, win.key)
    -- The title stays where AceGUI put it: the window is moved by dragging it.
    local size = o.entry and Skin.TitleSize and Skin.TitleSize(win.key)
    text(rec, w.titletext, Theme:Poster() and "caps" or "display", plain(size) and size or Theme.roles.section[2], C.text)
    local status = usable(w.statustext) and call(w.statustext, "GetParent")
    backdrop(rec, status)
    text(rec, w.statustext, "body", nil, C.dim)
    for _, kid in ipairs({ call(f, "GetChildren") }) do
        if usable(kid) and kid ~= status and is(kid, "Button") and kid.obj == w then button(rec, kid) end
    end
    local grip = w.sizer_se
    if usable(grip) and type(grip.GetRegions) == "function" then
        for _, r in ipairs({ grip:GetRegions() }) do tint(rec, r, C.dim) end
    end
end

function types.TabGroup(w, rec)
    well(rec, w.border)
    text(rec, w.titletext, "bodyBold", nil, C.text)
    rec.tabs = {}
end

function types.TreeGroup(w, rec)
    well(rec, w.treeframe)
    well(rec, w.border)
    scrollBar(rec, w.scrollbar)
end

function types.InlineGroup(w, rec)
    well(rec, usable(w.content) and call(w.content, "GetParent") or nil)
    text(rec, w.titletext, "bodyBold", nil, C.text)
end

function types.ScrollFrame(w, rec)
    scrollBar(rec, w.scrollbar)
end

function types.Heading(w, rec)
    text(rec, w.label, "display", Theme.roles.headline[2], C.text)
    tint(rec, w.left, C.hairStrong)
    tint(rec, w.right, C.hairStrong)
end

function types.Button(w, rec)
    button(rec, w.frame)
end

function types.EditBox(w, rec)
    local e = w.editbox
    if usable(e) then
        for _, key in ipairs({ "Left", "Middle", "Right" }) do alpha(rec, piece(e, key), 0) end
        plate(rec, e, "field", { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, inset = -2, keepRing = true,
            control = true })
    end
    text(rec, w.label, "body", nil, C.inkSoft)
    button(rec, w.button)
end

function types.Dropdown(w, rec)
    text(rec, w.label, "body", nil, C.inkSoft)
end

-- Check box: a dark box with a fine edge instead of Blizzard's gold frame, the tick in gold
-- (selection). A radio button keeps AceGUI's round art.
function types.CheckBox(w, rec)
    text(rec, w.text, "body", nil, C.text)
    text(rec, w.desc, "body", nil, C.dim)
    local bg = w.checkbg
    if w.checktype == "radio" or not usable(bg) or not usable(w.frame) then return end
    alpha(rec, bg, 0)
    -- The art fills 24 px with air around the box: the plate sits 4 px inside.
    plate(rec, w.frame, "box", { anchor = bg, inset = 4, radius = R.control, fill = C.wellDeep, ring = C.ctlEdge,
        keepRing = true })
    tint(rec, w.check, C.gold)
    alpha(rec, w.highlight, 0.35)
end

-- Slider: a dark track with a fine edge, the knob in the ink colour.
function types.Slider(w, rec)
    text(rec, w.label, "body", nil, C.inkSoft)
    text(rec, w.lowtext, "body", nil, C.dim)
    text(rec, w.hightext, "body", nil, C.dim)
    local e = w.editbox
    if usable(e) then
        backdrop(rec, e)
        plate(rec, e, "field", { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, keepRing = true, control = true })
    end
    local sl = w.slider
    if usable(sl) then
        backdrop(rec, sl)
        plate(rec, sl, "track", { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, inset = 3, keepRing = true })
        tint(rec, call(sl, "GetThumbTexture"), C.text)
    end
end

-- A group chosen by a dropdown above it (the dropdown is a widget of its own, not a child).
function types.DropdownGroup(w, rec)
    well(rec, w.border)
    text(rec, w.titletext, "bodyBold", nil, C.text)
    local dd = w.dropdown
    if type(dd) == "table" then text(rec, dd.label, "body", nil, C.inkSoft) end
end

-- What AceGUI sets again by itself, on every paint.
local updates = {}

-- AceGUI sets the tick's saturation on every value change; grey stays the sign for "disabled".
function updates.CheckBox(w)
    local check = w.check
    if w.checktype == "radio" or not usable(check) or w.disabled then return end
    if type(check.SetVertexColor) == "function" then check:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1) end
end

-- Tabs: AceGUI disables the chosen tab and sets its font object again on every choice.
-- "Plakat": words, the chosen one over a gold stroke (Skin.Pill).
local function pill(rec, tab)
    local list = plates[tab] or {}
    plates[tab] = list
    list.on = list.on or Skin.Pill(tab)
    push(rec, function(p) p:SetShown(false) p.mark:Hide() end, list.on)
    return list.on
end
local TAB_ART = { "Left", "Middle", "Right", "LeftDisabled", "MiddleDisabled", "RightDisabled" }
function updates.TabGroup(w, rec)
    if type(w.tabs) ~= "table" or not rec.tabs then return end
    for _, tab in ipairs(w.tabs) do
        if usable(tab) then
            local on = rec.tabs[tab]
            if not on then
                for _, key in ipairs(TAB_ART) do alpha(rec, piece(tab, key), 0) end
                on = Theme:Poster() and pill(rec, tab) or plate(rec, tab, "on", { radius = R.nest, grad = Theme.grad.surfOn, ring = C.ctlEdge, inset = 2 })
                fonts(rec, tab, nil, nil, nil)
                rec.tabs[tab] = on
            end
            local chosen = tab.selected == true
            if on.mark then on.mark:SetShown(chosen) else on:SetShown(chosen) end
            if type(tab.SetNormalFontObject) == "function" then
                local role = Theme:WordRole()
                setFonts(tab, Theme:FontObject(role, "dim"), Theme:FontObject(role, "text"),
                    Theme:FontObject(chosen and Theme:WordRole("labelBold") or role, chosen and "lite" or "dimmer"))
            end
        end
    end
end
function A.TabPlate(tab) return A.PlateOf(tab, "on") end  -- tests

-- Tree rows: AceGUI sets their font objects on each refresh; gold becomes text ink.
local function rowBack(b, ours, theirs)
    if b:GetNormalFontObject() == ours then b:SetNormalFontObject(theirs) end
end
function updates.TreeGroup(w, rec)
    local gold = rawget(_G, "GameFontNormal")
    if type(w.buttons) ~= "table" or not gold then return end
    local ours = Theme:FontObject("label", "text")
    rec.rows = rec.rows or {}
    for _, b in ipairs(w.buttons) do
        if usable(b) and type(b.GetNormalFontObject) == "function" and b:GetNormalFontObject() == gold then
            b:SetNormalFontObject(ours)
            if not rec.rows[b] then
                rec.rows[b] = true
                push(rec, rowBack, b, ours, gold)
            end
        end
    end
end

local function undress(w)
    local rec = recs[w]
    if not rec then return end
    recs[w] = nil
    for i = #rec, 1, -1 do
        local s = rec[i]
        pcall(s[1], unpack(s, 2, s.n))
    end
end

local function walk(w, win, depth)
    if type(w) ~= "table" or depth > MAX_DEPTH or not usable(w.frame) then return end
    local kind = w.type
    local dress = type(kind) == "string" and types[kind]
    if dress then
        local rec = recs[w]
        if not rec then
            rec = {}
            recs[w] = rec
            dress(w, rec, win)
        end
        win.live[w], win.seen[w] = true, true
        if updates[kind] then updates[kind](w, rec) end
    end
    if type(w.children) == "table" then
        for _, child in ipairs(w.children) do walk(child, win, depth + 1) end
    end
end

-- win = { root = AceGUI widget, key = skin name, live = {}, seen = {} }
function A.Window(root, key)
    return { root = root, key = key, live = {}, seen = {} }
end

function A.Paint(win)
    wipe(win.seen)
    walk(win.root, win, 0)
    -- Let go since the last walk (the addon released it, another window may hold it by now).
    for w in pairs(win.live) do
        if not win.seen[w] then
            undress(w)
            win.live[w] = nil
        end
    end
end

-- The window closes: nothing of BoroUI's stays on any of its widgets.
function A.Strip(win)
    for w in pairs(win.live) do
        undress(w)
        win.live[w] = nil
    end
end
function A.IsDressed(w) return recs[w] ~= nil end
