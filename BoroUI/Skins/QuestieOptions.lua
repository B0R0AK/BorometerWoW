local _, ns = ...

-- Questie's own settings window (wish 02.12.2026, with a frame stack of QuestieStandaloneSettings).
-- Read from Questie 12.16.0 (Modules/Options/QuestieOptionsWindow.lua, QuestieOptionsEngine.lua,
-- QuestieOptionsControls.lua, QuestieOptionsLayout.lua; structure and names only, nothing taken
-- over; Questie's licence: "all rights reserved" when in doubt, newer parts GPLv3):
--   * No AceGUI and no AceConfig: Questie draws the window with an engine of its own from
--     Blizzard's templates. The window is a PortraitFrameTemplate on UIParent, built on its first
--     open (QuestieOptionsEngine:ShowFrame). Its fields: .canvasContainer (one canvas per tab,
--     QuestieOptionsTab_Popup_<key>) and .searchBox (SearchBoxTemplate).
--   * The tabs outside the right edge are frames of Questie with .Background, .Icon, .Mask,
--     .Selected (shown on the chosen one), .Highlight and .button; the one outside the left edge
--     (it opens "My Journey") has no .Selected.
--   * A canvas is built the first time it is shown, spread over several frames, and never again.
--     It keeps its rows in .controls; a row has .itemData.type, .titleFrame, .descriptionFrame,
--     .widget and, by type, .containerFrame, .valueDisplay, .okBtn.
--   * Questie has no skin or theme interface. On every refresh (after each click in the window,
--     and from timers) it colours the texts of every row again (gold or white, grey while a row
--     cannot be used) and sets desaturation and vertex colour on every texture of dropdowns,
--     text boxes and group boxes.
-- What BoroUI does, without a hook, a field or a script on Questie's frames:
--   * the window as a BoroUI card with title band (the portrait goes: it was made for the round
--     ring that reaches over the window's corner, and the title names the addon), the tabs as a
--     rail with gold on the chosen one only, Questie's icons kept;
--   * rows by their type: labels in text ink instead of gold (rows that cannot be used stay
--     dim), heads in Anton, group boxes as wells, check boxes, radio buttons, sliders, dropdowns,
--     text boxes and buttons in BoroUI's picture, the scroll bar slim.
-- Plates never go on a frame whose textures Questie colours again: they lie on a frame of
-- BoroUI's under it. Which state a text has is read from the colour Questie gave it.
-- Painted one frame after mouse presses and, while the window is open, four times a second when
-- something changed (a tab still being built, another tab by search, a refresh without a click).
-- Closed, nothing runs. Left to Questie: the colour swatches, menus of the dropdowns, tooltips,
-- the same pages inside Blizzard's settings panel, map pins. The Journey window: QuestieJourney.lua.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local QO = ns.Perf.Tag({}, "Skins")
ns.QuestieOptionsSkin = QO
QO.KEY, QO.ADDON, QO.WINDOW = "QuestieOptions", "Questie", "QuestieStandaloneSettings"

local state = { count = 0 }
local seen = setmetatable({}, { __mode = "k" })    -- styled once
local hosts = setmetatable({}, { __mode = "k" })   -- Questie's frame -> { frame, plate, ... } of BoroUI's under it
local HEAD_X = 20                                  -- the page head in line with the rows (Questie: 52, beside the portrait)

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end
local function is(r, kind) return type(r.IsObjectType) == "function" and r:IsObjectType(kind) end
local function plain(v) return ns.IsPlain(v) and type(v) == "number" end
local function once(obj)
    if seen[obj] then return false end
    seen[obj] = true
    return true
end
local function get(obj, method)
    local r = type(obj[method]) == "function" and obj[method](obj)
    return usable(r) and r or nil
end

-- The colour Questie gave a text tells its state: "gold" (a label that can be used), "white"
-- (a description or a value), "grey" (the row cannot be used). nil: BoroUI's ink stands.
local function tone(fs)
    if type(fs.GetTextColor) ~= "function" then return end
    local r, g, b = fs:GetTextColor()
    if not (plain(r) and plain(g) and plain(b)) then return end
    if r > 0.95 and g > 0.74 and g < 0.9 and b < 0.15 then return "gold" end
    if r > 0.97 and g > 0.97 and b > 0.97 then return "white" end
    if r > 0.4 and r < 0.75 and math.abs(r - g) < 0.02 and math.abs(g - b) < 0.02 then return "grey" end
end

-- BoroUI's face in the size Questie chose (rows were measured with it), once per text.
local function face(fs, key, size)
    if not once(fs) or type(fs.SetFont) ~= "function" then return end
    local _, own = fs:GetFont()
    size = size or (plain(own) and own > 0 and math.max(own, Theme.fs.micro)) or Theme.fs.sm
    fs:SetFont(Theme[key], size, Theme:Flags(""))
    Theme:ApplyShadow(fs, Theme.outlineShadow or 1, 0.9)
end

-- `inks`: tone -> colour. A tone without an entry keeps Questie's colour.
local function ink(fs, key, inks, size)
    if not usable(fs) or type(fs.SetTextColor) ~= "function" then return end
    face(fs, key, size)
    local c = inks[tone(fs) or false]
    if c then fs:SetTextColor(c[1], c[2], c[3], 1) end
end
local LABEL = { gold = C.text, grey = C.dim }
local NOTE = { white = C.dim, grey = C.dimmer }
local VALUE = { grey = C.dim }  -- a value that can be changed stays bright (white is BoroUI's inkHi)

local function hide(obj, keys)
    for _, key in ipairs(keys) do Skin.Hide(obj[key]) end
end

-- BoroUI's own frame under one of Questie's, for a plate Questie's recolouring cannot reach.
local function host(f, anchor, level)
    local h = hosts[f]
    if h then return h end
    local frame = CreateFrame("Frame", nil, f)
    frame:SetAllPoints(anchor or f)
    if not plain(level) then
        local own = type(f.GetFrameLevel) == "function" and f:GetFrameLevel()
        level = (plain(own) and own or 1) - 1
    end
    frame:SetFrameLevel(math.max(0, level))
    h = { frame = frame }
    hosts[f] = h
    return h
end
function QO.Host(f) return hosts[f] end  -- tests

local function enabled(widget)
    return not (type(widget.IsEnabled) == "function" and widget:IsEnabled() == false)
end

-- One painter per row type (QuestieOptionsControls' CONTROL_TYPES). `w` is the row's widget.
local rows = {}

function rows.checkbox(_, w)
    if not w or type(w.GetCheckedTexture) ~= "function" or not once(w) then return end
    Skin.CheckButton(w)  -- alpha, tints and a box of BoroUI's under the button; no hook
    Skin.Hide(get(w, "GetDisabledTexture"))
    local d = get(w, "GetDisabledCheckedTexture")
    if d then Skin.Tint(d, C.dim, true) end
    Skin.Hide(w.HoverBackground)
    if usable(w.HoverTex) then
        Skin.Tint(w.HoverTex, C.lite, true)
        w.HoverTex:SetAlpha(0.25)
    end
end

-- Questie builds its radio buttons from a check button with round art: ring in smoke, dot in gold.
function rows.radioButton(_, w)
    if not w or not once(w) then return end
    for _, m in ipairs({ "GetNormalTexture", "GetPushedTexture" }) do
        local t = get(w, m)
        if t then Skin.Tint(t, C.dim, true) end
    end
    local dot = get(w, "GetCheckedTexture")
    if dot then Skin.Tint(dot, C.gold, true) end
end

function rows.slider(c, w)
    if not w then return end
    if once(w) then
        Skin.Slider(w)
        hide(w, { "TrackLeft", "TrackMiddle", "TrackRight" })
        -- Questie sets the thumb's desaturation on every refresh; a flat thumb has no colour to
        -- come back.
        local thumb = get(w, "GetThumbTexture")
        if thumb then
            thumb:SetTexture(Theme.bar)
            thumb:SetVertexColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3], 1)
            thumb:SetSize(8, 16)
        end
    end
    ink(w.Text, "body", LABEL)
    for _, key in ipairs({ "Low", "High" }) do
        local fs = w[key]
        if usable(fs) and type(fs.SetTextColor) == "function" then
            face(fs, "body")
            fs:SetTextColor(C.dimmer[1], C.dimmer[2], C.dimmer[3], 1)
        end
    end
    ink(c.valueDisplay, "bodyBold", VALUE)
end

function rows.dropdown(_, w)
    if not w then return end
    if once(w) then
        local h = host(w)
        h.plate = Theme:Plate(h.frame, { radius = R.control, fill = C.well, ring = C.hairStrong, keepRing = true })
        Skin.Hide(w.Background)
        -- Questie sets the arrow's colour again on every refresh; BoroUI draws its own.
        Skin.Hide(w.Arrow)
        if ns.UI and ns.UI.Chevron then
            h.arrow = ns.UI.Chevron(h.frame, 9)
            h.arrow:SetPoint("RIGHT", h.frame, "RIGHT", -9, 0)
            h.arrow:SetOpen(true)
        end
    end
    Skin.Font(w.Text, "label", enabled(w) and C.inkSoft or C.dim)
end
rows.fontDropdown = rows.dropdown

-- A section head with Questie's line beside it.
function rows.divider(c)
    local fs = c.titleFrame
    if not usable(fs) then return end
    ink(fs, "display", LABEL, Theme.roles.headline[2])
    local wrapper = type(fs.GetParent) == "function" and fs:GetParent()
    if not usable(wrapper) or not once(wrapper) or type(wrapper.GetRegions) ~= "function" then return end
    for _, r in ipairs({ wrapper:GetRegions() }) do
        if usable(r) and is(r, "Texture") then Skin.Tint(r, C.hairStrong, true) end
    end
end

-- A group box: Blizzard's tooltip frame goes, a well of BoroUI's lies where it was.
function rows.container(c)
    local box = c.containerFrame
    if usable(box) and once(box) then
        local h = host(c, box, type(box.GetFrameLevel) == "function" and box:GetFrameLevel() or nil)
        h.plate = Theme:Plate(h.frame, { radius = R.nest, fill = C.well, ring = C.hair, keepRing = true })
        box:SetAlpha(0)
    end
    ink(c.titleFrame, "bodyBold", LABEL)
end

-- Questie's button changes the colour of its text on every pointer move and shows one of three
-- sets of red art. BoroUI shows the same words on a plate of its own; the click stays Questie's.
function rows.button(_, w)
    if not w or type(w.GetText) ~= "function" then return end
    local h = host(w)
    if once(w) then
        if type(w.GetRegions) == "function" then
            for _, r in ipairs({ w:GetRegions() }) do
                if usable(r) then r:SetAlpha(0) end
            end
        end
        h.plate = Theme:Plate(h.frame, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true })
        h.label = Theme:Text(h.frame, nil, C.text, "label")
        h.label:SetPoint("CENTER", h.frame, "CENTER", 0, 0)
        h.label:SetWordWrap(true)
        local hl = get(w, "GetHighlightTexture")
        if hl then
            Parts.Wash(hl, 1)
            hl:SetAlpha(0.32)
        end
    end
    local width = type(w.GetWidth) == "function" and w:GetWidth()
    if plain(width) and width > 24 then h.label:SetWidth(width - 16) end
    local text = w:GetText()
    if ns.IsPlain(text) and type(text) == "string" and text ~= h.text then
        h.text = text
        h.label:SetText(text)
    end
    local c = enabled(w) and C.text or C.dim
    h.label:SetTextColor(c[1], c[2], c[3], 1)
end

function rows.soundButton(_, w)
    if w then CS.Glyph(w) end
end

function rows.textbox(c, w)
    if w and once(w) then
        local h = host(w)
        h.plate = Theme:Plate(h.frame, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, inset = -2,
            keepRing = true })
        hide(w, { "Left", "Middle", "Mid", "Right" })
    end
    if usable(c.okBtn) then CS.Button(c.okBtn) end
