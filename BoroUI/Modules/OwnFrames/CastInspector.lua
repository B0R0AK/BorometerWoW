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
local function fontChoices() return ns.Look:TextFontChoices(true) end
local function outlineChoices() return ns.Look:OutlineChoices(true) end
local function getAll(field) return function() local e = el() return e and e[field] or "all" end end
local function setAll(field) return function(v) local e = el() if e then e[field] = v ~= "all" and v or nil end end end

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

local function buildPosBar(win, UI)
    posBar = CreateFrame("Frame", nil, win)
    posBar:SetPoint("TOPLEFT", win, "TOPLEFT", D.X0, -96 - D.CANVAS_H - 8)
    posBar:SetSize(D.CANVAS_W, 36)
    Theme:Plate(posBar, { radius = Theme.radius.nest, fill = C.wellDeep, ring = C.hair, keepRing = true })
    local function part(p) posParts[#posParts + 1] = p return p end
    posBar.hint = Theme:Text(posBar, nil, C.dim, "hint")
    posBar.hint:SetPoint("LEFT", 12, 0)
    posBar.hint:SetPoint("RIGHT", -12, 0)
    posBar.hint:SetJustifyH("LEFT")
    local function n(v) return ("%d"):format(v) end
    local xl = part(Theme:Text(posBar, nil, C.dim, "label"))
    xl:SetPoint("LEFT", 12, 0)
    xl:SetText("X")
    posX = part(UI.Stepper(posBar, get("x"), set("x"), -300, 300, 1, n, change, { edit = true }))
    posX:SetPoint("LEFT", xl, "RIGHT", 6, 0)
    local yl = part(Theme:Text(posBar, nil, C.dim, "label"))
    yl:SetPoint("LEFT", posX, "RIGHT", 12, 0)
    yl:SetText("Y")
    posY = part(UI.Stepper(posBar, get("y"), set("y"), -100, 100, 1, n, change, { edit = true }))
    posY:SetPoint("LEFT", yl, "RIGHT", 6, 0)
    local prev = posY
    posBar.align = {}
    for _, a in ipairs({ { "left", "Links" }, { "hcenter", "Mitte" }, { "right", "Rechts" }, { "top", "Oben" },
        { "vcenter", "Mitte" }, { "bottom", "Unten" } }) do
        local b = part(UI.Button(posBar, a[2], 52, function() D.Align(a[1]) end))
        b:SetPoint("LEFT", prev, "RIGHT", prev == posY and 14 or 4, 0)
        posBar.align[#posBar.align + 1] = b
        prev = b
    end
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
        local r = CreateFrame("Button", nil, list)
        r:SetHeight(22)
        r:SetPoint("TOPLEFT", 6, -34 - (i - 1) * 24)
        r:SetPoint("RIGHT", list, "RIGHT", -6, 0)
        r.sel = Theme:Plate(r, { radius = Theme.radius.control, fill = C.pickWash, ring = C.gold })
        local dot = CreateFrame("Button", nil, r)
        dot:SetSize(14, 14)
        dot:SetPoint("LEFT", 4, 0)
        Theme:Plate(dot, { radius = 7, fill = C.wellDeep, ring = C.hairStrong, keepRing = true })
        r.dotOn = dot:CreateTexture(nil, "OVERLAY")
        r.dotOn:SetTexture(Theme.bar)
        r.dotOn:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        r.dotOn:SetSize(6, 6)
        r.dotOn:SetPoint("CENTER")
        r.dot = dot
        dot:SetScript("OnClick", function() D.ToggleShown(el.key) end)
        r.fs = Theme:Text(r, nil, C.text, "label")
        r.fs:SetPoint("LEFT", dot, "RIGHT", 8, 0)
        r.fs:SetPoint("RIGHT", r, "RIGHT", -4, 0)
        r.fs:SetJustifyH("LEFT")
        r.fs:SetWordWrap(false)
        r.fs:SetText(L(el.label))
        r:SetScript("OnClick", function() D.Pick(el.key) end)
        D.listRows[i] = r
    end
    local grid = UI.Check(list, LIST_W - 20, "Raster", function() return D.Grid() end, function(v) D.Grid(v) end)
    grid:SetPoint("BOTTOMLEFT", 10, 34)
    local snapC = UI.Check(list, LIST_W - 20, "Einrasten", function() return D.Snapping() end, function(v) D.Snapping(v) end)
    snapC:SetPoint("BOTTOMLEFT", 10, 10)
    grid:Refresh()
    snapC:Refresh()
end

function I.Build(win, UI)
    buildPosBar(win, UI)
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
        add(k, UI.Dropdown(panel, 220, fontChoices, getAll("font"), setAll("font"), change,
            function(key) return key ~= "all" and ns.Look:FontPath(key) or nil end), 0, -30, "Schrift")
        add(k, UI.Stepper(panel, get("size"), set("size"), 0, 30, 1, pt, change), 0, -64, "Schriftgröße")
        add(k, UI.Dropdown(panel, 220, outlineChoices, getAll("outline"), setAll("outline"), change), 0, -98, "Kontur")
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
