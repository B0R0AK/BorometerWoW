local _, ns = ...

-- Quest items: a tooltip line that says which active quest still needs the item, or that none
-- does. A guess from the quest log, shown as a hint; BoroUI never deletes anything.
local Tips = ns.Tips
local plain = ns.IsPlain
local C = ns.Theme.color
local L = ns.L

local TQ = {}
ns.TipsQuest = TQ

local function text(v) return plain(v) and type(v) == "string" and v ~= "" end

-- What the quests in the log ask for: item objectives (by their text) and the items a quest lets
-- the player use (by item id). Read again only after the log changed.
local wanted, used, stale = {}, {}, true
ns.Events:Register("QUEST_LOG_UPDATE", TQ, function() stale = true end)

local function read()
    stale, wanted, used = false, {}, {}
    local Q = C_QuestLog
    if not (Q and Q.GetNumQuestLogEntries and Q.GetInfo and Q.GetQuestObjectives) then return end
    for i = 1, Q.GetNumQuestLogEntries() do
        local info = Q.GetInfo(i)
        if info and not info.isHeader and text(info.title) then
            for _, o in ipairs(Q.GetQuestObjectives(info.questID) or {}) do
                if o.type == "item" and text(o.text) then
                    wanted[#wanted + 1] = { text = o.text, title = info.title, have = o.numFulfilled, need = o.numRequired }
                end
            end
            local link = GetQuestLogSpecialItemInfo and GetQuestLogSpecialItemInfo(i)
            local id = text(link) and tonumber(link:match("item:(%d+)"))
            if id then used[id] = info.title end
        end
    end
end

-- The quest that needs the item: its title and, for an objective, how many of how many.
function TQ.Need(id, name)
    if stale then read() end
    if used[id] then return used[id] end
    for _, w in ipairs(wanted) do
        -- The objective's text holds the item's name ("Wolf Pelt: 3/8").
        if w.text:find(name, 1, true) then return w.title, w.have, w.need end
    end
end

-- The quest an item in the bags starts, or nil.
local function startedQuest(id)
    local B = C_Container
    if not (B and B.GetContainerNumSlots and B.GetContainerItemID and B.GetContainerItemQuestInfo) then return nil end
    for bag = 0, 5 do
        for slot = 1, B.GetContainerNumSlots(bag) or 0 do
            if B.GetContainerItemID(bag, slot) == id then
                local q = B.GetContainerItemQuestInfo(bag, slot)
                return q and q.questID
            end
        end
    end
end

-- Blizzard's own line "This Item Begins a Quest" in the tooltip's data.
local function beginsQuest(data)
    local mark = rawget(_G, "ITEM_STARTS_QUEST")
    for _, line in ipairs(type(data.lines) == "table" and data.lines or {}) do
        if mark and text(line.leftText) and line.leftText == mark then return true end
    end
    return false
end

-- "ItemBody": right under Blizzard's lines, above what other addons add (Foot.lua).
Tips.Handle("ItemBody", function(tooltip, data)
    if not Tips.On("questItem") or not ns.TipsItem.Owner(tooltip) then return end
    local id = data.id
    if not (plain(id) and type(id) == "number") or not (C_Item and C_Item.GetItemNameByID) then return end
    local name = C_Item.GetItemNameByID(id)
    if not text(name) then return end
    local title, have, need = TQ.Need(id, name)
    if title then
        local counted = plain(have) and plain(need) and type(have) == "number" and type(need) == "number"
        Tips.Pair(tooltip, "Benötigt für", counted and ("%s (%d/%d)"):format(title, have, need) or title)
        return
    end
    if beginsQuest(data) then
        local quest = startedQuest(id)
        local Q = C_QuestLog
        local state = "noch nicht angenommen"
        if quest and Q.IsQuestFlaggedCompleted and Q.IsQuestFlaggedCompleted(quest) then
            state = "schon abgeschlossen"
        elseif quest and Q.IsOnQuest and Q.IsOnQuest(quest) then
            state = "läuft schon"
        end
        Tips.Pair(tooltip, "Quest dieses Gegenstands", L(state))
        return
    end
    -- Only items the game files under "Quest" get the note that nothing asks for them.
    local _, _, _, _, _, class = C_Item.GetItemInfoInstant(id)
    local questClass = Enum.ItemClass and Enum.ItemClass.Questitem or 12
    if plain(class) and class == questClass then
        local d = C.dim
        tooltip:AddLine(L("Keine aktive Quest braucht das"), d[1], d[2], d[3])
        Tips.Mark(tooltip)
    end
end)
