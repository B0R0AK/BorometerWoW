local _, ns = ...

-- "Better Timeline" (addon folder AbilityTimeline, Jods; wish 02.12.2026 with a frame stack of its
-- settings window). Read from its public source (Jods-GH/AbilityTimeline, v1.0.3 and the commit of
-- 02.12.2026; structure and names only, nothing taken over; the repository has no licence file,
-- so its code and art are "all rights reserved"):
--   * The addon draws everything from a theme of its own (Util/Theme.lua, Util/ThemeApply.lua):
--     palette, text roles, window styles, the looks of timeline, icons and texts. Themes are
--     registered through private.RegisterTheme, a function of the addon's private table (the
--     second value of its files' `...`). No global, no library and no callback hands it out;
--     the themes "ElvUI", "GW2UI" and "EllesmereUI" are files of the addon itself. So BoroUI
--     cannot put a theme "BoroUI" into the addon's choice.
--   * What a player changes on a theme is kept in the addon's profile (theme.modifications).
--     BoroUI does not write there: it is the addon's saved data in a format of its own.
--   * AbilityTimelineSettingsFrame is built on the first open (Templates/AtSettingsWindow.lua):
--     .AtShell (the window's body: Fill, Edge, Wash, Grain, Shadow, ...), .Title, .CloseButton,
--     .Nav (.Buttons[i] with .AtMarker, .Text, .New and the state atSelected), .Details (the help:
--     .Title, .Text, .Notice, .Preview), .Footer (.Background, .AddonName, .GamePad).
--   * Every text of the windows is drawn with one of fifteen font objects the addon makes on
--     first use, AbilityTimelineFont<Role> (ThemeApply.FontObject); a text takes face and colour
--     from its role's object each time the addon draws it (ThemeApply.FontRole).
-- What BoroUI does, without a hook, a field or a script on the addon's frames:
--   * its card under the window (plate, head band, foot strip), the addon's body at alpha 0;
--   * the page list and the help on wells, the chosen page with BoroUI's gold mark;
--   * the role font objects in BoroUI's faces and inks (title and heads in Anton, heads and the
--     "NEW" marks not gold), so texts the addon draws later come out right by themselves;
--   * texts that stand already and the lines beside the heads are inked by a walk.
-- The addon sets all of it again whenever its theme is applied (a theme picked or tried, a theme
-- value changed, a profile change). BoroUI paints again one frame after mouse presses and, while
-- the window is open, looks four times a second whether the addon's faces are back. Closed,
-- nothing runs.
-- A light theme (Papercraft: dark ink on paper) cannot carry BoroUI's light inks; while one is
-- shown BoroUI takes its picture back and leaves the window to the addon.
-- Left to the addon: fields, dropdowns, sliders, switches and buttons (drawn from its palette on
-- every pointer move), the close glyph, its dialogs, and everything shown in the game (timeline,
-- icons, big icons, text highlights): those are combat displays, BoroUI does not touch them.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local PS = ns.PanelSkin

local BT = {}
ns.BetterTimelineSkin = BT
BT.KEY, BT.ADDON, BT.WINDOW = "BetterTimeline", "AbilityTimeline", "AbilityTimelineSettingsFrame"
local FONT = "AbilityTimelineFont"
local HEAD, FOOT, MAX_DEPTH = 34, 30, 12
-- The role whose font object tells whether the addon's theme or BoroUI's faces stand.
local SENTRY = "Control"
-- role -> { face (key of ns.Theme), size (nil: the addon's), ink (nil: the addon's colour stays) }
BT.ROLES = {
    Title = { "display", 17, "text" }, DialogTitle = { "display", 17, "text" },
    Heading = { "display", 15, "text" }, CardTitle = { "display", 15, "text" },
    Control = { "body", nil, "text" }, Button = { "body", nil, "text" },
    TabSelected = { "bodyBold", nil, "text" }, MenuItem = { "body", nil, "text" },
    Label = { "body", nil, "dim" }, Muted = { "body", nil, "dim" }, Tab = { "body", nil, "dim" },
    CardText = { "body", nil, "dim" }, Footer = { "body", nil, "dimmer" },
    -- Dark ink on the accent, red for what cannot be undone: the addon's colours say something.
    ButtonPrimary = { "bodyBold", nil, nil }, ButtonDanger = { "body", nil, nil },
}

local state = { light = false, on = false }
local wells = setmetatable({}, { __mode = "k" })   -- panel -> plate
local marks = setmetatable({}, { __mode = "k" })   -- page button -> { tint, mark }
local specOf = setmetatable({}, { __mode = "k" })  -- font object -> its role's spec

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end
local function is(r, kind) return type(r.IsObjectType) == "function" and r:IsObjectType(kind) end
local function plain(v) return ns.IsPlain(v) and type(v) == "number" end

