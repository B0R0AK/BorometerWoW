local ns = BoroUI_NS
local L = ns.L

-- The nine base profiles as tiles, three designs by three roles, on the page "Profile" and in the welcome
-- window. The picture on a tile is drawn from the places and sizes the profile gets on this very screen.
local T = {}
ns.ProfileTiles = T
local Theme = ns.Theme
local C = Theme.color
local GROUND, EDGE, WORD, DIM = C.ridge, C.thumb, C.inkHi, C.dim

-- Where the parts stand ----------------------------------------------------------------------------
local WIDTHS = { player = 230, target = 230, tot = 170, focus = 230, pet = 170, party = 180, boss = 180 }

-- About as large as BoroUI draws a unit frame; the exact sums stand in the module OwnFrames.
local function frameSize(own, key)
    local o = own.frames[key]
    local w, health, power = o.width or WIDTHS[key], o.health or 18, key ~= "tot" and o.power or 0
    if own.style ~= "poster" then return w, health + power + 5 end
    if own.posterForm == "number" then
        if key == "pet" then return w, 30 end  -- only its name and line
        local full = setmetatable({ width = w, health = health, power = power }, { __index = o })
        return w, ns.OwnFramesModule.Slant.StackGeometry(key, full).h
    end
    if key == "party" then return w, health + power + 5 end
    local high = health + power + (o.showLevel ~= false and 19 or 3)
    return w + (o.numberSize or math.min(high / 0.86, w * 0.2)) * 1.27 + 6, high
end
-- The boss frames' cast bars with their texts, per frame.
local function bossCast(own)
    if own.style ~= "poster" then return 18 end
    return own.posterForm == "number" and 27 or 43
end

-- The parts of a base profile on a screen of w x h units: id -> { left, top, width, height } from the top
-- left corner; `count` for a column.
function T.Plan(id, w, h)
    local d = ns.Welcome.Settings(id, w, h)
    local own, out = d.ownframes, {}
    local function put(name, wide, high, scale, count)
        local p = d.movers[name]
        if not p then return end
        scale = scale or 1
        local px, py = ns.Mover.Fractions(p[1])
        local rx, ry = ns.Mover.Fractions(p[2])
        out[name] = { rx * w + p[3] * scale - px * wide, ry * h - p[4] * scale - py * high, wide, high, count = count }
    end
    for _, key in ipairs({ "player", "target", "tot", "focus", "pet" }) do
        local wide, high = frameSize(own, key)
        local scale = own.allScale or 0.85
        if own.frames[key].scale then scale = scale * own.frames[key].scale end
        put("Unit_" .. key, wide * scale, high * scale, scale)
    end
    for key, gap in pairs({ party = own.partyGap or 4, boss = (own.groupGap or 8) + 2 + bossCast(own) }) do
        local wide, high = frameSize(own, key)
        local scale = (own.allScale or 0.85) * (own.frames[key].scale or 1)
        put("Unit_" .. key, wide * scale, 20, 1, 5)
        out["Unit_" .. key][4] = 5 * (high + gap) * scale  -- the place is that of the first row
    end
    local raid = own.frames.raid20
    if raid.orient == "columns" then  -- the healer's grid: 4 groups of 5; the place is that of all 8 groups
        local scale, gap = raid.scale or 1, raid.gap or 2
        local wide, high = (4 * (raid.width + gap) - gap) * scale, (5 * (raid.health + 4 + gap) - gap) * scale
        put("Unit_raid20", wide, 2 * high + gap * scale, scale)
        out.Unit_raid20[4] = high
    end
    for i, bar in pairs(d.actionbars.bars) do
        if bar.size then put("ActionBar" .. i, (i == 9 and 10 or 12) * (bar.size + bar.spacing) - bar.spacing, bar.size) end
    end
    local cast = own.cast
    if cast.place.player.mode == "free" then put("CastBar_player", cast.place.player.width, cast.layouts.player.height) end
    for _, kind in ipairs({ "buffs", "debuffs" }) do
        local o = d.playerauras[kind]
        put("PlayerAuras_" .. kind, o.perRow * (o.size + o.spacing), 2 * (o.size + o.rowSpacing))
    end
    local map = d.minimap
    put("Minimap", (map.mapSize + 6) * (map.mapScale or 1), (map.mapSize + 30) * (map.mapScale or 1), map.mapScale)
    local tracker, default = d.questtracker, ns.Config:Defaults("questtracker")
    put("QuestTracker", tracker.width or default.width, tracker.maxHeight or default.maxHeight)
    put("XPBar", d.xpbar.width, d.xpbar.design == "line" and (d.xpbar.lineHeight or 4) or d.xpbar.height)
    put("Holder_chat", 430, 150)
    local micro = d.holders.micromenu.scale or 1
    put("Holder_micromenu", 300 * micro, 40 * micro, micro)
    return out, d
