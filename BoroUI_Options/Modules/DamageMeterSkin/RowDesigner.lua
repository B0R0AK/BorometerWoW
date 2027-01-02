local ns = BoroUI_NS
local L = ns.L

-- The stage of the page "Damage Meter": one row of the meter or of the breakdown, its parts picked, dragged
-- and changed. The frame around it is the one of all pages with a stage (Options/DesignStage.lua), the
-- windows on it: RowStage.lua, what holds for all rows: Options.lua.
local DMS = ns.DamageMeterSkin
local Theme, K = ns.Theme, ns.DesignKit
local C = Theme.color
local D = {}
DMS.RowDesigner = D
local S = DMS.RowStage

local GRID, SNAP = 2, 3  -- row px between grid lines; px within which a text snaps to its anchor
D.ELEMENTS = { { key = "icon", label = "Symbol" }, { key = "bar", label = "Balken" },
    { key = "name", label = "Name" }, { key = "value", label = "Wert" } }
-- The words the search knows a part by.
D.WORDS = { icon = { "Symbolsatz" }, bar = { "Streifen unten", "Streifen oben", "Schräg geschnitten" },
    name = { "Schriftgröße der Zeilen", "Nur Vorname" }, value = { "Schriftgröße der Zeilen", "Neben dem Balken" } }
local VIEWS = { { "row", "Meter" }, { "spellRow", "Aufschlüsselung" } }
local view = "row"       -- the layout being edited: row (meter) | spellRow (breakdown)
local picked, bench, pills
local boxes = { row = {}, spellRow = {} }
local scale = 2
local copy = ns.Copy

local function cfg() return ns.Config:Get("meter") end
local function row() return cfg()[view] end
local function isText(key) return key == "name" or key == "value" end
local function open() return bench ~= nil and bench.IsOpen() end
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

local function dragging()
    for _, b in pairs(boxes[view]) do if b.dragging then return true end end
    return false
end

-- The page's rows follow once per frame.
local follow = K.Batch(function() ns.Settings.Follow() end)
-- A value has changed: onto the meter; the stage follows it (the hook below).
local function apply()
    DMS.ApplyRows()
    follow.Queue()
end
D.Changed = apply  -- PartLists.lua
-- A changed place or size turns the own row layout on.
local function changed()
    row().on = true
    apply()
end
-- fn changes a place or a size: one step to undo. merge: steps with the same word are one.
local function change(fn, merge)
    bench.Edit(function()
        fn()
        changed()
    end, merge)
end

local draw  -- below

local function setView(v)
    if v == view then return end
    view, picked = v, nil
    if open() then draw() end
end
function D.Pick(key)
    if not open() then return end
    if key ~= picked then bench.Picks() end
    picked = key
    draw()
end

local function shownOf(key) return key == "bar" or row()[key].show ~= false end
function D.ToggleShown(key)
    if key == "bar" then return end
    change(function() row()[key].show = not shownOf(key) end)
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
        return bench.Edit(function()
            cfg()[sizeKey(picked)] = v
            apply()
        end, merge)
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
    change(function() e[field] = v end, merge)
end

-- Aligns the picked text in the row.
function D.Align(where)
    if not isText(picked) then return end
    change(function() K.AlignPoint(row()[picked], where, "LEFT") end)
end
-- Arrow keys move the picked text 1 px (Shift: 10 px).
function D.Nudge(dx, dy)
    if not (open() and isText(picked)) or dragging() then return false end
    local e = row()[picked]
    change(function() e.x, e.y = (e.x or 0) + dx, (e.y or 0) + dy end)
    return true
end

-- Snaps a text offset to its anchor or the grid.
local function snap(v) return K.SnapOffset(v, bench.snapOn, bench.gridOn, SNAP, GRID) end

-- Dropped text: nearest anchor of the row and the offset from it.
local function dropText(key, b)
    local r, br = K.Rect(S.Row(view)), K.Rect(b)
    if not (r and br) then return false end
    local e, x, y = row()[key], nil, nil
    e.point, x, y = K.NearestAnchor(br, r)
    e.x, e.y = snap(x - DMS.BarInsetX(row(), e, (S.Dims(view)))), snap(y)
    return true
end

