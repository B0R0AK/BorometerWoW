local _, ns = ...
local L = ns.L

-- Clicks and tooltip of the quest rows and the pop-up hints of BoroUI's quest tracker (the rows
-- are drawn by Rows.lua and Heads.lua). Left: open the quest (an auto-complete quest that is done
-- is handed in, like in Blizzard's tracker), Shift+left: the arrow follows it, or the quest's link
-- goes into an open chat input, right: a menu.
local R = ns.QuestTrackerRows
local Data = ns.QuestTrackerData
local C = ns.Theme.color

-- Kinds of entries that are no quest (achievement, recipe, collection, activity, scenario): their
-- files register { click = fn(row, button), menu = fn(root, row) or nil, hint = text } here.
R.kinds = R.kinds or {}

local function isTask(self) return self.kind == "world" or self.kind == "bonus" end

local function superTrack(id)
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then C_SuperTrack.SetSuperTrackedQuestID(id) end
end

local function canUntrack(self)
    if self.kind == "world" then
        return C_QuestLog.RemoveWorldQuestWatch ~= nil and C_QuestLog.GetQuestWatchType ~= nil
            and C_QuestLog.GetQuestWatchType(self.questID) ~= nil
    end
    if self.kind ~= "quest" or not C_QuestLog.RemoveQuestWatch then return false end
    -- Blizzard's QuestUtil.CanRemoveQuestWatch: not in the new player experience.
    return not (C_PlayerInfo and C_PlayerInfo.IsPlayerNPERestricted and C_PlayerInfo.IsPlayerNPERestricted() == true)
end

local function untrack(self)
    if not canUntrack(self) then return end
    if self.kind == "world" then
        C_QuestLog.RemoveWorldQuestWatch(self.questID)
    else
        C_QuestLog.RemoveQuestWatch(self.questID)
    end
end

local function openMap(id)
    if type(QuestMapFrame_OpenToQuestDetails) == "function" then
        QuestMapFrame_OpenToQuestDetails(id)
    elseif type(ToggleQuestLog) == "function" then
        ToggleQuestLog()
    end
end

local function canShare(id)
    return C_QuestLog.IsPushableQuest ~= nil and C_QuestLog.IsPushableQuest(id) == true
        and type(IsInGroup) == "function" and IsInGroup() == true
end

-- The right-click menu (Blizzard's menu system, MenuUtil.CreateContextMenu, in Retail and Forever).
-- No "Abbrechen": abandoning runs through Blizzard's confirmation dialog (StaticPopup), and a dialog
-- opened from addon code is tainted; the quest log (one entry above) has the button.
-- No "Gruppe suchen" either (Paket 3, point 7): LFGListUtil_FindQuestGroup writes into Blizzard's
-- LFGListFrame (search panel, auto-create mode) and Blizzard's own code sends insecure callers to a
-- confirmation popup (issecure check in LFGListFrame_CheckPendingQuestIDSearch); from addon code
-- the group finder's state would carry taint into its protected listing calls.
function R.Menu(self)
    local MU = rawget(_G, "MenuUtil")
    if not (type(MU) == "table" and type(MU.CreateContextMenu) == "function") then return false end
    local id, kind = self.questID, self.kind
    local row = self
    local k = R.kinds[kind]
    if k and not k.menu then return false end
    MU.CreateContextMenu(self, function(_, root)
        root:CreateTitle(row.title:GetText() or "")
        if k then
            k.menu(root, row)
            return
        end
        local followed = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID() == id
        if followed then
            root:CreateButton(L("Pfeil lösen"), function() superTrack(0) end)
        else
            root:CreateButton(L("Pfeil folgt dieser Quest"), function() superTrack(id) end)
        end
        if kind == "quest" then
            local QU = rawget(_G, "QuestUtil")
            if type(QU) == "table" and type(QU.OpenQuestDetails) == "function" then
                root:CreateButton(L("Im Questlog zeigen"), function() QU.OpenQuestDetails(id) end)
            end
            root:CreateButton(L("Auf der Karte zeigen"), function() openMap(id) end)
            if canShare(id) then
                root:CreateButton(L("Teilen"), function()
                    if type(QU) == "table" and type(QU.ShareQuest) == "function" then
                        QU.ShareQuest(id)
                    elseif type(QuestLogPushQuest) == "function" then
                        QuestLogPushQuest(C_QuestLog.GetLogIndexForQuestID(id))
                    end
                end)
            end
        end
        if canUntrack(row) then
            root:CreateButton(L("Nicht mehr verfolgen"), function() untrack(row) end)
        end
    end)
    return true
end

-- Shift+click with an open chat input: the quest's link goes into it (ChatFrameUtil, as Blizzard's
-- tracker does); without one Shift+click stays "the arrow follows the quest".
local function chatLink(id)
    local CU = rawget(_G, "ChatFrameUtil")
    if not (type(CU) == "table" and type(CU.GetActiveWindow) == "function" and type(CU.InsertLink) == "function") then
        return false
    end
    if not CU.GetActiveWindow() or type(GetQuestLink) ~= "function" then return false end
    local link = GetQuestLink(id)
    if type(link) ~= "string" then return false end
    CU.InsertLink(link)
    return true
end

function R.onClick(self, button)
    local id = self.questID
    if not id then return end
    local k = R.kinds[self.kind]
    if button == "RightButton" then
        R.Menu(self)
    elseif k then
        if k.click then k.click(self, button) end
    elseif IsShiftKeyDown() then
        if not chatLink(id) then superTrack(id) end
    elseif isTask(self) then
        -- World quests and bonus objectives have no page in the quest log: the arrow follows them.
        superTrack(id)
    elseif self.auto and type(ShowQuestComplete) == "function" then
        Data.DropPopup(id)
        ShowQuestComplete(id)
    else
        openMap(id)
    end
end

function R.onEnter(self)
    local c = C.tint
    self.wash:SetVertexColor(c[1], c[2], c[3], c[4])
    self.wash:Show()
    R.tipRow = self
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(self.title:GetText() or "", 1, 1, 1, 1, true)
    -- Shortened lines (setting "Lange Zeilen: kürzen") show in full here.
    local k = R.kinds[self.kind]
    local list = k and self.objList or (not k and self.trimmed and self.questID and C_QuestLog.GetQuestObjectives
        and C_QuestLog.GetQuestObjectives(self.questID))
    if self.trimmed and list then
        local ink = C.inkSoft
        for _, obj in ipairs(list) do
            if type(obj.text) == "string" and ns.IsPlain(obj.text) and obj.text ~= "" then
                GameTooltip:AddLine(obj.text, ink[1], ink[2], ink[3], true)
            end
        end
    end
    if not k and R.AddRewards then R.AddRewards(self) end  -- Rewards.lua
    if k then
        if k.hint then GameTooltip:AddLine(L(k.hint), 0.8, 0.8, 0.8, true) end
    elseif isTask(self) then
        GameTooltip:AddLine(L("Klick: Pfeil folgt dem Ziel · Rechtsklick: Menü"), 0.8, 0.8, 0.8, true)
    else
        GameTooltip:AddLine(self.auto and L("Klick: Quest abgeben · Umschalt+Klick: Pfeil folgt ihr · Rechtsklick: Menü")
            or L("Klick: Quest öffnen · Umschalt+Klick: Pfeil folgt ihr · Rechtsklick: Menü"), 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine(L("Umschalt+Klick bei offener Chat-Eingabe: Quest-Link in den Chat"), 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine(L("Klick auf die Stufe: einklappen"), 0.8, 0.8, 0.8, true)
    end
    GameTooltip:Show()
end

function R.onLeave(self)
    R.tipRow = nil
    R.Rest(self)
    GameTooltip:Hide()
end

-- A pop-up hint: the quest's offer or its completion window, then the hint is gone.
function R.onPopupClick(self)
    local id = self.questID
    if not id then return end
    Data.DropPopup(id)
    if self.offer then
        if type(ShowQuestOffer) == "function" then ShowQuestOffer(id) end
    elseif type(ShowQuestComplete) == "function" then
        ShowQuestComplete(id)
    end
    if R.onChange then R.onChange() end
end
