local ns = BoroUI_NS
-- Base profile "Plakat 1": every part in the design "Plakat", large and placed for a wide screen.
-- What it does not name is as in the start profile of damage and tank. Sizes and places that follow
-- the screen: `fit` and `place` at the end.
local START = ns.StartProfile
local data = ns.Copy(START.data)
local function set(section, values)
    local t = data[section] or {}
    data[section] = t
    for k, v in pairs(values) do t[k] = v end
end
-- An aura block of a unit frame; its shape is `auraShape`.
local function auras(filter, size, perRow, max, place)
    local e = { show = true, filter = filter, size = size, perRow = perRow, max = max, spacing = 2 }
    for k, v in pairs(place) do e[k] = v end
    return e
end

-- The width is that of the bars; the number stands beside them.
local WIDTH, HEALTH, POWER, NUMBER = 340, 30, 6, 72
local START_FRAMES = data.ownframes.frames
local frames = {
    player = { width = WIDTH, health = HEALTH, power = POWER, numberSize = NUMBER },
    -- Own debuffs under the target's cast bar, from the outer end of the bar inwards.
    target = { width = WIDTH, health = HEALTH, power = POWER, numberSize = NUMBER,
        elements = { debuffs = auras("own", 24, 8, 16, { grow = "left", x = WIDTH - 8 * 26, y = -110 }) } },
    tot = { width = 110, health = 18, power = 0, numberSize = 28, showHealth = true, wide170 = true },
    focus = { width = 200, health = 20, power = 4, numberSize = 32, showLevel = false,
        elements = { debuffs = auras("own", 20, 6, 6, { side = "right", grow = "right" }) } },
    pet = { width = 130, health = 14, power = 4, wide170 = true },
    party = { width = 260, health = 44, power = 5, showName = true, showHealth = true, showLevel = false, groupAuras = true,
        elements = { level = { show = false }, debuffs = auras("dispellable", 22, 6, 6, { side = "right", grow = "right" }),
            buffs = auras("timed", 14, 5, 5, { side = "inside", grow = "left" }) } },
    boss = START_FRAMES.boss,
}
for _, tier in ipairs(data.ownframes.raid.tiers) do
    frames[tier.id] = START_FRAMES[tier.id]
    frames[tier.id].style = "poster"
end
set("ownframes", { style = "poster", posterForm = "blade", auraShape = "slant", text = "percent", partyStyle = "list",
    partyGap = 14, groupGap = 8, frames = frames })

local cast = data.ownframes.cast
cast.layouts.player.icon.show = false
cast.place.player = { mode = "free" }

set("playerauras", { shape = "slant" })
local buffs, debuffs = data.playerauras.buffs, data.playerauras.debuffs
buffs.size, buffs.perRow, buffs.max, buffs.growX, buffs.timerSize = 36, 14, 28, "left", 13
debuffs.size, debuffs.perRow, debuffs.max, debuffs.growY, debuffs.timerSize = 32, 8, 16, "up", 13
set("auralook", { durationColor = "accent" })

set("actionbars", { shape = "slant" })
data.actionbars.bars[9] = { size = 30, spacing = 4 }

set("look", { windows = "poster" })
-- Signs without a plate, in one row: its holder is then as wide as the row and sits in the corner.
set("micromenu", { style = "icons", orient = "horizontal" })
set("tooltips", { design = "poster" })
set("xpbar", { design = "line", color = "classic" })
set("questtracker", { style = "poster", showLevel = false, width = 240 })
set("minimap", ns.MinimapLook.PresetData("poster"))
-- Only which skin the button for Details applies; Details itself stays as it is until the player clicks.
set("detailsskin", { design = "poster", version = ns.DetailsSkin.VERSION })
-- A plain rectangle: the game draws quest areas over the whole map frame, a slanted mask cannot cut them.
set("minimap", { head = true, mapSize = 250, shape = "square" })

-- The meter takes the design as the choice on its page does, so "Eigenes" there leads back.
local meter = data.meter
for k in pairs(ns.DamageMeterSkin.POSTER) do
    if meter[k] == nil then meter[k] = ns.Copy(ns.Config:Defaults("meter")[k]) end
end
ns.DamageMeterSkin.SetPoster(true, meter)
meter.valueSize = 22  -- for rows of 24 to 26; lower rows make it smaller by themselves
meter.corner = false