local function fontOf(role)
    local obj = rawget(_G, FONT .. role)
    if isWidget(obj) and type(obj.GetFont) == "function" and type(obj.SetFont) == "function" then return obj end
end
-- Does the font object carry this face of BoroUI's? The client may hand a path back in another
-- spelling (case, slashes), so the two are compared in one spelling.
local function norm(path) return type(path) == "string" and path:lower():gsub("/", "\\") or nil end
local function hasFace(obj, key) return norm((obj:GetFont())) == norm(Theme[key]) end

-- A theme with dark running text is a light theme.
local function isLight(obj)
    if type(obj.GetTextColor) ~= "function" then return false end
    local r, g, b = obj:GetTextColor()
    if not (plain(r) and plain(g) and plain(b)) then return false end
    return 0.299 * r + 0.587 * g + 0.114 * b < 0.5
end

local function alpha(region, a)
    if isWidget(region) and type(region.SetAlpha) == "function" then region:SetAlpha(a) end
end

-- BoroUI's card: its own frames under the window (a level below, so the addon's texts and
-- controls stay on top).
local function card(win)
    local o = state.card
    if o then return o end
    local f = CreateFrame("Frame", nil, win)
    f:SetAllPoints(win)
    local plate = Theme:Plate(f, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local band = CreateFrame("Frame", nil, f)
    band:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    band:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    band:SetHeight(HEAD)
    band:SetClipsChildren(true)
    local inner = CreateFrame("Frame", nil, band)
    inner:SetAllPoints(f)
    Theme:Plate(inner, { radius = R.surface, fill = C.pitch, alpha = 0.62, ring = false, keepRing = true })
    Theme:Hairline(f, band, "bottom", C.hairStrong)
    local foot = CreateFrame("Frame", nil, f)
    foot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    foot:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    foot:SetHeight(FOOT)
    foot:SetClipsChildren(true)
    local footInner = CreateFrame("Frame", nil, foot)
    footInner:SetAllPoints(f)
    Theme:Plate(footInner, { radius = R.surface, fill = C.pitch, alpha = 0.45, ring = false, keepRing = true })
    local line = Theme:Hairline(f, foot, "bottom", C.hair)
    line:ClearAllPoints()
    line:SetPoint("BOTTOMLEFT", foot, "TOPLEFT")
    line:SetPoint("BOTTOMRIGHT", foot, "TOPRIGHT")
    o = { frame = f, plate = plate, parts = { band, inner, foot, footInner } }
    -- Opacity, ring and title size from the page "Fenster", like every skinned window.
    o.entry = Skin.RegisterWindow(BT.KEY, win, plate, nil, false)
    state.card = o
    return o
end

local function well(panel, deep)
    if not usable(panel) then return end
    alpha(panel.AtFill, state.on and 0 or 1)
    alpha(panel.AtEdge, state.on and 0 or 1)
    local p = wells[panel]
    if not p then
        if not state.on then return end
        p = Theme:Plate(panel, { radius = R.nest, fill = deep and C.wellDeep or C.well, ring = C.hair, keepRing = true })
        wells[panel] = p
    end
    p:SetShown(state.on)
end

-- The chosen page: gold tint and gold mark. The choice is the addon's own state on its button
-- (read, never written); the addon's marker in its accent colour goes.
local function pages(win)
    local nav = win.Nav
    local list = usable(nav) and nav.Buttons
    if type(list) ~= "table" then return end
    for _, b in ipairs(list) do
        if usable(b) then
            local m = marks[b]
            if not m and state.on then
                m = { tint = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = false, inset = 1 }) }
                m.mark = b:CreateTexture(nil, "OVERLAY")
                m.mark:SetTexture(Theme.bar)
                m.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
                m.mark:SetSize(3, 14)
                m.mark:SetPoint("LEFT", b, "LEFT", 0, 0)
                marks[b] = m
            end
            if m then
                local chosen = state.on and b.atSelected == 1
                if m.chosen ~= chosen then
                    m.chosen = chosen
                    m.tint:SetShown(chosen)
                    m.mark:SetShown(chosen)
                end
                alpha(b.AtMarker, state.on and 0 or 1)
            end
        end
    end
end
function BT.Mark(button) return marks[button] end  -- tests

