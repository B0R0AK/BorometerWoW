local _, ns = ...

-- Is the player's own interrupt (a spell that stops an enemy's cast) ready: Cast.lua colours the cast
-- bar of a nameplate (the small frame over a unit) by it. In a fight a cooldown is a "secret value"
-- (hidden from addons): the yes or no is never read here, the game mixes the colour from it.
local M = ns.Nameplates
local plain = ns.IsPlain

-- The interrupts of each class by spell id, those of Retail and of the old ranks. Facts of the game,
-- collected by hand: to be checked in the game. The first one the player knows counts.
M.KICKS = {
    WARRIOR = { 6552, 72 }, ROGUE = { 1766 }, MAGE = { 2139 }, SHAMAN = { 57994, 8042 }, PRIEST = { 15487 },
    DRUID = { 106839, 78675, 16979 }, HUNTER = { 147362, 187707 }, PALADIN = { 96231 }, WARLOCK = { 119910, 19647 },
    DEATHKNIGHT = { 47528 }, MONK = { 116705 }, DEMONHUNTER = { 183752 }, EVOKER = { 351338 },
}

local kick  -- the spell's id; false: the player knows none; nil: not asked yet
function M.KickForget() kick = nil end

function M.KickSpell()
    if kick ~= nil then return kick or nil end
    kick = false
    local _, class = UnitClass("player")
    local known = C_SpellBook and C_SpellBook.IsSpellKnown or rawget(_G, "IsPlayerSpell")
    for _, id in ipairs(plain(class) and known and M.KICKS[class] or {}) do
        local ok, has = pcall(known, id)
        if ok and plain(has) and has == true then
            kick = id
            break
        end
    end
    return kick or nil
end

local function isZero(d) return d:IsZero() end

-- nil: switched off, no interrupt or no answer. Else the game's yes or no; it may be hidden.
function M.KickReady()
    local ask = C_Spell and C_Spell.GetSpellCooldownDuration
    local id = M.Config().castKick ~= false and ask and M.KickSpell()
    if not id then return nil end
    local ok, d = pcall(ask, id, true)  -- true: the short pause after every spell does not count
    if not (ok and d) then return nil end
    local got, zero = pcall(isZero, d)
    if got and type(zero) == "boolean" then return zero end
    return nil
end