end

-- The picture ----------------------------------------------------------------------------------------
-- The boxes (UI.DrawPlan) of a base profile's screen in a field of fw x fh pixels.
function T.Boxes(id, fw, fh, w, h)
    local plan, d = T.Plan(id, w, h)
    local own = d.ownframes
    local k = math.min(fw / w, fh / h)
    local ox, oy = (fw - w * k) / 2, (fh - h * k) / 2
    local out = { { ox, oy, w * k, h * k, C.wellDeep } }
    local slanted, stack = own.style == "poster", own.style == "poster" and own.posterForm == "number"
    -- Everything stays on the screen of the picture and is at least one pixel thick.
    local function box(x, y, bw, bh, ink, alpha, file)
        bw, bh = math.min(math.max(1, bw), w * k), math.max(1, bh)
        x = math.max(ox, math.min(ox + w * k - bw, x))
        y = math.max(oy, math.min(oy + h * k - bh, y))
        out[#out + 1] = { x, y, bw, bh, ink, alpha, nil, file }
    end
    local function bar(x, y, bw, bh, ink)
        if not slanted or bh < 2 then return box(x, y, bw, bh, ink) end
        ns.UI.Slab(out, x, y, bw, bh, ink)
    end
    local function at(name)
        local p = plan[name]
        if p then return ox + p[1] * k, oy + p[2] * k, p[3] * k, p[4] * k end
    end
    -- A unit frame: the bar, in "BoroLite" the number beside it, in "BoroStyle" above it.
    local function unit(x, y, bw, bh, ink, right)
        if stack then
            local number = bh * 0.5
            box(right and x + bw - number * 1.3 or x, y, number * 1.3, number, WORD)
            return bar(x, y + bh - math.max(1, bh * 0.2), bw, math.max(1, bh * 0.2), ink)
        end
        local number = slanted and bw * 0.18 or 0
        if number > 0 then box(right and x + bw - number or x, y, number, bh, WORD) end
        bar(right and x or x + number + (number > 0 and 1 or 0), y, bw - number - (number > 0 and 1 or 0), bh, ink)
    end
    -- The tank's threat: a red line at the frame's outer end.
    local function threat(x, y, bh) if own.threatEnemy then box(x, y, 1, bh, C.danger) end end

    local x, y, bw, bh = at("Minimap")
    box(x, y, bw, bh, GROUND)
    box(x + 1, y + 1, bw - 2, bh - 2, C.pos, 0.35)
    x, y, bw, bh = at("QuestTracker")
    for i = 0, 3 do
        local line = bw * (0.9 - i % 2 * 0.25)
        box(slanted and x + bw - line or x, y + 2 + i * 4, line, 1, i % 2 == 0 and WORD or DIM, 0.8)
    end
    x, y, bw, bh = at("Holder_chat")
    for i = 0, 2 do box(x, y + 1 + i * bh / 3, bw * (0.95 - i * 0.2), 1, DIM) end
    x, y, bw, bh = at("Holder_micromenu")
    for i = 0, 5 do box(x + i * bw / 6, y + bh / 2 - 1, 1.6, 1.6, DIM) end
    for kind, ink in pairs({ buffs = C.info, debuffs = C.neg }) do
        x, y, bw, bh = at("PlayerAuras_" .. kind)
        local size, n = bh * 0.38, kind == "buffs" and 6 or 3
        for i = 0, n - 1 do
            local off = i * (size + 1)
            box(d.playerauras[kind].growX == "right" and x + off or x + bw - size - off,
                d.playerauras[kind].growY == "up" and y + bh - size - 1 or y, size, size, ink)
        end
    end
    for i in pairs(d.actionbars.bars) do
        x, y, bw, bh = at("ActionBar" .. i)
        if x and i ~= 9 and i ~= 6 then
            for n = 0, 5 do box(x + n * bw / 6, y, bw / 6 - 0.7, bh - 0.4, EDGE) end
        end
    end
    x, y, bw, bh = at("XPBar")
    box(x, y, bw * 0.4, bh, C.info)
    box(x + bw * 0.4, y, bw * 0.6, bh, GROUND)
    x, y, bw, bh = at("CastBar_player")
    if x then bar(x, y, bw, bh, C.amber) end

    for key, ink in pairs({ player = C.pos, target = C.neg, tot = C.pos, focus = C.neg }) do
        x, y, bw, bh = at("Unit_" .. key)
        unit(x, y, bw, bh, ink, key == "target" or key == "focus")
        if key == "player" then threat(x - 2, y, bh) end
    end
    x, y, bw, bh = at("Unit_boss")
    for i = 0, 2 do bar(x, y + i * bh / 5, bw, bh / 5 * 0.45, C.neg) end
    x, y, bw, bh = at("Unit_raid20")
    if x then
        for i = 0, 19 do
            box(x + i % 4 * bw / 4, y + math.floor(i / 4) * bh / 5, bw / 4 - 0.7, bh / 5 - 0.7, C.pos, 1 - i % 3 * 0.2)
        end
    else
        x, y, bw, bh = at("Unit_party")
        for i = 0, 4 do
            unit(x, y + i * bh / 5, bw, bh / 5 * 0.7, C.pos)
            threat(x - 2, y + i * bh / 5, bh / 5 * 0.7)
        end
    end
    return out
end

-- The tiles --------------------------------------------------------------------------------------------
local GAP, HEAD, PAD = 10, 22, 8
local KINDS = { "tank", "dps", "healer" }

local function tip(tile)
    local p = ns.Welcome.PRESETS[tile.role]
    GameTooltip:SetOwner(tile, "ANCHOR_TOP")
    GameTooltip:SetText(ns.Welcome.ProfileName(tile.role))
    for _, point in ipairs(p.points) do Theme:TipLine(GameTooltip, L(point), true) end
    GameTooltip:Show()
end

-- Three rows with a head line, three tiles in each. click(id, tile). The frame's `tiles` go by id.
function T.New(parent, width, click)
    local W, grid = ns.Welcome, CreateFrame("Frame", nil, parent)
    local tw = math.floor((width - 2 * GAP) / 3)
    local pw = tw - 2 * PAD
    local ph = math.floor(pw * 9 / 16)
    local th = ph + 2 * PAD + 20
    grid.tiles, grid.heads = {}, {}
    grid:SetSize(width, 3 * (HEAD + th) + 2 * GAP)
    for r, line in ipairs(W.LINES) do
        local top = (r - 1) * (HEAD + th + GAP)
        local head = Theme:Text(grid, nil, C.text, "labelBold")
        head:SetPoint("TOPLEFT", 0, -top)
        head:SetText(line.title)
        local hint = Theme:Text(grid, nil, C.dim, "hint")
        hint:SetPoint("LEFT", head, "RIGHT", 10, 0)
        hint:SetText(L(line.text))
        grid.heads[r] = head
        for n, id in ipairs(line) do
            local tile
            tile = ns.UI.ActionTile(grid, tw, th, W.PRESETS[id].title, "", function() click(id, tile) end)
            tile:SetPoint("TOPLEFT", (n - 1) * (tw + GAP), -top - HEAD)
            tile.title:ClearAllPoints()
            tile.title:SetPoint("BOTTOMLEFT", PAD + 2, 9)
            tile.state:ClearAllPoints()
            tile.state:SetPoint("BOTTOMRIGHT", -PAD - 2, 9)
            tile.label, tile.role, tile.kind = tile.title, id, KINDS[n]
            local pic = CreateFrame("Frame", nil, tile)
            pic:SetSize(pw, ph)
            pic:SetPoint("TOPLEFT", PAD, -PAD)
            pic.parts = {}
            tile.picture = pic
            tile:HookScript("OnEnter", tip)
            tile:HookScript("OnLeave", function() GameTooltip:Hide() end)
            grid.tiles[id] = tile
        end
    end
    -- Drawn again only when the screen has another size.
    local drawnW, drawnH
    function grid:Draw()
        local w, h = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
        if w == drawnW and h == drawnH then return end
        drawnW, drawnH = w, h
        for id, tile in pairs(self.tiles) do
            tile.picture.boxes = T.Boxes(id, pw, ph, w, h)
            ns.UI.DrawPlan(tile.picture, tile.picture.parts, tile.picture.boxes, 0, 0, 1)
        end
    end
    -- What stands on each tile beside its name; chosen: the picked one, nil: the profile in use.
    function grid:Mark(chosen)
        local current, suggested = ns.Config:ProfileName(), W.SuggestedRole()
        for id, tile in pairs(self.tiles) do
            local on = chosen == id or chosen == nil and W.IsProfile(id, current)
            tile:SetOn(on, W.IsProfile(id, current) and "In Gebrauch" or tile.kind == suggested and "Deine Rolle" or "")
        end
    end
    return grid
end
