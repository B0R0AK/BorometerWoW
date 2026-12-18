local _, ns = ...

-- Designs "Rund" and "Blizzard": dresses the frames after each layout and undoes the
-- dressing on a switch. Blizzard: StyleBlizzard.lua.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local CLAMP = "CLAMPTOBLACKADDITIVE"

-- Ring art (tools/gen-crest.py): anti-aliased, drawn over the portrait so its dark inner band
-- covers the mask's edge. A shape's outer edge lies at EDGE of the half texture.
local MEDIA = "Interface\\AddOns\\BoroUI\\Media\\"
local Art = { RING = MEDIA .. "uf-ring.tga", OUTER = MEDIA .. "uf-ring-outer.tga", DISC = MEDIA .. "uf-disc.tga",
    STAR = MEDIA .. "uf-star.tga", HALO = MEDIA .. "uf-rest.tga", EDGE = 0.92, GROW = 1.09 }
OF.RingArt = Art
-- Texture side for a shape whose outer edge has that diameter.
function Art.Side(diameter) return diameter / Art.EDGE end
-- A smooth texture: never snapped to the pixel grid.
function Art.Texture(f, file, layer, sub)
    local t = f:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(file)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    return t
end
-- Picks the ring picture for a ring drawn `side` wide: the full one (256 pixels) or a smaller
-- copy (128, 64). A picture drawn far smaller than it is looks jagged.
function Art.SizedFile(region, file, side)
    local _, screen = GetPhysicalScreenSize()
    local scale = region:GetEffectiveScale()
    -- Width on the monitor in real pixels.
    local px = plain(scale) and plain(screen) and scale and screen and side * scale * screen / 768 or 256
    local small = px <= 64 and 64 or px <= 128 and 128 or nil
    return small and (file:gsub("%.tga$", "-" .. small .. ".tga")) or file
end
function Art.Sized(t, file, side) t:SetTexture(Art.SizedFile(t, file, side)) end
-- The ring around a portrait of diameter d.
function Art.PlaceRing(t, portrait, d)
    local side = Art.Side(d * Art.GROW)
    Art.Sized(t, Art.RING, side)
    t:SetSize(side, side)
    t:ClearAllPoints()
    t:SetPoint("CENTER", portrait, "CENTER", 0, 0)
end

-- Round ------------------------------------------------------------------------------------------
-- Pill ends (tools/gen-media.py): a half disc per side, as a mask (a picture whose alpha cuts
-- another texture) scaled to the bar's height, and the matching outline.
Art.CAP = { MEDIA .. "uf-cap-left.tga", MEDIA .. "uf-cap-right.tga" }
Art.ARC = { MEDIA .. "uf-arc-left.tga", MEDIA .. "uf-arc-right.tga" }
local SIDE = { "LEFT", "RIGHT" }
Art.SHADOW, Art.SHADOW_EDGE = MEDIA .. "uf-shadow.tga", 0.7
-- The copy of a cap picture (128, 64 or 32 pixels) nearest to a bar `h` high on the monitor:
-- a picture drawn far smaller than it is looks jagged.
function Art.CapFile(region, file, h)
    local _, screen = GetPhysicalScreenSize()
    local scale = region:GetEffectiveScale()
    local px = plain(scale) and plain(screen) and scale and screen and h * scale * screen / 768 or 128
    local tag = px <= 40 and "-32" or px <= 80 and "-64" or nil
    return tag and (file:gsub("%.tga$", tag .. ".tga")) or file
end

-- Masks and outline of one bar, built once.
local function pill(b)
    local e = { masks = {}, lines = {} }
    for i, side in ipairs(SIDE) do
        local m = b:CreateMaskTexture()
        m:SetTexture(Art.CAP[i], "CLAMP", "CLAMP")  -- the solid half runs on over the rest of the bar
        m:SetPoint(side, b, side, 0, 0)
        e.masks[i] = m
        local arc = Art.Texture(b, Art.ARC[i], "OVERLAY", 6)
        arc:SetPoint(side, b, side, 0, 0)
        e.lines[i] = arc
    end
    for i, edge in ipairs({ "TOP", "BOTTOM" }) do
        local t = Art.Texture(b, Theme.bar, "OVERLAY", 6)
        t:SetPoint(edge, b, edge, 0, 0)
        e.lines[2 + i] = t
    end
    return e
end