end

local function row(c)
    if not usable(c) then return end
    local item = c.itemData
    local kind = type(item) == "table" and item.type
    local w = usable(c.widget) and c.widget or nil
    local paint = type(kind) == "string" and rows[kind]
    if paint then paint(c, w) end
    if kind ~= "divider" and kind ~= "container" then ink(c.titleFrame, "body", LABEL) end
    ink(c.descriptionFrame, "body", NOTE)
end

-- The page head ("General Options"), the line under it and the scroll bar.
local function head(fs)
    if once(fs) and type(fs.GetPoint) == "function" then
        local point, rel, relPoint, x, y = fs:GetPoint(1)
        if point == "TOPLEFT" and plain(x) and plain(y) and x > HEAD_X then
            fs:SetPoint(point, rel, relPoint, HEAD_X, y)
        end
    end
    Skin.Font(fs, "section", C.text)
end

local function canvasOf(win)
    local holder = win.canvasContainer
    if not usable(holder) then return end
    for _, c in ipairs(Parts.Children(holder)) do
        if usable(c) and type(c.controls) == "table" and type(c.IsShown) == "function" and c:IsShown() then return c end
    end
end

local function canvas(c)
    local content = c.content
    if usable(content) then
        if type(content.GetRegions) == "function" then
            for _, r in ipairs({ content:GetRegions() }) do
                if usable(r) then
                    if is(r, "FontString") then head(r)
                    elseif is(r, "Texture") and once(r) then Skin.Tint(r, C.hairStrong, true) end
                end
            end
        end
        for _, kid in ipairs(Parts.Children(content)) do
            if usable(kid) and isWidget(kid.Track) and isWidget(kid.Back) then Parts.ScrollBar(kid) end
        end
    end
    for _, c2 in ipairs(c.controls) do row(c2) end
