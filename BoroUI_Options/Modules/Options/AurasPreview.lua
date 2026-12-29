local ns = BoroUI_NS
local L = ns.L

-- The picture in the head of the page "Buffs und Debuffs": icons with invented times and stacks. The
-- real buttons belong to Blizzard's aura container, so this is a drawing after the same settings
-- (PlayerAuras.lua, DispelLook.lua).
local V = {}
ns.AurasPreview = V
local Theme = ns.Theme
local C = Theme.color
local COLS, ROWS, PAD = 12, 2, 6
local ICONS = { "Spell_Nature_Regeneration", "Spell_Holy_WordFortitude", "Spell_Holy_MagicalSentry", "Spell_Nature_HealingTouch" }
-- Time in seconds, stacks, and the kind of a debuff.
local SAMPLES = { { 45, 3, "Magic" }, { 8, nil, "Curse" }, { 150, nil, "Poison" }, { 90, 2, "Disease" }, { 1800, nil, "Magic" } }

local SCENES = { { "many", "Viele" }, { "few", "Wenige" }, { "stacks", "Mit Stapeln" }, { "short", "Kurze Restzeit" } }
-- What a scene changes at an icon: { time, stacks, kind }.
local function sample(i, scene)
    local spec = SAMPLES[(i - 1) % #SAMPLES + 1]
    if scene == "stacks" then return { spec[1], i % 5 + 2, spec[3] } end
    if scene == "short" then return { 9 - i % 8, spec[2], spec[3] } end
    return spec
end

local function timeText(s, long)
    if long then
        if s < 60 then return L("%d Sek."):format(s) end
        return s % 60 == 0 and ("%d Min"):format(s / 60) or L("%d Min %d Sek."):format(math.floor(s / 60), s % 60)
    end
    return s < 60 and ("%ds"):format(s) or ("%dm"):format(math.floor(s / 60))
end

-- "all" (and nil) is the text's own face.
local function face(key, own)
    if key == nil or key == "all" then return own end
    if key == "body" then return Theme.body end
    return key == "display" and Theme.display or ns.Look:FontPath(key)
end
local function font(fs, file, size, edge)
    Theme:ApplyOutline(fs, file, size, edge ~= "all" and edge or nil, "OUTLINE")
end

local function icon(v, i)
    local b = CreateFrame("Frame", nil, v.stage)
    -- The coloured edge of a slanted debuff: a block behind the symbol.
    b.rim = b:CreateTexture(nil, "BACKGROUND", nil, -5)
    b.plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, keepRing = true, inset = -1 })
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexture("Interface\\Icons\\" .. ICONS[(i - 1) % #ICONS + 1])
    -- The swipe stands still: its dark half.
    b.swipe = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.swipe:SetTexture(Theme.bar)
    b.swipe:SetVertexColor(0, 0, 0, 0.6)
    b.swipe:SetPoint("TOPRIGHT", b.icon, "TOPRIGHT")
    b.swipe:SetPoint("BOTTOMLEFT", b.icon, "BOTTOM")
    b.glow = b:CreateTexture(nil, "ARTWORK", nil, 2)
    b.glow:SetTexture(Theme.bar)
    b.glow:SetBlendMode("ADD")
    b.glow:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.35)
    b.glow:SetAllPoints(b.icon)
    b.edges = ns.DispelLook.Edges(b, b)
    b.mark = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.mark:SetTexture(Theme.bar)
    b.mark:SetPoint("TOPRIGHT", 3, 3)
    b.timer = b:CreateFontString(nil, "OVERLAY")
    b.count = b:CreateFontString(nil, "OVERLAY")
    return b
end

local function dress(b, o, kind, spec)
    local look, d = ns.Config:Get("auralook"), ns.Config:Get("dispellook").style
    local SI, PA = ns.SlantIcon, ns.PlayerAurasModule
    local slant = ns.Config:Get("playerauras").shape == "slant"
    b:SetSize(o.size, o.size)
    if b.mask then b.swipe:RemoveMaskTexture(b.mask) end
    SI.Apply(b, b, o.size, slant, PA.SlantRing(), look.crop)
    if slant then b.swipe:AddMaskTexture(b.mask) end
    b.plate:SetRing(look.border == "accent" and C.gold or C.hairStrong, look.border == "none" and 0 or nil)
    b.swipe:SetShown(o.swipe and true or false)
    b.glow:SetShown(o.expiry and spec[1] < 10)  -- the one that is about to end
    -- The kind of a debuff: edges, a symbol, or both.
    local on = o.dispel and kind == "debuffs"
    local c = Theme.dispel[spec[3]]
    for _, t in ipairs(b.edges) do
        t:SetShown(on and d ~= "icon" and not slant)
        t:SetVertexColor(c[1], c[2], c[3], 1)
    end
    b.rim:SetShown(on and d ~= "icon" and slant)
    if slant then
        SI.Cover(b.rim, b, o.size, 2)
        b.rim:SetTexture(ns.ActionButtonSkin.Picture(b, "slant", o.size))
        b.rim:SetVertexColor(c[1], c[2], c[3], 1)
    end
    b.mark:SetShown(on and (d == "icon" or d == "bordericon"))
    b.mark:SetSize(math.max(9, o.size * 0.45), math.max(9, o.size * 0.45))
    b.mark:SetPoint("TOPRIGHT", 3 + (slant and SI.Out(o.size) or 0), 3)
    b.mark:SetVertexColor(c[1], c[2], c[3], 1)
    -- Time and stacks.
    b.timer:ClearAllPoints()
    if o.timerPos == "on" then b.timer:SetPoint("CENTER") else b.timer:SetPoint("TOP", b, "BOTTOM", slant and -SI.Out(o.size) or 0, -2) end
    font(b.timer, PA.TimerFace(o), o.timerSize, o.timerEdge)
    local ink = look.durationColor == "accent" and C.lite or look.durationColor == "white" and C.inkHi or C.inkSoft
    b.timer:SetTextColor(ink[1], ink[2], ink[3])
    b.timer:SetText(o.timer and timeText(spec[1], o.timerFormat == "long") or "")
    b.count:ClearAllPoints()
    b.count:SetPoint(o.countPos, b, o.countPos, (o.countPos:find("RIGHT") and -1 or 0) + (slant and SI.Shift(o.countPos, o.size) or 0),
        o.countPos:find("BOTTOM") and 2 or -1)
    font(b.count, face(o.countFont, Theme.display), o.countSize, o.countEdge)
    b.count:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
    b.count:SetText(spec[2] and tostring(spec[2]) or "")
end

function V.Build(head, page)
    local function draw(v, scene)
        -- "Für alle": the debuffs, they show most of the shared settings.
        local kind = page.area == "general" and "debuffs" or page.area
        local o = ns.PlayerAurasModule.KindConfig(kind)
        local cols = math.min(COLS, o.perRow)
        local count = math.min(o.max, cols * ROWS)
        local rows = math.ceil(count / cols)  -- also with few icons: the room the window keeps
        if scene == "few" then count = math.min(count, 3) end
        local below = o.timer and o.timerPos == "below"
        local line = o.size + (below and math.max(o.rowSpacing, o.timerSize + 4) or o.rowSpacing)
        local left, up = o.growX == "left", o.growY == "up"
        local pt = (up and "BOTTOM" or "TOP") .. (left and "RIGHT" or "LEFT")
        for i = 1, math.max(count, #v.icons) do
            local b = v.icons[i]
            if not b then
                b = icon(v, i)
                v.icons[i] = b
            end
            b:SetShown(i <= count)
            if i <= count then
                b:ClearAllPoints()
                b:SetPoint(pt, v.stage, pt, (i - 1) % cols * (o.size + o.spacing) * (left and -1 or 1),
                    math.floor((i - 1) / cols) * line * (up and 1 or -1) + (up and below and line - o.size or 0))
                dress(b, o, kind, sample(i, scene))
            end
        end
        v.ground:SetShown(o.bg and true or false)
        v.ground:SetFill(C.pitch, o.bgAlpha)
        local Over, first = ns.HeadPreview.Over, v.icons[1]
        Over(v.parts.icon, first)
        Over(v.parts.timer, o.timer and first.timer or nil)
        Over(v.parts.stacks, first.count)
        Over(v.parts.edge, v.icons[2] and v.icons[2]:IsShown() and v.icons[2] or nil)
        local own = ns.ModulesPage.FeatureOn("PlayerAuras")
        local reason = not own and "BoroUIs Buff-Fenster sind aus. Der Schalter steht oben neben dem Titel."
            or kind == "highlight" and not ns.Config:Get("playerauras").highlightOn and "Dieses Fenster ist ausgeschaltet." or nil
        return cols * (o.size + o.spacing) - o.spacing, (rows - 1) * line + o.size + (below and o.timerSize + 4 or 0), nil, reason
    end
    local v = ns.HeadPreview.New(head, page, draw, nil, SCENES)
    v.icons = {}
    v.ground = Theme:Plate(v.stage, { radius = Theme.radius.popover, fill = C.pitch, alpha = 0.6, ring = C.hair, inset = -PAD })
    v.Part("window", "Größe und Platz"):SetAllPoints(v.stage)
    v.Part("icon", "Darstellung", nil, { "Ablauf-Spirale", "Pulsieren vor Ablauf" })
    v.Part("edge", "Rand und Farben", nil, { "Form", "Rand", "Debuff-Typ als", "Rand in Typfarbe" })
    v.Part("timer", "Restzeit")
    v.Part("stacks", "Texte", "Stapelzahl", { "Größe der Stapelzahl" })
    return v
end
