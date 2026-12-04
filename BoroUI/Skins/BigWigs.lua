local _, ns = ...
local L = ns.L

-- BigWigs: its options window in BoroUI's look, and a bar style "BoroUI" through BigWigs' public interface (BigWigsAPI:RegisterBarStyle).
-- Only data: BigWigs itself writes the values into its settings when the player picks the style
-- (Options > Bars > Style), and every value stays adjustable there. BoroUI touches no frame of
-- BigWigs and none of its saved settings.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local BW = ns.Perf.Tag({}, "Skins")
ns.BigWigsSkin = BW
BW.KEY = "BoroUI"
BW.FONT, BW.BAR = "BoroUI Text", "Borometer Glanz"

local function rgba(c, a) return { c[1], c[2], c[3], a or c[4] or 1 } end

-- The style as BigWigs reads it (Plugins/BarStyles.lua lists the fields).
function BW.Style()
    return {
        barDecorationEnabled = true,
        barSpacing = 3,
        barHeight = 20,
        expBarHeight = 26,
        texture = BW.BAR,
        fill = false,
        fontName = BW.FONT,
        fontSizeNormal = 11,
        fontSizeEmphasized = 14,
        fontOutline = "OUTLINE",
        monochrome = false,
        borderName = "None",
        backgroundName = "None",
        icon = true,
        iconPosition = "LEFT",
        detachedIcon = true,
        iconOffset = 3,
        iconZoom = 0.08,
        iconKeepAspectRatio = true,
        alignText = "LEFT",
        textOffsetX = 4,
        alignTime = "RIGHT",
        timeOffsetX = -4,
        -- Amber is the design's fill colour; a bar about to end turns to the warning red.
        barColor = rgba(C.amber, 1),
        barEmphasized = rgba(C.neg, 1),
        barBackground = rgba(C.comb, 0.85),
        GetStyleName = function() return "BoroUI" end,
    }
end

-- Fonts and bar under the names the style uses (LibSharedMedia; BigWigs ships it).
local function media()
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not lsm then return end
    lsm:Register("font", BW.FONT, Theme.bodyBold)
    lsm:Register("font", "BoroUI Anton", Theme.display)
end

-- The options window --------------------------------------------------------------------------
-- An AceGUI window BigWigs keeps to itself; it announces opening and closing with its messages
-- BigWigs_OpenGUI and BigWigs_CloseGUI. While open, AceWidgets dresses its widgets (and takes
-- everything back on close: AceGUI hands the widgets to other addons afterwards).
local A = ns.AceWidgets
local isWidget = Skin.IsWidget
local state = {}
BW.TICK = 0.25

-- BigWigs' window among the frames of UIParent: an AceGUI "Frame" that carries BigWigs' tab group.
local function find(...)
    for i = 1, select("#", ...) do
        local f = (select(i, ...))
        local w = isWidget(f) and f.obj
        if type(w) == "table" and w.type == "Frame" and w.frame == f and type(w.tabs) == "table"
            and w.tabs.type == "TabGroup" and f:IsShown() then
            return w
        end
    end
end
BW._Find = find  -- tests

function BW.Paint()
    if state.win then A.Paint(state.win) end
end

local function close()
    if state.task then ns.Scheduler:Cancel(state.task) state.task = nil end
    ns.Events:UnregisterAll(BW)
    if state.win then A.Strip(state.win) end
    state.win = nil
end

local function paint() ns.Debug.Guard("Skin:BigWigs", BW.Paint) end
local function open()
    close()
    local root = find(UIParent:GetChildren())
    if not root then return end
    state.win = A.Window(root, "BigWigs")
    paint()
    -- AceGUI builds a page inside the click that chose it, and scrolls lazily.
    state.task = ns.Scheduler:Every(BW.TICK, paint, BW)
    ns.Events:Register("GLOBAL_MOUSE_UP", BW, paint)
end
function BW.OnOpen() ns.Debug.Guard("Skin:BigWigs", open) end
function BW.OnClose() ns.Debug.Guard("Skin:BigWigs", close) end
function BW.State() return state end  -- tests

local function watchOptions()
    local loader = rawget(_G, "BigWigsLoader")
    if type(loader) ~= "table" or type(loader.RegisterMessage) ~= "function" then return end
    -- BigWigs' own way for other addons to listen (called with a table of ours as owner).
    loader.RegisterMessage(BW, "BigWigs_OpenGUI", BW.OnOpen)
    loader.RegisterMessage(BW, "BigWigs_CloseGUI", BW.OnClose)
end

Skin:Register("BigWigs", "BigWigs", function()
    ns.Debug.Guard("Skin:BigWigs", watchOptions)
    local api = rawget(_G, "BigWigsAPI")
    if type(api) ~= "table" or type(api.RegisterBarStyle) ~= "function" then
        ns.Debug.Print(L("BigWigs: Schnittstelle für Leistenstile fehlt, Stil übersprungen."))
        return
    end
    if type(api.GetBarStyle) == "function" and api:GetBarStyle(BW.KEY) then return end
    media()
    api:RegisterBarStyle(BW.KEY, BW.Style())
    BW.on = true
end)
