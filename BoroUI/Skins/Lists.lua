local _, ns = ...

-- Shared pieces of the window skins: ScrollBox rows, gold label ink, sliders, status bars.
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

-- A faint band on every second row of a list, so the eye stays in its line.
-- Blizzard numbers the rows of a ScrollBox (its scrolling list); cells of a grid are left alone.
local bands = setmetatable({}, { __mode = "k" })
function Skin.RowBand(row)
    if not isWidget(row) or type(row.GetOrderIndex) ~= "function" or type(row.CreateTexture) ~= "function" then return end
    local i, w, h = row:GetOrderIndex(), row:GetWidth(), row:GetHeight()
    if type(i) ~= "number" or type(w) ~= "number" or type(h) ~= "number" or w < h * 3 then return end
    local band = bands[row]
    if not band then
        band = row:CreateTexture(nil, "BACKGROUND", nil, -8)
        band:SetTexture(Theme.bar)
        band:SetVertexColor(1, 1, 1, 0.035)
        band:SetAllPoints(row)
        bands[row] = band
    end
    band:SetShown(i % 2 == 0)
end
function Skin.RowBandOf(row) return bands[row] end  -- tests

-- The chosen row: a gold stroke at its left edge. Call it on every paint:
-- it reads whether Blizzard's selection texture shows, nothing of Blizzard's is hooked.
local marks = setmetatable({}, { __mode = "k" })
function Skin.PickMark(row, sel)
    if not isTexture(sel) or not isWidget(row) or type(row.CreateTexture) ~= "function" then return end
    local mark = marks[sel]
    if not mark then
        mark = row:CreateTexture(nil, "ARTWORK")
        mark:SetTexture(Theme.bar)
        mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        mark:SetWidth(3)
        mark:SetPoint("TOPLEFT", sel, "TOPLEFT")
        mark:SetPoint("BOTTOMLEFT", sel, "BOTTOMLEFT")
        marks[sel] = mark
    end
    mark:SetShown(sel:IsShown() and true or false)
end
function Skin.PickMarkOf(sel) return marks[sel] end  -- tests

function Skin.ListRow(row)
    if not isWidget(row) or rows[row] then return end
    rows[row] = true
    for _, k in ipairs(ROW_ART) do
        if isTexture(row[k]) then row[k]:SetAlpha(0) end
    end
    for _, k in ipairs(ROW_SELECTED) do
        if isTexture(row[k]) then wash(row[k], C.tint) end
    end
    -- No line under the rows; the hover wash tells them apart.
    rowHighlight(row)
end

-- Per fill: InkGold again (Blizzard resets the ink); controls are styled once per row.
local rowControls = setmetatable({}, { __mode = "k" })
local kids = {}
local function refreshRow(row, settings)
    Skin.InkGold(row)
    if not settings then Skin.RowBand(row) end
    -- One call for all children: select(i, row:GetChildren()) in a loop asks for the whole list every time.
    local n = Skin.Collect(kids, row:GetChildren())
    for i = 1, n do
        if isWidget(kids[i]) then Skin.InkGold(kids[i]) end
    end
    if rowControls[row] then return end
    rowControls[row] = true
    for i = 1, n do
        local child = kids[i]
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
    -- Rows that exist already: only when the list has its view (ForEachFrame fails without).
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

local inkRegions = {}
function Skin.InkGold(frame)
    if not isWidget(frame) or type(frame.GetRegions) ~= "function" then return end
    local n = Skin.Collect(inkRegions, frame:GetRegions())
    for i = 1, n do
        local r = inkRegions[i]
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
        -- Blizzard sets atlas thumbs again on enable and disable; a tint survives that.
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

-- The lane: a progress bar with text in it. A well under a flat fill, in `tone` (a theme colour)
-- or, without one, in Blizzard's own colour (it can carry meaning, like standing).
function Skin.Lane(bar, tone)
    Theme:Plate(bar, { radius = Theme.radius.control, fill = C.well, ring = C.hairStrong, inset = -1 })
    if type(bar.SetStatusBarTexture) ~= "function" then return end
    local r, g, b
    if tone then r, g, b = tone[1], tone[2], tone[3] else r, g, b = bar:GetStatusBarColor() end
    bar:SetStatusBarTexture(Theme.bar)
    if r then bar:SetStatusBarColor(r, g, b) end
end

-- The trace: the 2 px track of a progress line in a list or a head. The caller places it.
Skin.TRACE = 2
function Skin.Trace(owner)
    local track = owner:CreateTexture(nil, "BACKGROUND")
    track:SetTexture(Theme.bar)
    local c = C.hairStrong
    track:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    track:SetHeight(Skin.TRACE)
    return track
end

function Skin.StatusBar(bar)
    if not Skin.Once(bar) then return end
    for _, k in ipairs(BAR_ART_KEYS) do
        if isTexture(bar[k]) then bar[k]:SetAlpha(0) end
    end
    Skin.Lane(bar)
end
