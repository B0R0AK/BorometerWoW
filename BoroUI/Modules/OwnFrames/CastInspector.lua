local _, ns = ...
local L = ns.L

-- Settings of the picked element in the cast bar designer (CastDesigner.lua, 02.12.2026): the
-- position bar (X, Y, align) under the work area and the element's own values below it.
local I = {}
local D = ns.CastDesigner
D.Inspector = I
local CL = ns.CastLayout
local Theme = ns.Theme
local C = Theme.color

local K = ns.DesignKit    -- shared pieces of the designers (Options/DesignKit.lua)
local groups, posParts, allControls = {}, {}, {}
local posBar, posX, posY, title, hint, widthNote, fontNote
local function px(v) return ("%d\194\160px"):format(v) end
local function pxAuto(v) return v == 0 and L("Auto") or px(v) end
local function pt(v) return v == 0 and L("Auto") or ("%s\194\160pt"):format(v) end

local function el() local p = D.Picked() return p and D.Layout()[p] end
local function get(field) return function() local e = el() return e and e[field] or 0 end end
local function set(field) return function(v) local e = el() if e then e[field] = v end end end
local function change() D.Change() end

-- The same lists as in the unit frame designer (Look.lua); "Wie alle" stores nothing.
local function textGet(field) local e = el() return e and e[field] end
local function textSet(field, v) local e = el() if e then e[field] = v end end

local function add(group, control, x, y, label)
    local holder = groups[group]
    if label then
        local fs = Theme:Text(I.panel, nil, C.inkSoft, "label")
        fs:SetPoint("TOPLEFT", x, y - 5)
        fs:SetText(L(label))
        holder[#holder + 1] = fs
        x = x + 110
    end
    control:SetPoint("TOPLEFT", x, y)
    holder[#holder + 1] = control
    allControls[#allControls + 1] = control
    return control
end

local function buildPosBar(win)
    posBar = K.PosBar(win, D.X0, -96 - D.CANVAS_H - 8, D.CANVAS_W, { getX = get("x"), setX = set("x"),
        getY = get("y"), setY = set("y"), xMin = -300, xMax = 300, yMin = -100, yMax = 100, onChange = change,
        hintRight = true, align = function(where) D.Align(where) end })
    posParts, posX, posY = posBar.parts, posBar.posX, posBar.posY
end

-- Element list on the left: a dot shows or hides, a click picks.
function I.BuildList(win, UI, PAD, LIST_W)
    local list = CreateFrame("Frame", nil, win)
    list:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -96)
    list:SetSize(LIST_W, 470)
    Theme:Plate(list, { radius = Theme.radius.nest, fill = C.wellDeep, ring = C.hair, keepRing = true })
    local head = UI.FieldHead(list, "Elemente")
    head:SetPoint("TOPLEFT", 10, -8)
    for i, el in ipairs(D.ELEMENTS) do
        local r = K.ListRow(list, { height = 22, onDot = function() D.ToggleShown(el.key) end })
        r:SetPoint("TOPLEFT", 6, -34 - (i - 1) * 24)
        r:SetPoint("RIGHT", list, "RIGHT", -6, 0)
        r.fs:SetWordWrap(false)
        r.fs:SetText(L(el.label))
        r:SetScript("OnClick", function() D.Pick(el.key) end)
        D.listRows[i] = r
    end
    K.GridChecks(list, LIST_W - 20, function() return D.Grid() end, function(v) D.Grid(v) end,
        function() return D.Snapping() end, function(v) D.Snapping(v) end)
end

function I.Build(win, UI)
    buildPosBar(win)
    local panel = CreateFrame("Frame", nil, win)
    panel:SetPoint("TOPLEFT", D.X0, -96 - D.CANVAS_H - 56)
    panel:SetSize(D.CANVAS_W, 280)
    I.panel = panel
    title = UI.FieldHead(panel, "Element")
    title:SetPoint("TOPLEFT", 0, 0)
    hint = Theme:Text(panel, nil, C.dim, "label")
    hint:SetPoint("TOPLEFT", 0, -30)
    hint:SetWidth(D.CANVAS_W)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(L("Symbol, Name, Restzeit und Schild ziehen (Pfeiltasten: 1 px, mit Umschalt 10 px); die anderen anklicken."))
    for _, e in ipairs(D.ELEMENTS) do groups[e.key] = {} end
    -- Bar.
    add("bar", UI.Stepper(panel, function() return D.Layout().height end, function(v) D.Layout().height = v end,
        4, 60, 1, px, change, { edit = true }), 0, -30, "Höhe")
    add("bar", UI.Dropdown(panel, 220, function() return ns.Look:BarChoices() end, function() return D.Layout().texture end,
        function(v) D.Layout().texture = v end, change), 0, -64, "Balkentextur")
    local width = add("bar", UI.Stepper(panel, function() return CL.Place(D.Leaf()).width end,
        function(v) CL.Place(D.Leaf()).width = v end, 40, 800, 1, px, change, { edit = true }), 0, -98, "Breite")
    widthNote = Theme:Text(panel, nil, C.dimmer, "hint")
    widthNote:SetPoint("TOPLEFT", 0, -103)
    widthNote:SetText(L("Breite folgt dem Einheitenfenster; eigene Breite unter „Lage“: Eigenständig."))
    groups.bar[#groups.bar + 1] = widthNote
    I.width = width
    -- Icon.
    add("icon", UI.Choice(panel, { { "left", "Links" }, { "right", "Rechts" } }, get("side"), set("side"), change),
        0, -30, "Lage")
    add("icon", UI.Stepper(panel, get("size"), set("size"), 0, 80, 1, pxAuto, change, { edit = true }), 0, -64, "Größe")
    add("icon", UI.Stepper(panel, get("gap"), set("gap"), 0, 40, 1, px, change, { edit = true }), 0, -98, "Abstand")
    -- Texts.
    for _, k in ipairs({ "name", "time" }) do
        add(k, K.FontPicker(panel, 220, textGet, textSet, change), 0, -30, "Schrift")
        add(k, UI.Stepper(panel, get("size"), set("size"), 0, 30, 1, pt, change), 0, -64, "Schriftgröße")
        add(k, K.OutlinePicker(panel, 220, textGet, textSet, change), 0, -98, "Kontur")
    end
    -- Spark.
    add("spark", UI.Stepper(panel, get("w"), set("w"), 1, 12, 1, px, change), 0, -30, "Breite")
    add("spark", UI.Stepper(panel, get("h"), set("h"), 0, 80, 1, pxAuto, change), 0, -64, "Höhe")
    -- Shield.
    add("shield", UI.Choice(panel, { { "icon", "Am Symbol" }, { "bar", "Am Balken" } }, get("on"), set("on"), change),
        0, -30, "Lage")
    add("shield", UI.Stepper(panel, get("size"), set("size"), 0, 80, 1, pxAuto, change, { edit = true }), 0, -64, "Größe")
    fontNote = Theme:Text(panel, nil, C.dimmer, "hint")
    fontNote:SetPoint("TOPLEFT", 0, -100)
    fontNote:SetWidth(D.CANVAS_W)
    fontNote:SetJustifyH("LEFT")
    fontNote:SetWordWrap(true)
    groups.shield[#groups.shield + 1] = fontNote
    -- Latency.
    local lat = Theme:Text(panel, nil, C.dim, "label")
    lat:SetPoint("TOPLEFT", 0, -30)
    lat:SetWidth(D.CANVAS_W)
    lat:SetJustifyH("LEFT")
    lat:SetWordWrap(true)
    lat:SetText(L("Rötlicher Teil am Ende der Spieler-Zauberleiste: so viel braucht der Server noch (deine Latenz). Nur bei eigenen Zaubern."))
    groups.latency[1] = lat
    local note = Theme:Text(panel, nil, C.dimmer, "hint")
    note:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 40)
    note:SetWidth(D.CANVAS_W)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)
    note:SetText(L("Probe in doppelter Größe. Name, Symbol und Restzeit schreibt das Spiel; im Kampf bleiben sie geheim und gehen unverändert an die Leiste."))
    -- Probe: which state the sample shows.
    local probe = {}
    for _, s in ipairs(CL.STATES) do probe[#probe + 1] = { s[1], ({ cast = "Normal", locked = "Geschützt",
        channel = "Kanal", failed = "Unterbrochen", done = "Fertig" })[s[1]] } end
    local pc = UI.Choice(panel, probe, D.Probe, D.SetProbe)
    pc:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 110, 0)
    local pl = Theme:Text(panel, nil, C.inkSoft, "label")
    pl:SetPoint("RIGHT", pc, "LEFT", -10, 0)
    pl:SetText(L("Probe"))
    I.probe = pc
    pc:Refresh()
