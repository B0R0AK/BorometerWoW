local _, ns = ...

-- The zone map docked at the minimap (Paket 3, 02.12.2026): Blizzard's zone map (Blizzard_BattlefieldMap,
-- BattlefieldMapFrame and its tab BattlefieldMapTab) under or beside the minimap's card, as wide as
-- the card. Its look stays with the ZoneMap skin (Skins/ZoneMap.lua). Setting zoneDock = off |
-- below | beside (default off).
-- Read in Forever's Blizzard_BattlefieldMap (Mainline files plus Camelot/Blizzard_BattlefieldMap.lua):
-- the map (300 x 200, MapCanvasFrameTemplate, not protected, no Edit Mode system) hangs TOPLEFT at
-- the tab's BOTTOMLEFT (0, -5); the tab sits on UIParent and is moved by Blizzard (saved position,
-- Camelot's default place). Dragging the tab moves the map itself (StartMoving), clicking it moves
-- the tab. The map canvas does not follow a new size by itself (only WorldMap calls
-- OnFrameSizeChanged), so the width comes from SetScale: no Blizzard method is called and nothing
-- is written into its tables.
-- Loading: Blizzard loads the addon itself (at login when its CVar showBattlefieldMinimap is on,
-- else with its key "Zonenkarte"); BoroUI never loads it (a load from addon code would run in
-- tainted execution) and docks once it is there. Everything happens outside combat
-- (ns.Combat:Defer); switched off, map and tab go back to their points and scale.
local D = {}
ns.MinimapZoneDock = D

local GAP = 4

local function cfg() return ns.Config:Get("minimap") end
local function mod() return ns:GetModule("Minimap") end
local function frames()
    local map, tab = rawget(_G, "BattlefieldMapFrame"), rawget(_G, "BattlefieldMapTab")
    if not ns.Skin.IsWidget(map) then return nil end
    return map, ns.Skin.IsWidget(tab) and tab or nil
end

local function mode()
    local m = cfg().zoneDock
    if m == "below" or m == "beside" then return m end
    return "off"
end

local saved  -- { map = points, scale = n, tab = points } while docked
local function pointsOf(f)
    local list = {}
    for i = 1, (f:GetNumPoints() or 0) do list[i] = { f:GetPoint(i) } end
    return list
end
local function setPoints(f, list)
    f:ClearAllPoints()
    for _, p in ipairs(list) do f:SetPoint(unpack(p)) end
end

local function undock()
    if not saved then return end
    local map, tab = frames()
    if map then
        map:SetScale(saved.scale or 1)
        setPoints(map, saved.map)
    end
    if tab and saved.tab then setPoints(tab, saved.tab) end
    saved = nil
end

local function plain(v) return ns.IsPlain(v) and type(v) == "number" and v > 0 end

local function dock()
    local M = mod()
    local map, tab = frames()
    local card = M.card or M.border
    if not map then return end
    if mode() == "off" or not M.started or not card then
        undock()
        return
    end
    -- As wide as the card: the card's width on screen over the map's own width in its parent.
    local cw, cs = card:GetWidth(), card:GetEffectiveScale()
    local mw = map:GetWidth()
    local parent = map:GetParent() or UIParent
    local ps = parent and parent.GetEffectiveScale and parent:GetEffectiveScale() or 1
    if not (plain(cw) and plain(cs) and plain(mw) and plain(ps)) then return end
    if not saved then
        saved = { map = pointsOf(map), scale = map:GetScale(), tab = tab and pointsOf(tab) or nil }
    end
    local k = cw * cs / (mw * ps)
    map:SetScale(k)
    map:ClearAllPoints()
    if mode() == "below" then
        map:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -GAP / k)
    else
        -- Beside, towards the screen's middle, top edges level (like the addon tray).
        local cx = card:GetCenter()
        local sw = UIParent:GetWidth()
        local us = UIParent:GetEffectiveScale()
        if plain(cx) and plain(sw) and plain(us) and cx * cs / us < sw / 2 then
            map:SetPoint("TOPLEFT", card, "TOPRIGHT", GAP / k, 0)
        else
            map:SetPoint("TOPRIGHT", card, "TOPLEFT", -GAP / k, 0)
        end
    end
    -- The tab over the map as Blizzard hangs them (map TOPLEFT = tab BOTTOMLEFT 0, -5).
    if tab then
        tab:ClearAllPoints()
        tab:SetPoint("BOTTOMLEFT", map, "TOPLEFT", 0, 5)
    end
end

function D.Docked() return saved ~= nil end
function D.Apply() ns.Combat:Defer(ns.Debug.Guard, "Minimap:ZoneDock", dock) end

-- Blizzard's drag of the tab moves the map (or the tab): docked, both go back afterwards.
local hooked = false
local function hookTab()
    local _, tab = frames()
    if hooked or not tab then return end
    hooked = true
    local function back() if saved then D.Apply() end end
    tab:HookScript("OnDragStop", back)
    tab:HookScript("OnMouseUp", back)
end

local started = false
function D.Start()
    if started then return end
    started = true
    -- After Blizzard's own ADDON_LOADED work (it places the tab then): one frame later.
    ns.Events:Register("ADDON_LOADED", D, function(_, _, addon)
        if addon ~= "Blizzard_BattlefieldMap" then return end
        hookTab()
        C_Timer.After(0, D.Apply)
    end)
    local M = mod()
    if M.card and M.card.HookScript then
        M.card:HookScript("OnSizeChanged", function() if mode() ~= "off" then D.Apply() end end)
    end
    if frames() then hookTab() end
    D.Apply()
end
