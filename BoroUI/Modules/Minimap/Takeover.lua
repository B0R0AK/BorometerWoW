local _, ns = ...

-- BoroUI's own minimap frame: Blizzard's Minimap is taken out of MinimapCluster into a holder,
-- so size, scale and place are BoroUI's. The cluster stays, invisible and without mouse.
-- Needs /reload to switch (frames are reparented once at login).
local T = {}
ns.MinimapTakeover = T

local holder

local function cfg() return ns.Config:Get("minimap") end

function T:Active() return holder ~= nil end
function T:Holder() return holder end

-- Width and height of the visible map from the settings. Round and slanted maps are as high as wide.
-- Other formats snap to the masks there are (Theme:MapShape): eckig in steps of 2 percent of the
-- long side, rounded to one of five side ratios; the long side is at most 2.5 times the short one.
T.MIN, T.MAX = 120, 480
local function clamp(v) return math.max(T.MIN, math.min(T.MAX, v)) end
function T.Size(o)
    o = o or cfg()
    local w = clamp(o.mapSize or 220)
    local h = clamp(o.mapHeight or w)
    if o.square and o.shape == "slant" and o.slantWide then
        return w, math.floor(w / ns.Theme.minimapShape.slant.aspect + 0.5)
    end
    -- Only a map BoroUI shapes (it sets the mask) can be cut to a format.
    if o.shape == "round" or o.shape == "slant" or h == w or not o.square then return w, w end
    local Theme = ns.Theme
    local tall = h > w
    local share = math.min(w, h) / math.max(w, h)   -- short side as a share of the long one
    if o.shape == "rounded" then
        -- The nearest ratio whose height still fits the limits.
        local best, gap
        for _, a in ipairs({ 100, unpack(Theme.MAP_ASPECTS) }) do
            local high = tall and w * a / 100 or w * 100 / a
            local d = math.abs(100 / a - share)
            if high >= T.MIN and high <= T.MAX and (not gap or d < gap) then best, gap = high, d end
        end
        return w, math.floor((best or w) + 0.5)
    end
    local step = Theme.MAP_CROP_STEP
    local pp = math.max(Theme.MAP_CROP_MIN, math.floor(share * 100 / step + 0.5) * step)
    -- A tall map on a wide base may not fit: then the next format that does.
    while tall and w * 100 / pp > T.MAX and pp < 100 do pp = pp + step end
    return w, math.floor((tall and w * 100 / pp or w * pp / 100) + 0.5)
end

-- The visible map: a frame over the middle of the square map frame. Everything that stands at the
-- map's edge hangs on it. Without BoroUI's own frame it is the map itself.
local view
function T.View() return view or Minimap end
function T.ViewSize()
    if holder then return T.Size() end
    return Minimap:GetWidth(), Minimap:GetHeight()
end

-- The game's own arrow to a tracked quest sits on the circle of the full square map frame, so on
-- a wide or tall map it stands outside the visible part. The inset pulls it in: `scalar` is the
-- share of the map's radius the arrow sits on, here for the full circle (0 to 2 pi).
T.INSET_TRIM, T.INSET_MIN = 0.92, 0.3
local inset   -- the scalar BoroUI set, nil while the inset is not BoroUI's
-- The scalar for a visible map of this width and height: short side by long side, a bit less so
-- the arrow's tip stays inside. Nil for a map that is as high as wide (square or round).
function T.InsetFor(w, h)
    if w == h then return end
    return math.max(T.INSET_MIN, math.min(w, h) / math.max(w, h) * T.INSET_TRIM)
end
-- Sets the inset for the map as it is now, or gives it back if BoroUI had set one.
function T:ApplyInset()
    local set = C_Minimap and C_Minimap.SetMinimapInsetInfo
    if type(set) ~= "function" then return end
    local k
    if holder then
        local w, h = T.Size()
        k = T.InsetFor(w * (1 - ns.MinimapLook.Lean()), h)  -- a slanted map is narrower at every height
    end
    if k then
        inset = k
        set(0, 2 * math.pi, k)
    elseif inset then
        inset = nil
        -- Blizzard's own inset (retail: around the landing page button) comes back if it has one.
        local page = ExpansionLandingPage
        local own = type(page) == "table" and type(page.overlay) == "table" and page.overlay.GetMinimapInsetInfo
        if type(own) == "function" then
            set(own())
        elseif type(C_Minimap.ClearMinimapInsetInfo) == "function" then
            C_Minimap.ClearMinimapInsetInfo()
        end
    end
end

