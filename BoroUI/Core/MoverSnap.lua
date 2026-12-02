local _, ns = ...

-- Snapping of the move mode, its guide lines and the grid (taken out of Core/Mover.lua,
-- 02.12.2026). Handles snap to the screen's edges and centre lines, to the other BoroUI handles,
-- to the grid and - new - to the edges and centres of Blizzard's visible Edit Mode systems, so
-- BoroUI's elements line up with Blizzard's like Blizzard's own do.
--
-- Blizzard's frames are only read, nothing of Edit Mode is hooked or written:
--   * which frames: EditModeManagerFrame.registeredSystemFrames (a plain list the manager keeps,
--     EditModeManager.lua RegisterSystemFrame) and a list of well-known frame names;
--   * where they stand: IsVisible, GetEffectiveAlpha, GetRect, GetEffectiveScale - widget methods
--     Edit Mode does not replace (it replaces SetPoint, ClearAllPoints, SetScale and the Show/Hide
--     family, EditModeSystemTemplates.lua OnSystemLoad). A frame whose values are secret
--     (anchored to something that shows secrets) or that is forbidden is left out.
-- The frames are collected once per visit of the move mode (Collect), their rectangles are read
-- once per drag (Begin). Only while a handle is dragged an OnUpdate runs: it compares the handle
-- with the prepared lines and shows the guide lines; it allocates nothing.
local Snap = {}
ns.MoverSnap = Snap
local Mover = ns.Mover
local IsPlain = ns.IsPlain
local abs, floor = math.abs, math.floor

local SNAP = 10

-- Frames Edit Mode may not list (Edit Mode not loaded, older clients, frames that are no system).
local NAMES = { "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "PartyFrame", "CompactRaidFrameContainer",
    "BossTargetFrameContainer", "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight",
    "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar",
    "MicroMenuContainer", "BagsBar", "MinimapCluster", "ObjectiveTrackerFrame", "ChatFrame1", "BuffFrame",
    "DebuffFrame", "PlayerCastingBarFrame", "EncounterBar", "ExtraAbilityContainer", "TalkingHeadFrame",
    "GameTooltipDefaultContainer", "MainStatusTrackingBarContainer", "DurabilityFrame", "VehicleSeatIndicator",
    "LootFrame", "DamageMeter", "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer",
    "BuffBarCooldownViewer", "EncounterTimeline" }

local frames, seen = {}, {}

