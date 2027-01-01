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
    { name = "Scarlet Commander", level = 62, tone = "hard", health = 70, kind = "elite", cast = true, auras = true },
}

-- An invented cast on the plate. locked: one that cannot be interrupted, aimed at somebody.
function V.Cast(f, locked)
    if locked then return ns.Nameplates.CastSample(f, "Holy Fire", "1.2", 0.6, true, "Mira") end
    ns.Nameplates.CastSample(f, "Flash Heal", "1.2", 0.6, false)
end

-- The health text for an invented share of health, as the setting "Lebenstext" asks.
local function healthText(share)
    local mode = ns.Nameplates.Config().healthText
    local value = ("%.1fK"):format(share * 0.124)
    if mode == "value" then return value end
    if mode == "both" then return ("%s \194\183 %d"):format(value, share) end
    return share
end

-- Three invented debuffs where the real ones would stand (the real ones are drawn by the game).
local DEBUFFS = { { 0.55, 0.35, 0.75, "12" }, { 0.90, 0.55, 0.20, "6" }, { 0.25, 0.60, 0.35, "3" } }
local function auras(f, on)
    local N, C = ns.Nameplates, Theme.color
    local d = N.Design()
    local p, at = d.parts.auras, f.at.auras
    local h = f.auras
    if not h then
        h = CreateFrame("Frame", nil, f)
        h.cells = {}
        for i, s in ipairs(DEBUFFS) do
            local t = N.Block(h, "ARTWORK", 0)
            t:SetVertexColor(s[1], s[2], s[3], 1)
            local fs = h:CreateFontString(nil, "OVERLAY")
            fs:SetPoint("BOTTOM", t, "BOTTOM", 0, -3)
            h.cells[i] = { t = t, fs = fs, text = s[4] }
        end
        f.auras = h
    end
    local n = math.min(#h.cells, p.max)
    -- As the real ones: wider than high, and square in the slanted designs (their lean is not drawn here).
    local high = f.slant and p.size or math.floor(p.size * 0.72 + 0.5)
    h:SetSize(math.max(1, n) * (p.size + 3), high)
    N.Place(f, h, p, at[1], at[2], at[3], at[4])
    for i, cell in ipairs(h.cells) do
        cell.t:SetShown(i <= n)
        cell.fs:SetShown(i <= n)
        cell.t:SetSize(p.size, high)
        cell.t:ClearAllPoints()
        cell.t:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", (i - 1) * (p.size + 3), 0)
        N.Font(cell.fs, Theme.display, math.max(8, math.floor(p.size * 0.5)), C.gold)
        cell.fs:SetText(cell.text)
    end
    h:SetShown(on and p.show)
end

-- Lays the plate out after the settings and fills it. sample: name, level, tone (of the level), health, and
-- if wanted kind, target, focus, threat, cast ("locked": cannot be interrupted), mark (number of a raid
-- symbol), quest, hover, absorb (share of the bar). debuffs: show the invented debuffs.
function V.Paint(f, sample, dimmed, debuffs)
    local N = ns.Nameplates
    N.Layout(f)
    local d = N.Design()
    f.health:SetMinMaxValues(0, 100)
    f.health:SetValue(sample.health)
    f.absorb:SetMinMaxValues(0, 100)
    f.absorb:SetValue(sample.absorb or 0)
    f.percent:SetText(healthText(sample.health))
    f.mark:SetShown(sample.mark ~= nil and d.parts.mark.show)
    local set = rawget(_G, "SetRaidTargetIconTexture")
    if sample.mark and set then set(f.mark, sample.mark) end
    N.PaintSize(f, sample.kind == "worldboss" and "boss" or nil)
    N.SetMode(f, false)
    N.PaintName(f, sample.name, true)
    N.PaintTone(f, Theme.reaction.hostile)
    N.PaintLevel(f, sample.level, Theme.difficulty[sample.tone], sample.kind)
    N.PaintTarget(f, sample.target == true, sample.focus == true, dimmed and not sample.target)
    N.PaintThreat(f, sample.threat and N.Config().threat and Theme.threat.danger or nil)
    N.PaintQuest(f, sample.quest == true)
    N.PaintHover(f, sample.hover == true)
    auras(f, debuffs and true or false)
    if sample.cast then V.Cast(f, sample.cast == "locked") else N.CastHide(f) end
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
        local x, above, below = 0, 0, p.cast.height + p.cast.size * 2 + 14
        for i, sample in ipairs(V.SAMPLES) do
            local f = v.plates[i] or N.New(v.stage)
            v.plates[i] = f
            V.Paint(f, sample, o.dim < 1, sample.auras and o.auras)
            -- A plate's scale also scales its own offsets: take it out again.
            local k = f.zoom / o.scale  -- the stage carries the size of all plates
            -- The design says how far its parts reach past the bar (the same numbers as the click area).
            local hit = f.at.hit
            above = math.max(above, hit[2] + (o.auras and p.auras.size + 10 or 0) + 12)
            f:SetScale(k)
            f:ClearAllPoints()
            f.previewX = x + hit[1] + 16
            x = f.previewX + f.fitted + hit[3] + 16
        end
        for _, f in ipairs(v.plates) do
            local k = f.zoom / o.scale
            f:SetPoint("TOPLEFT", v.stage, "TOPLEFT", f.previewX / k, -above / k)
        end
        return x, above + d.height + below, o.scale,
            not o.enabled and "Die Namensplaketten sind aus. Der Schalter steht oben neben dem Titel." or nil,
            "Ein Gegner, dein Ziel und ein Elitegegner, der zaubert. Namen und Zahlen sind erfunden."
    end
    local v = ns.HeadPreview.New(head, page, draw)
    v.plates = {}
    return v
end
