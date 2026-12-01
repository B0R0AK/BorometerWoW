local _, ns = ...
local L = ns.L

-- Row designer for Blizzard's damage meter (wish 01.12.2026: "den Blizzard Damage Meter als
-- Designersystem zusammenbauen"). Blizzard lays a row out in UpdateStyle (icon left, bar beside
-- it, name left, value right; DamageMeterEntry.lua); BoroUI's post-hook (Entries.lua, restyle)
-- then places the same parts by the row settings:
--   icon   shown or not, left or right, size (0 = row height)
--   bar    full row height, or a strip at the bottom or top, with a gap to the icon
--   name   anchor point of the row and offset (dragged in the designer)
--   value  the same
-- Only places and sizes: the texts and values stay Blizzard's (secret in combat), and row height,
-- window size and row count stay in Edit Mode. Main rows only; the breakdown keeps its layout.
local DMS = ns.DamageMeterSkin
local Theme = ns.Theme
local C = Theme.color

local function cfg() return ns.Config:Get("meter") end
local function row() return cfg().row end

local function justifyOf(point)
    if point:find("LEFT") then return "LEFT" elseif point:find("RIGHT") then return "RIGHT" end
    return "CENTER"
end

local designed = setmetatable({}, { __mode = "k" })

function DMS.ApplyRowDesign(entry)
    local r = row()
    if not (r and r.on) then
        -- Switched off: hand the row back to Blizzard's own layout once.
        if designed[entry] then
            designed[entry] = nil
            if ns.Skin.IsWidget(entry.Icon) then entry.Icon:SetAlpha(1) end
            if type(entry.UpdateStyle) == "function" then entry:UpdateStyle() end
        end
        return
    end
    designed[entry] = true
    local bar = entry.StatusBar
    if not bar then return end
    local h = entry:GetHeight() or 20
    local w = entry:GetWidth() or 200
    -- Icon.
    local iconFrame = ns.Skin.IsWidget(entry.Icon) and entry.Icon or nil
    local iconOn = iconFrame and iconFrame:IsShown() and r.icon.show ~= false
    if iconFrame then
        iconFrame:SetAlpha(iconOn and 1 or 0)
        local s = (r.icon.size or 0) > 0 and r.icon.size or h
        iconFrame:SetSize(s, s)
        local side = r.icon.side == "right" and "RIGHT" or "LEFT"
        iconFrame:ClearAllPoints()
        iconFrame:SetPoint(side, entry, side, 0, 0)
    end
    -- Bar.
    local gap = r.bar.gap or 2
    bar:ClearAllPoints()
    if iconOn and r.icon.side ~= "right" then
        bar:SetPoint("LEFT", iconFrame, "RIGHT", gap, 0)
    else
        bar:SetPoint("LEFT", entry, "LEFT", 0, 0)
    end
    if iconOn and r.icon.side == "right" then
        bar:SetPoint("RIGHT", iconFrame, "LEFT", -gap, 0)
    else
        bar:SetPoint("RIGHT", entry, "RIGHT", -1, 0)
    end
    local mode = r.bar.mode or "full"
    if mode == "bottom" then
        bar:SetPoint("BOTTOM", entry, "BOTTOM", 0, 1)
        bar:SetHeight(math.max(1, r.bar.h or 4))
    elseif mode == "top" then
        bar:SetPoint("TOP", entry, "TOP", 0, -1)
        bar:SetHeight(math.max(1, r.bar.h or 4))
    else
        bar:SetPoint("TOP", entry, "TOP", 0, -1)
        bar:SetPoint("BOTTOM", entry, "BOTTOM", 0, 1)
    end
    -- Texts.
    for _, key in ipairs({ "name", "value" }) do
        local fs = key == "name" and bar.Name or bar.Value
        local e = r[key]
        if fs and e then
            fs:ClearAllPoints()
            fs:SetPoint(e.point, entry, e.point, e.x or 0, e.y or 0)
            fs:SetJustifyH(justifyOf(e.point))
            if key == "name" then
                fs:SetWidth(math.max(40, w * 0.6))
                fs:SetWordWrap(false)
            end
        end
    end
end

