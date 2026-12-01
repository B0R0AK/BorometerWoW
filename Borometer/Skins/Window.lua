local _, ns = ...

-- Generic window skin. Almost every Blizzard window in Forever (1.60.1) is built from a handful of
-- templates: PortraitFrameTemplate / ButtonFrameTemplate (NineSlice, Bg, Portrait, Inset),
-- PortraitFrameFlatTemplate, BasicFrameTemplate (corner textures), DefaultPanelTemplate and
-- dialogs (Border/BG). Skin.Window hides that art, lays a Borometer card under it (DESIGN.md:
-- 11px radius, lift-1 gradient, gold light edge, cast shadow, cool hairline ring) and then walks the
-- window's children once to restyle the controls it recognises by their template keys.
-- Controls created later from pools (list rows) are not reached; dedicated skins handle those.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

-- Art regions and frames by key. Frame-level art only, content keys are never on this list.
local ART_FRAMES = { "NineSlice", "Border", "PortraitContainer" }
local ART_KEYS = { "Bg", "TopTileStreaks", "TitleBg", "InsetBg",
    "TopLeftCorner", "TopRightCorner", "TopBorder", "BotLeftCorner", "BotRightCorner",
    "BottomBorder", "LeftBorder", "RightBorder", "InsetBorderTopLeft", "InsetBorderTopRight",
    "InsetBorderBottomLeft", "InsetBorderBottomRight", "InsetBorderTop", "InsetBorderBottom",
    "InsetBorderLeft", "InsetBorderRight" }
local CLOSE_KEYS = { "CloseButton", "ClosePanelButton" }
local MAX_DEPTH = 4

-- Head of a window (DESIGN.md, Kopfzeile eines Bereichs): the title in Anton 17 on the card's
-- lighter top, separated from the content by a hairline. No colored strip, no amber line: gold
-- belongs to numbers and the active choice.
-- The title band (design revision 01.12.2026, DESIGN.md titlebar: pitch, the darkest step):
-- a clipping frame of the band's height holds a plate of the window's full size and radius, so
-- the top corners follow the window and the foot is straight. It sits at the window's own frame
-- level, under the title container and buttons.
local function headLine(frame, height)
    local spacer = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
    spacer:SetPoint("TOPLEFT", 1, -1)
    spacer:SetPoint("TOPRIGHT", -1, -1)
    spacer:SetHeight(height)
    spacer:SetAlpha(0)
    local band = CreateFrame("Frame", nil, frame)
    band:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    band:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    band:SetHeight(height + 1)
    band:SetClipsChildren(true)
    band:SetFrameLevel(frame:GetFrameLevel())
    local inner = CreateFrame("Frame", nil, band)
    inner:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    inner:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    Theme:Plate(inner, { radius = Theme.radius.surface, fill = C.pitch, alpha = 0.62, ring = false, keepRing = true })
    Theme:Hairline(frame, spacer, "bottom", C.hairStrong)
end

local function has(obj, key) return isWidget(obj[key]) end

