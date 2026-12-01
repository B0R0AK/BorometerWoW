local _, ns = ...

-- Shared pieces for the overhaul of all window skins (wish 30.11.2026: one look, list rows,
-- contrast). Used by Skin.Scan (Skins/Window.lua) on every skinned window:
--   Skin.ScrollBoxRows  rows of Blizzard's ScrollBox lists (friends, reputation, professions,
--                       group finder, mail, collections …): painted row backgrounds off, a
--                       hairline between rows, hover as the pick wash, the selected row as the
--                       gold tint (Glut rule: gold marks the choice). Rows are created and reused
--                       by Blizzard, so this runs from ScrollUtil's initialized-frame callback.
--   Skin.InkGold        Blizzard's gold label ink (GameFontNormal, 1/0.82/0) on static labels
--                       becomes Borometer text ink; gold stays for numbers and the choice.
--   Skin.Slider         sliders as a well with a smoke thumb.
--   Skin.StatusBar      progress bars in windows: frame art off, a dark well, the flat bar
--                       texture; Blizzard's fill colour stays (it carries meaning).
-- Rows get their own once-table: window-specific skins (reputation, stats) style the same rows.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local rows = setmetatable({}, { __mode = "k" })
local boxes = setmetatable({}, { __mode = "k" })

local ROW_ART = { "Background", "BG", "Bg", "Stripe", "BackgroundTexture", "NormalBackground", "Backdrop" }
local ROW_SELECTED = { "SelectedTexture", "Selected", "SelectedHighlight", "SelectedOverlay", "SelectionHighlight", "Selection" }

local function isTexture(r)
    return isWidget(r) and type(r.IsObjectType) == "function" and r:IsObjectType("Texture")
end

local function wash(tex, color)
    tex:SetTexture(Theme.bar)
    tex:SetVertexColor(color[1], color[2], color[3], 1)
    tex:SetAlpha(color[4] or 0.18)
    tex:SetBlendMode("BLEND")
end

local function rowHighlight(row)
    if type(row.GetHighlightTexture) ~= "function" then return end
    local busy = false
    local function own(self)
        if busy then return end
        busy = true
        local h = self:GetHighlightTexture()
        if isTexture(h) then wash(h, C.pickWash) end
        busy = false
    end
    for _, method in ipairs({ "SetHighlightAtlas", "SetHighlightTexture" }) do
        if type(row[method]) == "function" then hooksecurefunc(row, method, own) end
    end
    own(row)
end

function Skin.ListRow(row)
    if not isWidget(row) or rows[row] then return end
    rows[row] = true
    for _, k in ipairs(ROW_ART) do
        if isTexture(row[k]) then row[k]:SetAlpha(0) end
    end
    for _, k in ipairs(ROW_SELECTED) do
        if isTexture(row[k]) then wash(row[k], C.tint) end
    end
    -- No line under every row (design revision 01.12.2026: ruled lists read as a template);
    -- rows are told apart by the hover wash and the rhythm of the type.
    rowHighlight(row)
end

-- Per initialization: Blizzard sets the label ink again each time a row is filled (settings
-- lists: gold labels), so InkGold runs on every fill. Check buttons and the settings controls
-- (dropdowns, steppers) are styled once per row; the settings controls only in lists of
-- Blizzard's settings panel (review 30.11.2026: a recursive walk on every fill of every list).
-- Children are walked with select(), without new tables.
local rowControls = setmetatable({}, { __mode = "k" })
local function refreshRow(row, settings)
    Skin.InkGold(row)
    local n = row:GetNumChildren()
    for i = 1, n do
        local child = select(i, row:GetChildren())
        if isWidget(child) then Skin.InkGold(child) end
    end
    if rowControls[row] then return end
    rowControls[row] = true
    for i = 1, n do
        local child = select(i, row:GetChildren())
        if isWidget(child) and child:IsObjectType("CheckButton") and Skin.CheckButton then
            local w, h = child:GetSize()
            if w and h and w <= 36 and h <= 36 then Skin.CheckButton(child) end
        end
    end
    if settings and Skin.SettingsRowControls then Skin.SettingsRowControls(row) end
end

local function inSettings(f)
    local p, depth = f, 0
    while p and depth < 8 do
        if p == SettingsPanel then return true end
        p = p.GetParent and p:GetParent()
        depth = depth + 1
    end
    return false
end

