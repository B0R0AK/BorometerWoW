local ns = BoroUI_NS
local L = ns.L

-- The stage of the page "Namensplaketten": picking, dragging and changing the parts of a plate. The frame
-- around it is the one of all pages with a stage (Options/DesignStage.lua); the plate on it is built and
-- painted by the code of the real ones (Modules/Nameplates/Frame.lua) with invented values. Its parts and
-- states: DesignerParts.lua, the fields of a part: DesignerFields.lua, what holds for the plate: Options.lua.
local D = ns.NameplateDesigner
local N, K, V = ns.Nameplates, ns.DesignKit, ns.NameplatesPreview

local GRID, SNAP = 2, 3  -- plate px between grid lines; px within which a part snaps to its place
local bench, plate
local boxes = {}
local picked, state = nil, "normal"
-- Parts that lie in the health bar and cannot be dragged.
local FIXED = { health = true, execute = true, absorb = true }
-- The widget of the plate a part's box lies on, where it is not named like the part.
local REGION = { absorb = "clip" }

function D.Picked() return picked end
function D.State() return state end
-- The settings of the picked part.
function D.Part() return picked and N.Design() and N.Design().parts[picked] end
local function part(key) return N.Design().parts[key] end
local function design() return N.Config().design end
local function open() return bench ~= nil and bench.IsOpen() end

-- Only the design "Block" has the word "Elite" as a part of its own: "Leiste" shows it as the edge of
-- the level's box, the two BoroStyle designs write it into the level's line.
function D.Has(key) return key ~= "kind" or not N.WORD[design()] end
local function movable(key) return key ~= nil and not FIXED[key] and D.Has(key) end
local function region(key)
    if key == "arrows" then return plate.arrows[1] end  -- both arrows move as one; the box lies on the left one
    return plate[REGION[key] or key]
end
D.Movable = movable
-- The step's table: the bar's height belongs to the design, all else to the part.
local function holder(key) return key == "health" and N.Design() or part(key) end

local function dragging()
    for _, b in pairs(boxes) do if b.dragging then return true end end
    return false
end

-- The real plates and the page's rows follow once per frame, however many values change.
local push = K.Batch(function()
    ns.Debug.Guard("Nameplates", N.Apply, N)
    ns.Settings.Follow()
end)

local draw  -- below

-- A value has changed: onto the plates, onto the stage.
function D.Change()
    push.Queue()
    if open() then draw() end
end
-- fn changes values: one step to undo. merge: steps with the same word are one.
local function change(fn, merge)
    bench.Edit(function()
        fn()
        D.Change()
    end, merge)
end

-- Puts one part back to the design's own place and size.
function D.ResetPart()
    if not picked then return end
    change(function()
        local d, std, p = N.Design(), ns.Config:Defaults("nameplates")[design()], part(picked)
        wipe(p)
        for k, v in pairs(ns.Copy(std.parts[picked])) do p[k] = v end
        if picked == "health" then d.height = std.height end
    end)
end
-- The whole design; the other ones stay as they are.
function D.Reset()
    change(function() N.Config()[design()] = ns.Copy(ns.Config:Defaults("nameplates")[design()]) end)
end

-- Shows a state of the plate; nothing is stored. The same button again: at rest. The rows of the page
-- that belong to it come into view.
function D.SetState(v)
    state = v ~= state and v or "normal"
    D.Refresh()
    if not picked then ns.NameplatesPage.ShowState(state) end
end
-- The row "Hervorhebung für" picks a state too.
function D.ShowState(v)
    state = v
    D.Refresh()
end

function D.Pick(key)
    if not open() then return end
    if key ~= picked then bench.Picks() end
    picked = key
    draw()
end

local function shownOf(key) return part(key).show ~= false end
function D.ToggleShown(key) change(function() part(key).show = not shownOf(key) end) end
-- "Ausblenden" at the part and the key Delete.
function D.Remove(key)
    if not shownOf(key) then return end
    picked = nil
    D.ToggleShown(key)
end

-- One step larger (1) or smaller (-1).
function D.Step(dir, merge)
    local s = picked and D.Has(picked) and D.STEP[picked]
    if not s then return end
    local e = holder(picked)
    local v = math.max(s[2], math.min(s[3], e[s[1]] + dir))
    if v ~= e[s[1]] then change(function() e[s[1]] = v end, merge) end
end

