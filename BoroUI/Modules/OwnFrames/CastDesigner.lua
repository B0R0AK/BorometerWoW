local _, ns = ...
local L = ns.L

-- Cast bar designer: element list, work area with grid and snapping, sample, undo and redo.
local D = {}
ns.CastDesigner = D
if ns.CastBarModule then ns.CastBarModule.Designer = D end
local CL = ns.CastLayout
local Theme = ns.Theme
local C = Theme.color

local W, PAD, LIST_W = 960, 20, 190
local X0 = PAD + LIST_W + 12
local CANVAS_W, CANVAS_H = W - X0 - PAD, 210
D.CANVAS_W, D.X0, D.PAD, D.CANVAS_H = CANVAS_W, X0, PAD, CANVAS_H
local GRID, SNAP = 2, 3
local gridOn, snapOn = true, true
local K = ns.DesignKit  -- Options/DesignKit.lua
local win, canvas, sample, over, tag, undoBtn, redoBtn, grid
local boxes, listRows = {}, {}
local picked, leaf, probe = nil, "player", "cast"
local scale = 2
D.ELEMENTS = { { key = "bar", label = "Balken" }, { key = "icon", label = "Zaubersymbol" },
    { key = "name", label = "Zaubername" }, { key = "time", label = "Restzeit" }, { key = "spark", label = "Funke" },
    { key = "shield", label = "Schild „nicht unterbrechbar“" }, { key = "latency", label = "Latenz (nur Spieler)" } }
local LABEL = {}
for _, e in ipairs(D.ELEMENTS) do LABEL[e.key] = e.label end
local MOVABLE = { icon = true, name = true, time = true, shield = true }
D.MOVABLE = MOVABLE
local SAMPLE_SPELL = 116  -- Frostbolt

local function lay() return CL.Layout(leaf) end
D.Layout = lay
function D.Leaf() return leaf end
function D.Picked() return picked end
function D.Probe() return probe end

-- History: copies of the edited layout, per layout key.
local function restore(s) CL.Config().layouts[CL.LayoutKey(leaf)] = CL.Copy(s) end
local history = K.History(function() return CL.Copy(lay()) end, restore, CL.Copy)
local function resetHistory() history:Reset(CL.LayoutKey(leaf)) end

local draw  -- below

-- Every change: into the history, onto the bars, into the sample.
local function apply(fromHistory)
    if not fromHistory then
        if history.key ~= CL.LayoutKey(leaf) or not history.last then resetHistory() end
        history:Record()
    end
    if ns.CastBarModule then ns.CastBarModule:Apply() end
    if draw and win and win:IsShown() then draw() end
end
D.Change = apply

function D.Undo()
    if history.key ~= CL.LayoutKey(leaf) then resetHistory() return end
    if not history:Undo() then return end
    apply(true)
end

function D.Redo()
    if history.key ~= CL.LayoutKey(leaf) then return end
    if not history:Redo() then return end
    apply(true)
end

function D.Reset()
    CL.Config().layouts[CL.LayoutKey(leaf)] = CL.Default(false)
    apply()
end

function D.SetLeaf(k)
    leaf = k
    picked = nil
    resetHistory()
    if draw and win and win:IsShown() then draw() end
end
function D.SetProbe(v) probe = v if draw and win and win:IsShown() then draw() end end

function D.Pick(key)
    picked = key
    if draw and win and win:IsShown() then draw() end
end

local function shownOf(key)
    local e = lay()[key]
    return key == "bar" or (type(e) == "table" and e.show ~= false)
end

function D.ToggleShown(key)
    local e = lay()[key]
    if key == "bar" or type(e) ~= "table" then return end
    e.show = not (e.show ~= false)
    apply()
end

-- Snaps an offset to the anchor or the grid.
local function snap(v) return K.SnapOffset(v, snapOn, gridOn, SNAP, GRID) end
D.Snap = snap

local function rect(r)
    local l, rt, t, b = r:GetLeft(), r:GetRight(), r:GetTop(), r:GetBottom()
    if not (l and rt and t and b) then return nil end
    return { l = l, r = rt, t = t, b = b, cx = (l + rt) / 2, cy = (t + b) / 2 }
