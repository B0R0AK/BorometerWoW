local _, ns = ...

-- ForeverWisp (wish 01.12.2026). Its source is not public; names from the user's frame stacks:
-- the guide window ForeverWispFrame carries its slate surface in the texture
-- ForeverWispFrame.background (Viewer.lua). ForeverWispNavigation (the arrow with the distance)
-- has a skin of its own: Skins/ForeverWispArrow.lua. The background gives way to a Borometer card
-- (lift gradient, hairline, light edge); ForeverWisp's own type, accent line, icons and buttons
-- stay. ForeverWisp may set its background again (colour, alpha), so a post-hook keeps it hidden.
-- The window joins Borometer's window look settings (opacity, border).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local busy = false
local function stayHidden(region, alpha)
    if busy or alpha == 0 then return end
    busy = true
    region:SetAlpha(0)
    busy = false
end

-- The icon buttons in the guide's head (guides, settings, close: frame stacks 01.12.2026, each
-- with a bg texture and an icon): their slate square gives way to a forged Borometer button,
-- brighter edge under the pointer; the icons stay.
local function headButtons(f)
    for i = 1, f:GetNumChildren() do
        local b = select(i, f:GetChildren())
        if Skin.IsWidget(b) and Skin.IsWidget(b.bg) and Skin.IsWidget(b.icon) and type(b.bg.SetAlpha) == "function" then
            b.bg:SetAlpha(0)
            hooksecurefunc(b.bg, "SetAlpha", stayHidden)
            local plate = Theme:Plate(b, { radius = Theme.radius.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true })
            b:HookScript("OnEnter", function() plate:SetFill(Theme.grad.lift3) plate:SetRing(C.ctlEdgeHi) end)
            b:HookScript("OnLeave", function() plate:SetFill(Theme.grad.lift2) plate:SetRing(C.ctlEdge) end)
        end
    end
end

-- ForeverWisp's widgets (Theme.lua, BrowserWidgets.lua; frame stacks 01.12.2026) carry their
-- surface in a texture "bg" (tabs, list entries, buttons, fields), the scroll bar in "track" and
-- "thumb", and set its colour again on hover and selection. A post-hook maps that colour into
-- Borometer's metal: neutral slate becomes a step between comb and raise by its brightness,
-- the saturated accent (selection, hover) becomes bronze. Selection stays visible, only the hue
-- changes. Hooked once per texture; the walk runs when the browser shows and after clicks in it.
local mapping = false
local function mapColor(r, g, b)
    local hi, lo = math.max(r, g, b), math.min(r, g, b)
    local lum = 0.299 * r + 0.587 * g + 0.114 * b
    if hi - lo > 0.12 then
        -- A bright accent is ForeverWisp's main button ("Show current step"), with dark ink on
        -- it: it becomes Borometer's hot button, amber (dark bronze left the ink unreadable,
        -- tested 01.12.2026). A darker accent (selection, hover) becomes bronze.
        if lum > 0.42 then return C.amber, 1 end
        return C.deep, 0.75
    end
    -- Light neutral: an edge or line (card frames); it stays visible as warm smoke.
    if lum > 0.45 then return C.dim, 1 end
    local t = math.max(0, math.min(1, (lum - 0.04) / 0.22))
    local a, z = C.comb, C.raise
    return { a[1] + (z[1] - a[1]) * t, a[2] + (z[2] - a[2]) * t, a[3] + (z[3] - a[3]) * t }, 1
end

local recolored = setmetatable({}, { __mode = "k" })
local function recolorTex(tex)
    if not Skin.IsWidget(tex) or recolored[tex] or type(tex.SetColorTexture) ~= "function" then return false end
    recolored[tex] = true
    local function own(self, r, g, b, a)
        if mapping or type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return end
        if ns.IsSecret and (ns.IsSecret(r) or ns.IsSecret(g) or ns.IsSecret(b)) then return end
        mapping = true
        local c, k = mapColor(r, g, b)
        self:SetColorTexture(c[1], c[2], c[3], (type(a) == "number" and a or 1) * k)
        mapping = false
    end
    hooksecurefunc(tex, "SetColorTexture", own)
    if type(tex.GetVertexColor) == "function" then
        local r, g, b, a = tex:GetVertexColor()
        if type(r) == "number" and not (r == 1 and g == 1 and b == 1) then own(tex, r, g, b, a) end
    end
    return true
end

