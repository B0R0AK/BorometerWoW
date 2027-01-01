local _, ns = ...

-- Design "Plakat": no box, a large number and bars cut at a slant. The bars stay real status bars;
-- masks (pictures whose alpha cuts another texture) take their corners off.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color

local Slant = { LEAN = 0.36 }  -- how far an end leans, in heights of the bar (also in tools/gen-media.py)
OF.Slant = Slant
local CUT = "Interface\\AddOns\\BoroUI\\Media\\uf-cut-%s.tga"
-- The corner missing at the left and right end: leaning forward (/), or back (\) when mirrored.
local CORNER = { [false] = { CUT:format("tl"), CUT:format("br") }, [true] = { CUT:format("bl"), CUT:format("tr") } }
local SIDE = { "LEFT", "RIGHT" }
function Slant.Lean(h) return math.ceil(h * Slant.LEAN) end
-- The picture of one end (1 left, 2 right) for a drawing.
function Slant.Picture(end_, mirror) return CORNER[mirror and true or false][end_] end

-- A kit holds the masks and edges of one frame, and which texture has which mask.
function Slant.Kit(owner) return { owner = owner, masks = {}, rims = {}, cut = {} } end

-- The mask over one end (1 left, 2 right) of `region`, h high.
local function mask(kit, name, region, end_, h, mirror)
    local m = kit.masks[name]
    if not m then
        m = kit.owner:CreateMaskTexture()
        kit.masks[name] = m
    end
    -- CLAMP: the solid edge of the picture runs on over the rest of the bar.
    m:SetTexture(OF.RingArt.CapFile(kit.owner, Slant.Picture(end_, mirror), h), "CLAMP", "CLAMP")
    m:SetSize(h * (kit.slope or 1), h)  -- a narrower mask leans less
    m:ClearAllPoints()
    m:SetPoint("TOP" .. SIDE[end_], region, "TOP" .. SIDE[end_], 0, 0)
    return m
end

-- The two ends of a region, first the one its bar grows from.
function Slant.Ends(kit, name, region, h, mirror)
    local left, right = mask(kit, name .. "1", region, 1, h, mirror), mask(kit, name .. "2", region, 2, h, mirror)
    if mirror then return right, left end
    return left, right
end
-- The moving end of a bar's fill.
function Slant.Tip(kit, name, bar, h, mirror)
    return mask(kit, name, bar:GetStatusBarTexture(), mirror and 1 or 2, h, mirror)
end

local function has(list, m)
    for _, v in ipairs(list or {}) do if v == m then return true end end
end
-- Gives each texture of the plan (texture -> list of masks) exactly these masks; the others lose theirs.
function Slant.Cut(kit, plan)
    for t, on in pairs(kit.cut) do
        for m in pairs(on) do
            if not has(plan[t], m) then
                t:RemoveMaskTexture(m)
                on[m] = nil
            end
        end
    end
    for t, masks in pairs(plan) do
        local on = kit.cut[t] or {}
        kit.cut[t] = on
        for _, m in ipairs(masks) do
            if not on[m] then
                t:AddMaskTexture(m)
                on[m] = true
            end
        end
    end
end

-- A slanted block behind a bar, `out` larger on every side: its edge.
function Slant.Rim(kit, name, bar, w, h, out, mirror, owner, sub, dx)
    local t = kit.rims[name]
    if not t then
        t = (owner or kit.owner):CreateTexture(nil, "BACKGROUND", nil, sub or 0)
        t:SetTexture(Theme.bar)
        kit.rims[name] = t
    end
    -- A slanted end needs more sideways to look as thick as the top.
    local side = out * 1.5
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", bar, "TOPLEFT", (dx or 0) - side, out)
    t:SetSize(w + side * 2, h + out * 2)
    t:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 1)
    t:Show()
    return t, { Slant.Ends(kit, name .. "rim", t, h + out * 2, mirror) }
end

function Slant.Undo(kit)
    Slant.Cut(kit, {})
    for _, t in pairs(kit.rims) do t:Hide() end
end

-- Unit frames ----------------------------------------------------------------------------------------
-- Is a text on: its switch, and its entry of the designer.
function Slant.Shown(o, field, key)
    local e = type(o.elements) == "table" and o.elements[key]
    return o[field] ~= false and not (type(e) == "table" and e.show == false)
