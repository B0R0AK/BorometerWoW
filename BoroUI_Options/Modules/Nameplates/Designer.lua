local ns = BoroUI_NS
local L = ns.L

-- Nameplate designer: the settings it edits, picking, dragging, undo and redo. The window is the
-- workbench of all designers (Options/DesignBench.lua); the plate on it is built and painted by the
-- code of the real ones (Modules/Nameplates/Frame.lua) with invented values. Fields: DesignerFields.lua.
local D = {}
ns.NameplateDesigner = D
local N, K, V = ns.Nameplates, ns.DesignKit, ns.NameplatesPreview
local Theme = ns.Theme

local HEIGHT = 440       -- of the stage
local GRID, SNAP = 2, 3  -- plate px between grid lines; px within which a part snaps to its place
local bench, win, plate
local boxes = {}
local picked, state = nil, "normal"
D.ELEMENTS = { { key = "health", label = "Lebensbalken" }, { key = "name", label = "Name" }, { key = "level", label = "Stufe" },
    { key = "percent", label = "Prozent" }, { key = "kind", label = "Elite-Zeichen" }, { key = "mark", label = "Raid-Symbol" },
    { key = "cast", label = "Zauberleiste" } }
D.STATES = { { "normal", "Normal" }, { "target", "Ziel" }, { "cast", "Zaubert" }, { "threat", "Aggro" }, { "elite", "Elite" } }
-- What "larger" and "smaller" change, with its limits (those of the settings page).
D.STEP = { health = { "height", 2, 24 }, name = { "size", 7, 24 }, level = { "size", 6, 20 }, percent = { "size", 8, 40 },
    kind = { "size", 6, 24 }, mark = { "size", 10, 40 }, cast = { "height", 2, 16 } }
D.TEXT = { name = true, level = true, percent = true, kind = true }
local LABEL = {}
for _, e in ipairs(D.ELEMENTS) do LABEL[e.key] = e.label end

function D.Picked() return picked end
function D.State() return state end
-- The settings of the picked part.
function D.Part() return picked and N.Design() and N.Design().parts[picked] end
local function part(key) return N.Design().parts[key] end
local function design() return N.Config().design end
local function open() return win ~= nil and win:IsShown() end

-- BoroStyle writes "Elite" as a word in the level's line: there the sign is no part of its own.
function D.Has(key) return key ~= "kind" or design() ~= "slant" end
local function movable(key) return key ~= nil and key ~= "health" and D.Has(key) end
D.Movable = movable
-- The step's table: the bar's height belongs to the design, all else to the part.
local function holder(key) return key == "health" and N.Design() or part(key) end

local function dragging()
    for _, b in pairs(boxes) do if b.dragging then return true end end
    return false
end

-- History: copies of both designs and of the choice between them.
local function snapshot()
    local o = N.Config()
    return { design = o.design, boro = ns.Copy(o.boro), slant = ns.Copy(o.slant) }
end
local function restore(s)
    local o = N.Config()
    o.design, o.boro, o.slant = s.design, ns.Copy(s.boro), ns.Copy(s.slant)
end
local history = K.History(snapshot, restore)

-- The real plates and the settings page follow once per frame, however many values change.
local applying = false
local push = K.Batch(function()
    applying = true
    ns.Debug.Guard("Nameplates", N.Apply, N)
    applying = false
    ns.Settings.Follow()
end)

local draw  -- below

-- Every change: into the history, onto the plates, onto the stage. merge: steps with the same key
-- are one undo step.
local function change(merge)
    history:Record(merge)
    push.Queue()
    if open() then draw() end
end
function D.Change() change() end

local function walked(ok)
    if not ok then return end
    push.Queue()
    if open() then draw() end
end
function D.Undo() walked(history:Undo()) end
function D.Redo() walked(history:Redo()) end

-- Puts one part back to the design's own place and size.
function D.ResetPart()
    if not picked then return end
    local d, std, p = N.Design(), ns.Config:Defaults("nameplates")[design()], part(picked)
    wipe(p)
    for k, v in pairs(std.parts[picked]) do p[k] = v end
    if picked == "health" then d.width, d.height = std.width, std.height end
    change()
end
-- The whole design; the other one stays as it is.
function D.Reset()
    N.Config()[design()] = ns.Copy(ns.Config:Defaults("nameplates")[design()])
    change()
end

function D.SetDesign(v)
    N.Config().design = v
    change()
end
-- Shows a state of the plate; nothing is stored. The same button again: at rest.
function D.SetState(v)
    state = v ~= state and v or "normal"
    D.Refresh()
end

function D.Pick(key)
    if key ~= picked then history.merge = nil end
    picked = key
    if open() then draw() end
end

