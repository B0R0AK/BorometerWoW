local _, ns = ...

-- Zygor Guides Viewer in BoroUI's look: the frame pieces at alpha 0, BoroUI's card in their place.
-- A post-hook holds the pieces down; Zygor's logo, buttons, texts and logic stay.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius
local isWidget = Skin.IsWidget

local PIECES = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge",
    "BottomEdge", "LeftEdge", "RightEdge", "Center" }

local holding = false
local function hold(t, a)
    if holding or a == 0 then return end
    holding = true
    t:SetAlpha(0)
    holding = false
end
local held = setmetatable({}, { __mode = "k" })
local function hide(t)
    if not isWidget(t) or type(t.SetAlpha) ~= "function" then return end
    if not held[t] then
        held[t] = true
        hooksecurefunc(t, "SetAlpha", hold)
    end
    holding = true
    t:SetAlpha(0)
    holding = false
end

local plated = setmetatable({}, { __mode = "k" })
local warmTree  -- defined further down (grey surfaces to warm metal)
-- A frame drawn from the nine pieces: pieces hidden, BoroUI's plate on the frame itself.
local function card(f, opts)
    if not isWidget(f) then return end
    for _, k in ipairs(PIECES) do hide(f[k]) end
    if isWidget(f.NineSlice) then for _, k in ipairs(PIECES) do hide(f.NineSlice[k]) end end
    if not plated[f] then
        -- Every texture the frame had before the card goes; its children are untouched.
        local ok, regions = pcall(function() return { f:GetRegions() } end)
        if ok then
            for _, rg in ipairs(regions) do
                if type(rg) == "table" and rg.IsObjectType and rg:IsObjectType("Texture") then hide(rg) end
            end
        end
        plated[f] = Theme:Plate(f, opts)
    end
    return plated[f]
end

local function skinViewer()
    local v = _G.ZygorGuidesViewerFrame
    if not isWidget(v) then return false end
    card(v.Border, { radius = R.popover, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true, keepRing = true })
    -- A second piece layer behind the window (Border.Back).
    if v.Border and isWidget(v.Border.Back) then
        local ok, regions = pcall(function() return { v.Border.Back:GetRegions() } end)
        if ok then
            for _, rg in ipairs(regions) do
                if type(rg) == "table" and rg.IsObjectType and rg:IsObjectType("Texture") then hide(rg) end
            end
        end
    end
    local tb = v.Border and v.Border.TitleBar
    if isWidget(tb) and not plated[tb] then
        -- A hairline under the title bar, as under BoroUI's window heads.
        plated[tb] = Theme:Hairline(v.Border, tb, "bottom", C.hairStrong)
    end
    warmTree(v, 0)
    return true
end

-- Zygor's grey flat textures become BoroUI's warm metal of the same brightness; coloured ones stay.
local HI = { 0.62, 0.45, 0.25 }
local function warm(r, g, b)
    local l = math.min(1, (r + g + b) / 3)
    local lo = C.comb2
    return lo[1] + (HI[1] - lo[1]) * l, lo[2] + (HI[2] - lo[2]) * l, lo[3] + (HI[3] - lo[3]) * l
end
local function grey(r, g, b) return type(r) == "number" and math.max(r, g, b) - math.min(r, g, b) <= 0.06 end
local tinting = false
local function onTint(t, r, g, b, a)
    if tinting or not grey(r, g, b) then return end
    tinting = true
    local wr, wg, wb = warm(r, g, b)
    t:SetVertexColor(wr, wg, wb, a or 1)
    tinting = false
end
local function onColor(t, r, g, b, a)
    if tinting or not grey(r, g, b) then return end
    tinting = true
    local wr, wg, wb = warm(r, g, b)
    t:SetColorTexture(wr, wg, wb, a or 1)
    tinting = false
end
local function flat(t)
    local ok, file = pcall(t.GetTexture, t)
    if not ok then return false end
    -- WHITE8X8 or a generated solid texture; nil: a colour texture without a file.
    return file == nil or file == 130871 or (type(file) == "number" and file < 0)
        or (type(file) == "string" and file:upper():find("WHITE8X8", 1, true) ~= nil)
end
local tinted = setmetatable({}, { __mode = "k" })
local function warmTexture(t)
    if tinted[t] then return end
    if not flat(t) then return end
    tinted[t] = true
    hooksecurefunc(t, "SetVertexColor", onTint)
    hooksecurefunc(t, "SetColorTexture", onColor)
    local ok, r, g, b, a = pcall(t.GetVertexColor, t)
    if ok then onTint(t, r, g, b, a) end
end
-- Regions and children go into reused lists, one pair per depth.
local regionLists, childLists = {}, {}
local function fillRegions(t, f) return Skin.Collect(t, f:GetRegions()) end
local function fillChildren(t, f) return Skin.Collect(t, f:GetChildren()) end
function warmTree(f, depth)
    if depth > 7 or not isWidget(f) then return end
    local regions = regionLists[depth]
    if not regions then
        regions = {}
        regionLists[depth] = regions
    end
    local ok, n = pcall(fillRegions, regions, f)
    if ok then
        for i = 1, n do
            local rg = regions[i]
            if type(rg) == "table" and rg.IsObjectType and rg:IsObjectType("Texture") then warmTexture(rg) end
        end
    end
    local kids = childLists[depth]
    if not kids then
        kids = {}
        childLists[depth] = kids
    end
    local ok2, m = pcall(fillChildren, kids, f)
    if ok2 then
        for i = 1, m do
            if type(kids[i]) == "table" then warmTree(kids[i], depth + 1) end
        end
    end