-- How much larger everything is on a screen w units wide: 100 % at 16:9, up to 125 % at 21:9.
local function sizeFor(w) return math.max(1, math.min(1.25, math.floor(w / 2270 * 20 + 0.5) / 20)) end
-- The saved places for a screen of w x h units, with parts k times as large.
-- The unit frames and bars are drawn at four fifths of that (the owner found the first sizes too large).
local function small(w) return 0.8 * sizeFor(w) end
local function place(w, h, k)
    k = k or small(w)
    local near = 0.179 * w - 209  -- from the middle to player and target: closer together on a narrow screen
    local row, group = -0.2 * h, -0.22 * h
    local bar = near + (WIDTH - 4) * k  -- the outer end of the player's bar; the slant takes 4
    local out = {
        Unit_player = { "RIGHT", "CENTER", -near, row },
        Unit_target = { "LEFT", "CENTER", near, row },
        Unit_tot = { "LEFT", "CENTER", near + 450 * k, row },
        Unit_focus = { "LEFT", "CENTER", near, row + 106 * k },
        Unit_pet = { "TOPLEFT", "CENTER", -bar, row - 56 * k },
        PlayerAuras_debuffs = { "BOTTOMLEFT", "CENTER", -bar, row + 44 * k },
        PlayerAuras_buffs = { "TOPRIGHT", "TOPRIGHT", -16, -16 },
        ActionBar1 = { "BOTTOM", "BOTTOM", 0, 18 },
        ActionBar2 = { "BOTTOM", "BOTTOM", 0, 22 + 40 * k },
        ActionBar3 = { "BOTTOM", "BOTTOM", 0, 26 + 80 * k },
        ActionBar9 = { "BOTTOMLEFT", "BOTTOM", -240 * k - 22, 30 + 120 * k },
        CastBar_player = { "BOTTOM", "BOTTOM", 0, 72 + 120 * k },
        XPBar = { "BOTTOM", "BOTTOM", 0, 3 },
        RaidControl = { "BOTTOMLEFT", "TOPLEFT", 40, group + 14 },
        Unit_boss = { "TOPLEFT", "TOPRIGHT", -300 - 270 * k, -0.16 * h },
        Minimap = { "TOPRIGHT", "TOPRIGHT", -16, -130 },
        QuestTracker = { "TOPRIGHT", "TOPRIGHT", -16, -454 },
        -- The damage meter fits between the group and the chat; its place is Blizzard's.
        Holder_chat = { "BOTTOMLEFT", "BOTTOMLEFT", 16, 30 },
        Holder_micromenu = { "BOTTOMRIGHT", "BOTTOMRIGHT", -16, 16 },
        Holder_bagbar = { "BOTTOMRIGHT", "BOTTOMRIGHT", -16, 60 },
        -- The loot window left of the player's number, the durability figure right of the bars: clear of the frames.
        Holder_loot = { "TOPRIGHT", "CENTER", -bar - 120 * k, row + 30 },
        Holder_durability = { "BOTTOMLEFT", "BOTTOM", 262 * k + 30, 18 },
    }
    for _, id in ipairs({ "Unit_party", "Unit_raid", "Unit_raid20", "Unit_raid30", "Unit_raid40" }) do
        out[id] = { "TOPLEFT", "TOPLEFT", 40, group }
    end
    return START.posterRound(out, k)
end

-- Whole numbers; a scaled window counts in its own units.
function START.posterRound(out, k)
    for _, id in ipairs({ "Unit_player", "Unit_target", "Unit_tot", "Unit_focus", "Unit_pet" }) do
        out[id][3], out[id][4] = out[id][3] / k, out[id][4] / k
    end
    for _, p in pairs(out) do p[3], p[4], p[5] = math.floor(p[3] + 0.5), math.floor(p[4] + 0.5), 2 end
    return out
end

START.posterSize = sizeFor  -- also for "Plakat 2"

-- The profile keeps the name "Plakat" it always had.
START.poster = {
    name = "Plakat", title = "Plakat 1", data = data, place = place, fromStart = true, exact = true,
    points = { "Große Zahlen neben kräftigen schrägen Balken, Plätze für breite Bildschirme. Legt ein neues Profil an; dein jetziges bleibt." },
    -- The sizes that follow the screen, written into the new profile's data.
    fit = function(d, w, h)
        local k = small(w)
        d.ownframes.allScale = k
        d.ownframes.cast.place.player.width = math.floor(420 * k)
        for i = 1, 3 do d.actionbars.bars[i] = { size = math.floor(40 * k), spacing = 4 } end
        d.xpbar.width = math.floor(w - 32)  -- along the lower edge
        -- Down to the micro menu.
        d.questtracker.maxHeight = math.max(200, math.floor((h - 454 - 114) / 20) * 20)
    end,
}
