local _, ns = ...

-- Details' options window in BoroUI's look (wish 01.12.2026: "Details skinnen", with screenshots of
-- its options panel). Read from Details' public source (core/plugins.lua, frames/
-- window_options2.lua, Libs/DF/rounded_panel.lua; nothing copied, "All rights reserved"):
--   DetailsPluginContainerWindow          the window that holds the options (and plugins)
--   DetailsPluginContainerWindowMenuFrame the "Tools" bar on its left
--   DetailsOptionsWindow                  the options panel inside it
-- The two panels are DetailsFramework rounded panels: their colour comes through frame:SetColor
-- (Details passes its frame_background_color); a post-hook turns it into BoroUI's card brown.
-- Buttons, fields and boxes inside are DetailsFramework widgets with backdrops; their colours come
-- through SetBackdropColor / SetBackdropBorderColor, also on hover. A post-hook maps every grey
-- Details sets to BoroUI's warm metal of the same brightness (dark grey -> comb2, lighter grey on
-- hover -> a lifted brown), and borders to BoroUI's hairline. Details keeps its own logic; only
-- the colours change. The sections are built when they are first opened, so while the window is
-- open a light walk (once a second, ns.Scheduler) picks up new widgets.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

ns.DetailsOptionsSkin = {}
local busy = false
-- Details' buttons lay a white tint (alpha 0.5) over a grey tooltip texture, its boxes use dark
-- greys: the tint scales from BoroUI's comb2 (black) to a warm brass (white), which over the grey
-- texture reads as BoroUI's lifted brown.
local HI = { 0.62, 0.45, 0.25 }

-- Grey (any brightness) -> warm metal of the same weight.
local function warm(r, g, b)
    local l = math.min(1, ((r or 0) + (g or 0) + (b or 0)) / 3)
    local lo = C.comb2
    return lo[1] + (HI[1] - lo[1]) * l, lo[2] + (HI[2] - lo[2]) * l, lo[3] + (HI[3] - lo[3]) * l
end

local function onBackdrop(f, r, g, b, a)
    if busy or type(r) ~= "number" then return end
    -- Only greys; coloured backdrops (a state, a class) keep their colour.
    if math.max(r, g, b) - math.min(r, g, b) > 0.12 then return end
    busy = true
    local wr, wg, wb = warm(r, g, b)
    f:SetBackdropColor(wr, wg, wb, a or 1)
    busy = false
end

local function onBorder(f, r, g, b, a)
    if busy or type(r) ~= "number" then return end
    busy = true
    -- Keep Details' own emphasis (a bright border marks a selection): bright becomes gold; the
    -- rest the dark ridge of BoroUI's slots (a light hairline read as a grey frame).
    if (r + g + b) / 3 > 0.7 then
        f:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], a or 1)
    else
        local d = C.ridge
        f:SetBackdropBorderColor(d[1], d[2], d[3], a or 1)
    end
    busy = false
end

-- The rounded panels: BoroUI's card brown, opaque (nothing of the game shows through).
local function onPanelColor(f)
    if busy then return end
    busy = true
    local c = C.comb2
    pcall(f.SetColor, f, c[1], c[2], c[3], 1)
    busy = false
end

local done = setmetatable({}, { __mode = "k" })
local function skinWidget(f)
    if done[f] then return end
    done[f] = true
    if type(f.SetBackdropColor) == "function" and type(f.GetBackdropColor) == "function" then
        hooksecurefunc(f, "SetBackdropColor", onBackdrop)
        local ok, r, g, b, a = pcall(f.GetBackdropColor, f)
        if ok and type(r) == "number" then onBackdrop(f, r, g, b, a) end
    end
    if type(f.SetBackdropBorderColor) == "function" and type(f.GetBackdropBorderColor) == "function" then
        hooksecurefunc(f, "SetBackdropBorderColor", onBorder)
        local ok, r, g, b, a = pcall(f.GetBackdropBorderColor, f)
        if ok and type(r) == "number" then onBorder(f, r, g, b, a) end
    end
end

-- Labels: Details writes many in its yellow (227, 186, 4), BoroUI keeps gold for selection and
-- numbers (Glut rule): yellows become the text ink, also when Details sets them again. The face
-- becomes BoroUI's text face at Details' size.
local function isYellow(r, g, b) return type(r) == "number" and r > 0.75 and g > 0.55 and b < 0.35 end
local function onTextColor(fs, r, g, b, a)
    if busy or not isYellow(r, g, b) then return end
    busy = true
    fs:SetTextColor(C.text[1], C.text[2], C.text[3], a or 1)
    busy = false
end
local texts = setmetatable({}, { __mode = "k" })
local function skinText(fs)
    if texts[fs] then return end
    texts[fs] = true
    local ok, face, size, flags = pcall(fs.GetFont, fs)
    if ok and face and size and face ~= Theme.display then
        pcall(fs.SetFont, fs, Theme.body, size, flags or "")
    end
    hooksecurefunc(fs, "SetTextColor", onTextColor)
    local ok2, r, g, b, a = pcall(fs.GetTextColor, fs)
    if ok2 then onTextColor(fs, r, g, b, a) end
