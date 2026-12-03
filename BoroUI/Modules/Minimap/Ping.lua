local _, ns = ...

-- Shows who pinged, for a moment on the map (animation group, no OnUpdate).
-- Unit and name can be secret: never compared, indexed or tested; the name goes to the font
-- string unchanged.
local P = {}
ns.MinimapPing = P
local Theme = ns.Theme
local C = Theme.color

local function cfg() return ns.Config:Get("minimap") end
local function mod() return ns:GetModule("Minimap") end

local over, text, anim

local function build()
    local M = mod()
    if over or not M.border then return over end
    -- Above the map.
    over = CreateFrame("Frame", nil, Minimap)
    over:SetFrameLevel(Minimap:GetFrameLevel() + 4)
    over:SetAllPoints(M.border)
    over:SetAlpha(0)
    if ns.MinimapPins then ns.MinimapPins.own[over] = true end
    text = Theme:Text(over, nil, C.inkSoft, "label")
    text:SetDrawLayer("OVERLAY", 7)
    -- 0.15 s in, stand, 0.5 s out.
    anim = over:CreateAnimationGroup()
    local fadeIn = anim:CreateAnimation("Alpha")
    fadeIn:SetFromAlpha(0)
    fadeIn:SetToAlpha(1)
    fadeIn:SetDuration(0.15)
    fadeIn:SetOrder(1)
    local fadeOut = anim:CreateAnimation("Alpha")
    fadeOut:SetFromAlpha(1)
    fadeOut:SetToAlpha(0)
    fadeOut:SetDuration(0.5)
    fadeOut:SetStartDelay(2)
    fadeOut:SetOrder(2)
    anim:SetToFinalAlpha(true)
    return over
end

-- Place and outline.
function P.Layout()
    if not over then return end
    local M = mod()
    local o = cfg()
    local lift = o.coords and 22 or 8
    -- Round map: a little higher.
    if ns.MinimapLook and ns.MinimapLook.Round and ns.MinimapLook.Round() then lift = lift + 6 end
    text:ClearAllPoints()
    text:SetPoint("BOTTOM", M.border, "BOTTOM", 0, lift)
    local key = o.textEdge
    Theme:ApplyOutline(text, Theme.body, Theme.fs.sm, key ~= "all" and key or nil, "", 2)
end

-- The player's own ping, only when that can be told without touching a secret.
local function own(unit)
    if not ns.IsPlain(unit) or type(unit) ~= "string" then return false end
    if unit == "player" then return true end
    if type(UnitIsUnit) ~= "function" then return false end
    local same = UnitIsUnit(unit, "player")
    return ns.IsPlain(same) and same == true
end
P.Own = own  -- tests

function P.OnPing(unit)
    local o = cfg()
    if o.pingName ~= true or not mod().started then return end
    if o.pingOwn == false and own(unit) then return end
    if not build() then return end
    if type(UnitName) ~= "function" then return end
    -- Unchanged to the font string: may be secret.
    local name = UnitName(unit)
    if not name then return end
    text:SetText(name)
    anim:Stop()
    anim:Play()
end

-- The global RegisterEventCallback is protected for addons: never called. The event is asked
-- for the ordinary way, only while the setting is on. Untested in the game whether it arrives.
local registered = false
local function listen()
    if registered or cfg().pingName ~= true then return end
    registered = true
    ns.Events:Register("MINIMAP_PING", P, function(_, _, unit) P.OnPing(unit) end)
end
function P.Start() listen() end

function P.Apply()
    if cfg().pingName == true then
        listen()
        build()
    end
    P.Layout()
end

function P.TextForTest() return text end
function P.AnimForTest() return anim end