-- The design "Plakat", its forms ("blade", "line") and the way back from it ("own").
function D.Lay(which)
    local form = which == "poster" and DMS.PosterForm() or which ~= "own" and which
    -- Picked anew it comes as the design is, not as the base profile had it: the default follows (ProfileStart.lua).
    if form and not DMS.IsPoster() then ns.Config:Get("base").rows = true end
    DMS.SetPoster(form and true or false)
    if form then DMS.SetPosterForm(form) end
end
-- The same as a click: what shows follows.
function D.Preset(which)
    if not ({ poster = 1, blade = 1, line = 1, own = 1 })[which] then return end
    D.Lay(which)
    DMS.ApplyAll()
end

-- Back to the layout of the design. v: "row" | "spellRow"
function D.Reset(v)
    bench.Edit(function()
        cfg()[v] = copy(ns.ProfileStart.Section("meter")[v])
        apply()
    end)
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
    pills.Light(view)
    bench.Refresh(scale)
end
-- While a part is dragged it hangs on its box: a new drawing would tear it off.
function D.Refresh() if open() and not dragging() then draw() end end
-- The page's rows, undo or another profile changed something: the stage follows.
hooksecurefunc(DMS, "ApplyRows", D.Refresh)
function D.Hover(key, on)
    local before = ghost()
    bench.Hover(key, on)
    if ghost() ~= before then paintRows() end
end

-- Fields of the picked part, on the card -------------------------------------------------------------
function fields.Build()
    local UI, flow, card = ns.UI, bench.flow, bench.card
    local groups = { show = {}, value = {}, icon = {}, iconRow = {}, bar = {}, strip = {}, text = {}, first = {} }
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
    -- Every part but the bar can be off.
    local shown = UI.Check(card, K.INNER_W, "Zeigen", function() return picked ~= nil and shownOf(picked) end,
        function(v) if picked then row()[picked].show = v end end, changed)
    flow.Row(28, { shown })
    add("show", shown)
    -- Symbol.
    field("icon", "Lage", UI.Choice(card, { { "left", "Links" }, { "right", "Rechts" } }, get("icon", "side"), set("icon", "side"), changed))
    field("icon", "Größe", UI.Stepper(card, get("icon", "size"), set("icon", "size"), 0, 48, 1, pxAuto, changed, { edit = true }))
    field("iconRow", "Symbolsatz", UI.Dropdown(card, K.FIELD_W, DMS.ICON_SETS, function() return cfg().row.iconSet or "spec" end,
        function(v) cfg().row.iconSet = v end, apply))
    text("icon", C.dimmer, "hint", "Rand und Form der Symbole stehen bei den ganzen Zeilen, Abschnitt „Zeilen“.")
    -- Bar.
    local mode = UI.Choice(card, { { "full", "Volle Höhe" }, { "bottom", "Streifen unten" }, { "top", "Streifen oben" } },
        get("bar", "mode"), set("bar", "mode"), changed)
    mode:FitTo(K.INNER_W)
    mode.undoName = L("Form")
    flow.Row(38, { mode })
    add("bar", mode)
    field("strip", "Höhe", UI.Stepper(card, get("bar", "h"), set("bar", "h"), 1, 20, 1, px, changed, { edit = true }))
    field("bar", "Abstand", UI.Stepper(card, get("bar", "gap"), set("bar", "gap"), 0, 12, 1, px, changed, { edit = true }))
    local cut = UI.Check(card, K.INNER_W, "Schräg geschnitten", function() return cfg().barCut end,
        function(v) cfg().barCut = v end, changed)
    flow.Row(28, { cut })
    add("bar", cut)
    text("bar", C.dimmer, "hint", "Farbe, Textur und Füllung stehen bei den ganzen Zeilen, Abschnitt „Zeilen“.")
    -- Texts; "Wie alle" stores nothing.
    local function textGet(key) return isText(picked) and row()[picked][key] or nil end
    local function textSet(key, v) if isText(picked) then row()[picked][key] = v end end
    field("text", "Schriftgröße", UI.Stepper(card, function() return sizeOf(picked) end,
        function(v) cfg()[sizeKey(picked)] = v end, 8, 32, 0.5, function(v) return ("%s\194\160pt"):format(v) end, apply))
    local font = field("text", "Schrift", K.FontPicker(card, K.FIELD_W, textGet, textSet, apply))
    local outline = field("text", "Kontur", K.OutlinePicker(card, K.FIELD_W, textGet, textSet, apply))
    D._textStyle = { font = font, outline = outline }  -- tests
    text("text", C.dimmer, "hint", "Die Farbe steht bei den ganzen Zeilen, Abschnitt „Texte“.")
    local first = UI.Check(card, K.INNER_W, "Nur Vorname", function() return cfg().row.nameMode == "first" end,
        function(v) cfg().row.nameMode = v and "first" or "full" end, apply)
    flow.Row(28, { first })
    add("first", first)
    text("first", C.dimmer, "hint", "Ohne Server und Nachnamen; im Kampf voller Name.")
    local beside = UI.Check(card, K.INNER_W, "Neben dem Balken", get("value", "beside"), set("value", "beside"), changed)
    flow.Row(28, { beside })
    add("value", beside)
    text("value", C.dimmer, "hint", "Der Balken endet vor der Zahl.")

    function fields.Refresh()
        local show = { show = picked ~= nil and picked ~= "bar", icon = picked == "icon",
            iconRow = picked == "icon" and view == "row", bar = picked == "bar",
            strip = picked == "bar" and row().bar.mode ~= "full", text = isText(picked),
            value = picked == "value", first = picked == "name" and view == "row" }
        for name, list in pairs(groups) do
            for _, c in ipairs(list) do
                c:SetShown(show[name] == true)
                if show[name] and c.Refresh then c:Refresh() end
            end
        end
    end