-- Recognises one control by its template keys. Returns true for leaf controls (no descent).
local function skinControl(child)
    -- Added for the overhaul (30.11.2026): list rows, sliders, progress bars. The walk stops at
    -- a ScrollBox: its rows come and go, the row callback styles them (and window skins such as
    -- reputation style their own rows without a second plate).
    if Skin.IsScrollBox(child) then
        Skin.ScrollBoxRows(child)
        return true
    end
    if child:IsObjectType("Slider") then
        Skin.Slider(child)
        return true
    end
    if child:IsObjectType("StatusBar") and not child.bmOwn then
        Skin.StatusBar(child)
        return false
    end
    -- ScrollBar with arrows, and the MinimalScrollBar (track with a thumb, no arrows).
    if has(child, "Track") and (has(child, "Back") or has(child, "Forward") or has(child.Track, "Thumb")) then
        Skin.ScrollBar(child)
        return true
    end
    -- Added 30.11.2026: dropdowns of the menu system, check buttons, item buttons.
    -- DropdownButton is an intrinsic: the client reports it as a Button, IsObjectType("DropdownButton")
    -- missed every dropdown of the menu system in addon windows (tested 01.12.2026, Platynator).
    -- Recognised by its parts and the menu mixin instead.
    if (child:IsObjectType("DropdownButton") or type(child.SetupMenu) == "function")
        and (has(child, "Arrow") or has(child, "Background")) then
        Skin.Dropdown(child)
        return true
    end
    -- Slider with steppers (MinimalSliderWithSteppersTemplate): arrow buttons Back and Forward.
    if has(child, "Slider") and has(child, "Back") and has(child, "Forward") then
        Skin.Slider(child.Slider)
        Skin.Steppers(child.Back, child.Forward)
        return true
    end
    -- Maximize and minimize pair (MaximizeMinimizeButtonFrameTemplate) inside other frames.
    if has(child, "MaximizeButton") and has(child, "MinimizeButton") then
        Skin.SizeButton(child.MaximizeButton, "max")
        Skin.SizeButton(child.MinimizeButton, "min")
        return true
    end
    if child:IsObjectType("CheckButton") and not has(child, "Left") then
        local w, h = child:GetSize()
        if w and h and w <= 36 and h <= 36 then
            Skin.CheckButton(child)
            return true
        end
    end
    if child:IsObjectType("ItemButton") then
        Skin.ItemSlot(child)
        return true
    end
    if type(child.tabs) == "table" and type(child.AddTab) == "function" then
        Skin.TabSystem(child)
        return true
    end
    if has(child, "LeftActive") and has(child, "Left") and has(child, "Middle") then
        Skin.Tab(child)
        return true
    end
    if has(child, "SelectedTexture") and has(child, "TabGlow") then
        Skin.SideTab(child)
        return true
    end
    -- Left/Middle/Right (UIPanelButtonTemplate) or Left/Center/Right (ThreeSliceButtonTemplate, the
    -- red buttons; missed before 30.11.2026, e.g. "Add New Friend").
    if has(child, "Left") and has(child, "Right") and (has(child, "Middle") or has(child, "Center")) then
        if child:IsObjectType("EditBox") then
            Skin.EditBox(child)
            return true
        end
        if child:IsObjectType("Button") then
            Skin.Button(child)
            return true
        end
    end
    if has(child, "NineSlice") and has(child, "Bg") and not has(child, "TitleContainer") then
        Skin.Inset(child)  -- InsetFrameTemplate; its children are content, keep descending
    end
    return false
end

-- Forbidden frames (TradeFrame holds some, tested 30.11.2026: "Attempt to access forbidden object")
-- are skipped whole; reading their children fails for addon code.
local function forbidden(f)
    return type(f.IsForbidden) == "function" and f:IsForbidden()
end

function Skin.Scan(frame, depth)
    depth = depth or 0
    if depth > MAX_DEPTH or forbidden(frame) then return end
    Skin.InkGold(frame)
    local ok, children = pcall(function() return { frame:GetChildren() } end)
    if not ok then return end
    for _, child in ipairs(children) do
        if isWidget(child) and not forbidden(child) and not skinControl(child) then Skin.Scan(child, depth + 1) end
    end
end

-- Tabs that hang off the window: FrameNameTab1..n (PanelTabButtonTemplate), frame.Tabs,
-- frame.TabSystem.
local function skinTabs(frame)
    local name = frame:GetName()
    if type(name) == "string" then
        for i = 1, 12 do
            local tab = _G[name .. "Tab" .. i]
            if not isWidget(tab) then break end
            if has(tab, "TabGlow") then Skin.SideTab(tab) else Skin.Tab(tab) end
        end
    end
    if type(frame.Tabs) == "table" then
        for _, tab in ipairs(frame.Tabs) do
            if has(tab, "TabGlow") then Skin.SideTab(tab) else Skin.Tab(tab) end
        end
    end
    if has(frame, "TabSystem") then Skin.TabSystem(frame.TabSystem) end
