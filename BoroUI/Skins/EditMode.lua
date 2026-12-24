local _, ns = ...

-- Blizzard's Edit Mode window, the system dialog and the layout dialogs.
-- Taint: no field, no hooksecurefunc, no HookScript, no region or child on a layout frame.
-- Only widget calls for the look; per-frame state lives in weak tables.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local EM = {}
ns.EditModeSkin = EM

local cards = setmetatable({}, { __mode = "k" })  -- Blizzard's window -> BoroUI's card frame
local inks = setmetatable({}, { __mode = "k" })   -- font string -> { role, colour, button }

-- A text in BoroUI's type. `button`: the control the text belongs to; disabled, it reads dim.
local function ink(fs, role, color, button)
    if not isWidget(fs) or type(fs.SetFont) ~= "function" then return end
    inks[fs] = inks[fs] or {}
    local e = inks[fs]
    -- Another role or colour: painted by the next pass, on screen or not.
    if e.role ~= role or e.color ~= color or e.button ~= button then e.done = nil end
    e.role, e.color, e.button = role, color, button
end

-- Paints the registered texts; a painted text that is not on screen is skipped.
local function paintInks()
    for fs, e in pairs(inks) do
        if not e.done or type(fs.IsVisible) ~= "function" or fs:IsVisible() then
            local b = e.button
            local off = b and type(b.IsEnabled) == "function" and b:IsEnabled() == false
            Skin.Font(fs, e.role, off and C.dim or e.color)
            e.done = true
        end
    end
end

local function level(win)
    local l = type(win.GetFrameLevel) == "function" and win:GetFrameLevel()
    return math.max(0, (type(l) == "number" and l or 1) - 1)
end

