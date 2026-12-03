local _, ns = ...

-- Blizzard's "Cooldown Settings" window (CooldownViewerSettings, Blizzard_CooldownViewer; wish
-- 02.12.2026 with a screenshot). Read from the Forever source (CooldownViewerSettings.xml / .lua,
-- GroupBuffFilter.xml, ListTemplates.xml, SharedUIPanelTemplates.xml):
--   * the window is a ButtonFrameTemplate (NineSlice, Bg, TopTileStreaks, PortraitContainer,
--     TitleContainer.TitleText, CloseButton, Inset with Bg and NineSlice) with a texture
--     "Background"; SearchBox (SearchBoxTemplate), SettingsDropdown (the gear), CooldownScroll and
--     GroupBuffFilter.Scroll (ScrollFrameTemplate, plain Content frames), LayoutDropdown
--     (WowStyle1DropdownTemplate), UndoButton, three side tabs in TabButtons
--     (LargeSideTabButtonTemplate: Background, Icon, SelectedTexture, HighlightTexture).
--   * a category comes from a frame pool: a ResizeLayoutFrame with Header
--     (ListHeaderThreeSliceTemplate: Left, Middle, Right, Name, Highlight*) and Container (a
--     GridLayoutFrame). Its items come from a pool of the category and are children of the
--     Container: plain 38 px frames with Icon and Highlight (bar items: Icon, Bar, AlertTarget).
--   * Blizzard sets again: the icon's file or the atlas "cdm-empty" and its desaturation, the
--     header's text and text colour (on every enter and leave), the atlas of Header.Right
--     (collapsed or not), Container:SetShown, the tab's icon atlas and SelectedTexture:SetShown.
--     It never sets alpha, masks or fonts on them.
--
-- HARD LIMIT. In this window spells are dragged between the categories; a tainted field breaks
-- that. Nothing is written into the Lua tables of the window, its categories, items and tabs: no
-- field, no Mixin, no hooksecurefunc, no HookScript, no SetScript. Layout frames (categories,
-- containers) get no child and no region; items, headers, tabs and controls are plain widgets and
-- get regions of BoroUI only. The collapsed state and the chosen tab are read from Blizzard's own
-- widgets on every paint. What BoroUI keeps per frame lives in weak tables here.
-- New pool items are painted on signals, not hooks: see the end of the file.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts

local CS = {}
ns.CooldownSettingsSkin = CS

local BAND, ICON, CROP = 24, 38, 0.07
local SHAPES = Theme.minimapShape
local cards = setmetatable({}, { __mode = "k" })   -- window -> { frame, plate, parts, entry }
local heads = setmetatable({}, { __mode = "k" })   -- header -> { label, sign }
local deco = setmetatable({}, { __mode = "k" })    -- item -> { mask, light, dark }
local tabs = setmetatable({}, { __mode = "k" })    -- tab -> { on, mark, box }

local function level(win)
    local l = type(win.GetFrameLevel) == "function" and win:GetFrameLevel()
    return type(l) == "number" and l or 1
end

