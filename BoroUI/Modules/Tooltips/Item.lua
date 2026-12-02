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
