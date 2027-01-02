local ns = BoroUI_NS
local L = ns.L

-- Base profiles: three designs (Standard, BoroLite, BoroStyle) for tank, damage and healer, and a welcome
-- screen on a character's first start.
local W = {}
ns.Welcome = W
local Theme = ns.Theme
local C = Theme.color

-- The group for tank and damage.
local PARTY_STACK = { width = 170, health = 42, power = 4, layout = "tile", showName = true, showHealth = true,
    showLevel = false }

-- Slim layout of tank and damage.
local FRAMES_SLIM = {
    player = { width = 200, health = 28, power = 4 },
    target = { width = 200, health = 28, power = 4, layout = "reverse" },
    focus = { width = 200, health = 22, power = 4 },
    party = PARTY_STACK,
    boss = { width = 220, health = 22, power = 4, layout = "reverse" },
}
-- Bottom middle: three bars of 12 and the XP bar under them, as wide as the bars.
local SLIM_XP = { width = 358, height = 12 }
local SLIM_BARS = { bars = { { size = 28, spacing = 2 }, { size = 28, spacing = 2 }, { size = 28, spacing = 2 },
    {}, {}, {}, {}, {}, { size = 26, spacing = 2 } } }
-- Player buffs left of the minimap, debuffs small under the player frame.
local SLIM_AURAS = {
    buffs = { size = 26, perRow = 10, spacing = 3, rowSpacing = 14, max = 20 },
    debuffs = { size = 24, perRow = 6, spacing = 3, rowSpacing = 14, max = 12, growX = "right" },
}

-- Raid tiers of tank and damage.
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
-- The boss debuffs are seeded again when the role is chosen again.
FRAMES_SLIM.boss.bossAuras = false

-- Healer: player left, target beside it, the group under the target, the raid as a grid.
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
    -- 4 x 5 tiles as wide as player and target together, smaller for bigger raids.
    raid20 = healTier(114, 48, 4, 12),
    raid30 = healTier(75, 40, 6, 11),
    raid40 = healTier(56, 34, 8, 10),
}
-- Own debuffs under the buffs at the top right.
local HEAL_AURAS = {
    buffs = SLIM_AURAS.buffs,
    debuffs = { size = 24, perRow = 6, spacing = 3, rowSpacing = 14, max = 12, growX = "left" },
}