-- The card: plate and title band, BoroUI's own frames at the window's level (under its children).
local function card(win)
    local o = cards[win]
    if o then return o end
    local f = CreateFrame("Frame", nil, win)
    f:SetAllPoints(win)
    local plate = Theme:Plate(f, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local band = CreateFrame("Frame", nil, f)
    band:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    band:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    band:SetHeight(BAND + 1)
    band:SetClipsChildren(true)
    local inner = CreateFrame("Frame", nil, band)
    inner:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    inner:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    Theme:Plate(inner, { radius = R.surface, fill = C.pitch, alpha = 0.62, ring = false, keepRing = true })
    Theme:Hairline(f, band, "bottom", C.hairStrong)
    o = { frame = f, plate = plate, parts = { band, inner } }
    cards[win] = o
    return o
end

local function chrome(win, o)
    if Skin.Once(win) then
        for _, key in ipairs({ "NineSlice", "Bg", "TopTileStreaks", "TitleBg", "PortraitContainer", "Background" }) do
            Skin.Hide(win[key])
        end
        local inset = win.Inset
        if isWidget(inset) then
            Skin.Hide(inset.Bg)
            Skin.Hide(inset.NineSlice)
        end
        local close = win.CloseButton
        if isWidget(close) then
            Parts.Close(close)
            local point, rel, relPoint, x, y = close:GetPoint(1)
            if point == "TOPRIGHT" and type(x) == "number" and type(y) == "number" then
                close:SetSize(26, 26)
                close:ClearAllPoints()
                close:SetPoint(point, rel, relPoint, math.min(x, 0) - 4, math.min(y, 0) - 1)
            end
        end
        local gear = win.SettingsDropdown
        if isWidget(gear) then Skin.Tint(gear.Icon, C.dim, true) end
        if isWidget(win.SearchBox) then Skin.Tint(win.SearchBox.searchIcon, C.dim, true) end
    end
    local title = isWidget(win.TitleContainer) and win.TitleContainer.TitleText or win.TitleText
    if isWidget(title) and type(title.SetFont) == "function" then
        if Skin.Once(title) and type(title.ClearAllPoints) == "function" then
            title:ClearAllPoints()
            title:SetPoint("LEFT", win, "TOPLEFT", 14, -BAND / 2 - 1)
            if type(title.SetJustifyH) == "function" then title:SetJustifyH("LEFT") end
        end
        if o.entry then
            o.entry.title = title
            Skin.TitleFont(title, o.entry)
        else
            Skin.Font(title, "section", C.text)
        end
    end
    local box = win.SearchBox
    if isWidget(box) then
        Parts.EditBox(box)
        Parts.Ink(box.Instructions, "label", C.dim)
    end
    Parts.Dropdown(win.LayoutDropdown)
    Parts.Button(win.UndoButton)
    if isWidget(win.CooldownScroll) then Parts.ScrollBar(win.CooldownScroll.ScrollBar) end
    local gb = win.GroupBuffFilter
    if isWidget(gb) and isWidget(gb.Scroll) then Parts.ScrollBar(gb.Scroll.ScrollBar) end
end

-- A side tab: a quiet plate around the icon, gold for the chosen one (read from Blizzard's own
-- selected texture on every paint). The tab's art is wider than what it shows, so the plate is a
-- box of the tab's height at its left edge.
local function tab(t)
    if not isWidget(t) or not isWidget(t.Icon) then return end
    local o = tabs[t]
    if not o then
        Skin.Hide(t.Background)
        Skin.Hide(t.SelectedTexture)
        local h = type(t.GetHeight) == "function" and t:GetHeight()
        h = ns.IsPlain(h) and type(h) == "number" and h > 8 and h or 44
        local box = t:CreateTexture(nil, "BACKGROUND")
        box:SetPoint("LEFT", t, "LEFT", 1, 0)
        box:SetSize(h + 2, h - 2)
        box:SetAlpha(0)
        o = { box = box }
        Theme:Plate(t, { anchor = box, radius = R.control, fill = C.pitch, alpha = 0.82, ring = C.hairStrong, keepRing = true })
        o.on = Theme:Plate(t, { anchor = box, radius = R.control, fill = C.tint, ring = false, base = 1 })
        o.mark = t:CreateTexture(nil, "OVERLAY")
        o.mark:SetTexture(Theme.bar)
        o.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        o.mark:SetSize(3, 16)
        o.mark:SetPoint("LEFT", box, "LEFT", -1, 0)
        local hl = t.HighlightTexture
        if isWidget(hl) then
            local w = C.pickWash
            hl:SetTexture(Theme.bar)
            hl:SetVertexColor(w[1], w[2], w[3], 1)
            hl:SetAlpha(w[4] or 0.18)
            hl:ClearAllPoints()
            hl:SetAllPoints(box)
        end
        tabs[t] = o
    end
    local chosen = isWidget(t.SelectedTexture) and t.SelectedTexture:IsShown() and true or false
    o.chosen = chosen
    o.on:SetShown(chosen)
    o.mark:SetShown(chosen)
end

-- A category head: Blizzard's bar and its yellow name go (the name's colour is set again on every
-- enter and leave), BoroUI's own label in ash with a hairline and a quiet fold sign stand there.
-- The text is read from Blizzard's font string (a fixed category name), the state from the
-- container Blizzard shows or hides.
local HEAD_ART = { "Left", "Middle", "Right", "HighlightLeft", "HighlightMiddle", "HighlightRight" }
local function head(h, folded)
    if not isWidget(h) or not isWidget(h.Name) then return end
    local o = heads[h]
    if not o then
        for _, key in ipairs(HEAD_ART) do Skin.Hide(h[key]) end
        Skin.Hide(h.Name)
        o = {}
        o.label = Theme:Text(h, Theme.fs.micro, C.dimmer, "labelBold")
        o.label:SetPoint("LEFT", h, "LEFT", 2, 0)
        o.sign = Theme:Text(h, Theme.fs.base, C.dim, "labelBold")
        o.sign:SetPoint("RIGHT", h, "RIGHT", -6, 0)
        o.line = h:CreateTexture(nil, "BORDER")
        o.line:SetTexture(Theme.bar)
        o.line:SetVertexColor(C.hair[1], C.hair[2], C.hair[3], C.hair[4])
        o.line:SetPoint("LEFT", o.label, "RIGHT", 8, 0)
        o.line:SetPoint("RIGHT", o.sign, "LEFT", -8, 0)
        Theme:PixelLine(o.line, true)
        -- Under the pointer: a wash on the engine's own highlight layer, no script.
        o.wash = h:CreateTexture(nil, "HIGHLIGHT")
        o.wash:SetTexture(Theme.bar)
        local w = C.pickWash
        o.wash:SetVertexColor(w[1], w[2], w[3], (w[4] or 0.18) * 0.6)
        o.wash:SetAllPoints(h)
        heads[h] = o
    end
    local text = type(h.Name.GetText) == "function" and h.Name:GetText()
    if ns.IsPlain(text) and type(text) == "string" then
        -- Capitals like the other ash heads, where Lua can make them (string.upper knows ASCII only).
        o.label:SetText(text:find("[\128-\255]") and text or text:upper())
    end
    o.folded = folded and true or false
    o.sign:SetText(folded and "+" or "–")