-- Designer -----------------------------------------------------------------------------------------
local D = {}
DMS.RowDesigner = D
local win, canvas, sample, boxes, inspector, refresh
local picked
local SAMPLE_W, SAMPLE_H, SCALE = 260, 24, 2

local function apply()
    if DMS.ApplyRows then DMS.ApplyRows() end
end

local function touch()
    row().on = true
end

-- Where a text of the sample sits (scaled), from its point and offset.
local function placeText(b, e)
    b:ClearAllPoints()
    b:SetPoint(e.point, sample, e.point, (e.x or 0) * SCALE, (e.y or 0) * SCALE)
end

local function drawSample()
    local r = row()
    local H, W = SAMPLE_H * SCALE, SAMPLE_W * SCALE
    sample:SetSize(W, H)
    local iconOn = r.icon.show ~= false
    local s = ((r.icon.size or 0) > 0 and r.icon.size or SAMPLE_H) * SCALE
    local ib = boxes.icon
    ib:SetSize(s, s)
    ib:ClearAllPoints()
    local side = r.icon.side == "right" and "RIGHT" or "LEFT"
    ib:SetPoint(side, sample, side, 0, 0)
    ib:SetAlpha(iconOn and 1 or 0.35)
    -- Bar.
    local bb = boxes.bar
    bb:ClearAllPoints()
    local gap = (r.bar.gap or 2) * SCALE
    if iconOn and side == "LEFT" then bb:SetPoint("LEFT", ib, "RIGHT", gap, 0) else bb:SetPoint("LEFT", sample, "LEFT", 0, 0) end
    if iconOn and side == "RIGHT" then bb:SetPoint("RIGHT", ib, "LEFT", -gap, 0) else bb:SetPoint("RIGHT", sample, "RIGHT", 0, 0) end
    local mode = r.bar.mode or "full"
    if mode == "bottom" then
        bb:SetPoint("BOTTOM", sample, "BOTTOM", 0, SCALE)
        bb:SetHeight(math.max(1, r.bar.h or 4) * SCALE)
    elseif mode == "top" then
        bb:SetPoint("TOP", sample, "TOP", 0, -SCALE)
        bb:SetHeight(math.max(1, r.bar.h or 4) * SCALE)
    else
        bb:SetPoint("TOP", sample, "TOP", 0, -SCALE)
        bb:SetPoint("BOTTOM", sample, "BOTTOM", 0, SCALE)
    end
    placeText(boxes.name, r.name)
    placeText(boxes.value, r.value)
    boxes.name.text:SetFont(Theme.bodyBold, (cfg().nameSize or 12.5) * SCALE, "")
    boxes.value.text:SetFont(Theme.display, (cfg().valueSize or 14) * SCALE, "")
    for _, k in ipairs({ "name", "value" }) do
        local b = boxes[k]
        b:SetSize((b.text:GetStringWidth() or 60) + 8, (b.text:GetStringHeight() or 20) + 4)
    end
    for k, b in pairs(boxes) do
        if b.plate then b.plate:SetRing(picked == k and C.gold or C.ctlEdge) end
    end
end

-- Dropped text: the nearest anchor of the row (thirds) and the offset from it, unscaled.
local function dropText(key, b)
    local sl, sr, st, sb = sample:GetLeft(), sample:GetRight(), sample:GetTop(), sample:GetBottom()
    local bl, br, bt, bbm = b:GetLeft(), b:GetRight(), b:GetTop(), b:GetBottom()
    if not (sl and bl) then return end
    local cx, cy = (bl + br) / 2, (bt + bbm) / 2
    local W, H = sr - sl, st - sb
    local horiz = (cx < sl + W / 3) and "LEFT" or ((cx > sr - W / 3) and "RIGHT" or "")
    local vert = (cy > st - H / 3) and "TOP" or ((cy < sb + H / 3) and "BOTTOM" or "")
    local point = (vert .. horiz)
    if point == "" then point = "CENTER" end
    local ax = horiz == "LEFT" and sl or (horiz == "RIGHT" and sr or (sl + sr) / 2)
    local bx = horiz == "LEFT" and bl or (horiz == "RIGHT" and br or cx)
    local ay = vert == "TOP" and st or (vert == "BOTTOM" and sb or (st + sb) / 2)
    local by = vert == "TOP" and bt or (vert == "BOTTOM" and bbm or cy)
    local e = row()[key]
    e.point = point
    e.x = math.floor((bx - ax) / SCALE + 0.5)
    e.y = math.floor((by - ay) / SCALE + 0.5)
