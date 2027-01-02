local _, ns = ...

-- Under an item's kind ("Main Hand   Mace"): a red line when the character cannot equip it, and a
-- weapon's damage per second as a large gold number. Both are BoroUI's own lines, added right after
-- Blizzard's kind line through a line post call (a function Blizzard calls after it added a line of
-- one type; Blizzard adds its own sell price the same way). Blizzard's lines stay as they are.
local Tips = ns.Tips
local plain = ns.IsPlain
local C = ns.Theme.color
local L = ns.L

local TH = {}
ns.TipsItemHead = TH

local NAMES = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1",
    "ItemRefShoppingTooltip2" }
local function known(tooltip)
    for _, name in ipairs(NAMES) do
        if tooltip == rawget(_G, name) then return true end
    end
    return false
end

-- Blizzard writes in red what the character cannot use. A colour Lua may not read is not red.
local function red(color)
    if not plain(color) or type(color) ~= "table" then return false end
    local r, g, b = color.r, color.g, color.b
    if not (plain(r) and plain(g) and plain(b)) or type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return false end
    return r > 0.9 and g < 0.3 and b < 0.3
end
TH.Red = red

-- Can the character not equip the item? Only Blizzard's own marks count: a red kind line or a red
-- requirement line (level, class). Returns true and, when the item's kind is the red part, its text.
local function blocked(data)
    local types = Enum.TooltipDataLineType
    local found, reason, seen = false, nil, false
    for _, line in ipairs(data.lines) do
        local kind = line.type
        if plain(kind) and kind ~= nil then
            if kind == types.EquipSlot then
                seen = true
                local right = line.rightText
                if red(line.rightColor) then
                    found = true
                    if plain(right) and type(right) == "string" and right ~= "" then reason = right end
                elseif red(line.leftColor) then
                    found = true
                end
            -- Only below the kind line: a recipe's own requirement stands above the item it makes.
            elseif seen and kind == types.UsageRequirement and (red(line.leftColor) or red(line.rightColor)) then
                found = true
            end
        end
    end
    return found, reason
end
TH.Blocked = blocked

-- A weapon's damage per second from the game's own item values; nil for everything else. The last
-- answer is kept: Blizzard builds an open tooltip anew several times a second.
local WEAPON = 2  -- Enum.ItemClass.Weapon
local lastLink, lastText
local function dps(data)
    local link = data.hyperlink
    local api = C_Item
    if not (plain(link) and type(link) == "string" and api and api.GetItemStats and api.GetItemInfoInstant) then return nil end
    if link == lastLink then return lastText end
    local _, _, _, _, _, class = api.GetItemInfoInstant(link)
    if not plain(class) or class ~= (Enum.ItemClass and Enum.ItemClass.Weapon or WEAPON) then return nil end
    local stats = api.GetItemStats(link)
    local value = plain(stats) and type(stats) == "table" and stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT
    if plain(value) and type(value) == "number" and value > 0 then
        lastLink, lastText = link, ("%.1f"):format(value)
        return lastText
    end
end
TH.DPS = dps

local function onKind(tooltip, line)
    if not ns.Config.ready or not Tips.Usable(tooltip) or not known(tooltip) then return end
    local index = line.lineIndex
    if not plain(index) or type(index) ~= "number" then return end
    local b, types = Tips.Build(tooltip), Enum.TooltipDataType
    local data = b.data
    if type(data) ~= "table" or not plain(data.type) or data.type ~= types.Item or type(data.lines) ~= "table" then return end
    -- Once per build: a second kind line stands further down than the first.
    if b.headAt and index > b.headAt then return end
    b.headAt, b.bar = index, nil
    if Tips.On("cannotUse") then
        local found, reason = blocked(data)
        if found then
            local text = reason and L("Nicht anlegbar: %s nicht erlernt"):format(reason) or L("Nicht anlegbar")
            tooltip:AddLine(text, C.neg[1], C.neg[2], C.neg[3])
            b.bar = Tips.Mark(tooltip)
        end
    end
    local value = Tips.On("dpsLine") and dps(data)
    if value then
        local g, d = C.gold, C.dim
        tooltip:AddDoubleLine(value, L("Schaden pro Sekunde"), g[1], g[2], g[3], d[1], d[2], d[3])
        local index = Tips.Mark(tooltip)
        Tips.Size(tooltip, index, false, 6, true)
        Tips.Size(tooltip, index, true, -1)
    end
end

-- Registered at the login like the other handlers; a failure is silent and kept for /boro ids.
ns.Events:Register("PLAYER_LOGIN", TH, function()
    local P, types = rawget(_G, "TooltipDataProcessor"), Enum and Enum.TooltipDataLineType
    if TH.installed or not (P and P.AddLinePostCall and types and types.EquipSlot ~= nil and Enum.TooltipDataType) then return end
    TH.installed = true
    P.AddLinePostCall(types.EquipSlot, function(tooltip, line) Tips.Safe(onKind, tooltip, line) end)
end)
