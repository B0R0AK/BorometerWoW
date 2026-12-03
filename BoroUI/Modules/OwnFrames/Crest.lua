local _, ns = ...

-- Marks on the portrait ring of the designs "Schmiede" and "Rund", made of the ring itself:
-- a second ring for elite units, a star for rare ones, a steady glow for a boss, and a
-- breathing halo while the player rests. No attachments; own textures only.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

local MEDIA = "Interface\\AddOns\\BoroUI\\Media\\"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local K = {}
OF.Crest = K
K.HALO, K.STAR = MEDIA .. "uf-rest.tga", MEDIA .. "wp-star.tga"
K.HALO_ALPHA = 0.9
K.RING, K.INLAY = 7, 5.5  -- outer edge of the second ring and of its dark inlay, beyond the portrait
-- kind -> second ring, star, glow
K.MARKS = { elite = { ring = true }, rare = { star = true }, rareelite = { ring = true, star = true },
    boss = { ring = true, glow = true } }

local function cfg() return ns.Config:Get("ownframes") end
local function wants(key) return key == "target" or key == "focus" or key:find("^boss") ~= nil end

local function disc(f, c)
    local t = f:CreateTexture(nil, "BORDER")
    t:SetTexture(CIRCLE)
    t:SetVertexColor(c[1], c[2], c[3], 1)
    t:Hide()
    return t
end

local function build(f)
    local k = {}
    k.halo = f:CreateTexture(nil, "BORDER", nil, -2)
    k.halo:SetTexture(K.HALO)
    k.halo:SetBlendMode("ADD")
    k.halo:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], K.HALO_ALPHA)
    k.halo:Hide()
    k.anim = k.halo:CreateAnimationGroup()
    k.anim:SetLooping("BOUNCE")
    local a = k.anim:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.3)
    a:SetDuration(1.6)
    a:SetSmoothing("IN_OUT")
    k.outer = disc(f, C.ctlEdgeHi)
    k.inlay = disc(f, C.pitch)
    k.starBack = disc(f, C.pitch)
    k.star = f:CreateTexture(nil, "OVERLAY", nil, 4)
    k.star:SetTexture(K.STAR)
    k.star:SetVertexColor(C.text[1], C.text[2], C.text[3], 1)
    k.star:Hide()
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
    return K.MARKS[cl or ""] and cl or nil
end

-- The halo: breathing for rest, steady for a boss.
local function setHalo(k, mode)
    if k.haloMode == mode then return end
    k.haloMode = mode
    k.halo:SetShown(mode ~= nil)
    if mode == "rest" then k.anim:Play() else k.anim:Stop() end
    if mode == "boss" then k.halo:SetAlpha(1) end
end

function K.Update(f)
    local k = f.crest
    if not k then return end
    local c0 = cfg()
    local kind = (k.on and c0.crest ~= false and wants(f.key)) and K.Kind(f) or nil
    if k.kind ~= kind then
        k.kind = kind
        local m = K.MARKS[kind or ""] or {}
        k.outer:SetShown(m.ring == true)
        k.inlay:SetShown(m.ring == true)
        k.star:SetShown(m.star == true)
        k.starBack:SetShown(m.star == true)
    end
    local rest = false
    if k.on and f.key == "player" and c0.restGlow ~= false and type(IsResting) == "function" then
        local r = IsResting()
        rest = plain(r) and r == true
    end
    setHalo(k, (kind == "boss" and "boss") or (rest and "rest") or nil)
end

-- After the designs' layout: everything follows the portrait ring.
function K.Layout(f, o, g, S)
    local ring = (S.forge and g.forge) or (S.round and g.round)
    local k = f.crest
    if not ring or g.small then
        if k then
            k.on = false
            K.Update(f)
        end
        return
    end
    k = k or build(f)
    k.on = true
    -- Round draws its ring in the background layer, the forge above its plate.
    local layer = g.forge and "BORDER" or "BACKGROUND"
    local d = g.portraitSize
    local function around(t, sub, grow)
        t:SetDrawLayer(layer, sub)
        t:SetSize(d + grow * 2, d + grow * 2)
        t:ClearAllPoints()
        t:SetPoint("CENTER", f.portrait, "CENTER", 0, 0)
    end
    around(k.outer, -1, K.RING)
    around(k.inlay, 0, K.INLAY)
    -- The halo starts at the outermost ring; its ring lies at a fifth of the texture.
    local edge = wants(f.key) and K.RING or 3
    k.halo:SetDrawLayer(layer, -2)
    k.halo:SetSize((d + edge * 2) * 2.5, (d + edge * 2) * 2.5)
    k.halo:ClearAllPoints()
    k.halo:SetPoint("CENTER", f.portrait, "CENTER", 0, 0)
    -- The star sits on the ring like a set stone, on its upper outer side.
    local side = math.max(12, math.floor(d * 0.26 + 0.5))
    local r = (d / 2 + 3) * 0.7071
    local x = g.mirror and r or -r
    k.star:SetSize(side, side)
    k.star:ClearAllPoints()
    k.star:SetPoint("CENTER", f.portrait, "CENTER", x, r)
    k.starBack:SetDrawLayer("OVERLAY", 3)
    k.starBack:SetSize(side + 4, side + 4)
    k.starBack:ClearAllPoints()
    k.starBack:SetPoint("CENTER", k.star, "CENTER", 0, 0)
    K.Update(f)
end

OF.Elements:Register({ name = "crest", order = 175, layoutOrder = 21, layout = K.Layout, update = K.Update,
    events = { UNIT_CLASSIFICATION_CHANGED = true } })

local owner = ns.Perf.Tag({}, "OwnFrames")
ns.Events:Register("PLAYER_UPDATE_RESTING", owner, function()
    local f = rawget(_G, "BorometerUnit_player")
    if f then ns.Debug.Guard("OwnFrames:Crest", K.Update, f) end
end)
