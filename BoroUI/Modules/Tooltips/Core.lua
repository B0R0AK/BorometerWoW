local _, ns = ...

-- What BoroUI adds to tooltips (wish 02.12.2026, packages 1-3): class colour and target of a unit,
-- guild, realm, title, the count of an item, the caster of an aura, the mount, who targets the
-- unit, health as text. This file is the shared ground; Unit*.lua, Health.lua, Item.lua and
-- Aura.lua hold the parts. It works with the skin "Tooltips" on or off.
--
-- Limits, the same as in Skins/Tooltips.lua, plus the ones of content:
--   * everything comes in through Blizzard's TooltipDataProcessor (post calls; pre calls only where
--     a line is to be left out, which is what Blizzard built them for). No method of a tooltip is
--     hooked, no script set, no field written into a tooltip, its data or its lines. State lives in
--     tables of these files.
--   * only GameTooltip (and ItemRefTooltip for items) gets lines, and only if it is not forbidden.
--   * anything that describes another unit can be secret. C_Secrets is asked first where it has
--     an answer, and every single return value is checked with ns.IsPlain before it is compared,
--     concatenated, used as a key or handed on as an argument. A secret means: the addition is
--     left out and Blizzard's line stays as it is. Never an error.
--   * a line's text is read from Blizzard's data (never from the font string) and only compared
--     once it is known to be plain.
--   * no work per frame. One 0.25 s scheduler tick runs while a unit tooltip with a live part
--     (target line, health text) is on screen, and stops with it.
local plain = ns.IsPlain
local C = ns.Theme.color

local Tips = {}
ns.Tips = Tips

ns.Config:Register("tipinfo", {
    classColor = true,      -- player names in class colour
    target = true,          -- "Ziel: <Name>"
    title = true,           -- false: the name line without the title
    realm = "show",         -- show | short ("(*)") | hide
    guildOwn = true,        -- the own guild stands out
    guildRank = false,      -- rank behind the guild
    faction = "show",       -- faction and PvP line: show | dim | hide
    itemCount = true,       -- "Im Besitz: 12 (Bank 30)"
    auraSource = true,      -- "Von: <Name>"
    mount = true,           -- "Reittier: <Name>"
    targetedBy = false,     -- "Im Ziel von: <Namen>"
    healthText = false,     -- per cent at the health bar
})
local function cfg() return ns.Config:Get("tipinfo") end
Tips.Config = cfg
function Tips.On(key) return ns.Config.ready and cfg()[key] end

local function usable(obj)
    local ask = ns.TooltipSkin and ns.TooltipSkin.Usable
    if ask then return ask(obj) end
    return false
end
Tips.Usable = usable
function Tips.Game(tooltip) return tooltip ~= nil and tooltip == rawget(_G, "GameTooltip") and usable(tooltip) end

-- Every entry runs guarded and silent (a locked data table, a client without an API); the last
-- failure is kept for diagnosis.
function Tips.Safe(fn, ...)
    local ok, a, b, c, d = pcall(fn, ...)
    if not ok then
        Tips.lastError = tostring(a)
        return nil
    end
    return a, b, c, d
end

-- C_Secrets answers before a value is fetched; without it (or with a secret answer) the single
-- values decide.
local function open(name, ...)
    local api = rawget(_G, "C_Secrets")
    local fn = api and api[name]
    if type(fn) ~= "function" then return true end
    local secret = fn(...)
    return plain(secret) and secret == false
end
function Tips.IdentityOpen(unit) return open("ShouldUnitIdentityBeSecret", unit) end
function Tips.CompareOpen(a, b) return open("ShouldUnitComparisonBeSecret", a, b) end
function Tips.AurasOpen() return open("ShouldAurasBeSecret") end

-- The unit token of a unit tooltip, from the GUID in its data. nil when the GUID is secret.
function Tips.Unit(data)
    local guid = data.guid
    if not plain(guid) or type(UnitTokenFromGUID) ~= "function" then return nil end
    local unit = UnitTokenFromGUID(guid)
    if not plain(unit) or type(unit) ~= "string" then return nil end
    return unit, guid
end

-- true only when the game says so in plain: a secret answer counts as "unknown".
function Tips.IsPlayer(unit)
    local is = UnitIsPlayer(unit)
    return plain(is) and is == true
end

