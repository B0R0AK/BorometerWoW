local _, ns = ...

-- Turning map (CVar rotateMinimap) and north mark. "edit" leaves the CVar to Edit Mode; "on" and
-- "off" are set again after Edit Mode wrote, outside combat only. The mark moves by a
-- scheduler tick while the map turns; GetPlayerFacing is nil in instances.
local N = {}
ns.MinimapNorth = N
local Theme = ns.Theme
local C = Theme.color

local INSET = 9        -- from the visible edge to the mark's centre
local TICK = 0.05      -- 20 steps a second while turning

local function cfg() return ns.Config:Get("minimap") end
local function mod() return ns:GetModule("Minimap") end

-- The CVar as a boolean.
function N.Rotating()
    if type(GetCVar) ~= "function" then return false end
    local v = GetCVar("rotateMinimap")
    return ns.IsPlain(v) and v == "1"
end

-- "edit" | "on" | "off".
local function choice()
    local r = cfg().rotate
    if r == "on" or r == "off" then return r end
    return "edit"
end

local function setCVar()
    local want = choice()
    if want == "edit" or type(SetCVar) ~= "function" then return end
    local on = want == "on"
    if N.Rotating() ~= on then SetCVar("rotateMinimap", on and "1" or "0") end
end
-- Never in combat.
function N.ApplyCVar() ns.Combat:Defer(setCVar) end

local mark, text, ticker, lastFacing

local function build()
    local M = mod()
    if mark or not M.border then return mark end
    mark = CreateFrame("Frame", nil, Minimap)
    mark:SetFrameLevel(Minimap:GetFrameLevel() + 6)
    mark:SetSize(16, 16)
    mark:Hide()
    if ns.MinimapPins then ns.MinimapPins.own[mark] = true end
    text = Theme:Display(mark, "headline", C.text)
    text:SetPoint("CENTER")
    text:SetText("N")
    local key = cfg().textEdge
    Theme:ApplyOutline(text, Theme.display, Theme.fs.base, key ~= "all" and key or nil, "OUTLINE", 2)
    return mark
end

-- Half the visible map and whether it is round.
local function extent()
    local w, h = ns.MinimapTakeover.ViewSize()
    w, h = w or 0, h or 0
    local shape = Theme.minimapShape[cfg().shape] or Theme.minimapShape.square
    -- On the wide ring the mark stands in the ring instead of on the map.
    local L = ns.MinimapLook
    local d = (L and L.RingPlate()) and L.Rim() / 2 or -INSET
    return w / 2 + d, h / 2 + d, cfg().square and shape.round == true
end

-- The mark's offset from the centre for a facing.
function N.Offset(facing, hw, hh, round)
    local sx, sy = math.sin(facing), math.cos(facing)
    if round then
        local r = math.min(hw, hh)
        return sx * r, sy * r
    end
    local t = math.huge
    if math.abs(sx) > 1e-6 then t = math.min(t, hw / math.abs(sx)) end
    if math.abs(sy) > 1e-6 then t = math.min(t, hh / math.abs(sy)) end
    if t == math.huge then t = 0 end
    return sx * t, sy * t
end

function N.Update()
    if not mark then return end
    local facing = type(GetPlayerFacing) == "function" and GetPlayerFacing() or nil
    if not ns.IsPlain(facing) or type(facing) ~= "number" then
        mark:Hide()
        lastFacing = nil
        return
    end
    mark:Show()
    if facing == lastFacing then return end
    lastFacing = facing
    local hw, hh, round = extent()
    local x, y = N.Offset(facing, hw, hh, round)
    local nx, ny = mod().Offset("north")
    x, y = x + nx, y + ny
    mark:ClearAllPoints()
    mark:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function wanted()
    return mod().started and cfg().north ~= false and N.Rotating() and Minimap:IsVisible() and true or false
end
-- The mark at rest on top: the map does not turn, the player wants it anyway.
local function resting()
    return mod().started and cfg().north ~= false and cfg().northAlways == true and not N.Rotating() and true or false
end

-- Starts or stops the tick.
function N.Watch()
    if wanted() then
        build()
        if not ticker then ticker = ns.Scheduler:Every(TICK, N.Update, N) end
        lastFacing = nil
        N.Update()
    else
        if ticker then
            ns.Scheduler:Cancel(ticker)
            ticker = nil
        end
        if resting() and build() then
            local hw, hh, round = extent()
            local x, y = N.Offset(0, hw, hh, round)
            local nx, ny = mod().Offset("north")
            x, y = x + nx, y + ny
            mark:ClearAllPoints()
            mark:SetPoint("CENTER", Minimap, "CENTER", x, y)
            mark:Show()
            lastFacing = nil
        elseif mark then
            mark:Hide()
        end
    end
end
function N.Ticking() return ticker ~= nil end
function N.Mark() return mark end  -- tests

function N.Apply()
    N.ApplyCVar()
    if mark then
        -- Over the world: thin contour and strong shadow.
        local key = cfg().textEdge
        Theme:ApplyOutline(text, Theme.display, Theme.fs.base, key ~= "all" and key or nil, "OUTLINE", 2)
    end
    N.Watch()
end

local started = false
function N.Start()
    if started then return end
    started = true
    local function again()
        C_Timer.After(0, function() ns.Debug.Guard("Minimap:Rotate", N.Apply) end)
    end
    ns.Events:Register("EDIT_MODE_LAYOUTS_UPDATED", N, again)
    ns.Events:Register("PLAYER_ENTERING_WORLD", N, again)
    ns.Events:Register("CVAR_UPDATE", N, function(_, _, name)
        if ns.IsPlain(name) and name == "rotateMinimap" then N.Watch() end
    end)
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Exit", again, N)
    end
    Minimap:HookScript("OnShow", N.Watch)
    Minimap:HookScript("OnHide", N.Watch)
    N.Apply()
end