end
-- Size of the number the player set, 0 when automatic; and its room in sizes: "100" or "9,999".
function Slant.Number(o)
    local e = type(o.elements) == "table" and o.elements.health
    return type(e) == "table" and e.size or o.numberSize or 0, (o.text or ns.Config:Get("ownframes").text) == "value" and 2.2 or 1.35
end

-- Sizes and places (OF.Geometry). The number stands beside the bars, the power bar follows the slant.
function Slant.Geometry(key, o)
    if Slant.IsStack(key) then return Slant.StackGeometry(key, o) end
    if OF.IsGroupKey(key) then return Slant.GroupGeometry(key, o) end
    local small = key == "tot" or key == "pet"
    local mirror = key == "target" or key == "focus"
    local power = o.power > 0 and key ~= "tot" and math.max(4, o.power) or 0
    local gap = power > 0 and 3 or 0
    local head = Slant.Shown(o, "showLevel", "level") and 16 or 0
    local h = head + o.health + gap + power
    local number, room = 0, 0
    if Slant.Shown(o, "showHealth", "health") then
        -- A capital takes 0.86 of the size: as high as the frame, or the size the player set.
        local own, wide = Slant.Number(o)
        number = own > 0 and own or math.floor(math.max(16, math.min(h / 0.86, o.width * 0.2)))
        -- The number stands outside the bar, so it gets all the room it needs.
        room = math.ceil(number * wide) + 6
    end
    local lean = power > 0 and Slant.Lean(gap + power) or 0
    -- The set width is the bar's; the number stands outside it and makes the frame wider.
    local barW = math.max(1, o.width - lean)
    -- The power bar runs on along the slant of the health bar at both ends: one shape.
    local shorter = power > 0 and Slant.Lean(o.health) - Slant.Lean(power) or 0
    local under = lean + shorter
    local w = barW + math.max(room, lean)
    local barX = mirror and 0 or w - barW
    return { w = w, h = h, pad = 0, head = head, portrait = 0, power = power, health = o.health,
        size = math.max(9, math.min(20, math.floor(o.health * 0.6))), small = small, mirror = mirror, slant = true,
        number = number, room = room, barX = barX, barY = -head, barW = barW,
        powerX = barX + (mirror and under or -lean), powerY = -head - o.health - gap, powerW = barW - shorter, extra = gap - 1,
        portraitX = 0, portraitY = 0, portraitSize = 0 }
end

-- Name in the bar, the number beside it, class and level small above it.
function Slant.Texts(f, g)
    if g.stack then return Slant.StackTexts(f, g) end
    if g.party or g.cell then return Slant.GroupTexts(f, g) end
    local near, far, sign = g.mirror and "RIGHT" or "LEFT", g.mirror and "LEFT" or "RIGHT", g.mirror and -1 or 1
    local lean = Slant.Lean(g.health)
    f.name:SetPoint(near, f.health, near, (lean + 4) * sign, 0)
    f.name:SetPoint(far, f.health, far, -(lean + 2) * sign, 0)
    f.name:SetJustifyH(near)
    f.level:SetPoint("BOTTOM" .. near, f.health, "TOP" .. near, lean * sign, 2)
    f.hpText:SetPoint(far, f, near, (g.room - 6) * sign, 0)
end

-- "PRIESTER · 60", "ELITE · 62". A part Lua may not read is left out; the level goes unread to the text.
local KIND = { elite = "Elite", rareelite = "Elite", worldboss = "Boss", rare = "Selten" }
function Slant.LevelLine(unit, g)
    local role = Slant.RoleLine(unit, g)
    if role then return role end
    local level, isPlayer, word = UnitLevel(unit), UnitIsPlayer(unit), nil
    if ns.IsPlain(level) and level <= 0 then level = "??" end
    if g and (g.cell or g.party and not g.levelUp) then return level end  -- no room for the class
    if ns.IsPlain(isPlayer) and isPlayer then
        word = UnitClass(unit)
    elseif UnitClassification then
        local kind = UnitClassification(unit)
        word = ns.IsPlain(kind) and KIND[kind] and ns.L(KIND[kind])
    end
    if not (ns.IsPlain(word) and word) then return level end
    return ("%s · %s"):format(Theme.Upper(word), level)
end

