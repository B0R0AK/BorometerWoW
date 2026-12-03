local _, ns = ...

-- Questie's Journey window ("My Journey": history, quests by zone, by faction, search; wish
-- 02.12.2026 with a frame stack: an unnamed frame in FULLSCREEN_DIALOG, AceGUI's dialog border).
-- Read from Questie 12.16.0 (Modules/Journey/QuestieJourney.lua, QuestieJourneyPrivates.lua;
-- structure only, nothing taken over):
--   * The window is an AceGUI "Frame" container. Questie builds it once when it starts, keeps
--     the widget in the global QuestieJourneyFrame for the whole session and only shows and
--     hides it; it is never released. That global is the way in: nothing is looked up in AceGUI.
--   * Its children: a TabGroup with four tabs and the button "Questie Options". A tab change
--     releases everything under the TabGroup and builds the tab again (one of them spread over
--     several frames), a click in a tree does the same with the right half.
--   * The AceGUI copy that draws it is whichever addon brought the newest one, and the widgets
--     come from a pool all addons share (Skins/AceWidgets.lua).
-- What BoroUI does: while the window is open, AceWidgets walks the widgets Questie holds under
-- this one window and gives them BoroUI's picture; what Questie releases loses it on the next
-- walk, and when the window closes everything is taken back, the window itself included. So a
-- widget only ever carries BoroUI's picture while it sits in this window.
-- Painted when the window opens, after mouse presses and releases, and four times a second while
-- it is open (a tab built over several frames, a search sent with Enter). Closed, nothing runs.
-- Left to Questie: its coloured texts in the lists, check boxes, the dropdowns' boxes, the note
-- window, map pins, tooltips.
local Skin = ns.Skin
local A = ns.AceWidgets
local CS = ns.CharacterSkin
local PS = ns.PanelSkin
local isWidget = Skin.IsWidget

local QJ = ns.Perf.Tag({}, "Skins")
ns.QuestieJourneySkin = QJ
QJ.KEY, QJ.ADDON, QJ.GLOBAL = "QuestieJourney", "Questie", "QuestieJourneyFrame"

local state = {}

-- Still the widget Questie holds, and still a window?
local function valid()
    local win = state.win
    if not win then return false end
    local root = win.root
    if rawget(_G, QJ.GLOBAL) ~= root or root.type ~= "Frame" then return false end
    local f = root.frame
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end

function QJ.Paint()
    if not valid() then
        if state.win then A.Strip(state.win) end
        return
    end
    A.Paint(state.win)
end

local task
local function stop()
    if task then ns.Scheduler:Cancel(task) task = nil end
    ns.Events:UnregisterAll(QJ)
end
local function tick()
    local w = state.watcher
    if not (w and w.open) then return stop() end
    w.Refresh()
end
QJ.Tick = tick  -- tests

local function open()
    state.watcher.Open()
    if task then return end
    local label = "Skin:" .. QJ.KEY
    task = ns.Scheduler:Every(0.25, function() ns.Debug.Guard(label, tick) end, QJ)
    -- A tab change happens inside the click: where the client sends the mouse release after it,
    -- the new tab is painted in the same frame (the watcher paints one frame later).
    ns.Events:Register("GLOBAL_MOUSE_UP", QJ, function() state.watcher.Refresh() end)
end
local function close()
    state.watcher.Close()
    stop()
    A.Strip(state.win)
end

-- `root`: the AceGUI widget in Questie's global (a table, not a frame).
function QJ.Adopt(root)
    if state.win or type(root) ~= "table" or root.type ~= "Frame" or not isWidget(root.frame) then return end
    local f = root.frame
    if type(f.IsForbidden) == "function" and f:IsForbidden() then return end
    state.win = A.Window(root, QJ.KEY)
    state.watcher = PS.Watcher(QJ.KEY, QJ.Paint)
    CS.Probe(f, open, close)
    if type(f.IsShown) == "function" and f:IsShown() then open() end
end
function QJ.State() return state end  -- tests
function QJ.IsOn() return QJ.on == true end

Skin:Register(QJ.KEY, QJ.ADDON, function()
    QJ.on = true
    Skin.Await(QJ.GLOBAL, QJ.Adopt)
end)
