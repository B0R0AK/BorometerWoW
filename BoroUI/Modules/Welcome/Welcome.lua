local _, ns = ...
local L = ns.L

-- Base profiles for healer, damage and tank, and a welcome screen on a character's first start
-- (wish 01.12.2026). A base profile is a shared profile ("Heiler", "Schaden", "Tank") made once
-- from BoroUI's defaults plus a few role settings; every character that picks the role uses the
-- same profile (changes there apply to all of them). Settings not named here stay defaults, so a
-- preset is small and follows new defaults. Since 01.12.2026 a preset also places BoroUI's frames
-- for the role (movers), and the first reload after the choice places skinned addons (Details). The welcome shows once per character; it can be
-- opened again with /boro welcome or from the profile page.
local W = {}
ns.Welcome = W
local Theme = ns.Theme
local C = Theme.color

-- The group for tank and damage (layout wish 01.12.2026): tiles stacked from the top, name in
-- the middle, buffs inside at the top right, debuffs in a row right of the tile.
local PARTY_STACK = { width = 170, health = 42, power = 4, layout = "tile", showName = true, showHealth = true,
    showLevel = false }

-- Slim layout of tank and damage (02.12.2026, from the template pictures): 200 wide player and
-- target of about 38 high (flat, dark), target mirrored (name right), tiles for the group, bosses 220.
local FRAMES_SLIM = {
    player = { width = 200, health = 28, power = 4 },
    target = { width = 200, health = 28, power = 4, layout = "reverse" },
    focus = { width = 200, health = 22, power = 4 },
    party = PARTY_STACK,
    boss = { width = 220, health = 22, power = 4, layout = "reverse" },
}
-- Bottom middle: three small bars of 12 and the XP bar under them, as wide as the bars (12 x 28 + 11 x 2).
local SLIM_XP = { width = 358, height = 12 }
local SLIM_BARS = { bars = { { size = 28, spacing = 2 }, { size = 28, spacing = 2 }, { size = 28, spacing = 2 },
    {}, {}, {}, {}, {}, { size = 26, spacing = 2 } } }
-- Player buffs left of the minimap, debuffs small under the player frame.
local SLIM_AURAS = {
    buffs = { size = 26, perRow = 10, spacing = 3, rowSpacing = 14, max = 20 },
    debuffs = { size = 24, perRow = 6, spacing = 3, rowSpacing = 14, max = 12, growX = "right" },
}

-- Raid tiers of tank and damage (02.12.2026, template picture "raid"): a group is a row of five
-- small tiles, the rows bottom left above the chat; bigger raids get flatter rows.
local function slimTier(health, perLine, layout)
    return { width = 72, health = health, power = 0, layout = layout, showName = true, showHealth = true,
        showLevel = false, text = "none", textSize = 10, orient = "rows", perLine = perLine, gap = 1, groupGap = 1,
        sort = "index" }
end
local SLIM_RAID = { samePlace = false, tiers = { { id = "raid20", max = 20 }, { id = "raid30", max = 30 },
    { id = "raid40", max = 40 } } }
FRAMES_SLIM.raid20 = slimTier(27, 4, "tile")
FRAMES_SLIM.raid30 = slimTier(22, 6, "center")
FRAMES_SLIM.raid40 = slimTier(18, 8, "center")
-- The boss debuffs (BossAuras.lua, its own defaults) are seeded again when the role is chosen again.
FRAMES_SLIM.boss.bossAuras = false

-- Healer (02.12.2026, template pictures "heiler-gruppe" and "heiler-raid"): player with a big
-- health percentage left, target with its target beside it, the group stacked under the target,
-- the raid as a grid under both; dark tiles, names in class colour, the missing health red.
local function healTier(width, health, perLine, textSize)
    return { width = width, health = health, power = 0, layout = "tile", showName = true, showHealth = true,
        showLevel = false, text = "value", textSize = textSize, orient = "columns", perLine = perLine, gap = 2,
        groupGap = 2, sort = "index" }
