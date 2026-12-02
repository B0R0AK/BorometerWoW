local _, ns = ...

-- Designs "Rund" and "Blizzard" of BoroUI's unit frames (phase B, wish 02.12.2026: "Kann man
-- andere Arten der Frames machen? Runde Frames? Blizzard Skin?"). OwnFrames.lua keeps the frames,
-- bars, texts and events; this file only dresses them after each layout (OF.LayoutStyle) and
-- undoes its dressing when another design is chosen, so a switch needs no /reload.
--   round:    a round portrait (circle mask) in a metal ring - a light rim and a dark gap, like
--             the round icons of the damage meter -, bars with round ends (BoroUI's round shape
--             as a nine-slice on fill and lane). Heal prediction and shields stay straight.
--   blizzard: Blizzard's frame art, bar atlases and masks in Blizzard's fixed geometry, in
--             StyleBlizzard.lua (OF.ApplyBlizzard); this file decides which one dresses a frame.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local CLAMP = "CLAMPTOBLACKADDITIVE"

-- ---------------------------------------------------------------------------------------------
-- Round
-- ---------------------------------------------------------------------------------------------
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
            -- A fine rounded edge around each bar (wish 02.12.2026: "um die Texturen einen Rand,
            -- damit es sauberer aussieht"), one pixel outside the lane.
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

-- Threat in the round design: the portrait rim and the bar edges take the threat colour (nil:
-- back to their own). Returns true when the frame is round (the square edge then stays hidden).
function OF.RoundThreat(f, c)
    local r = f.roundParts
    if not (r and r.on) then return false end
    local rim = c or C.ctlEdgeHi
    r.rim:SetVertexColor(rim[1], rim[2], rim[3], 1)
    local ec = c or C.ctlEdge
    for _, e in pairs(r.edges or {}) do e:SetVertexColor(ec[1], ec[2], ec[3], c and 1 or (ec[4] or 1)) end
    return true
end

-- After OwnFrames' layout: dress the frame for its design, undo the other one.
function OF.LayoutStyle(f, o, g, S)
    local round = (S.round and g.round) and true or false
    local blizz = (S.blizzard and g.fixed) and true or false
    -- Undo first, then dress: both touch the portrait's mask and crop.
    if not round then applyRound(f, g, false) end
    if not blizz and OF.ApplyBlizzard then OF.ApplyBlizzard(f, o, g, false) end
    if round then applyRound(f, g, true) end
    if blizz then OF.ApplyBlizzard(f, o, g, true) end
    if round or blizz then
        f.plate:SetShown(false)
        f.metalPlate:SetShown(false)
        f.portraitPlate:SetShown(false)
    end
    -- The light edge at the end of the fill belongs to the flat bars.
    if f.spark then f.spark:SetShown(not (round or blizz)) end
end

-- ---------------------------------------------------------------------------------------------
-- Designer preview (Designer.lua draws plate, bars and portrait place from OF.Geometry): a round
-- portrait, Blizzard's frame art at the preview's scale, and the note on the fixed size.
-- ---------------------------------------------------------------------------------------------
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

-- Element register (Elements.lua): the round and Blizzard designs lay out first among the elements
-- (plates, masks, fonts), before the designer's text entries.
OF.Elements:Register({ name = "style", order = 170, layoutOrder = 20, layout = OF.LayoutStyle,
    update = function(f) if OF.UpdateStyle then OF.UpdateStyle(f) end end })
