local _, ns = ...

-- How far the player's quest is with a unit ("3/8" or "45 %"), as a small text on its nameplate (the
-- small frame over a unit). The game tells it only in the unit's tooltip (the info box at the mouse):
-- its lines are read when a plate gets its unit and, a moment later, when the quest log changed.
-- A "secret value" (hidden from addons) is never read: then nothing shows.
local M = ns.Nameplates
local plain = ns.IsPlain
local DELAY = 0.5  -- seconds from a change of the quest log until the plates read again
local Q = {}       -- owner of the two quest events

-- The open step in one line of the tooltip: "3/8" or "45 %"; nil when it is done or has no number.
local function progress(text)
    local have, need = text:match("(%d+)%s*/%s*(%d+)")
    if have then return tonumber(have) < tonumber(need) and have .. "/" .. need or nil end
    local pct = text:match("(%d+)[%s\194\160]*%%")
    return pct and tonumber(pct) < 100 and pct .. "\194\160%" or nil
end

-- Reads the unit's tooltip: the first open step of a quest of the player, or nil. Not in instances
-- (dungeons, raids), and not while the game hides who the unit is.
function M.QuestProgress(unit)
    local T, api = Enum.TooltipDataLineType, rawget(_G, "C_TooltipInfo")
    if not (T and T.QuestObjective and api and api.GetUnit) then return nil end
    local inside = IsInInstance()
    if not plain(inside) or inside == true then return nil end
    local hides = C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret
    if hides then
        local hidden = hides(unit)
        if not (plain(hidden) and hidden == false) then return nil end
    end
    local ok, data = pcall(api.GetUnit, unit)
    local lines = ok and plain(data) and type(data) == "table" and data.lines
    if not (plain(lines) and type(lines) == "table") then return nil end
    -- In a group the tooltip lists every member's steps under the member's name: only the player's count.
    local me, mine = UnitName("player"), true
    for _, line in ipairs(lines) do
        local kind = plain(line) and type(line) == "table" and line.type
        local text = kind and line.leftText
        if plain(kind) and plain(text) and type(text) == "string" then
            if kind == T.QuestTitle then mine = true
            elseif kind == T.QuestPlayer then mine = text == me
            elseif kind == T.QuestObjective and mine then
                local open = progress(text)
                if open then return open end
            end
        end
    end
    return nil
end

-- text: nil hides the part.
function M.PaintQuestText(f, text)
    local d = M.Design()
    local show = text ~= nil and d ~= nil and d.parts.questText.show and not f.nameOnly
    f.questText:SetShown(show and true or false)
    if show then f.questText:SetText(text) end
end

-- Asks for one plate; only a unit that belongs to a quest of the player (f.questOn, set by Unit.lua) is read.
function M.QuestRead(f)
    local d, text = M.Design(), nil
    if f.questOn and d and d.parts.questText.show and not f.nameOnly then
        local ok, got = pcall(M.QuestProgress, f.unit)
        text = ok and got or nil
    end
    M.PaintQuestText(f, text)
end

-- The quest log changes many times a second while questing: one pass over the plates per burst.
local waiting = false
local function scan()
    waiting = false
    local d = M.Design()
    if not (d and d.parts.questText.show) then return end
    for _, f in pairs(M.byUnit) do
        if f.questOn then M.QuestRead(f) end
    end
end
local function changed()
    if waiting then return end
    waiting = true
    ns.Scheduler:After(DELAY, scan)
end

-- Listens for the quest log only while the part is switched on.
function M.QuestWatch()
    ns.Events:UnregisterAll(Q)
    local d = M.Design()
    if not (M.Active() and d and d.parts.questText.show) then return end
    ns.Events:Register("QUEST_LOG_UPDATE", Q, changed)
    ns.Events:Register("UNIT_QUEST_LOG_CHANGED", Q, changed)
end