end
local FRAMES_HEAL = {
    -- 230 x 48: value and percent small on the left, the percent big on the right.
    player = { width = 230, health = 40, power = 3, layout = "split", showName = false, showLevel = false,
        showHealth = true, text = "percent", textSize = 22,
        elements = { text1 = { show = true, content = "hp_both", x = 6, y = -16, size = 11 } } },
    -- Name on top, value and percent under it, the percent on the right.
    target = { width = 230, health = 40, power = 3, layout = "split", showLevel = false, showHealth = true,
        text = "percent", textSize = 16,
        elements = { name = { x = 6, y = -6, size = 11, w = 150 },
            text1 = { show = true, content = "hp_both", x = 6, y = -24, size = 11 } } },
    tot = { width = 70, health = 44, power = 0, layout = "tile", showName = true, showHealth = true, text = "percent",
        textSize = 11 },
    focus = { width = 200, health = 22, power = 4 },
    party = { width = 230, health = 52, power = 0, layout = "tile", showName = true, showHealth = true,
        showLevel = false, text = "value", textSize = 12 },
    boss = { width = 220, health = 22, power = 4, layout = "reverse" },
    -- 4 x 5 tiles as wide as player and target together (4 x 114 + 3 x 2 = 462), smaller for
    -- bigger raids: 6 x 75 and 8 x 56 in the same width.
    raid20 = healTier(114, 48, 4, 12),
    raid30 = healTier(75, 40, 6, 11),
    raid40 = healTier(56, 34, 8, 10),
}
-- Own debuffs under the buffs at the top right (the group tile shows them too); the room under
-- the player frame belongs to the group.
local HEAL_AURAS = {
    buffs = SLIM_AURAS.buffs,
    debuffs = { size = 24, perRow = 6, spacing = 3, rowSpacing = 14, max = 12, growX = "left" },
}

