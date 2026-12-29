local ns = BoroUI_NS
local L = ns.L

-- The power bar (mana, rage, energy) as an element of the unit frame designer: a row in the list, a
-- box on the stage and its own fields. Its height is the frame's setting `power`; the rest is stored
-- in elements.powerbar and read by OF.Geometry, OF.PowerBarColor and the layout (OwnFrames.lua).
local OF = ns.OwnFramesModule
local D, K = OF.Designer, ns.DesignKit
local Theme = ns.Theme
local C = Theme.color
local P = { picked = false }
D.Power = P

local row, box, panel, parts

local function setting() return OF.FrameConfig(D.Current()) end
local function entry() return OF.PowerEntry(setting()) end
-- The target's target has no power bar.
local function has() return D.Current() ~= "tot" end
local function isOn() return setting().power > 0 end
-- The size field "power" of the setting shown now: raid tiers have another upper limit.
local function sizeField(key)
    for _, field in ipairs(OF.SizeFields(key)) do if field[1] == "power" then return field end end
end

-- merge: steps with the same key are one undo step.
local function apply(merge)
    D.Apply(false, merge and ("powerbar:%s:%s"):format(D.Current(), merge))
    D.redraw()
end
local function set(field)
    return function(v) D.Get.entry("powerbar", true)[field] = v end
end

-- Off is height 0, as in the size fields; the height before comes back when switched on again.
local function show(on)
    local o = setting()
    if on == isOn() then return end
    if on then
        o.power = entry().keep or OF.PowerDefault(D.Current())
        if entry().keep then set("keep")(nil) end
    else
        set("keep")(o.power)
        o.power = 0
    end
end

local function reset()
    local o = setting()
    if type(o.elements) == "table" then o.elements.powerbar = nil end
    o.power = OF.PowerDefault(D.Current())
    apply()
end

-- Row, box and fields for the state now.
function P.Sync()
    local win, _, _, preview = D._state()
    if not (win and row) then return end
    if D.Picked() or D.Cast.picked or not has() or P.key ~= D.Current() then P.picked = false end
    local on, g = has() and isOn(), OF.Geometry(D.Current())
    row:SetShown(has())
    row.dotOn:SetShown(on)
    row.sel:SetShown(P.picked)
    Theme:SetRole(row.fs, P.picked and "labelBold" or "label", P.picked and C.lite or (on and C.text or C.dimmer))
    box:SetShown(on)
    if on then
        local s = D.Scale()
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", preview, "TOPLEFT", g.powerX * s, g.powerY * s)
        box:SetSize(g.powerW * s, g.power * s)
        K.PaintGlass(box, P.picked, box.over and not P.picked)
    end
    panel:SetShown(P.picked)
    if not P.picked then return end
    D._inspector:SetShown(false)
    local S, tier = OF.StyleFor(D.Current()), OF.IsTierKey(D.Current())
    local round, slant = S.round == true, S.slant == true
    for _, part in ipairs(parts.shown) do part:SetShown(on) end
    for _, part in ipairs(parts.height) do part:SetShown(on and not tier) end
    for _, part in ipairs(parts.tierHeight) do part:SetShown(on and tier) end
    for _, part in ipairs(parts.place) do part:SetEnabled(not (round or slant)) end
    for _, part in ipairs(parts.all) do part:Refresh() end
    -- Without a portrait the bar's top 4 lie hidden under the health bar.
    local seen = g.bare and g.power - 4 or g.power
    local text = round and L("Im Design „Rund“ bilden Lebens- und Kraftbalken einen Körper: Breite, Ausrichtung und Abstand sind dort fest.")
        or slant and L("In den Designs „Plakat 1“ und „Plakat 2“ folgt der Kraftbalken der Schräge des Lebensbalkens: Breite, Ausrichtung und Abstand sind dort fest.") or ""
    if on and round and seen ~= setting().power then
        text = L("Zu flach für das Design „Rund“: der Balken ist dort %s hoch."):format(Theme.Px(seen)) .. "\n" .. text
    end
    parts.note:SetText(on and text or "")
    parts.flow.Layout()
end

function P.Pick()
    if not has() then return end
    D.Cast.picked = false
    D.Pick(nil)
    P.picked, P.key = true, D.Current()
    D.Cast.Sync()
    P.Sync()
end

-- The wheel over the picked bar: its height.
local function wheel(dir)
    local o, field = setting(), sizeField(D.Current())
    local v = math.max(1, math.min(field[4], o.power + (dir > 0 and 1 or -1)))
    if v == o.power then return end
    o.power = v
    apply("height")
end

