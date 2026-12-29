local ns = BoroUI_NS
local L = ns.L

-- Cast bar designer: the layout it edits, picking, dragging, undo and redo. The window is the
-- workbench of all designers (Options/DesignBench.lua); the bar on it: CastStage.lua, the fields:
-- CastInspector.lua.
local D = {}
ns.CastDesigner = D
if ns.CastBarModule then ns.CastBarModule.Designer = D end
local CL, K = ns.CastLayout, ns.DesignKit
local Theme = ns.Theme

local HEIGHT = 440       -- of the stage
local GRID, SNAP = 2, 3  -- bar px between grid lines; px within which a part snaps to its anchor
local bench, win, sample, over, shared
local boxes = {}
local picked, leaf = nil, "player"
local scale = 2
D.ELEMENTS = { { key = "bar", label = "Balken" }, { key = "icon", label = "Zaubersymbol" },
    { key = "name", label = "Zaubername" }, { key = "time", label = "Restzeit" }, { key = "spark", label = "Funke" },
    { key = "shield", label = "Schild „nicht unterbrechbar“" }, { key = "latency", label = "Latenz (nur Spieler)" } }
local LABEL = { bar = "Balken", icon = "Zaubersymbol", name = "Zaubername", time = "Restzeit", spark = "Funke",
    shield = "Schild", latency = "Latenz" }
local MOVABLE = { icon = true, name = true, time = true, shield = true }
local TEXT = { name = true, time = true }
-- The design "Plakat" has fixed places for the texts.
local function movable(key) return MOVABLE[key] == true and not (TEXT[key] and CL.Poster()) end

local function lay() return CL.Layout(leaf) end
D.Layout = lay
function D.Leaf() return leaf end
function D.Picked() return picked end
function D.Probe() return D.Stage.state end
local function open() return win ~= nil and win:IsShown() end

-- History: copies of the edited layout, per layout key.
local function restore(s) CL.Config().layouts[CL.LayoutKey(leaf)] = CL.Copy(s) end
local history = K.History(function() return CL.Copy(lay()) end, restore, CL.Copy)
local function resetHistory() history:Reset(CL.LayoutKey(leaf)) end

local draw  -- below

-- Every change: into the history, onto the bars, into the sample. merge: steps with the same key
-- are one undo step.
local function apply(fromHistory, merge)
    if not fromHistory then
        if history.key ~= CL.LayoutKey(leaf) or not history.last then resetHistory() end
        history:Record(merge)
    end
    if ns.CastBarModule then ns.CastBarModule:Apply() end
    if open() then draw() end
end
function D.Change() apply() end

function D.Undo()
    if history.key ~= CL.LayoutKey(leaf) then resetHistory() return end
    if history:Undo() then apply(true) end
end
function D.Redo()
    if history.key ~= CL.LayoutKey(leaf) then return end
    if history:Redo() then apply(true) end
end

function D.Reset()
    CL.Config().layouts[CL.LayoutKey(leaf)] = CL.Default(false)
    apply()
end

function D.SetLeaf(k)
    leaf, picked = k, nil
    D.Stage.state = "cast"
    D.Stage.Stop()
    resetHistory()
    if open() then draw() end
end
-- Shows a state of the bar; nothing is stored.
function D.SetProbe(v) if v ~= D.Stage.state then D.Stage.Set(v) end end

function D.Pick(key)
    if key ~= picked then history.merge = nil end
    picked = key
    if open() then draw() end
end

local function shownOf(key)
    local e = lay()[key]
    return key == "bar" or (type(e) == "table" and e.show ~= false)
end

function D.ToggleShown(key)
    local e = lay()[key]
    if key == "bar" or type(e) ~= "table" then return end
    e.show = not shownOf(key)
    apply()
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
    e[s[1]] = v
    apply(false, merge)
end

-- Snaps an offset to the anchor or the grid.
local function snap(v) return K.SnapOffset(v, not bench or bench.snapOn, not bench or bench.gridOn, SNAP, GRID) end
D.Snap = snap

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
    if not (picked and movable(picked)) or not open() then return false end
    local e = lay()[picked]
    e.x, e.y = (e.x or 0) + dx, (e.y or 0) + dy
    apply()
    return true
end

