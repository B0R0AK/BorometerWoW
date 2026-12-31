local ns = BoroUI_NS

-- The picture in the head of the page "Namensplaketten": three invented plates drawn by the same code as
-- the real ones (Modules/Nameplates/Frame.lua): an enemy, the player's target and an elite that casts.
-- V.Paint also paints the plate of the designer (Designer.lua).
local V = {}
ns.NameplatesPreview = V
local Theme = ns.Theme

V.SAMPLES = {
    { name = "Scarlet Guard", level = 60, tone = "fair", health = 80 },
    { name = "Scarlet Guard", level = 60, tone = "fair", health = 55, target = true },
    { name = "Scarlet Commander", level = 62, tone = "hard", health = 70, kind = "elite", cast = true },
}

-- An invented cast on the plate.
function V.Cast(f) ns.Nameplates.CastSample(f, "Flash Heal", "1.2", 0.6, false) end

-- Lays the plate out after the settings and fills it. sample: name, level, tone (of the level), health, and
-- if wanted kind, target, threat, cast, mark (number of a raid symbol).
function V.Paint(f, sample, dimmed)
    local N = ns.Nameplates
    N.Layout(f)
    f.health:SetMinMaxValues(0, 100)
    f.health:SetValue(sample.health)
    f.percent:SetText(sample.health)
    f.name:SetText(sample.name)
    f.mark:SetShown(sample.mark ~= nil and N.Design().parts.mark.show)
    local set = rawget(_G, "SetRaidTargetIconTexture")
    if sample.mark and set then set(f.mark, sample.mark) end
    N.SetMode(f, false)
    N.PaintTone(f, Theme.reaction.hostile)
    N.PaintLevel(f, sample.level, Theme.difficulty[sample.tone], sample.kind)
    N.PaintTarget(f, sample.target == true, false, dimmed and not sample.target)
    N.PaintThreat(f, sample.threat and N.Config().threat and Theme.threat.danger or nil)
    if sample.cast then V.Cast(f) else N.CastHide(f) end
    f:Show()
end

function V.Build(head, page)
    local N = ns.Nameplates
    local function draw(v)
        local o, d = N.Config(), N.Design()
        if not d then
            for _, f in ipairs(v.plates) do f:Hide() end
            return 300, 60, nil, "Standard: Blizzards eigene Plaketten. BoroUI zeichnet keine, hier gibt es nichts einzustellen."
        end
        local p = d.parts
        -- Room over the bar for number and name, under it for the cast bar, at the sides for sign and symbol.
        local above = math.max(p.percent.size * 1.3, p.name.size + p.level.size + 8) + 6
        local below = p.cast.height + p.cast.size + 14
        local cell, x = d.width + 60, 0
        for i, sample in ipairs(V.SAMPLES) do
            local f = v.plates[i] or N.New(v.stage)
            v.plates[i] = f
            V.Paint(f, sample, o.dim < 1)
            -- A plate's scale also scales its own offsets: take it out again.
            local k = f.zoom / o.scale  -- the stage carries the size of all plates
            f:SetScale(k)
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", v.stage, "TOPLEFT", (x + 30) / k, -above / k)
            x = x + cell
        end
        return x, above + d.height + below, o.scale,
            not o.enabled and "Die Namensplaketten sind aus. Der Schalter steht oben neben dem Titel." or nil,
            "Ein Gegner, dein Ziel und ein Elitegegner, der zaubert. Namen und Zahlen sind erfunden."
    end
    local v = ns.HeadPreview.New(head, page, draw)
    v.plates = {}
    return v
end