end

-- opts: title (FontString), titleHeight, noTitle (dialogs), strip (hide all own textures),
-- fillAlpha (0 for frames that lie over content, like the world map border),
-- hide (extra keys to hide), scan = false (skip the child walk).
function Skin.Window(frame, opts)
    if not Skin.Once(frame) then return end
    opts = opts or {}
    Skin.HookPanelTabs()
    local templated = false
    for _, key in ipairs(ART_FRAMES) do
        if has(frame, key) then
            frame[key]:SetAlpha(0)
            templated = true
        end
    end
    for _, key in ipairs(ART_KEYS) do Skin.Hide(frame[key]) end
    for _, key in ipairs(opts.hide or {}) do Skin.Hide(frame[key]) end
    -- Template-less windows (Calendar, Achievements, Chat config) carry their art as own regions.
    if opts.strip or not templated then Skin.StripTextures(frame) end
    -- Art that carries content stays (opts.keep): the flight map is drawn into TaxiFrame.InsetBg
    -- (SetTaxiMap), which the art list hid (tested 01.12.2026: an empty flight map).
    for _, key in ipairs(opts.keep or {}) do
        if has(frame, key) then frame[key]:SetAlpha(1) end
    end

    local plate
    if opts.fillAlpha == 0 then
        plate = Theme:Plate(frame, { radius = Theme.radius.surface, fill = C.comb, alpha = 0, ring = C.hairStrong })
    else
        plate = Theme:Plate(frame, { radius = Theme.radius.surface, grad = Theme.grad.lift1, alpha = opts.fillAlpha,
            ring = C.hairStrong, lit = true })
    end
    if not opts.noTitle then headLine(frame, opts.titleHeight or 24) end

    local name = frame:GetName()
    local title = opts.title
        or (has(frame, "TitleContainer") and frame.TitleContainer.TitleText)
        or frame.TitleText
        or (type(name) == "string" and _G[name .. "TitleText"])
    local entry = Skin.RegisterWindow and Skin.RegisterWindow(Skin.current or name, frame, plate,
        isWidget(title) and title or nil, opts.fillAlpha == 0)
    if entry and opts.titleRole then entry.titleRole = opts.titleRole end
    local function titleInk() Skin.TitleFont(title, entry) end
    titleInk()
    -- The title stands left in its band, like Borometer's title bar (DESIGN.md: titlebar
    -- "0 8px 0 14px"); centred titles read as a template (design revision 01.12.2026).
    if isWidget(title) and opts.titleLeft ~= false and not opts.noTitle and type(title.ClearAllPoints) == "function" then
        local h = opts.titleHeight or 24
        title:ClearAllPoints()
        title:SetPoint("LEFT", frame, "TOPLEFT", 14, -h / 2 - 1)
        if type(title.SetJustifyH) == "function" then title:SetJustifyH("LEFT") end
    end
    -- PortraitFrameMixin:SetTitleColor re-colors the title on every tab change (Reputation and
    -- Skills set it yellow); the post-hook puts the ink back.
    if isWidget(title) and type(frame.SetTitleColor) == "function" then
        hooksecurefunc(frame, "SetTitleColor", titleInk)
    end

    for _, key in ipairs(CLOSE_KEYS) do Skin.CloseButton(frame[key]) end
    if type(name) == "string" then Skin.CloseButton(_G[name .. "CloseButton"]) end

    if has(frame, "Inset") then Skin.Inset(frame.Inset) end
    skinTabs(frame)
    if opts.scan ~= false then Skin.Scan(frame) end
end

-- Kept for the character and talent skins.
function Skin.Panel(frame, titleHeight)
    Skin.Window(frame, { titleHeight = titleHeight })
end
