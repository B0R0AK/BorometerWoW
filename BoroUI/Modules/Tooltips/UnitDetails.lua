local _, ns = ...

-- Details of a player's tooltip (name line, guild, faction, PvP), found without searching texts.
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

-- A "None" line whose plain text is `wanted` (also in pointed brackets or with "-Realm").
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

-- The faction's line: the whole text equal to what the game reports. Returns line, index, text.
function UL.FactionLine(data, unit, from)
    if type(UnitFactionGroup) ~= "function" then return nil end
    local _, faction = UnitFactionGroup(unit)
    if text(faction) then return lineWith(data, from, faction) end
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
    found[#found + 1] = UL.FactionLine(data, unit, from)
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

-- A player's "Level 60 Undead (Player)", "Priest" and "Horde" as one quiet line. The class's line
-- is the one whose whole text is the class; the level's line stands right above it and names the
-- race. Returns the class's line, the level's line, its text, "Undead Priest" and the class's place.
local DOT = " \194\183 "
local function levelShown(tooltip)
    local skin = ns.TooltipSkin
    return skin and skin.LevelShown and skin.LevelShown(tooltip)
end
local function playerLines(data, unit)
    local lines, none = data.lines, lineTypes().None
    if type(lines) ~= "table" or type(UnitClass) ~= "function" or type(UnitRace) ~= "function" then return end
    local class, race = UnitClass(unit), UnitRace(unit)
    if not (text(class) and text(race)) then return end
    for i = 3, #lines do
        local line, above = lines[i], lines[i - 1]
        local kind, left, level = line.type, line.leftText, above.leftText
        if plain(kind) and kind == none and text(left) and left == class and text(level) and level:find(race, 1, true) then
            return line, above, level .. DOT .. class, race .. " " .. class, i
        end
    end
end
-- With the level as the head's number the line is "Undead Priest · Horde"; else the level stays in it.
function UL.Player(tooltip, data, unit)
    local line, above, long, short, at = playerLines(data, unit)
    if not line or not hidden[line] then return end
    local label = levelShown(tooltip) and short or long
    local faction, _, name = UL.FactionLine(data, unit, at + 1)
    if faction and hidden[faction] and cfg().faction ~= "hide" then label = label .. DOT .. name end
    local index = above.lineIndex
    local fs = plain(index) and type(index) == "number" and Tips.Font(tooltip, index)
    if not fs then return end
    fs:SetText(label)
    Tips.Caps(tooltip, fs, 2)
    local c = C.dim
    fs:SetTextColor(c[1], c[2], c[3])
end

-- "Level 51" and "Humanoid" as one quiet line. The kind's line is the one whose whole text is what
-- the game reports as the creature's kind; the level's line stands right above it. Secret texts
-- (hidden from addons in combat) are never compared: Blizzard's two lines stay then.
local function kindLines(data, unit)
    local lines = data.lines
    if type(lines) ~= "table" or type(UnitCreatureType) ~= "function" then return end
    local kind = UnitCreatureType(unit)
    if not text(kind) then return end
    for i = 3, #lines do
        local line, above = lines[i], lines[i - 1]
        local left, level = line.leftText, above.leftText
        if text(left) and left == kind and text(level) then
            return line, above, level, kind
        end
    end
end
-- A line of the tooltip in the quiet colour, with a new text when one is given.
local function quiet(tooltip, index, label)
    local fs = plain(index) and type(index) == "number" and Tips.Font(tooltip, index)
    if not fs then return end
    if label then
        fs:SetText(label)
        Tips.Caps(tooltip, fs, 2)
    end
    local c = C.dim
    fs:SetTextColor(c[1], c[2], c[3])
end
-- "Level 62 Elite" without the level where "Plakat" shows it as the number: "Elite". Else as it is.
local function withoutLevel(tooltip, unit, level)
    local word = rawget(_G, "LEVEL")
    if not (ns.TooltipSkin and ns.TooltipSkin.Poster() and levelShown(tooltip) and text(word)) then return level end
    local n = UnitLevel(unit)
    if not plain(n) or type(n) ~= "number" then return level end
    local head = word .. " " .. (n > 0 and n or "??")
    if level:sub(1, #head) ~= head or level:sub(#head + 1):find("^%d") then return level end
    return (level:sub(#head + 1):gsub("^%s+", ""))
end
Tips.Handle("Unit", function(tooltip, data)
    if not Tips.Game(tooltip) then return end
    local unit = Tips.Unit(data)
    if not unit then return end
    local line, above, level, kind = kindLines(data, unit)
    if not line then return end
    level = withoutLevel(tooltip, unit, level)
    local joined = level == "" and kind or level .. DOT .. kind
    -- Left out by the pre call: its text joins the level's line. Else both stay, quiet.
    quiet(tooltip, above.lineIndex, hidden[line] and joined)
    if not hidden[line] then quiet(tooltip, line.lineIndex) end
end)

-- Before Blizzard adds the lines: mark the ones to leave out.
local function markKind(tooltip, data)
    if not cfg().kindLine or not Tips.Game(tooltip) or type(data) ~= "table" then return end
    local unit = Tips.Unit(data)
    local line = unit and kindLines(data, unit)
    if line then hidden[line] = true end
end
local function mark(tooltip, data)
    if cfg().faction ~= "hide" or not Tips.Game(tooltip) or type(data) ~= "table" then return end
    local unit = Tips.Unit(data)
    if not unit or not Tips.IsPlayer(unit) or not Tips.IdentityOpen(unit) then return end
    for _, line in ipairs(quietLines(data, unit)) do hidden[line] = true end
end
local function markPlayer(tooltip, data)
    if not cfg().playerLine or not Tips.Game(tooltip) or type(data) ~= "table" then return end
    local unit = Tips.Unit(data)
    if not unit or not Tips.IsPlayer(unit) or not Tips.IdentityOpen(unit) then return end
    local line, _, _, _, at = playerLines(data, unit)
    if not line then return end
    hidden[line] = true
    local faction = UL.FactionLine(data, unit, at + 1)
    if faction then hidden[faction] = true end
end
local function unmark(data)
    for _, line in ipairs(data.lines) do hidden[line] = nil end
end
local function onUnit(tooltip, data)
    if not ns.Config.ready then return end
    -- A table Blizzard shows again starts fresh: the switches may have changed.
    Tips.Safe(unmark, data)
    Tips.Safe(mark, tooltip, data)
    Tips.Safe(markKind, tooltip, data)
    Tips.Safe(markPlayer, tooltip, data)
    -- Never ends the tooltip.
end
-- true leaves the line out. One table lookup per "None" or kind line of any tooltip.
local function onLine(_, lineData)
    if hidden[lineData] then return true end
end
UL._onLine = onLine  -- tests

Tips.Lazy("faction", function() return cfg().faction == "hide" or cfg().kindLine or cfg().playerLine end, function()
    local P, T, LT = rawget(_G, "TooltipDataProcessor"), Enum and Enum.TooltipDataType, lineTypes()
    if not (P and P.AddTooltipPreCall and P.AddLinePreCall and T and T.Unit ~= nil and LT.None ~= nil) then return end
    P.AddTooltipPreCall(T.Unit, onUnit)
    P.AddLinePreCall(LT.None, onLine)
    if LT.UnitType ~= nil then P.AddLinePreCall(LT.UnitType, onLine) end
end)
