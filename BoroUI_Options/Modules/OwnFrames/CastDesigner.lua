local ns = BoroUI_NS
local L = ns.L

-- The stage of the page "Zauberleisten": picking, dragging and changing the parts of the picked bar. The
-- frame around it is the one of all pages with a stage (Options/DesignStage.lua); the bar on it:
-- CastStage.lua, the fields of a part: CastInspector.lua, what holds for the whole bar: CastOptions.lua.
local D = {}
ns.CastDesigner = D
local CL, K = ns.CastLayout, ns.DesignKit

local GRID, SNAP = 2, 3  -- bar px between grid lines; px within which a part snaps to its anchor
local bench, sample
local boxes = {}
local picked, leaf = nil, "player"
local scale = 2
D.ELEMENTS = { { key = "bar", label = "Balken" }, { key = "icon", label = "Zaubersymbol" },
    { key = "name", label = "Zaubername" }, { key = "time", label = "Restzeit" }, { key = "spark", label = "Funke" },
    { key = "shield", label = "Schild „nicht unterbrechbar“" }, { key = "latency", label = "Latenz (nur Spieler)" } }
-- The words the search knows a part by.
D.WORDS = { bar = { "Höhe", "Balkentextur" }, icon = { "Zaubersymbol" }, name = { "Zaubername" }, time = { "Restzeit" },
    spark = { "Funke" }, shield = { "Schild „nicht unterbrechbar“" }, latency = { "Latenz (nur Spieler)" } }
local MOVABLE = { icon = true, name = true, time = true, shield = true }
local TEXT = { name = true, time = true }
-- The design "Plakat" has fixed places for the texts.
local function movable(key) return MOVABLE[key] == true and not (TEXT[key] and CL.Poster()) end

local function lay() return CL.Layout(leaf) end
D.Layout = lay
function D.Leaf() return leaf end
function D.Picked() return picked end
function D.Probe() return D.Stage.state end
local function open() return bench ~= nil and bench.IsOpen() end

local function dragging()
    for _, b in pairs(boxes) do if b.dragging then return true end end
    return false
end

-- The page's rows follow once per frame.
local follow = K.Batch(function() ns.Settings.Follow() end)
-- A value has changed: onto the bars; the stage follows them (the hook below).
function D.Change()
    ns.CastBarModule:Apply()
    follow.Queue()
end
-- fn changes values: one step to undo. merge: steps with the same word are one.
local function change(fn, merge)
    bench.Edit(function()
        fn()
        D.Change()
    end, merge)
end

-- The layout a bar had at the start (ProfileStart.lua): from the base profile, else the default.
function CL.StartLayout(bar)
    local layouts = ns.ProfileStart.Section("ownframes").cast.layouts
    return layouts[bar] or layouts.player or CL.DEFAULT
end
-- The look of this bar (of all, while they share one) back to the start.
function D.Reset()
    change(function()
        local key = CL.LayoutKey(leaf)
        CL.Config().layouts[key] = ns.Copy(CL.StartLayout(key))
    end)
end

-- Another bar was picked in the head of the page.
function D.SetLeaf(k)
    leaf, picked = k, nil
    D.Stage.state = "cast"
    D.Stage.Stop()
    D.Refresh()
end

local draw  -- below
function D.Pick(key)
    if not open() then return end
    if key ~= picked then bench.Picks() end
    picked = key
    draw()
end

local function shownOf(key)
    local e = lay()[key]
    return key == "bar" or (type(e) == "table" and e.show ~= false)
end

D.Shown = shownOf

function D.ToggleShown(key)
    local e = lay()[key]
    if key == "bar" or type(e) ~= "table" then return end
    change(function() e.show = not shownOf(key) end)
end
-- "Ausblenden" at the part and the key Delete.
function D.Remove(key)
    if key == "bar" or not shownOf(key) then return end
    picked = nil
    D.ToggleShown(key)
end

-- One step larger (1) or smaller (-1). A size of 0 means automatic: it goes on from what shows now.
local function autoSize(key, l)
    if TEXT[key] then return CL.TextSize(l[key], l.height) end
    if key == "spark" then return l.height + 4 end
    local icon = l.icon.size > 0 and l.icon.size or (CL.Height(l))
    if key == "icon" then return icon end
    return (l.shield.on == "icon" and l.icon.show and icon or l.height) + 6