-- ForeverWisp colours its widgets while building them, also before the browser shows (tested
-- 01.12.2026: buttons turned only on hover), and colour textures cannot be read back. So one
-- post-hook on the texture type, set when ForeverWisp loads: it leaves at once while there is no
-- browser, else follows the parent chain to the browser (at most 12 steps).
local KEYS = { "bg", "track", "thumb", "cardBg" }
local globalHook = false
-- The global hook below sees every SetColorTexture of the whole UI. It does work only while the
-- browser is open (performance review 01.12.2026); textures coloured while it is closed are
-- caught by the walk on OnShow. Textures found outside the browser are remembered (weak).
local browserOpen = false
local guideShown = false
local outside = setmetatable({}, { __mode = "k" })
-- The browser and the guide window (wish 01.12.2026: the guide's party card, buttons and line
-- were still ForeverWisp's teal; frame stack: ForeverWispFrame.route.partyCard.cardBg).
local function inBrowser(tex)
    local browserFrame, guide = ForeverWispBrowser, ForeverWispFrame
    if not browserFrame and not guide then return false end
    -- Every flat colour texture inside the browser (frame stacks 01.12.2026: card edges, tab
    -- line, search fields, progress bars had no fixed key). Pictures (icons, talents) are set
    -- with SetTexture and never come through here.
    local parent = tex:GetParent()
    if not parent then return false end
    local f = parent
    for _ = 1, 12 do
        if f == browserFrame or f == guide then return true end
        f = f:GetParent()
        if not f then return false end
    end
    return false
end
local recolor
local function hookTextureType()
    if globalHook then return end
    local probe = UIParent:CreateTexture()
    local meta = getmetatable(probe)
    local index = meta and meta.__index
    if type(index) ~= "table" or type(index.SetColorTexture) ~= "function" then return end
    globalHook = true
    hooksecurefunc(index, "SetColorTexture", function(tex, r, g, b, a)
        if not (browserOpen or guideShown) or mapping or recolored[tex] or outside[tex] then return end
        if not inBrowser(tex) then outside[tex] = true return end
        recolor(tex)
        tex:SetColorTexture(r, g, b, a)  -- runs through the texture's own hook now
    end)
end
recolor = recolorTex

local function walk(frame, depth)
    if depth > 10 then return end
    local fresh = false
    for _, k in ipairs(KEYS) do
        local t = frame[k]
        if Skin.IsWidget(t) and type(t.IsObjectType) == "function" and t:IsObjectType("Texture") and recolorTex(t) then
            fresh = true
        end
    end
    -- A surface coloured before it hung in the browser (tested 01.12.2026: rows turned only on
    -- mouse over): ForeverWisp's own leave handler paints it again, through the hook now. Not
    -- for a widget under the pointer (its hover state stays).
    if fresh and type(frame.GetScript) == "function" then
        local leave = frame:GetScript("OnLeave")
        local over = type(frame.IsMouseOver) == "function" and frame:IsMouseOver()
        if leave and not over then pcall(leave, frame) end
    end
    for i = 1, frame:GetNumChildren() do
        local child = select(i, frame:GetChildren())
        if Skin.IsWidget(child) then walk(child, depth + 1) end
    end
end

-- The guide browser (ForeverWispBrowser, a window of its own): its own surface textures off, a
-- Borometer card under it, its widgets in Borometer's metal (above).
local function browser(f)
    Skin.StripTextures(f)
    local plate = Theme:Plate(f, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    if Skin.RegisterWindow then Skin.RegisterWindow("ForeverWisp Browser", f, plate) end
    local function look() ns.Debug.Guard("Skin:ForeverWisp", walk, f, 0) end
    ns.Debug.Guard("Skin:ForeverWisp", hookTextureType)
    browserOpen = f:IsShown() and true or false
    look()
    f:HookScript("OnShow", function() browserOpen = true look() end)
    f:HookScript("OnHide", function() browserOpen = false end)
    -- Pages are built on first open: look again after clicks while the browser shows.
    ns.Events:Register("GLOBAL_MOUSE_UP", recolored, function()
        if f:IsShown() then C_Timer.After(0, look) end
    end)
end

local function skin(f)
    headButtons(f)
    -- Its cards and buttons in BoroUI's metal like the browser's; ForeverWisp builds them per
    -- step, so the global hook stays active while the guide shows and a walk runs on each show
    -- and after clicks in it.
    ns.Debug.Guard("Skin:ForeverWisp", hookTextureType)
    local function look() ns.Debug.Guard("Skin:ForeverWisp", walk, f, 0) end
    guideShown = f:IsShown() and true or false
    look()
    f:HookScript("OnShow", function() guideShown = true look() end)
    f:HookScript("OnHide", function() guideShown = false end)
    ns.Events:Register("GLOBAL_MOUSE_UP", f, function()
        if f:IsShown() then C_Timer.After(0, look) end
    end)
    local bg = f.background
    if Skin.IsWidget(bg) and type(bg.SetAlpha) == "function" then
        bg:SetAlpha(0)
        hooksecurefunc(bg, "SetAlpha", stayHidden)
    end
    local plate = Theme:Plate(f, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    if Skin.RegisterWindow then Skin.RegisterWindow("ForeverWisp", f, plate) end
end

Skin:Register("ForeverWisp", "ForeverWisp", function()
    ns.Debug.Guard("Skin:ForeverWisp", hookTextureType)
    Skin.Await("ForeverWispFrame", skin)
    Skin.Await("ForeverWispBrowser", browser)
end)