-- The card: BoroUI's plate one frame level below the window. `band`: title band height or nil.
local function card(win, band)
    local host = win.Border
    if not isWidget(host) or not Skin.Once(win) then return end
    Skin.StripTextures(host)  -- nine-slice pieces and Bg; the frame itself stays (it carries the card)
    Skin.Hide(host.Bg)
    local f = CreateFrame("Frame", nil, host)
    f:SetAllPoints(win)
    f:SetFrameLevel(level(win))
    Theme:Plate(f, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    if band then
        local clip = CreateFrame("Frame", nil, f)
        clip:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        clip:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
        clip:SetHeight(band)
        clip:SetFrameLevel(level(win))
        f.parts = { clip }
        f.head = Theme:Band(clip, f, band)
    end
    cards[win] = f
end

local function wash(tex, inset)
    if not isWidget(tex) then return end
    local w = C.pickWash
    tex:SetTexture(Theme.bar)
    tex:SetTexCoord(0, 1, 0, 1)
    tex:SetVertexColor(w[1], w[2], w[3], 1)
    tex:SetAlpha(w[4] or 0.18)
    tex:SetBlendMode("BLEND")
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", inset, -inset)
    tex:SetPoint("BOTTOMRIGHT", -inset, inset)
end

-- UIPanelButtonTemplate. `hot`: the window's one gold button, gold only while enabled.
local function button(b, hot)
    if not isWidget(b) or not Skin.Once(b) then return end
    Skin.ButtonPlate(b)
    local h = b:GetHighlightTexture()
    if hot and type(b.SetNormalTexture) == "function" then
        -- Under the pointer the gold gets lighter.
        if isWidget(h) then
            h:SetTexture(Theme.bar)
            h:SetTexCoord(0, 1, 0, 1)
            h:SetVertexColor(1, 1, 1, 1)
            h:SetAlpha(0.24)
            h:SetBlendMode("ADD")
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", 1, -1)
            h:SetPoint("BOTTOMRIGHT", -1, 1)
        end
        b:SetNormalTexture(Theme.bar)
        local n = b:GetNormalTexture()
        if isWidget(n) then
            -- Theme:Plate shapes the texture it is handed (corners, gradient, global look).
            Theme:Plate({ CreateTexture = function() return n end },
                { anchor = b, radius = R.control, grad = Theme.grad.hot, ring = false })
        end
        b:SetDisabledTexture(Theme.bar)
        local d = b:GetDisabledTexture()
        if isWidget(d) then d:SetAlpha(0) end
        Skin.ButtonFonts(b, "labelBold", "inkOnGold", "inkOnGold", "dim")
    else
        Skin.Veil(h, 1)
        Skin.ButtonFonts(b, "label", "text", "lite", "dim")
    end
end

-- UIPanelCloseButton: the quiet "×" of every window, without a hook.
local function close(b)
    if isWidget(b) then Skin.CloseGlyph(b) end
end

-- The round "i" (MainHelpPlateButton): Blizzard's art in BoroUI's inks, where it is.
local function tutorial(b)
    if not isWidget(b) or not Skin.Once(b) then return end
    Skin.Tint(b.I, C.inkSoft, true)
    Skin.Tint(b.Ring, C.dim, true)
end

-- A check row (EditModeCheckButtonTemplate, EditModeSettingCheckboxTemplate): Button and Label.
local function check(f)
    if not isWidget(f) then return end
    local b = f.Button
    if isWidget(b) and type(b.GetCheckedTexture) == "function" then
        Skin.CheckButton(b)  -- alpha, tints and a box of BoroUI under the button; no hook
        local d = type(b.GetDisabledCheckedTexture) == "function" and b:GetDisabledCheckedTexture()
        if isWidget(d) then Skin.Tint(d, C.dim, true) end
    end
    ink(f.Label, "label", C.text, isWidget(b) and b or nil)
end

local function dropdown(dd)
    if not isWidget(dd) then return end
    Skin.Dropdown(dd, true)
    ink(dd.Text, "label", C.inkSoft, dd)
end

-- MinimalSliderWithSteppersTemplate: Slider, Back, Forward and the texts around it.
local function slider(g)
    if not isWidget(g) then return end
    if isWidget(g.Slider) then Skin.Slider(g.Slider) end
    for _, key in ipairs({ "Back", "Forward" }) do
        local b = g[key]
        if isWidget(b) and Skin.Once(b) then
            for _, r in ipairs({ b:GetRegions() }) do
                if isWidget(r) and r:IsObjectType("Texture") then Skin.Tint(r, C.dim, true) end
            end
        end
    end
    ink(g.RightText, "label", C.inkHi)
    for _, key in ipairs({ "LeftText", "TopText", "MinText", "MaxText" }) do ink(g[key], "label", C.dim) end
end

local function editBox(box)
    if not isWidget(box) then return end
    Skin.EditBox(box, true)
    ink(box, "label", C.text)
end

local function scrollBar(bar)
    if isWidget(bar) then Skin.ScrollBar(bar, true) end
end

-- A frame's children as a new list.
local function packChildren(f) return { f:GetChildren() } end
local function children(f)
    if not isWidget(f) or type(f.GetChildren) ~= "function" then return {} end
    local ok, list = pcall(packChildren, f)
    return ok and list or {}
end

-- The same into a list the caller reuses. Do not refill a list while looping over it.
local function collectChildren(t, f) return Skin.Collect(t, f:GetChildren()) end
local function childrenInto(t, f)
    if not isWidget(f) or type(f.GetChildren) ~= "function" or not pcall(collectChildren, t, f) then
        Skin.Collect(t)
    end
    return t
end

-- "Expand options": the list frame, its check rows, the heads and the expander line.
local function account(a)
    if not isWidget(a) then return end
    local sc = a.SettingsContainer
    if isWidget(sc) then
        Skin.Hide(sc.BorderArt)
        scrollBar(sc.ScrollBar)
        local adv = isWidget(sc.ScrollChild) and sc.ScrollChild.AdvancedOptionsContainer
        for _, key in ipairs({ "FramesTitle", "CombatTitle", "MiscTitle" }) do
            local t = isWidget(adv) and adv[key]
            if isWidget(t) then ink(t.Title, "labelBold", C.text) end
        end
    end
    if type(a.settingsCheckButtons) == "table" then
        for _, row in pairs(a.settingsCheckButtons) do check(row) end
    end
    local ex = a.Expander
    if isWidget(ex) then
        if isWidget(ex.Divider) and Skin.Once(ex.Divider) then
            Skin.Tint(ex.Divider, C.dim, true)
            ex.Divider:SetAlpha(0.5)
        end
        ink(ex.Label, "label", C.inkSoft)
    end
end

-- The hookless helpers, shared with other skins under the same taint limit. The controls are
-- Skins/Common.lua's own, called without their hooks, so both look the same.
EM.Parts = { Ink = ink, PaintInks = paintInks, Wash = wash, Button = button, Close = close,
    Dropdown = dropdown, EditBox = editBox, ScrollBar = scrollBar, Children = children,
    ChildrenInto = childrenInto }

local function manager(m)
    card(m, 40)
    ink(m.Title, "section", C.text)
    ink(m.LayoutLabel, "label", C.dim)
    close(m.CloseButton)
    tutorial(m.Tutorial)
    dropdown(m.LayoutDropdown)
    check(m.ShowGridCheckButton)
    check(m.EnableSnapCheckButton)
    check(m.EnableAdvancedOptionsCheckButton)
    if isWidget(m.GridSpacingSlider) then slider(m.GridSpacingSlider.Slider) end
    button(m.SaveChangesButton, true)
    button(m.RevertAllChangesButton)
    account(m.AccountSettings)
end

-- The dialog beside a selected system; its pooled rows are looked at on every paint.
local function systemDialog(d)
    if not isWidget(d) then return end
    card(d, 40)
    ink(d.Title, "section", C.text)
    close(d.CloseButton)
    for _, row in ipairs(children(d.Settings)) do
        if isWidget(row.Dropdown) then
            dropdown(row.Dropdown)
            ink(row.Label, "label", C.text)
        elseif isWidget(row.Slider) then
            slider(row.Slider)
            ink(row.Label, "label", C.text)
        elseif isWidget(row.Button) then
            check(row)
        end
    end
    local bs = d.Buttons
    if isWidget(bs) then
        if isWidget(bs.Divider) and Skin.Once(bs.Divider) then
            Skin.Tint(bs.Divider, C.dim, true)
            bs.Divider:SetAlpha(0.5)
        end
        for _, b in ipairs(children(bs)) do
            if isWidget(b.Left) and isWidget(b.Right) then button(b) end
        end
    end
end

-- The layout dialogs; the accepting button is the hot one.
local function layoutDialog(d)
    if not isWidget(d) then return end
    card(d)
    ink(d.Title, "body", C.text)
    ink(d.EditBoxLabel, "label", C.dim)
    ink(d.NameEditBoxLabel, "label", C.dim)
    editBox(d.LayoutNameEditBox)
    check(d.CharacterSpecificLayoutCheckButton)
    local box = d.ImportBox
    if isWidget(box) then
        if Skin.Once(box) then
            Skin.StripTextures(box)
            Theme:Plate(box, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, inset = -4, keepRing = true })
        end
        scrollBar(box.ScrollBar)
        ink(box.EditBox, "label", C.text)
    end
    button(d.AcceptButton, true)
    button(d.SaveAndProceedButton, true)
    button(d.ProceedButton)
    button(d.CancelButton)