end

local function box(key, parent)
    local b = CreateFrame("Button", nil, parent)
    b:RegisterForClicks("LeftButtonUp")
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.35, ring = C.ctlEdge, keepRing = true })
    b:SetScript("OnClick", function() picked = key drawSample() refresh() end)
    return b
end

local function build()
    local UI = ns.UI
    win = UI.Dialog("Zeilen-Designer", "Damage Meter: Symbol, Balken, Name und Wert einer Zeile anordnen", 640, 470, true)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetToplevel(true)
    canvas = CreateFrame("Frame", nil, win)
    canvas:SetPoint("TOPLEFT", 20, -60)
    canvas:SetSize(600, 120)
    canvas:SetClipsChildren(true)
    Theme:Plate(canvas, { radius = Theme.radius.nest, fill = C.wellDeep, ring = C.hair, keepRing = true })
    sample = CreateFrame("Frame", nil, canvas)
    sample:SetPoint("CENTER")
    Theme:Plate(sample, { radius = 0, fill = C.comb, ring = false })
    boxes = {}
    -- Bar: a fill at 70 % in the class colour sample.
    boxes.bar = box("bar", sample)
    local fill = boxes.bar:CreateTexture(nil, "ARTWORK")
    fill:SetTexture(Theme.bar)
    fill:SetPoint("TOPLEFT")
    fill:SetPoint("BOTTOMLEFT")
    fill:SetPoint("RIGHT", boxes.bar, "LEFT", SAMPLE_W * SCALE * 0.6, 0)
    fill:SetVertexColor(0.75, 0.55, 0.95, 0.8)
    boxes.icon = box("icon", sample)
    local it = boxes.icon:CreateTexture(nil, "ARTWORK")
    it:SetAllPoints()
    it:SetTexture("Interface\\Icons\\Spell_Holy_PowerWordShield")
    it:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    for _, k in ipairs({ "name", "value" }) do
        local b = box(k, sample)
        b:SetMovable(true)
        b:SetClampedToScreen(true)
        b:SetFrameLevel(boxes.bar:GetFrameLevel() + 3)
        b.text = b:CreateFontString(nil, "OVERLAY")
        b.text:SetPoint("CENTER")
        b.text:SetTextColor(C.text[1], C.text[2], C.text[3])
        b.text:SetFont(Theme.bodyBold, 24, "")
        b.text:SetText(k == "name" and L("Name") or "12.3K (1.2K)")
        b:SetScript("OnMouseDown", function(self) self:StartMoving() picked = k refresh() end)
        b:SetScript("OnMouseUp", function(self)
            self:StopMovingOrSizing()
            dropText(k, self)
            touch()
            apply()
            drawSample()
            refresh()
        end)
        boxes[k] = b
    end

    inspector = CreateFrame("Frame", nil, win)
    inspector:SetPoint("TOPLEFT", 20, -196)
    inspector:SetSize(600, 220)
    local on = UI.Check(inspector, 400, "Eigenes Zeilenlayout (aus: Blizzards Anordnung)", function() return row().on end,
        function(v) row().on = v end, function() apply() refresh() end)
    on:SetPoint("TOPLEFT", 0, 0)
    local title = UI.FieldHead(inspector, "Element")
    title:SetPoint("TOPLEFT", 0, -34)
    local hint = Theme:Text(inspector, nil, C.dim, "label")
    hint:SetPoint("TOPLEFT", 0, -62)
    hint:SetWidth(600)
    hint:SetJustifyH("LEFT")
    hint:SetText(L("Name und Wert ziehen; Symbol oder Balken anklicken."))
    local function rowSet(path, field)
        return function(v)
            row()[path][field] = v
            touch()
            apply()
            drawSample()
        end
    end
    local function rowGet(path, field) return function() return row()[path][field] end end
    local px = function(v) return v == 0 and L("Auto") or ("%d\194\160px"):format(v) end
    -- Icon.
    local iconShow = UI.Check(inspector, 140, "Zeigen", function() return row().icon.show ~= false end, rowSet("icon", "show"),
        function() refresh() end)
    iconShow:SetPoint("TOPLEFT", 0, -62)
    local iconSide = UI.Choice(inspector, { { "left", "Links" }, { "right", "Rechts" } }, rowGet("icon", "side"), rowSet("icon", "side"))
    iconSide:SetPoint("TOPLEFT", 150, -60)
    local iconSize = UI.Stepper(inspector, rowGet("icon", "size"), rowSet("icon", "size"), 0, 48, 1, px, nil, { edit = true })
    iconSize:SetPoint("TOPLEFT", 340, -60)
    -- Bar.
    local barMode = UI.Choice(inspector, { { "full", "Volle Höhe" }, { "bottom", "Streifen unten" }, { "top", "Streifen oben" } },
        rowGet("bar", "mode"), rowSet("bar", "mode"), function() refresh() end)
    barMode:SetPoint("TOPLEFT", 0, -60)
    local barH = UI.Stepper(inspector, rowGet("bar", "h"), rowSet("bar", "h"), 1, 20, 1,
        function(v) return ("%d\194\160px"):format(v) end, nil, { edit = true })
    barH:SetPoint("TOPLEFT", 0, -96)
    local barGap = UI.Stepper(inspector, rowGet("bar", "gap"), rowSet("bar", "gap"), 0, 12, 1,
        function(v) return ("%d\194\160px %s"):format(v, L("Abstand")) end, nil, { edit = true })
    barGap:SetPoint("TOPLEFT", 150, -96)
    -- Texts: size (the meter's own font sizes).
    local function sizeFor(key) return key == "name" and "nameSize" or "valueSize" end
    local textSize = UI.Stepper(inspector, function() return cfg()[sizeFor(picked)] or 12 end, function(v)
        cfg()[sizeFor(picked)] = v
        apply()
        drawSample()
    end, 8, 24, 0.5, function(v) return ("%s\194\160pt"):format(v) end)
    textSize:SetPoint("TOPLEFT", 0, -62)
    local reset = UI.Button(inspector, "Zeile zurücksetzen", 170, function()
        local d = ns.Config:Defaults("meter").row
        local r = row()
        for k, v in pairs(d) do
            if type(v) == "table" then
                r[k] = {}
                for kk, vv in pairs(v) do r[k][kk] = vv end
            else
                r[k] = v
            end
        end
        apply()
        drawSample()
        refresh()
    end)
    reset:SetPoint("TOPLEFT", 0, -150)
    local note = Theme:Text(inspector, nil, C.dimmer, "hint")
    note:SetPoint("TOPLEFT", 0, -184)
    note:SetWidth(600)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)
    note:SetText(L("Zeilenhöhe, Fenstergröße und Anzahl der Zeilen bleiben in Blizzards Edit Mode. Texte und Werte schreibt Blizzard."))

    local groups = { icon = { iconShow, iconSide, iconSize }, bar = { barMode, barH, barGap }, name = { textSize },
        value = { textSize } }
    refresh = function()
        on:Refresh()
        for _, list in pairs(groups) do for _, c in ipairs(list) do c:Hide() end end
        hint:SetShown(picked == nil)
        local labels = { icon = "Symbol", bar = "Balken", name = "Name", value = "Wert" }
        title:SetText(L(picked and labels[picked] or "Element"))
        for _, c in ipairs(groups[picked] or {}) do
            c:Show()
            if c.Refresh then c:Refresh() end
        end
        barH:SetShown(picked == "bar" and row().bar.mode ~= "full")
    end
    win:HookScript("OnShow", function() drawSample() refresh() end)
end

function D.Open()
    if not win then build() end
    win:ClearAllPoints()
    win:SetPoint("CENTER")
    win:Show()
    win:Raise()
end

function D._state() return win, boxes, function(k) picked = k end, dropText end  -- tests
