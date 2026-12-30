local _, ns = ...

-- OpenMap (the seamless world map): its menu, small windows, dark bars, coordinates and search box.
-- OpenMap builds every panel through its shared table OpenMap.Look, so the skin follows those calls
-- with hooks (functions that run after the original) and replaces nothing.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local function guard(fn, ...) ns.Debug.Guard("Skin:OpenMap", fn, ...) end

-- All children or regions of a frame as a list.
local function list(...) return { ... } end

-- A dark bar or card: OpenMap's flat backdrop goes, a BoroUI plate comes.
local function panel(frame)
    local back = isWidget(frame) and frame.omBackdrop
    if not isWidget(back) then return end
    back:SetBackdropColor(0, 0, 0, 0)
    back:SetBackdropBorderColor(0, 0, 0, 0)
    if Skin.Once(back) then
        Theme:Plate(back, { radius = Theme.radius.nest, fill = C.pitch, alpha = 0.92, ring = C.hairStrong })
    end
end

-- A result list: either the plain panel above or the game's menu picture as the newest texture.
local function dropdown(frame)
    if not isWidget(frame) then return end
    if isWidget(frame.omBackdrop) then return panel(frame) end
    if not Skin.Once(frame) then return end
    local regions = list(frame:GetRegions())
    local art = regions[#regions]
    if isWidget(art) and art:IsObjectType("Texture") then art:SetAlpha(0) end
    Theme:Plate(frame, { radius = Theme.radius.nest, fill = C.pitch, alpha = 0.96, ring = C.hairStrong })
end

-- A window: border and rock picture off, BoroUI card and title band on, controls restyled.
local function window(frame)
    if not isWidget(frame) then return end
    local title
    for _, region in ipairs(list(frame:GetRegions())) do
        if isWidget(region) and region:IsObjectType("FontString") then title = region break end
    end
    for _, child in ipairs(list(frame:GetChildren())) do
        if isWidget(child) then
            if isWidget(child.TopLeftCorner) then
                child:SetAlpha(0)  -- the metal border
            elseif child:IsObjectType("Button") and child:GetPoint(1) == "TOPRIGHT" then
                Skin.CloseButton(child)
            end
        end
    end
    frame:HookScript("OnShow", function(self) guard(Skin.Scan, self) end)  -- content is built later
    Skin.Window(frame, { strip = true, title = title, scan = false })
    Skin.Scan(frame)
end

-- The two coordinate labels at the map's lower edge: quiet name, gold numbers.
local pillsDone = false
local function pills(mod)
    if pillsDone or type(mod.CoordsBar) ~= "function" then return end
    local bar = mod.CoordsBar()
    if not isWidget(bar) then return end
    pillsDone = true
    for _, label in ipairs({ bar.player, bar.cursor }) do
        local pill = isWidget(label) and label:GetParent()
        if isWidget(pill) then
            pill:SetBackdropColor(0, 0, 0, 0)
            pill:SetBackdropBorderColor(0, 0, 0, 0)
            Theme:Plate(pill, { radius = Theme.radius.nest, fill = C.pitch, alpha = 0.85, ring = C.hair })
            label:SetTextColor(C.dim[1], C.dim[2], C.dim[3], 1)
            if isWidget(label.at) then label.at:SetTextColor(C.gold[1], C.gold[2], C.gold[3], 1) end
        end
    end
end

-- The search box in the map's title bar has no name: found as an edit box with a magnifier
-- inside a nameless child of the map. Only read from the map, nothing is written to it.
local searchDone = false
local function search()
    local map = rawget(_G, "WorldMapFrame")
    if searchDone or not isWidget(map) then return end
    for _, holder in ipairs(list(map:GetChildren())) do
        local forbidden = isWidget(holder) and type(holder.IsForbidden) == "function" and holder:IsForbidden()
        if isWidget(holder) and not forbidden and holder:GetName() == nil then
            for _, box in ipairs(list(holder:GetChildren())) do
                if isWidget(box) and box:IsObjectType("EditBox") and isWidget(box.searchIcon) and Skin.Once(box) then
                    for _, key in ipairs({ "Left", "Middle", "Right" }) do Skin.Hide(box[key]) end
                    Theme:Plate(box, { radius = Theme.radius.control, fill = C.wellDeep, ring = C.hairStrong, inset = -2,
                        control = true })
                    searchDone = true
                end
            end
        end
    end
end

-- Windows OpenMap may have built before this skin ran.
local NAMED = { "OpenMapMenu", "OpenMapPins", "OpenMapPinEditor", "OpenMapPinsCode", "OpenMapNews",
    "OpenMapReport", "OpenMapNotesExport", "OpenMapBench" }
local windows = setmetatable({}, { __mode = "k" })
local function once(frame)
    if not isWidget(frame) or windows[frame] then return end
    windows[frame] = true
    window(frame)
end

Skin:Register("OpenMap", "OpenMap", function()
    local addon = rawget(_G, "OpenMap")
    if type(addon) ~= "table" then return end
    local look = addon.Look
    if type(look) == "table" then
        if type(look.Panel) == "function" then
            hooksecurefunc(look, "Panel", function(_, frame) guard(panel, frame) end)
        end
        if type(look.Dropdown) == "function" then
            hooksecurefunc(look, "Dropdown", function(_, frame) guard(dropdown, frame) end)
        end
        if type(look.Window) == "function" then
            hooksecurefunc(look, "Window", function(_, frame) guard(once, frame) end)
        end
        if type(look.Font) == "function" then
            -- Every text of OpenMap in BoroUI's text face, at OpenMap's own size.
            hooksecurefunc(look, "Font", function(_, fs, size, flags)
                if isWidget(fs) then fs:SetFont(Theme.body, size or 12, flags or "") end
            end)
        end
    end
    local mod = type(addon.modules) == "table" and addon.modules.worldmap
    local function late()
        for _, name in ipairs(NAMED) do once(rawget(_G, name)) end
        if type(mod) == "table" then pills(mod) end
        search()
    end
    if type(mod) == "table" and type(mod.SetupPanel) == "function" then
        hooksecurefunc(mod, "SetupPanel", function() guard(late) end)
    end
    -- OpenMap tells when its map comes on screen; the lazily built parts exist by then.
    local api = rawget(_G, "OpenMapAPI")
    if type(api) == "table" and type(api.RegisterCallback) == "function" then
        api.RegisterCallback(Skin, "OpenMap_Showing", function() guard(late) end)
    end
    late()
end)