local function shownOf(key) return part(key).show ~= false end
function D.ToggleShown(key)
    if not D.Has(key) then return end
    part(key).show = not shownOf(key)
    change()
end
-- "Ausblenden" at the part and the key Delete.
function D.Remove(key)
    if not (D.Has(key) and shownOf(key)) then return end
    picked = nil
    D.ToggleShown(key)
end

-- One step larger (1) or smaller (-1).
function D.Step(dir, merge)
    local s = picked and D.Has(picked) and D.STEP[picked]
    if not s then return end
    local e = holder(picked)
    local v = math.max(s[2], math.min(s[3], e[s[1]] + dir))
    if v == e[s[1]] then return end
    e[s[1]] = v
    change(merge)
end

-- Arrow keys: the picked part 1 px (Shift: 10 px).
function D.Nudge(dx, dy)
    if not (open() and movable(picked)) or dragging() then return false end
    local p = part(picked)
    p.x, p.y = (p.x or 0) + dx, (p.y or 0) + dy
    change()
    return true
end

-- A dropped part keeps its anchor and moves as far as its box was moved. 0 is its place in the design.
local function moved(from, by)
    by = math.floor(by + 0.5)
    if by == 0 then return from or 0 end  -- only the direction that was dragged snaps
    return K.SnapOffset((from or 0) + by, bench.snapOn, bench.gridOn, SNAP, GRID)
end
local function drop(key, b)
    local p = part(key)
    p.x, p.y = moved(p.x, b:GetLeft() - b.downX), moved(p.y, b:GetTop() - b.downY)
end

-- Aligns the picked part on the health bar. A part at its place in the design first gets an anchor
-- of its own where it stands, so only the asked direction moves.
function D.Align(where)
    if not movable(picked) then return end
    local p = part(picked)
    if not p.point then
        local box, bar = K.Rect(boxes[picked]), K.Rect(plate)
        p.point, p.x, p.y = "CENTER", 0, 0
        if box and bar then p.point, p.x, p.y = K.NearestAnchor(box, bar) end
    end
    K.AlignPoint(p, where)
    change()
end

-- Drawing ------------------------------------------------------------------------------------------
local function drawGrid()
    local l, t, scale = plate:GetLeft(), plate:GetTop(), plate:GetScale()
    bench.grid:Draw(bench.gridOn, l and l * scale, t and t * scale, K.GridPx(GRID, scale))
end

-- Picked or under the pointer: such a part shows even if its state is not the chosen one.
local function near(key) return key == picked or key == bench.HoverKey() end

local function paint()
    local elite = state == "elite"
    V.Paint(plate, { name = elite and "Scarlet Commander" or "Scarlet Guard", level = elite and 62 or 60,
        tone = elite and "hard" or "fair", health = 80, mark = 8, target = state == "target", threat = state == "threat",
        kind = (elite or near("kind")) and "elite" or nil, cast = state == "cast" or near("cast") })
    -- A switched-off part that is near stands there faintly.
    for key in pairs(boxes) do
        local ghost = near(key) and D.Has(key) and not shownOf(key)
        if ghost and key == "cast" then
            plate.cast.on = true
            V.Cast(plate)
        elseif ghost then
            plate[key]:Show()
        end
        plate[key]:SetAlpha(ghost and 0.4 or 1)
    end
end

-- How far the plate is enlarged: all parts have room, also the larger plate of the target.
local function zoom(o, d)
    local x, y, p = 0, 0, d.parts
    for _, e in pairs(p) do x, y = math.max(x, math.abs(e.x or 0)), math.max(y, math.abs(e.y or 0)) end
    local over = math.max(p.name.size, p.percent.size * 1.3) + p.mark.size + 8 + y
    return math.max(0.5, math.min(4, bench.roomW / ((d.width + 60 + 2 * x) * o.targetScale),
        bench.roomH / ((d.height + 2 * over) * o.targetScale)))
end

local function note(o)
    if not o.enabled then return "Die Namensplaketten sind aus. Du kannst hier trotzdem gestalten; zu sehen ist es nach dem Einschalten." end
    if state == "target" and not o.target then return "„Ziel hervorheben“ ist auf der Seite „Namensplaketten“ aus." end
    if state == "threat" and not o.threat then return "„Bedrohung zeigen“ ist auf der Seite „Namensplaketten“ aus." end
    return "Die Klickfläche im Spiel bleibt Blizzards und wandert nicht mit."
end

