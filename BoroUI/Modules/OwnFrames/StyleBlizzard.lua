local _, ns = ...

-- Design "Blizzard" of BoroUI's unit frames (phase B, 02.12.2026; Styles.lua calls it after each
-- layout): BoroUI's secure frames, texts, auras and designer, dressed in Blizzard's frame art, bar
-- atlases and bar masks in Blizzard's own geometry (from Blizzard_UnitFrame's PlayerFrame.xml,
-- TargetFrame.xml, PartyFrameTemplates.xml, PetFrame.xml and TargetFrame.lua: sizes and anchor
-- offsets, nothing else taken). Width and bar heights of the settings do not apply; the scale does.
-- Fonts and colours are Blizzard's (a deliberate exception, docs/ARCHITEKTUR.md, Design).
-- Secrets: classification and power type are read only when plain; nothing of the bars is read.
local OF = ns.OwnFramesModule
local C = ns.Theme.color
local plain = ns.IsPlain

-- ---------------------------------------------------------------------------------------------
-- Blizzard's geometry per kind of frame, in the coordinates of Blizzard's frame (x right, y down
-- from its top left). ox/oy: where Blizzard's frame sits in BoroUI's (the boss frame is cut to
-- its visible part: Blizzard's is 232x100 with most of it empty). Bars: { x, y, w, h }; masks:
-- { atlas, x, y [, w, h] } from the bar's top left; texts: { x, y, width } or { point, x, y }.
-- ---------------------------------------------------------------------------------------------
local BLIZZ = {
    player = { w = 232, h = 100, prefix = "UI-HUD-UnitFrame-Player-PortraitOn", art = { "CENTER", 116, -50 },
        flash = { "CENTER", 114.5, -49 },
        portrait = { 24, -19, 60 }, portraitMask = "UI-HUD-UnitFrame-Player-Portrait-Mask",
        health = { 85, -41, 124, 19 }, healthMask = { "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Mask", -2, 6, nil, 31 },
        power = { 85, -61, 124, 10 }, powerMask = { "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana-Mask", -2, 2, 128 },
        name = { 88, -27, 96 }, level = { "TOPRIGHT", 207.5, -28 } },
    target = { w = 232, h = 100, prefix = "UI-HUD-UnitFrame-Target-PortraitOn", art = { "CENTER", 116, -50 },
        flash = { "CENTER", 116, -48 }, classification = true,
        portrait = { 148, -19, 58 }, portraitMask = "CircleMask",
        health = { 23, -40, 126, 20 }, healthMask = { "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health-Mask", -1, 6 },
        power = { 23, -61, 134, 10 }, powerMask = { "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Mana-Mask", -61, 3 },
        name = { 51, -26, 90 }, level = { "TOPLEFT", 24, -27 } },
    tot = { w = 120, h = 49, prefix = "UI-HUD-UnitFrame-TargetofTarget-PortraitOn", art = { "CENTER", 60, -24.5 },
        flash = { "TOPLEFT", 1, 0 },
        portrait = { 5, -5, 37 }, portraitMask = "CircleMask",
        health = { 44, -17, 70, 10 }, healthMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Mask", -29, 3 },
        power = { 40, -28, 74, 7 }, powerMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Mana-Mask", -27, 4 },
        name = { 44, -5, 68 } },
    party = { w = 120, h = 53, prefix = "UI-HUD-UnitFrame-Party-PortraitOn", art = { "TOPLEFT", 1, -2 },
        flash = { "TOPLEFT", 1, -2 },
        portrait = { 7, -6, 37 }, portraitMask = "CircleMask",
        health = { 45, -19, 70, 10 }, healthMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Mask", -29, 3 },
        power = { 41, -30, 74, 7 }, powerMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Mana-Mask", -27, 4 },
        name = { 46, -6, 57 } },
    boss = { w = 150, h = 60, ox = -20, oy = 18, prefix = "UI-HUD-UnitFrame-Target-Boss-Small-PortraitOff",
        art = { "CENTER", 116, -50 }, flash = { "CENTER", 104, -48 },
        health = { 61, -46, 84, 10 }, healthMask = { "UI-HUD-UnitFrame-Party-PortraitOff-Bar-Health-Mask", -21, 3 },
        power = { 61, -57, 84, 7 }, powerMask = { "UI-HUD-UnitFrame-Party-PortraitOff-Bar-Mana-Mask", -21, 5 },
        name = { 90, -33, 55 }, level = { "TOPLEFT", 63, -34 } },
}
OF.BLIZZARD = BLIZZ
local KIND = { player = "player", target = "target", focus = "target", tot = "tot", pet = "tot" }
local function kindOf(key)
    if KIND[key] then return KIND[key] end
    if key:find("^party") then return "party" end
    if key:find("^boss") then return "boss" end
end
OF.BlizzardKind = kindOf

-- An atlas the client knows (a missing one draws nothing); without the lookup: trusted.
local known = {}
local function atlasOK(name)
    if known[name] ~= nil then return known[name] end
    local ok = true
    if C_Texture and C_Texture.GetAtlasInfo then ok = C_Texture.GetAtlasInfo(name) ~= nil end
    known[name] = ok
    return ok
end

function OF.BlizzardGeometry(key, o)
    local kind = kindOf(key)
    local s = BLIZZ[kind or ""]
    if not s then return nil end
    local ox, oy = s.ox or 0, s.oy or 0
    local hp, pw, p = s.health, s.power, s.portrait
    -- The power bar keeps its on/off switch (power 0 = off); its size is Blizzard's.
    local hasPower = pw and key ~= "tot" and (o.power or 0) > 0
    return { w = s.w, h = s.h, pad = 0, head = 0, fixed = true, kind = kind, spec = s, ox = ox, oy = oy,
        small = key == "tot" or key == "pet", size = 10,
        portrait = p and p[3] or 0, portraitX = p and (p[1] + ox) or 0, portraitY = p and (p[2] + oy) or 0,
        portraitSize = p and p[3] or 0,
        health = hp[4], barX = hp[1] + ox, barY = hp[2] + oy, barW = hp[3],
        power = hasPower and pw[4] or 0, powerX = pw and (pw[1] + ox) or 0, powerY = pw and (pw[2] + oy) or 0,
        powerW = pw and pw[3] or 0 }
end

-- A hint for the settings and the designer when the chosen design ignores sizes.
function OF.FixedSizeNote()
    local S = OF.STYLES[ns.Config:Get("ownframes").style or "flat"]
    if S and S.blizzard then
        return "Design Blizzard: feste Größe wie Blizzards Fenster; Breite, Lebens- und Kraftbalken wirken hier nicht, die Skalierung schon."
    end
end


-- ---------------------------------------------------------------------------------------------
-- Blizzard
-- ---------------------------------------------------------------------------------------------
-- Everything drawn on the health bar's place takes the health mask (fill, lane, heals, shields).
local function healthMasked(f)
    local t = { f.health:GetStatusBarTexture(), f.health.lane }
    for _, b in ipairs({ f.myHeal, f.otherHeal, f.healAbsorb, f.absorb, f.overAbsorb }) do
        if b then t[#t + 1] = b:GetStatusBarTexture() end
    end
    for _, x in ipairs({ f.stripes, f.overStripes, f.overEdge }) do t[#t + 1] = x end
    return t
end
local function powerMasked(f)
    if not f.power then return {} end
    return { f.power:GetStatusBarTexture(), f.power.lane }
end

local function placeMask(mask, spec, bar)
    mask:SetAtlas(spec[1], true)
    if spec[4] then mask:SetWidth(spec[4]) end
    if spec[5] then mask:SetHeight(spec[5]) end
    mask:ClearAllPoints()
    mask:SetPoint("TOPLEFT", bar, "TOPLEFT", spec[2], spec[3])
end

local function setMasks(list, mask, on)
    for _, t in ipairs(list) do
        if t then
            if on then t:AddMaskTexture(mask) else t:RemoveMaskTexture(mask) end
        end
    end
end

local function normalColor()
    local n = NORMAL_FONT_COLOR
    if n and n.r then return n.r, n.g, n.b end
    return 1, 0.82, 0
end

local function fontObject(fs, obj)
    if fs and obj and fs.SetFontObject then fs:SetFontObject(obj) end
end

local function at(fs, f, point, x, y, g)
    fs:ClearAllPoints()
    fs:SetPoint(point, f, "TOPLEFT", x + g.ox, y + g.oy)
end

local function blizzTexts(f, g)
    local s = g.spec
    local nr, ng, nb = normalColor()
    fontObject(f.name, GameFontNormalSmall)
    f.name:SetTextColor(nr, ng, nb)
    at(f.name, f, "TOPLEFT", s.name[1], s.name[2], g)
    f.name:SetWidth(s.name[3])
    f.name:SetJustifyH("LEFT")
    fontObject(f.hpText, TextStatusBarText)
    f.hpText:SetTextColor(1, 1, 1)
    f.hpText:ClearAllPoints()
    f.hpText:SetPoint("CENTER", f.health, "CENTER", 0, 0)
    if s.level then
        fontObject(f.level, GameNormalNumberFont)
        f.level:SetTextColor(nr, ng, nb)
        at(f.level, f, s.level[1], s.level[2], s.level[3], g)
    else
        f.level:SetShown(false)
    end
    if f.powerText then
        fontObject(f.powerText, TextStatusBarText)
        f.powerText:SetTextColor(1, 1, 1)
        f.powerText:ClearAllPoints()
        f.powerText:SetPoint("CENTER", f.power, "CENTER", 0, 0)
    end
end

local function restoreTexts(f)
    f.name:SetTextColor(C.text[1], C.text[2], C.text[3])
    f.name:SetWidth(0)
    f.level:SetTextColor(C.lite[1], C.lite[2], C.lite[3])
    f.hpText:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
    if f.powerText then f.powerText:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3]) end
end

local function buildBlizz(f)
    local z = {}
    -- Frame art over the portrait (it frames it), under the bars (child frames).
    z.art = f:CreateTexture(nil, "ARTWORK", nil, 3)
    z.boss = f:CreateTexture(nil, "ARTWORK", nil, 4)
    z.star = f:CreateTexture(nil, "ARTWORK", nil, 5)
    z.healthMask = f:CreateMaskTexture()
    z.powerMask = f:CreateMaskTexture()
    z.portraitMask = f:CreateMaskTexture()
    z.portraitMask:SetAllPoints(f.portrait)
    -- Blizzard's glow atlas for threat, in the threat edge frame (shown and tinted with it).
    z.flash = f.threatEdge:CreateTexture(nil, "OVERLAY")
    f.bz = z
    return z
end

local function applyBlizzard(f, o, g, on)
    local z = f.bz
    if on then
        z = z or buildBlizz(f)
        local s = g.spec
        z.kind, z.spec, z.g, z.prefix = g.kind, s, g, s.prefix
        z.artName = s.prefix
        z.art:SetAtlas(s.prefix, true)
        z.art:ClearAllPoints()
        z.art:SetPoint(s.art[1], f, "TOPLEFT", s.art[2] + g.ox, s.art[3] + g.oy)
        z.art:SetShown(true)
        z.boss:SetShown(false)
        z.star:SetShown(false)
        z.flash:SetAtlas(s.prefix .. "-InCombat", true)
        z.flash:ClearAllPoints()
        z.flash:SetPoint(s.flash[1], f, "TOPLEFT", s.flash[2] + g.ox, s.flash[3] + g.oy)
        z.flash:SetShown(true)
        for _, p in ipairs(f.threatEdge.plates or {}) do p:SetShown(false) end
        -- Bars: Blizzard's fill atlas. The green one in the fixed colour mode, else the white
        -- status variant tinted by class, reaction or health (OwnFrames' colour modes).
        z.green = OF.ColorMode() == "fixed"
        local fill = s.prefix .. "-Bar-Health" .. (z.green and "" or "-Status")
        if not atlasOK(fill) then
            fill = z.green and "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health" or "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health-Status"
        end
        f.health:SetStatusBarTexture(fill)
        z.powerAtlas = nil
        placeMask(z.healthMask, s.healthMask, f.health)
        if f.power and s.powerMask then placeMask(z.powerMask, s.powerMask, f.power) end
        if not z.on then
            setMasks(healthMasked(f), z.healthMask, true)
            setMasks(powerMasked(f), z.powerMask, true)
        end
        -- Portrait: Blizzard's mask (the player's own shape, a circle elsewhere).
        if s.portrait then
            z.portraitMask:SetAtlas(s.portraitMask)
            if not z.portraitOn then f.portrait:AddMaskTexture(z.portraitMask) z.portraitOn = true end
            f.portrait:SetTexCoord(0, 1, 0, 1)
        elseif z.portraitOn then
            f.portrait:RemoveMaskTexture(z.portraitMask)
            z.portraitOn = false
        end
        blizzTexts(f, g)
        z.on = true
    elseif z and z.on then
        z.art:SetShown(false)
        z.boss:SetShown(false)
        z.star:SetShown(false)
        z.flash:SetShown(false)
        for _, p in ipairs(f.threatEdge.plates or {}) do p:SetShown(true) end
        setMasks(healthMasked(f), z.healthMask, false)
        setMasks(powerMasked(f), z.powerMask, false)
        if z.portraitOn then
            f.portrait:RemoveMaskTexture(z.portraitMask)
            f.portrait:SetTexCoord(0.12, 0.88, 0.12, 0.88)
            z.portraitOn = false
        end
        restoreTexts(f)
        z.on = false
    end
end

OF.ApplyBlizzard = applyBlizzard

local WHITE = { 1, 1, 1 }
function OF.HealthTint(f, c)
    local z = f.bz
    if z and z.on and z.green then return WHITE end
    return c
end

-- Blizzard's power atlas, as UnitFrameManaBar_UpdateType builds it: the frame's prefix and the
-- type's atlasElementName, else the type's own atlas, else mana (tinted by the alternative colour).
-- The atlas per frame prefix and power token is built once (power events come often).
local powerAtlas = {}
function OF.PowerLook(f, u)
    local z = f.bz
    if not (z and z.on and f.power) then return false end
    local _, token, altR, altG, altB = UnitPowerType(u)
    if not plain(token) then token = nil end
    local byToken = powerAtlas[z.prefix]
    if not byToken then
        byToken = {}
        powerAtlas[z.prefix] = byToken
    end
    local atlas, r, g, b = token and byToken[token], 1, 1, 1
    if not atlas then
        local info = token and PowerBarColor and PowerBarColor[token] or nil
        if info and info.atlasElementName then
            atlas = z.prefix .. "-Bar-" .. info.atlasElementName
        elseif info and info.atlas then
            atlas = info.atlas
        end
        if atlas and not atlasOK(atlas) then atlas = nil end
        if atlas and token then byToken[token] = atlas end
    end
    if not atlas then
        -- Unknown type: Blizzard's mana bar, the colourable one with the type's own colour.
        if plain(altR) and plain(altG) and plain(altB) and altR then
            atlas, r, g, b = byToken[1], altR, altG, altB
            if not atlas then
                atlas = z.prefix .. "-Bar-Mana-Status"
                if not atlasOK(atlas) then atlas = false end
                byToken[1] = atlas
            end
        end
        if not atlas then
            atlas, r, g, b = byToken[0], 1, 1, 1
            if not atlas then
                atlas = z.prefix .. "-Bar-Mana"
                byToken[0] = atlas
            end
        end
    end
    if z.powerAtlas ~= atlas then
        f.power:SetStatusBarTexture(atlas)
        z.powerAtlas = atlas
    end
    f.power:SetStatusBarColor(r, g, b)
    return true
end

-- Target and focus: Blizzard's art by classification (TargetFrameMixin:CheckClassification and
-- GetBossPortraitFrameData): rare frame, gold or winged gold or silver dragon, rare star. Only
-- with plain answers; a secret one keeps the plain frame.
local BOSS = {
    boss = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold-Winged", 8, -8 },
    rareelite = { "ui-hud-unitframe-target-portraiton-boss-rare-silver", -11, -8 },
    elite = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold", -11, -8 },
}
function OF.UpdateStyle(f)
    local z = f.bz
    if not (z and z.on and z.spec.classification) then return end
    local u = f.unit
    local cl = UnitClassification and UnitClassification(u)
    if not plain(cl) then cl = nil end
    local isBoss = UnitIsBossMob and UnitIsBossMob(u)
    if not plain(isBoss) then isBoss = nil end
    local rare = cl == "rare" or cl == "rareelite"
    local art = rare and "UI-HUD-UnitFrame-Target-Rare-PortraitOn" or z.prefix
    if z.artName ~= art then
        z.art:SetAtlas(art, true)
        z.artName = art
    end
    local b = (isBoss and BOSS.boss) or BOSS[cl or ""]
    if b then
        z.boss:SetAtlas(b[1], true)
        z.boss:ClearAllPoints()
        z.boss:SetPoint("TOPRIGHT", f, "TOPLEFT", z.spec.w + z.g.ox + b[2], z.g.oy + b[3])
    end
    z.boss:SetShown(b and true or false)
    if rare then
        local star = atlasOK("UnitFrame-Target-PortraitOn-Boss-Rare-Star") and "UnitFrame-Target-PortraitOn-Boss-Rare-Star"
            or "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Star"
        z.star:SetAtlas(star, true)
        z.star:ClearAllPoints()
        z.star:SetPoint("CENTER", f.portrait, "BOTTOM", 0, 0)
    end
    z.star:SetShown(rare)
end