-- The role font objects in BoroUI's faces and inks.
local function fonts()
    for role, spec in pairs(BT.ROLES) do
        local obj = fontOf(role)
        if obj then
            specOf[obj] = spec
            local _, size = obj:GetFont()
            if role == "Title" then
                local look = Skin.LookValue(BT.KEY, "titleSize")
                size = plain(look) and look >= Theme.fs.micro and look or spec[2]
            else
                size = spec[2] or (plain(size) and size > 0 and math.max(size, Theme.fs.micro)) or Theme.fs.sm
            end
            obj:SetFont(Theme[spec[1]], size, Theme:Flags(""))
            local ink = spec[3] and C[spec[3]]
            if ink and type(obj.SetTextColor) == "function" then obj:SetTextColor(ink[1], ink[2], ink[3], 1) end
        end
    end
end

-- Texts that stand already carry the colour the addon gave them when it drew them: each takes
-- the ink of its role. The line beside a head (a frame with .Text and .Line) becomes a hairline.
local function walk(f, depth, keep)
    if not usable(f) or depth > MAX_DEPTH or f == keep.card then return end
    if type(f.GetRegions) == "function" then
        for _, r in ipairs({ f:GetRegions() }) do
            if usable(r) and r ~= keep.notice and is(r, "FontString") and type(r.GetFontObject) == "function" then
                local spec = specOf[r:GetFontObject() or false]
                local ink = spec and spec[3] and C[spec[3]]
                if ink then r:SetTextColor(ink[1], ink[2], ink[3], 1) end
            end
        end
    end
    local line = f.Line
    if depth > 0 and isWidget(f.Text) and usable(line) and is(line, "Texture") then
        local h = C.hairStrong
        line:SetVertexColor(h[1], h[2], h[3], h[4])
    end
    for _, child in ipairs(Parts.Children(f)) do walk(child, depth + 1, keep) end
end

local keep = {}
local function dress(win, on)
    state.on = on
    local o = (on or state.card) and card(win)
    alpha(win.AtShell, on and 0 or 1)
    if o then
        o.frame:SetShown(on)
        local l = type(win.GetFrameLevel) == "function" and win:GetFrameLevel()
        l = math.max(0, (plain(l) and l or 1) - 1)
        o.frame:SetFrameLevel(l)
        for _, part in ipairs(o.parts) do part:SetFrameLevel(l) end
    end
    if usable(win.Footer) then alpha(win.Footer.Background, on and 0 or 1) end
    well(win.Nav, false)
    well(win.Details, true)
    pages(win)
    if not on then return end
    fonts()
    keep.card = o.frame
    keep.notice = usable(win.Details) and win.Details.Notice or nil
    walk(win, 0, keep)
end

function BT.Paint()
    local win = state.win
    if not usable(win) then return end
    local sentry = fontOf(SENTRY)
    -- The addon's own face stands: it has just drawn its theme (or this is the first look).
    if sentry and not hasFace(sentry, BT.ROLES[SENTRY][1]) then state.light = isLight(sentry) end
    dress(win, not state.light)
end

-- Four times a second while the window is open: are the addon's faces back (its theme was
-- applied again without a click, or while a slider is dragged)? Is another page chosen (keys,
-- gamepad)? One font read and a few field reads; the walk only runs when something changed.
local task
local function tick()
    local w = state.watcher
    if not (w and w.open and usable(state.win)) then
        if task then ns.Scheduler:Cancel(task) task = nil end
        return
    end
    local sentry = fontOf(SENTRY)
    if sentry and not hasFace(sentry, BT.ROLES[SENTRY][1]) and not (state.light and isLight(sentry)) then
        return w.Refresh()
    end
    if state.on then pages(state.win) end
end
BT.Tick = tick  -- tests

local function paint()
    BT.Paint()
    if not task and state.watcher and state.watcher.open then
        task = ns.Scheduler:Every(0.25, function() ns.Debug.Guard("Skin:" .. BT.KEY, tick) end, BT)
    end
end

function BT.Adopt(win)
    if state.win or not usable(win) then return end
    state.win = win
    state.watcher = PS.Watcher(BT.KEY, paint)
    state.watcher.Attach(win)
end
function BT.State() return state end  -- tests
function BT.IsOn() return BT.on == true end

-- BoroUI's two faces by name in LibSharedMedia (the library Better Timeline lists its fonts
-- from), so the player can pick them for the timers himself. Nothing is set for him.
local function media()
    local stub = rawget(_G, "LibStub")
    local ok, lsm = pcall(function() return stub and stub("LibSharedMedia-3.0", true) end)
    if not (ok and type(lsm) == "table" and type(lsm.Register) == "function") then return false end
    lsm:Register("font", "BoroUI Text", Theme.bodyBold)
    lsm:Register("font", "BoroUI Anton", Theme.display)
    return true
end

Skin:Register(BT.KEY, BT.ADDON, function()
    BT.on = true
    media()
    Skin.Await(BT.WINDOW, BT.Adopt)
end)
