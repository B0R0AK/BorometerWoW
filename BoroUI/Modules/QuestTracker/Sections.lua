local _, ns = ...
local L = ns.L

-- Sections of BoroUI's quest tracker: how the watched quests are grouped (setting "Gruppieren"),
-- then "Weltquests" and "Bonusziele" (Tasks.lua), then the sections without quests (Extras.lua:
-- Erfolge, Rezepte, Sammlungen, Reisendenlog). Each section is { key, head, note, quests }:
-- key names it for the folded state (questtracker.sectionFolded), head is the text of its head
-- (nil: no head), note a quiet text at the head's right ("Kapitel 2/5").
--   none      the quests in one section without a head
--   campaign  a section per campaign with its chapter (C_CampaignInfo), the other quests after it
--   zone      a section per header of the quest log (the zone or category the quest is filed under)
-- Section tables and their quest lists are reused between layouts.
local D = ns.QuestTrackerData
local num = D.Number

local sections, pool, byKey = {}, {}, {}
local used = 0

local function section(key, head, note)
    local s = byKey[key]
    if s then return s end
    used = used + 1
    s = pool[used]
    if not s then
        s = { quests = {} }
        pool[used] = s
    end
    s.key, s.head, s.note, s.n, s.top = key, head, note, 0, nil
    byKey[key] = s
    sections[#sections + 1] = s
    return s
end

local function push(s, q)
    s.n = s.n + 1
    s.quests[s.n] = q
end

-- "Kapitel 2/5" of a campaign: the place of its current chapter among its chapters.
function D.Chapter(campaignID)
    local CI = C_CampaignInfo
    if not (CI and CI.GetChapterIDs and CI.GetCurrentChapterID) then return nil end
    local chapters = CI.GetChapterIDs(campaignID)
    local current = num(CI.GetCurrentChapterID(campaignID))
    if type(chapters) ~= "table" or not current then return nil end
    for i = 1, #chapters do
        if chapters[i] == current then return L("Kapitel %d/%d"):format(i, #chapters) end
    end
    return nil
end

local function campaignOf(q)
    local id = num(q.info.campaignID)
    if not id and C_CampaignInfo and C_CampaignInfo.GetCampaignID then id = num(C_CampaignInfo.GetCampaignID(q.id)) end
    return id and id > 0 and id or nil
end

local function campaignSection(id)
    local key = "campaign:" .. id
    if byKey[key] then return byKey[key] end
    local info = C_CampaignInfo and C_CampaignInfo.GetCampaignInfo and C_CampaignInfo.GetCampaignInfo(id)
    local name = type(info) == "table" and type(info.name) == "string" and info.name ~= "" and info.name or L("Kampagne")
    return section(key, name, D.Chapter(id))
end

local function zoneSection(q)
    local index = C_QuestLog.GetHeaderIndexForQuest and C_QuestLog.GetHeaderIndexForQuest(q.id)
    local info = index and C_QuestLog.GetInfo(index)
    local name = type(info) == "table" and type(info.title) == "string" and info.title ~= "" and info.title or nil
    if not name then return section("zone:", L("Weitere Quests")) end
    return section("zone:" .. name, name)
end

function D.Sections(o, list)
    for i = #sections, 1, -1 do sections[i] = nil end
    wipe(byKey)
    used = 0
    -- The own scenario block first (Scenario.lua); in Mythic+ the panel above it is its head.
    local sc = D.Scenario and D.Scenario(o)
    if sc then
        local s = section("scenario", not sc.scKeystone and sc.scHead or nil, not sc.scKeystone and sc.scNote or nil)
        s.top = true
        push(s, sc)
    end
    local group = o.group
    local before = #sections
    if group == "campaign" then
        -- Campaigns first, in the order their first quest has in the list.
        for _, q in ipairs(list) do
            local id = campaignOf(q)
            if id then push(campaignSection(id), q) end
        end
        local grouped = #sections > before
        for _, q in ipairs(list) do
            if not campaignOf(q) then push(section("quests", grouped and L("Weitere Quests") or nil), q) end
        end
    elseif group == "zone" then
        for _, q in ipairs(list) do push(zoneSection(q), q) end
    elseif #list > 0 then
        local s = section("quests", nil)
        for _, q in ipairs(list) do push(s, q) end
    end
    local world, bonus = D.Tasks(o)
    if #world > 0 then
        local s = section("world", L("Weltquests"))
        for _, q in ipairs(world) do push(s, q) end
    end
    if #bonus > 0 then
        local s = section("bonus", L("Bonusziele"))
        for _, q in ipairs(bonus) do push(s, q) end
    end
    local X = ns.QuestTrackerExtras
    if X then
        X.Begin()
        for _, x in ipairs(D.EXTRAS) do
            local entries = o[x.setting] ~= false and x.list(o) or nil
            if entries and #entries > 0 then
                local s = section(x.key, L(x.head))
                for _, q in ipairs(entries) do push(s, q) end
            end
        end
    end
    for _, s in ipairs(sections) do
        for i = s.n + 1, #s.quests do s.quests[i] = nil end
    end
    D.timed = #world > 0
    return sections
end