end

local function skinMenu()
    local m = _G.ZygorGuidesViewer_GuideMenu
    if not isWidget(m) then return end
    -- Zygor's own shapes stay (columns, lists, cards); only their grey becomes warm metal.
    warmTree(m, 0)
end

local function skinDropDowns()
    for i = 1, 4 do
        local bd = _G["DropDownForkList" .. i .. "MenuBackdrop"]
        if isWidget(bd) then
            card(bd, { radius = R.popover, grad = Theme.grad.surfTip, ring = C.hairStrong, keepRing = true })
        end
    end
end

-- Every other Zygor window: top-level frames named Zygor*, warmed when found and on show.
local watched = setmetatable({}, { __mode = "k" })
-- Whether a child of UIParent is one of Zygor's windows: asked once per frame.
local zygorWindow = setmetatable({}, { __mode = "k" })
local topLevel = {}
local function fillTop(t) return Skin.Collect(t, UIParent:GetChildren()) end
local function isZygorWindow(f)
    local known = zygorWindow[f]
    if known ~= nil then return known end
    local okN, name = pcall(f.GetName, f)
    known = (okN and type(name) == "string" and name:find("^Zygor") and name ~= "ZygorGuidesViewerFrame") and true or false
    zygorWindow[f] = known
    return known
end
local function skinOthers(onlyNew)
    local ok, n = pcall(fillTop, topLevel)
    if not ok then return end
    for i = 1, n do
        local f = topLevel[i]
        if type(f) == "table" and isZygorWindow(f) and not (onlyNew and watched[f]) then
            warmTree(f, 0)
            if not watched[f] and f.HookScript then
                watched[f] = true
                f:HookScript("OnShow", function(self)
                    if C_Timer and C_Timer.After then
                        C_Timer.After(0.3, function() ns.Debug.Guard("Skin:Zygor", warmTree, self, 0) end)
                    end
                end)
            end
        end
    end
    Skin.Collect(topLevel)   -- no frame is held by the list between two looks
end

local function skinAll(onlyNew)
    skinViewer()
    skinMenu()
    skinDropDowns()
    skinOthers(onlyNew)
end

-- Zygor may build its window after the login: attach is tried again later, and runs once.
local attached = false
local menus = setmetatable({}, { __mode = "k" })  -- guide menus already watched
local function attach()
    local v = _G.ZygorGuidesViewerFrame
    if attached or not skinViewer() then return end
    attached = true
    -- The guide menu and the drop-downs are made when first opened: skinned on later clicks.
    local function shown() skinAll() end
    v:HookScript("OnShow", function() ns.Debug.Guard("Skin:Zygor", shown) end)
    -- One pass a frame after a click; it looks only for new Zygor windows.
    local clickPending = false
    local function clicked() skinAll(true) end
    local function clickPass()
        clickPending = false
        ns.Debug.Guard("Skin:Zygor", clicked)
    end
    local function afterClick()
        if clickPending or not (C_Timer and C_Timer.After) then return end
        clickPending = true
        C_Timer.After(0, clickPass)
    end
    local border = v.Border
    for _, b in ipairs({ border and border.MenuSettingsButton, border and border.TitleBar and border.TitleBar.MenuButton }) do
        if isWidget(b) and b.HookScript then b:HookScript("OnClick", afterClick) end
    end
    v:HookScript("OnMouseUp", afterClick)
    -- While the guide menu is open, a light pass once a second picks up new surfaces.
    local poll
    local function watchMenu()
        local m = _G.ZygorGuidesViewer_GuideMenu
        if not isWidget(m) or menus[m] then return end
        menus[m] = true
        m:HookScript("OnShow", function()
            if not poll then poll = ns.Scheduler:Every(1, function() ns.Debug.Guard("Skin:Zygor", skinMenu) end, m) end
        end)
        m:HookScript("OnHide", function() if poll then ns.Scheduler:Cancel(poll) poll = nil end end)
        if m:IsShown() and not poll then poll = ns.Scheduler:Every(1, function() ns.Debug.Guard("Skin:Zygor", skinMenu) end, m) end
    end
    local skinAll0 = skinAll
    skinAll = function(onlyNew) skinAll0(onlyNew) watchMenu() end
    for i = 1, 4 do
        local list = _G["DropDownForkList" .. i]
        if isWidget(list) then list:HookScript("OnShow", function() ns.Debug.Guard("Skin:Zygor", skinDropDowns) end) end
    end
    skinAll()
end

-- Forever's addon is ZygorGuidesViewerForever, Retail's ZygorGuidesViewer.
Skin:Register("Zygor", nil, function()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
    if not (loaded and (loaded("ZygorGuidesViewerForever") or loaded("ZygorGuidesViewer"))) then return end
    attach()
    -- A light look for new Zygor windows every 5 s.
    ns.Scheduler:Every(5, function()
        ns.Debug.Guard("Skin:Zygor", attach)  -- the viewer may be built late; attaching twice does nothing
        ns.Debug.Guard("Skin:Zygor", skinOthers, true)
    end, ns.Skin)
    -- The guide menu may be built later: one more pass after the world is in.
    if C_Timer and C_Timer.After then
        C_Timer.After(3, function() ns.Debug.Guard("Skin:Zygor", function() attach() skinAll() end) end)
    end
end)
