local ns = BoroUI_NS
local L = ns.L

-- Row designer of the damage meter: the layout it edits, dragging, undo and redo, templates, fields.
-- The window is the workbench of all designers (Options/DesignBench.lua), the rows on it: RowStage.lua.
local DMS = ns.DamageMeterSkin
local Theme, K = ns.Theme, ns.DesignKit
local C = Theme.color
local D = {}
DMS.RowDesigner = D
local S = DMS.RowStage

local HEIGHT = 440       -- of the stage
local GRID, SNAP = 2, 3  -- row px between grid lines; px within which a text snaps to its anchor
local ELEMENTS = { { key = "icon", label = "Symbol" }, { key = "bar", label = "Balken" },
    { key = "name", label = "Name" }, { key = "value", label = "Wert" } }
local LABELS = { icon = "Symbol", bar = "Balken", name = "Name", value = "Wert" }
local VIEWS = { { "row", "Meter" }, { "spellRow", "Aufschlüsselung" } }
local view = "row"       -- the layout being edited: row (meter) | spellRow (breakdown)
local picked, bench, win
local boxes = { row = {}, spellRow = {} }
local scale = 2
local copy = ns.Copy

local function cfg() return ns.Config:Get("meter") end
local function row() return cfg()[view] end
local function isText(key) return key == "name" or key == "value" end
local function open() return win ~= nil and win:IsShown() end
function D.Picked() return picked end
function D.View() return view end

-- Font sizes: the meter's, or the breakdown's own.
local function sizeKey(key)
    if view == "spellRow" then return key == "name" and "bdNameSize" or "bdValueSize" end
    return key == "name" and "nameSize" or "valueSize"
end
local function sizeOf(key)
    return cfg()[sizeKey(key)] or cfg()[key == "name" and "nameSize" or "valueSize"] or 12
end

-- History: copies of the edited layout, per view.
local function snapshot()
    return { row = copy(row()), name = cfg()[sizeKey("name")], value = cfg()[sizeKey("value")] }
end
local function restore(s)
    cfg()[view] = copy(s.row)
    cfg()[sizeKey("name")], cfg()[sizeKey("value")] = s.name, s.value
end
local history = K.History(snapshot, restore)
local function resetHistory() history:Reset(view) end

local draw  -- below

-- Every change: history, meter, sample. merge: steps with the same key are one undo step.
local function apply(fromHistory, merge)
    if not fromHistory then
        if history.key ~= view or not history.last then resetHistory() end
        history:Record(merge)
    end
    DMS.ApplyRows()
    if open() then draw() end
end
-- A changed place or size turns the own row layout on.
local function change(merge)
    row().on = true
    apply(false, merge)
end

function D.Undo()
    if history.key ~= view then resetHistory() return end
    if history:Undo() then apply(true) end
end
function D.Redo()
    if history.key ~= view then return end
    if history:Redo() then apply(true) end
end

local function setView(v)
    view, picked, S.state = v, nil, "full"
    resetHistory()
    if open() then draw() end
end
function D.Pick(key)
    if key ~= picked then history.merge = nil end
    picked = key
    if open() then draw() end
end

local function shownOf(key) return key == "bar" or row()[key].show ~= false end
function D.ToggleShown(key)
    if key == "bar" then return end
    row()[key].show = not shownOf(key)
    change()
end
-- "Ausblenden" at the part and the key Delete.
function D.Remove(key)
    if key == "bar" or not shownOf(key) then return end
    picked = nil
    D.ToggleShown(key)
end

-- One step larger (1) or smaller (-1): font size, symbol size, height of a bar strip.
function D.Step(dir, merge)
    if not picked then return end
    if isText(picked) then
        local v = math.max(8, math.min(32, sizeOf(picked) + dir))
        if v == sizeOf(picked) then return end
        cfg()[sizeKey(picked)] = v
        return apply(false, merge)
    end
    local e, field, min, max = row()[picked], "size", 8, 48
    if picked == "bar" then
        if e.mode == "full" then return end
        field, min, max = "h", 1, 20
    end
    local now = e[field] or 0
    -- 0 is automatic: the row's height.
    if now == 0 then now = picked == "icon" and S.Dims(view) or 4 end
    now = math.floor(now + 0.5)
    local v = math.max(min, math.min(max, now + dir))
    if v == now then return end
    e[field] = v
    change(merge)