end
local STEP = { bar = { "height", 4, 60 }, icon = { "size", 8, 80 }, name = { "size", 6, 30 }, time = { "size", 6, 30 },
    spark = { "h", 4, 80 }, shield = { "size", 8, 80 } }
function D.Step(dir, merge)
    local s = STEP[picked]
    if not s then return end
    local l = lay()
    local e = picked == "bar" and l or l[picked]
    local now = (e[s[1]] or 0) > 0 and e[s[1]] or autoSize(picked, l)
    local v = math.max(s[2], math.min(s[3], now + dir))
    if v == now then return end
    change(function() e[s[1]] = v end, merge)
end

-- Snaps an offset to the anchor or the grid.
local function snap(v) return K.SnapOffset(v, bench.snapOn, bench.gridOn, SNAP, GRID) end

-- A dropped part: texts and shield take the nearest anchor, the icon the nearer side.
function D.Drop(key)
    local b, e = boxes[key], lay()[key]
    if not (b and type(e) == "table" and movable(key)) then return false end
    local br = K.Rect(b)
    if key == "icon" then
        local cr = K.Rect(sample)
        if not (br and cr) then return false end
        e.side = br.cx < cr.cx and "left" or "right"
        e.x = snap(math.floor((e.side == "left" and (br.l - cr.l) or (br.r - cr.r)) + 0.5))
        e.y = snap(math.floor(br.cy - cr.cy + 0.5))
        return true
    end
    local rr = K.Rect((key == "shield" and e.on == "icon" and lay().icon.show) and sample.icon or sample.bar)
    if not (br and rr) then return false end
    local x, y
    e.point, x, y = K.NearestAnchor(br, rr)
    e.x, e.y = snap(x), snap(y)
    return true
end

-- Arrow keys: the picked part 1 px (Shift: 10 px).
function D.Nudge(dx, dy)
    if not (open() and picked and movable(picked)) or dragging() then return false end
    local e = lay()[picked]
    change(function() e.x, e.y = (e.x or 0) + dx, (e.y or 0) + dy end)
    return true
end

-- Aligns the picked text or shield on its reference: left, centre, right; top, middle, bottom.
function D.Align(where)
    if not (picked and movable(picked) and picked ~= "icon") then return end
    change(function() K.AlignPoint(lay()[picked], where) end)
end

-- Drawing ------------------------------------------------------------------------------------------
local function ownerFrame()
    local OF = ns.OwnFramesModule
    return OF and OF.GetFrame and OF.GetFrame(leaf == "boss" and "boss1" or leaf)
end

local function drawGrid()
    local l, t = sample:GetLeft(), sample:GetTop()
    bench.grid:Draw(bench.gridOn, l and l * scale, t and t * scale, K.GridPx(GRID, scale))
end

-- A switched-off part stands there faintly while it is picked or under the pointer.
local function ghost()
    local key = bench.HoverKey() or picked
    return key and not shownOf(key) and key or nil
end
local function paintSample(w)
    D.Stage.Draw(lay(), w or CL.Width(leaf, ownerFrame()), leaf == "player", ghost(), picked)
end

draw = function()
    local l, w = lay(), CL.Width(leaf, ownerFrame())
    -- Everything around the bar's middle has room: a high symbol, texts moved off the bar.
    local off = math.max(math.abs(l.name.y or 0), math.abs(l.time.y or 0), math.abs(l.icon.y or 0))
    local high = math.max(20, (CL.Height(l)), l.icon.show and l.icon.size or 0) + 2 * off
    scale = math.max(0.5, math.min(3, bench.roomW / w, bench.roomH / high))
    sample:SetScale(scale)
    sample:SetWidth(w)
    paintSample(w)
    for key, b in pairs(boxes) do
        if not b.dragging then
            if TEXT[key] then
                K.HugText(b, sample[key])
            else
                b:ClearAllPoints()
                b:SetAllPoints(sample[key])
            end
        end
        -- The shield covers the symbol: its box is there only while the shield shows.
        b:SetShown((key ~= "latency" or leaf == "player") and (key ~= "shield" or picked == key or D.Probe() == "locked"))
    end
    drawGrid()
    bench.Refresh(scale)
