local _, ns = ...
local L = ns.L

-- Repair automatically when a merchant who repairs opens (wish 02.12.2026). Setting "repair":
--   off     nothing (default)
--   own     with the player's gold
--   guild   from the guild bank when the guild allows it and its money covers the whole cost
--           (CanGuildBankRepair, the player's withdraw limit, the bank's money); else own gold
-- The cost goes into the chat. Blizzard's repair buttons stay as they are (skinned in
-- Skins/Merchant.lua); BoroUI adds none. Every value from the API is checked before it is
-- compared (ns.IsPlain).
local N = ns.Npc

local Rp = {}
ns.Repair = Rp
Rp.MODES = { { "off", "Aus" }, { "own", "Eigenes Gold" }, { "guild", "Gildenbank zuerst" } }

local function number(v) return ns.IsPlain(v) and type(v) == "number" end
local function call(name, ...)
    local fn = rawget(_G, name)
    if type(fn) == "function" then return fn(...) end
end

-- What the guild bank would pay for this player right now, in copper (0: nothing).
local function guildFunds()
    if call("IsInGuild") ~= true or call("CanGuildBankRepair") ~= true then return 0 end
    local limit, bank = call("GetGuildBankWithdrawMoney"), call("GetGuildBankMoney")
    if not number(limit) or not number(bank) then return 0 end
    if limit == -1 then return bank end  -- the guild master: no limit
    return math.min(limit, bank)
end

-- Returns "guild", "own" or nil (nothing repaired) and the cost.
function Rp.Run()
    local mode = N.Cfg().repair
    if mode ~= "own" and mode ~= "guild" then return nil end
    if call("CanMerchantRepair") ~= true or type(rawget(_G, "RepairAllItems")) ~= "function" then return nil end
    local cost, can = call("GetRepairAllCost")
    if not number(cost) or cost <= 0 or can ~= true then return nil end
    if mode == "guild" and guildFunds() >= cost then
        RepairAllItems(true)
        N.Say(L("Repariert aus der Gildenbank: %s"):format(N.Money(cost)))
        return "guild", cost
    end
    local money = call("GetMoney")
    if not number(money) or money < cost then
        N.Say(L("Nicht genug Gold zum Reparieren: %s nötig"):format(N.Money(cost)))
        return nil, cost
    end
    RepairAllItems()
    N.Say(L("Repariert: %s"):format(N.Money(cost)))
    return "own", cost
end

ns.Events:Register("MERCHANT_SHOW", Rp, function() ns.Debug.Guard("Npc:Repair", Rp.Run) end)