local COLORS = { { "all", "Wie alle Fenster" }, { "type", "Nach Kraftart" }, { "class", "Klassenfarbe" }, { "accent", "Akzent" } }
for _, c in ipairs(OF.BUFFBAR_COLORS) do COLORS[#COLORS + 1] = c end
COLORS[#COLORS + 1] = { "custom", "Eigene Farbe" }

local function build()
    local UI = ns.UI
    local win, _, _, preview = D._state()
    local list, inspector = D._list, D._inspector

    row = K.ListRow(list, { height = 20, hover = true, tip = true, onDot = function()
        show(not isOn())
        apply()
    end })
    row:SetPoint("BOTTOMLEFT", 6, 82)  -- over the row of the cast bar
    row:SetPoint("RIGHT", list, "RIGHT", -6, 0)
    row.fs:SetText(L("Kraftbalken"))
    row:SetScript("OnClick", P.Pick)

    box = CreateFrame("Button", nil, preview)
    box:SetFrameLevel(preview:GetFrameLevel() + 38)  -- over the cast bar's place, under the texts' boxes
    box.plate = Theme:Plate(box, { radius = Theme.radius.control, fill = C.pitch, alpha = 0, ring = C.ctlEdge, keepRing = true })
    box:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    box:SetScript("OnClick", function(self, button)
        if button == "RightButton" then D.AddMenu(self) else P.Pick() end
    end)
    box:SetScript("OnMouseWheel", function(_, dir) if P.picked then wheel(dir) end end)
    -- Row and box light up together.
    local function hover(over)
        return function()
            box.over = over
            row.hover:SetShown(over and not P.picked)
            K.PaintGlass(box, P.picked, over and not P.picked)
        end
    end
    for _, b in ipairs({ row, box }) do
        b:SetScript("OnEnter", hover(true))
        b:SetScript("OnLeave", hover(false))
    end

    panel = CreateFrame("Frame", nil, win)
    panel:SetPoint("TOPLEFT", inspector, "TOPLEFT", 0, 0)
    panel:SetSize(inspector:GetWidth(), inspector:GetHeight())
    panel:Hide()
    local flow = K.Flow(panel, 16, -14)
    local wide = inspector:GetWidth() - 32
    flow.Row(36, { UI.FieldHead(panel, "Kraftbalken") })
    local check = UI.Check(panel, 100, "Zeigen", isOn, show, function() apply() end)
    flow.Row(36, { check, 0, 1 }, { UI.Button(panel, "Element zurücksetzen", 200, reset), 108 })
    local function heightField(key)
        local field = sizeField(key)
        local st = OF.SizeStepper(UI, panel, D.Current, field, function() apply("height") end)
        return { flow.Field("Höhe", st), st }
    end
    local height, tierHeight = heightField("player"), heightField("raid20")
    local color = UI.Dropdown(panel, 200, function()
        local out = {}
        for _, c in ipairs(COLORS) do if c[1] ~= "class" or OF.HasClass(D.Current()) then out[#out + 1] = c end end
        return out
    end, function()
        -- Copied to a frame without a class: the colour it shows there.
        local v = entry().color or "all"
        return v == "class" and not OF.HasClass(D.Current()) and "type" or v
    end, function(v)
        -- "Eigene Farbe" starts with the colour shown now.
        if v == "custom" and not entry().rgb then set("rgb")(ns.Copy(OF.PowerBarColor("player", D.Current()))) end
        set("color")(v ~= "all" and v or nil)
    end, function() apply() end)
    local colorLabel = flow.Field("Farbe", color)
    local swatch = UI.ColorSwatch(panel, function() return OF.PowerBarColor("player", D.Current()) end, function(rgb)
        set("rgb")(rgb)
        set("color")("custom")
    end, function() apply("rgb") end, function() return entry().color == "custom" end)
    flow.Row(34, { swatch, 108 })
    local texture = UI.Dropdown(panel, 200, function()
        local out = ns.Look:BarChoices()
        table.insert(out, 1, { "health", "Wie Lebensbalken" })
        return out
    end, function() return entry().texture or "health" end,
        function(v) set("texture")(v ~= "health" and v or nil) end, function() apply() end)
    local textureLabel = flow.Field("Textur", texture)
    local width = UI.Stepper(panel, function() return entry().width or 100 end,
        function(v) set("width")(v < 100 and v or nil) end, 20, 100, 5,
        function(v) return ("%d\194\160%%"):format(v) end, function() apply("width") end, { edit = true })
    local widthLabel = flow.Field("Breite", width)
    local align = UI.Choice(panel, { { "LEFT", "Links" }, { "CENTER", "Mitte" }, { "RIGHT", "Rechts" } },
        function() return entry().align or "LEFT" end, function(v) set("align")(v ~= "LEFT" and v or nil) end,
        function() apply() end)
    align:FitTo(200)
    local alignLabel = flow.Field("Platz", align)
    local gap = UI.Stepper(panel, function() return entry().gap or 1 end,
        function(v) set("gap")(v ~= 1 and v or nil) end, 0, 6, 1, Theme.Px, function() apply("gap") end, { edit = true })
    local gapLabel = flow.Field("Abstand", gap)
    local note = flow.Text(C.dimmer, "hint", wide)
    local text = UI.Button(panel, "Kraft-Text bearbeiten", wide, function() D.Pick("power") end)
    flow.Row(36, { text })
    parts = { flow = flow, note = note, height = height, tierHeight = tierHeight, place = { width, align, gap },
        shown = { colorLabel, color, swatch, textureLabel, texture, widthLabel, width, alignLabel, align, gapLabel, gap, text },
        all = { check, height[2], tierHeight[2], color, swatch, texture, width, align, gap } }
    P.row, P.box, P.panel, P.fields = row, box, panel, { show = check, height = height[2], tierHeight = tierHeight[2],
        color = color, swatch = swatch, texture = texture, width = width, align = align, gap = gap, text = text,
        note = note, flow = flow }  -- tests
    P.Reset = reset
end

-- The designer redraws: follow.
local afterDraw = D.afterDraw
D.afterDraw = function()
    afterDraw()
    P.Sync()
end
-- Built with the designer's window, on its first opening.
local open = D.Open
function D.Open(k)
    open(k)
    if not row and D._state() then build() end
    P.Sync()
end