local function add(f)
    if type(f) ~= "table" or seen[f] then return end
    if type(f.GetRect) ~= "function" or type(f.IsVisible) ~= "function" then return end
    seen[f] = true
    frames[#frames + 1] = f
end

-- The Blizzard frames a handle can snap to. Called when the move mode opens.
function Snap.Collect()
    wipe(frames)
    wipe(seen)
    local e = rawget(_G, "EditModeManagerFrame")
    local list = type(e) == "table" and rawget(e, "registeredSystemFrames")
    if type(list) == "table" then
        for i = 1, #list do add(list[i]) end
    end
    for i = 1, #NAMES do add(rawget(_G, NAMES[i])) end
    return #frames
end

-- Rectangle of one of Blizzard's frames in UIParent units, or nil when it is hidden, invisible,
-- forbidden or does not give plain numbers. Every value is tested before it is used.
local function measure(f)
    if type(f.IsForbidden) == "function" and f:IsForbidden() then return nil end
    local visible = f:IsVisible()
    if not IsPlain(visible) or not visible then return nil end
    if type(f.GetEffectiveAlpha) == "function" then
        local alpha = f:GetEffectiveAlpha()
        if IsPlain(alpha) and type(alpha) == "number" and alpha <= 0 then return nil end
    end
    local l, b, w, h = f:GetRect()
    local s, us = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not (IsPlain(l) and IsPlain(b) and IsPlain(w) and IsPlain(h) and IsPlain(s) and IsPlain(us)) then return nil end
    if type(l) ~= "number" or type(b) ~= "number" or type(w) ~= "number" or type(h) ~= "number"
        or type(s) ~= "number" or type(us) ~= "number" then return nil end
    if w <= 0 or h <= 0 or us <= 0 then return nil end
    local k = s / us
    return l * k, b * k, (l + w) * k, (b + h) * k
end

-- The same for a BoroUI handle (child of UIParent).
local function handleRect(o)
    local l, b, w, h = o:GetLeft(), o:GetBottom(), o:GetWidth(), o:GetHeight()
    if not (l and b and w and h) then return nil end
    return l, b, l + w, b + h
end

-- Prepared lines: xs (vertical lines: left, right, centre of every target), ys (horizontal).
local xs, ys, nx, ny = {}, {}, 0, 0
local prepared      -- the handle the lines were prepared for
local blizzard = 0  -- how many of Blizzard's frames are among them (tests, debug)

local function target(l, b, r, t)
    xs[nx + 1], xs[nx + 2], xs[nx + 3] = l, r, (l + r) / 2
    ys[ny + 1], ys[ny + 2], ys[ny + 3] = b, t, (b + t) / 2
    nx, ny = nx + 3, ny + 3
end

local function prepare(o)
    nx, ny, blizzard = 0, 0, 0
    local sw, sh = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
    target(0, 0, sw, sh)
    for _, other in pairs(Mover.Overlays() or {}) do
        if other ~= o and other:IsShown() then
            local l, b, r, t = handleRect(other)
            if l then target(l, b, r, t) end
        end
    end
    -- A frame BoroUI holds (Core/Holder.lua) is represented by its handle already.
    for i = 1, #frames do
        local ok, l, b, r, t = pcall(measure, frames[i])
        if ok and l then
            target(l, b, r, t)
            blizzard = blizzard + 1
        end
    end
    prepared = o
end

-- Smallest move within SNAP that puts one of the edges a, b, c on a prepared line or, with a
-- grid, on a grid line. Returns the move and the line it leads to (nil: none in reach).
local function best(a, b, c, list, n, step, mid)
    local d, line
    for i = 1, n do
        local t = list[i]
        local da, db, dc = t - a, t - b, t - c
        if abs(da) <= SNAP and (not d or abs(da) < abs(d)) then d, line = da, t end
        if abs(db) <= SNAP and (not d or abs(db) < abs(d)) then d, line = db, t end
        if abs(dc) <= SNAP and (not d or abs(dc) < abs(d)) then d, line = dc, t end
    end
    if step then
        local ga = mid + floor((a - mid) / step + 0.5) * step
        local gb = mid + floor((b - mid) / step + 0.5) * step
        local gc = mid + floor((c - mid) / step + 0.5) * step
        if abs(ga - a) <= SNAP and (not d or abs(ga - a) < abs(d)) then d, line = ga - a, ga end
        if abs(gb - b) <= SNAP and (not d or abs(gb - b) < abs(d)) then d, line = gb - b, gb end
        if abs(gc - c) <= SNAP and (not d or abs(gc - c) < abs(d)) then d, line = gc - c, gc end
    end
    return d or 0, line
end

-- Best shift (dx, dy) for a handle, and the lines it snaps to (x of a vertical line, y of a
-- horizontal one; nil where nothing is in reach). Outside a drag the lines are prepared here.
function Snap.Shift(o)
    local l, b, r, t = handleRect(o)
    if not l then return 0, 0 end
    if prepared ~= o then
        prepare(o)
        prepared = nil  -- only a drag keeps them (Begin)
    end
    -- With the grid on (BoroUI's, or Blizzard's in Edit Mode), its lines are snap targets too.
    local step = Mover.GridStep()
    local sw, sh = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
    local dx, lineX = best(l, r, (l + r) / 2, xs, nx, step, sw / 2)
    local dy, lineY = best(b, t, (b + t) / 2, ys, ny, step, sh / 2)
    return dx, dy, lineX, lineY
end
Mover.SnapShift = Snap.Shift
function Snap.BlizzardTargets() return blizzard end

-- Guide lines while dragging: one vertical and one horizontal line across the screen where the
-- handle would snap on release. Gold, like the grid's centre lines (the lines belong to the
-- selected element).
local guides
local function line(vertical)
    local Theme = ns.Theme
    local t = guides:CreateTexture(nil, "OVERLAY")
    t:SetTexture(Theme.bar)
    local c = Theme.color.gold
    t:SetVertexColor(c[1], c[2], c[3], 0.85)
    Theme:PixelLine(t, not vertical)
    t:Hide()
    return t
