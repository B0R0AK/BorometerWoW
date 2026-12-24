local _, ns = ...

-- The quest dialog at the NPC: accept, progress, turn in and the list of an NPC with several quests.
-- The quest text and the rewards are the same frames as in the quest log (Skins/QuestLogDetails.lua).
-- No hook, no script and no field on Blizzard's frames.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin
local QL = ns.QuestLogSkin

local QD = {}
ns.QuestDialogSkin = QD

local function global(name) return rawget(_G, name) end
local function shown(f) return isWidget(f) and f:IsShown() and true or false end

-- { scroll frame, the one hot button, the quiet button }
local PAGES = {
    { "QuestDetailScrollFrame", "QuestFrameAcceptButton", "QuestFrameDeclineButton" },
    { "QuestProgressScrollFrame", "QuestFrameCompleteButton", "QuestFrameGoodbyeButton" },
    { "QuestRewardScrollFrame", "QuestFrameCompleteQuestButton" },
    { "QuestGreetingScrollFrame", nil, "QuestFrameGreetingGoodbyeButton" },
}

-- A section head: ash over a hairline. The line belongs to `owner`, so it goes with its page.
local lines = setmetatable({}, { __mode = "k" })
local waiting = false
local function look()
    waiting = false
    QD.watch.Later()
end
local function head(owner, fs)
    if not isWidget(owner) or not isWidget(fs) then return end
    if QL.Dark() then QL.Ink(fs, C.dimmer) end
    local line = lines[fs]
    if not line then
        line = Theme:Hairline(owner, fs, "bottom", C.hairStrong)
        lines[fs] = line
    end
    local hidden = shown(fs) and fs:GetAlpha() == 0
    line:SetShown(shown(fs) and not hidden)
    -- Blizzard fades the head in after the quest text is written out and tells nobody: look again.
    if hidden and not waiting then
        waiting = true
        C_Timer.After(0.5, look)
    end
end
function QD.LineOf(fs) return lines[fs] end  -- tests

-- An item to hand in: the box of the rewards, the name in its quality colour, "3/5" in gold.
local function required(b)
    if not shown(b) then return end
    QL.Box(b)
    if b.objectType ~= "item" then
        QL.Ink(b.Count, C.gold)
        return
    end
    local _, _, need, quality, _, item = GetQuestItemInfo("required", b:GetID())
    if not (ns.IsPlain(need) and ns.IsPlain(quality) and ns.IsPlain(item)) then return end
    local c = quality and quality > 1 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if isWidget(b.Name) then b.Name:SetTextColor(c and c.r or C.text[1], c and c.g or C.text[2], c and c.b or C.text[3]) end
    local have = item and C_Item.GetItemCount(item)
    if not need or not have or not ns.IsPlain(have) or not isWidget(b.Count) then return end
    b.Count:SetText(("%d/%d"):format(math.min(have, need), need))
    QL.Ink(b.Count, C.gold)
    b.Count:Show()
end

local function progress()
    if QL.Dark() then
        QL.Ink(global("QuestProgressTitleText"), C.text)
        QL.Ink(global("QuestProgressText"), C.text)
        QL.Ink(global("QuestProgressRequiredMoneyText"), C.inkSoft)
    end
    PS.GoldNumber(global("QuestProgressRequiredMoneyFrame"))
    head(global("QuestProgressScrollChildFrame"), global("QuestProgressRequiredItemsText"))
    for i = 1, MAX_REQUIRED_ITEMS or 6 do required(global("QuestProgressItem" .. i)) end
end

-- The list: rows as in the gossip window. A quest that is not finished yet stands back in smoke.
local function greeting(panel)
    local child, dark = global("QuestGreetingScrollChildFrame"), QL.Dark()
    if dark then
        QL.Ink(global("GreetingText"), C.text)
        Skin.Hide(global("QuestGreetingFrameHorizontalBreak"))
    end
    head(child, global("CurrentQuestsText"))
    head(child, global("AvailableQuestsText"))
    for _, b in ipairs(Parts.Children(panel)) do
        ns.GossipSkin.Row(b)
        if dark and ns.GossipSkin.RowKnown(b) and shown(b) then
            local open = b.isActive == 1 and not select(2, GetActiveTitle(b:GetID()))
            QL.Ink(b:GetFontString(), open and C.dim or C.text)
        end
    end
end

function QD.Paint()
    local win = global("QuestFrame")
    if not isWidget(win) then return end
    CS.Window(win, "QuestFrame")
    if PS.Once(win) then CS.Strip(win) end  -- the portrait, as in the gossip window
    if Skin.HideQuestBackgrounds then Skin.HideQuestBackgrounds(win) end
    for _, page in ipairs(PAGES) do
        local scroll, hot = global(page[1]), page[2] and global(page[2])
        if isWidget(scroll) then Parts.ScrollBar(scroll.ScrollBar) end
        if CS.Free(hot) then Parts.Button(hot, true) end
        if page[3] then CS.Button(global(page[3])) end
    end
    if shown(global("QuestFrameDetailPanel")) or shown(global("QuestFrameRewardPanel")) then
        QL.Info()
        if shown(global("QuestFrameDetailPanel")) then
            head(global("QuestDetailScrollChildFrame"), global("QuestInfoObjectivesHeader"))
        end
        local rewards = global("QuestInfoRewardsFrame")
        head(rewards, isWidget(rewards) and rewards.Header)
    end
    if shown(global("QuestFrameProgressPanel")) then progress() end
    if shown(global("QuestFrameGreetingPanel")) then greeting(global("QuestFrameGreetingPanel")) end
    Parts.PaintInks()
end

-- Blizzard fills the page inside these events; the watcher paints once, one frame later.
-- GET_ITEM_INFO_RECEIVED: names and quality of rewards the client had to ask the server for.
QD.watch = PS.Watcher("QuestFrame", function() QD.Paint() end, { "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS",
    "QUEST_COMPLETE", "QUEST_ITEM_UPDATE", "QUEST_LOG_UPDATE", "GET_ITEM_INFO_RECEIVED" })

Skin:Register("QuestFrame", "Blizzard_UIPanels_Game", function()
    local win = global("QuestFrame")
    if not isWidget(win) then return end
    QD.Paint()
    QD.watch.Attach(win)
end)
