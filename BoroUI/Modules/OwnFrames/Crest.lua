local _, ns = ...

-- Marks on the portrait ring of the design "Rund", made of the ring itself:
-- a second ring for elite units, a star for rare ones, a steady glow for a boss, and a
-- breathing halo while the player rests. No attachments; own textures only.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

local Art = OF.RingArt
local K = {}
OF.Crest = K
K.HALO_ALPHA = 0.9
K.OUTER = 1.13  -- the second ring's outer edge, as a multiple of the ring's
-- kind -> second ring, star, glow
K.MARKS = { elite = { ring = true }, rare = { star = true }, rareelite = { ring = true, star = true },
    boss = { ring = true, glow = true } }

local function cfg() return ns.Config:Get("ownframes") end
local function wants(key) return key == "target" or key == "focus" or key:find("^boss") ~= nil end

local function build(f)
    local k = {}
    k.halo = Art.Texture(f, Art.HALO, "BORDER", -2)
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
    k.outer = Art.Texture(f, Art.OUTER, "ARTWORK", 1)
    k.outer:SetVertexColor(C.ctlEdgeHi[1], C.ctlEdgeHi[2], C.ctlEdgeHi[3], 1)
    k.outer:Hide()
    k.star = Art.Texture(f, Art.STAR, "OVERLAY", 4)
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
        k.star:SetShown(m.star == true)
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
    local ring = S.round and g.round
    local k = f.crest
    if not ring or g.small or g.bare then
        if k then
            k.on = false
            K.Update(f)
        end
        return
    end
    k = k or build(f)
    k.on = true
    -- With the ring, on the frame above the bars (Styles.lua).
    local top = f.roundParts and f.roundParts.top
    if top then
        k.outer:SetParent(top)
        k.star:SetParent(top)
    end
    local d = g.portraitSize
    local ring = d * Art.GROW  -- the ring's outer diameter
    local function center(tex, side)
        tex:SetSize(side, side)
        tex:ClearAllPoints()
        tex:SetPoint("CENTER", f.portrait, "CENTER", 0, 0)
    end
    Art.Sized(k.outer, Art.OUTER, Art.Side(ring * K.OUTER))
    center(k.outer, Art.Side(ring * K.OUTER))
    -- The halo starts at the outermost ring; its ring lies at a fifth of the texture.
    center(k.halo, ring * (wants(f.key) and K.OUTER or 1) * 2.5)
    -- The star sits on the ring like a set stone, on its upper outer side.
    local side = math.max(14, math.floor(d * 0.24 + 0.5))
    local r = ring / 2 * 0.7071
    k.star:SetSize(Art.Side(side), Art.Side(side))
    k.star:ClearAllPoints()
    k.star:SetPoint("CENTER", f.portrait, "CENTER", g.mirror and r or -r, r)
    K.Update(f)
end

OF.Elements:Register({ name = "crest", order = 175, layoutOrder = 21, layout = K.Layout, update = K.Update,
    events = { UNIT_CLASSIFICATION_CHANGED = true } })

local owner = ns.Perf.Tag({}, "OwnFrames")
ns.Events:Register("PLAYER_UPDATE_RESTING", owner, function()
    local f = rawget(_G, "BorometerUnit_player")
    if f then ns.Debug.Guard("OwnFrames:Crest", K.Update, f) end
end)
