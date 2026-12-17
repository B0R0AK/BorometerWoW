local _, ns = ...

-- The world map: window, title band, navigation bar, the buttons on the map, a fine edge.
-- Taint: no field, Mixin, hook or script on the map, its children, providers or pins.
-- No state-changing map method is called; layout frames get no child and no region.
-- Painted on EventRegistry signals, quest events and a frame after mouse events while open.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts

local WM = {}
ns.WorldMapSkin = WM

local BAND = 24
local cards = setmetatable({}, { __mode = "k" })  -- WorldMapFrame -> { frame, plate, band, edge, entry }
local moved = setmetatable({}, { __mode = "k" })  -- buttons whose anchor was set once

-- Never touch a protected frame in combat (the map opens there too).
local function free(f)
    return isWidget(f) and not (InCombatLockdown() and type(f.IsProtected) == "function" and f:IsProtected())
end
WM.Free = free

local function level(map)
    local l = type(map.GetFrameLevel) == "function" and map:GetFrameLevel()
    return type(l) == "number" and l or 1
end

local function shown(f)
    return isWidget(f) and f:IsShown() and (f:GetAlpha() or 1) >= 0.05
end

-- Addons that strip the title bar: the card starts at the navigation bar, with no band.
local function simple(map)
    local border = map.BorderFrame
    if not isWidget(border) then return false end
    if not shown(border) then return true end
    local title = border.TitleContainer
    return isWidget(title) and not shown(title)
end