end

local function rim(f, grow, sub)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, sub)
    t:SetPoint("TOPLEFT", f, "TOPLEFT", -grow, grow)
    t:SetSize(ICON + 2 * grow, ICON + 2 * grow)
    return t
end

-- One item: the icon cropped, in the shape of the cooldown symbols (page "Abklingzeiten"), with
-- their fine rim. The empty slot of a category (Blizzard's atlas) keeps its own coordinates.
local function item(f)
    local tex = f.Icon
    if not isWidget(tex) or type(tex.SetTexCoord) ~= "function" then return end
    local o = ns.Config:Get("cooldowns")
    local d = deco[f]
    if not d then
        d = {}
        deco[f] = d
        if type(f.CreateMaskTexture) == "function" and type(tex.AddMaskTexture) == "function" then
            d.mask = f:CreateMaskTexture()
            d.mask:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
            d.mask:SetSize(ICON, ICON)
            tex:AddMaskTexture(d.mask)
            if isWidget(f.Highlight) and type(f.Highlight.AddMaskTexture) == "function" then f.Highlight:AddMaskTexture(d.mask) end
        end
        d.light = rim(f, 2, 1)
        d.dark = rim(f, 1, 2)
    end
    local atlas = type(tex.GetAtlas) == "function" and tex:GetAtlas()
    d.empty = ns.IsPlain(atlas) and type(atlas) == "string" and atlas ~= ""
    if not d.empty then tex:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP) end
    local shape = o.shape == "round" and SHAPES.round or SHAPES.rounded
    -- The shape's files only when the shape changed: every item is painted again with every click
    -- while the window is open (performance review 03.12.2026). d.shape is BoroUI's own note.
    if d.shape ~= shape then
        d.shape = shape
        if d.mask then d.mask:SetTexture(shape.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") end
        d.light:SetTexture(shape.fill)
        d.dark:SetTexture(shape.fill)
    end
    d.light:SetVertexColor(C.ctlEdge[1], C.ctlEdge[2], C.ctlEdge[3], 0.55)
    d.dark:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 1)
    d.light:SetShown(o.border)
    d.dark:SetShown(o.border)