-- Aligns the picked text or shield on its reference: left, centre, right; top, middle, bottom.
function D.Align(where)
    if not (picked and movable(picked) and picked ~= "icon") then return end
    K.AlignPoint(lay()[picked], where)
    apply()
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
    local p = CL.Place(leaf)
    local veil = p.mode ~= "free" and p.side == "veil"
    bench.note:SetShown(veil or CL.Poster())
    bench.note:SetText(L(veil and "Diese Leiste läuft gerade im Einheitenfenster (Lichtkante). Was du hier an Höhe und Plätzen einstellst, gilt, sobald sie darunter, darüber oder frei steht."
        or "Designs „Plakat 1“ und „Plakat 2“: Zaubername und Restzeit haben feste Plätze. Größe, Schrift und Farbe gelten auch hier."))
    shared:Refresh()
    bench.Refresh(scale)
    if D.Inspector then D.Inspector.Refresh() end
end
function D.Refresh() if open() then draw() end end
function D.Hover(key, on)
    local before = ghost()
    bench.Hover(key, on)
    if ghost() ~= before then paintSample() end
end

-- Window -------------------------------------------------------------------------------------------
local function tools(key)
    local e = lay()[key]
    return { text = TEXT[key], step = STEP[key] ~= nil, hide = key ~= "bar",
        aligned = movable(key) and key ~= "icon" and function(where) return K.OnSide(e.point, where) end or nil }
end

local function build()
    local UI = ns.UI
    local function get(axis) return function() return picked and movable(picked) and lay()[picked][axis] or 0 end end
    local function set(axis) return function(v) if picked and movable(picked) then lay()[picked][axis] = v end end end
    local pills = {}
    for i, k in ipairs(CL.KEYS) do pills[i] = { k, CL.LABELS[k] } end
    bench = K.Bench(D, { title = "Zauberleisten-Designer", height = HEIGHT, parts = D.ELEMENTS, fixed = { bar = true },
        hint = "Teil ziehen · Mausrad ändert seine Größe · Pfeiltasten: 1 px",
        pills = pills, choose = D.SetLeaf, current = D.Leaf,
        states = D.Stage.STATES, stateW = 150, state = D.Probe, setState = D.Stage.Set,
        shown = shownOf, tools = tools, history = history, gridDraw = drawGrid,
        titleOf = function(key) return key and LABEL[key] or CL.LABELS[leaf] end,
        movable = movable,
        posHint = function(key)
            return key and "Dieses Element liegt fest; seine Werte stehen rechts."
                or "Ein Element in der Liste oder der Vorschau wählen; dann hier genau setzen und ausrichten."
        end,
        pos = { getX = get("x"), setX = set("x"), getY = get("y"), setY = set("y"), xMin = -300, xMax = 300,
            yMin = -100, yMax = 100, onChange = D.Change } })
    win = bench.win
    D.win, D.canvas, D.bench = win, bench.canvas, bench
    local reset = UI.Button(win, "Zurücksetzen", 104, function() D.Reset() end)
    reset:SetPoint("RIGHT", bench.undo, "LEFT", -10, 0)
    shared = UI.Check(win, 200, "Alle wie die des Spielers", function() return CL.Config().shared ~= false end,
        function(v) CL.Config().shared = v end, function() D.SetLeaf(leaf) apply(true) end)
    shared:SetPoint("LEFT", bench.pills[#bench.pills], "RIGHT", 14, 0)
    -- The place "Lichtkante" has a look of its own, which this window does not set.
    local note = Theme:Text(bench.canvas, nil, Theme.color.dim, "hint")
    note:SetPoint("BOTTOMLEFT", 14, 30)
    note:SetWidth(bench.canvasW - 28)
    note:SetJustifyH("LEFT")
    bench.note = note

    sample = D.Stage.Build(bench.canvas, bench.mid)
    over = CreateFrame("Frame", nil, sample)
    over:SetAllPoints(sample)
    over:SetFrameLevel(sample.top:GetFrameLevel() + 5)
    -- What lies over what: the whole bar at the bottom, small parts on top.
    for i, key in ipairs({ "bar", "latency", "time", "name", "spark", "icon", "shield" }) do
        local b = bench.Box(key, over, function() return sample[key] end, MOVABLE[key] and function(_, moved)
            if moved and D.Drop(key) then apply() else draw() end
        end or nil)
        b:SetFrameLevel(over:GetFrameLevel() + i * 2)
        boxes[key] = b
    end
    if D.Inspector then D.Inspector.Build(bench) end
    win:HookScript("OnShow", function()
        resetHistory()
        draw()
    end)
    win:HookScript("OnHide", function()
        D.Stage.state = "cast"
        D.Stage.Stop()
    end)
end

function D.Open(key)
    if not win then build() end
    if key then leaf, picked = CL.Norm(key), nil end
    win:ClearAllPoints()
    win:SetPoint("CENTER")
    win:Show()
    win:Raise()
    draw()
end

function D._state() return win, boxes, sample end  -- tests
