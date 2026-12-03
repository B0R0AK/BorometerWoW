local _, ns = ...

-- Design "Blizzard": BoroUI's frames in Blizzard's frame art, atlases and fixed geometry.
-- Fonts and colours are Blizzard's here (deliberate exception). Classification and power
-- type are read only when plain.
local OF = ns.OwnFramesModule
local C = ns.Theme.color
local plain = ns.IsPlain

-- Blizzard's geometry per frame kind (x right, y down from the top left). ox/oy: offset in
-- BoroUI's frame. Bars { x, y, w, h }; masks { atlas, x, y [, w, h] } from the bar's top left;
-- name { x, y, width, height, justify }; level { point, x, y, justify } or levelCircle
-- { point, x, y } with the level centred on it; rep { atlas, x, y } is the TOPRIGHT of the
-- reaction strip; ptx: power text x offset. Retail values (Mainline XML/Lua) below.
local BLIZZ = {
    player = { w = 232, h = 100, prefix = "UI-HUD-UnitFrame-Player-PortraitOn", art = { "CENTER", 116, -50 },
        flash = { "CENTER", 114.5, -49 },
        portrait = { 24, -19, 60 }, portraitMask = "UI-HUD-UnitFrame-Player-Portrait-Mask",
        health = { 85, -41, 124, 19 }, healthMask = { "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Mask", -2, 6, nil, 31 },
        -- Blizzard sets width 128, then the atlas with its own size: the atlas size wins.
        power = { 85, -61, 124, 10 }, powerMask = { "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana-Mask", -2, 2 },
        name = { 88, -27, 96, 12, "LEFT" }, level = { "TOPRIGHT", 207.5, -28, "RIGHT" },
        levelFont = "GameNormalNumberFont",
        corner = { "UI-HUD-UnitFrame-Player-PortraitOn-CornerEmbellishment", 58.5, -53.5 } },
    target = { w = 232, h = 100, prefix = "UI-HUD-UnitFrame-Target-PortraitOn", art = { "CENTER", 116, -50 },
        flash = { "CENTER", 116, -48 }, classification = true, skull = true,
        portrait = { 148, -19, 58 }, portraitMask = "CircleMask", portraitMaskInset = { 0, -1, -1, 0 },
        health = { 23, -40, 126, 20 }, healthMask = { "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health-Mask", -1, 6 },
        power = { 23, -61, 134, 10 }, powerMask = { "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Mana-Mask", -61, 3 },
        name = { 51, -26, 90, 12, "LEFT" }, level = { "TOPLEFT", 24, -27, "CENTER" }, levelFont = "GameNormalNumberFont",
        rep = { "UI-HUD-UnitFrame-Target-PortraitOn-Type", 157, -25 }, ptx = -4 },
    tot = { w = 120, h = 49, prefix = "UI-HUD-UnitFrame-TargetofTarget-PortraitOn", art = { "CENTER", 60, -24.5 },
        -- Blizzard's target of target has no glow; this is the pet's.
        flash = { "TOPLEFT", 1, 0 },
        portrait = { 5, -5, 37 }, portraitMask = "CircleMask",
        health = { 44, -17, 70, 10 }, healthMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Mask", -29, 3 },
        power = { 40, -28, 74, 7 }, powerMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Mana-Mask", -27, 4 },
        name = { 44, -5, 68, 10, "LEFT" } },
    -- PetFrame uses the target of target art (PetFrame.xml); own kind for its few differences.
    pet = { w = 120, h = 49, prefix = "UI-HUD-UnitFrame-TargetofTarget-PortraitOn", art = { "CENTER", 60, -24.5 },
        flash = { "TOPLEFT", 1, 0 },
        portrait = { 5, -5, 37 }, portraitMask = "CircleMask",
        health = { 44, -17, 70, 10 }, healthMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Mask", -29, 3 },
        power = { 40, -28, 74, 7 }, powerMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Mana-Mask", -27, 4 },
        name = { 44, -5, 68, 10, "LEFT" }, ptx = 2 },
    party = { w = 120, h = 53, prefix = "UI-HUD-UnitFrame-Party-PortraitOn", art = { "TOPLEFT", 1, -2 },
        flash = { "TOPLEFT", 1, -2 },
        portrait = { 7, -6, 37 }, portraitMask = "CircleMask",
        health = { 45, -19, 70, 10 }, healthMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Mask", -29, 3 },
        power = { 41, -30, 74, 7 }, powerMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Mana-Mask", -27, 4 },
        name = { 46, -6, 57, 12, "LEFT" }, ptx = 2 },
    boss = { w = 150, h = 60, ox = -20, oy = 18, prefix = "UI-HUD-UnitFrame-Target-Boss-Small-PortraitOff",
        art = { "CENTER", 116, -50 }, flash = { "CENTER", 104, -48 }, skull = true,
        health = { 61, -46, 84, 10 }, healthMask = { "UI-HUD-UnitFrame-Party-PortraitOff-Bar-Health-Mask", -21, 3 },
        power = { 61, -57, 84, 7 }, powerMask = { "UI-HUD-UnitFrame-Party-PortraitOff-Bar-Mana-Mask", -21, 5 },
        name = { 90, -33, 55, 12, "LEFT" }, level = { "TOPLEFT", 63, -34, "CENTER" }, levelFont = "GameNormalNumberFont",
        rep = { "UI-HUD-UnitFrame-Target-Boss-Small-PortraitOff-Type", 146, -32 } },
}

