local _, ns = ...

-- BoroUI's own minimap frame: Blizzard's Minimap is taken out of MinimapCluster into a holder,
-- so size, scale and place are BoroUI's. The cluster stays, invisible and without mouse.
-- Needs /reload to switch (frames are reparented once at login).
local T = {}
ns.MinimapTakeover = T

local holder
-- A frame as large as the visible band that cuts off everything of the map outside it (pins of
-- other addons in the cropped part), so nobody has to search for them.
local clip, clips = nil, false

local function cfg() return ns.Config:Get("minimap") end

function T:Active() return holder ~= nil end
function T:Holder() return holder end
function T:Clips() return clips end

-- Lays out the card: map, kept band, head band (`head`) and foot bar (`foot`).
function T:Layout(head, foot)
    if not holder then return end
    local o = cfg()
    local size = math.max(120, math.min(480, o.mapSize or 220))
    local keep = (ns.Theme.minimapShape[o.shape] or ns.Theme.minimapShape.square).keep
    if not o.square then keep = 1 end
    head, foot = head or 0, foot or 0
    -- The map keeps scale 1 (an old profile's scale is undone).
    local k = 1
    Minimap:SetScale(k)
    local oldW = Minimap:GetWidth()
    Minimap:SetSize(size, size)
    -- The engine draws the old size until the zoom changes: one step away and back.
    if type(oldW) == "number" and math.abs(oldW - size) > 0.5 and Minimap.GetZoom and Minimap.SetZoom then
        local z = Minimap:GetZoom()
        if type(z) == "number" then
            Minimap:SetZoom(z > 0 and z - 1 or z + 1)
            Minimap:SetZoom(z)
        end
    end
    -- Card: map, rim and head band.
    local rim = ns.MinimapLook and ns.MinimapLook.Rim() or 3
    holder:SetSize(size + 2 * rim, size * keep + 2 * rim + head + foot)
    Minimap:ClearAllPoints()
    -- Head band above or below, the foot bar on the other side.
    local below = o.headPos == "bottom"
    local top, bottom = head, foot
    if below then top, bottom = foot, head end
    -- Only for a wide band with a head: the round map has no straight edge to cut at, and without
    -- a head the card's plates hang on the map and would be cut with it.
    local round = (ns.Theme.minimapShape[o.shape] or {}).round
    local want = o.pinClip and keep < 1 and not round and o.head and true or false
    if want and not clip then
        clip = CreateFrame("Frame", nil, holder)
        clip:SetClipsChildren(true)
    end
    if want ~= clips then
        clips = want
        -- In the clipping frame the map takes its strata (the coarse drawing order) from its parent:
        -- a frame with a strata of its own seems not to be cut by its parent.
        if Minimap.SetFixedFrameStrata then Minimap:SetFixedFrameStrata(not want) end
        Minimap:SetParent(want and clip or holder)
        if not want then Minimap:SetFrameStrata("LOW") end
        Minimap:SetFrameLevel(holder:GetFrameLevel() + 2)
    end
    local dy = (bottom - top) / 2 / k
    if want then
        clip:ClearAllPoints()
        clip:SetPoint("CENTER", holder, "CENTER", 0, dy)
        clip:SetSize(size + 2 * rim, size * keep + 2 * rim)
        Minimap:SetPoint("CENTER", clip, "CENTER", 0, 0)
    else
        Minimap:SetPoint("CENTER", holder, "CENTER", 0, dy)
    end
    holder:SetScale(math.max(0.5, math.min(2, o.mapScale or 1)))
    -- Keeps the whole square on screen (the game shifts its drawing otherwise).
    local extra = size * (1 - keep) / 2
    holder:SetClampRectInsets(0, 0, math.max(0, extra - top), -math.max(0, extra - bottom))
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
