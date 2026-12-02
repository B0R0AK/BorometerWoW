local _, ns = ...

-- Borometer's own minimap frame (wish 30.11.2026: size the minimap apart from Blizzard's menu).
-- The game has exactly one minimap widget, an addon cannot make a second one. Like other UI
-- packages (ElvUI, SexyMap) Borometer takes Blizzard's Minimap out of MinimapCluster (the Edit Mode
-- system) and puts it into its own frame: size, scale and position are then Borometer's
-- (/bm minimap, "Rahmen verschieben" and Edit Mode move it through ns.Mover). The header items
-- (zone, tracking, clock, calendar, compartment, indicators) go with it into the head band.
-- MinimapCluster stays where Edit Mode keeps it, invisible and without mouse; its Edit Mode box
-- no longer moves the map. Minimap and these items are not protected frames.
-- Switching takeover on or off needs a /reload (frames are reparented once at login).
local T = {}
ns.MinimapTakeover = T

local holder

local function cfg() return ns.Config:Get("minimap") end

function T:Active() return holder ~= nil end
function T:Holder() return holder end

-- The visible card: width of the map, height of the kept band plus the head band.
function T:Layout(head)
    if not holder then return end
    local o = cfg()
    local size = math.max(120, math.min(480, o.mapSize or 220))
    local keep = (ns.Theme.minimapShape[o.shape] or ns.Theme.minimapShape.square).keep
    if not o.square then keep = 1 end
    head = head or 0
    -- Icons on the map (wish 01.12.2026: "Icons auf der Minimap größer/kleiner"): the game draws
    -- the map's icons at a fixed size in the minimap's own units while the map fills the frame.
    -- A minimap scaled by k and sized 1/k covers the same pixels with the same map, its icons
    -- k times as big.
    local k = math.max(0.6, math.min(2, o.iconScale or 1))
    Minimap:SetScale(k)
    Minimap:SetSize(size / k, size / k)
    -- The card: the map, the rim on both sides (MinimapLook.Rim) and the head band with its seam.
    local rim = ns.MinimapLook and ns.MinimapLook.Rim() or 3
    holder:SetSize(size + 2 * rim, size * keep + 2 * rim + head)
    Minimap:ClearAllPoints()
    -- The head band takes its height above the map, or below it (headPos "bottom").
    local below = o.headPos == "bottom"
    Minimap:SetPoint("CENTER", holder, "CENTER", 0, (below and head / 2 or -head / 2) / k)
    holder:SetScale(math.max(0.5, math.min(2, o.mapScale or 1)))
    -- Keep the whole square on screen: the game draws a minimap that reaches past the screen edge
    -- shifted, which left an empty stripe (tested 30.11.2026). Insets widen the clamp rect.
    local extra = size * (1 - keep) / 2
    if below then
        holder:SetClampRectInsets(0, 0, extra, -math.max(0, extra - head))
    else
        holder:SetClampRectInsets(0, 0, math.max(0, extra - head), -extra)
    end
end

-- Reparents the map and the header items once. Returns the holder or nil (takeover off).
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
        -- The sun/moon of Forever hangs on the container that stays behind.
        if ns.Skin.IsWidget(cluster.DielFrame) then cluster.DielFrame:SetParent(holder) end
        cluster:SetAlpha(0)
        cluster:EnableMouse(false)
        -- Hidden as a whole, so Edit Mode shows no empty "Minimap" box (wish 30.11.2026). Edit
        -- Mode and Blizzard show it again through Show; OnShow hides it out of combat (the
        -- cluster is not protected, the defer only keeps it calm while fighting).
        cluster:Hide()
        cluster:HookScript("OnShow", function(self)
            if holder then ns.Combat:Defer(self.Hide, self) end
        end)
    end
    self:Layout()
    ns.Mover:Register(holder, "Minimap", { "TOPRIGHT", "TOPRIGHT", -16, -16 }, "Minimap")
    return holder
end

-- After the head band exists: the header items move into it (they were children of the cluster).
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

-- The clock is created by Blizzard_TimeManager (load on demand) on the cluster; adopt it later.
function T:AdoptLate(head)
    if not holder or not head then return end
    if ns.Skin.IsWidget(TimeManagerClockButton) and TimeManagerClockButton:GetParent() ~= head then
        TimeManagerClockButton:SetParent(head)
        TimeManagerClockButton:SetFrameLevel(head:GetFrameLevel() + 2)
    end
end
