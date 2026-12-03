local _, ns = ...

-- Questie's Journey window (AceGUI, global QuestieJourneyFrame).
-- While it is open AceWidgets dresses its widgets; closed, everything is taken back.
-- Painted on open, after mouse events and four times a second while open.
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
    -- A tab change happens inside the click: paint on the mouse release too.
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