end

-- Categories and sections are known by the keys of their template; other children of the
-- content (the reorder marker, the scroll padding) are left alone.
local catList, itemList = {}, {}  -- reused (Parts.ChildrenInto): one for each of the two depths
local function content(holder)
    if not isWidget(holder) then return end
    for _, cat in ipairs(Parts.ChildrenInto(catList, holder)) do
        if isWidget(cat) and isWidget(cat.Header) and isWidget(cat.Container) then
            head(cat.Header, not cat.Container:IsShown())
            for _, f in ipairs(Parts.ChildrenInto(itemList, cat.Container)) do
                if isWidget(f) then item(f) end
            end
        end
    end
end

function CS.Paint()
    local win = rawget(_G, "CooldownViewerSettings")
    if not isWidget(win) then return end
    local o = card(win)
    if not o.entry and Skin.RegisterWindow then
        -- Look per window (opacity, ring, title size) from the page "Fenster und Skins".
        o.entry = Skin.RegisterWindow("CooldownSettings", win, o.plate, nil, false)
    end
    chrome(win, o)
    for _, t in ipairs(type(win.TabButtons) == "table" and win.TabButtons or {}) do tab(t) end
    if isWidget(win.CooldownScroll) then content(win.CooldownScroll.Content) end
    local gb = win.GroupBuffFilter
    if isWidget(gb) and isWidget(gb.Scroll) then content(gb.Scroll.Content) end
    Parts.PaintInks()
    -- Blizzard raises the window (toplevel); the card stays at its level, under every child.
    local l = level(win)
    o.frame:SetFrameLevel(l)
    for _, part in ipairs(o.parts) do part:SetFrameLevel(l) end
end

function CS.IsOn() return CS.on == true end
function CS.Card(win) return cards[win] end   -- tests
function CS.Head(h) return heads[h] end
function CS.Deco(f) return deco[f] end
function CS.Tab(t) return tabs[t] end

-- Signals instead of hooks. Blizzard announces its own show, hide and every change of the data
-- (a spell moved, a layout chosen); a click folds a category, switches the tab or drops a spell.
-- Each paints one frame later, at most once per frame, and only while the window is open; closed,
-- nothing listens but Blizzard's three signals.
local watch, pending = ns.Perf.Tag({}, "Skins"), false
local function paint() ns.Debug.Guard("Skin:CooldownSettings", CS.Paint) end
local function now()
    pending = false
    if CS.open then paint() end
end
local function later()
    if pending or not CS.open then return end
    pending = true
    C_Timer.After(0, now)
end
local EVENTS = { "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP", "SPELL_UPDATE_ICON", "SPELLS_CHANGED" }
local function open()
    local was = CS.open
    CS.open = true
    paint()
    later()  -- once more after Blizzard's own OnShow work
    if was then return end
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, watch, later) end
end
local function close()
    CS.open = false
    ns.Events:UnregisterAll(watch)
end

-- The shape of the symbols changed on the page "Abklingzeiten".
function CS.Refresh()
    if CS.on and CS.open then paint() end
end

Skin:Register("CooldownSettings", "Blizzard_CooldownViewer", function()
    local win = rawget(_G, "CooldownViewerSettings")
    if not isWidget(win) then return end
    CS.on = true
    CS.Paint()
    local reg = rawget(_G, "EventRegistry")
    if type(reg) == "table" and type(reg.RegisterCallback) == "function" then
        reg:RegisterCallback("CooldownViewerSettings.OnShow", open, CS)
        reg:RegisterCallback("CooldownViewerSettings.OnHide", close, CS)
        reg:RegisterCallback("CooldownViewerSettings.OnDataChanged", later, CS)
    end
    -- The skin can run late (it waits for the end of combat): the window may be open already.
    if type(win.IsShown) == "function" and win:IsShown() then open() end
end)