end
D.Rect = rect
local function round(v) return math.floor(v + 0.5) end

-- A dropped element: texts and shield take the nearest anchor, the icon the nearer side.
function D.Drop(key)
    local b = boxes[key]
    local e = lay()[key]
    if not (b and type(e) == "table") then return false end
    local br = rect(b)
    if key == "icon" then
        local cr = rect(sample)
        if not (br and cr) then return false end
        e.side = br.cx < cr.cx and "left" or "right"
        e.x = snap(round(e.side == "left" and (br.l - cr.l) or (br.r - cr.r)))
        e.y = snap(round(br.cy - cr.cy))
        return true
    end
    local ref = (key == "shield" and e.on == "icon" and lay().icon.show) and sample.icon or sample.bar
    local rr = rect(ref)
    if not (br and rr) then return false end
    local w, h = rr.r - rr.l, rr.t - rr.b
    local horiz = (br.cx < rr.l + w / 3) and "LEFT" or ((br.cx > rr.r - w / 3) and "RIGHT" or "")
    local vert = (br.cy > rr.t - h / 3) and "TOP" or ((br.cy < rr.b + h / 3) and "BOTTOM" or "")
    local point = vert .. horiz
    e.point = point == "" and "CENTER" or point
    local ax = horiz == "LEFT" and rr.l or (horiz == "RIGHT" and rr.r or rr.cx)
    local bx = horiz == "LEFT" and br.l or (horiz == "RIGHT" and br.r or br.cx)
    local ay = vert == "TOP" and rr.t or (vert == "BOTTOM" and rr.b or rr.cy)
    local by = vert == "TOP" and br.t or (vert == "BOTTOM" and br.b or br.cy)
    e.x, e.y = snap(round(bx - ax)), snap(round(by - ay))
    return true
end

-- Arrow keys: the picked element 1 px (Shift: 10 px).
function D.Nudge(dx, dy)
    if not (picked and MOVABLE[picked]) or not (win and win:IsShown()) then return false end
    local e = lay()[picked]
    e.x, e.y = (e.x or 0) + dx, (e.y or 0) + dy
    apply()
    return true
end

-- Align the picked text or shield on its reference: left, centre, right; top, middle, bottom.
function D.Align(where)
    if not (picked and MOVABLE[picked] and picked ~= "icon") then return end
    K.AlignPoint(lay()[picked], where)
    apply()
end

-- Sample ------------------------------------------------------------------------------------------
local function ownerFrame()
    local OF = ns.OwnFramesModule
    return OF and OF.GetFrame and OF.GetFrame(leaf == "boss" and "boss1" or leaf)
end

local function paintSample(l, w)
    local s = sample
    local barW = CL.Apply(s, l, w, leaf == "player")
    local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(SAMPLE_SPELL)
    s.icon:SetTexture(tex or "Interface\\Icons\\Spell_Frost_FrostBolt02")
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(SAMPLE_SPELL)
    s.name:SetText((type(name) == "string" and not ns.IsSecret(name)) and name or L("Zauber"))
    s.time:SetText("1.4")
    s.bar:SetMinMaxValues(0, 1)
    s.bar:SetValue(probe == "failed" and 1 or 0.6)
    local col = CL.Color(probe == "locked" and "locked" or (probe == "channel" and "channel" or "cast"))
    s.bar:GetStatusBarTexture():SetVertexColor(col[1], col[2], col[3], 1)
    s.shield:SetAlpha((probe == "locked" and s.shield.on) and 1 or 0)
    s.spark:SetShown(s.spark.on and probe ~= "failed" and probe ~= "done")
    local f = (probe == "failed" or probe == "done") and CL.Color(probe)
    s.flash:SetShown(f and true or false)
    if f then
        s.flash:SetVertexColor(f[1], f[2], f[3], 1)
        s.flash:SetAlpha(probe == "failed" and 1 or 0.8)
        if probe == "failed" then s.name:SetText(_G.INTERRUPTED or L("Unterbrochen")) end
    end
    s.latency:ClearAllPoints()
    s.latency:SetPoint("TOPRIGHT", s.bar, "TOPRIGHT", 0, 0)
    s.latency:SetPoint("BOTTOMRIGHT", s.bar, "BOTTOMRIGHT", 0, 0)
    s.latency:SetWidth(math.max(2, barW * 0.12))
    s.latency:SetShown(s.latency.on and probe ~= "failed")
    -- Hidden elements stay as ghosts in the sample, so they can be picked again.
    for _, k in ipairs({ "icon", "name", "time" }) do s[k]:SetShown(true) s[k]:SetAlpha(shownOf(k) and 1 or 0.3) end
