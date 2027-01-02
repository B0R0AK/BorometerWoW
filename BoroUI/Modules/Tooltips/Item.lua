local _, ns = ...

-- Items: the switch for Blizzard's own "always compare", set out of combat only.
local Tips = ns.Tips

local TI = {}
ns.TipsItem = TI

local CVAR = "alwaysCompareItems"
function TI.GetCompare()
    local v = GetCVar and GetCVar(CVAR)
    return v == "1" or v == 1 or v == true
end
local function setCompare(on) SetCVar(CVAR, on and "1" or "0") end
-- In combat the change waits for the end of the fight (ns.Combat:Defer).
function TI.SetCompare(on) ns.Combat:Defer(setCompare, on and true or false) end

-- "Im Besitz: 12": what the player owns of the item; every value is checked.
local plain = ns.IsPlain
local C = ns.Theme.color
local L = ns.L

local function number(v) return plain(v) and type(v) == "number" end
local function owner(tooltip)
    if tooltip == nil or not Tips.Usable(tooltip) then return false end
    return tooltip == rawget(_G, "GameTooltip") or tooltip == rawget(_G, "ItemRefTooltip")
end
TI.Owner = owner

-- bags (with worn), bank (with reagent bank), warband bank; nil when the client has no count.
function TI.Counts(id)
    local count = C_Item and C_Item.GetItemCount
    if not count or not number(id) then return nil end
    local bags = count(id)
    local banked = count(id, true, false, true)
    local all = count(id, true, false, true, true)
    if not (number(bags) and number(banked) and number(all)) then return nil end
    return bags, math.max(0, banked - bags), math.max(0, all - banked)
end

Tips.Handle("Item", function(tooltip, data)
    if not Tips.On("itemCount") or not owner(tooltip) then return end
    local bags, bank, warband = TI.Counts(data.id)
    if not bags or bags + bank + warband <= 0 then return end
    local value = tostring(bags)
    if bank > 0 and warband > 0 then
        value = ("%d (%s %d, %s %d)"):format(bags, L("Bank"), bank, L("Kriegsmeute"), warband)
    elseif bank > 0 then
        value = ("%d (%s %d)"):format(bags, L("Bank"), bank)
    elseif warband > 0 then
        value = ("%d (%s %d)"):format(bags, L("Kriegsmeute"), warband)
    end
    Tips.Pair(tooltip, "Im Besitz", value)
end)

-- Kind, binding and item level in the quiet colour. The lines are found by Blizzard's line type,
-- never by their text; Blizzard colours a line anew whenever it builds the tooltip.
local QUIET = { "EquipSlot", "ItemBinding", "ItemLevel" }
-- Blizzard writes in red what the character cannot use (a weapon kind not learned): that stays red.
local function warns(color)
    if not plain(color) or type(color) ~= "table" then return false end
    local r, g, b = color.r, color.g, color.b
    if not (plain(r) and plain(g) and plain(b)) or type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return false end
    return r > 0.9 and g < 0.3 and b < 0.3
end
Tips.Handle("Item", function(tooltip, data)
    local types = Enum and Enum.TooltipDataLineType
    if not Tips.On("quietLines") or not types or not Tips.Usable(tooltip) or type(data.lines) ~= "table" then return end
    local c = C.dim
    for _, line in ipairs(data.lines) do
        local kind, index = line.type, line.lineIndex
        if plain(kind) and kind ~= nil and plain(index) and type(index) == "number" then
            for _, name in ipairs(QUIET) do
                if kind == types[name] then
                    local left, right = Tips.Font(tooltip, index), Tips.Font(tooltip, index, true)
                    for i, fs in ipairs({ left, right }) do
                        if name == "EquipSlot" then Tips.Caps(tooltip, fs, 2) end
                        if not warns(i == 1 and line.leftColor or i == 2 and line.rightColor) then
                            fs:SetTextColor(c[1], c[2], c[3])
                        end
                    end
                end
            end
        end
    end
end)
