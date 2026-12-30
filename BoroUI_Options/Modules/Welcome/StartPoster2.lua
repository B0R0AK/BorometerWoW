local ns = BoroUI_NS
-- Base profiles "BoroStyle" for damage, tank and healer: the design "BoroLite" (StartPoster.lua) with the
-- large number on top and thin lines, and places of its own: wide frames at both sides, two rows of large
-- action buttons.
local START = ns.StartProfile

local function settings()
    local data = START.LiteData()
    local own = data.ownframes
    own.posterForm, own.partyGap, own.groupGap = "number", 32, 3

    local ON = { show = true }
    -- Widths that follow the screen stand in `fit`; a line is 40 % of `health`; the number sizes itself.
    local frames = own.frames
    frames.player = { health = 50, power = 7, numberSize = 0, elements = { resting = ON } }
    -- Own debuffs in the free half beside the target's number.
    frames.target = { health = 50, power = 7, numberSize = 0, elements = { debuffs = frames.target.elements.debuffs } }
    frames.target.elements.debuffs.x, frames.target.elements.debuffs.y, frames.target.elements.debuffs.grow = 0, 0, "right"
    frames.tot = { health = 26, power = 0, numberSize = 0, wide170 = true, elements = { health = ON } }
    frames.focus.health, frames.focus.numberSize = 26, 0
    frames.pet.health = 20
    frames.party.health, frames.party.power, frames.party.numberSize = 26, 0, 0
    frames.party.elements.level = ON
    -- Large enough to read at three quarters of the size.
    frames.party.elements.buffs.max, frames.party.elements.buffs.perRow, frames.party.elements.buffs.size = 3, 3, 26
    frames.party.elements.debuffs.size = 28
    frames.boss.numberSize, frames.boss.health = 0, 24

    -- The player's cast bar is large, the others are small.
    local cast = own.cast
    cast.shared = false
    local small = ns.Copy(cast.layouts.player)
    small.height, small.name.size, small.time.size = 10, 12, 14
    for _, key in ipairs({ "target", "focus", "boss" }) do cast.layouts[key] = ns.Copy(small) end
    cast.layouts.player.height, cast.layouts.player.name.size, cast.layouts.player.time.size = 18, 24, 24

    data.meter.selfGold = true
    ns.DamageMeterSkin.SetPosterForm("line", data.meter)
    for k, v in pairs({ headSize = 14, titleSize = 16, lineSize = 14 }) do data.questtracker[k] = v end
    for k, v in pairs({ zoneSize = 26, clockSize = 22 }) do data.minimap[k] = v end
    data.xpbar.lineHeight = 8
    data.actionbars.hotkeySize, data.actionbars.hotkeyPos, data.actionbars.cdSize = 12, "TOPLEFT", 20
    return data
end

-- The measures both `fit` and `place` need, for a screen w units wide; k: the size of the unit frames.
-- u: the unit frames are drawn at three quarters of k (the owner found the first sizes far too large).
local function measures(w, k)
    local u = 0.75 * k
    local m = { u = u, near = 0.11 * w, frame = math.floor(0.12 * w / u), tot = math.floor(0.063 * w / u),
        button = math.floor(0.021 * w), gap = math.floor(0.005 * w), buff = math.floor(0.0215 * w),
        map = math.max(230, math.floor(0.1135 * w)), edge = math.floor(16 + (k - 1) * 148) }
    m.totX = m.near + m.frame * u + 0.016 * w      -- left end of the target's target, from the middle
    m.bars = 12 * (m.button + m.gap) - m.gap       -- width of a row of buttons
    m.slim = 16 + 2 * m.button + m.gap - 4 + 8     -- lower edge of the row of small buttons
    m.top = 36 + 2 * (m.buff + 20) + 10            -- below the buffs
    m.tracker = m.top + m.map + 92
    -- On a wide screen its texts end where the lower edge of the slanted map ends.
    m.side = m.edge + math.floor((k - 1) * 4 * 0.12 * m.map)
    m.trackerW = math.min(310, math.floor((w / 2 - m.side - m.totX - m.tot * u - 10) / 10) * 10)
    return m
end