end

-- Aligns the picked text in the row.
function D.Align(where)
    if not isText(picked) then return end
    K.AlignPoint(row()[picked], where, "LEFT")
    change()
end
-- Arrow keys move the picked text 1 px (Shift: 10 px).
function D.Nudge(dx, dy)
    if not isText(picked) or not open() then return false end
    local e = row()[picked]
    e.x, e.y = (e.x or 0) + dx, (e.y or 0) + dy
    change()
    return true
end

-- Snaps a text offset to its anchor or the grid.
local function snap(v) return K.SnapOffset(v, not bench or bench.snapOn, not bench or bench.gridOn, SNAP, GRID) end
D.Snap = snap

-- Dropped text: nearest anchor of the row and the offset from it.
local function dropText(key, b)
    local r, br = K.Rect(S.Row(view)), K.Rect(b)
    if not (r and br) then return false end
    local e, x, y = row()[key], nil, nil
    e.point, x, y = K.NearestAnchor(br, r)
    e.x, e.y = snap(x - DMS.BarInsetX(row(), e, (S.Dims(view)))), snap(y)
    return true
end

-- Templates: "Streifen", "Details" and "Schmal"; the design "Plakat", its forms ("blade", "line") and
-- the way back from it ("own").
function D.Preset(which)
    if not ({ details = 1, lean = 1, strip = 1, poster = 1, blade = 1, line = 1, own = 1 })[which] then return end
    view = "row"
    local form = which == "poster" and DMS.PosterForm() or (which == "blade" or which == "line") and which
    DMS.SetPoster(form and true or false)
    if form then DMS.SetPosterForm(form) end
    if form or which == "own" then
        resetHistory()
        DMS.ApplyAll()
        if open() then draw() end
        return
    end
    if which == "details" then
        ns.MeterDetailsLook.Apply()
        return apply()
    end
    local o = cfg()
    if which == "lean" then
        DMS.ApplyLean()
    else
        o.row = o.row or {}
        local r = o.row
        r.on = true
        r.icon = { show = true, side = "left", size = 0 }
        r.bar = { mode = "bottom", h = 10, gap = 6 }
        r.name = { point = "TOPLEFT", x = 1, y = -1, fromBar = true }
        r.value = { point = "TOPRIGHT", x = -1, y = -1, fromBar = true }
        o.iconStyle, o.chrome, o.edge, o.sheen = "round", "bare", false, true
        o.laneColor, o.laneAlpha, o.textEdge, o.barRound = "pitch", 0.85, "shadow", true
    end
    apply()
    DMS.ApplyAll()
end

-- Drawing ------------------------------------------------------------------------------------------
local function drawGrid()
    local e = S.Row(view)
    local l, t = e:GetLeft(), e:GetTop()
    bench.grid:Draw(bench.gridOn, l and l * scale, t and t * scale, K.GridPx(GRID, scale))
end
-- A switched-off part stands there faintly while it is picked or under the pointer.
local function ghost()
    local key = bench.HoverKey() or picked
    return key and not shownOf(key) and key or nil
end
local function paintRows()
    local b = picked and boxes[view][picked]
    return S.Draw(view, ghost(), b and b.dragging)
end

local fields = {}
draw = function()
    local stage, w, h = paintRows()
    scale = math.max(0.5, math.min(2.5, bench.roomW / w, bench.roomH / h))
    stage:SetScale(scale)
    -- The boxes lie on the first row of the shown window.
    bench.boxes = boxes[view]
    for key, b in pairs(boxes[view]) do
        local part = S.Part(view, key)
        if not b.dragging then
            if isText(key) then
                K.HugText(b, part)
            else
                b:ClearAllPoints()
                b:SetAllPoints(part)
            end
        end
        b:SetShown(key ~= "icon" or part:IsShown())
    end
    drawGrid()
    bench.Refresh(scale)
    fields.Refresh()
end
function D.Refresh() if open() then draw() end end
function D.Hover(key, on)
    local before = ghost()
    bench.Hover(key, on)
    if ghost() ~= before then paintRows() end
end