-- WoW Forever (game type camelot) moves bars and texts in Lua (Camelot/*.lua); these fields
-- replace the Retail ones there.
local FOREVER = WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
local CAMELOT = {
    player = { flash = { "CENTER", 116, -50 },
        health = { 87, -43, 124, 20 }, healthMask = { "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Mask", -2, 6, nil, 32 },
        power = { 87, -61, 124, 10 },
        name = { 91, -31, 116, 12, "CENTER" }, level = false, levelCircle = { "BOTTOMLEFT", 13, -93 },
        levelFont = "WhiteLargeNumberFont", levelWhite = true },
    target = { flash = { "CENTER", 115, -49 },
        health = { 21, -41, 126, 20 }, power = { 17, -60, 134, 10 },
        name = { 24, -30, 117, 12, "CENTER" }, level = false, levelCircle = { "BOTTOMRIGHT", 219, -93 },
        levelFont = "WhiteLargeNumberFont", rep = { "UI-HUD-UnitFrame-Target-PortraitOn-Type", 150, -26 }, ptx = 0 },
    tot = { health = { 45, -17.5, 70, 11 }, healthMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Mask", -28, 3 },
        power = { 42, -29.5, 78, 7 }, name = { 44, -6, 68, 10, "CENTER" } },
    pet = { flash = { "TOPLEFT", 0, 0 },
        health = { 45, -17.5, 70, 11 }, healthMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Mask", -28, 3 },
        power = { 42, -29.5, 77, 7 }, name = { 44, -6, 68, 10, "CENTER" } },
    party = { flash = { "TOPLEFT", 1, -1 },
        health = { 47, -20, 70, 10 }, healthMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Mask", -30, 3 },
        power = { 44, -31, 74, 7 }, powerMask = { "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Mana-Mask", -28, 5 },
        name = { 48, -7, 55, 12, "LEFT" } },
    boss = { name = { 90, -33, 55, 12, "CENTER" } },
}
if FOREVER then
    for kind, patch in pairs(CAMELOT) do
        for k, v in pairs(patch) do BLIZZ[kind][k] = v or nil end
    end
end
OF.BLIZZARD = BLIZZ
local KIND = { player = "player", target = "target", focus = "target", tot = "tot", pet = "pet" }
local function kindOf(key)
    if KIND[key] then return KIND[key] end
    if key:find("^party") then return "party" end
    if key:find("^boss") then return "boss" end
end
OF.BlizzardKind = kindOf

-- Is the atlas known to the client?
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
    -- The power bar keeps its on/off switch; its size is Blizzard's.
    local hasPower = pw and key ~= "tot" and (o.power or 0) > 0
    return { w = s.w, h = s.h, pad = 0, head = 0, fixed = true, kind = kind, spec = s, ox = ox, oy = oy,
        small = key == "tot" or key == "pet", size = 10,
        portrait = p and p[3] or 0, portraitX = p and (p[1] + ox) or 0, portraitY = p and (p[2] + oy) or 0,
        portraitSize = p and p[3] or 0,
        health = hp[4], barX = hp[1] + ox, barY = hp[2] + oy, barW = hp[3],
        power = hasPower and pw[4] or 0, powerX = pw and (pw[1] + ox) or 0, powerY = pw and (pw[2] + oy) or 0,
        powerW = pw and pw[3] or 0 }
end

-- Hint when the chosen design ignores sizes.
function OF.FixedSizeNote()
    local S = OF.STYLES[ns.Config:Get("ownframes").style or "flat"]
    if S and S.blizzard then
        return "Design Blizzard: feste Größe wie Blizzards Fenster; Breite, Lebens- und Kraftbalken wirken hier nicht, die Skalierung schon."
    end
end


-- Everything on the health bar's place takes the health mask.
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

local function blizzTexts(f, g, z)
    local s = g.spec
    local nr, ng, nb = normalColor()
    local n = s.name
    fontObject(f.name, GameFontNormalSmall)
    f.name:SetTextColor(nr, ng, nb)
    at(f.name, f, "TOPLEFT", n[1], n[2], g)
    f.name:SetWidth(n[3])
    f.name:SetHeight(n[4])
    f.name:SetJustifyH(n[5])
    fontObject(f.hpText, TextStatusBarText)
    f.hpText:SetTextColor(1, 1, 1)
    f.hpText:ClearAllPoints()
    f.hpText:SetPoint("CENTER", f.health, "CENTER", 0, 0)
    local circle = false
    if s.level or s.levelCircle then
        fontObject(f.level, _G[s.levelFont or "GameNormalNumberFont"])
        if s.levelWhite then f.level:SetTextColor(1, 1, 1) else f.level:SetTextColor(nr, ng, nb) end
        f.level:ClearAllPoints()
        if s.levelCircle then
            local c = s.levelCircle
            z.circle:SetAtlas("UI-HUD-UnitFrame-SmallCircle", true)
            z.circle:ClearAllPoints()
            z.circle:SetPoint(c[1], f, "TOPLEFT", c[2] + g.ox, c[3] + g.oy)
            f.level:SetPoint("CENTER", z.circle, "CENTER", 0, -0.5)
            f.level:SetJustifyH("CENTER")
            circle = f.level:IsShown() and true or false
        else
            at(f.level, f, s.level[1], s.level[2], s.level[3], g)
            if s.level[4] then f.level:SetJustifyH(s.level[4]) end
        end
    else
        f.level:SetShown(false)
    end
    z.circle:SetShown(circle)
    if f.powerText then
        fontObject(f.powerText, TextStatusBarText)
        f.powerText:SetTextColor(1, 1, 1)
        f.powerText:ClearAllPoints()
        f.powerText:SetPoint("CENTER", f.power, "CENTER", s.ptx or 0, 0)
    end
end

local function restoreTexts(f)
    f.name:SetTextColor(C.text[1], C.text[2], C.text[3])
    f.name:SetWidth(0)
    f.name:SetHeight(0)
    f.level:SetAlpha(1)
    f.level:SetTextColor(C.lite[1], C.lite[2], C.lite[3])
    f.hpText:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
    if f.powerText then f.powerText:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3]) end
end

local function buildBlizz(f)
    local z = {}
    -- Frame art over the portrait, under the bars.
    z.art = f:CreateTexture(nil, "ARTWORK", nil, 3)
    z.boss = f:CreateTexture(nil, "ARTWORK", nil, 4)
    -- Reaction strip behind the name (Blizzard's ReputationColor).
    z.rep = f:CreateTexture(nil, "ARTWORK", nil, 5)
    z.star = f:CreateTexture(nil, "ARTWORK", nil, 5)
    -- Level circle (Forever), "??" skull, corner ornament (player).
    z.circle = f:CreateTexture(nil, "ARTWORK", nil, 6)
    z.skull = f:CreateTexture(nil, "ARTWORK", nil, 7)
    z.corner = f:CreateTexture(nil, "ARTWORK", nil, 6)
    z.healthMask = f:CreateMaskTexture()
    z.powerMask = f:CreateMaskTexture()
    z.portraitMask = f:CreateMaskTexture()
    -- Blizzard's threat glow in the threat edge frame.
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
        z.skull:SetShown(false)
        f.level:SetAlpha(1)
        if s.rep then
            z.rep:SetAtlas(s.rep[1], true)
            z.rep:ClearAllPoints()
            z.rep:SetPoint("TOPRIGHT", f, "TOPLEFT", s.rep[2] + g.ox, s.rep[3] + g.oy)
        end
        z.rep:SetShown(s.rep and true or false)
        if s.corner then
            z.corner:SetAtlas(s.corner[1], true)
            z.corner:ClearAllPoints()
            z.corner:SetPoint("TOPLEFT", f, "TOPLEFT", s.corner[2] + g.ox, s.corner[3] + g.oy)
            -- Blizzard hides it while the combat symbol is up.
            local fight = UnitAffectingCombat and UnitAffectingCombat("player")
            z.corner:SetShown(not (plain(fight) and fight))
        else
            z.corner:SetShown(false)
        end
        z.flash:SetAtlas(s.prefix .. "-InCombat", true)
        z.flash:ClearAllPoints()
        z.flash:SetPoint(s.flash[1], f, "TOPLEFT", s.flash[2] + g.ox, s.flash[3] + g.oy)
        z.flash:SetShown(true)
        for _, p in ipairs(f.threatEdge.plates or {}) do p:SetShown(false) end
        -- Fill atlas: green in the fixed colour mode, else the white variant, tinted.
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
        -- Portrait mask.
        if s.portrait then
            z.portraitMask:SetAtlas(s.portraitMask)
            local i = s.portraitMaskInset
            z.portraitMask:ClearAllPoints()
            z.portraitMask:SetPoint("TOPLEFT", f.portrait, "TOPLEFT", i and i[1] or 0, i and i[2] or 0)
            z.portraitMask:SetPoint("BOTTOMRIGHT", f.portrait, "BOTTOMRIGHT", i and i[3] or 0, i and i[4] or 0)
            if not z.portraitOn then f.portrait:AddMaskTexture(z.portraitMask) z.portraitOn = true end
            f.portrait:SetTexCoord(0, 1, 0, 1)
        elseif z.portraitOn then
            f.portrait:RemoveMaskTexture(z.portraitMask)
            z.portraitOn = false
        end
        blizzTexts(f, g, z)
        z.on = true
    elseif z and z.on then
        z.art:SetShown(false)
        z.boss:SetShown(false)
        z.star:SetShown(false)
        z.rep:SetShown(false)
        z.circle:SetShown(false)
        z.skull:SetShown(false)
        z.corner:SetShown(false)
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

-- Blizzard's power atlas per frame prefix and power token, built once.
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
        -- Unknown type: the mana bar in the type's own colour.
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

-- Target and focus: dragon frame by classification (TargetFrameUtils.lua; TOPRIGHT offsets).
-- Retail: silver only for rare elites, star for rares. Forever: winged silver for both, no star.
local BOSS = FOREVER and {
    boss = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold-Winged", 11, -4 },
    rare = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver-Winged", 8, -7 },
    rareelite = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver-Winged", 8, -7 },
    elite = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold", 0, 1 },
} or {
    boss = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold-Winged", 8, -8 },
    rareelite = { "ui-hud-unitframe-target-portraiton-boss-rare-silver", -11, -8 },
    elite = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold", -11, -8 },
}
local STAR = not FOREVER

local function yes(v) return plain(v) and v and true or false end

-- Reaction strip: Blizzard's CheckFaction (grey when tapped by others).
local function updateRep(z, u)
    local r, g, b = 0.5, 0.5, 0.5
    local controlled = UnitPlayerControlled and UnitPlayerControlled(u)
    local tapped = UnitIsTapDenied and UnitIsTapDenied(u)
    if not (plain(controlled) and not controlled and yes(tapped)) and type(UnitSelectionColor) == "function" then
        local sr, sg, sb = UnitSelectionColor(u)
        if plain(sr) and plain(sg) and plain(sb) and sr then r, g, b = sr, sg, sb end
    end
    z.rep:SetVertexColor(r, g, b)
end

-- Level colour and the skull for "too high" (Blizzard's CheckLevel).
local function updateLevel(f, z, u)
    local level = UnitLevel and UnitLevel(u)
    local high = (plain(level) and type(level) == "number" and level <= 0) or yes(UnitIsCorpse and UnitIsCorpse(u))
    if high and f.level:IsShown() then
        z.skull:SetAtlas("UI-HUD-UnitFrame-Target-HighLevelTarget_Icon", true)
        z.skull:ClearAllPoints()
        if z.spec.levelCircle then
            z.skull:SetPoint("CENTER", z.circle, "CENTER", 0, 0)
        else
            z.skull:SetPoint("TOPLEFT", f.level, "TOPLEFT", 4, 2)
        end
        z.skull:SetShown(true)
        f.level:SetAlpha(0)
        return
    end
    z.skull:SetShown(false)
    f.level:SetAlpha(1)
    if z.spec.levelWhite then return end
    local r, g, b = normalColor()
    local P = C_PlayerInfo
    if yes(UnitCanAttack and UnitCanAttack("player", u)) and P and P.GetContentDifficultyCreatureForPlayer
        and GetDifficultyColor then
        local d = P.GetContentDifficultyCreatureForPlayer(u)
        local c = plain(d) and d ~= nil and GetDifficultyColor(d)
        if c and plain(c.r) and plain(c.g) and plain(c.b) then r, g, b = c.r, c.g, c.b end
    end
    f.level:SetTextColor(r, g, b)
end

-- Rare star or quest icon under the portrait; the quest icon wins.
local function updateBadge(f, z, u, rare)
    local quest = yes(UnitIsQuestBoss and UnitIsQuestBoss(u))
    local atlas
    if quest then
        atlas = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Quest"
    elseif rare and STAR then
        atlas = atlasOK("UnitFrame-Target-PortraitOn-Boss-Rare-Star") and "UnitFrame-Target-PortraitOn-Boss-Rare-Star"
            or "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Star"
    end
    if atlas then
        z.star:SetAtlas(atlas, true)
        z.star:ClearAllPoints()
        z.star:SetPoint("CENTER", f.portrait, "BOTTOM", 0, 0)
    end
    z.star:SetShown(atlas ~= nil)
end

-- Unit state on Blizzard's art. Only with plain answers.
function OF.UpdateStyle(f)
    local z = f.bz
    if not (z and z.on) then return end
    local u, s = f.unit, z.spec
    if s.rep then updateRep(z, u) end
    if s.skull then updateLevel(f, z, u) end
    if not s.classification then return end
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
        z.boss:SetPoint("TOPRIGHT", f, "TOPLEFT", s.w + z.g.ox + b[2], z.g.oy + b[3])
    end
    z.boss:SetShown(b and true or false)
    updateBadge(f, z, u, rare)
end

-- Player corner ornament: hidden in combat like Blizzard's (PlayerFrame_UpdateStatus).
local owner = {}
local function corner(show)
    local f = OF.Frames and OF.Frames().player
    local z = f and f.bz
    if z and z.on and z.spec.corner then z.corner:SetShown(show) end
end
ns.Events:Register("PLAYER_REGEN_DISABLED", owner, function() corner(false) end)
ns.Events:Register("PLAYER_REGEN_ENABLED", owner, function() corner(true) end)
