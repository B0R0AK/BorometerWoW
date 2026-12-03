local _, ns = ...

-- The gossip window: card, title band, rows with a wash, BoroUI controls.
-- No hook, no script and no field on Blizzard's frames.
local Skin = ns.Skin
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local GS = {}
ns.GossipSkin = GS

local rows = setmetatable({}, { __mode = "k" })

-- A gossip row: the quest highlight strip becomes the wash.
local function row(f)
    if not isWidget(f) or rows[f] then return end
    if not isWidget(f.Icon) or type(f.GetHighlightTexture) ~= "function" then return end
    rows[f] = true
    Parts.Wash(f:GetHighlightTexture(), 0)
end
GS.Row = row
function GS.RowKnown(f) return rows[f] == true end  -- tests

function GS.Paint()
    local win = rawget(_G, "GossipFrame")
    if not isWidget(win) then return end
    CS.Window(win, "GossipFrame")
    -- Only with the dark quest text; kept in Look.lua's list, so switching it off brings them back.
    if Skin.HideQuestBackgrounds then Skin.HideQuestBackgrounds(win) end
    local panel = win.GreetingPanel
    if isWidget(panel) then
        if PS.Once(panel) then CS.Strip(panel) end  -- the four empty material pieces
        CS.Button(panel.GoodbyeButton)
        Parts.ScrollBar(panel.ScrollBar)
        PS.Rows(panel.ScrollBox, row, "GossipFrame")
    end
    for _, paint in ipairs(GS.painters) do paint(win) end
    Parts.PaintInks()
end
GS.painters = {}  -- further parts in the window (the numbers, Modules/Npc/GossipKeys.lua)

GS.watch = PS.Watcher("GossipFrame", function() GS.Paint() end, { "GOSSIP_SHOW", "QUEST_LOG_UPDATE" })
function GS.IsOn() return GS.on == true end

Skin:Register("GossipFrame", "Blizzard_UIPanels_Game", function()
    local win = rawget(_G, "GossipFrame")
    if not isWidget(win) then return end
    GS.on = true
    GS.Paint()
    GS.watch.Attach(win)
end)
