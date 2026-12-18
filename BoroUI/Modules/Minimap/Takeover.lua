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

-- Width and height of the map from the settings. The round map is always as high as wide; a map
-- with rounded corners is at most 2.5 times as long as short (the last mask made for it).
T.MIN, T.MAX, T.MAX_RATIO = 120, 480, 2.5
function T.Size(o)
    o = o or cfg()
    local w = math.max(T.MIN, math.min(T.MAX, o.mapSize or 220))
    local h = math.max(T.MIN, math.min(T.MAX, o.mapHeight or w))
    if o.shape == "round" then return w, w end
    if o.shape == "rounded" then
        h = math.max(math.ceil(w / T.MAX_RATIO), math.min(math.floor(w * T.MAX_RATIO), h))
    end
    return w, h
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
    local oldW, oldH = Minimap:GetWidth(), Minimap:GetHeight()
    Minimap:SetSize(size, high)
    -- The engine draws the old size until the zoom changes: one step away and back.
    local changed = type(oldW) == "number" and type(oldH) == "number"
        and (math.abs(oldW - size) > 0.5 or math.abs(oldH - high) > 0.5)
    if changed and Minimap.GetZoom and Minimap.SetZoom then
        local z = Minimap:GetZoom()
        if type(z) == "number" then
            Minimap:SetZoom(z > 0 and z - 1 or z + 1)
            Minimap:SetZoom(z)
        end
    end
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
