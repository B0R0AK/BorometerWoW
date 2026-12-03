local _, ns = ...

-- Small helpers at merchant, trainer, loot and gossip windows.
local N = {}
ns.Npc = N

ns.Config:Register("npc", {
    junkButton = true,    -- BoroUI's "Plunder verkaufen" button in the merchant window
    junkAuto = false,     -- sell junk when a merchant opens
    junkReport = true,    -- count and sum into the chat
    repair = "off",       -- off | own | guild (guild bank first, else own gold)
    gossipKeys = true,    -- numbers and digit keys in the gossip window
    trainAll = true,      -- "Alles lernen" at class trainers
})

function N.Cfg() return ns.Config:Get("npc") end

-- Copper as a short text: "12 g 40 s 5 c", zero parts left out.
local NBSP = "\194\160"
function N.Money(copper)
    if not ns.IsPlain(copper) or type(copper) ~= "number" then return "" end
    copper = math.max(0, math.floor(copper + 0.5))
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local out = {}
    if g > 0 then out[#out + 1] = g .. NBSP .. (rawget(_G, "GOLD_AMOUNT_SYMBOL") or "g") end
    if s > 0 then out[#out + 1] = s .. NBSP .. (rawget(_G, "SILVER_AMOUNT_SYMBOL") or "s") end
    if c > 0 or #out == 0 then out[#out + 1] = c .. NBSP .. (rawget(_G, "COPPER_AMOUNT_SYMBOL") or "c") end
    return table.concat(out, " ")
end

-- A line into the chat, already translated and filled in.
function N.Say(text)
    print(ns.Theme:Code(ns.Theme.color.gold) .. "BoroUI|r", text)
end