end

function I.Refresh()
    if not I.panel then return end
    local p = D.Picked()
    for _, list in pairs(groups) do for _, c in ipairs(list) do c:Hide() end end
    hint:SetShown(p == nil)
    title:SetText(L(p and ({ bar = "Balken", icon = "Zaubersymbol", name = "Zaubername", time = "Restzeit",
        spark = "Funke", shield = "Schild", latency = "Latenz" })[p] or "Element"))
    for _, c in ipairs(groups[p] or {}) do
        c:Show()
        if c.Refresh then c:Refresh() end
    end
    if p == "bar" then
        local free = CL.Place(D.Leaf()).mode == "free"
        I.width:SetShown(free)
        widthNote:SetShown(not free)
        -- The label beside the width stepper sits at the same line; it follows the stepper.
        for _, c in ipairs(groups.bar) do
            if c.GetText and c:GetText() == L("Breite") then c:SetShown(free) end
        end
    end
    if p == "shield" then
        fontNote:SetText(L("Zeigt sich nur bei Zaubern, die nicht unterbrochen werden können; die Leiste nimmt dann die Farbe „Nicht unterbrechbar“."))
    end
    local movable = p and D.MOVABLE[p]
    for _, part in ipairs(posParts) do part:SetShown(movable and true or false) end
    for _, b in ipairs(posBar.align) do b:SetShown(movable and p ~= "icon" and true or false) end
    posBar.hint:SetShown(not movable)
    posBar.hint:SetText(L(p and "Dieses Element liegt fest; seine Werte stehen unten."
        or "Ein Element in der Liste oder der Probe wählen; dann hier genau setzen und ausrichten."))
    if movable then posX:Refresh() posY:Refresh() end
    if I.probe then I.probe:Refresh() end
end
