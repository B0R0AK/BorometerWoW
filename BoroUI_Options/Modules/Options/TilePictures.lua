local ns = BoroUI_NS

-- The small pictures on the tiles of the overview (OverviewPage.lua): each part of BoroUI as a few
-- plain boxes that follow its settings. Invented values; the settings are only read. The boxes are
-- those of UI.DrawPlan (SwatchPick.lua): { x, y, w, h, ink, alpha, round, file } in a field of 76 x 36.
local P = {}
ns.TilePictures = P
local Theme = ns.Theme
local C = Theme.color
local SCALE = 1.7
P.W, P.H = math.floor(76 * SCALE), math.floor(36 * SCALE)
local GROUND, EDGE, WORD, DIM = C.ridge, C.thumb, C.inkHi, C.dim

local function get(section) return ns.Config:Get(section) end
-- A bar texture by its key; h: the height of the bar in the field.
local function bar(key, h) return ns.Look:BarFile(UIParent, key, h * SCALE) end
local function classInk()
    local _, class = UnitClass("player")
    local c = ns.IsPlain(class) and class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and { c.r, c.g, c.b } or C.pos
end

-- A drawing of SwatchPlans.lua in other colours. swap: ink -> { file, colour, colour ... }, one colour
-- per box; the last one stays for the rest.
local function tint(plan, swap)
    local out, used = {}, {}
    for i, b in ipairs(plan) do
        local s = swap[b[5]]
        if s then
            local n = math.min(#s, (used[s] or 1) + 1)
            used[s] = n
            b = { b[1], b[2], b[3], b[4], s[n], b[6], b[7], b[8] or s[1] }
        end
        out[i] = b
    end
    return out
end

local DRAW = {}
P.DRAW = DRAW  -- module, skin or page -> its boxes, now

-- The colours of BoroUI's unit frames.
local function health() return ns.OwnFramesModule._healthColor("player") end
local function power()
    return get("ownframes").powerColor == "accent" and C.amber or ns.OwnFramesModule.PowerColor("player")
end

function DRAW.OwnFrames()
    local key = get("ownframes").barTexture
    return tint(ns.UI.PLANS.unit[ns.OwnFramesModule.DesignName()], { [C.pos] = { bar(key, 14), health() }, [C.power] = { bar(key, 5), power() } })
end

-- The group as a list at the left or as a line of tiles on top, the raid beside or below it.
function DRAW.groupframes()
    local o, out, ink = get("ownframes"), {}, health()
    local file = bar(o.barTexture, 5)
    local function cell(x, y, w, h, part)
        out[#out + 1] = { x, y, w, h, GROUND }
        out[#out + 1] = { x, y, w * part, h, ink, 1, nil, file }
    end
    local list = o.partyStyle ~= "tiles"
    -- "Plakat": the number beside a slanted bar with the name in it, a thin strip below; raid tiles slanted.
    local tier = o.frames[ns.OwnFramesModule.RaidTier()]
    local poster, posterRaid = ns.OwnFramesModule.IsPoster(), tier and tier.style == "poster"
    local function slanted(x, y, w, h, part, own)
        ns.UI.RaidTile(out, x, y, w, h, part, true, own or ink)
    end
    local party, raid = cell, posterRaid and slanted or cell
    if poster then
        party = function(x, y, w, h, part)
            local number = w * 0.24
            out[#out + 1] = { x, y + h * 0.15, number - 1, h * 0.7, WORD }
            slanted(x + number + 0.5, y, w - number - 0.5, h - 2, part)
            slanted(x + number, y + h - 1.4, w - number - 0.5, 1.4, 1, power())
            out[#out + 1] = { x + number + h * 0.5, y + (h - 2) / 2 - 0.7, w * 0.3, 1.4, WORD }
        end
    end
    if ns.OwnFramesModule.Slant.IsStack("party") then  -- "Plakat 2": number, name and role over a thin line
        party = function(x, y, w, h, part)
            out[#out + 1] = { x, y, 5, 3.6, WORD }
            out[#out + 1] = { x + 8, y, 9, 1.7, WORD }
            out[#out + 1] = { x + 8, y + 2.6, 6, 1, DIM }
            slanted(x, y + 4.6, w, 1.4, part)
        end
    end
    for i = 0, 4 do
        if list then party(0, i * 7.4, 28, 6, 1 - i * 0.12) else party(i * 15.4, 0, 14.4, 9, 1 - i * 0.12) end
    end
    if o.raid.enabled ~= false then
        for i = 0, list and 14 or 9 do
            local col, row = i % (list and 3 or 5), math.floor(i / (list and 3 or 5))
            if list then raid(33 + col * 14.7, row * 7.4, 13.6, 6, 1 - i % 4 * 0.15)
            else raid(col * 15.4, 13 + row * 11, 14.4, 9, 1 - i % 4 * 0.15) end
        end
    end
    return out
end

function DRAW.CastBar()
    local CL = ns.CastLayout
    local o = CL.Config()
    -- Without a layout of its own the bar has the older switches (true / false).
    local lay = o.layouts and o.layouts.player or o
    local icon = lay.icon
    if type(icon) ~= "table" then icon = { show = icon } end
    local h = math.max(8, math.min(18, (tonumber(lay.height) or 14) * 0.8))
    if CL.Poster() then
        -- The spell above a slanted bar, the time in gold beside it.
        local out, x = {}, icon.show ~= false and icon.side ~= "right" and h + 10 or 0
        local w = 76 - 11 - (icon.show ~= false and h + 10 or 0)
        if icon.show ~= false then out[1] = { x > 0 and 0 or 76 - h - 8, 28 - h - 6, h + 8, h + 8, C.info } end
        ns.UI.Slab(out, x, 30 - h, w, h, GROUND)
        ns.UI.Slab(out, x, 30 - h, math.max(h * 2, w * 0.6), h, CL.Color("cast"))
        out[#out + 1] = { x + 4, 26 - h - 5, 26, 5, WORD }
        out[#out + 1] = { x + w + 2, 30 - h / 2 - 2.5, 8, 5, C.gold }
        return out
    end
    local y, w = (36 - h) / 2, 76
    local x = 0
    local out = {}
    if icon.show ~= false then
        w = w - h - 2
        x = icon.side == "right" and 0 or h + 2
        out[1] = { icon.side == "right" and w + 2 or 0, y, h, h, C.info }
    end
    out[#out + 1] = { x, y, w, h, GROUND }
    out[#out + 1] = { x, y, w * 0.6, h, CL.Color("cast"), 1, nil, bar(lay.texture, h) }
    out[#out + 1] = { x + 4, 16.5, 18, 3, WORD }
    out[#out + 1] = { x + w - 10, 16.5, 7, 3, WORD }
    return out
end

-- A row of buffs and below it a shorter one of debuffs, from the side they grow from.
function DRAW.PlayerAuras()
    local o, out = get("playerauras"), {}
    local slant = o.shape == "slant" and "Interface\\AddOns\\BoroUI\\Media\\slot-slant-32.tga" or nil
    local lean = slant and ns.ActionButtonSkin.LEAN or 0
    local function box(x, y, size, ink)  -- the slanted picture reaches half a lean past each side
        out[#out + 1] = { x - size * lean / 2, y, size * (1 + lean), size, ink, 1, nil, slant }
    end
    local function row(kind, y, size, count, inks, rim)
        local k = o[kind] or {}
        size = size * math.max(0.7, math.min(1.3, (k.size or (kind == "buffs" and 32 or 40)) / (kind == "buffs" and 32 or 40)))
        for i = 0, math.min(count, k.perRow or count) - 1 do
            local x = i * (size + 2)
            if k.growX ~= "right" then x = 76 - x - size end
            if rim then box(x - 0.8, y - 0.8, size + 1.6, rim) end
            box(x, y, size, inks[i % #inks + 1])
            if k.timer ~= false and k.timerPos ~= "on" then out[#out + 1] = { x + 1, y + size + 1.6, size - 2, 1.4, DIM } end
        end
    end
    row("buffs", 2, 9, 7, { C.info, C.pos, C.amber, C.catShield }, nil)
    row("debuffs", 19, 11, 4, { C.catNormal, C.deep }, C.neg)
    return out
end

-- Every bar the game shows, with its own number of columns; a narrow one stands at the right.
function DRAW.ActionBars()
    local AB, bars = ns.ActionBarsModule, get("actionbars").bars
    local lines, sides = {}, 0
    for i, b in ipairs(AB.BARS) do
        if not b.stance and not b.pet and (i == 1 or AB.BarShown(i)) then
            local o = bars[i] or {}
            local count, cols = o.count or 12, o.columns or 12
            if cols <= 2 then sides = math.min(2, sides + 1)
            else for n = 0, math.ceil(count / cols) - 1 do lines[#lines + 1] = math.min(cols, count - n * cols) end end
        end
    end
    local slant = ns.ActionButtonSkin.Slanted() and "Interface\\AddOns\\BoroUI\\Media\\slot-slant-32.tga" or nil
    local wide = slant and 1 + ns.ActionButtonSkin.LEAN or 1  -- the slanted picture is wider than its button
    local out, room = {}, 76 - sides * 8
    local rows = math.min(3, #lines)
    local size = room / 12 - 1
    local bottom = 18 + rows * (size + 2.5) / 2  -- bar 1 lies lowest, as in the game
    for r = 1, rows do
        for c = 0, lines[r] - 1 do
            out[#out + 1] = { (room - lines[r] * (size + 1)) / 2 + c * (size + 1), bottom - r * (size + 2.5), size * wide, size, C.catNormal, 1, nil, slant }
        end
    end
    for s = 1, sides do
        for r = 0, 4 do out[#out + 1] = { 76 - s * 8 + (slant and 1 or 2), r * 7.4, 6 * wide, 6, C.catNormal, 1, nil, slant } end
    end
    return out
end

function DRAW.MicroMenu() return ns.UI.PLANS.micro[get("micromenu").style] or ns.UI.PLANS.micro.bar end

function DRAW.CooldownManager()
    local o, out = get("cooldowns"), {}
    local round, y = o.shape == "round", 0
    local function row(on, n, size, inks)
        if on == false then return end
        for i = 0, n - 1 do
            local x = 38 - n * (size + 2) / 2 + 1 + i * (size + 2)
            if o.border then out[#out + 1] = { x - 0.6, y - 0.6, size + 1.2, size + 1.2, DIM, 1, round } end
            out[#out + 1] = { x, y, size, size, inks[i % #inks + 1], 1, round }
        end
        y = y + size + 2.5
    end
    row(o.show.essential, 5, 12, { C.info, C.amber, GROUND, C.pos })
    row(o.show.utility, 6, 8, { GROUND, C.catShield, C.deep })
    if o.show.buffBars ~= false then
        out[#out + 1] = { 12, y + 1, 52, 6, GROUND }
        out[#out + 1] = { 12, y + 1, 34, 6, ns.CooldownSkin.Color(o.barColor), 1, nil, bar(o.barTexture, 6) }
    end
    return out
end

function DRAW.SwingTimer()
    local o, out = get("swing"), {}
    for i, key in ipairs({ "main", "off" }) do
        local y = i * 13 - 5
        out[#out + 1] = { 0, y, 76, 9, GROUND }
        out[#out + 1] = { 0, y, i == 1 and 52 or 30, 9, ns.CooldownSkin.Color(o.colors[key], o.rgb[key]), 1, nil, bar(o.texture, 9) }
        if o.showLabel ~= false then out[#out + 1] = { 4, y + 3, 18, 3, WORD } end
        if o.showTime ~= false then out[#out + 1] = { 66, y + 3, 7, 3, WORD } end
    end
    return out
end

-- Three rows in the colours of the meter's rows.
local ROW_CLASSES = { "MAGE", "ROGUE", "DRUID" }
function DRAW.DamageMeterSkin()
    local o = get("meter")
    local swap = { bar(o.barTexture, 5) }
    for i, class in ipairs(ROW_CLASSES) do
        local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        swap[i + 1] = o.colorMode == "amber" and C.amber or o.colorMode ~= "series" and c and { c.r, c.g, c.b } or Theme.series[i]
    end
    if o.barCut then
        -- The slanted ends keep their pictures: only the inks change.
        local out, n = {}, 0
        for i, b in ipairs(ns.UI.PLANS.rows[o.posterForm or "blade"]) do
            local ink = b[5]
            if ink == C.amber then
                if b[1] == 0 then n = n + 1 end  -- each bar begins at the left edge
                ink = n == 1 and o.selfGold and C.gold or swap[n + 1]
            end
            out[i] = { b[1], b[2], b[3], b[4], ink, b[6], b[7], b[8] }
        end
        return out
    end
    return tint(ns.UI.PLANS.meter[o.chrome] or ns.UI.PLANS.meter.flat, { [C.amber] = swap })
end

function DRAW.XPBar()
    local o = get("xpbar")
    local ink = o.color == "class" and classInk() or o.color == "classic" and C.power or C.amber
    local file = bar(o.texture ~= "metal" and o.texture or "flat", 8)
    local ticks, out = math.min(10, o.ticks or 0)
    if o.design == "line" then
        if o.orientation == "vertical" then
            return { { 37, 0, 2.5, 36, GROUND }, { 37, 8, 2.5, 28, C.info, o.restedBar == false and 0 or 0.65 }, { 37, 15, 2.5, 21, ink } }
        end
        out = o.text ~= "off" and { { 0, 11, 9, 5, C.gold } } or {}
        ns.UI.Slab(out, 0, 19, 76, 3, GROUND)
        if o.restedBar ~= false then out[#out + 1] = { 46, 19, 14, 3, C.info, 0.65 } end
        ns.UI.Slab(out, 0, 19, 46, 3, ink)
        return out
    end
    if o.orientation == "vertical" then
        out = { { 34, 0, 8, 36, GROUND }, { 34, 8, 8, 28, C.info, o.restedBar == false and 0 or 0.5 }, { 34, 15, 8, 21, ink, 1, nil, file } }
        for i = 1, ticks - 1 do out[#out + 1] = { 34, i * 36 / ticks, 8, 0.6, C.pitch } end
        return out
    end
    out = { { 0, 14, 76, 8, GROUND }, { 0, 14, 60, 8, C.info, o.restedBar == false and 0 or 0.5 }, { 0, 14, 46, 8, ink, 1, nil, file } }
    for i = 1, ticks - 1 do out[#out + 1] = { i * 76 / ticks, 14, 0.6, 8, C.pitch } end
    if o.text == "always" then
        local y = (o.textPos == "above" or o.textPos == "outside") and 8 or o.textPos == "below" and 25 or 16.5
        out[#out + 1] = { 28, y, 20, 3, WORD }
    end
    return out
end

function DRAW.UnitFrames()
    local o = get("unitframes")
    return tint(ns.UI.PLANS.unit[o.player.portrait == false and "flat" or "portrait"],
        { [C.pos] = { bar(o.barTexture, 14), o.player.classColor and classInk() or C.pos } })
end

function DRAW.Minimap()
    local o = get("minimap")
    local shape = Theme.minimapShape[o.shape] or Theme.minimapShape.square
    local head = o.head and (shape.lean or o.headPos ~= "over" and o.headPos ~= "ring")
    local size, below = head and (shape.lean and 28 or 29) or 35, o.headPos == "bottom" or shape.lean and o.headPos == "ring"
    local x, y = 38 - size / 2, head and not below and 7 or 0.5
    local high = shape.wide and o.slantWide and size / shape.aspect or size
    if below then y = y + size - high end
    local out = {}
    if shape.round or shape.lean or o.surface == "none" then out[1] = { x - 0.8, y - 0.8, size + 1.6, high + 1.6, DIM, 0.7, nil, shape.fill }
    else out[1] = { x - 1, 0, size + 2, 36, GROUND } end
    out[2] = { x, y, size, high, C.comb2, 1, nil, shape.fill }
    out[3] = { x, y, size, high, C.pos, 0.35, nil, shape.fill }
    out[4] = { 36.5, y + high / 2 - 1.5, 3, 3, WORD, 1, true }
    if o.head and shape.lean then
        -- "Schräg": name and clock below each other, flush with the end of the edge.
        local right = below and x + size * (1 - shape.lean) or x + size
        local at = below and 31 or 1
        if o.show.zone ~= false then out[#out + 1] = { right - 14, at, 14, 2, WORD } end
        if o.show.clock ~= false then out[#out + 1] = { right - 7, at + 3, 7, 2, C.gold } end
    elseif o.head then
        local at = head and (below and 32 or 2.5) or y + 4
        if o.show.zone ~= false then out[#out + 1] = { x + (head and 2 or 8), at, 10, 2, WORD } end
        if o.show.clock ~= false then out[#out + 1] = { x + size - (head and 8 or 12), at, 6, 2, o.clockColor == "gold" and C.gold or C.inkSoft } end
    end
    return out
end

-- A map with the kinds of points that are switched on.
function DRAW.MapExtras()
    local o = get("worldmap")
    local out = { { 6, 0, 64, 36, GROUND }, { 8, 2, 60, 32, C.catShield, 0.45 }, { 14, 7, 26, 17, C.pos, 0.35 }, { 32, 14, 28, 15, C.pos, 0.35 } }
    local function point(on, x, y, ink) if on then out[#out + 1] = { x, y, 4, 4, ink, 1, true } end end
    point(o.dungeons, 20, 11, C.info)
    point(o.raids, 47, 19, C.neg)
    point(o.travel, 34, 17, C.inkSoft)
    point(o.spirits, 24, 18, WORD)
    if o.neighbors then out[#out + 1] = { 49, 6, 15, 4, C.pitch } out[#out + 1] = { 51, 7.4, 11, 1.4, WORD } end
    return out
end

function DRAW.QuestTracker()
    local o, out = get("questtracker"), {}
    if o.style == "poster" then
        -- Text only, aligned right; the counters gold.
        out[1] = { 58, 2.2, 12, 1.8, DIM }
        for i = 0, 2 do
            local y, w = 8 + i * 9.5, 30 - i * 5
            out[#out + 1] = { 70 - w, y, w, 2.6, C.text }
            out[#out + 1] = { 28 + i * 3, y + 4.4, 34 - i * 3, 1.8, DIM }
            out[#out + 1] = { 64, y + 4, 6, 2.4, C.gold }
        end
        return out
    end
    local thread = o.style == "thread"
    if not thread and (o.background == "card" or o.background == "glass") then
        out[1] = { 6, 0, 64, 36, GROUND, o.background == "glass" and 0.4 or 0.9 }
    end
    if not thread and o.background ~= "none" then out[#out + 1] = { 6, 0, 64, 7, EDGE } end
    out[#out + 1] = { 10, 2.2, 18, 2.6, WORD }
    if thread then out[#out + 1] = { 11.6, 12, 0.8, 18, DIM } end
    for i = 0, 1 do
        local y, x = 10.5 + i * 13, thread and 18 or 10
        if thread then out[#out + 1] = { 10, y - 0.5, 4, 4, C.inkSoft, 1, true } end
        out[#out + 1] = { x, y, 30 - i * 6, 2.6, C.text }
        if o.showLevel then out[#out + 1] = { 62, y, 4, 2.6, C.dimmer } end
        out[#out + 1] = { x + 3, y + 5, 34, 1.8, DIM }
        if o.progressBars then
            out[#out + 1] = { x + 3, y + 8.4, 34, 1.2, EDGE }
            out[#out + 1] = { x + 3, y + 8.4, 20 - i * 8, 1.2, C.amber }
        end
    end
    return out
end

-- One large bag, or two small ones.
function DRAW.Bags()
    local one, out = GetCVar("combinedBags") == "1", {}
    for i = 0, one and 0 or 1 do
        local x, w = one and 10 or i * 40, one and 56 or 36
        out[#out + 1] = { x, 0, w, 36, GROUND }
        out[#out + 1] = { x + 3, 2.2, 14, 2.4, WORD }
        for n = 0, (one and 7 or 4) * 3 - 1 do
            local cols = one and 7 or 4
            out[#out + 1] = { x + 3.4 + n % cols * 7.4, 7.5 + math.floor(n / cols) * 9, 6, 6, n % 5 == 0 and C.catShield or EDGE }
        end
    end
    return out
end

-- The figure between its slots; the design "Bühne" gives it a lit ground.
function DRAW.CharacterFrame()
    local stage = get("character").stage
    local out = { { 12, 0, 52, 36, GROUND }, { 21, 2, 34, 32, stage and C.deep or C.pitch, stage and 0.8 or 0.5 } }
    out[#out + 1] = { 34, 6, 8, 8, DIM, 1, true }
    out[#out + 1] = { 31, 16, 14, 16, DIM }
    for i = 0, 3 do
        out[#out + 1] = { 14, 2.5 + i * 8, 5, 6, C.catShield }
        out[#out + 1] = { 57, 2.5 + i * 8, 5, 6, C.catShield }
    end
    return out
end

function DRAW.Talents()
    local out = { { 12, 0, 52, 36, GROUND }, { 37.6, 6, 0.8, 24, DIM }, { 24, 17.6, 28, 0.8, DIM } }
    for _, at in ipairs({ { 38, 6, 1 }, { 24, 18, 1 }, { 38, 18, 1 }, { 52, 18 }, { 38, 30 }, { 24, 30 }, { 52, 30 } }) do
        out[#out + 1] = { at[1] - 3.5, at[2] - 3.5, 7, 7, at[3] and C.amber or EDGE, 1, true }
    end
    return out
end

function DRAW.Chat()
    local o, out = get("chatskin"), {}
    local above, line = o.inputPos == "above", o.input ~= "none"
    local top = line and above and 8 or 0
    if o.surface == "card" or o.surface == "fade" then out[1] = { 2, top, 72, 28, GROUND, o.surface == "card" and 0.9 or 0.45 } end
    if o.head and o.surface ~= "none" then out[#out + 1] = { 2, top, 72, 6, EDGE } end
    out[#out + 1] = { 6, top + 2, 10, 2.2, WORD }
    out[#out + 1] = { 20, top + 2, 10, 2.2, DIM }
    for i, ink in ipairs({ C.text, C.pos, C.info, C.text }) do
        out[#out + 1] = { 6, top + 4 + i * 4.8, ({ 50, 36, 58, 28 })[i], 2, ink }
    end
    if line then
        local y = above and 0 or 30
        out[#out + 1] = o.input == "line" and { 2, y + 5, 72, 0.8, DIM } or { 2, y, 72, 6, EDGE }
        out[#out + 1] = { 6, y + 2, 14, 2, DIM }
    end
    return out
end

function DRAW.Tooltips()
    local o = get("tooltips")
    if o.design == "poster" then
        -- Name on a slanted flag, the number beside it, the health as a strip on the card.
        local out = { { 9, 10, 58, 24, GROUND, o.alpha } }
        ns.UI.Slab(out, 9, 0, 44, 10, GROUND)
        out[#out + 1] = { 9, 0, 10, 10, GROUND }
        out[#out + 1] = { 13, 3.6, 26, 3.6, WORD }
        out[#out + 1] = { 57, 1.6, 8, 7, C.gold }
        if o.bar == "track" then ns.UI.Slab(out, 9, 10, 44, 2.4, C.neg)
        elseif o.bar == "below" then out[#out + 1] = { 9, 34.8, 44, 2, C.neg } end
        for i, w in ipairs({ 40, 32, 46 }) do out[#out + 1] = { 13, 11 + i * 5.4, w, 2, i == 2 and C.neg or DIM } end
        return out
    end
    local out = { { 9, 0, 58, 33, C.catShield }, { 9.6, 0.6, 56.8, 31.8, C.comb } }
    if o.band then out[#out + 1] = { 9.6, 0.6, 56.8, 9, GROUND } end
    out[#out + 1] = { 13, 3.6, 24, 3, WORD }
    if o.bar == "track" then out[#out + 1] = { 9.6, 9.6, 40, 1.2, C.pos }
    elseif o.bar == "below" then out[#out + 1] = { 9, 34, 44, 2, C.pos } end
    for i, w in ipairs({ 40, 32, 46 }) do out[#out + 1] = { 13, 9 + i * 5, w, 2, i == 2 and C.info or DIM } end
    return out
end

-- As many tiles as fields, in a line or one under the other.
function DRAW.InfoBar()
    local o, n, out = get("infobar"), 0, {}
    for _, on in pairs(o.fields) do if on then n = n + 1 end end
    n = math.min(4, n)
    for i = 0, n - 1 do
        local x, y = 38 - n * 19.5 / 2 + i * 19.5, 13
        if o.vertical then x, y = 28.5, 18 - n * 9 / 2 + i * 9 end
        if o.plate then out[#out + 1] = { x, y, 18.5, 8, GROUND, o.alpha } end
        out[#out + 1] = { x + 2.5, y + 2.6, 6.5, 3, WORD }
        out[#out + 1] = { x + 10.5, y + 3, 5.5, 2, DIM }
    end
    return out
end

-- Loot: a small window with three finds.
function DRAW.LootFrame()
    local out = { { 18, 0, 40, 36, GROUND }, { 21, 2.2, 14, 2.4, WORD } }
    for i, ink in ipairs({ C.pos, C.info, C.catHeavy }) do
        out[#out + 1] = { 21, i * 9.4 - 2, 7, 7, ink }
        out[#out + 1] = { 31, i * 9.4 + 0.5, 22 - i * 3, 2.2, DIM }
    end
    return out
end

-- Parts without a picture show a large sign: their own here, else the one of their page (Signs.lua).
local SIGNS = { RaidControl = "tiles", RestMode = "clock", UIScale = "size", Holders = "strip", WindowMover = "window" }

-- The whole screen of the base profile "Plakat" (StartPoster.lua), for its tile on the profile page.
function DRAW.Poster()
    local slab, out = ns.UI.Slab, { { 0, 0, 76, 36, C.wellDeep } }
    local function box(x, y, w, h, ink) out[#out + 1] = { x, y, w, h, ink } end
    for i = 0, 3 do  -- the group: number and bar
        box(2, 7 + i * 3.6, 2, 2, WORD)
        slab(out, 5, 7 + i * 3.6, 8, 2, C.pos)
    end
    box(15, 21, 4.5, 5, WORD)
    slab(out, 20.5, 22, 12, 2.6, C.pos)
    slab(out, 20, 25, 12, 1, C.power)
    slab(out, 43.5, 22, 12, 2.6, C.neg)
    box(56.5, 21, 4.5, 5, WORD)
    slab(out, 32, 27.4, 12, 1.2, C.gold)
    for i = 0, 5 do slab(out, 29 + i * 3, 30, 2.6, 2.4, EDGE) end
    for i = 0, 2 do slab(out, 2, 24 + i * 2.6, 11 - i * 3, 1.8, i == 0 and C.gold or DIM) end
    for i = 0, 4 do slab(out, 61 + i * 2.8, 1.5, 2.2, 2, C.info) end
    slab(out, 66, 5, 8.5, 8, C.pos)
    for i = 0, 2 do box(68, 16.5 + i * 3, 6, 1, i == 0 and C.gold or DIM) end
    box(1, 34.6, 74, 0.6, GROUND)
    box(1, 34.6, 31, 0.6, C.info)
    return out
end

-- The template "Plakat 2": numbers on top of thin lines, two rows of large buttons, a golden own row.
function DRAW.Poster2()
    local slab, out = ns.UI.Slab, { { 0, 0, 76, 36, C.wellDeep } }
    local function box(x, y, w, h, ink) out[#out + 1] = { x, y, w, h, ink } end
    for i = 0, 3 do  -- the group: number, name, line
        box(2, 7 + i * 3.4, 2, 1.8, WORD)
        box(5.2, 7 + i * 3.4, 3, 0.8, WORD)
        slab(out, 2, 9.2 + i * 3.4, 9, 0.6, C.pos)
    end
    box(15.8, 18.5, 3.4, 3.6, WORD)
    box(15.8, 22.8, 4, 1, WORD)
    slab(out, 15.7, 24.8, 13.8, 1, C.pos)
    slab(out, 15.5, 26, 13.8, 0.5, C.power)
    box(56.8, 18.5, 3.4, 3.6, C.neg)
    box(55, 22.8, 5.2, 1, WORD)
    slab(out, 46.5, 24.8, 13.8, 1, C.neg)
    box(61.5, 21, 2, 1.6, WORD)
    slab(out, 61.5, 23.6, 5, 0.6, C.pos)
    box(36, 26.6, 4, 1.2, WORD)
    slab(out, 29, 28.2, 18, 1, C.gold)
    for r = 0, 1 do for i = 0, 7 do slab(out, 24.4 - r * 0.4 + i * 3.4, 30 + r * 2.4, 3, 2, EDGE) end end
    for i = 0, 2 do slab(out, 2, 26.6 + i * 2.2, 11 - i * 3, 1.6, i == 0 and C.gold or DIM) end
    for i = 0, 4 do slab(out, 56 + i * 2.8, 1.5, 2.2, 2, C.info) end
    slab(out, 65.5, 6, 9.5, 8, C.pos)
    box(69.5, 14.8, 4.5, 1.2, WORD)
    box(71, 16.6, 3, 1, C.gold)
    for i = 0, 2 do box(69, 19.4 + i * 2.6, 5.5, 1, i == 1 and C.gold or WORD) end
    box(0, 35.2, 76, 0.8, GROUND)
    box(0, 35.2, 32, 0.8, C.info)
    return out
end

-- key: the part, page: its page. Draw() paints it after the settings of now.
function P.New(parent, key, page)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(P.W, P.H)
    f.parts, f.boxes = {}, {}
    if not DRAW[key] then
        f.sign = ns.Signs.New(f, SIGNS[key] or ns.Signs.PAGES[page])
        f.sign:SetScale(3)
        f.sign:SetPoint("CENTER")
        f.sign:SetInk(C.dimmer)
        f.sign:SetAlpha(0.45)
    end
    function f:Draw()
        if not DRAW[key] then return end
        f.boxes = DRAW[key]()
        ns.UI.DrawPlan(f, f.parts, f.boxes, 0, 0, SCALE)
    end
    return f
end
