local _, ns = ...
local L = ns.L

-- Cast bar designer (wish 02.12.2026). Built like the row designer of the damage meter: the
-- element list on the left (a dot shows or hides), the work area with grid and snapping and a
-- sample in real size x2 (the real parts from CastLayout.lua with a sample spell), a tag over the
-- picked element, a position bar (X, Y, align), undo and redo (also Ctrl+Z / Ctrl+Y), "Zurücksetzen",
-- the element's settings below (CastInspector.lua). On top: which bar, and "all like the player's".
local D = {}
ns.CastDesigner = D
if ns.CastBarModule then ns.CastBarModule.Designer = D end
local CL = ns.CastLayout
local Theme = ns.Theme
local C = Theme.color

local W, PAD, LIST_W = 960, 20, 190
local X0 = PAD + LIST_W + 12
local CANVAS_W, CANVAS_H = W - X0 - PAD, 170
D.CANVAS_W, D.X0, D.PAD, D.CANVAS_H = CANVAS_W, X0, PAD, CANVAS_H
local GRID, SNAP = 2, 3
local gridOn, snapOn = true, true
local win, canvas, sample, over, tag, undoBtn, redoBtn
local boxes, listRows, gridLines = {}, {}, {}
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
local history = { undo = {}, redo = {}, last = nil, key = nil }
local function resetHistory()
    history.undo, history.redo = {}, {}
    history.key = CL.LayoutKey(leaf)
    history.last = CL.Copy(lay())
end
local function restore(s) CL.Config().layouts[CL.LayoutKey(leaf)] = CL.Copy(s) end

local draw  -- below

