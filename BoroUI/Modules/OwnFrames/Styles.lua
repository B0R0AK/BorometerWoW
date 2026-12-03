local _, ns = ...

-- Designs "Rund" and "Blizzard": dresses the frames after each layout and undoes the
-- dressing on a switch. Blizzard: StyleBlizzard.lua.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local CLAMP = "CLAMPTOBLACKADDITIVE"

-- Round ------------------------------------------------------------------------------------------
local function slice(t, m)
    if not t then return end
    if t.SetTextureSliceMargins then t:SetTextureSliceMargins(m, m, m, m) end
    if m > 0 and t.SetTextureSliceMode then
        t:SetTextureSliceMode(Enum and Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched or 0)
    end
end

local function roundBars(f)
    local list = { f.health }
    if f.power then list[2] = f.power end
    return list
end

local function applyRound(f, g, on)
    local r = f.roundParts
    if on then
        local shape = Theme.shape[5]
        if not r then
            r = {}
            r.mask = f:CreateMaskTexture()
            r.mask:SetTexture(CIRCLE, CLAMP, CLAMP)
            r.mask:SetAllPoints(f.portrait)
            r.rim = f:CreateTexture(nil, "BACKGROUND", nil, 1)
            r.rim:SetTexture(CIRCLE)
            r.rim:SetPoint("TOPLEFT", f.portrait, "TOPLEFT", -3, 3)
            r.rim:SetPoint("BOTTOMRIGHT", f.portrait, "BOTTOMRIGHT", 3, -3)
            r.gap = f:CreateTexture(nil, "BACKGROUND", nil, 2)
            r.gap:SetTexture(CIRCLE)
            r.gap:SetPoint("TOPLEFT", f.portrait, "TOPLEFT", -1, 1)
            r.gap:SetPoint("BOTTOMRIGHT", f.portrait, "BOTTOMRIGHT", 1, -1)
            f.roundParts = r
        end
        local rim, gap = C.ctlEdgeHi, C.pitch
        r.rim:SetVertexColor(rim[1], rim[2], rim[3], 1)
        r.gap:SetVertexColor(gap[1], gap[2], gap[3], 1)
        r.rim:SetShown(true)
        r.gap:SetShown(true)
        if not r.on then f.portrait:AddMaskTexture(r.mask) end
        f.portrait:SetTexCoord(0, 1, 0, 1)
        -- Fill and lane with round ends; the lane keeps its colour setting.
        local laneC = OF.LaneColor(f.key)
        for _, b in ipairs(roundBars(f)) do
            b:SetStatusBarTexture(shape.fill)
            slice(b:GetStatusBarTexture(), shape.margin)
            local lane = b.lane
            if lane then
                lane:SetTexture(shape.fill)
                lane:SetVertexColor(laneC[1], laneC[2], laneC[3], 1)
                slice(lane, shape.margin)
            end
            -- A fine rounded edge around each bar.
            r.edges = r.edges or {}
            local e = r.edges[b]
            if not e then
                e = b:CreateTexture(nil, "OVERLAY", nil, 6)
                e:SetTexture(shape.ring)
                slice(e, shape.margin)
                e:SetPoint("TOPLEFT", b, "TOPLEFT", -1, 1)
                e:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, -1)
                r.edges[b] = e
            end
            local ec = C.ctlEdge
            e:SetVertexColor(ec[1], ec[2], ec[3], ec[4] or 1)
            e:Show()
        end
        r.on = true
    elseif r and r.on then
        r.rim:SetShown(false)
        r.gap:SetShown(false)
        f.portrait:RemoveMaskTexture(r.mask)
        f.portrait:SetTexCoord(0.12, 0.88, 0.12, 0.88)
        for _, b in ipairs(roundBars(f)) do
            slice(b:GetStatusBarTexture(), 0)
            slice(b.lane, 0)
            if r.edges and r.edges[b] then r.edges[b]:Hide() end
        end
        r.on = false
    end
end

-- Forge -------------------------------------------------------------------------------------------
local function disc(f, layer, sub, c)
    local t = f:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(CIRCLE)
    t:SetVertexColor(c[1], c[2], c[3], 1)
    return t
end

