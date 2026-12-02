local _, ns = ...

-- Turning map and north mark (Paket 3, 02.12.2026). Blizzard's CVar rotateMinimap turns the map
-- with the player (Forever: Blizzard_Minimap Camelot/Minimap.lua re-applies the map's config on
-- every change through CVarCallbackRegistry; Retail the same through Edit Mode). The CVar is also
-- an Edit Mode setting of the minimap (Enum.EditModeMinimapSetting.RotateMinimap,
-- EditModeMinimapSystemMixin:UpdateSystemSettingRotateMinimap -> MinimapCluster:SetRotateMinimap
-- -> SetCVar, Blizzard_EditMode/Shared in both clients) and is written whenever a layout is
-- applied. So, like the icon size (Extras.lua): "edit" leaves the CVar to Edit Mode; "on" and "off"
-- are BoroUI's and are set again after Edit Mode wrote its own (login, layout change, leaving Edit
-- Mode), outside combat only.
-- While the map turns, a small "N" rides on the edge of the visible map: GetPlayerFacing (radians,
-- 0 = north, counter-clockwise; nil in instances, then the mark hides). Square and cropped maps
-- lead it along the visible edge, the round map along its circle. A light ns.Scheduler tick moves
-- it, only while the map turns, the mark is wanted and the map shows; no OnUpdate.
local N = {}
ns.MinimapNorth = N
local Theme = ns.Theme
local C = Theme.color

local INSET = 9        -- from the visible edge to the mark's centre
local TICK = 0.05      -- 20 steps a second while turning

local function cfg() return ns.Config:Get("minimap") end
local function mod() return ns:GetModule("Minimap") end

-- The CVar as a boolean (plain "1"/"0"; anything else counts as off).
function N.Rotating()
    if type(GetCVar) ~= "function" then return false end
    local v = GetCVar("rotateMinimap")
    return ns.IsPlain(v) and v == "1"
end

-- BoroUI's choice: "edit" (Edit Mode rules) | "on" | "off".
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
-- After Edit Mode wrote its own value, and after a change on the page; never in combat.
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

-- Half the visible map (in the map's units) and whether it is round.
local function extent()
    local w, h = Minimap:GetWidth() or 0, Minimap:GetHeight() or 0
    local shape = Theme.minimapShape[cfg().shape] or Theme.minimapShape.square
    local keep = cfg().square and shape.keep or 1
    return w / 2 - INSET, h * keep / 2 - INSET, cfg().square and shape.round == true
end

-- The mark's offset from the map's centre for a facing: north lies `facing` clockwise from the
-- top of a map that turns with the player.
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
    mark:ClearAllPoints()
    mark:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function wanted()
    return mod().started and cfg().north ~= false and N.Rotating() and Minimap:IsVisible() and true or false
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
        if mark then mark:Hide() end
    end
end
function N.Ticking() return ticker ~= nil end
function N.Mark() return mark end  -- tests

function N.Apply()
    N.ApplyCVar()
    if mark then
        -- Over the world: Anton with a thin contour and the strong shadow, like the zone name.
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