end

-- The preview of a Details window inside the options shows Details as it is: left alone.
-- (Only by name: the options panel itself carries an `instance` field, tested 01.12.2026 - the
-- first version took that as "preview" and left the whole panel out.)
-- The verdict per frame is kept: a frame's name does not change.
local preview = setmetatable({}, { __mode = "k" })
local function isPreview(f)
    local known = preview[f]
    if known ~= nil then return known end
    local ok, name = pcall(f.GetName, f)
    local is = false
    if ok and type(name) == "string" then
        is = name:find("Preview", 1, true) ~= nil or name:find("^DetailsBaseFrame") ~= nil
    end
    preview[f] = is
    return is
end

-- The walk runs once a second while the options are open, over the whole tree: regions and
-- children go into one reused list per depth (Skin.Collect), no table and no closure per frame
-- (performance review 03.12.2026).
local regionLists, childLists = {}, {}
local function listAt(lists, depth)
    local t = lists[depth]
    if not t then
        t = {}
        lists[depth] = t
    end
    return t
end
local function collectRegions(t, f) return Skin.Collect(t, f:GetRegions()) end
local function collectChildren(t, f) return Skin.Collect(t, f:GetChildren()) end

local function walk(f, depth)
    if depth > 14 or not isWidget(f) or isPreview(f) then return end
    skinWidget(f)
    local regions = listAt(regionLists, depth)
    local okR, n = pcall(collectRegions, regions, f)
    if okR then
        for i = 1, n do
            local rg = regions[i]
            if type(rg) == "table" and rg.IsObjectType and rg:IsObjectType("FontString") then skinText(rg) end
        end
    end
    local kids = listAt(childLists, depth)
    local ok, m = pcall(collectChildren, kids, f)
    if ok then
        for i = 1, m do walk(kids[i], depth + 1) end
    end
end

local panelsHooked = setmetatable({}, { __mode = "k" })
local function skinPanel(f)
    if not isWidget(f) or type(f.SetColor) ~= "function" then return end
    if not panelsHooked[f] then
        panelsHooked[f] = true
        hooksecurefunc(f, "SetColor", onPanelColor)
    end
    onPanelColor(f)
end

-- Titles in Anton and BoroUI's text ink (Details' gold is BoroUI's selection colour).
local function skinTitle(fs, size)
    fs = type(fs) == "table" and (fs.widget or fs) or nil
    if not isWidget(fs) or type(fs.SetFont) ~= "function" then return end
    fs:SetFont(Theme.display, size, "")
    fs:SetTextColor(C.text[1], C.text[2], C.text[3])
end

local function skinAll()
    local container = _G.DetailsPluginContainerWindow
    if not isWidget(container) then return end
    skinPanel(_G.DetailsPluginContainerWindowMenuFrame)
    skinPanel(_G.DetailsOptionsWindow)
    if _G.DetailsOptionsWindow and _G.DetailsOptionsWindow.frame then skinPanel(_G.DetailsOptionsWindow.frame) end
    skinTitle(_G.DetailsOptionsWindowTitleLabel, 15)
    local tools = _G.DetailsPluginContainerWindowMenuFrameToolsHeader
    if tools and tools.titulo then skinTitle(tools.titulo, 15) end
    walk(container, 0)
end

local poll
local function attach()
    local container = _G.DetailsPluginContainerWindow
    if not isWidget(container) or done.container == container then return isWidget(container) end
    done.container = container
    -- Over the game's frames (tested 01.12.2026: unit frames lay over the options window).
    container:SetFrameStrata("DIALOG")
    container:HookScript("OnShow", function()
        ns.Debug.Guard("Skin:DetailsOptions", skinAll)
        if not poll then
            poll = ns.Scheduler:Every(1, function() ns.Debug.Guard("Skin:DetailsOptions", skinAll) end, container)
        end
    end)
    container:HookScript("OnHide", function()
        if poll then ns.Scheduler:Cancel(poll) poll = nil end
    end)
    if container:IsShown() then skinAll() end
    return true
end

ns.DetailsOptionsSkin.Warm, ns.DetailsOptionsSkin.SkinAll = warm, skinAll  -- tests

-- Details builds the container at its start (startup.lua, one frame after PLAYER_LOGIN), before the
-- options can open; the skin attaches to it then. No hook on Details' own functions (until
-- 02.12.2026 a post-hook on Details.OpenOptionsWindow did this).
Skin:Register("DetailsOptions", "Details", function()
    if attach() then return end
    local function later() if not attach() and C_Timer and C_Timer.After then C_Timer.After(2, attach) end end
    ns.Events:Register("PLAYER_ENTERING_WORLD", ns.DetailsOptionsSkin, later)
end)