-- Every change goes through here: into the history, onto the bars, into the sample.
local function apply(fromHistory)
    if not fromHistory then
        if history.key ~= CL.LayoutKey(leaf) or not history.last then resetHistory() end
        history.undo[#history.undo + 1] = history.last
        if #history.undo > 40 then table.remove(history.undo, 1) end
        history.redo = {}
        history.last = CL.Copy(lay())
    end
    if ns.CastBarModule then ns.CastBarModule:Apply() end
    if draw and win and win:IsShown() then draw() end
end
D.Change = apply

function D.Undo()
    if history.key ~= CL.LayoutKey(leaf) then resetHistory() return end
    local prev = table.remove(history.undo)
    if prev == nil then return end
    history.redo[#history.redo + 1] = CL.Copy(lay())
    restore(prev)
    history.last = CL.Copy(prev)
    apply(true)
end

function D.Redo()
    if history.key ~= CL.LayoutKey(leaf) then return end
    local nxt = table.remove(history.redo)
    if nxt == nil then return end
    history.undo[#history.undo + 1] = CL.Copy(lay())
    restore(nxt)
    history.last = CL.Copy(nxt)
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

-- Offsets after snapping: within SNAP of the anchor on it; with the grid on, on the grid.
local function snap(v)
    if not snapOn then return v end
    if math.abs(v) <= SNAP then return 0 end
    if gridOn then return math.floor(v / GRID + 0.5) * GRID end
    return v
end
D.Snap = snap

local function rect(r)
    local l, rt, t, b = r:GetLeft(), r:GetRight(), r:GetTop(), r:GetBottom()
    if not (l and rt and t and b) then return nil end
    return { l = l, r = rt, t = t, b = b, cx = (l + rt) / 2, cy = (t + b) / 2 }
end
D.Rect = rect
local function round(v) return math.floor(v + 0.5) end

-- A dropped element: texts and the shield take the nearest anchor (thirds) of their reference
-- and the offset from it; the icon takes the nearer side and its offset from the docked place.
-- Coordinates of the boxes and the sample's parts share the sample's scale: real pixels.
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
    local e = lay()[picked]
    local p = e.point or "CENTER"
    local v = p:match("^TOP") or p:match("^BOTTOM") or ""
    local h = p:match("LEFT$") or p:match("RIGHT$") or ""
    if where == "left" then h, e.x = "LEFT", 4
    elseif where == "hcenter" then h, e.x = "", 0
    elseif where == "right" then h, e.x = "RIGHT", -4
    elseif where == "top" then v, e.y = "TOP", 0
    elseif where == "vcenter" then v, e.y = "", 0
    elseif where == "bottom" then v, e.y = "BOTTOM", 0 end
    p = v .. h
    e.point = p == "" and "CENTER" or p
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

local function drawGrid()
    for _, t in ipairs(gridLines) do t:Hide() end
    if not gridOn or not sample then return end
    local step = GRID
    while step * scale < 8 do step = step * 2 end
    local px = step * scale
    local sl, st, kl, kt = sample:GetLeft(), sample:GetTop(), canvas:GetLeft(), canvas:GetTop()
    if not (sl and kl) then return end
    local ox, oy = (sl * scale - kl) % px, (kt - st * scale) % px
    local n = 0
    local function line(vertical, at)
        n = n + 1
        local t = gridLines[n]
        if not t then
            t = canvas:CreateTexture(nil, "BORDER")
            t:SetTexture(Theme.bar)
            gridLines[n] = t
        end
        t:SetVertexColor(C.hair[1], C.hair[2], C.hair[3], 0.45)
        t:ClearAllPoints()
        if vertical then
            t:SetPoint("TOPLEFT", canvas, "TOPLEFT", at, 0)
            t:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", at, 0)
        else
            t:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0, -at)
            t:SetPoint("TOPRIGHT", canvas, "TOPRIGHT", 0, -at)
        end
        Theme:PixelLine(t, not vertical)
        t:Show()
    end
    local x = ox
    while x < CANVAS_W and n < 200 do line(true, x) x = x + px end
    local y = oy
    while y < CANVAS_H and n < 300 do line(false, y) y = y + px end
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

-- Grid and snapping switches (the list lives in CastInspector.lua).
function D.Grid(v) if v ~= nil then gridOn = v drawGrid() end return gridOn end
function D.Snapping(v) if v ~= nil then snapOn = v end return snapOn end
D.listRows = listRows

local function build()
    local UI = ns.UI
    win = UI.Dialog("Zauberleisten-Designer", "Symbol, Name, Restzeit, Funke und Schild anordnen", W, 620, true)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetToplevel(true)
    UI.ArrowKeys(win, function(dx, dy) return D.Nudge(dx, dy) end)
    local arrows = win:GetScript("OnKeyDown")
    win:SetScript("OnKeyDown", function(self, key)
        if not InCombatLockdown() and IsControlKeyDown and IsControlKeyDown() and (key == "Z" or key == "Y") then
            if key == "Z" then D.Undo() else D.Redo() end
            self:SetPropagateKeyboardInput(false)
            return
        end
        if arrows then arrows(self, key) end
    end)
    local choices = {}
    for _, k in ipairs(CL.KEYS) do choices[#choices + 1] = { k, CL.LABELS[k] } end
    local which = UI.Choice(win, choices, function() return leaf end, D.SetLeaf)
    which:SetPoint("TOPLEFT", PAD, -58)
    local shared = UI.Check(win, 230, "Alle wie die des Spielers", function() return CL.Config().shared ~= false end,
        function(v) CL.Config().shared = v end, function() D.SetLeaf(leaf) apply(true) end)
    shared:SetPoint("LEFT", which, "RIGHT", 14, 0)
    local reset = UI.Button(win, "Zurücksetzen", 120, function() D.Reset() end)
    reset:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD, -58)
    redoBtn = UI.Button(win, "Wiederholen", 104, function() D.Redo() end)
    redoBtn:SetPoint("RIGHT", reset, "LEFT", -12, 0)
    undoBtn = UI.Button(win, "Rückgängig", 104, function() D.Undo() end)
    undoBtn:SetPoint("RIGHT", redoBtn, "LEFT", -6, 0)
    if D.Inspector then D.Inspector.BuildList(win, UI, PAD, LIST_W) end
    canvas = CreateFrame("Frame", nil, win)
    canvas:SetPoint("TOPLEFT", X0, -96)
    canvas:SetSize(CANVAS_W, CANVAS_H)
    canvas:SetClipsChildren(true)
    Theme:Plate(canvas, { radius = Theme.radius.nest, fill = C.wellDeep, ring = C.hair, keepRing = true })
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
