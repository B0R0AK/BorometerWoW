local _, ns = ...

-- Details of a player's tooltip (package 2): title and realm in the name line, the guild line
-- (the own guild stands out, rank on request), faction and PvP line quiet or gone.
--
-- Blizzard's data has line types for name, level and creature type only
-- (Enum.TooltipDataLineType: UnitName, UnitLevel, UnitType, UnitOwner, UnitThreat, UnitDead); the
-- guild, faction and PvP lines are plain "None" lines. They are found without searching texts:
-- the line's text in Blizzard's data must be plain and equal the value an API returns
-- (GetGuildInfo, UnitFactionGroup, the global PVP), compared as a whole. A secret text or a
-- secret API value means the line is not found and stays Blizzard's.
--   name line    rebuilt from UnitName / UnitPVPName (never from the line's text) and set on the
--                line's font string; only when title or realm are not wanted as Blizzard has them.
--   guild        colour of the finished line; with the rank, the plain text plus the rank.
--   faction/PvP  "dim": colour of the finished line. "hide": a tooltip pre call marks the lines
--                (a set with weak keys, nothing is written into the line tables) and a line pre
--                call leaves them out, which is what Blizzard's pre calls are for
--                (TooltipDataHandler.lua, CAN_TERMINATE). Both pre calls are registered the first
--                time "hide" is chosen. A line that still got in (another type) is dimmed.
local Tips = ns.Tips
local UL = ns.TipsUnitLines
local plain = ns.IsPlain
local C = ns.Theme.color
local cfg = Tips.Config

local function lineTypes() return Enum and Enum.TooltipDataLineType or {} end
local function text(v) return plain(v) and type(v) == "string" and v ~= "" end

-- The name line as wanted, or nil to keep Blizzard's.
function UL.NameText(unit, o)
    if o.title and o.realm == "show" then return nil end
    local name, realm = UnitName(unit)
    if not text(name) or ns.IsSecret(realm) then return nil end
    local base = name
    if o.title then
        local full = type(UnitPVPName) == "function" and UnitPVPName(unit)
        if not text(full) then return nil end
        base = full
    end
    if type(realm) == "string" and realm ~= "" then
        if o.realm == "show" then return base .. "-" .. realm end
        if o.realm == "short" then return base .. " (*)" end
    end
    return base
end

-- A "None" line whose plain text is `wanted`, optionally in pointed brackets or followed by
-- "-Realm": returns the line and its index.
local function lineWith(data, from, wanted, loose)
    local lines, none = data.lines, lineTypes().None
    for i = from, #lines do
        local line = lines[i]
        local kind, left, index = line.type, line.leftText, line.lineIndex
        if plain(kind) and kind == none and text(left) then
            local hit = left == wanted
            if not hit and loose then
                hit = left:sub(1, #wanted + 1) == wanted .. "-" or left == "<" .. wanted .. ">"
            end
            if hit then return line, (plain(index) and type(index) == "number") and index or nil, left end
        end
    end
end

function UL.Guild(tooltip, data, unit)
    local o = cfg()
    if not (o.guildOwn or o.guildRank) or type(GetGuildInfo) ~= "function" or type(data.lines) ~= "table" then return end
    local guild, rank = GetGuildInfo(unit)
    if not text(guild) then return end
    local _, index, left = lineWith(data, 2, guild, true)
    local fs = index and Tips.Font(tooltip, index)
    if not fs then return end
    if o.guildRank and text(rank) then
        fs:SetText(left .. " " .. Tips.Hex(C.dim) .. rank .. "|r")
    end
    if o.guildOwn then
        local mine = GetGuildInfo("player")
        if text(mine) and mine == guild then
            local c = C.info
            fs:SetTextColor(c[1], c[2], c[3])
        end
    end
end

-- The faction and the PvP line: after the level line, the whole text equal to the API's value.
local found = {}
local function quietLines(data, unit)
    wipe(found)
    if type(data.lines) ~= "table" then return found end
    local types = lineTypes()
    local from = 2
    for i, line in ipairs(data.lines) do
        local kind = line.type
        if plain(kind) and (kind == types.UnitLevel or kind == types.UnitType) then from = i + 1 break end
    end
    if type(UnitFactionGroup) == "function" then
        local _, faction = UnitFactionGroup(unit)
        if text(faction) then found[#found + 1] = lineWith(data, from, faction) end
    end
    local pvp = rawget(_G, "PVP")
    if text(pvp) then found[#found + 1] = lineWith(data, from, pvp) end
    return found
end

local hidden = setmetatable({}, { __mode = "k" })  -- line tables to leave out
UL._hidden = hidden  -- tests

function UL.Quiet(tooltip, data, unit)
    local mode = cfg().faction
    if mode ~= "dim" and mode ~= "hide" then return end
    local c = C.dimmer
    for _, line in ipairs(quietLines(data, unit)) do
        local index = line.lineIndex
        local fs = not hidden[line] and plain(index) and type(index) == "number" and Tips.Font(tooltip, index)
        if fs then fs:SetTextColor(c[1], c[2], c[3]) end
    end
end

-- Before Blizzard adds the lines: mark the ones to leave out.
local function mark(tooltip, data)
    if cfg().faction ~= "hide" or not Tips.Game(tooltip) or type(data) ~= "table" then return end
    local unit = Tips.Unit(data)
    if not unit or not Tips.IsPlayer(unit) or not Tips.IdentityOpen(unit) then return end
    for _, line in ipairs(quietLines(data, unit)) do hidden[line] = true end
end
local function onUnit(tooltip, data)
    if not ns.Config.ready then return end
    Tips.Safe(mark, tooltip, data)
    -- Never ends the tooltip.
end
-- true leaves the line out. One table lookup per "None" line of any tooltip.
local function onLine(_, lineData)
    if hidden[lineData] and ns.Config.ready and cfg().faction == "hide" then return true end
end
UL._onLine = onLine  -- tests

Tips.Lazy("faction", function() return cfg().faction == "hide" end, function()
    local P, T, LT = rawget(_G, "TooltipDataProcessor"), Enum and Enum.TooltipDataType, lineTypes()
    if not (P and P.AddTooltipPreCall and P.AddLinePreCall and T and T.Unit ~= nil and LT.None ~= nil) then return end
    P.AddTooltipPreCall(T.Unit, onUnit)
    P.AddLinePreCall(LT.None, onLine)
end)