-- Hostile units have a red number.
local function hostile(f)
    if f.stage then return f.key == "boss" end
    local r = UnitReaction(f.unit, "player")
    return ns.IsPlain(r) and r <= 3
end
function Slant.Ink(f, key)
    if key == "health" and hostile(f) then return C.neg end
    -- "Plakat 2": the small lines are quieter than number and name.
    if f.slantAt.stack and (key == "level" or key == "name" and f.slantAt.small) then return C.dim end
    return C.text
end

-- Which way the bars grow: the target's from the right. Heals and shield hang on the end of the health.
local function direct(f, mirror)
    local near, far = mirror and "RIGHT" or "LEFT", mirror and "LEFT" or "RIGHT"
    local fill = f.health:GetStatusBarTexture()
    if f.power then f.power:SetReverseFill(mirror) end
    local prev = fill
    f.health:SetReverseFill(mirror)
    for _, b in ipairs({ f.myHeal, f.otherHeal, f.absorb }) do
        b:SetReverseFill(mirror)
        if b == f.absorb and not f.predict then prev = fill end
        b:ClearAllPoints()
        b:SetPoint("TOP" .. near, prev, "TOP" .. far, 0, 0)
        prev = b:GetStatusBarTexture()
    end
    f.healAbsorb:SetReverseFill(not mirror)
    f.healAbsorb:ClearAllPoints()
    f.healAbsorb:SetPoint("TOP" .. far, fill, "TOP" .. far, 0, 0)
    f.overAbsorb:SetReverseFill(not mirror)
    f.overEdge:ClearAllPoints()
    f.overEdge:SetPoint("TOP" .. far, f.health, "TOP" .. far, 0, 0)
    f.overEdge:SetPoint("BOTTOM" .. far, f.health, "BOTTOM" .. far, 0, 0)
end

-- Heals and shield begin where the health ends, at a slant. Each is drawn by a texture that starts a
-- little earlier, under the bar before it; the real bar only moves its end and stays invisible.
local function tail(f, kit, plan, start, far, g)
    local near, away = g.mirror and "RIGHT" or "LEFT", g.mirror and "LEFT" or "RIGHT"
    local lean, prev = Slant.Lean(g.health) * (g.mirror and 1 or -1), f.health
    kit.tail = kit.tail or {}
    for i, b in ipairs({ f.myHeal, f.otherHeal, f.absorb }) do
        local t = kit.tail[i]
        if not t then
            t = f.health:CreateTexture(nil, "BORDER", nil, 4 - i)
            kit.tail[i] = t
        end
        local on = f.predict or b == f.absorb
        t:SetShown(on)
        if on then
            t:SetTexture(b.file)
            t:SetVertexColor(b.ink[1], b.ink[2], b.ink[3], b.strength)
            b:SetStatusBarColor(b.ink[1], b.ink[2], b.ink[3], 0)
            t:ClearAllPoints()
            t:SetPoint("TOP" .. near, prev:GetStatusBarTexture(), "TOP" .. away, lean, 0)
            t:SetPoint("BOTTOM" .. away, b:GetStatusBarTexture(), "BOTTOM" .. away, 0, 0)
            -- The start mask too: at no health the texture would stand out of the bar as a triangle.
            plan[t] = { Slant.Tip(kit, "tail" .. i, b, g.health, g.mirror), far, start }
            prev = b
        end
    end
    plan[f.stripes] = { kit.masks.tail3, far }
end