end
local function showGuides(lineX, lineY)
    if lineX then
        if guides.shownX ~= lineX then
            guides.shownX = lineX
            guides.v:ClearAllPoints()
            guides.v:SetPoint("TOP", UIParent, "TOPLEFT", lineX, 0)
            guides.v:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", lineX, 0)
            guides.v:Show()
        end
    elseif guides.shownX then
        guides.shownX = nil
        guides.v:Hide()
    end
    if lineY then
        if guides.shownY ~= lineY then
            guides.shownY = lineY
            guides.h:ClearAllPoints()
            guides.h:SetPoint("LEFT", UIParent, "BOTTOMLEFT", 0, lineY)
            guides.h:SetPoint("RIGHT", UIParent, "BOTTOMRIGHT", 0, lineY)
            guides.h:Show()
        end
    elseif guides.shownY then
        guides.shownY = nil
        guides.h:Hide()
    end
end
local function tick()
    local o = prepared
    if not o then return end
    if Mover.SnapOn() and not IsShiftKeyDown() then
        local _, _, lineX, lineY = Snap.Shift(o)
        showGuides(lineX, lineY)
    else
        showGuides(nil, nil)
    end
    -- The quick settings change sides when the element reaches an edge.
    if ns.QuickSettings then ns.QuickSettings.Follow() end
end

-- A drag begins: the lines are prepared once, the guide lines follow the handle until End.
function Snap.Begin(o)
    prepare(o)
    if not guides then
        guides = CreateFrame("Frame", nil, UIParent)
        guides:SetAllPoints(UIParent)
        guides:SetFrameStrata("TOOLTIP")
        guides.v, guides.h = line(true), line(false)
    end
    guides:Show()
    guides:SetScript("OnUpdate", tick)
end

-- The drag is over (or the move mode closed): no OnUpdate, no lines.
function Snap.End()
    prepared = nil
    if not guides then return end
    guides:SetScript("OnUpdate", nil)
    showGuides(nil, nil)
    guides:Hide()
end
function Snap.IsDragging() return prepared ~= nil end
function Snap.Guides() return guides end  -- tests

-- Grid (designer): lines every gridSize UIParent units from the screen centre, the centre lines
-- in gold. Built on demand, only while the move mode is open.
local grid
function Mover.UpdateGrid()
    local opt = ns.Config:Get("moverOptions")
    local show = Mover:IsUnlocked() and opt.grid and not Mover.EditMode()  -- Blizzard draws its own in Edit Mode
    if not show then if grid then grid:Hide() end return end
    local step = math.max(4, opt.gridSize or 16)
    if not grid then
        grid = CreateFrame("Frame", nil, UIParent)
        grid:SetAllPoints(UIParent)
        grid:SetFrameStrata("BACKGROUND")
        grid.lines = {}
    end
    for _, t in ipairs(grid.lines) do t:Hide() end
    local C = ns.Theme.color
    local n = 0
    local function line(vertical, offset, center)
        n = n + 1
        local t = grid.lines[n]
        if not t then
            t = grid:CreateTexture(nil, "BACKGROUND")
            t:SetTexture(ns.Theme.bar)
            grid.lines[n] = t
        end
        local c = center and C.gold or C.hairStrong
        t:SetVertexColor(c[1], c[2], c[3], center and 0.6 or 0.35)
        t:ClearAllPoints()
        if vertical then
            t:SetWidth(1)
            t:SetPoint("TOP", grid, "TOP", offset, 0)
            t:SetPoint("BOTTOM", grid, "BOTTOM", offset, 0)
        else
            t:SetHeight(1)
            t:SetPoint("LEFT", grid, "LEFT", 0, offset)
            t:SetPoint("RIGHT", grid, "RIGHT", 0, offset)
        end
        t:Show()
    end
    local w, h = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
    for i = 0, math.floor(w / 2 / step) do
        line(true, i * step, i == 0)
        if i > 0 then line(true, -i * step) end
    end
    for i = 0, math.floor(h / 2 / step) do
        line(false, i * step, i == 0)
        if i > 0 then line(false, -i * step) end
    end
    grid:Show()
end