-- Sizes the ends to the bar's height: half circles at any size. `near` (1 left, 2 right) is an
-- end that stays flat.
local function fitPill(b, e, near, w, h)
    -- Width and height come from the layout's numbers: a bar that holds secret values may
    -- not tell its own size.
    if not (w and h and h > 0) then return end
    local side = math.min(h, w)
    for i = 1, 2 do
        e.masks[i]:SetTexture(Art.CapFile(b, Art.CAP[i], h), "CLAMP", "CLAMP")
        e.masks[i]:SetSize(side, h)
        e.lines[i]:SetTexture(Art.CapFile(b, Art.ARC[i], h))
        e.lines[i]:SetSize(side, h)
    end
    for i, edge in ipairs({ "TOP", "BOTTOM" }) do
        local t = e.lines[2 + i]
        -- A round end is half as wide as the bar is high.
        t:SetSize(math.max(0.01, w - (near and side / 2 or side)), h / 16)
        t:ClearAllPoints()
        if near then t:SetPoint(edge .. SIDE[near], b, edge .. SIDE[near], 0, 0) else t:SetPoint(edge, b, edge, 0, 0) end
    end
end

-- Body ends (tools/gen-media.py): health and power bar as one block with rounded corners.
Art.BODY = { MEDIA .. "uf-body-left.tga", MEDIA .. "uf-body-right.tga" }

-- Masks for the whole body, `h` high from the health bar's top, and its edge: one dark block
-- behind both bars, a little larger, so the edge has no seams. The end at the ring (`near`)
-- stays flat and has no edge.
local function fitBody(f, b, e, near, w, h)
    for i = 1, 2 do
        e.masks[i]:SetTexture(Art.CapFile(b, Art.BODY[i], h), "CLAMP", "CLAMP")
        e.masks[i]:SetSize(h, h)
        e.masks[i]:ClearAllPoints()
        e.masks[i]:SetPoint("TOP" .. SIDE[i], b, "TOP" .. SIDE[i], 0, 0)
    end
    local far = 3 - near
    if not e.back then
        e.back = f:CreateTexture(nil, "BACKGROUND", nil, 1)
        e.back:SetTexture(Theme.bar)
        e.backMask = f:CreateMaskTexture()
        e.back:AddMaskTexture(e.backMask)
    end
    local out = far == 2 and 1 or -1
    e.back:ClearAllPoints()
    e.back:SetPoint("TOP" .. SIDE[far], b, "TOP" .. SIDE[far], out, 1)
    e.back:SetSize(w + 1, h + 2)
    e.backMask:SetTexture(Art.CapFile(b, Art.BODY[far], h + 2), "CLAMP", "CLAMP")
    e.backMask:SetSize(h + 2, h + 2)
    e.backMask:ClearAllPoints()
    e.backMask:SetPoint("TOP" .. SIDE[far], e.back, "TOP" .. SIDE[far], 0, 0)
end

