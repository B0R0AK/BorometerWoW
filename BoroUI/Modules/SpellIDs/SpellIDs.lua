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

local function addLine(tooltip, data, kind)
    if not (ns.Config.ready and cfg().tooltips) then return end
    if type(data) ~= "table" or not tooltip or type(tooltip.AddLine) ~= "function" then return end
    local id = data.id
    if not plain(id) or type(id) ~= "number" then return end
    local c = ns.Theme.color.dim
    tooltip:AddLine(("%s: %d"):format(L(LABELS[kind]), id), c[1], c[2], c[3])
    if tooltip.Show and tooltip:IsShown() then tooltip:Show() end  -- resize to the new line
end

function M.Install()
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