draw = function()
    local o, d = N.Config(), N.Design()
    if not d then return win:Hide() end  -- "Standard" was chosen on the page
    paint()
    -- The plate carries the scale of the real one; only the target's extra size belongs on the stage.
    local scale = zoom(o, d) * plate.zoom / o.scale
    plate:SetScale(scale)
    for key, b in pairs(boxes) do
        if not b.dragging then
            if D.TEXT[key] then
                K.HugText(b, plate[key])
            else
                b:ClearAllPoints()
                b:SetAllPoints(plate[key])
            end
        end
        b:SetShown(key == "health" or plate[key]:IsShown())
    end
    drawGrid()
    bench.note:SetText(L(note(o)))
    for _, r in ipairs(bench.rows) do r.dot:SetShown(D.Has(r.key)) end
    bench.Refresh(scale)
    D.Fields.Refresh()
end
-- While a part is dragged it hangs on its box: a new drawing would tear it off.
function D.Refresh() if open() and not dragging() then draw() end end
function D.Hover(key, on)
    bench.Hover(key, on)
    if key ~= picked then D.Refresh() end
end

-- Changed elsewhere (settings page, its undo, another profile): the stage follows, and the next undo
-- step starts from there.
hooksecurefunc(N, "Apply", function()
    if applying or not open() then return end
    history.last = snapshot()
    D.Refresh()
end)

-- Window -------------------------------------------------------------------------------------------
local function tools(key)
    return { text = D.TEXT[key], aligned = movable(key) and function(where)
        local p = part(key).point
        return p ~= nil and K.OnSide(p, where)
    end or nil }
end

local function build()
    local UI = ns.UI
    local function get(axis) return function() return movable(picked) and part(picked)[axis] or 0 end end
    local function set(axis) return function(v) if movable(picked) then part(picked)[axis] = v end end end
    bench = K.Bench(D, { title = "Plaketten-Designer", height = HEIGHT, parts = D.ELEMENTS, fixed = {},
        hint = "Teil ziehen · Mausrad ändert seine Größe · Pfeiltasten: 1 px",
        pills = { N.DESIGNS[2], N.DESIGNS[3] }, choose = D.SetDesign, current = design,
        states = D.STATES, stateW = 120, state = D.State, setState = D.SetState,
        shown = shownOf, tools = tools, history = history, gridDraw = drawGrid,
        titleOf = function(key) return key and LABEL[key] or "Plakette" end,
        movable = movable,
        posHint = function(key)
            return key and "Dieses Element liegt fest; seine Werte stehen rechts."
                or "Ein Element in der Liste oder der Vorschau wählen; dann hier genau setzen und ausrichten."
        end,
        pos = { getX = get("x"), setX = set("x"), getY = get("y"), setY = set("y"), xMin = -200, xMax = 200,
            yMin = -100, yMax = 100, onChange = D.Change } })
    win = bench.win
    D.win, D.bench = win, bench
    local reset = UI.Button(win, "Design zurücksetzen", 150, D.Reset)
    reset:SetPoint("RIGHT", bench.undo, "LEFT", -10, 0)
    D.reset = reset
    bench.note = Theme:Text(bench.canvas, nil, Theme.color.dim, "hint")
    bench.note:SetPoint("BOTTOMLEFT", 14, 30)
    bench.note:SetWidth(bench.canvasW - 28)
    bench.note:SetJustifyH("LEFT")

    plate = N.New(bench.canvas)
    plate:SetPoint("CENTER", bench.mid, "CENTER", 0, 0)
    local over = CreateFrame("Frame", nil, plate)
    over:SetAllPoints(plate)
    over:SetFrameLevel(plate.over:GetFrameLevel() + 5)
    -- What lies over what: the bars at the bottom, small parts on top.
    for i, key in ipairs({ "health", "cast", "name", "percent", "level", "kind", "mark" }) do
        local b = bench.Box(key, over, function() return plate[key] end, key ~= "health" and function(self, far)
            if far then
                drop(key, self)
                change()
            else
                draw()
            end
        end or nil)
        b:SetFrameLevel(over:GetFrameLevel() + i * 2)
        boxes[key] = b
    end
    D.Fields.Build(bench)
    win:HookScript("OnShow", function() history:Reset() end)
    win:HookScript("OnHide", function()
        state, picked = "normal", nil
        for _, b in pairs(boxes) do
            if b.dragging then b:StopMovingOrSizing() end
            b.dragging = false
        end
    end)
    -- In a fight the game does not let the window decide who gets a key: all go to the game before it starts.
    ns.Events:Register("PLAYER_REGEN_DISABLED", D, function() win:SetPropagateKeyboardInput(true) end)
end

-- Nothing to design on Blizzard's own plates ("Standard").
function D.Open()
    if InCombatLockdown() then
        ns.Debug.Print(L("Der Designer geht nur außerhalb des Kampfes."))
        return false
    end
    if not N.Design() then return false end
    if not win then build() end
    win:ClearAllPoints()
    win:SetPoint("CENTER")
    win:Show()
    win:Raise()
    draw()
    return true
end

function D._state() return win, boxes, plate end  -- tests