local function applyForge(f, o, g, on)
    local r = f.forgeParts
    if on then
        if not r then
            r = {}
            r.box = f:CreateTexture(nil, "BACKGROUND")
            r.box:SetColorTexture(0, 0, 0, 0)
            r.plate = Theme:Plate(f, { anchor = r.box, radius = Theme.radius.popover, grad = Theme.grad.lift1,
                ring = C.hairStrong, lit = true, shadow = "soft" })
            r.mask = f:CreateMaskTexture()
            r.mask:SetTexture(CIRCLE, CLAMP, CLAMP)
            r.mask:SetAllPoints(f.portrait)
            r.rim = disc(f, "BORDER", 1, C.ctlEdgeHi)
            r.rim:SetPoint("TOPLEFT", f.portrait, "TOPLEFT", -3, 3)
            r.rim:SetPoint("BOTTOMRIGHT", f.portrait, "BOTTOMRIGHT", 3, -3)
            r.gap = disc(f, "BORDER", 2, C.pitch)
            r.gap:SetPoint("TOPLEFT", f.portrait, "TOPLEFT", -1, 1)
            r.gap:SetPoint("BOTTOMRIGHT", f.portrait, "BOTTOMRIGHT", 1, -1)
            -- Level disc on the portrait's outer lower corner.
            r.lvRim = disc(f, "OVERLAY", 1, C.ctlEdgeHi)
            r.lvFill = disc(f, "OVERLAY", 2, C.pitch)
            r.lvFill:SetPoint("TOPLEFT", r.lvRim, "TOPLEFT", 1.5, -1.5)
            r.lvFill:SetPoint("BOTTOMRIGHT", r.lvRim, "BOTTOMRIGHT", -1.5, 1.5)
            f.forgeParts = r
        end
        r.box:ClearAllPoints()
        r.box:SetPoint("TOPLEFT", f, "TOPLEFT", g.bodyX, g.bodyY)
        r.box:SetSize(g.bodyW, g.bodyH)
        r.plate:SetShown(true)
        r.rim:SetVertexColor(C.ctlEdgeHi[1], C.ctlEdgeHi[2], C.ctlEdgeHi[3], 1)
        r.rim:SetShown(true)
        r.gap:SetShown(true)
        if not r.on then f.portrait:AddMaskTexture(r.mask) end
        f.portrait:SetTexCoord(0, 1, 0, 1)
        -- The level sits in the disc, unless the designer placed it or it is off.
        local placed = type(o.elements) == "table" and type(o.elements.level) == "table"
        local lv = not g.small and o.showLevel ~= false and not placed
        r.lvRim:SetShown(lv)
        r.lvFill:SetShown(lv)
        if lv then
            local side, off = g.size + 12, math.floor(g.portraitSize * 0.14 + 0.5)
            r.lvRim:SetSize(side, side)
            r.lvRim:ClearAllPoints()
            r.lvRim:SetPoint("CENTER", f.portrait, g.mirror and "BOTTOMRIGHT" or "BOTTOMLEFT", g.mirror and -off or off, off)
            f.level:ClearAllPoints()
            f.level:SetPoint("CENTER", r.lvRim, "CENTER", 0, 0)
        end
        r.on = true
    elseif r and r.on then
        r.plate:SetShown(false)
        for _, t in ipairs({ r.rim, r.gap, r.lvRim, r.lvFill }) do t:SetShown(false) end
        f.portrait:RemoveMaskTexture(r.mask)
        f.portrait:SetTexCoord(0.12, 0.88, 0.12, 0.88)
        r.on = false
    end
end

-- Round design: rim and bar edges take the threat colour (nil: their own). True when round.
function OF.RoundThreat(f, c)
    local fg = f.forgeParts
    if fg and fg.on then
        local rim = c or C.ctlEdgeHi
        fg.rim:SetVertexColor(rim[1], rim[2], rim[3], 1)
        return true
    end
    local r = f.roundParts
    if not (r and r.on) then return false end
    local rim = c or C.ctlEdgeHi
    r.rim:SetVertexColor(rim[1], rim[2], rim[3], 1)
    local ec = c or C.ctlEdge
    for _, e in pairs(r.edges or {}) do e:SetVertexColor(ec[1], ec[2], ec[3], c and 1 or (ec[4] or 1)) end
    return true
end

-- After the layout: dress for the design, undo the other one.
function OF.LayoutStyle(f, o, g, S)
    local round = (S.round and g.round) and true or false
    local blizz = (S.blizzard and g.fixed) and true or false
    -- Undo first, then dress: both touch the portrait's mask and crop.
    local forge = (S.forge and g.forge) and true or false
    if not forge then applyForge(f, o, g, false) end
    if not round then applyRound(f, g, false) end
    if not blizz and OF.ApplyBlizzard then OF.ApplyBlizzard(f, o, g, false) end
    if round then applyRound(f, g, true) end
    if blizz then OF.ApplyBlizzard(f, o, g, true) end
    if forge then applyForge(f, o, g, true) end
    if round or blizz or forge then
        f.plate:SetShown(false)
        f.metalPlate:SetShown(false)
        f.portraitPlate:SetShown(false)
    end
    -- The light edge at the end of the fill belongs to the flat bars.
    if f.spark then f.spark:SetShown(not (round or blizz)) end
end

-- Designer preview: round portrait, Blizzard's art, the note on the fixed size.
function OF.StylePreview(preview, g, scale)
    local blizz, round = g.fixed and g.spec, g.round or g.forge
    if preview.plate then preview.plate:SetShown(not (blizz or round)) end
    if g.forge and not preview.body then
        preview.body = preview:CreateTexture(nil, "BACKGROUND")
        preview.body:SetColorTexture(C.comb2[1], C.comb2[2], C.comb2[3], 1)
    end
    if preview.body then
        preview.body:SetShown(g.forge and true or false)
        if g.forge then
            preview.body:ClearAllPoints()
            preview.body:SetPoint("TOPLEFT", preview, "TOPLEFT", g.bodyX * scale, g.bodyY * scale)
            preview.body:SetSize(g.bodyW * scale, g.bodyH * scale)
        end
    end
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