end

-- Grid lines from the sample's top left corner.
local function drawGrid()
    if not (grid and sample) then return end
    local sl, st = sample:GetLeft(), sample:GetTop()
    grid:Draw(gridOn, sl and sl * scale, st and st * scale, K.GridPx(GRID, scale))
end

local REGION = { bar = "bar", icon = "icon", name = "name", time = "time", spark = "spark", shield = "shield",
    latency = "latency" }

draw = function()
    local l = lay()
    local w = CL.Width(leaf, ownerFrame())
    scale = math.max(0.5, math.min(2, (CANVAS_W - 40) / w, (CANVAS_H - 40) / math.max(20, l.height * 2.5)))
    sample:SetScale(scale)
    sample:SetWidth(w)
    paintSample(l, w)
    for key, b in pairs(boxes) do
        if not b.dragging then
            b:ClearAllPoints()
            b:SetAllPoints(sample[REGION[key]])
        end
        local show = key ~= "latency" or leaf == "player"
        b:SetShown(show)
        b.plate:SetRing(picked == key and C.gold or (b.over and C.ctlEdgeHi or C.ctlEdge))
    end
    drawGrid()
    local b = picked and boxes[picked]
    if b and b:IsShown() then
        local e = l[picked]
        local text = L(LABEL[picked])
        if MOVABLE[picked] then text = ("%s  ·  %d, %d"):format(text, e.x or 0, e.y or 0) end
        tag.fs:SetText(text)
        tag:SetSize((tag.fs:GetStringWidth() or 60) + 14, 18)
        tag:ClearAllPoints()
        tag:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 0, 3)
        tag:Show()
    else
        tag:Hide()
    end
    for i, r in ipairs(listRows) do
        local el = D.ELEMENTS[i]
        local sel = picked == el.key
        Theme:SetRole(r.fs, sel and "labelBold" or "label", sel and C.lite or (shownOf(el.key) and C.text or C.dimmer))
        r.sel:SetShown(sel)
        r.dotOn:SetShown(shownOf(el.key))
        r.dot:SetShown(el.key ~= "bar")
    end
    undoBtn:SetAlpha(#history.undo > 0 and 1 or 0.4)
    redoBtn:SetAlpha(#history.redo > 0 and 1 or 0.4)
    if D.Inspector then D.Inspector.Refresh() end
end
function D.Refresh() if win and win:IsShown() then draw() end end

local function box(key)
    local b = CreateFrame("Button", nil, over)
    b:RegisterForClicks("LeftButtonUp")
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.15, ring = C.ctlEdge, keepRing = true })
    b:SetScript("OnEnter", function() b.over = true if picked ~= key then b.plate:SetRing(C.ctlEdgeHi) end end)
    b:SetScript("OnLeave", function() b.over = false if picked ~= key then b.plate:SetRing(C.ctlEdge) end end)
    if MOVABLE[key] then
        b:SetMovable(true)
        b:SetClampedToScreen(true)
        b:SetScript("OnMouseDown", function(self)
            picked = key
            self.dragging = true
            self:StartMoving()
            -- The real part follows the box while it is dragged.
            local r = sample[REGION[key]]
            r:ClearAllPoints()
            r:SetPoint("CENTER", self, "CENTER", 0, 0)
        end)
        b:SetScript("OnMouseUp", function(self)
            self:StopMovingOrSizing()
            self.dragging = false
            if D.Drop(key) then apply() else draw() end
        end)
    else
        b:SetScript("OnClick", function() D.Pick(key) end)
    end
    boxes[key] = b
    return b