function Tips.ClassColor(unit)
    if not Tips.IsPlayer(unit) or type(UnitClassBase) ~= "function" then return nil end
    local class = UnitClassBase(unit)
    local c = plain(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
end

-- Class colour of a player, selection colour of everything else; nil when it is not plain.
function Tips.UnitColor(unit)
    local is = UnitIsPlayer(unit)
    if not plain(is) then return nil end
    if is then return Tips.ClassColor(unit) end
    if type(UnitSelectionColor) ~= "function" then return nil end
    local r, g, b = UnitSelectionColor(unit)
    if plain(r) and plain(g) and plain(b) then return r, g, b end
end

function Tips.Hex(c) return ("|cff%02x%02x%02x"):format(c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5) end

-- The first line of a type in Blizzard's data and the index Blizzard gave it in the tooltip
-- (lineData.lineIndex, set in ProcessLineData once the line is added).
function Tips.FindLine(data, lineType)
    if lineType == nil or type(data.lines) ~= "table" then return nil end
    for _, line in ipairs(data.lines) do
        local kind = line.type
        if plain(kind) and kind == lineType then
            local index = line.lineIndex
            return line, (plain(index) and type(index) == "number") and index or nil
        end
    end
end

-- The font string of a line (GameTooltipTextLeft3): only to set its colour or a plain text.
function Tips.Font(tooltip, index, right)
    local name = tooltip:GetName()
    if not plain(name) or type(name) ~= "string" then return nil end
    local fs = rawget(_G, name .. (right and "TextRight" or "TextLeft") .. index)
    return usable(fs) and fs or nil
end

function Tips.NumLines(tooltip)
    local n = tooltip:NumLines()
    return (plain(n) and type(n) == "number") and n or nil
end

-- "Label   value": the label in smoke, the value in ink (or the colour given).
function Tips.Pair(tooltip, label, value, r, g, b)
    local d, t = C.dim, C.text
    tooltip:AddDoubleLine(ns.L(label), value, d[1], d[2], d[3], r or t[1], g or t[2], b or t[3])
end

-- Handlers per data type, in the order of the TOC. One post call per type is registered at
-- login; a handler asks its own switch first.
local handlers, order = {}, {}
function Tips.Handle(kind, fn)
    if not handlers[kind] then
        handlers[kind] = {}
        order[#order + 1] = kind
    end
    table.insert(handlers[kind], fn)
end
local function dispatch(kind, tooltip, data)
    if not ns.Config.ready or type(data) ~= "table" then return end
    local list = handlers[kind]
    for i = 1, #list do Tips.Safe(list[i], tooltip, data) end
end
Tips._dispatch = dispatch  -- tests

-- Pre calls are registered the first time their option is on (they cannot be taken back, and
-- with the first one Blizzard routes every tooltip or line through its delegate once more).
local lazy = {}
function Tips.Lazy(key, wanted, register)
    lazy[#lazy + 1] = { key = key, wanted = wanted, register = register }
end
function Tips.Apply()
    if not Tips.installed then return end
    for _, e in ipairs(lazy) do
        if not e.done and e.wanted() then
            e.done = true
            Tips.Safe(e.register)
        end
    end
end

-- The live part: while GameTooltip shows the unit tooltip that was built last, the listeners are
-- called every 0.25 s; they are told when it ends.
local live = { listeners = {} }
function Tips.OnLive(tick, stop) live.listeners[#live.listeners + 1] = { tick = tick, stop = stop } end
local function stop()
    if live.handle then ns.Scheduler:Cancel(live.handle) end
    live.handle, live.data, live.unit = nil, nil, nil
    for _, l in ipairs(live.listeners) do if l.stop then Tips.Safe(l.stop) end end
end
Tips.StopLive = stop
local function current(tooltip)
    if not Tips.Game(tooltip) or not tooltip:IsShown() then return false end
    if type(tooltip.GetPrimaryTooltipData) ~= "function" then return false end
    if tooltip:GetPrimaryTooltipData() ~= live.data then return false end
    -- The unit is gone (mouse left, the tooltip fades): leave the lines as they are.
    local exists = UnitExists(live.unit)
    return plain(exists) and exists == true
end
local function tick()
    local tooltip = rawget(_G, "GameTooltip")
    if not Tips.Safe(current, tooltip) then stop() return end
    for _, l in ipairs(live.listeners) do Tips.Safe(l.tick, tooltip, live.unit) end
end
Tips._tick = tick  -- tests
function Tips.Watch(data, unit)
    live.data, live.unit = data, unit
    if not live.handle then live.handle = ns.Scheduler:Every(0.25, tick, Tips) end
end
function Tips.Watching() return live.handle ~= nil, live.unit end
-- A new unit tooltip ends the live part of the one before; its handlers start their own.
Tips.Handle("Unit", function(_, data)
    if live.handle and live.data ~= data then stop() end
end)

function Tips.Install()
    local P, T = rawget(_G, "TooltipDataProcessor"), Enum and Enum.TooltipDataType
    if Tips.installed or not (P and P.AddTooltipPostCall and T) then return end
    Tips.installed = true
    for _, kind in ipairs(order) do
        if T[kind] ~= nil then
            P.AddTooltipPostCall(T[kind], function(tooltip, data) dispatch(kind, tooltip, data) end)
        end
    end
    Tips.Apply()
end
ns.Events:Register("PLAYER_LOGIN", Tips, function() Tips.Install() end)