-- Fields of the picked part, on the card -------------------------------------------------------------
function fields.Build()
    local UI, flow, card = ns.UI, bench.flow, bench.card
    local groups = { value = {}, all = {}, none = {}, icon = {}, iconRow = {}, bar = {}, strip = {}, text = {}, first = {}, last = {} }
    local function add(group, ...) for _, c in ipairs({ ... }) do table.insert(groups[group], c) end end
    local function field(group, label, control)
        if control.FitTo then control:FitTo(K.FIELD_W) end
        add(group, flow.Field(label, control), control)
        return control
    end
    local function text(group, ink, role, words)
        local fs = flow.Text(ink, role, K.INNER_W)
        fs:SetText(L(words))
        add(group, fs)
    end
    local function get(part, key) return function() return row()[part][key] end end
    local function set(part, key) return function(v) row()[part][key] = v end end
    local function px(v) return Theme.Px(v) end
    local function pxAuto(v) return v == 0 and L("Auto") or px(v) end
    local function done() change() end
    local function plain() apply() end

    local on = UI.Check(card, K.INNER_W, "Eigenes Zeilenlayout", function() return row().on end,
        function(v) row().on = v end, plain)
    flow.Row(28, { on })
    add("all", on)
    text("all", C.dimmer, "hint", "Aus: Blizzards Anordnung. Jede Änderung an einem Platz schaltet es ein.")
    text("none", C.dim, "label", "Name und Wert ziehen (Pfeiltasten: 1 px, mit Umschalt 10 px); Symbol oder Balken anklicken.")
    -- Symbol.
    field("icon", "Lage", UI.Choice(card, { { "left", "Links" }, { "right", "Rechts" } }, get("icon", "side"), set("icon", "side"), done))
    field("icon", "Größe", UI.Stepper(card, get("icon", "size"), set("icon", "size"), 0, 48, 1, pxAuto, done, { edit = true }))
    field("iconRow", "Symbolsatz", UI.Dropdown(card, K.FIELD_W, DMS.ICON_SETS, function() return cfg().row.iconSet or "spec" end,
        function(v) cfg().row.iconSet = v end, plain))
    -- Bar.
    local mode = UI.Choice(card, { { "full", "Volle Höhe" }, { "bottom", "Streifen unten" }, { "top", "Streifen oben" } },
        get("bar", "mode"), set("bar", "mode"), done)
    mode:FitTo(K.INNER_W)
    flow.Row(38, { mode })
    add("bar", mode)
    field("strip", "Höhe", UI.Stepper(card, get("bar", "h"), set("bar", "h"), 1, 20, 1, px, done, { edit = true }))
    field("bar", "Abstand", UI.Stepper(card, get("bar", "gap"), set("bar", "gap"), 0, 12, 1, px, done, { edit = true }))
    local cut = UI.Check(card, K.INNER_W, "Schräg geschnitten", function() return cfg().barCut end,
        function(v) cfg().barCut = v end, done)
    flow.Row(28, { cut })
    add("bar", cut)
    -- Texts; "Wie alle" stores nothing.
    local function textGet(key) return isText(picked) and row()[picked][key] or nil end
    local function textSet(key, v) if isText(picked) then row()[picked][key] = v end end
    field("text", "Schriftgröße", UI.Stepper(card, function() return sizeOf(picked) end,
        function(v) cfg()[sizeKey(picked)] = v end, 8, 32, 0.5, function(v) return ("%s\194\160pt"):format(v) end, plain))
    local font = field("text", "Schrift", K.FontPicker(card, K.FIELD_W, textGet, textSet, plain))
    local outline = field("text", "Kontur", K.OutlinePicker(card, K.FIELD_W, textGet, textSet, plain))
    D._textStyle = { font = font, outline = outline }  -- tests
    local first = UI.Check(card, K.INNER_W, "Nur Vorname", function() return cfg().row.nameMode == "first" end,
        function(v) cfg().row.nameMode = v and "first" or "full" end, plain)
    flow.Row(28, { first })
    add("first", first)
    text("first", C.dimmer, "hint", "Ohne Server und Nachnamen; im Kampf voller Name.")
    local beside = UI.Check(card, K.INNER_W, "Neben dem Balken", get("value", "beside"), set("value", "beside"), done)
    flow.Row(28, { beside })
    add("value", beside)
    text("value", C.dimmer, "hint", "Der Balken endet vor der Zahl.")
    local reset = UI.Button(card, "Zeile zurücksetzen", 170, function()
        local r = row()
        wipe(r)
        for k, v in pairs(ns.Config:Defaults("meter")[view]) do r[k] = copy(v) end
        apply()
    end)
    flow.Row(40, { reset, 0, 4 })
    add("last", reset)
    text("last", C.dimmer, "hint", "Erfundene Namen und Zahlen. Die Zeilen haben die Höhe der echten; was über eine Zeile hinausragt, schneidet Blizzard ab. Zeilenhöhe, Fenstergröße und Anzahl der Zeilen bleiben in Blizzards Edit Mode. Texte und Werte schreibt Blizzard.")

    function fields.Refresh()
        local show = { all = true, last = true, none = picked == nil, icon = picked == "icon",
            iconRow = picked == "icon" and view == "row", bar = picked == "bar",
            strip = picked == "bar" and row().bar.mode ~= "full", text = isText(picked),
            value = picked == "value", first = picked == "name" and view == "row" }
        for name, list in pairs(groups) do
            for _, c in ipairs(list) do
                c:SetShown(show[name] == true)
                if show[name] and c.Refresh then c:Refresh() end
            end
        end
        flow.Layout()
    end