-- Role settings, merged into an empty profile (sections as in Config:Register).
W.PRESETS = {
    healer = {
        name = "Heiler",
        title = "Heiler",
        text = "Spieler und Ziel über der Gruppe, Gruppe und Raid als dunkle Kacheln mit Namen in Klassenfarbe und fehlendem Leben in Rot, eingehende Heilung und Schilde, entfernbare Debuffs markiert, deine HoTs auf den Kacheln.",
        role = "HEALER",
        points = { "Raid als Raster unter Spieler und Ziel", "Fehlendes Leben rot, Namen in Klassenfarbe",
            "Entfernbare Debuffs gefärbt", "Deine HoTs auf der Gruppe" },
        -- Debuffs and buffs of the group (and, inside the tiles, of the raid tiers): the designer's
        -- aura elements, written by W.UseRole (GroupAuras.FromOld reads this short form).
        auras = { debuffs = { enabled = true, size = 18, max = 3, mode = "mine" },
            buffs = { enabled = true, size = 16, max = 5, side = "inside", onlyMine = true } },
        data = {
            ownframes = { style = "flat", colorMode = "fixed", fixedColor = "dark", lane = "custom",
                laneRGB = { C.danger[1], C.danger[2], C.danger[3] }, nameColor = "class", text = "percent",
                partyStyle = "tiles", partyDir = "vertical", partyPerRow = 5, partyGap = 2, partyAlways = true,
                healPrediction = true, threat = true, boss = true, groupGap = 4,
                -- No aura rows under target and focus: the group sits there. Class resources above
                -- the player, its cast bar on its own above the action bars.
                auras = { target = false, focus = false },
                classPower = true, classPowerPos = "above",
                cast = { player = true, target = true, focus = false, boss = true, height = 14,
                    place = { player = { mode = "free", width = 358 },
                        target = { mode = "attached", side = "above", width = 230 },
                        boss = { width = 220, gap = 2 } } },
                frames = FRAMES_HEAL,
                raid = { enabled = true, samePlace = false, tiers = SLIM_RAID.tiers } },
            dispelglow = { enabled = true, mode = "mine", area = "health", raid = true, healthWash = 0.65 },
            meter = { corner = true },
            minimap = { mapSize = 160 }, xpbar = SLIM_XP, playerauras = HEAL_AURAS, actionbars = SLIM_BARS,
            movers = {},  -- filled from W.HEALER_PLACES at the choice (resolution)
        },
    },
    dps = {
        name = "Schaden",
        title = "Schaden",
        text = "Schlankes Spieler- und Zielfenster, deine Debuffs am Ziel und seine Zauberleiste, gestapelte Gruppenkacheln, Fokus für Unterbrechungen, Bossfenster rechts oben.",
        role = "DAMAGER",
        points = { "Schlankes Spieler- und Zielfenster", "Deine Debuffs am Ziel", "Zauberleisten für Ziel und Fokus",
            "Gruppe als gestapelte Kacheln" },
        -- Values from the three template pictures (02.12.2026): 200 wide, 38 high player and target
        -- under the character, group tiles top left, bosses top right, three small bars at the bottom.
        auras = { debuffs = { enabled = true, size = 22, max = 4, side = "right", mode = "dispellable" },
            buffs = { enabled = true, size = 14, max = 5, side = "inside", onlyMine = false } },
        data = {
            ownframes = { style = "flat", partyStyle = "tiles", partyDir = "vertical", partyPerRow = 5, partyGap = 4,
                threat = true, boss = true, groupGap = 4,
                auras = { target = true, focus = true, size = 22, onlyMine = true },
                cast = { player = true, target = true, focus = true, boss = true, height = 14,
                    place = { player = { side = "above", width = 200 }, target = { width = 200 },
                        focus = { width = 200 }, boss = { width = 220, gap = 2 } } },
                frames = FRAMES_SLIM, raid = SLIM_RAID },
            dispelglow = { enabled = true, mode = "mine", area = "health" },
            meter = { corner = true },  -- Blizzard's meter above the micro menu (without Details)
            minimap = { mapSize = 160 }, xpbar = SLIM_XP, playerauras = SLIM_AURAS, actionbars = SLIM_BARS,
            movers = {},  -- filled from W.PLACES at the choice (resolution)
        },
    },
    tank = {
        name = "Tank",
        title = "Tank",
        text = "Bedrohung an allen Fenstern, schlankes Spieler- und Zielfenster, alle Debuffs am Ziel sichtbar, Bossfenster für mehrere Gegner.",
        role = "TANK",
        points = { "Bedrohung an allen Fenstern", "Schlanke Spieler- und Zielfenster", "Alle Debuffs am Ziel",
            "Bossfenster für mehrere Gegner" },
        auras = { debuffs = { enabled = true, size = 22, max = 4, side = "right", mode = "all" },
            buffs = { enabled = true, size = 14, max = 5, side = "inside", onlyMine = false } },
        data = {
            ownframes = { style = "flat", partyStyle = "tiles", partyDir = "vertical", partyPerRow = 5, partyGap = 4,
                threat = true, boss = true, healPrediction = true, groupGap = 4,
                auras = { target = true, focus = true, size = 22, onlyMine = false },
                cast = { player = true, target = true, focus = true, boss = true, height = 14,
                    place = { player = { side = "above", width = 200 }, target = { width = 200 },
                        focus = { width = 200 }, boss = { width = 220, gap = 2 } } },
                frames = FRAMES_SLIM, raid = SLIM_RAID },
            dispelglow = { enabled = true, mode = "mine", area = "health" },
            meter = { corner = true },
            minimap = { mapSize = 160 }, xpbar = SLIM_XP, playerauras = SLIM_AURAS, actionbars = SLIM_BARS,
            movers = {},
        },
    },
}
-- Places of tank and damage as a spec { point, relPoint, x, y, fy }: x and y in UI units from the
-- anchor (the middle for player, target, group and bars, the edges for minimap, buffs, boss and
-- chat), fy a part of the UIParent height added to y. Resolved at the choice with the size of
-- UIParent then (resolution and UI scale), so 3840x1600, 2560x1440 and 3840x2160 all fit: the
-- row of player and target sits 13.6 % of the height under the middle (-147 at 1080), what hangs
-- on it (auras, pet, focus) keeps its distance. Values from the template pictures, 02.12.2026.
W.PLACES = {
    Unit_player = { "CENTER", "CENTER", -240, 0, fy = -0.136 },
    Unit_target = { "CENTER", "CENTER", 240, 0, fy = -0.136 },
    Unit_tot = { "CENTER", "CENTER", 431, 0, fy = -0.136 },
    Unit_focus = { "CENTER", "CENTER", 240, 55, fy = -0.136 },
    Unit_pet = { "CENTER", "CENTER", -240, -105, fy = -0.136 },
    PlayerAuras_debuffs = { "TOPLEFT", "CENTER", -340, -24, fy = -0.136 },
    PlayerAuras_buffs = { "TOPRIGHT", "TOPRIGHT", -190, -16 },
    Unit_party = { "TOPLEFT", "CENTER", -520, 0, fy = 0.221 },
    Unit_boss = { "TOPLEFT", "TOPRIGHT", -462, 0, fy = -0.196 },
    ActionBar1 = { "BOTTOM", "BOTTOM", 0, 30 },
    ActionBar2 = { "BOTTOM", "BOTTOM", 0, 62 },
    ActionBar3 = { "BOTTOM", "BOTTOM", 0, 94 },
    ActionBar9 = { "BOTTOMLEFT", "BOTTOM", -179, 126 },
    XPBar = { "BOTTOM", "BOTTOM", 0, 6 },
    Holder_chat = { "BOTTOMLEFT", "BOTTOMLEFT", 8, 8 },
    Holder_micromenu = { "BOTTOMRIGHT", "BOTTOMRIGHT", -8, 56 },  -- above the bag bar
    Holder_bagbar = { "BOTTOMRIGHT", "BOTTOMRIGHT", -8, 8 },
    -- The raid bottom left over the chat (template picture "raid"), the same place for every tier;
    -- the block grows up from its bottom edge.
    Unit_raid20 = { "BOTTOMLEFT", "BOTTOMLEFT", 8, 166 },
    Unit_raid30 = { "BOTTOMLEFT", "BOTTOMLEFT", 8, 166 },
    Unit_raid40 = { "BOTTOMLEFT", "BOTTOMLEFT", 8, 166 },
    Unit_raid = { "BOTTOMLEFT", "BOTTOMLEFT", 8, 166 },
}