-- Role settings, merged into an empty profile (sections as in Config:Register).
W.PRESETS = {
    healer = {
        name = "Heiler",
        title = "Heiler",
        text = "Spieler und Ziel über der Gruppe, Gruppe und Raid als Kacheln in Klassenfarbe, eingehende Heilung und Schilde, entfernbare Debuffs markiert, deine HoTs auf den Kacheln.",
        role = "HEALER",
        points = { "Raid als Raster unter Spieler und Ziel", "Kacheln und Namen in Klassenfarbe",
            "Entfernbare Debuffs gefärbt", "Deine HoTs auf der Gruppe" },
        -- Debuffs and buffs of the group: the designer's aura elements, written by W.UseRole.
        auras = { debuffs = { enabled = true, size = 18, max = 3, mode = "mine" },
            buffs = { enabled = true, size = 16, max = 5, side = "inside", onlyMine = true } },
        data = {
            ownframes = { style = "flat", colorMode = "fixed", fixedColor = "dark", lane = "custom",
                laneRGB = { C.danger[1], C.danger[2], C.danger[3] }, nameColor = "class", text = "percent",
                partyStyle = "tiles", partyDir = "vertical", partyPerRow = 5, partyGap = 2, partyAlways = true,
                healPrediction = true, threat = true, boss = true, groupGap = 4,
                -- No aura rows under target and focus: the group sits there.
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
        -- Values from the three template pictures.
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
-- Places of tank and damage as a spec { point, relPoint, x, y, fy }.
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
    -- The raid bottom left over the chat, growing up.
    Unit_raid20 = { "BOTTOMLEFT", "BOTTOMLEFT", 8, 166 },
    Unit_raid30 = { "BOTTOMLEFT", "BOTTOMLEFT", 8, 166 },
    Unit_raid40 = { "BOTTOMLEFT", "BOTTOMLEFT", 8, 166 },
    Unit_raid = { "BOTTOMLEFT", "BOTTOMLEFT", 8, 166 },
}

-- Places of the healer: player, target and target of target left of the middle.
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
-- size: how large the unit frames of "BoroLite" and "BoroStyle" are in this profile; nil: as this screen wants.
-- The sums are made for screens 1080 to 1300 units high; the factor s brings them to this one.
function W.Places(role, w, h, size)
    local preset, list = W.PRESETS[role], W.ROLE_PLACES[role]
    if not (preset and (preset.place or list)) then return nil end
    local s = ns.StartProfile.Factor(h)
    w, h = w / s, h / s
    if preset.place then return ns.StartProfile.ScalePlaces(preset.place(w, h, size and size / s, s), s) end
    local out = {}
    -- 0 on the owner's screen, 1 on a 16:9 screen; between them a place slides from one to the other.
    local narrow = math.max(0, math.min(1, (W.SCREEN.w - w) / (W.SCREEN.w - 1920)))
    for id, p in pairs(list) do
        local x, y = p[3], p[4]
        if p.narrow then x, y = x + (p.narrow[1] - x) * narrow, y + (p.narrow[2] - y) * narrow end
        out[id] = { p[1], p[2], math.floor(x + 0.5), math.floor(y + (p.fy or 0) * h + 0.5), 2 }
    end
    return ns.StartProfile.ScalePlaces(out, s)
end
-- The settings of a base profile for a UIParent of w x h units, with their places.
function W.Settings(role, w, h)
    local p, s = W.PRESETS[role], ns.StartProfile.Factor(h)
    local data = ns.Copy(p.data)
    if p.fit then p.fit(data, w / s, h / s, s) end
    ns.StartProfile.Scale(data, s)
    data.movers = W.Places(role, w, h) or data.movers
    return data
end
-- The owner's screen (3840 x 1600) in UIParent's units: the places of all roles are made for it.
W.SCREEN = { w = 2842, h = 1184 }
W.NARROWEST = 1.7  -- width by height the places are checked for: from 16:9 (1.78) on

local copy = ns.Copy

-- Start profile of damage and tank.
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
    of.healPrediction, of.threatEnemy = true, true
    of.auras = type(of.auras) == "table" and of.auras or {}
    of.auras.onlyMine = false
end

-- Start profile of the healer (StartHealer.lua): its settings whole, its places over the computed ones.
local HEAL = START and START.healer
if HEAL then
    local places = {}
    for id, spec in pairs(W.HEALER_PLACES) do places[id] = spec end
    for id, spec in pairs(HEAL.places) do places[id] = spec end
    local preset = W.PRESETS.healer
    preset.data = copy(HEAL.data)
    preset.data.movers = {}
    preset.fromStart = true
    W.ROLE_PLACES.healer = places
end

-- The designs "BoroLite" and "BoroStyle" (StartPoster.lua, StartPoster2.lua), each for the three roles.
-- old: what the two for damage were called; a profile with that name still counts as theirs.
W.OLD = { poster = "Plakat", poster2 = "Plakat 2" }
W.LINES = {
    { title = "Standard", text = "Schlichte, schlanke Fenster", "tank", "dps", "healer" },
    { title = "BoroLite", text = "Große Zahlen neben kräftigen schrägen Balken", "posterTank", "poster", "posterHealer" },
    { title = "BoroStyle", text = "Sehr große Zahlen über feinen schrägen Strichen", "poster2Tank", "poster2", "poster2Healer" },
}
if START then
    for i, make in pairs({ [2] = START.Lite, [3] = START.Style }) do
        for n, kind in ipairs({ "tank", "dps", "healer" }) do
            local p, id = make(kind), W.LINES[i][n]
            local base = W.PRESETS[kind]
            p.design, p.name, p.title, p.points = W.LINES[i].title, base.name, base.title, base.points
            W.PRESETS[id] = p
        end
    end
end
-- The role a base profile is made for: "tank", "dps" or "healer".
function W.Kind(id)
    for _, line in ipairs(W.LINES) do
        for n, kind in ipairs({ "tank", "dps", "healer" }) do if line[n] == id then return kind end end
    end
end

-- Preset values over a profile, table by table; a place is replaced whole.
local function merge(into, from)
    for k, v in pairs(from) do
        if type(v) == "table" and (v[1] == nil or type(v[1]) == "table") and type(into[k]) == "table" then
            merge(into[k], v)
        else
            into[k] = copy(v)
        end
    end
end

-- The quest tracker right under BoroUI's minimap, as wide as it.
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
    if not p then return nil end
    return p.design and p.design .. " " .. L(p.name) or L(p.name)
end
-- Is this the name of the role's base profile, also the one it had before.
function W.IsProfile(role, name)
    local old = W.OLD[role]
    return name ~= nil and (name == W.ProfileName(role) or old ~= nil and (name == L(old) or name == old))
end

-- The size of UIParent, in hundredths like every number of an export.
local function screen()
    local function two(v) return math.floor(v * 100 + 0.5) / 100 end
    return two(UIParent:GetWidth() or 1920), two(UIParent:GetHeight() or 1080)
end

-- What a profile began as: profile.base = { role, w, h }, role false for a new one; w, h: the screen it was made
-- for. look: the meter's look it was made with, when a login has laid later parts over that (DMS.Migrate);
-- rows: the player picked the meter's design "Plakat" anew (RowDesigner.Lay).
-- It goes along when the profile is renamed, copied, exported and imported.
function W.MarkNew(name) BorometerDB.profiles[name].base = { role = false } end
-- Profiles from before this mark: told by their name, once, and taken as made for the screen of today.
function W.Recognize()
    for name, p in pairs(BorometerDB.profiles) do
        if type(p) == "table" and (type(p.base) ~= "table" or p.base.role == nil) then
            p.base = { role = false }
            for role in pairs(W.PRESETS) do if W.IsProfile(role, name) then p.base.role = role end end
            if p.base.role then p.base.w, p.base.h = screen() end
            -- "BoroLite" and "BoroStyle" were made with version 2 then; `line`: the breakdown is the design's own.
            local m = type(p.meter) == "table" and p.meter or {}
            local design = p.base.role and W.PRESETS[p.base.role].design
            if design and not (type(m.spellRow) == "table" and m.spellRow.line) then p.base.look = 2 end
        end
    end
end
W.Recognize()
ns.Config:Register("base", {})  -- a section: copies, export, import and undo know it

-- The role whose base profile runs in this session, or nil. A profile chosen a moment ago
-- only runs after the reload.
function W.ProfileRole()
    if ns.Config:Get("base").role == nil then W.Recognize() end
    local role = ns.Config:Get("base").role
    return W.PRESETS[role] and role or nil
end
-- The settings this profile began with, without BoroUI's defaults; empty for a new profile.
function W.StartSettings()
    local role, base = W.ProfileRole(), ns.Config:Get("base")
    if not role then return {} end
    local w, h = screen()
    local data = W.Settings(role, tonumber(base.w) or w, tonumber(base.h) or h)
    data.meter.lookVersion = tonumber(base.look) or data.meter.lookVersion
    return data
end

-- Everything in this profile back to a new one, with a reload.
function W.Reset()
    local name = ns.Config:ProfileName()
    ns.Config:Backup("vor: Profil zurücksetzen")
    BorometerDB.profiles[name] = {}
    W.MarkNew(name)
    ReloadUI()
end
-- The values of an export into this profile. Those of a new profile are single changes: what this one
-- began as stays.
function W.Merge(text)
    local Config = ns.Config
    local p = BorometerDB.profiles[Config:ProfileName()]
    local was = copy(p.base)
    local ok, why = Config:MergeIntoCurrent(text)
    if ok then
        local base = Config:DecodeProfile(text).base
        p.base = base and base.role and base or was
    end
    return ok, why
end

-- "Für diesen Bildschirm anordnen": every element to its default place, in a base profile to
-- the role's place, moved apart where this screen is too narrow (Core/MoverFit.lua).
-- only: nothing happens unless the profile in use is the base profile of that role.
function W.Arrange(only)
    local role = W.ProfileRole()
    if only and only ~= role then return end
    local size = ns.Config:Get("ownframes").allScale
    local w, h = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
    local places = role and W.Places(role, w, h, size)
    if not places then return ns.MoverFit.Arrange() end
    -- An exact preset made these places for this very screen.
    if W.PRESETS[role].exact then
        -- "Defer" waits for the end of combat: frames must not move in a fight.
        return ns.Combat:Defer(function()
            local movers = ns.Config:Get("movers")
            for id, spec in pairs(places) do movers[id] = ns.Copy(spec) end
            ns.Mover:Reapply()
        end)
    end
    -- w = 0: nothing is moved apart.
    if w / h >= W.NARROWEST then return ns.MoverFit.Arrange(places, { w = 0 }) end
    ns.MoverFit.Arrange(places, { places = W.Places(role, W.SCREEN.w, W.SCREEN.h, size), w = W.SCREEN.w, h = W.SCREEN.h })
end

-- The role's group auras as aura elements of the party setting and of every raid tier.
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
-- keep: a profile that exists stays as it is (the welcome window on a second character).
function W.UseRole(role, keep)
    local p = W.PRESETS[role]
    if not p then return false end
    local name = W.ProfileName(role)
    local db = BorometerDB
    if keep and db.profiles[name] then return ns.Config:UseProfile(name) end
    -- Sizes and places from the size of UIParent now (resolution and UI scale).
    local w, h = screen()
    local data = W.Settings(role, w, h)
    if not db.profiles[name] then
        db.profiles[name] = data
    else
        -- Choosing the base profile again sets the role's settings and places again.
        ns.Config:Backup("vor: Basisprofil anwenden", nil, name)
        merge(db.profiles[name], data)
    end
    local prof = db.profiles[name]
    prof.base = { role = role, w = w, h = h }
    -- The role's group auras replace the entries whole (a merge would keep a free place).
    if not p.fromStart then W.GroupAuras(p, prof) end
    -- The boss debuffs on again where the role has them.
    local boss = prof.ownframes and type(prof.ownframes.frames) == "table" and prof.ownframes.frames.boss
    local bossAuras = type(boss) == "table" and type(boss.elements) == "table" and boss.elements.debuffs
    if data.ownframes.frames.boss.bossAuras == false and type(bossAuras) == "table" then bossAuras.show = true end
    prof.movers = type(prof.movers) == "table" and prof.movers or {}
    -- On a screen narrower than 16:9 the places are moved apart after the reload (Core/MoverFit.lua):
    -- only then the frames have the sizes of this profile.
    BorometerDB.arrangeMovers = BorometerDB.arrangeMovers or {}
    -- exact: the preset made its places for this very screen, nothing is moved afterwards.
    BorometerDB.arrangeMovers[ns.charKey] = not p.exact and w / h < W.NARROWEST and role or nil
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
    -- Forever: the role of the talent tree with the most points.
    if ns.Spec.Known() and ns.Spec.Role() then return ns.Spec.Role() end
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

local win
-- The welcome screen: the nine base profiles as tiles (ProfileTiles.lua).
local function build()
    local UI, ROOM = ns.UI, 624
    local chosen, go
    local grid
    win = UI.Dialog("Willkommen", "Wähle dein Basisprofil", ROOM + 56, 404, true)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetToplevel(true)
    local intro = Theme:Text(win, nil, C.dim, "label")
    intro:SetPoint("TOPLEFT", 28, -58)
    intro:SetWidth(ROOM)
    intro:SetJustifyH("LEFT")
    intro:SetWordWrap(true)
    intro:SetText(L("BoroUI richtet alles passend zu deiner Rolle ein. Die Rolle bestimmt Aufbau und Inhalt, die Reihe das Aussehen. Alles lässt sich danach unter /boro ändern."))
    local function paint()
        grid:Draw()
        grid:Mark(chosen or false)
        go:SetShown(chosen ~= nil)
        if chosen then go.label:SetText(L("Als %s starten"):format(W.ProfileName(chosen))) end
    end
    grid = ns.ProfileTiles.New(win, ROOM, function(role)
        chosen = role
        paint()
    end)
    grid:SetPoint("TOPLEFT", 28, -100)
    win:SetHeight(100 + grid:GetHeight() + 64)
    for role, tile in pairs(grid.tiles) do tile:SetScript("OnDoubleClick", function() W.Choose(role) end) end
    win.cards = grid.tiles

    -- Bottom: quiet choices left, the one hot button right.
    local keep = UI.Button(win, "Aktuelles Profil behalten", 200, function()
        seen()[ns.charKey] = true
        win:Hide()
    end)
    keep:SetPoint("BOTTOMLEFT", 28, 18)
    local later = UI.Button(win, "Später", 100, function() win:Hide() end)
    later:SetPoint("LEFT", keep, "RIGHT", 8, 0)
    go = UI.Button(win, "", 240, function() if chosen then W.Choose(chosen) end end)
    go:SetHot(true)
    go:SetPoint("BOTTOMRIGHT", -28, 18)
    -- No note about the reload here: the reload window after the choice says it.
    win:HookScript("OnShow", function()
        chosen = W.SuggestedRole()
        paint()
    end)
    chosen = W.SuggestedRole()
    paint()
    W.window = win  -- tests
end

-- Blizzard's damage meter on with a base profile, unless Details is there.
function W.MeterOn()
    local details = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Details")
    if details or not (C_CVar and C_CVar.SetCVar) then return end
    pcall(C_CVar.SetCVar, "damageMeterEnabled", "1")
end

-- again: the base profile gets the role's settings and places again (asked for on the profile page).
function W.Choose(role, again)
    if InCombatLockdown() then
        ns.Debug.Print(L("Im Kampf geht das nicht; nach dem Kampf noch einmal."))
        return
    end
    if not W.UseRole(role, not again) then return end
    seen()[ns.charKey] = true
    -- Other addons now, in this session: they save their settings at the reload that follows.
    -- "BoroLite" and "BoroStyle" leave them and Blizzard's switches alone.
    if W.PRESETS[role].role then
        BorometerDB.placeAddons = BorometerDB.placeAddons or {}
        BorometerDB.placeAddons[ns.charKey] = role
        W.PlaceAddons()
        W.MeterOn()
    end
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

-- Other addons BoroUI skins get a fitting place once, when a base profile is chosen.
W.ADDON_PLACES = {
    -- Details: window 1 bottom right above the bars; a second window linked below follows it.
    Details = function(role)
        -- Two linked windows in BoroUI's standard for Details, showing what the role watches.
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
        -- Low on the right, above the bag bar and the micro menu.
        w1.baseframe:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -24, 112 + below)
        if type(w1.SaveMainWindowPosition) == "function" then pcall(w1.SaveMainWindowPosition, w1) end
        if below > 0 and type(w2.SaveMainWindowPosition) == "function" then pcall(w2.SaveMainWindowPosition, w2) end
    end,
    -- Questie's tracker: right, under the minimap, growing down.
    Questie = function()
        local Q = rawget(_G, "Questie")
        local profile = Q and Q.db and Q.db.profile
        if type(profile) ~= "table" then return end
        local loc = { "TOPRIGHT", "UIParent", "TOPRIGHT", -24, -330 }
        profile.TrackerLocation = loc
        profile.trackerSetpoint = "TOPRIGHT"
        -- BoroUI's standard settings for Questie; its own tracker is off.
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
