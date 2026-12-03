local _, ns = ...

-- Crests on the portrait ring of the designs "Schmiede" and "Rund": forged wings for elite,
-- rare and boss units, a breathing halo while the player rests. Own textures
-- (tools/gen-crest.py), drawn for a ring whose outer side is the left; mirrored by tex coords.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

local MEDIA = "Interface\\AddOns\\BoroUI\\Media\\"
local K = {}
OF.Crest = K
K.WINGS = { elite = MEDIA .. "uf-wing-elite.tga", rare = MEDIA .. "uf-wing-rare.tga",
    rareelite = MEDIA .. "uf-wing-rareelite.tga", boss = MEDIA .. "uf-wing-boss.tga" }
K.HEAT, K.REST = MEDIA .. "uf-wing-heat.tga", MEDIA .. "uf-rest.tga"
K.HEAT_ALPHA, K.REST_ALPHA = 0.8, 0.9

local function cfg() return ns.Config:Get("ownframes") end
local function wants(key) return key == "target" or key == "focus" or key:find("^boss") ~= nil end

local function build(f)
    local k = {}
    k.rest = f:CreateTexture(nil, "BORDER", nil, -2)
    k.rest:SetTexture(K.REST)
    k.rest:SetBlendMode("ADD")
    k.rest:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], K.REST_ALPHA)
    k.rest:Hide()
    k.anim = k.rest:CreateAnimationGroup()
    k.anim:SetLooping("BOUNCE")
    local a = k.anim:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.3)
    a:SetDuration(1.6)
    a:SetSmoothing("IN_OUT")
    k.wing = f:CreateTexture(nil, "BORDER", nil, -1)
    k.wing:Hide()
    k.heat = f:CreateTexture(nil, "BORDER", nil, 0)
    k.heat:SetTexture(K.HEAT)
    k.heat:SetBlendMode("ADD")
    k.heat:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], K.HEAT_ALPHA)
    k.heat:Hide()
    f.crest = k
    return k
end

-- "elite", "rare", "rareelite", "boss" or nil; only from plain answers.
function K.Kind(f)
    local u = f.unit
    local cl = UnitClassification and UnitClassification(u)
    if not plain(cl) then cl = nil end
    local boss = UnitIsBossMob and UnitIsBossMob(u)
    if (plain(boss) and boss == true) or cl == "worldboss" then return "boss" end
    return K.WINGS[cl or ""] and cl or nil
end

local function setRest(k, on)
    if k.resting == on then return end
    k.resting = on
    k.rest:SetShown(on)
    if on then k.anim:Play() else k.anim:Stop() end
end

function K.Update(f)
    local k = f.crest
    if not k then return end
    local c0 = cfg()
    local kind = (k.ring and c0.crest ~= false and wants(f.key)) and K.Kind(f) or nil
    if k.kind ~= kind then
        k.kind = kind
        if kind then
            k.wing:SetTexture(K.WINGS[kind])
            local c = kind == "rare" and C.text or C.ctlEdgeHi
            k.wing:SetVertexColor(c[1], c[2], c[3], 1)
        end
        k.wing:SetShown(kind ~= nil)
        k.heat:SetShown(kind == "boss")
    end
    local rest = false
    if k.ring and f.key == "player" and c0.restGlow ~= false and type(IsResting) == "function" then
        local r = IsResting()
        rest = plain(r) and r == true
    end
    setRest(k, rest)
end

-- After the designs' layout: size and side follow the portrait ring.
function K.Layout(f, o, g, S)
    local ring = (S.forge and g.forge) or (S.round and g.round)
    local k = f.crest
    if not ring or g.small then
        if k then
            k.ring = false
            K.Update(f)
        end
        return
    end
    k = k or build(f)
    k.ring = true
    local side = (g.portraitSize + 6) * 2.5  -- the ring is a fifth of the texture
    -- Round draws its ring in the background layer, the forge above its plate.
    local layer = g.forge and "BORDER" or "BACKGROUND"
    local l, r = g.mirror and 1 or 0, g.mirror and 0 or 1
    for i, t in ipairs({ k.rest, k.wing, k.heat }) do
        t:SetDrawLayer(layer, i - 3)
        t:SetSize(side, side)
        t:ClearAllPoints()
        t:SetPoint("CENTER", f.portrait, "CENTER", 0, 0)
        t:SetTexCoord(l, r, 0, 1)
    end
    K.Update(f)
end

OF.Elements:Register({ name = "crest", order = 175, layoutOrder = 21, layout = K.Layout, update = K.Update,
    events = { UNIT_CLASSIFICATION_CHANGED = true } })

local owner = ns.Perf.Tag({}, "OwnFrames")
ns.Events:Register("PLAYER_UPDATE_RESTING", owner, function()
    local f = rawget(_G, "BorometerUnit_player")
    if f then ns.Debug.Guard("OwnFrames:Crest", K.Update, f) end
end)