end

-- The rail: Questie's tabs are built like Blizzard's large side tabs under other field names.
local function tabs(win)
    for _, t in ipairs(Parts.Children(win)) do
        if usable(t) and isWidget(t.Icon) and isWidget(t.button) and isWidget(t.Background) then
            if once(t) then
                Skin.Hide(t.Selected)
                if CS.IsTexture(t.Highlight) then Parts.Wash(t.Highlight, 3) end
            end
            local sel = t.Selected
            CS.SideTab(t, isWidget(sel) and type(sel.IsShown) == "function" and sel:IsShown() and true or false)
        end
    end
end

local function search(box)
    if not usable(box) then return end
    if once(box) then
        hide(box, { "Left", "Middle", "Mid", "Right" })
        Theme:Plate(box, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, inset = -2, keepRing = true })
        Skin.Tint(box.searchIcon, C.dim, true)
    end
    Skin.Font(box, "label", C.text)
    Skin.Font(box.Instructions, "label", C.dim)
end

function QO.Paint()
    local win = state.win
    if not usable(win) then return end
    CS.Window(win, QO.KEY)
    tabs(win)
    search(win.searchBox)
    local c = canvasOf(win)
    state.canvas, state.count = c, c and #c.controls or 0
    if c then canvas(c) end
end

