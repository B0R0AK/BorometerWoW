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

-- The visible card: width of the map, height of the kept band plus the head band (`head`: its
-- height with the seam) and the foot bar of the info fields on the other side (`foot`).
function T:Layout(head, foot)
    if not holder then return end
    local o = cfg()
    local size = math.max(120, math.min(480, o.mapSize or 220))
    local keep = (ns.Theme.minimapShape[o.shape] or ns.Theme.minimapShape.square).keep
    if not o.square then keep = 1 end
    head, foot = head or 0, foot or 0
    -- Icons on the map: Minimap:SetIconScale (Extras.lua). Until 02.12.2026 the map was scaled by
    -- k and sized 1/k for that; the map keeps scale 1 now (an old profile's scale is undone here).
    local k = 1
    Minimap:SetScale(k)
    local oldW = Minimap:GetWidth()
    Minimap:SetSize(size, size)
    -- The engine keeps drawing the map in its old size until the zoom changes (a dark band stood
    -- in the enlarged map, reported 02.12.2026): one step away and back.
    if type(oldW) == "number" and math.abs(oldW - size) > 0.5 and Minimap.GetZoom and Minimap.SetZoom then
        local z = Minimap:GetZoom()
        if type(z) == "number" then
            Minimap:SetZoom(z > 0 and z - 1 or z + 1)
            Minimap:SetZoom(z)
        end
    end
    -- The card: the map, the rim on both sides (MinimapLook.Rim) and the head band with its seam.
    local rim = ns.MinimapLook and ns.MinimapLook.Rim() or 3
    holder:SetSize(size + 2 * rim, size * keep + 2 * rim + head + foot)
    Minimap:ClearAllPoints()
    -- The head band takes its height above the map, or below it (headPos "bottom"); the foot bar
    -- the other side.
    local below = o.headPos == "bottom"
    local top, bottom = head, foot
    if below then top, bottom = foot, head end
    Minimap:SetPoint("CENTER", holder, "CENTER", 0, (bottom - top) / 2 / k)
    holder:SetScale(math.max(0.5, math.min(2, o.mapScale or 1)))
    -- Keep the whole square on screen: the game draws a minimap that reaches past the screen edge
    -- shifted, which left an empty stripe (tested 30.11.2026). Insets widen the clamp rect.
    local extra = size * (1 - keep) / 2
    holder:SetClampRectInsets(0, 0, math.max(0, extra - top), -math.max(0, extra - bottom))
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
        -- HideBase: the widget's Hide, not Edit Mode's override (Core/Init.lua).
        ns.HideBase(cluster)
        cluster:HookScript("OnShow", function(self)
            if holder then ns.Combat:Defer(ns.HideBase, self) end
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