end

-- Grid and snapping switches.
function D.Grid(v) if v ~= nil then gridOn = v drawGrid() end return gridOn end
function D.Snapping(v) if v ~= nil then snapOn = v end return snapOn end
D.listRows = listRows

local function build()
    local UI = ns.UI
    win = UI.Dialog("Zauberleisten-Designer", nil, W, 620, true)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetToplevel(true)
    -- Arrow keys, Ctrl+Z / Ctrl+Y undo and redo.
    K.Keys(win, { nudge = function(dx, dy) return D.Nudge(dx, dy) end, undo = function() D.Undo() end,
        redo = function() D.Redo() end })
    local choices = {}
    for _, k in ipairs(CL.KEYS) do choices[#choices + 1] = { k, CL.LABELS[k] } end
    local which = UI.Choice(win, choices, function() return leaf end, D.SetLeaf)
    -- Choice, switch, undo, redo and reset stand in the head beside the title: more height for the preview.
    which:FitTo(150)
    which:SetPoint("LEFT", win.titleText, "RIGHT", 14, 3)
    local shared = UI.Check(win, 200, "Alle wie die des Spielers", function() return CL.Config().shared ~= false end,
        function(v) CL.Config().shared = v end, function() D.SetLeaf(leaf) apply(true) end)
    shared:SetPoint("LEFT", which, "RIGHT", 10, 0)
    local reset = UI.Button(win, "Zurücksetzen", 104, function() D.Reset() end)
    -- Left of the close button.
    reset:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD - 28, -12)
    redoBtn = UI.Button(win, "Wiederholen", 96, function() D.Redo() end)
    redoBtn:SetPoint("RIGHT", reset, "LEFT", -8, 0)
    undoBtn = UI.Button(win, "Rückgängig", 96, function() D.Undo() end)
    undoBtn:SetPoint("RIGHT", redoBtn, "LEFT", -6, 0)
    if D.Inspector then D.Inspector.BuildList(win, UI, PAD, LIST_W) end
    canvas = CreateFrame("Frame", nil, win)
    canvas:SetPoint("TOPLEFT", X0, -56)
    canvas:SetSize(CANVAS_W, CANVAS_H)
    canvas:SetClipsChildren(true)
    canvas.well = Theme:Plate(canvas, { radius = Theme.radius.nest, fill = C.wellDeep, ring = false })
    -- How the preview works, in its lower left corner.
    canvas.hint = Theme:Text(canvas, nil, C.dimmer, "hint")
    canvas.hint:SetPoint("BOTTOMLEFT", 10, 8)
    canvas.hint:SetText(L("Symbol, Name, Restzeit, Funke und Schild anordnen"))
    grid = K.Grid(canvas, CANVAS_W, CANVAS_H)
    sample = CreateFrame("Frame", nil, canvas)
    sample:SetPoint("CENTER")
    CL.BuildParts(sample)
    over = CreateFrame("Frame", nil, sample)
    over:SetAllPoints(sample)
    over:SetFrameLevel(sample.top:GetFrameLevel() + 5)
    for _, el in ipairs(D.ELEMENTS) do box(el.key) end
    tag = CreateFrame("Frame", nil, canvas)
    tag:SetFrameLevel(canvas:GetFrameLevel() + 40)
    Theme:Plate(tag, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.92, ring = C.gold })
    tag.fs = Theme:Text(tag, nil, C.lite, "hint")
    tag.fs:SetPoint("CENTER")
    tag:Hide()
    D.win, D.canvas = win, canvas
    if D.Inspector then D.Inspector.Build(win, UI, which, shared) end
    win:HookScript("OnShow", function()
        resetHistory()
        draw()
    end)
end

function D.Open(key)
    if not win then build() end
    if key then leaf = CL.Norm(key) picked = nil end
    win:ClearAllPoints()
    win:SetPoint("CENTER")
    win:Show()
    win:Raise()
    draw()
end

function D._state() return win, boxes, sample end  -- tests