-- Has Questie coloured its rows again? The first row with a label tells.
local function redrawn(c)
    for _, ctl in ipairs(c.controls) do
        local fs = usable(ctl) and ctl.titleFrame
        if usable(fs) then return tone(fs) ~= nil end
    end
    return false
end

-- Four times a second while the window is open: a tab still being built, another tab chosen
-- without a click (the search), a refresh from a timer. A few reads; the pass over the rows only
-- runs when something changed.
local task
local function stop()
    if task then ns.Scheduler:Cancel(task) task = nil end
    ns.Events:UnregisterAll(QO)
end
local function tick()
    local w = state.watcher
    if not (w and w.open and usable(state.win)) then return stop() end
    local c = canvasOf(state.win)
    if c ~= state.canvas or (c and (#c.controls ~= state.count or redrawn(c))) then return w.Refresh() end
    tabs(state.win)
end
QO.Tick = tick  -- tests

local function open()
    state.watcher.Open()
    if task then return end
    local label = "Skin:" .. QO.KEY
    task = ns.Scheduler:Every(0.25, function() ns.Debug.Guard(label, tick) end, QO)
    -- Questie colours its rows inside the click; where the client sends the mouse release after
    -- it, this pass leaves no frame in Questie's colours (the watcher paints one frame later).
    ns.Events:Register("GLOBAL_MOUSE_UP", QO, function() state.watcher.Refresh() end)
end
local function close()
    state.watcher.Close()
    stop()
end

function QO.Adopt(win)
    if state.win or not usable(win) then return end
    state.win = win
    state.watcher = PS.Watcher(QO.KEY, QO.Paint)
    CS.Probe(win, open, close)
    if type(win.IsShown) == "function" and win:IsShown() then open() end
end
function QO.State() return state end  -- tests
function QO.IsOn() return QO.on == true end

Skin:Register(QO.KEY, QO.ADDON, function()
    QO.on = true
    Skin.Await(QO.WINDOW, QO.Adopt)
end)