local function place(w, h, k)
    k = k and k / 0.75 or START.posterSize(w)  -- a given k is the size of the unit frames
    local m = measures(w, k)
    k = m.u
    local row = m.slim + 42 + 62 + 38 * k + 0.11 * h  -- lower edge of player and target, well above the bars
    local group, bar = -0.253 * h, m.near + m.frame * k
    local out = {
        Unit_player = { "BOTTOMRIGHT", "BOTTOM", -m.near, row },
        Unit_target = { "BOTTOMLEFT", "BOTTOM", m.near, row },
        Unit_tot = { "BOTTOMLEFT", "BOTTOM", m.totX, row + 36 * k },
        Unit_focus = { "BOTTOMLEFT", "BOTTOM", m.near, row + 0.47 * m.frame * k + 44 * k },
        Unit_pet = { "TOPLEFT", "BOTTOM", -bar, row - 8 },
        PlayerAuras_debuffs = { "BOTTOMLEFT", "BOTTOM", -bar, row + 0.47 * m.frame * k + 8 },
        PlayerAuras_buffs = { "TOPRIGHT", "TOPRIGHT", -m.edge, -36 },
        -- The upper row stands a little to the right: both rows lie on one slant.
        ActionBar1 = { "BOTTOM", "BOTTOM", 6, 12 + m.button + m.gap },
        ActionBar2 = { "BOTTOM", "BOTTOM", -6, 16 },
        ActionBar3 = { "BOTTOMRIGHT", "BOTTOM", m.bars / 2, m.slim },
        ActionBar9 = { "BOTTOMLEFT", "BOTTOM", -m.bars / 2, m.slim },
        CastBar_player = { "BOTTOM", "BOTTOM", 32, m.slim + 42 },
        XPBar = { "BOTTOM", "BOTTOM", 0, 3 },
        RaidControl = { "BOTTOMLEFT", "TOPLEFT", 0.0264 * w, group + 14 },
        Unit_boss = { "TOPLEFT", "TOP", bar + 10, -m.top },
        Minimap = { "TOPRIGHT", "TOPRIGHT", -m.edge, -m.top },
        QuestTracker = { "TOPRIGHT", "TOPRIGHT", -m.side, -m.tracker },
        Holder_chat = { "BOTTOMLEFT", "BOTTOMLEFT", 16, 30 },
        Holder_micromenu = { "BOTTOMRIGHT", "BOTTOMRIGHT", -16, 16 },
        Holder_bagbar = { "BOTTOMRIGHT", "BOTTOMRIGHT", -16, 60 },
        -- The loot window left of the player, the durability figure right of the bars: clear of the frames.
        Holder_loot = { "BOTTOMRIGHT", "BOTTOM", -bar - 30, row },
        Holder_durability = { "BOTTOMLEFT", "BOTTOM", m.bars / 2 + 30, 16 },
    }
    for _, id in ipairs({ "Unit_party", "Unit_raid", "Unit_raid20", "Unit_raid30", "Unit_raid40" }) do
        out[id] = { "TOPLEFT", "TOPLEFT", 0.0264 * w, group }
    end
    return out, k
end

-- The healer: player, target and the group below them left of the character. s: START.Factor.
local function field(w, h, m, s)
    local wide, gap, row = m.frame * m.u, 0.012 * w, 0.52 * h
    -- Down to the chat and the player's cast bar.
    local floor = math.max(START.ChatTop(s), m.slim + 92) + 10
    return { left = -m.near - 2 * wide - gap, right = -m.near, top = row - h / 2 - 12, high = row - 12 - floor, row = row, wide = wide }
end
local function healPlace(w, h, k, s)
    local out
    out, k = place(w, h, k)
    local m = measures(w, k / 0.75)
    local f = field(w, h, m, s)
    out.Unit_player = { "BOTTOMLEFT", "BOTTOM", f.left, f.row }
    out.Unit_target = { "BOTTOMRIGHT", "BOTTOM", f.right, f.row }
    out.Unit_tot = { "BOTTOMLEFT", "BOTTOM", f.right + 10, f.row }
    out.Unit_focus = { "BOTTOMLEFT", "BOTTOM", f.right - f.wide, f.row + 0.47 * f.wide + 44 * k }
    out.Unit_pet = { "BOTTOMRIGHT", "BOTTOM", f.left - 14, f.row }
    out.PlayerAuras_debuffs = { "BOTTOMLEFT", "BOTTOM", f.left, f.row + 0.47 * f.wide + 8 }
    out.Holder_loot = { "TOPLEFT", "BOTTOM", m.near, 0.55 * h }
    START.HealPlaces(out, f)
    return out, k
end

local function fit(d, w, h)
    local k = START.posterSize(w)
    local m, f = measures(w, k), d.ownframes.frames
    k = m.u
    d.ownframes.allScale = k
    f.player.width, f.target.width, f.tot.width = m.frame, m.frame, m.tot
    f.party.width = math.floor(0.1175 * w / k)
    f.boss.width = math.max(140, math.min(200, math.floor((w / 2 - math.max(m.side + m.trackerW, m.edge + m.map + 6) - m.near - m.frame * k - 20) / k)))
    d.ownframes.cast.place.player.width = math.floor(0.2 * w)
    d.playerauras.buffs.size, d.playerauras.buffs.spacing, d.playerauras.buffs.timerSize = m.buff, 10, 16
    d.minimap.mapSize = m.map
    for i = 1, 2 do d.actionbars.bars[i] = { size = m.button, spacing = m.gap } end
    -- The small third bar and the stances share the width of a row: 22 buttons.
    local tiny = math.min(32, math.floor((m.bars - 4) / 22) - 2)
    d.actionbars.bars[3], d.actionbars.bars[9] = { size = tiny, spacing = 2 }, { size = tiny, spacing = 2 }
    d.xpbar.width = math.floor(w - 32)
    d.questtracker.width = m.trackerW
    d.questtracker.maxHeight = math.max(200, math.floor((h - m.tracker - 300) / 20) * 20)  -- leaves room for the damage meter above bags and micro menu
end
local function healFit(d, w, h, s)
    fit(d, w, h)
    local m, frames = measures(w, START.posterSize(w)), d.ownframes.frames
    local f = field(w, h, m, s)
    START.HealFit(frames, f)
    -- Five of them in the field; `row`: a member without its gap.
    -- 356: narrower, the buffs would need a line of their own.
    frames.party.width = math.max(356, m.frame)
    local row = math.ceil(0.142 * frames.party.width) + 22
    d.playerauras.debuffs.perRow = 6  -- not wider than the player
    d.ownframes.partyGap = math.max(2, math.min(32, math.floor(f.high / 5 / m.u - row)))
end

function START.Style(role)
    local data, heal = settings(), role == "healer"
    START.ROLES[role](data)
    return { data = data, fromStart = true, exact = true, fit = heal and healFit or fit,
        place = function(...) return START.posterRound((heal and healPlace or place)(...)) end }
end
