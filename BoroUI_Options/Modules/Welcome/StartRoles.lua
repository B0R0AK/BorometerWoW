local ns = BoroUI_NS
-- What a role adds to the designs "BoroLite" (StartPoster.lua) and "BoroStyle" (StartPoster2.lua),
-- and the size of a base profile on this screen.
local START = ns.StartProfile
local copy = ns.Copy

-- All base profiles are made for screens 1080 to 1300 units high (a unit is a pixel times the UI scale).
-- On a lower or higher screen the same picture is drawn smaller or larger: this is how much.
function START.Factor(h) return h < 1080 and h / 1080 or h > 1300 and h / 1300 or 1 end

local function times(t, s, ...)
    for _, key in ipairs({ ... }) do
        if type(t) == "table" and type(t[key]) == "number" then t[key] = math.floor(t[key] * s + 0.5) end
    end
end
local function hundredths(v) return math.floor(v * 100 + 0.5) / 100 end
-- The same for a section; a size the profile does not name is BoroUI's default times s.
local function section(d, name, s, ...)
    local default = ns.Config:Defaults(name)
    for _, key in ipairs({ ... }) do if d[name][key] == nil then d[name][key] = default[key] end end
    times(d[name], s, ...)
end

-- Every size of a profile s times as large.
function START.Scale(d, s)
    if s == 1 then return end
    local own = d.ownframes
    local all = (own.allScale or 0.85) * s
    own.allScale = hundredths(math.min(1.5, all))  -- the most the setting takes; the rest goes to each frame
    if all > 1.5 then
        for _, key in ipairs({ "player", "target", "tot", "focus", "pet", "party", "boss" }) do
            own.frames[key].scale = hundredths(all / 1.5)
        end
    end
    for _, tier in ipairs(own.raid.tiers) do own.frames[tier.id].scale = hundredths(s) end
    local cast = own.cast
    times(cast.place.player, s, "width")
    if cast.place.player.mode == "free" then  -- the others hang on their unit frame and grow with it
        local bar = cast.layouts.player
        times(bar, s, "height")
        times(bar.name, s, "size")
        times(bar.time, s, "size")
    end
    for _, bar in pairs(d.actionbars.bars) do
        bar.size, bar.spacing = bar.size or 38, bar.spacing or 4  -- BoroUI's defaults
        times(bar, s, "size", "spacing")
    end
    section(d, "actionbars", s, "hotkeySize", "countSize", "cdSize")
    for _, kind in pairs(d.playerauras) do
        times(kind, s, "size", "spacing", "rowSpacing", "timerSize", "countSize")
    end
    section(d, "questtracker", s, "width", "maxHeight", "headSize", "titleSize", "lineSize")
    section(d, "xpbar", s, "width", "height", "lineHeight", "textSize")
    d.minimap.mapScale = hundredths((d.minimap.mapScale or 1) * s)
    for _, key in ipairs({ "micromenu", "bagbar" }) do
        d.holders[key].scale = hundredths((d.holders[key].scale or 1) * s)
    end
end

-- These windows are scaled themselves: their places count in their own units and stay as they are.
local OWN = { Unit_player = true, Unit_target = true, Unit_tot = true, Unit_focus = true, Unit_pet = true,
    Minimap = true, Holder_micromenu = true, Holder_bagbar = true }
function START.ScalePlaces(places, s)
    if s ~= 1 then
        for id, p in pairs(places) do
            if not (OWN[id] or id:find("^Unit_raid")) then
                p[3], p[4] = math.floor(p[3] * s + 0.5), math.floor(p[4] * s + 0.5)
            end
        end
    end
    return places
end

-- The role on top of the design's settings.
START.ROLES = {}
function START.ROLES.dps() end

-- Threat on enemies too, everybody's debuffs on the target and the group, incoming heals.
function START.ROLES.tank(d)
    local own = d.ownframes
    local frames = own.frames
    own.threat, own.threatEnemy, own.healPrediction = true, true, true
    own.auras.onlyMine = false
    for _, key in ipairs({ "target", "focus", "party" }) do frames[key].elements.debuffs.filter = "all" end
end

-- The healer's group settings; the group stands as a grid under player and target.
function START.ROLES.healer(d)
    local own, heal = d.ownframes, START.healer.data
    local frames, from = own.frames, heal.ownframes
    own.colorMode, own.healPrediction, own.partyAlways, own.classPowerPos = "class", true, true, "above"
    own.healAbsorbTexture, own.shieldTexture = from.healAbsorbTexture, from.shieldTexture
    d.dispelglow = { enabled = true, mode = "mine", area = "health", raid = true, healthWash = heal.dispelglow.healthWash }
    -- No aura rows and no cast bar under the target: the group sits there.
    own.auras = { target = false, focus = false, onlyMine = true }
    frames.target.elements.debuffs.show = false
    own.cast.focus = false
    own.cast.place.target = { side = "above" }
    for _, tier in ipairs(own.raid.tiers) do
        frames[tier.id] = copy(from.frames[tier.id])
        frames[tier.id].style = "poster"
    end
    local party = frames.party.elements
    party.debuffs.filter, party.buffs.filter = "all", "own"
end

-- The healer's raid tiles in a field of wide x high units: name -> { width, height, width of the grid }.
local GAP = 2
local function tiles(wide, high)
    local out, tall = {}, math.floor(math.min(52, (high - 4 * GAP) / 5))
    for id, columns in pairs({ raid20 = 4, raid30 = 6, raid40 = 8 }) do
        local width = math.floor(math.min(150, (wide - (columns - 1) * GAP) / columns))
        out[id] = { width, tall, columns * (width + GAP) - GAP }
    end
    return out
end

-- f: the healer's field on this screen { left, right, top (from the middle), high }.
function START.HealFit(frames, f)
    for id, t in pairs(tiles(f.right - f.left, f.high)) do
        frames[id].width, frames[id].health = t[1], t[2] - 4
    end
end
-- The party begins under the player, the raid ends under the target: close to the character.
function START.HealPlaces(out, f)
    out.Unit_party = { "TOPLEFT", "CENTER", f.left, f.top }
    for id, t in pairs(tiles(f.right - f.left, f.high)) do
        out["Unit_" .. id] = { "TOPLEFT", "CENTER", f.right - t[3], f.top }
    end
    out.Unit_raid = copy(out.Unit_raid20)
    out.RaidControl = { "TOPLEFT", "TOPLEFT", 16, -16 }
end
-- Upper edge of the chat from the lower edge of the screen; it is Blizzard's and does not follow the factor s.
function START.ChatTop(s) return 30 + 150 / s end