function Skin.ScrollBoxRows(box)
    if not isWidget(box) or boxes[box] then return end
    if not (ScrollUtil and ScrollUtil.AddInitializedFrameCallback) then return end
    boxes[box] = true
    local settings = SettingsPanel ~= nil and inSettings(box)
    -- Rows that exist already: only when the list has its view (a ScrollBox without one fails
    -- in ForEachFrame, tested 30.11.2026 on the character and bank windows). ForEachFrame hands
    -- the frame first, the initialized callback the owner first.
    if type(box.GetView) == "function" and box:GetView() then
        box:ForEachFrame(function(row)
            ns.Debug.Guard("Skin:ListRow", Skin.ListRow, row)
            ns.Debug.Guard("Skin:ListRow", refreshRow, row, settings)
        end)
    end
    ScrollUtil.AddInitializedFrameCallback(box, function(_, row)
        ns.Debug.Guard("Skin:ListRow", Skin.ListRow, row)
        ns.Debug.Guard("Skin:ListRow", refreshRow, row, settings)
    end, box, false)
end

function Skin.IsScrollBox(f)
    return isWidget(f) and isWidget(f.ScrollTarget) and type(f.ForEachFrame) == "function"
        and type(f.GetView) == "function"
end

-- Gold label ink to text ink, on the frame's own font strings.
local function isBlizzardGold(r, g, b)
    return r and r > 0.95 and g > 0.74 and g < 0.9 and b < 0.15
end

function Skin.InkGold(frame)
    if not isWidget(frame) or type(frame.GetRegions) ~= "function" then return end
    for i = 1, frame:GetNumRegions() do
        local r = select(i, frame:GetRegions())
        if isWidget(r) and type(r.IsObjectType) == "function" and r:IsObjectType("FontString") then
            local cr, cg, cb = r:GetTextColor()
            -- Colours can be secret (a window added with /bm skin add): never compare those.
            if not (issecretvalue and issecretvalue(cr)) and isBlizzardGold(cr, cg, cb) then
                r:SetTextColor(C.text[1], C.text[2], C.text[3])
            end
        end
    end
end

function Skin.Slider(slider)
    if not Skin.Once(slider) then return end
    for _, k in ipairs({ "Left", "Middle", "Right", "Background", "Track" }) do
        if isTexture(slider[k]) then slider[k]:SetAlpha(0) end
    end
    if type(slider.GetBackdrop) == "function" and type(slider.SetBackdrop) == "function" then
        pcall(slider.SetBackdrop, slider, nil)
    end
    Theme:Plate(slider, { radius = Theme.radius.control, fill = C.well, ring = C.hairStrong, inset = 3 })
    local thumb = type(slider.GetThumbTexture) == "function" and slider:GetThumbTexture()
    if isTexture(thumb) then
        -- Atlas thumbs (MinimalSliderTemplate: the bronze diamond) are set again by Blizzard on
        -- enable and disable; a tint survives that, a new texture did not (tested 01.12.2026).
        local atlas = type(thumb.GetAtlas) == "function" and thumb:GetAtlas()
        if atlas then
            Skin.Tint(thumb, C.text, true)  -- the dark thumb colour vanished on the dark track
        else
            thumb:SetTexture(Theme.bar)
            thumb:SetVertexColor(C.thumb[1], C.thumb[2], C.thumb[3], 1)
            thumb:SetSize(10, 16)
        end
    end
end

-- Stepper arrows beside a slider: dim glyphs, bright under the pointer (the hover rule).
function Skin.Steppers(...)
    for i = 1, select("#", ...) do
        local b = select(i, ...)
        if isWidget(b) and Skin.Once(b) then
            for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
                local t = type(b[get]) == "function" and b[get](b)
                if isTexture(t) then Skin.Tint(t, C.dim, true) end
            end
            for _, r in ipairs({ b:GetRegions() }) do
                if isTexture(r) then Skin.Tint(r, C.dim, true) end
            end
            local h = type(b.GetHighlightTexture) == "function" and b:GetHighlightTexture()
            if isTexture(h) then h:SetAlpha(0) end
            b:HookScript("OnEnter", function(self)
                for _, r in ipairs({ self:GetRegions() }) do if isTexture(r) then Skin.Tint(r, C.inkHi, true) end end
            end)
            b:HookScript("OnLeave", function(self)
                for _, r in ipairs({ self:GetRegions() }) do if isTexture(r) then Skin.Tint(r, C.dim, true) end end
            end)
        end
    end
end

local BAR_ART_KEYS = { "Border", "BorderLeft", "BorderRight", "BorderMid", "BorderMiddle", "LeftBorder", "RightBorder",
    "MiddleBorder", "BarBG", "BG", "Background", "BarFrame", "Frame", "Overlay", "ProgressBarFrame" }

function Skin.StatusBar(bar)
    if not Skin.Once(bar) then return end
    for _, k in ipairs(BAR_ART_KEYS) do
        if isTexture(bar[k]) then bar[k]:SetAlpha(0) end
    end
    Theme:Plate(bar, { radius = Theme.radius.control, fill = C.well, ring = C.hairStrong, inset = -1 })
    if type(bar.SetStatusBarTexture) == "function" then
        local r, g, b = bar:GetStatusBarColor()
        bar:SetStatusBarTexture(Theme.bar)
        if r then bar:SetStatusBarColor(r, g, b) end
    end
end