-- Arrow keys: the picked part 1 px (Shift: 10 px).
function D.Nudge(dx, dy)
    if not (open() and movable(picked)) or dragging() then return false end
    local p = part(picked)
    change(function() p.x, p.y = (p.x or 0) + dx, (p.y or 0) + dy end)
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
    change(function()
        local p = part(picked)
        if not p.point then
            local box, bar = K.Rect(boxes[picked]), K.Rect(plate)
            p.point, p.x, p.y = "CENTER", 0, 0
            if box and bar then p.point, p.x, p.y = K.NearestAnchor(box, bar) end
        end
        K.AlignPoint(p, where)
    end)
end

-- Drawing ------------------------------------------------------------------------------------------
local function drawGrid()
    local l, t, scale = plate:GetLeft(), plate:GetTop(), plate:GetScale()
    bench.grid:Draw(bench.gridOn, l and l * scale, t and t * scale, K.GridPx(GRID, scale))
end

-- Picked or under the pointer: such a part shows even if its state is not the chosen one.
local function near(key) return key == picked or key == bench.HoverKey() end

-- The invented unit of each state.
local SAMPLE = {
    elite = { name = "Scarlet Commander", level = 62, tone = "hard", kind = "elite" },
    boss = { name = "High Inquisitor", level = "??", tone = "impossible", kind = "worldboss", cast = "locked" },
    cast = { cast = "aimed" }, cut = { cast = "cut" },
}
local sample, groups = {}, {}
local function paint()
    local from = SAMPLE[state] or {}
    wipe(sample)
    sample.name, sample.level, sample.tone = from.name or "Scarlet Guard", from.level or 60, from.tone or "fair"
    sample.health, sample.mark, sample.absorb = 80, 8, 12
    sample.target, sample.threat, sample.focus = state == "target", state == "threat", state == "focus" or near("focus")
    sample.quest, sample.hover = state == "quest" or near("quest"), state == "hover"
    sample.friendly, sample.guild = state == "friendly", "Scarlet Crusade"
    sample.arrows, sample.loot = near("arrows"), state == "quest" or near("loot")
    sample.combo = (state == "target" or near("combo")) and 3 or nil
    sample.threatText = state == "threat" or near("threatValue") or near("threatPercent")
    sample.questText = state == "quest" or near("questText")
    local d = N.Design()
    for key in pairs(D.AURAS) do groups[key] = N.AuraOn(key, d) or near(key) end
    sample.kind = from.kind or near("kind") and "elite" or nil
    sample.cast = from.cast or near("cast") and true or nil
    V.Paint(plate, sample, groups)
    -- A switched-off part that is near stands there faintly.
    for key in pairs(boxes) do
        local ghost = near(key) and D.Has(key) and not shownOf(key)
        if ghost and key == "cast" then
            plate.cast.on = true
            V.Cast(plate)
        elseif ghost and key == "arrows" then
            plate.arrows[2]:Show()
            region(key):Show()
        elseif ghost then
            region(key):Show()
            if key == "threatPercent" then plate.threatPercent:SetText("87%") end
            if key == "threatValue" then plate.threatValue:SetText("12.4K") end
            if key == "questText" then plate.questText:SetText("3/8") end
        end
        if key == "arrows" then plate.arrows[2]:SetAlpha(ghost and 0.4 or 1) end
        region(key):SetAlpha(ghost and 0.4 or 1)
    end
end

-- How far the plate is enlarged: all parts have room, also the larger plate of the target.
local function zoom(o, d)
    local x, y, p = 0, 0, d.parts
    for _, e in pairs(p) do x, y = math.max(x, math.abs(e.x or 0)), math.max(y, math.abs(e.y or 0)) end
    local hit = plate.at.hit  -- how far the design's parts reach past the bar
    local wide = (plate.fitted or d.width) + 2 * math.max(hit[1], hit[3]) + 40 + 2 * x
    local over = hit[2] + p.mark.size + p.auras.size + 12 + y
    return math.max(0.5, math.min(4, bench.roomW / (wide * o.targetScale), bench.roomH / ((d.height + 2 * over) * o.targetScale)))
end

-- Why the picked state or part does not show like this in the game, or nil.
local function offReason(o)
    if not o.enabled then return "Die Namensplaketten sind aus. Du kannst hier trotzdem gestalten; zu sehen ist es nach dem Einschalten." end
    if state == "target" and not o.target then return "„Ziel hervorheben“ ist aus (Abschnitt „Ziel“)." end
    if state == "threat" and not o.threat then return "„Bedrohung zeigen“ ist aus (Abschnitt „Bedrohung“)." end
    if state == "focus" and not o.focus then return "„Fokus hervorheben“ ist aus (Abschnitt „Ziel“)." end
    if state == "hover" and not o.mouseover then return "„Unter der Maus hervorheben“ ist aus (Abschnitt „Ziel“)." end
    if picked == "auras" and not o.auras then return "„Deine Debuffs an der Plakette“ ist aus." end
    if state == "cut" and o.castHold <= 0 then return "„Unterbrochen“ steht bei der Zauberleiste auf 0." end
    if state == "friendly" then return "Freundliche Plaketten in Dungeons und Raids bleiben immer Blizzards." end