-- Places of the healer (template pictures 02.12.2026, measured at 1920 x 1080): the row of player
-- (230), target (230) and target of target (70) left of the middle, 11.7 % of the height above
-- it; the group under the target, the raid centred under player and target (its top edge 2 under
-- the row), focus over the target's cast bar, pet left of the player. Bars, chat, minimap, buffs,
-- boss and menus as for tank and damage; the player's cast bar on its own above the bars.
local ROW = 0.117
W.HEALER_PLACES = {
    Unit_player = { "CENTER", "CENTER", -596, 0, fy = ROW },
    Unit_target = { "CENTER", "CENTER", -364, 0, fy = ROW },
    Unit_tot = { "CENTER", "CENTER", -212, 0, fy = ROW },
    Unit_focus = { "CENTER", "CENTER", -364, 62, fy = ROW },
    Unit_pet = { "CENTER", "CENTER", -804, 0, fy = ROW },
    Unit_party = { "TOPLEFT", "CENTER", -479, -26, fy = ROW },
    Unit_raid20 = { "TOP", "CENTER", -480, -26, fy = ROW },
    Unit_raid30 = { "TOP", "CENTER", -480, -26, fy = ROW },
    Unit_raid40 = { "TOP", "CENTER", -480, -26, fy = ROW },
    Unit_raid = { "TOP", "CENTER", -480, -26, fy = ROW },
    CastBar_player = { "BOTTOM", "BOTTOM", 0, 160 },
    PlayerAuras_buffs = W.PLACES.PlayerAuras_buffs,
    PlayerAuras_debuffs = { "TOPRIGHT", "TOPRIGHT", -190, -96 },
}
for _, id in ipairs({ "Unit_boss", "ActionBar1", "ActionBar2", "ActionBar3", "ActionBar9", "XPBar", "Holder_chat",
    "Holder_micromenu", "Holder_bagbar" }) do
    W.HEALER_PLACES[id] = W.PLACES[id]
end
W.ROLE_PLACES = { healer = W.HEALER_PLACES, dps = W.PLACES, tank = W.PLACES }

-- The movers of a role for a UIParent of w x h units; nil for a role without places.
function W.Places(role, w, h)
    local list = W.ROLE_PLACES[role]
    if not list then return nil end
    local out = {}
    for id, p in pairs(list) do
        out[id] = { p[1], p[2], p[3], math.floor(p[4] + (p.fy or 0) * h + 0.5), 2 }
    end
    return out
end
W.ORDER = { "healer", "dps", "tank" }

local copy = ns.Copy

-- Start profile of damage and tank (wish 02.12.2026: "Das StartProfil für DPS", "Für Tank auch"):
-- the owner's own profile from its export (StartProfile.lua) replaces the settings of both
-- presets; the places it names go over the ones above, the others (player, target, group, bars,
-- chat, boss) stay as computed. The tank keeps what makes it a tank: incoming heals and every
-- debuff on the target.
local START = ns.StartProfile
if START then
    local places = {}
    for id, spec in pairs(W.PLACES) do places[id] = spec end
    for id, spec in pairs(START.places) do places[id] = spec end
    W.START_PLACES = places
    for _, role in ipairs({ "dps", "tank" }) do
        local preset = W.PRESETS[role]
        preset.data = copy(START.data)
        preset.data.movers = {}
        preset.fromStart = true
        W.ROLE_PLACES[role] = places
    end
    local of = W.PRESETS.tank.data.ownframes
    of.healPrediction = true
    of.auras = type(of.auras) == "table" and of.auras or {}
    of.auras.onlyMine = false
end

-- Preset values over a profile, table by table (also lists of tables, like the bars); a place (list
-- of a mover) is replaced whole.
local function merge(into, from)
    for k, v in pairs(from) do
        if type(v) == "table" and (v[1] == nil or type(v[1]) == "table") and type(into[k]) == "table" then
            merge(into[k], v)
        else
            into[k] = copy(v)
        end
    end