end

local LAYOUT_DIALOGS = { "EditModeLayoutDialog", "EditModeImportLayoutDialog", "EditModeUnsavedChangesDialog",
    "EditModeImportLayoutLinkDialog" }

function EM.Paint()
    local m = rawget(_G, "EditModeManagerFrame")
    if isWidget(m) then manager(m) end
    systemDialog(rawget(_G, "EditModeSystemSettingsDialog"))
    for _, name in ipairs(LAYOUT_DIALOGS) do layoutDialog(rawget(_G, name)) end
    paintInks()
    -- Blizzard raises its dialogs; the card stays one level below its window.
    for win, f in pairs(cards) do
        local l = level(win)
        f:SetFrameLevel(l)
        for _, part in ipairs(f.parts or {}) do part:SetFrameLevel(l) end
    end
end

function EM.Card(win) return cards[win] end   -- tests
function EM.IsOn() return EM.on == true end

local watch, pending = ns.Perf.Tag({}, "Skins"), false
local function paint() ns.Debug.Guard("Skin:EditMode", EM.Paint) end
local function now()
    pending = false
    if EM.open then paint() end
end
local function later()
    if pending then return end
    pending = true
    C_Timer.After(0, now)
end
local function enter()
    EM.open = true
    paint()
    later()  -- once more after the OnShow scripts of Blizzard's rows (SetFontObject) have run
    ns.Events:Register("GLOBAL_MOUSE_DOWN", watch, later)
    ns.Events:Register("GLOBAL_MOUSE_UP", watch, later)
end
local function exit()
    EM.open = false
    ns.Events:Unregister("GLOBAL_MOUSE_DOWN", watch)
    ns.Events:Unregister("GLOBAL_MOUSE_UP", watch)
end

Skin:Register("EditMode", "Blizzard_EditMode", function()
    local m = rawget(_G, "EditModeManagerFrame")
    if not isWidget(m) then return end
    EM.on = true
    EM.Paint()
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Enter", enter, EM)
        EventRegistry:RegisterCallback("EditMode.Exit", exit, EM)
    end
    -- The skin can run late (it waits for the end of combat): Edit Mode may be open already.
    if type(m.IsShown) == "function" and m:IsShown() then enter() end
end)
