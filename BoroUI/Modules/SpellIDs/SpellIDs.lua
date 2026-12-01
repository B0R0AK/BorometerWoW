local _, ns = ...
local L = ns.L

-- Spell and aura IDs (wish 01.12.2026: "Erkennung von Spell-ID und Aura-ID bei Buffs und
-- Debuffs"), for the filters of the timer bars, the colouring and the aura elements:
--   tooltips      a line "Aura-ID" / "Zauber-ID" / "Gegenstand-ID" under every aura, spell and
--                 item tooltip, through Blizzard's TooltipDataProcessor (post call per tooltip
--                 type; also BoroUI's and Blizzard's aura buttons, they use the same tooltips).
--                 A secret ID (auras of other units in combat) is left out.
--   /boro auras [unit]   lists the unit's buffs and debuffs with name, ID, duration and caster
--                 (player by default; out of combat, when the data is plain).
local M = {}
ns.SpellIDs = M
ns.Config:Register("spellids", { tooltips = true })

local plain = function(v) return v ~= nil and not ns.IsSecret(v) end
local function cfg() return ns.Config:Get("spellids") end

local LABELS = { UnitAura = "Aura-ID", Spell = "Zauber-ID", Item = "Gegenstand-ID", Macro = "Zauber-ID" }

-- One ID line per tooltip show (the data processor and the method hooks below can both fire);
-- cleared with the tooltip.
local shownID = setmetatable({}, { __mode = "k" })
local cleared = setmetatable({}, { __mode = "k" })
local function addID(tooltip, id, kind)
    if not (ns.Config.ready and cfg().tooltips) then return end
    if not tooltip or type(tooltip.AddLine) ~= "function" then return end
    if not plain(id) or type(id) ~= "number" then return end
    if not cleared[tooltip] and type(tooltip.HookScript) == "function" then
        cleared[tooltip] = true
        pcall(tooltip.HookScript, tooltip, "OnTooltipCleared", function(t) shownID[t] = nil end)
    end
    if shownID[tooltip] == id then return end
    shownID[tooltip] = id
    local c = ns.Theme.color.dim
    pcall(function()
        tooltip:AddLine(("%s: %d"):format(L(LABELS[kind]), id), c[1], c[2], c[3])
        if tooltip.Show and tooltip:IsShown() then tooltip:Show() end  -- resize to the new line
    end)
end

local function addLine(tooltip, data, kind)
    if type(data) ~= "table" then return end
    addID(tooltip, data.id, kind)
end

-- Tooltips that do not run through the data processor (the Classic family of the 12.x client,
-- which Forever uses: GameTooltip's native aura methods and the aura buttons' own
-- AuraButtonTooltip, tested 01.12.2026: no ID under BoroUI's buff bar). The aura is looked up
-- by its instance ID or index; a secret one is left out.
local function auraByInstance(unit, instance)
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
    if not get or not plain(unit) or not plain(instance) then return nil end
    local ok, a = pcall(get, unit, instance)
    return ok and type(a) == "table" and a or nil
end
local function auraByIndex(unit, index, filter)
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get or not plain(unit) or not plain(index) then return nil end
    local ok, a = pcall(get, unit, index, filter)
    return ok and type(a) == "table" and a or nil
end

local function hookTooltip(tip)
    if type(tip) ~= "table" or tip.boroIDs then return end
    tip.boroIDs = true
    local function on(method, fn)
        if type(tip[method]) == "function" then hooksecurefunc(tip, method, fn) end
    end
    local function byInstance(self, unit, instance)
        local a = auraByInstance(unit, instance)
        if a then addID(self, a.spellId, "UnitAura") end
    end
    on("SetUnitAuraByAuraInstanceID", byInstance)
    on("SetUnitBuffByAuraInstanceID", byInstance)
    on("SetUnitDebuffByAuraInstanceID", byInstance)
    on("SetUnitAura", function(self, unit, index, filter)
        local a = auraByIndex(unit, index, filter)
        if a then addID(self, a.spellId, "UnitAura") end
    end)
    on("SetUnitBuff", function(self, unit, index, filter)
        local a = auraByIndex(unit, index, filter or "HELPFUL")
        if a then addID(self, a.spellId, "UnitAura") end
    end)
    on("SetUnitDebuff", function(self, unit, index, filter)
        local a = auraByIndex(unit, index, filter or "HARMFUL")
        if a then addID(self, a.spellId, "UnitAura") end
    end)
    on("SetSpellByID", function(self, id) addID(self, id, "Spell") end)
end
M.HookTooltip = hookTooltip  -- tests

function M.Install()
    hookTooltip(GameTooltip)
    hookTooltip(AuraButtonTooltip)
    local P, T = TooltipDataProcessor, Enum and Enum.TooltipDataType
    if M.installed or not (P and P.AddTooltipPostCall and T) then return end
    M.installed = true
    for kind in pairs(LABELS) do
        if T[kind] then
            P.AddTooltipPostCall(T[kind], function(tooltip, data) addLine(tooltip, data, kind) end)
        end
    end
end
M._addLine = addLine  -- tests

-- /boro auras [unit]: what lies on the unit, with IDs (to copy into filters).
function M.Report(unit)
    local P = ns.Debug.Print
    unit = (unit and unit ~= "") and unit or "player"
    if InCombatLockdown() then P(L("Im Kampf sind Auren geheim; nach dem Kampf noch einmal.")) return end
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get then P(L("Dieser Client liefert keine Auren.")) return end
    local any = false
    for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
        for i = 1, 40 do
            local a = get(unit, i, filter)
            if not a then break end
            if plain(a.spellId) and plain(a.name) then
                any = true
                local dur = plain(a.duration) and a.duration > 0 and ("%d s"):format(a.duration) or L("ohne Dauer")
                local mine = plain(a.isFromPlayerOrPlayerPet) and a.isFromPlayerOrPlayerPet and L(", von dir") or ""
                P(("%s %s (%d), %s%s"):format(filter == "HELPFUL" and L("Buff") or L("Debuff"), a.name, a.spellId, dur, mine))
            end
        end
    end
    if not any then P(L("Keine lesbaren Auren auf %s."):format(unit)) end
end

ns.Events:Register("PLAYER_LOGIN", M, function() M.Install() end)
-- AuraButtonTooltip comes with Blizzard_AuraContainer, which may load later.
ns.Events:Register("ADDON_LOADED", hookTooltip, function(_, _, name)
    if name == "Blizzard_AuraContainer" then hookTooltip(AuraButtonTooltip) end
end)
