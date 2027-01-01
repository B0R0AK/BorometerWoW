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

-- An invented cast on the plate. kind "locked": one that cannot be interrupted, aimed at somebody;
-- "aimed": aimed at the player; "cut": it was just interrupted.
function V.Cast(f, kind)
    local N = ns.Nameplates
    if kind == "cut" then return N.CastSampleCut(f, "Thrall", "SHAMAN") end
    if kind == "locked" then return N.CastSample(f, "Holy Fire", "1.2", 0.6, true, "Mira", "PRIEST") end
    if kind == "aimed" then return N.CastSample(f, "Flash Heal", "1.2", 0.6, false, "Mira", "PRIEST", true) end
    N.CastSample(f, "Flash Heal", "1.2", 0.6, false)
end

-- The health text for an invented share of health, as the setting "Lebenstext" asks.
local function healthText(share)
    local mode = ns.Nameplates.Config().healthText
    local value = ("%.1fK"):format(share * 0.124)
    if mode == "value" then return value end
    if mode == "both" then return ("%s \194\183 %d"):format(value, share) end
    return share
end

-- Invented icons where the real ones of an aura group would stand (the real ones are drawn by the
-- game): colour and time left, in the group's form, size, number, rows and direction.
local ICONS = { { 0.55, 0.35, 0.75, "12" }, { 0.90, 0.55, 0.20, "6" }, { 0.25, 0.60, 0.35, "3" }, { 0.35, 0.55, 0.80, "9" } }
local function auras(f, key, on)
    local N, C = ns.Nameplates, Theme.color
    local d = N.Design()
    local p = d.parts[key]
    local h = f[key]
    if not h then
        h = CreateFrame("Frame", nil, f)
        h.cells = {}
        for i, s in ipairs(ICONS) do
            local t = CreateFrame("Frame", nil, h)
            local look = { plate = N.Block(t, "BACKGROUND", 0), icon = N.Block(t, "ARTWORK", 0) }
            look.plate:SetAllPoints(t)
            look.plate:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 1)
            look.icon:SetVertexColor(s[1], s[2], s[3], 1)
            local fs = t:CreateFontString(nil, "OVERLAY")
            fs:SetPoint("BOTTOM", t, "BOTTOM", 0, -3)
            h.cells[i] = { t = t, look = look, fs = fs, text = s[4] }
        end
        f[key] = h
    end
    local slant = N.AuraSlanted(f, p)
    local n, per, left = math.min(#h.cells, p.max), N.AuraPerRow(p), p.grow == "left"
    local wide, high = p.size + (p.gap or 3), N.AuraHigh(p.size, slant)
    h:SetSize(math.max(1, math.min(n, per)) * wide, high)
    N.Place(f, h, p, N.AuraPlace(f, key, d))
    local side = left and "BOTTOMRIGHT" or "BOTTOMLEFT"
    -- From the middle: the row starts half its width left of the holder's middle.
    local mid = p.grow == "center" and (math.min(n, per) * wide - (p.gap or 3)) / 2
    for i, cell in ipairs(h.cells) do
        local col, row = (i - 1) % per, math.floor((i - 1) / per)
        cell.t:SetShown(i <= n)
        cell.t:SetSize(p.size, high)
        cell.t:ClearAllPoints()
        if mid then
            cell.t:SetPoint("BOTTOMLEFT", h, "BOTTOM", col * wide - mid, row * (high + 2))
        else
            cell.t:SetPoint(side, h, side, (left and -1 or 1) * col * wide, row * (high + 2))
        end
        ns.SlantIcon.Apply(cell.t, cell.look, p.size, slant, C.hairStrong, false)
        N.Font(cell.fs, Theme.display, (p.timeSize or 0) > 0 and p.timeSize or math.max(8, math.floor(p.size * 0.5)), C.gold)
        cell.fs:SetText(cell.text)
        cell.fs:SetShown(p.time ~= false)
    end
    h:SetShown(on and not f.nameOnly)
end

-- Lays the plate out after the settings and fills it. sample: name, level, tone (of the level), health, and
-- if wanted kind, target, focus, threat, cast ("locked": cannot be interrupted), mark (number of a raid
-- symbol), quest, hover, absorb (share of the bar), friendly (the name alone, guild: its second line),
-- combo (number of points), arrows, loot, threatText and questText (these parts show whatever the state).
-- groups: the aura groups to draw, by key.
function V.Paint(f, sample, dimmed, groups)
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
    f.soloInk = sample.friendly and N.FriendInk(Theme.reaction.player, Theme.reaction.player) or nil
    N.SetMode(f, sample.friendly == true)
    N.PaintName(f, sample.name, true)
    N.PaintTone(f, sample.friendly and Theme.reaction.player or Theme.reaction.hostile)
    N.PaintSub(f, sample.friendly and N.Config().friendly.guild and sample.guild or nil)
    N.PaintLevel(f, sample.level, Theme.difficulty[sample.tone], sample.kind)
    N.PaintTarget(f, sample.target == true, sample.focus == true, dimmed and not sample.target)
    local threat = sample.threat and N.Config().threat and Theme.threat.danger or nil
    N.PaintThreat(f, threat)
    N.PaintThreatText(f, threat, sample.threatText and 87 or nil, sample.threatText and "12.4K" or nil)
    N.PaintQuest(f, sample.quest == true)
    N.PaintQuestText(f, sample.questText and "3/8" or nil)
    N.PaintHover(f, sample.hover == true)
    if sample.arrows then
        for _, a in ipairs(f.arrows) do
            a:Show()
            N.Tint(a, Theme.color.gold)
        end
    end
    f.loot:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
    f.loot:SetShown(sample.loot == true and d.parts.loot.show)
    for _, key in ipairs(N.AURA_GROUPS) do auras(f, key, groups and groups[key] or false) end
    if sample.cast then V.Cast(f, sample.cast) else N.CastHide(f) end
    f.combo = f.combo or N.ComboNew(f)
    N.ComboLay(f.combo, f, 5)
    N.ComboFill(f.combo, sample.combo or 3)
    f.combo:SetShown(sample.combo ~= nil and d.parts.combo.show and not f.nameOnly)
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
        local groups, rows = {}, 0
        for _, key in ipairs(N.AURA_GROUPS) do
            groups[key] = N.AuraOn(key, d)
            if groups[key] then rows = math.max(rows, (key == "cc" or key == "defensive") and 2 or 1) end
        end
        for i, sample in ipairs(V.SAMPLES) do
            local f = v.plates[i] or N.New(v.stage)
            v.plates[i] = f
            -- Combo points only for a class that has them.
            sample.combo = sample.target and select(2, ns.OwnFramesModule.ClassPower.HasCombo()) and 3 or nil
            V.Paint(f, sample, o.dim < 1, sample.auras and groups or nil)
            -- A plate's scale also scales its own offsets: take it out again.
            local k = f.zoom / o.scale  -- the stage carries the size of all plates
            -- The design says how far its parts reach past the bar (the same numbers as the click area).
            local hit = f.at.hit
            above = math.max(above, hit[2] + rows * (p.auras.size + 10) + 12)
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