end

-- The quest tracker right under BoroUI's minimap, as wide as it (wish 01.12.2026: the tracker
-- stood a little beside the map). Read from the minimap frame as it is now; nil without it.
function W.TrackerPlace()
    local h = rawget(_G, "BorometerMinimapHolder")
    if not (h and h.GetHeight and ns.MinimapTakeover and ns.MinimapTakeover:Active()) then return nil end
    local top, right = h:GetTop(), h:GetRight()
    local ut, ur = UIParent:GetTop(), UIParent:GetRight()
    local hh, hw = h:GetHeight(), h:GetWidth()
    if not (top and right and ut and ur and hh and hw and hh > 0) then return nil end
    local s = (h:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local x = math.floor(right * s - ur + 0.5)
    local y = math.floor((top - hh) * s - ut - 8 + 0.5)
    return { pos = { "TOPRIGHT", "TOPRIGHT", x, y, 2 }, width = math.floor(hw * s + 0.5) }
end

-- The profile name of a role (translated: the profile is the player's, in their language).
function W.ProfileName(role)
    local p = W.PRESETS[role]
    return p and L(p.name) or nil
end

-- The role's group auras as aura elements of the party setting and of every raid tier
-- (OwnFrames' AuraModel.lua; the marker keeps the migration of old settings away from them).
function W.GroupAuras(p, data)
    local GA = ns.OwnFramesModule and ns.OwnFramesModule.GroupAuras
    local frames = data.ownframes and data.ownframes.frames
    if not (GA and p.auras and type(frames) == "table") then return end
    local function give(key, raid)
        local t = frames[key]
        if type(t) ~= "table" then
            t = {}
            frames[key] = t
        end
        t.elements = type(t.elements) == "table" and t.elements or {}
        for kind, old in pairs(p.auras) do t.elements[kind] = GA.FromOld(kind, old, raid) end
        t.groupAuras = true
    end
    give("party", false)
    local raid = data.ownframes.raid
    for _, tier in ipairs(type(raid) == "table" and raid.tiers or {}) do give(tier.id, true) end
end

-- This character uses the role's base profile; made from the preset when it does not exist yet.
-- Takes effect after a reload (the profile is read at login).
function W.UseRole(role)
    local p = W.PRESETS[role]
    if not p then return false end
    local name = W.ProfileName(role)
    local db = BorometerDB
    local data = copy(p.data)
    -- Places from the size of UIParent now (resolution and UI scale), 02.12.2026.
    local places = W.Places(role, UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080)
    if places then data.movers = places end
    if not db.profiles[name] then
        db.profiles[name] = data
    else
        -- Choosing the base profile again sets the role's settings and places again; settings
        -- the preset does not name stay as the player changed them.
        merge(db.profiles[name], data)
    end
    local prof = db.profiles[name]
    -- The role's group auras replace the entries whole (a merge would keep a free place). The
    -- start profile brings its own aura elements.
    if not p.fromStart then W.GroupAuras(p, prof) end
    -- The boss debuffs on again where the role has them (bossAuras = false seeds a removed entry
    -- with BossAuras.lua's defaults at the next start; a hidden one is shown here).
    local boss = prof.ownframes and type(prof.ownframes.frames) == "table" and prof.ownframes.frames.boss
    local bossAuras = type(boss) == "table" and type(boss.elements) == "table" and boss.elements.debuffs
    if data.ownframes.frames.boss.bossAuras == false and type(bossAuras) == "table" then bossAuras.show = true end
    prof.movers = type(prof.movers) == "table" and prof.movers or {}
    -- The start profile places the tracker itself (top right, the minimap sits at the bottom).
    local tracker = not p.fromStart and W.TrackerPlace()
    if tracker then
        prof.movers.QuestTracker = tracker.pos
        prof.questtracker = type(prof.questtracker) == "table" and prof.questtracker or {}
        prof.questtracker.width = tracker.width
    end
    return ns.Config:UseProfile(name)
end

-- The role of the character's current specialisation, if the client knows one.
function W.SuggestedRole()
    local role
    if type(GetSpecialization) == "function" and type(GetSpecializationRole) == "function" then
        local ok, i = pcall(GetSpecialization)
        if ok and type(i) == "number" and i > 0 then
            local ok2, r = pcall(GetSpecializationRole, i)
            if ok2 then role = r end
        end
    end
    if not role and type(UnitGroupRolesAssigned) == "function" then
        local ok, r = pcall(UnitGroupRolesAssigned, "player")
        if ok then role = r end
    end
    return ({ HEALER = "healer", DAMAGER = "dps", TANK = "tank" })[role or ""]
end

local function seen()
    BorometerDB.welcomed = BorometerDB.welcomed or {}
    return BorometerDB.welcomed
end

-- The role symbol: Blizzard's role atlas where the client has it, else the old role sheet.
local ROLE_ATLAS = { HEALER = "UI-LFG-RoleIcon-Healer", TANK = "UI-LFG-RoleIcon-Tank", DAMAGER = "UI-LFG-RoleIcon-DPS" }
local function roleIcon(tex, role)
    local atlas = ROLE_ATLAS[role]
    local ok = atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
    if ok then
        tex:SetAtlas(atlas)
    else
        tex:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-ROLES")
        if type(GetTexCoordsForRole) == "function" then tex:SetTexCoord(GetTexCoordsForRole(role)) end
    end
end

local win
local CARD_W, CARD_H, GAP = 208, 236, 16
-- Redesign 01.12.2026 (wish: "sieht clunky aus"): no button per card and no boxes in boxes. Three
-- quiet tiles (hairline, no fill) with the role symbol, name and two short lines; a click picks a
-- tile (gold edge, lifted), the one hot button at the bottom takes it. The role of the current
-- specialisation is picked when the screen opens.
local function build()
    local UI = ns.UI
    win = UI.Dialog("Willkommen", "Wähle dein Basisprofil", 3 * CARD_W + 2 * GAP + 56, 404, true)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetToplevel(true)
    local W0 = 3 * CARD_W + 2 * GAP + 56
    local intro = Theme:Text(win, nil, C.dim, "label")
    intro:SetPoint("TOPLEFT", 28, -62)
    intro:SetWidth(W0 - 56)
    intro:SetJustifyH("LEFT")
    intro:SetWordWrap(true)
    intro:SetText(L("BoroUI richtet Einheitenfenster, Gruppe und Auren passend zu deiner Rolle ein. Alles lässt sich danach unter /boro ändern. Ein Basisprofil teilen alle Charaktere mit derselben Rolle."))

    win.cards = {}
    local chosen
    local go
    local function paint()
        for role, card in pairs(win.cards) do
            local on, over = role == chosen, card.over
            card.plate:SetFill(Theme.grad.lift3, (on or over) and 1 or 0)
            card.plate:SetRing(on and C.gold or (over and C.ctlEdgeHi or C.hair))
            card.glow:SetShown(on)
            Theme:SetRole(card.title, "section", on and C.lite or C.text)
        end
        if go then
            go:SetShown(chosen ~= nil)
            if chosen then go.label:SetText(L("Als %s starten"):format(L(W.PRESETS[chosen].title))) end
        end
    end
    for i, role in ipairs(W.ORDER) do
        local p = W.PRESETS[role]
        local card = CreateFrame("Button", nil, win)
        card:SetSize(CARD_W, CARD_H)
        card:SetPoint("TOPLEFT", 28 + (i - 1) * (CARD_W + GAP), -112)
        card.plate = Theme:Plate(card, { radius = Theme.radius.popover, grad = Theme.grad.lift3, ring = C.hair,
            keepRing = true })
        -- A soft gold light behind the symbol of the picked tile.
        card.glow = card:CreateTexture(nil, "BORDER")
        card.glow:SetTexture(Theme.bar)
        card.glow:SetPoint("TOPLEFT", 1, -1)
        card.glow:SetPoint("TOPRIGHT", -1, -1)
        card.glow:SetHeight(110)
        if CreateColor and card.glow.SetGradient then
            card.glow:SetGradient("VERTICAL", CreateColor(C.gold[1], C.gold[2], C.gold[3], 0),
                CreateColor(C.gold[1], C.gold[2], C.gold[3], 0.14))
        end
        local icon = card:CreateTexture(nil, "ARTWORK")
        icon:SetSize(64, 64)
        icon:SetPoint("TOP", 0, -24)
        roleIcon(icon, p.role)
        card.title = Theme:Display(card, "section", C.text)
        card.title:SetPoint("TOP", icon, "BOTTOM", 0, -12)
        card.title:SetText(L(p.title))
        local rule = card:CreateTexture(nil, "ARTWORK")
        rule:SetTexture(Theme.bar)
        rule:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 0.8)
        rule:SetSize(28, 2)
        rule:SetPoint("TOP", card.title, "BOTTOM", 0, -8)
        local y = -2
        local prev = rule
        for n, pt in ipairs(p.points or {}) do
            if n > 3 then break end
            local fs = Theme:Text(card, nil, C.dim, "hint")
            fs:SetPoint("TOP", prev, "BOTTOM", 0, n == 1 and -10 or -4)
            fs:SetWidth(CARD_W - 28)
            fs:SetJustifyH("CENTER")
            fs:SetText(L(pt))
            prev = fs
        end
        if role == W.SuggestedRole() then
            local tag = Theme:Text(card, nil, C.gold, "hint")
            tag:SetPoint("TOPRIGHT", -10, -10)
            tag:SetText(L("Deine Spezialisierung"))
        end
        card:SetScript("OnClick", function() chosen = role paint() end)
        card:SetScript("OnDoubleClick", function() W.Choose(role) end)
        card:SetScript("OnEnter", function(self) self.over = true paint() end)
        card:SetScript("OnLeave", function(self) self.over = false paint() end)
        win.cards[role] = card
    end

    -- Bottom: quiet choices left, the one hot button right.
    local keep = UI.Button(win, "Aktuelles Profil behalten", 200, function()
        seen()[ns.charKey] = true
        win:Hide()
    end)
    keep:SetPoint("BOTTOMLEFT", 28, 22)
    local later = UI.Button(win, "Später", 100, function() win:Hide() end)
    later:SetPoint("LEFT", keep, "RIGHT", 8, 0)
    go = UI.Button(win, "", 200, function() if chosen then W.Choose(chosen) end end)
    go:SetHot(true)
    go:SetPoint("BOTTOMRIGHT", -28, 22)
    -- No note about the reload here (it lay under the cards, tested 01.12.2026): the reload window
    -- after the choice says it.
    win:HookScript("OnShow", function()
        chosen = W.SuggestedRole()
        paint()
    end)
    chosen = W.SuggestedRole()
    paint()
end

-- Blizzard's damage meter on with a base profile (wish 01.12.2026), unless Details is there: then
-- Details' windows take that place. The meter follows its CVar (Blizzard_DamageMeter).
function W.MeterOn()
    local details = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Details")
    if details or not (C_CVar and C_CVar.SetCVar) then return end
    pcall(C_CVar.SetCVar, "damageMeterEnabled", "1")
end

function W.Choose(role)
    if InCombatLockdown() then
        ns.Debug.Print(L("Im Kampf geht das nicht; nach dem Kampf noch einmal."))
        return
    end
    if not W.UseRole(role) then return end
    seen()[ns.charKey] = true
    -- Other addons now, in this session: they save their settings at the reload that follows.
    BorometerDB.placeAddons = BorometerDB.placeAddons or {}
    BorometerDB.placeAddons[ns.charKey] = role
    W.PlaceAddons()
    W.MeterOn()
    if win then win:Hide() end
    ns.UI.AskReload(L("Das Profil „%s“ ist gewählt. Damit es wirkt, muss die Oberfläche neu geladen werden."):format(W.ProfileName(role)))
end

function W.Open()
    if not win then build() end
    win:ClearAllPoints()
    win:SetPoint("CENTER")
    win:Show()
    win:Raise()
end

-- Other addons BoroUI skins get a fitting place (and Questie fitting settings) once, when a base
-- profile is chosen; they save it at the reload that follows. Nothing moves otherwise. Only where the addon has
-- a way to keep the place: Details (its windows save their position through its own function)
-- and Questie (its tracker keeps a saved location).
W.ADDON_PLACES = {
    -- Details: window 1 bottom right above the bars; a second window linked below follows it.
    Details = function(role)
        -- Two linked windows in BoroUI's standard for Details (since 02.12.2026 the look and the sizes
        -- of the profile template "BoroUI", Skins/Details.lua), showing what the role watches:
        -- healer healing above and damage below, tank damage done above and damage taken below,
        -- damage dealers damage done above and healing below.
        local shows = { healer = { { 2, 1 }, { 1, 1 } }, tank = { { 1, 1 }, { 1, 3 } }, dps = { { 1, 1 }, { 2, 1 } } }
        local pick = shows[role] or shows.dps
        if ns.DetailsSkin and ns.DetailsSkin.CreateLinked then ns.DetailsSkin.CreateLinked(pick[1], pick[2]) end
        local D = rawget(_G, "Details")
        if not (D and type(D.GetInstance) == "function" and type(D.tabela_instancias) == "table") then return end
        local w1, w2 = D:GetInstance(1), D:GetInstance(2)
        if not (w1 and w1.baseframe) then return end
        local below = 0
        if w2 and w2.baseframe and type(w2.IsEnabled) == "function" and w2:IsEnabled() then
            below = (w2.baseframe:GetHeight() or 0) + 26
        end
        w1.baseframe:ClearAllPoints()
        -- Low on the right, above the bag bar and the micro menu (tested 01.12.2026: higher up the empty window
        -- out of combat left a gap in the middle of the screen's right side).
        w1.baseframe:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -24, 112 + below)
        if type(w1.SaveMainWindowPosition) == "function" then pcall(w1.SaveMainWindowPosition, w1) end
        if below > 0 and type(w2.SaveMainWindowPosition) == "function" then pcall(w2.SaveMainWindowPosition, w2) end
    end,
    -- Questie's tracker: right, under the minimap, growing down. Questie keeps its place in
    -- Questie.db.profile.TrackerLocation ({ point, "UIParent", relPoint, x, y }, read at its start;
    -- Modules/Tracker/TrackerBaseFrame.lua); the frame is Questie_BaseFrame.
    Questie = function()
        local Q = rawget(_G, "Questie")
        local profile = Q and Q.db and Q.db.profile
        if type(profile) ~= "table" then return end
        local loc = { "TOPRIGHT", "UIParent", "TOPRIGHT", -24, -330 }
        profile.TrackerLocation = loc
        profile.trackerSetpoint = "TOPRIGHT"
        -- BoroUI's standard settings for Questie (the owner's own Questie profile, 02.12.2026; keys
        -- from Questie's QuestieOptionsDefaults.lua). Questie's own tracker is off: quests show in
        -- the game's tracker, which BoroUI skins. Should it be switched on, it comes in BoroUI's
        -- type, without header, with a faint backdrop that fades, only quests of the current zone
        -- and finished ones folded. Smaller map icons, none floating on the minimap's edge (on
        -- BoroUI's wide map the edge lies in the cropped stripe), no chat notes from Questie.
        local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
        if lsm then
            lsm:Register("font", "BoroUI Text", Theme.bodyBold)
            lsm:Register("font", "BoroUI Anton", Theme.display)
        end
        for k, v in pairs({
            trackerEnabled = false, alwaysShowTracker = true, trackerHeaderEnabled = false,
            trackerWidthRatio = 0.32, sizerHidden = true, minimizeTrackerInInstances = false,
            trackerBackdropEnabled = false, trackerBorderEnabled = false,
            currentBackdropEnabled = true, currentBorderEnabled = true,
            trackerBackdropFader = true, currentBackdropFader = true,
            trackerShowOnlyCurrentZoneQuests = true, collapseCompletedQuests = true,
            hideCompletedQuestObjectives = true,
            trackerFontSizeHeader = 13, trackerFontSizeZone = 12, trackerFontSizeQuest = 12,
            trackerFontSizeObjective = 11, trackerFontOutline = "",
            globalMiniMapScale = 0.6, globalMiniMapTownsfolkScale = 0.6, floatIconsOnMinimapEdge = false,
            hideUntrackedQuestsMapIcons = true, questieShutUp = true,
        }) do profile[k] = v end
        -- Tables of Questie's keep their other fields (the backdrop's colour, the minimap button).
        if type(profile.trackerBackdropColor) ~= "table" then profile.trackerBackdropColor = { r = 0, g = 0, b = 0 } end
        profile.trackerBackdropColor.a = 0.22
        if type(profile.minimap) ~= "table" then profile.minimap = {} end
        profile.minimap.minimapPos = 186.6
        if lsm then
            profile.trackerFontHeader, profile.trackerFontZone = "BoroUI Anton", "BoroUI Anton"
            profile.trackerFontQuest, profile.trackerFontObjective = "BoroUI Text", "BoroUI Text"
        end
        local f = rawget(_G, "Questie_BaseFrame")
        if f and f.SetPoint then
            f:ClearAllPoints()
            f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", loc[4], loc[5])
        end
    end,
}

local function placeAddons()
    local todo = BorometerDB.placeAddons and BorometerDB.placeAddons[ns.charKey]
    if not todo then return end
    BorometerDB.placeAddons[ns.charKey] = nil
    for addon, fn in pairs(W.ADDON_PLACES) do
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(addon) then
            ns.Debug.Guard("Welcome:" .. addon, fn, todo)
        end
    end
end
W.PlaceAddons = placeAddons

-- First start of BoroUI on this character: the welcome, a moment after the world is in.
local owner = {}
ns.Events:Register("PLAYER_ENTERING_WORLD", owner, function()
    ns.Events:Unregister("PLAYER_ENTERING_WORLD", owner)
    if not BorometerDB or seen()[ns.charKey] then return end
    if C_Timer and C_Timer.After then
        C_Timer.After(3, function()
            if not InCombatLockdown() then ns.Debug.Guard("Welcome", W.Open) end
        end)
    end
end)
