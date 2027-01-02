local _, ns = ...

-- What BoroUI adds to tooltips. Only GameTooltip (and ItemRefTooltip for items), never a
-- forbidden one. Anything that describes another unit can be secret.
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
    kindLine = true,        -- "Level 51" and "Humanoid" as one line
    itemCount = true,       -- "Im Besitz: 12 (Bank 30)"
    questItem = true,       -- "Benötigt für: <Quest> (3/8)"
    auraSource = true,      -- "Von: <Name>"
    mount = true,           -- "Reittier: <Name>"
    targetedBy = false,     -- "Im Ziel von: <Namen>"
    healthText = false,     -- per cent instead of the level in the head line
    playerLine = true,      -- "Undead Priest · Horde" as one line, the level as the head's number
    quietLines = true,      -- an item's kind and binding in the quiet colour
    foot = true,            -- a hairline above the lines that addons add
    cannotUse = true,       -- a red line "Nicht anlegbar" under an item's kind
    dpsLine = true,         -- a weapon's damage per second as a large gold number
    quietOthers = true,     -- other addons' lines in one quiet colour under "Andere Addons"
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

-- Every entry runs guarded and silent; the last failure is kept for diagnosis.
function Tips.Safe(fn, ...)
    local ok, a, b, c, d = pcall(fn, ...)
    if not ok then
        Tips.lastError = tostring(a)
        return nil
    end
    return a, b, c, d
end

-- C_Secrets answers before a value is fetched; without it the single values decide.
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

-- The first line of a type in Blizzard's data and the index Blizzard gave it in the tooltip.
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

-- What BoroUI knows about the tooltip's current build: its own lines and marks. A new table once the
-- tooltip shows other data or its lines were cleared.
local builds = setmetatable({}, { __mode = "k" })
-- The state of the data the tooltip is processing now, or nil; reads no line.
function Tips.Built(tooltip)
    local info = type(tooltip.GetProcessingTooltipInfo) == "function" and tooltip:GetProcessingTooltipInfo()
    local data = type(info) == "table" and info.tooltipData or nil
    local b = builds[tooltip]
    return b and b.data == data and b or nil, data
end
function Tips.Build(tooltip)
    local b, data = Tips.Built(tooltip)
    if not b or (b.top > 0 and (Tips.NumLines(tooltip) or 0) < b.top) then
        b = { data = data, top = 0, own = {} }
        builds[tooltip] = b
    end
    return b
end
function Tips.Forget(tooltip) builds[tooltip] = nil end
-- The line just added is BoroUI's own. Returns its index; lines are counted on styled tooltips only.
function Tips.Mark(tooltip)
    local skin = ns.TooltipSkin
    if not (skin and skin.Styled and skin.Styled(tooltip)) then return nil end
    local b, n = Tips.Build(tooltip), Tips.NumLines(tooltip)
    if n then b.own[n], b.top = true, n end
    return n
end

-- "Label   value" as a quiet foot line: both in smoke, the value in the colour given.
function Tips.Pair(tooltip, label, value, r, g, b)
    local d, v = C.dimmer, C.dim
    tooltip:AddDoubleLine(ns.L(label), value, d[1], d[2], d[3], r or v[1], g or v[2], b or v[3])
    Tips.Mark(tooltip)
    Tips.Value(tooltip)
end
-- A line BoroUI added, `more` points larger or smaller than the text (number: in the number font).
function Tips.Size(tooltip, index, right, more, number)
    local skin = ns.TooltipSkin
    if skin and skin.LineFont and index then skin.LineFont(tooltip, Tips.Font(tooltip, index, right), more, number) end
end
-- The value of the line BoroUI just added, in the number font of the design "Plakat".
function Tips.Value(tooltip)
    local skin = ns.TooltipSkin
    local index = skin and skin.Poster and skin.Poster() and Tips.NumLines(tooltip)
    if index then Tips.Caps(tooltip, Tips.Font(tooltip, index, true), 1) end
end
-- A line's text as small capitals in the design "Plakat" (TooltipPoster.lua), else as it is.
function Tips.Caps(tooltip, fs, less)
    local skin = ns.TooltipSkin
    if skin and skin.PosterLine then skin.PosterLine(tooltip, fs, less) end
end

-- Handlers per data type ("ALL": every type; Blizzard calls those first), in the order of the TOC.
-- Two kinds are BoroUI's own: "ItemBody" (an item's lines that belong under Blizzard's, Foot.lua calls
-- them) and "ItemLast" (after the other addons, see Tips.InstallLast).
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
    local list = handlers[kind] or {}
    for i = 1, #list do Tips.Safe(list[i], tooltip, data) end
end
Tips._dispatch = dispatch  -- Foot.lua ("ItemBody") and tests

-- Pre calls are registered the first time their option is on.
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

-- The live part: while the unit tooltip shows, the listeners are called every 0.25 s.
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
        local key = T[kind]
        if kind == "ALL" then key = P.AllTypes end
        if key ~= nil then
            P.AddTooltipPostCall(key, function(tooltip, data) dispatch(kind, tooltip, data) end)
        end
    end
    Tips.Apply()
end
-- Handlers that should run after those of other addons: registered a moment after the login, when
-- most addons have registered theirs (Blizzard calls them in the order they were registered).
function Tips.InstallLast()
    local P, T = rawget(_G, "TooltipDataProcessor"), Enum and Enum.TooltipDataType
    if Tips.installedLast or not (Tips.installed and handlers.ItemLast and T.Item ~= nil) then return end
    Tips.installedLast = true
    Tips._last = function(tooltip, data) dispatch("ItemLast", tooltip, data) end  -- kept for the tests
    P.AddTooltipPostCall(T.Item, Tips._last)
end
ns.Events:Register("PLAYER_LOGIN", Tips, function()
    Tips.Install()
    ns.Scheduler:After(1, Tips.InstallLast)
end)
