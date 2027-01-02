local ns = BoroUI_NS
local L = ns.L

-- The card of the page "Zauberleisten": the fields of the picked part (CastDesigner.lua).
local I = {}
local D = ns.CastDesigner
D.Inspector = I
local CL, K, Theme = ns.CastLayout, ns.DesignKit, ns.Theme
local C = Theme.color

local groups = { all = {} }
local flow, card
local px = Theme.Px
local function pxAuto(v) return v == 0 and L("Auto") or px(v) end
local function pt(v) return v == 0 and L("Auto") or ("%s\194\160pt"):format(v) end

local function el() local p = D.Picked() return p and D.Layout()[p] end
local function get(field) return function() local e = el() return type(e) == "table" and e[field] or 0 end end
local function set(field) return function(v) local e = el() if type(e) == "table" then e[field] = v end end end
-- "Wie alle" stores nothing.
local function textGet(field) local e = el() return type(e) == "table" and e[field] or nil end
local function textSet(field, v) set(field)(v) end

local function field(group, label, control)
    if control.FitTo then control:FitTo(K.FIELD_W) end
    local list = groups[group]
    list[#list + 1] = flow.Field(label, control)
    list[#list + 1] = control
    return control
end
local function text(group, ink, role, words)
    local fs = flow.Text(ink, role, K.INNER_W)
    fs:SetText(L(words))
    table.insert(groups[group], fs)
    return fs
end

function I.Build(bench)
    local UI, change = ns.UI, D.Change
    flow, card = bench.flow, bench.card
    for _, e in ipairs(D.ELEMENTS) do
        groups[e.key] = {}
        -- "Zeigen" at every part but the bar itself: that one is a row of the page.
        if e.key ~= "bar" then
            local show = UI.Check(card, K.FIELD_W, "Zeigen", function() return D.Shown(e.key) end, set("show"), change)
            flow.Row(32, { show })
            groups[e.key][1] = show
        end
    end
    -- Bar.
    local leaf, peers = ns.ApplyAll.Peers("Zauberleisten", D.Leaf, CL.BarKeys)
    local height = field("bar", "Höhe", UI.Stepper(card, function() return CL.Layout(leaf()).height end,
        function(v) CL.Layout(leaf()).height = v end, 4, 60, 1, px, change, { edit = true }))
    ns.ApplyAll.Button(height, height, peers, D.Refresh):SetPoint("LEFT", height, "RIGHT", 1, 0)
    field("bar", "Balkentextur", UI.Dropdown(card, K.FIELD_W, function() return ns.Look:BarChoices() end,
        function() return D.Layout().texture end, function(v) D.Layout().texture = v end, change))
    text("bar", C.dimmer, "hint", "Platz, Breite und Abstand gehören zur ganzen Leiste: Klick neben die Leiste.")
    -- Icon.
    field("icon", "Lage", UI.Choice(card, { { "left", "Links" }, { "right", "Rechts" } }, get("side"), set("side"), change))
    field("icon", "Größe", UI.Stepper(card, get("size"), set("size"), 0, 80, 1, pxAuto, change, { edit = true }))
    field("icon", "Abstand", UI.Stepper(card, get("gap"), set("gap"), 0, 40, 1, px, change, { edit = true }))
    -- Texts.
    for _, k in ipairs({ "name", "time" }) do
        field(k, "Schrift", K.FontPicker(card, K.FIELD_W, textGet, textSet, change))
        field(k, "Schriftgröße", UI.Stepper(card, get("size"), set("size"), 0, 30, 1, pt, change))
        field(k, "Kontur", K.OutlinePicker(card, K.FIELD_W, textGet, textSet, change))
    end
    -- Spark.
    field("spark", "Breite", UI.Stepper(card, get("w"), set("w"), 1, 12, 1, px, change))
    field("spark", "Höhe", UI.Stepper(card, get("h"), set("h"), 0, 80, 1, pxAuto, change))
    -- Shield.
    field("shield", "Lage", UI.Choice(card, { { "icon", "Am Symbol" }, { "bar", "Am Balken" } }, get("on"), set("on"), change))
    field("shield", "Größe", UI.Stepper(card, get("size"), set("size"), 0, 80, 1, pxAuto, change, { edit = true }))
    text("shield", C.dimmer, "hint", "Zeigt sich nur bei Zaubern, die nicht unterbrochen werden können; die Leiste nimmt dann die Farbe „Nicht unterbrechbar“.")
    -- Latency.
    text("latency", C.dim, "label", "Rötlicher Teil am Ende der Spieler-Zauberleiste: so viel braucht der Server noch (deine Latenz). Nur bei eigenen Zaubern.")
    text("all", C.dimmer, "hint", "Gilt für alle Zauberleisten, solange sie aussehen wie die des Spielers")
end

function I.Refresh()
    for _, list in pairs(groups) do for _, c in ipairs(list) do c:Hide() end end
    local function show(list)
        for _, c in ipairs(list) do
            c:Show()
            if c.Refresh then c:Refresh() end
        end
    end
    show(groups[D.Picked()] or {})
    if D.Picked() and CL.Config().shared ~= false then show(groups.all) end
end