end

draw = function()
    local o, d = N.Config(), N.Design()
    if not d then return end  -- "Standard" was chosen: the page closes the stage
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
                b:SetAllPoints(region(key))
            end
        end
        b:SetShown(key == "health" or region(key):IsShown())
    end
    drawGrid()
    bench.Refresh(scale)
end
-- While a part is dragged it hangs on its box: a new drawing would tear it off.
function D.Refresh() if open() and not dragging() then draw() end end
function D.Hover(key, on)
    bench.Hover(key, on)
    if key ~= picked then D.Refresh() end
end
-- The page's rows, undo or another profile changed something: the stage follows.
hooksecurefunc(N, "Apply", D.Refresh)

-- The stage in the page -----------------------------------------------------------------------------
local function tools(key)
    return { text = D.TEXT[key], aligned = movable(key) and function(where)
        local p = part(key).point
        return p ~= nil and K.OnSide(p, where)
    end or nil }
end

local function build()
    -- A fight starts or ends: the card of an aura group changes (DesignerFields.lua).
    ns.Events:Register("PLAYER_REGEN_DISABLED", D, function() D.Refresh() end)
    ns.Events:Register("PLAYER_REGEN_ENABLED", D, function() D.Refresh() end)
    plate = N.New(bench.canvas)
    plate:SetPoint("CENTER", bench.mid, "CENTER", 0, 0)
    local over = CreateFrame("Frame", nil, plate)
    over:SetAllPoints(plate)
    over:SetFrameLevel(plate.over:GetFrameLevel() + 5)
    -- What lies over what: the bars at the bottom, small parts on top.
    for i, key in ipairs({ "health", "absorb", "execute", "cast", "auras", "buffs", "cc", "defensive", "name", "percent", "level",
        "kind", "threatValue", "threatPercent", "combo", "arrows", "mark", "quest", "questText", "loot", "focus" }) do
        local b = bench.Box(key, over, function() return region(key) end, not FIXED[key] and function(self, far)
            if far then change(function() drop(key, self) end) else draw() end
        end or nil)
        b:SetFrameLevel(over:GetFrameLevel() + i * 2)
        boxes[key] = b
    end
    D.Fields.Build(bench)
end

-- f: the page (Options.lua).
function D.Stage(f)
    local function get(axis) return function() return movable(picked) and part(picked)[axis] or 0 end end
    local function set(axis) return function(v) if movable(picked) then part(picked)[axis] = v end end end
    bench = K.Stage(f, D, { whole = "Ganze Plakette", parts = D.ELEMENTS, build = build,
        on = function() return N.Design() ~= nil end,  -- nothing to design on Blizzard's own plates
        states = D.STATES, stateW = 110, state = D.State, setState = D.SetState,
        shown = function(key) if D.AURAS[key] then return N.AuraOn(key) end return shownOf(key) end,
        tools = tools, gridDraw = drawGrid, movable = movable, fields = function() D.Fields.Refresh() end,
        left = function() state, picked = "normal", nil end,
        hint = function()
            local off = offReason(N.Config())
            return off or "Klick zeigt nur die Werte des Teils · Ziehen verschiebt · Mausrad ändert die Größe", off ~= nil
        end,
        posHint = function(key)
            return L(key and "Dieses Teil liegt fest; seine Werte stehen rechts."
                or "Ein Teil im Bild oder in der Liste wählen; dann hier genau setzen und ausrichten.") .. "\n"
                .. L(N.Config().hitArea and "Die Klickfläche im Spiel folgt dem Balken und dem Namen, nicht verschobenen Teilen."
                    or "Die Klickfläche im Spiel bleibt Blizzards und wandert nicht mit.")
        end,
        pos = { getX = get("x"), setX = set("x"), getY = get("y"), setY = set("y"), xMin = -200, xMax = 200,
            yMin = -100, yMax = 100, onChange = D.Change } })
    D.bench = bench
    return bench
end

-- Opens the page, with a part picked if one is named. False: "Standard" has no stage.
function D.Open(key)
    if ns.SettingsWindow.IsSmall() then ns.SettingsWindow.SetSmall(false) end
    ns.Settings:Open("nameplates")
    D.Pick(key)
    return open()
end

function D._state() return bench.win, boxes, plate end  -- tests