-- Cuts fill and lane (and the shield bar over health) to the pill, or lets them go.
local function maskBar(f, b, e, on, near)
    local list = { b:GetStatusBarTexture(), b.lane }
    if b == f.health and f.absorb then
        -- Shield (also beyond full health) with its stripes, incoming heals, the light edge.
        for _, bar in ipairs({ f.absorb, f.overAbsorb, f.myHeal, f.otherHeal, f.healAbsorb }) do
            list[#list + 1] = bar:GetStatusBarTexture()
        end
        for _, t in ipairs({ f.stripes, f.overStripes, f.overEdge, f.spark }) do list[#list + 1] = t end
    end
    if b == f.health then
        -- The colour of a debuff the player can remove (DispelGlow.lua).
        for _, t in ipairs(OF.DispelGlow and OF.DispelGlow.Washes(f) or {}) do list[#list + 1] = t end
        e.on, e.near = on, near
        if on then f.healthCut = e end
    end
    for _, t in ipairs(b.shade or {}) do list[#list + 1] = t end
    -- Kept per texture: one made later (the depth, switched on afterwards) is cut too.
    e.cut = e.cut or { {}, {} }
    for i, m in ipairs(e.masks) do
        local want = on and i ~= near
        for _, t in ipairs(list) do
            if want ~= (e.cut[i][t] or false) then
                if want then t:AddMaskTexture(m) else t:RemoveMaskTexture(m) end
                e.cut[i][t] = want or nil
            end
        end
    end
    for i, t in ipairs(e.lines) do t:SetShown(on and i ~= near) end
    if e.back then e.back:SetShown(on) end
end

-- Colour of an outline by its setting: "dark", "custom" with a picked colour, else the light steel.
local function edgeOf(field, light)
    local o = ns.Config:Get("ownframes")
    if o[field] == "custom" and type(o[field .. "RGB"]) == "table" then return o[field .. "RGB"] end
    return o[field] == "dark" and C.pitch or light
end
local function edgeColor() return edgeOf("barEdge", C.ctlEdge) end
local function ringColor() return edgeOf("ringEdge", C.ctlEdgeHi) end

local function roundBars(f)
    local list = { f.health }
    if f.power then list[2] = f.power end
    return list
end

-- Cuts the health bar's textures again (one was made later).
function OF.CutHealth(f)
    local e = f.healthCut
    if e then maskBar(f, f.health, e, e.on, e.near) end
end

-- The ring casts no shadow; the texture only glows on threat.
local SHADE = 0
local function applyRound(f, o, g, on)
    local r = f.roundParts
    if on then
        if not r then
            r = {}
            r.mask = f:CreateMaskTexture()
            r.mask:SetTexture(CIRCLE, CLAMP, CLAMP)
            r.mask:SetAllPoints(f.portrait)
            r.rim = Art.Texture(f, Art.RING, "ARTWORK", 2)
            -- Level disc on the portrait's outer lower corner.
            r.lvRim = Art.Texture(f, Art.DISC, "OVERLAY", 1)
            -- A soft shadow under the ring.
            r.shadow = Art.Texture(f, Art.SHADOW, "BACKGROUND", -8)
            r.shadow:SetVertexColor(0, 0, 0, SHADE)
            -- Child frames draw over their parent's textures. Portrait and ring move onto a frame
            -- above the bars, so the bars can begin under the ring.
            r.top = CreateFrame("Frame", nil, f)
            r.top:SetAllPoints(f)
            f.roundParts = r
        end
        r.top:SetFrameLevel(f:GetFrameLevel() + 23)  -- over shields (+20 to +22), under texts (+24)
        r.top:Show()
        for _, t in ipairs({ f.portrait, r.rim, r.lvRim }) do t:SetParent(r.top) end
        local rim = ringColor()
        r.rim:SetVertexColor(rim[1], rim[2], rim[3], 1)
        if not g.bare then Art.PlaceRing(r.rim, f.portrait, g.portraitSize) end
        r.rim:SetShown(not g.bare)
        r.shadow:SetShown(not g.bare)
        if not g.bare then
            local side = g.portraitSize * Art.GROW / Art.SHADOW_EDGE
            r.shadow:SetSize(side, side)
            r.shadow:ClearAllPoints()
            r.shadow:SetPoint("CENTER", f.portrait, "CENTER", 0, -2)
        end
        if not r.on then f.portrait:AddMaskTexture(r.mask) end
        f.portrait:SetTexCoord(0, 1, 0, 1)
        -- Fill and lane cut to a pill; the lane keeps its colour setting.
        local laneC = OF.LaneColor(f.key)
        local ec = edgeColor()
        r.edges = r.edges or {}
        for _, b in ipairs(roundBars(f)) do
            b:SetStatusBarTexture(Theme.bar)
            if b.lane then
                b.lane:SetTexture(Theme.bar)
                b.lane:SetVertexColor(laneC[1], laneC[2], laneC[3], 1)
            end
            -- With a portrait both bars share the body's ends; without one each bar is a pill.
            local own, e = r.edges[b]
            if g.bare then
                if r.body then maskBar(f, b, r.body, false) end
                e = own or pill(b)
                r.edges[b] = e
                fitPill(b, e, nil, b == f.health and g.barW or g.powerW, b == f.health and g.health or g.power)
                maskBar(f, b, e, true)
            else
                if own then maskBar(f, b, own, false) end
                local near = g.mirror and 2 or 1
                r.body = r.body or { masks = { b:CreateMaskTexture(), b:CreateMaskTexture() }, lines = {} }
                e = r.body
                if b == f.health then
                    fitBody(f, b, e, near, g.barW, g.body)
                    e.back:SetVertexColor(ec[1], ec[2], ec[3], ec[4] or 1)
                end
                maskBar(f, b, e, true, near)
            end
            for _, t in ipairs(e.lines) do t:SetVertexColor(ec[1], ec[2], ec[3], ec[4] or 1) end
        end
        -- The level sits in the disc, unless the designer placed it or it is off.
        local placed = type(o.elements) == "table" and type(o.elements.level) == "table"
        local lv = not g.small and not g.bare and o.showLevel ~= false and not placed
        r.lvRim:SetShown(lv)
        if lv then
            local side, off = Art.Side(g.size + 12), math.floor(g.portraitSize * 0.14 + 0.5)
            r.lvRim:SetVertexColor(rim[1], rim[2], rim[3], 1)
            r.lvRim:SetSize(side, side)
            r.lvRim:ClearAllPoints()
            r.lvRim:SetPoint("CENTER", f.portrait, g.mirror and "BOTTOMRIGHT" or "BOTTOMLEFT", g.mirror and -off or off, off)
            f.level:ClearAllPoints()
            f.level:SetPoint("CENTER", r.lvRim, "CENTER", 0, 0)
        end
        -- The power bar lies under the health bar, so a tucked top is covered.
        if f.power then
            r.powerLevel = r.powerLevel or f.power:GetFrameLevel()
            f.power:SetFrameLevel(math.max(0, f.health:GetFrameLevel() - 1))
        end
        -- Combo points as segments at the target's ring (ClassPower.lua).
        if f.key == "target" and OF.ClassPower then
            OF.ClassPower.Ring(r.top, f.portrait, g.portraitSize * Art.GROW, not g.bare, g.mirror)
        end
        -- The target edge of a group or boss frame: a light ring around the portrait instead of
        -- the square edge. Its frame keeps taking the alpha, so a secret answer still works.
        local tr = f.targetRing
        if tr then
            if not tr.rim then
                tr.rim = Art.Texture(tr, Art.RING, "OVERLAY", 3)
                tr.rim:SetVertexColor(C.lite[1], C.lite[2], C.lite[3], 1)
            end
            tr.level = tr.level or tr:GetFrameLevel()
            tr:SetFrameLevel(r.top:GetFrameLevel() + 1)
            tr.plate:SetShown(g.bare and true or false)
            tr.rim:SetShown(not g.bare)
            if not g.bare then Art.PlaceRing(tr.rim, f.portrait, g.portraitSize) end
        end
        r.on = true
    elseif r and r.on then
        local tr = f.targetRing
        if tr and tr.rim then
            tr.rim:Hide()
            tr.plate:SetShown(true)
            tr:SetFrameLevel(tr.level)
        end
        if f.key == "target" and OF.ClassPower then OF.ClassPower.Ring(r.top, f.portrait, 0, false) end
        r.top:Hide()
        for _, t in ipairs({ f.portrait, r.rim, r.lvRim }) do t:SetParent(f) end
        r.rim:SetShown(false)
        r.lvRim:SetShown(false)
        r.shadow:SetShown(false)
        f.portrait:RemoveMaskTexture(r.mask)
        f.portrait:SetTexCoord(0.12, 0.88, 0.12, 0.88)
        if f.power and r.powerLevel then f.power:SetFrameLevel(r.powerLevel) end
        for _, b in ipairs(roundBars(f)) do
            if r.edges and r.edges[b] then maskBar(f, b, r.edges[b], false) end
            if r.body then maskBar(f, b, r.body, false) end
        end
        r.on = false
    end
end

-- Glass: both ends of the bars round, with a thin light outline.
local GLASS_EDGE = { 1, 1, 1, 0.3 }
local function applyGlass(f, g, on)
    local p = f.glassParts
    if not on and not (p and p.on) then return end
    if not p then
        p = { edges = {} }
        f.glassParts = p
    end
    for _, b in ipairs(roundBars(f)) do
        local e = p.edges[b]
        if not e then
            e = pill(b)
            p.edges[b] = e
            for _, t in ipairs(e.lines) do t:SetVertexColor(GLASS_EDGE[1], GLASS_EDGE[2], GLASS_EDGE[3], GLASS_EDGE[4]) end
        end
        if on then fitPill(b, e, nil, b == f.health and g.barW or g.powerW, b == f.health and g.health or g.power) end
        maskBar(f, b, e, on)
    end
    p.on = on
end

-- Round design: rim and bar edges take the threat colour (nil: their own). True when round.
function OF.RoundThreat(f, c)
    local r = f.roundParts
    if not (r and r.on) then return false end
    local rim = c or ringColor()
    r.rim:SetVertexColor(rim[1], rim[2], rim[3], 1)
    -- The shadow under the ring turns into a glow in the threat colour.
    if c then r.shadow:SetVertexColor(c[1], c[2], c[3], 1) else r.shadow:SetVertexColor(0, 0, 0, SHADE) end
    -- The bar edges stay calm unless asked for, or the frame shows no portrait.
    if c and ns.Config:Get("ownframes").threatRound ~= "all" and f.portrait:IsShown() then c = nil end
    local ec = c or edgeColor()
    local sets = { r.body }
    for _, e in pairs(r.edges or {}) do sets[#sets + 1] = e end
    for _, e in ipairs(sets) do
        for _, t in ipairs(e.lines) do t:SetVertexColor(ec[1], ec[2], ec[3], c and 1 or (ec[4] or 1)) end
        if e.back then e.back:SetVertexColor(ec[1], ec[2], ec[3], c and 1 or (ec[4] or 1)) end
    end
    return true
end

-- Round design: the pointer over a frame lights its ring and bar edges; leaving gives them back
-- their own colour or the threat colour. True when round.
function OF.RoundHover(f, on)
    local r = f.roundParts
    if not (r and r.on) then return false end
    if not on then
        OF.RoundThreat(f, f.threatLast and f.threatColor or nil)
        return true
    end
    local c = C.inkHi
    r.rim:SetVertexColor(c[1], c[2], c[3], 1)
    local sets = { r.body }
    for _, e in pairs(r.edges or {}) do sets[#sets + 1] = e end
    for _, e in ipairs(sets) do
        for _, t in ipairs(e.lines) do t:SetVertexColor(c[1], c[2], c[3], 1) end
        if e.back then e.back:SetVertexColor(c[1], c[2], c[3], 1) end
    end
    return true
end

-- After the layout: dress for the design, undo the other one.
function OF.LayoutStyle(f, o, g, S)
    local round = (S.round and g.round) and true or false
    local blizz = (S.blizzard and g.fixed) and true or false
    -- Undo first, then dress: both touch the portrait's mask and crop.
    local glass = (g.pill and not round and not blizz) and true or false
    if not round then applyRound(f, o, g, false) end
    applyGlass(f, g, glass)
    if not blizz and OF.ApplyBlizzard then OF.ApplyBlizzard(f, o, g, false) end
    if round then applyRound(f, o, g, true) end
    if blizz then OF.ApplyBlizzard(f, o, g, true) end
    if round or blizz then
        f.plate:SetShown(false)
        f.portraitPlate:SetShown(false)
    end
    -- The light edge at the end of the fill; Blizzard's bars have none.
    if f.spark then f.spark:SetShown(not blizz) end
    -- The layout painted the usual colours: a threat colour that is up comes back.
    if f.threatLast and round then OF.RoundThreat(f, f.threatColor) end
end

-- Designer preview: round portrait, Blizzard's art, the note on the fixed size.
function OF.StylePreview(preview, g, scale)
    local blizz, round = g.fixed and g.spec, g.round
    if preview.plate then preview.plate:SetShown(not (blizz or round)) end
    local port = preview.portrait
    if port and not preview.circle and preview.CreateMaskTexture then
        preview.circle = preview:CreateMaskTexture()
        preview.circle:SetTexture(CIRCLE, CLAMP, CLAMP)
        preview.circle:SetAllPoints(port)
    end
    if port and preview.circle then
        local want = (blizz or round) and true or false
        if want ~= preview.circleOn then
            if want then port:AddMaskTexture(preview.circle) else port:RemoveMaskTexture(preview.circle) end
            preview.circleOn = want
        end
    end
    if blizz and not preview.art then
        preview.art = preview:CreateTexture(nil, "BORDER")
    end
    if preview.art then
        preview.art:SetShown(blizz and true or false)
        if blizz then
            local s = g.spec
            preview.art:SetAtlas(s.prefix, true)
            local w, h = preview.art:GetWidth(), preview.art:GetHeight()
            if plain(w) and plain(h) and w and h and w > 0 and h > 0 then preview.art:SetSize(w * scale, h * scale) end
            preview.art:ClearAllPoints()
            preview.art:SetPoint(s.art[1], preview, "TOPLEFT", (s.art[2] + g.ox) * scale, (s.art[3] + g.oy) * scale)
        end
    end
    local canvas = preview:GetParent()
    if canvas and not preview.note then
        preview.note = Theme:Text(canvas, nil, C.dimmer, "hint")
        preview.note:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", 10, 8)
        preview.note:SetPoint("RIGHT", canvas, "RIGHT", -10, 0)
        preview.note:SetJustifyH("LEFT")
    end
    if preview.note then
        local note = OF.FixedSizeNote()
        preview.note:SetText(note and ns.L(note) or "")
        preview.note:SetShown(note ~= nil)
    end
end

-- Element register: the designs lay out before the text entries.
OF.Elements:Register({ name = "style", order = 170, layoutOrder = 20, layout = OF.LayoutStyle,
    update = function(f) if OF.UpdateStyle then OF.UpdateStyle(f) end end,
    events = { UNIT_FACTION = true, UNIT_CLASSIFICATION_CHANGED = true, UNIT_LEVEL = true } })
