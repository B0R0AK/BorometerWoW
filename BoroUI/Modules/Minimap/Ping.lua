local _, ns = ...

-- "Wer hat gepingt" (Paket 3, 02.12.2026): on a ping on the minimap the pinging player's name
-- shows for a moment as a quiet line on the map, faded in and out by an animation group (no
-- OnUpdate). Setting pingName (default off); pingOwn shows the player's own pings too.
-- MINIMAP_PING (MinimapDocumentation.lua, Retail and Forever): SecretPayloads, HasRestrictions,
-- CallbackEvent; Blizzard's own minimap listens through RegisterEventCallback (Blizzard_Minimap
-- Minimap.lua, MinimapMixin:OnLoad), so BoroUI uses the global RegisterEventCallback (FrameScript
-- documentation; the callback gets the owner, nil here, then unitTarget, y, x).
-- The unit and the name can be secret: they are never compared, indexed or tested for content.
-- UnitName takes a secret unit (SecretArguments = "AllowedWhenTainted"), and its result goes to
-- the font string unchanged. "Own pings off" only applies when the unit token is plain and
-- UnitIsUnit answers in plain; otherwise the name shows.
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
    -- Above the map like the coordinates (the rim lies under it).
    over = CreateFrame("Frame", nil, Minimap)
    over:SetFrameLevel(Minimap:GetFrameLevel() + 4)
    over:SetAllPoints(M.border)
    over:SetAlpha(0)
    if ns.MinimapPins then ns.MinimapPins.own[over] = true end
    text = Theme:Text(over, nil, C.inkSoft, "label")
    text:SetDrawLayer("OVERLAY", 7)
    -- In and out: 0.15 s in, stand, 0.5 s out; about 2.5 s in all.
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

-- Place and outline: above the coordinates (if they show), over the world the strong shadow.
function P.Layout()
    if not over then return end
    local M = mod()
    local o = cfg()
    local lift = o.coords and 22 or 8
    -- On the round map the bottom edge is the circle's lowest point: a little higher.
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
    -- Unchanged to the font string: the name may be secret.
    local name = UnitName(unit)
    if not name then return end
    text:SetText(name)
    anim:Stop()
    anim:Play()
end

-- The global RegisterEventCallback is protected for addons ("AddOn 'BoroUI' tried to call the
-- protected function 'reg()'", reported 02.12.2026, at every login): never called. The event is
-- asked for the ordinary way, and only while the setting is on (off by default); whether the
-- client delivers it to addons then, only the game shows - if not, the line simply stays empty.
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
