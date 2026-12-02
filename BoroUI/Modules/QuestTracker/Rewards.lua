local _, ns = ...
local L = ns.L

-- Rewards in the tooltip of a quest row (setting "Belohnungen im Tooltip", on): experience
-- (GetQuestLogRewardXP), money (GetQuestLogRewardMoney, as C_CurrencyInfo.GetCoinTextureString),
-- items (GetNumQuestLogRewards, GetQuestLogRewardInfo), a choice of items (GetNumQuestLogChoices)
-- and currencies (C_QuestLog.GetQuestRewardCurrencies), for quests, world quests and bonus
-- objectives. Reward data may not be there yet (world quests of another zone): then the client is
-- asked once (C_TaskQuest.RequestPreloadRewardData), the tooltip says "Belohnungen werden
-- geladen …" and is filled again at the next QUEST_LOG_UPDATE while the pointer is still on the
-- row. Nothing polls. Reward values are no combat data; numbers are still checked as plain.
local R = ns.QuestTrackerRows
local C = ns.Theme.color

local pendingRow
local owner = {}

local function num(v) return type(v) == "number" and ns.IsPlain(v) and v or nil end
local function text(v) return type(v) == "string" and ns.IsPlain(v) and v ~= "" and v or nil end

local function icon(tex)
    if num(tex) or text(tex) then return ("|T%s:0|t "):format(tex) end
    return ""
end

local function amount(n)
    return type(BreakUpLargeNumbers) == "function" and BreakUpLargeNumbers(n) or tostring(n)
end

local function line(tip, s, c)
    c = c or C.text
    tip:AddLine(s, c[1], c[2], c[3], true)
end

local function reloaded()
    ns.Events:Unregister("QUEST_LOG_UPDATE", owner)
    local row = pendingRow
    pendingRow = nil
    if row and R.tipRow == row and row:IsShown() then R.onEnter(row) end
end

local function wait(row, id)
    if C_TaskQuest and C_TaskQuest.RequestPreloadRewardData then C_TaskQuest.RequestPreloadRewardData(id) end
    pendingRow = row
    ns.Events:Register("QUEST_LOG_UPDATE", owner, reloaded)
end

-- Adds the rewards of the row's quest to GameTooltip.
function R.AddRewards(row)
    local o = ns.Config:Get("questtracker")
    local id = row.questID
    if o.rewardTooltip == false or not id then return end
    local tip = GameTooltip
    if type(HaveQuestRewardData) == "function" and HaveQuestRewardData(id) == false then
        line(tip, " ")
        line(tip, L("Belohnungen werden geladen …"), C.dim)
        wait(row, id)
        return
    end
    local head = false
    local function header()
        if head then return end
        head = true
        line(tip, " ")
        line(tip, L("Belohnungen"), C.dim)
    end
    local xp = type(GetQuestLogRewardXP) == "function" and num(GetQuestLogRewardXP(id))
    if xp and xp > 0 then
        header()
        line(tip, L("%s Erfahrung"):format(amount(xp)))
    end
    local money = type(GetQuestLogRewardMoney) == "function" and num(GetQuestLogRewardMoney(id))
    if money and money > 0 then
        header()
        local CI = C_CurrencyInfo
        line(tip, CI and CI.GetCoinTextureString and CI.GetCoinTextureString(money) or L("%s Kupfer"):format(amount(money)))
    end
    local missing = false
    local n = type(GetNumQuestLogRewards) == "function" and num(GetNumQuestLogRewards(id)) or 0
    for i = 1, n do
        local name, tex, count = GetQuestLogRewardInfo(i, id)
        name, count = text(name), num(count)
        if name then
            header()
            line(tip, icon(tex) .. name .. ((count and count > 1) and (" ×" .. count) or ""))
        else
            missing = true
        end
    end
    local choices = type(GetNumQuestLogChoices) == "function" and num(GetNumQuestLogChoices(id, true)) or 0
    if choices > 1 then
        header()
        line(tip, L("Auswahl aus %d Belohnungen"):format(choices))
    end
    local QL = C_QuestLog
    local currencies = QL and QL.GetQuestRewardCurrencies and QL.GetQuestRewardCurrencies(id)
    for _, c in ipairs(type(currencies) == "table" and currencies or {}) do
        local name, count = text(c.name), num(c.totalRewardAmount)
        if name then
            header()
            line(tip, icon(c.texture) .. name .. (count and (" ×" .. amount(count)) or ""))
        end
    end
    -- An item without its name yet: the rest shows, the tooltip fills again when it is there.
    if missing then
        line(tip, L("Belohnungen werden geladen …"), C.dim)
        wait(row, id)
    end
end