end

-- Window -------------------------------------------------------------------------------------------
local function tools(key)
    return { text = isText(key), hide = key ~= "bar", step = key ~= "bar" or row().bar.mode ~= "full",
        aligned = isText(key) and function(where) return K.OnSide(row()[key].point, where) end or nil }
end

local function build()
    local UI = ns.UI
    local function get(axis) return function() return isText(picked) and row()[picked][axis] or 0 end end
    local function set(axis) return function(v) if isText(picked) then row()[picked][axis] = v end end end
    bench = K.Bench(D, { title = "Zeilen-Designer", height = HEIGHT, parts = ELEMENTS, fixed = { bar = true },
        hint = "Name und Wert ziehen · Mausrad ändert die Größe · Pfeiltasten: 1 px",
        pills = VIEWS, choose = setView, current = D.View,
        states = S.STATES, stateW = 140, state = function() return S.state end, setState = S.Set,
        shown = shownOf, tools = tools, history = history, gridDraw = drawGrid,
        titleOf = function(key) return key and LABELS[key] or (view == "row" and "Meter" or "Aufschlüsselung") end,
        movable = isText,
        posHint = function(key)
            return key and "Symbol und Balken liegen am Rand der Zeile; ihre Größe steht rechts."
                or "Ein Element in der Liste oder der Vorschau wählen; Name und Wert dann hier genau setzen und ausrichten."
        end,
        pos = { getX = get("x"), setX = set("x"), getY = get("y"), setY = set("y"), xMin = -200, xMax = 200,
            yMin = -40, yMax = 40, onChange = function() change() end } })
    win = bench.win
    D.win, D.canvas, D.bench = win, bench.canvas, bench
    local strip = UI.Button(win, "Vorlage „Streifen“", 130, function() D.Preset("strip") end)
    strip:SetPoint("RIGHT", bench.undo, "LEFT", -10, 0)
    local details = UI.Button(win, "Vorlage „Details“", 130, function() D.Preset("details") end)
    details:SetPoint("RIGHT", strip, "LEFT", -6, 0)
    local poster = UI.Button(win, "Design „Plakat“", 120, function() D.Preset("poster") end)
    poster:SetPoint("RIGHT", details, "LEFT", -6, 0)

    for v, stage in pairs(S.Build(bench.canvas, bench.mid)) do
        for i, key in ipairs({ "bar", "icon", "value", "name" }) do
            local b = bench.Box(key, stage.over, function() return S.Part(v, key) end, isText(key) and function(self, moved)
                if moved and dropText(key, self) then change() else draw() end
            end or nil)
            b:SetFrameLevel(stage.over:GetFrameLevel() + i * 2)
            boxes[v][key] = b
        end
    end
    fields.Build()
    win:HookScript("OnShow", function()
        resetHistory()
        draw()
    end)
    win:HookScript("OnHide", function() S.state = "full" end)
end

function D.Open()
    if not win then build() end
    win:ClearAllPoints()
    win:SetPoint("CENTER")
    win:Show()
    win:Raise()
    draw()
end

function D._state()  -- tests
    return win, boxes[view], D.Pick, dropText, setView, S.windows and S.windows.row.rows[2].Icon.Icon
end
