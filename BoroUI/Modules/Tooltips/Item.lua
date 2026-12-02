local _, ns = ...

-- Items: the switch for Blizzard's own "always compare" (CVar alwaysCompareItems, read by
-- TooltipUtil.ShouldDoItemComparison), set out of combat only.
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

-- "Im Besitz: 12 (Bank 30)": what the player owns of the item, from C_Item.GetItemCount (bags and
-- worn; with bank and reagent bank; with the warband bank, the fifth parameter of this client).
-- The player's own things are never secret; every value is checked all the same. The line goes to
-- GameTooltip and to clicked links (ItemRefTooltip), not to comparison tooltips.
local plain = ns.IsPlain
local C = ns.Theme.color
local L = ns.L

local function number(v) return plain(v) and type(v) == "number" end
local function owner(tooltip)
    if tooltip == nil or not Tips.Usable(tooltip) then return false end
    return tooltip == rawget(_G, "GameTooltip") or tooltip == rawget(_G, "ItemRefTooltip")
end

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
    local g = C.gold
    Tips.Pair(tooltip, "Im Besitz", value, g[1], g[2], g[3])
end)