end
-- While a part is dragged it hangs on its box: a new drawing would tear it off.
function D.Refresh() if open() and not dragging() then draw() end end
-- The page's rows, undo or another profile changed something: the stage follows.
hooksecurefunc(ns.CastBarModule, "Apply", D.Refresh)
function D.Hover(key, on)
    local before = ghost()
    bench.Hover(key, on)
    if ghost() ~= before then paintSample() end
end

-- The stage in the page ----------------------------------------------------------------------------
local function tools(key)
    local e = lay()[key]
    return { text = TEXT[key], step = STEP[key] ~= nil, hide = key ~= "bar",
        aligned = movable(key) and key ~= "icon" and function(where) return K.OnSide(e.point, where) end or nil }
end

-- Why the bar does not show like this in the game, or nil.
local function offReason()
    if not ns.ModulesPage.FeatureOn("CastBar") then return "BoroUIs Zauberleisten sind aus. Der Schalter steht oben neben dem Titel." end
    if not CL.Config()[leaf] then return "Diese Zauberleiste ist ausgeschaltet." end
    if CL.PlaceChoice(leaf) == "veil" then return "Platz „Im Fenster“: Höhe und Plätze der Teile gelten dort nicht." end
end

local function build()
    sample = D.Stage.Build(bench.canvas, bench.mid)
    local over = CreateFrame("Frame", nil, sample)
    over:SetAllPoints(sample)
    over:SetFrameLevel(sample.top:GetFrameLevel() + 5)
    -- What lies over what: the whole bar at the bottom, small parts on top.
    for i, key in ipairs({ "bar", "latency", "time", "name", "spark", "icon", "shield" }) do
        local b = bench.Box(key, over, function() return sample[key] end, MOVABLE[key] and function(_, moved)
            if moved and movable(key) then change(function() D.Drop(key) end) else draw() end
        end or nil)
        b:SetFrameLevel(over:GetFrameLevel() + i * 2)
        boxes[key] = b
    end
    D.Inspector.Build(bench)
end

-- f: the page (Options/CastPage.lua).
function D.StageFor(f)
    local function get(axis) return function() return picked and movable(picked) and lay()[picked][axis] or 0 end end
    local function set(axis) return function(v) if picked and movable(picked) then lay()[picked][axis] = v end end end
    bench = K.Stage(f, D, { whole = "Ganze Leiste", parts = D.ELEMENTS, build = build,
        on = function() return f.area ~= "general" end,  -- "Für alle" has a picture of its own
        states = D.Stage.STATES, stateW = 150, state = D.Probe, setState = D.Stage.Set,
        shown = shownOf, tools = tools, gridDraw = drawGrid, movable = movable, fields = function() D.Inspector.Refresh() end,
        left = function()
            D.Stage.state, picked = "cast", nil
            D.Stage.Stop()
        end,
        hint = function()
            local off = offReason()
            return off or "Klick zeigt nur die Werte des Teils · Ziehen verschiebt · Mausrad ändert die Größe", off ~= nil
        end,
        posHint = function(key)
            return TEXT[key] and "Designs „Plakat 1“ und „Plakat 2“: Zaubername und Restzeit haben feste Plätze. Größe, Schrift und Farbe gelten auch hier."
                or key and "Dieses Teil liegt fest; seine Werte stehen rechts."
                or "Ein Teil im Bild oder in der Liste wählen; dann hier genau setzen und ausrichten."
        end,
        -- A search hit of a part, while "Für alle" is open: to the bar before it.
        reveal = function() if f.area == "general" then f.SetArea(leaf) end end,
        pos = { getX = get("x"), setX = set("x"), getY = get("y"), setY = set("y"), xMin = -300, xMax = 300,
            yMin = -100, yMax = 100, onChange = D.Change } })
    D.bench = bench
    return bench
end

-- Opens the page with a bar, and with a part picked if one is named.
function D.Open(key, part)
    if ns.SettingsWindow.IsSmall() then ns.SettingsWindow.SetSmall(false) end
    ns.Settings:Open("castbars", key and CL.Norm(key) or leaf)
    D.Pick(part)
end

function D._state() return bench.win, boxes, sample end  -- tests