end

-- The stage in the page ----------------------------------------------------------------------------
local function tools(key)
    return { text = isText(key), hide = key ~= "bar", step = key ~= "bar" or row().bar.mode ~= "full",
        aligned = isText(key) and function(where) return K.OnSide(row()[key].point, where) end or nil }
end

local function build()
    pills = K.Pills(bench.canvas, VIEWS, setView, 168, -8)
    for v, stage in pairs(S.Build(bench.canvas, bench.mid)) do
        for i, key in ipairs({ "bar", "icon", "value", "name" }) do
            local b = bench.Box(key, stage.over, function() return S.Part(v, key) end, isText(key) and function(self, moved)
                if moved then change(function() dropText(key, self) end) else draw() end
            end or nil)
            b:SetFrameLevel(stage.over:GetFrameLevel() + i * 2)
            boxes[v][key] = b
        end
    end
    fields.Build()
end

-- f: the page (Options.lua).
function D.StageFor(f)
    local function get(axis) return function() return isText(picked) and row()[picked][axis] or 0 end end
    local function set(axis) return function(v) if isText(picked) then row()[picked][axis] = v end end end
    bench = K.Stage(f, D, { whole = "Ganze Zeile", parts = D.ELEMENTS, build = build,
        on = function() return f.area == "1" end,  -- window 2 and 3 have a head and a frame of their own, the rows are the same
        states = S.STATES, stateW = 140, state = function() return S.state end, setState = S.Set,
        shown = shownOf, tools = tools, gridDraw = drawGrid, movable = isText, fields = function() fields.Refresh() end,
        left = function() S.state, view, picked = "full", "row", nil end,
        hint = function()
            if not ns.Config:IsModuleEnabled("DamageMeterSkin") then
                return "Der Skin des Damage Meters ist aus. Der Schalter steht oben neben dem Titel.", true
            end
            if not row().on then return "Blizzards Anordnung. Jede Änderung an einem Platz schaltet „Eigenes Zeilenlayout“ ein.", true end
            return "Klick zeigt nur die Werte des Teils · Ziehen verschiebt · Mausrad ändert die Größe"
        end,
        posHint = function(key)
            return key and "Symbol und Balken liegen am Rand der Zeile; ihre Größe steht rechts."
                or "Ein Teil im Bild oder in der Liste wählen; dann hier genau setzen und ausrichten."
        end,
        reveal = function(e)
            f.SetArea("1")
            setView(e.view or "row")
        end,
        pos = { getX = get("x"), setX = set("x"), getY = get("y"), setY = set("y"), xMin = -200, xMax = 200,
            yMin = -40, yMax = 40, onChange = changed } })
    D.bench = bench
    return bench
end

-- Opens the page, with a part picked if one is named. v: "row" (nil) | "spellRow", the breakdown.
function D.Open(key, v)
    if ns.SettingsWindow.IsSmall() then ns.SettingsWindow.SetSmall(false) end
    ns.Settings:Open("meter", "1")
    setView(v or "row")
    D.Pick(key)
end

function D._state()  -- tests
    return bench.win, boxes[view], D.Pick, dropText, setView, S.windows and S.windows.row.rows[2].Icon.Icon
end