-- Lays out the card: map, kept band, head band (`head`) and foot bar (`foot`).
function T:Layout(head, foot)
    if not holder then return end
    local o = cfg()
    local size, high = T.Size(o)
    head, foot = head or 0, foot or 0
    -- The map keeps scale 1 (an old profile's scale is undone).
    local k = 1
    Minimap:SetScale(k)
    -- The map frame is a square as long as the longer side; a mask cuts it to the format
    -- (Minimap.lua). A frame that is not square shows the terrain off centre.
    local side = math.max(size, high)
    local old = Minimap:GetWidth()
    Minimap:SetSize(side, side)
    -- The engine draws the old size until the zoom changes: one step away and back.
    if type(old) == "number" and math.abs(old - side) > 0.5 and Minimap.GetZoom and Minimap.SetZoom then
        local z = Minimap:GetZoom()
        if type(z) == "number" then
            Minimap:SetZoom(z > 0 and z - 1 or z + 1)
            Minimap:SetZoom(z)
        end
    end
    -- The hidden parts of the square take no mouse.
    if Minimap.SetHitRectInsets then
        local dx, dy = (side - size) / 2, (side - high) / 2
        Minimap:SetHitRectInsets(dx, dx, dy, dy)
    end
    if not view then
        view = CreateFrame("Frame", nil, Minimap)
        view:SetPoint("CENTER", Minimap, "CENTER", 0, 0)
    end
    view:SetSize(size, high)
    -- Card: map, rim and head band.
    local rim = ns.MinimapLook and ns.MinimapLook.Rim() or 3
    holder:SetSize(size + 2 * rim, high + 2 * rim + head + foot)
    Minimap:ClearAllPoints()
    -- Head band above or below, the foot bar on the other side.
    local below = ns.MinimapLook.Below()
    local top, bottom = head, foot
    if below then top, bottom = foot, head end
    Minimap:SetPoint("CENTER", holder, "CENTER", 0, (bottom - top) / 2 / k)
    holder:SetScale(math.max(0.5, math.min(2, o.mapScale or 1)))
    holder:SetClampRectInsets(0, 0, 0, 0)
    self:ApplyInset()
end

-- Reparents the map and the header items once; returns the holder or nil.
function T:Start()
    if holder or not cfg().takeover or not Minimap then return holder end
    holder = CreateFrame("Frame", "BorometerMinimapHolder", UIParent)
    holder:SetFrameStrata("LOW")
    holder:SetClampedToScreen(true)
    Minimap:SetParent(holder)
    Minimap:SetFrameStrata("LOW")
    Minimap:SetFrameLevel(holder:GetFrameLevel() + 2)
    local cluster = MinimapCluster
    if cluster then
        -- Forever's sun/moon hangs on the container that stays behind.
        if ns.Skin.IsWidget(cluster.DielFrame) then cluster.DielFrame:SetParent(holder) end
        cluster:SetAlpha(0)
        cluster:EnableMouse(false)
        -- Hidden as a whole, so Edit Mode shows no empty box; OnShow hides it again out of combat.
        -- HideBase: the widget's Hide, not Edit Mode's override.
        ns.HideBase(cluster)
        cluster:HookScript("OnShow", function(self)
            if holder then ns.Combat:Defer(ns.HideBase, self) end
        end)
    end
    self:Layout()
    -- Blizzard's landing page sets or clears its own inset on this event (retail only; it
    -- listens to no other): BoroUI's is set again after it, once per frame for a burst.
    if C_Minimap and C_Minimap.SetMinimapInsetInfo then
        local pending = false
        local function again()
            pending = false
            if inset then T:ApplyInset() end
        end
        ns.Events:Register("QUEST_LOG_UPDATE", T, function()
            if not inset or pending then return end
            pending = true
            ns.Scheduler:After(0, again)
        end)
    end
    ns.Mover:Register(holder, "Minimap", { "TOPRIGHT", "TOPRIGHT", -16, -16 }, "Minimap")
    return holder
end

-- Moves the header items into the head band.
function T:AdoptHeader(head)
    if not holder or not head then return end
    local cluster = MinimapCluster
    local items = { cluster and cluster.ZoneTextButton, cluster and cluster.Tracking, cluster and cluster.IndicatorFrame,
        GameTimeFrame, AddonCompartmentFrame, TimeManagerClockButton }
    for _, f in ipairs(items) do
        if ns.Skin.IsWidget(f) and f.SetParent then
            f:SetParent(head)
            f:SetFrameLevel(head:GetFrameLevel() + 2)
        end
    end
end

-- The clock comes with Blizzard_TimeManager: adopted later.
function T:AdoptLate(head)
    if not holder or not head then return end
    if ns.Skin.IsWidget(TimeManagerClockButton) and TimeManagerClockButton:GetParent() ~= head then
        TimeManagerClockButton:SetParent(head)
        TimeManagerClockButton:SetFrameLevel(head:GetFrameLevel() + 2)
    end
end
