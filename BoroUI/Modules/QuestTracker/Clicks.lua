local _, ns = ...
local L = ns.L

-- Clicks and tooltip of the quest rows and the pop-up hints of BoroUI's quest tracker (the rows
-- are drawn by Rows.lua and Heads.lua). Left: open the quest (an auto-complete quest that is done
-- is handed in, like in Blizzard's tracker), Shift+left: the arrow follows it, right: untrack.
local R = ns.QuestTrackerRows
local Data = ns.QuestTrackerData
local C = ns.Theme.color

local function isTask(self) return self.kind == "world" or self.kind == "bonus" end

local function superTrack(id)
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then C_SuperTrack.SetSuperTrackedQuestID(id) end
end

local function untrack(self)
    local id = self.questID
    if self.kind == "world" then
        if C_QuestLog.RemoveWorldQuestWatch then C_QuestLog.RemoveWorldQuestWatch(id) end
    elseif self.kind == "quest" then
        if C_QuestLog.RemoveQuestWatch then C_QuestLog.RemoveQuestWatch(id) end
    end
end

function R.onClick(self, button)
    local id = self.questID
    if not id then return end
    if button == "RightButton" then
        untrack(self)
    elseif IsShiftKeyDown() or isTask(self) then
        -- World quests and bonus objectives have no page in the quest log: the arrow follows them.
        superTrack(id)
    elseif self.auto and type(ShowQuestComplete) == "function" then
        Data.DropPopup(id)
        ShowQuestComplete(id)
    elseif type(QuestMapFrame_OpenToQuestDetails) == "function" then
        QuestMapFrame_OpenToQuestDetails(id)
    elseif type(ToggleQuestLog) == "function" then
        ToggleQuestLog()
    end
end

function R.onEnter(self)
    local c = C.tint
    self.wash:SetVertexColor(c[1], c[2], c[3], c[4])
    self.wash:Show()
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(self.title:GetText() or "", 1, 1, 1, 1, true)
    -- Shortened lines (setting "Lange Zeilen: kürzen") show in full here.
    if self.trimmed and self.questID and C_QuestLog.GetQuestObjectives then
        local ink = C.inkSoft
        for _, obj in ipairs(C_QuestLog.GetQuestObjectives(self.questID) or {}) do
            if type(obj.text) == "string" and obj.text ~= "" then
                GameTooltip:AddLine(obj.text, ink[1], ink[2], ink[3], true)
            end
        end
    end
    if isTask(self) then
        GameTooltip:AddLine(self.kind == "world" and L("Klick: Pfeil folgt ihr · Rechtsklick: nicht mehr verfolgen")
            or L("Klick: Pfeil folgt dem Ziel"), 0.8, 0.8, 0.8, true)
    else
        GameTooltip:AddLine(self.auto and L("Klick: Quest abgeben · Umschalt+Klick: Pfeil folgt ihr · Rechtsklick: nicht mehr verfolgen")
            or L("Klick: Quest öffnen · Umschalt+Klick: Pfeil folgt ihr · Rechtsklick: nicht mehr verfolgen"),
            0.8, 0.8, 0.8, true)
        GameTooltip:AddLine(L("Klick auf die Stufe: einklappen"), 0.8, 0.8, 0.8, true)
    end
    GameTooltip:Show()
end

function R.onLeave(self)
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