-- Everything that lies on the bars and has to be cut with them.
local function cutFrame(f)
    local kit, g = f.slantKit, f.slantAt
    if g.cell then return Slant.CutCell(f, kit, g) end
    local plan, h, mirror = {}, g.health, g.mirror
    local near, far = Slant.Ends(kit, "health", f.health, h, mirror)
    local tip, ends = Slant.Tip(kit, "tip", f.health, h, mirror), { near, far }
    local filled = { near, tip }
    for _, t in ipairs({ f.health.lane, f.health.shade[3], f.overAbsorb:GetStatusBarTexture(), f.overStripes, f.overEdge }) do
        plan[t] = ends
    end
    for _, t in ipairs({ f.health:GetStatusBarTexture(), f.health.shade[1], f.health.shade[2], f.health.shade[4],
        f.healAbsorb:GetStatusBarTexture() }) do plan[t] = filled end
    tail(f, kit, plan, near, far, g)
    -- The colours of a debuff to remove (DispelGlow.lua) and of a chosen buff (BuffTint.lua).
    for _, t in pairs(OF.DispelGlow and not f.stage and OF.DispelGlow.Washes(f) or {}) do plan[t] = t.onFill and filled or ends end
    for _, b in ipairs(f.buffTint and f.buffTint.buttons or {}) do plan[b.bmFill], plan[b.bmWash] = filled, ends end
    -- One edge around health and power together; it takes the threat colour.
    local on = f.power and g.power > 0
    local left = on and math.min(g.barX, g.powerX) or g.barX
    local right = on and math.max(g.barX + g.barW, g.powerX + g.powerW) or g.barX + g.barW
    local _, rim = Slant.Rim(kit, "health", f.health, right - left, on and g.barY - g.powerY + g.power or h, 2, mirror, nil, nil, left - g.barX)
    plan[kit.rims.health] = rim
    if f.power then
        local a, b = Slant.Ends(kit, "power", f.power, math.max(1, g.power), mirror)
        local end_ = Slant.Tip(kit, "powerTip", f.power, math.max(1, g.power), mirror)
        plan[f.power.lane], plan[f.power.shade[3]] = { a, b }, { a, b }
        for _, t in ipairs({ f.power:GetStatusBarTexture(), f.power.shade[1], f.power.shade[2], f.power.shade[4],
            f.manaCost and f.manaCost:GetStatusBarTexture() }) do plan[t] = { a, end_ } end
        if f.powerSpark then plan[f.powerSpark] = { a, end_ } end
        -- A dark line between the two bars, so the threat colour only runs around them.
        local line = kit.rims.gap or f.health:CreateTexture(nil, "BACKGROUND", nil, 1)
        kit.rims.gap = line
        local inset = Slant.Lean(math.max(1, g.power)) + 1
        line:SetColorTexture(C.pitch[1], C.pitch[2], C.pitch[3], 1)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", f.power, "TOPLEFT", inset, g.barY - g.health - g.powerY)
        line:SetPoint("BOTTOMRIGHT", f.power, "TOPRIGHT", -inset, 0)
        line:SetShown(on)
    end
    -- Boss frames: a light edge around the target. Its frame takes a secret answer as its alpha.
    local ring = f.targetRing
    if ring then
        local t, masks = Slant.Rim(kit, "ring", f.health, g.barW, h, 3.5, mirror, ring)
        t:SetVertexColor(C.lite[1], C.lite[2], C.lite[3], 1)
        plan[t] = masks
    end
    Slant.Cut(kit, plan)
end
Slant.CutFrame = cutFrame

-- Edge of the bars: the threat colour, the light of the pointer, or dark (nil).
function Slant.Edge(f, c)
    local col = c or C.pitch
    for _, name in ipairs({ "health" }) do
        local t = f.slantKit.rims[name]
        if t then
            OF.SetPulse(t, c ~= nil and c == f.threatColor and ns.Config:Get("ownframes").threatPulse ~= false)
            t:SetVertexColor(col[1], col[2], col[3], 1)
            t:SetAlpha(1)
        end
    end
end

-- After the layout: dress the frame, or give everything back.
function Slant.Layout(f, g)
    local ring = f.targetRing
    if g.slant then
        f.slantKit = f.slantKit or Slant.Kit(f)
        f.slant, f.slantAt, f.slantKit.slope = true, g, g.slope
        f.lowInk = Slant.WantsLowInk(f, g)
        f.healthCut = { on = true }  -- no square edge from DispelGlow.lua
        direct(f, g.mirror)
        f.spark:Hide()
        if ring then
            ring.flatLevel = ring.flatLevel or ring:GetFrameLevel()
            ring:SetFrameLevel(f:GetFrameLevel())  -- behind the bars
            ring.plate:SetShown(false)
        end
        cutFrame(f)
        Slant.Edge(f, f.threatLast and f.threatColor or nil)
    elseif f.slant then
        f.slant, f.lowInk = nil, nil
        f.healthCut.on = false
        Slant.Undo(f.slantKit)
        for _, t in ipairs(f.slantKit.tail or {}) do t:Hide() end
        direct(f, false)
        f.spark:Show()
        if ring then
            ring:SetFrameLevel(ring.flatLevel)
            ring.plate:SetShown(true)
        end
    end
end