-- The card: plate, title band and the edge of the map. All of it BoroUI's own frames.
local function card(map)
    local o = cards[map]
    if o then return o end
    local f = CreateFrame("Frame", nil, map)
    f:SetAllPoints(map)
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
    o = { frame = f, plate = plate, band = band, parts = { band, inner } }
    -- The map lies let into the card: pitch under it, a hairline and the light edge outside.
    local sc = map.ScrollContainer
    if isWidget(sc) then
        local edge = CreateFrame("Frame", nil, f)
        edge:SetPoint("TOPLEFT", sc, "TOPLEFT", -1, 1)
        edge:SetPoint("BOTTOMRIGHT", sc, "BOTTOMRIGHT", 1, -1)
        Theme:Plate(edge, { fill = C.pitch, ring = C.wellDeep, keepRing = true })
        local lit = edge:CreateTexture(nil, "BORDER")
        lit:SetTexture(Theme.bar)
        local c = C.litEdge
        lit:SetVertexColor(c[1], c[2], c[3], c[4])
        lit:SetPoint("BOTTOMLEFT", edge, "TOPLEFT", 1, 0)
        lit:SetPoint("BOTTOMRIGHT", edge, "TOPRIGHT", -1, 0)
        Theme:PixelLine(lit, true)
        o.edge = edge
        o.parts[#o.parts + 1] = edge
    end
    cards[map] = o
    return o
end

local function fit(map, o)
    local trim = simple(map) and isWidget(map.NavBar)
    if trim ~= o.trim then
        o.trim = trim
        o.frame:ClearAllPoints()
        if trim then
            o.frame:SetPoint("LEFT", map, "LEFT")
            o.frame:SetPoint("RIGHT", map, "RIGHT")
            o.frame:SetPoint("BOTTOM", map, "BOTTOM")
            o.frame:SetPoint("TOP", map.NavBar, "TOP", 0, 2)
        else
            o.frame:SetAllPoints(map)
        end
        o.band:SetShown(not trim)
    end
    -- Blizzard raises the map; the card stays at the map's level, under its children.
    local l = level(map)
    o.frame:SetFrameLevel(l)
    for _, part in ipairs(o.parts) do part:SetFrameLevel(l) end
end

-- Maximize and minimize: Blizzard's red buttons go, a mark from hairlines stays.
local function sizeButton(b, kind)
    if not free(b) or not Skin.Once(b) then return end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
        Skin.Hide(b[get](b))
    end
    Parts.Wash(b:GetHighlightTexture(), 4)
    local ink = C.dim
    local function line(w, h, x, y)
        local t = b:CreateTexture(nil, "OVERLAY")
        t:SetTexture(Theme.bar)
        t:SetVertexColor(ink[1], ink[2], ink[3], 1)
        t:SetSize(w, h)
        t:SetPoint("CENTER", b, "CENTER", x, y)
    end
    if kind == "max" then
        line(10, 1, 0, 4) line(10, 1, 0, -4) line(1, 9, -5, 0) line(1, 9, 5, 0) line(10, 1, 0, 3)
    else
        line(10, 2, 0, -3)
    end
end

-- The round "i": Blizzard's art in a quiet ink, smaller, beside the window buttons.
local function tutorial(b, anchor)
    if not free(b) or not Skin.Once(b) then return end
    Skin.Tint(b.I, C.dim, true)
    Skin.Hide(b.Ring)
    if isWidget(anchor) then
        b:SetScale(0.5)
        b:ClearAllPoints()
        b:SetPoint("RIGHT", anchor, "LEFT", 12, 0)
    end
end

local function border(map, o)
    local b = map.BorderFrame
    if not isWidget(b) then return end
    if Skin.Once(b) then
        for _, key in ipairs({ "NineSlice", "PortraitContainer" }) do Skin.Hide(b[key]) end
        -- Bg is the window's background; the inset line lies above the navigation bar.
        for _, key in ipairs({ "Bg", "TopTileStreaks", "TitleBg", "InsetBorderTop" }) do Skin.Hide(b[key]) end
    end
    local title = isWidget(b.TitleContainer) and b.TitleContainer.TitleText or b.TitleText
    if isWidget(title) and type(title.SetFont) == "function" then
        if Skin.Once(title) and type(title.ClearAllPoints) == "function" then
            title:ClearAllPoints()
            title:SetPoint("LEFT", b, "TOPLEFT", 14, -BAND / 2 - 1)
            if type(title.SetJustifyH) == "function" then title:SetJustifyH("LEFT") end
        end
        o.title = title
        -- Anton for the window's name; coordinates written into the title stay in the text face.
        local text = type(title.GetText) == "function" and title:GetText()
        local long = ns.IsPlain(text) and type(text) == "string" and #text > 28
        if o.entry then
            o.entry.title = title
            o.entry.titleRole = long and "labelBold" or nil
            Skin.TitleFont(title, o.entry)
        else
            Skin.Font(title, long and "labelBold" or "section", long and C.inkSoft or C.text)
        end
    end
    local close = b.CloseButton
    if free(close) and not moved[close] then
        moved[close] = true
        Parts.Close(close)
        -- Away from the corner, like the other windows (Skin.CloseButton).
        local point, rel, relPoint, x, y = close:GetPoint(1)
        if point == "TOPRIGHT" and type(x) == "number" and type(y) == "number" then
            close:SetSize(26, 26)
            close:ClearAllPoints()
            close:SetPoint(point, rel, relPoint, math.min(x, 0) - 6, math.min(y, 0) - 4)
        end
    end
    local mm = b.MaximizeMinimizeFrame or b.MaxMinButtonFrame
    if isWidget(mm) then
        sizeButton(mm.MaximizeButton, "max")
        sizeButton(mm.MinimizeButton, "min")
    end
    tutorial(b.Tutorial, isWidget(mm) and mm or close)
end

-- One crumb: bare text with a "›"; the inks are the button's own font objects.
local function crumb(b)
    if not free(b) or type(b.GetFontString) ~= "function" or not Skin.Once(b) then return end
    Skin.StripTextures(b)
    Skin.Hide(b:GetNormalTexture())
    Skin.Hide(b:GetPushedTexture())
    Parts.Wash(b:GetHighlightTexture(), 3)
    Skin.ButtonFonts(b, "label", "inkSoft", "text", "gold")
    local fs = b:GetFontString()
    if isWidget(fs) then Skin.Font(fs, "label", C.inkSoft) end
    local sep = Theme:Text(b, nil, C.dimmer, "label")
    sep:SetPoint("RIGHT", b, "RIGHT", -2, 0)
    sep:SetText("›")
    local arrow = b.MenuArrowButton
    if isWidget(arrow) then Skin.Tint(arrow.Art, C.dim, true) end
end

local function nav(bar)
    if not free(bar) then return end
    if Skin.Once(bar) then
        Skin.StripTextures(bar)
        if isWidget(bar.overlay) then Skin.StripTextures(bar.overlay) end
        Theme:Plate(bar, { radius = R.nest, fill = C.well, ring = C.hair })
        local over = bar.overflow or bar.overflowButton
        if isWidget(over) and type(over.GetNormalTexture) == "function" then
            Skin.Tint(over:GetNormalTexture(), C.dim, true)
        end
    end
    crumb(bar.home)
    -- Blizzard's own list of crumbs is only read.
    for _, b in ipairs(type(bar.navList) == "table" and bar.navList or {}) do crumb(b) end
end

-- A 32 px button on the map: a quiet pitch plate, the pointer shows as a gold wash.
local function plate(b, inset)
    Theme:Plate(b, { radius = R.control, fill = C.pitch, alpha = 0.82, ring = C.hairStrong, inset = inset, keepRing = true })
    if type(b.GetHighlightTexture) == "function" then Parts.Wash(b:GetHighlightTexture(), inset + 1) end
end

-- Filter / tracking: Blizzard's button art goes, three lines of falling width stay (a filter).
local function tracking(b)
    if not free(b) or not Skin.Once(b) then return end
    for _, key in ipairs({ "Icon", "Border", "Background", "IconOverlay" }) do Skin.Hide(b[key]) end
    plate(b, 4)
    local ink = C.inkSoft
    for i, w in ipairs({ 12, 8, 4 }) do
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetTexture(Theme.bar)
        t:SetVertexColor(ink[1], ink[2], ink[3], 1)
        t:SetSize(w, 2)
        t:SetPoint("CENTER", b, "CENTER", 0, 8 - i * 4)
    end
end

-- Map pin: Blizzard's symbol stays, ring and disc go; the active mark is gold.
local function pin(b)
    if not free(b) or not Skin.Once(b) then return end
    Skin.Hide(b.Border)
    Skin.Hide(b.Background)
    Skin.Tint(b.ActiveTexture, C.gold, true)
    plate(b, 4)
end

-- Quest log open / close at the map's corner.
local function toggle(b, glyph)
    if not free(b) or not Skin.Once(b) then return end
    Skin.StripTextures(b)
    Skin.Hide(b:GetNormalTexture())
    Skin.Hide(b:GetPushedTexture())
    plate(b, 5)
    local fs = Theme:Text(b, 16, C.inkSoft, "labelBold")
    fs:SetPoint("CENTER", 0, 1)
    fs:SetText(glyph)
end

local function buttons(map)
    tracking(map.WorldMapTrackingOptionsButton)
    pin(map.WorldMapTrackingPinButton)
    local side = map.SidePanelToggle
    if isWidget(side) then
        toggle(side.OpenButton, "›")
        toggle(side.CloseButton, "‹")
    end
    -- The floor dropdown has no key; Blizzard's list of overlay frames is only read.
    for _, f in ipairs(type(map.overlayFrames) == "table" and map.overlayFrames or {}) do
        if free(f) and isWidget(f.Arrow) and isWidget(f.Text) and isWidget(f.Background) then Parts.Dropdown(f) end
    end
end

-- UnrealWorld (another addon) builds its own window on the map: two skins there would fight.
function WM.Foreign() return rawget(_G, "UnrealWorldAPI") ~= nil end

function WM.Paint()
    local map = rawget(_G, "WorldMapFrame")
    if not isWidget(map) then return end
    if WM.Foreign() then
        if cards[map] then cards[map].frame:Hide() end
        return
    end
    local o = card(map)
    if not o.entry and Skin.RegisterWindow then
        -- Look per window (opacity, ring, title size) from the page "Blizzard-Fenster".
        o.entry = Skin.RegisterWindow("WorldMap", map, o.plate, nil, false)
    end
    border(map, o)
    nav(map.NavBar)
    buttons(map)
    if WM.QuestLog then WM.QuestLog(map) end
    Parts.PaintInks()
    fit(map, o)
end

function WM.Card(map) return cards[map] end   -- tests
function WM.IsOn() return WM.on == true end

local watch, pending = ns.Perf.Tag({}, "Skins"), false
local function paint() ns.Debug.Guard("Skin:WorldMap", WM.Paint) end
local function now()
    pending = false
    if WM.open then paint() end
end
local function later()
    if pending or not WM.open then return end
    pending = true
    C_Timer.After(0, now)
end
-- Quest events come in bursts: the first of a frame paints at once, then one pass a frame later.
local questStamp
local function quests()
    if not WM.open then return end
    local t = GetTime and GetTime()
    if t == nil or t ~= questStamp then
        questStamp = t
        paint()
    end
    later()
end

local MOUSE = { "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP" }
local QUEST = { "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "SUPER_TRACKING_CHANGED" }
local function open()
    local was = WM.open
    WM.open = true
    paint()
    later()  -- once more after Blizzard's own OnShow work (display state, crumbs, quest rows)
    if was then return end
    for _, e in ipairs(MOUSE) do ns.Events:Register(e, watch, later) end
    for _, e in ipairs(QUEST) do ns.Events:Register(e, watch, quests) end
end
local function close()
    WM.open = false
    ns.Events:UnregisterAll(watch)
end

Skin:Register("WorldMap", "Blizzard_WorldMap", function()
    local map = rawget(_G, "WorldMapFrame")
    if not isWidget(map) then return end
    WM.on = true
    -- Painted when the map opens, not here: by then every addon is loaded (see WM.Foreign).
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("WorldMapOnShow", open, WM)
        EventRegistry:RegisterCallback("WorldMapOnHide", close, WM)
        for _, e in ipairs({ "WorldMapMinimized", "WorldMapMaximized", "MapCanvas.MapSet", "QuestLog.SetDisplayMode" }) do
            EventRegistry:RegisterCallback(e, later, WM)
        end
    end
    -- The skin can run late (it waits for the end of combat): the map may be open already.
    if type(map.IsShown) == "function" and map:IsShown() then open() end
end)
