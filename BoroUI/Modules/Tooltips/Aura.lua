local _, ns = ...

-- "Von: <Name>" under an aura tooltip: who cast it (package 2).
--
-- Blizzard's data for an aura tooltip carries the spell ID, not the caster. The tooltip's own
-- request does: GetProcessingTooltipInfo() holds the getter's name and arguments (unit and aura
-- instance ID or index, TooltipDataHandler.lua). With plain arguments the aura is asked again
-- through C_UnitAuras; its sourceUnit names the caster. Everything here can be secret
-- (SecretWhenUnitAuraRestricted: combat, encounters, M+, PvP), and since 12.1 the aura functions
-- raise on a secret aura instead of answering: C_Secrets is asked first, the call runs in pcall,
-- every field is checked, and the spell ID must match the tooltip's. Otherwise there is no line.
-- Where Blizzard's data already has a caster line (Enum.TooltipDataLineType.AuraCaster exists in
-- this client), BoroUI adds none.
local Tips = ns.Tips
local plain = ns.IsPlain

local TA = {}
ns.TipsAura = TA

local BY_INSTANCE = { GetUnitAuraByAuraInstanceID = true, GetUnitBuffByAuraInstanceID = true,
    GetUnitDebuffByAuraInstanceID = true }
local BY_INDEX = { GetUnitAura = "HELPFUL", GetUnitBuff = "HELPFUL", GetUnitDebuff = "HARMFUL" }

local function secretAura(name, unit, key)
    local api = rawget(_G, "C_Secrets")
    local fn = api and api[name]
    if type(fn) ~= "function" then return false end
    local secret = fn(unit, key)
    return not plain(secret) or secret ~= false
end

-- The aura the tooltip shows, as plain data, or nil.
local function auraOf(tooltip)
    if not C_UnitAuras or type(tooltip.GetProcessingTooltipInfo) ~= "function" then return nil end
    local info = tooltip:GetProcessingTooltipInfo()
    local getter, args = info and info.getterName, info and info.getterArgs
    if not plain(getter) or type(args) ~= "table" then return nil end
    local unit, key, filter = args[1], args[2], args[3]
    if not plain(unit) or type(unit) ~= "string" or not plain(key) or type(key) ~= "number" then return nil end
    local ok, aura
    if BY_INSTANCE[getter] and C_UnitAuras.GetAuraDataByAuraInstanceID then
        if secretAura("ShouldUnitAuraInstanceBeSecret", unit, key) then return nil end
        ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, key)
    elseif BY_INDEX[getter] and C_UnitAuras.GetAuraDataByIndex then
        if secretAura("ShouldUnitAuraIndexBeSecret", unit, key) then return nil end
        if not (plain(filter) and type(filter) == "string") then filter = BY_INDEX[getter] end
        ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, key, filter)
    end
    if ok and type(aura) == "table" then return aura end
end

Tips.Handle("UnitAura", function(tooltip, data)
    if not Tips.On("auraSource") or not Tips.Game(tooltip) or not Tips.AurasOpen() then return end
    local types = Enum and Enum.TooltipDataLineType
    if types and types.AuraCaster ~= nil and Tips.FindLine(data, types.AuraCaster) then return end
    local id = data.id
    if not plain(id) then return end
    local aura = auraOf(tooltip)
    if not aura then return end
    local spell, source = aura.spellId, aura.sourceUnit
    if not plain(spell) or spell ~= id or not plain(source) or type(source) ~= "string" then return end
    if not Tips.IdentityOpen(source) then return end
    local name = UnitName(source)
    if not plain(name) or type(name) ~= "string" or name == "" then return end
    Tips.Pair(tooltip, "Von", name, Tips.UnitColor(source))
end)
