local _, ns = ...
local L = ns.L

-- Designer for the unit frames, step 1 (docs/vorhaben/2026-12-01-einheitenfenster-designer.md):
-- a window with an enlarged preview of one frame; its text elements (name, health, level, power,
-- since step 3 also three free texts with a chosen content) can be dragged, picked, switched on and off and sized. The result is stored as the frame's
-- elements (ownframes.frames[<frame>].elements) and applied to the real frames at once, out of
-- combat. The real frames show in preview mode while the designer is open.
-- Own work for Borometer; no other addon's code or look is used.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color

local W, CANVAS_W, CANVAS_H, PAD = 640, 600, 220, 20
local FRAMES = { { "player", "Spieler" }, { "target", "Ziel" }, { "tot", "Ziel des Ziels" }, { "focus", "Fokus" },
    { "pet", "Begleiter" }, { "party", "Gruppe" }, { "boss", "Boss" } }
local ELEMENTS = {
    { key = "name", label = "Name", sample = "Name" },
    { key = "health", label = "Lebenstext", sample = "100\194\160%" },
    { key = "level", label = "Stufe", sample = "60" },
    { key = "power", label = "Kraft-Text", sample = "100" },
}
-- Symbols (step 2, Icons.lua): one element each, drawn as a square sample.
local ICON_SAMPLE = { role = "roleicon-tiny-healer", leader = "UI-HUD-UnitFrame-Player-Group-LeaderIcon",
    raidtarget = "raid", ready = "ready", combat = "UI-HUD-UnitFrame-Player-CombatIcon",
    resting = "UI-HUD-UnitFrame-Player-Rest-Flipbook" }
for _, ic in ipairs(OF.ICONS or {}) do
    ELEMENTS[#ELEMENTS + 1] = { key = ic.key, label = ic.label, icon = ic }
end
-- More texts (step 3, Texts.lua): free slots with a chosen content.
local SLOT_INDEX = {}
for i, key in ipairs(OF.TEXT_SLOTS or {}) do
    SLOT_INDEX[key] = i
    ELEMENTS[#ELEMENTS + 1] = { key = key, label = "Text " .. i, slot = i }
end
local LABELS = {}
for _, el in ipairs(ELEMENTS) do LABELS[el.key] = el.label end

local D = {}
OF.Designer = D
local win, canvas, preview, boxes, inspector
local current, picked = "player", nil

-- The real frame for a setting key (party and boss: the first one).
local function realFrame(key)
    if key == "party" then return OF.GetFrame("party1") or OF.GetFrame("partyself") end
    if key == "boss" then return OF.GetFrame("boss1") end
    return OF.GetFrame(key)
end

local function settings() return OF.FrameConfig(current) end
local function entry(key, make)
    local o = settings()
    o.elements = o.elements or {}
    if make and not o.elements[key] then o.elements[key] = {} end
    return o.elements[key]
end

local function apply() OF:Apply() end

-- Where an element sits now: its own entry, else measured on the real frame, else a default.
local function iconOf(key)
    for _, ic in ipairs(OF.ICONS or {}) do if ic.key == key then return ic end end
end

local function frameHeight(o)
    return o.health + ((o.power or 0) > 0 and (o.power + 1) or 0) + 4
end

local function placeOf(key)
    local e = entry(key)
    if e and e.x then return e.x, e.y end
    local ic = iconOf(key)
    if ic then return OF.IconDefault(ic, settings().width, frameHeight(settings())) end
    if SLOT_INDEX[key] then return OF.TextDefault(SLOT_INDEX[key], settings().width, frameHeight(settings())) end
    -- Measured on the real frame only when all four edges are known (a hidden text has none;
    -- tested 01.12.2026: a missing top broke the whole preview after the first element).
    local f = realFrame(current)
    local fs = f and OF.TextElements(f)[key]
    if fs and fs:IsShown() then
        local fl, ft, sl, st = f:GetLeft(), f:GetTop(), fs:GetLeft(), fs:GetTop()
        -- A text's edges can be secret (its width follows a secret value, e.g. the health text
        -- anchored on its right; tested 01.12.2026): type() says "number" for those too, so
        -- issecretvalue decides.
        local function plain(v) return type(v) == "number" and not (ns.IsSecret and ns.IsSecret(v)) end
        if plain(fl) and plain(ft) and plain(sl) and plain(st) then
            return math.floor(sl - fl + 0.5), math.floor(st - ft + 0.5)
        end
    end
    -- Defaults inside the frame, also for narrow tiles (tested 01.12.2026: texts lay outside).
    local w = settings().width
    local defaults = { name = { 6, -6 }, health = { math.max(6, w - 50), -6 }, level = { math.max(6, w - 22), -6 },
        power = { 6, -(settings().health - 4) } }
    return defaults[key][1], defaults[key][2]
end

local function sizeOf(key)
    local e = entry(key)
    if e and e.size then return e.size end
    local ic = iconOf(key)
    if ic then return ic.size end
    if SLOT_INDEX[key] then return 11 end
    local f = realFrame(current)
    local fs = f and OF.TextElements(f)[key]
    if fs then
        local _, size = fs:GetFont()
        if size then return math.floor(size + 0.5) end
    end
    return 12
end

local function shownOf(key)
    local e = entry(key)
    if e and e.show ~= nil then return e.show end
    local ic = iconOf(key)
    if ic then return ic.default(current) end
    if SLOT_INDEX[key] then return false end
    local o = settings()
    local map = { name = "showName", health = "showHealth", level = "showLevel", power = "showPower" }
    return o[map[key]] ~= false
end

local scale = 2
local refreshInspector
local drawBox

-- The enlarged frame: plate, health bar and power bar in their proportions.
local function drawPreview()
    local o = settings()
    local powerH = (o.power or 0) > 0 and o.power or 0
    local h = o.health + (powerH > 0 and powerH + 1 or 0) + 4
    scale = math.max(1, math.min(3, (CANVAS_W - 40) / o.width, (CANVAS_H - 40) / h))
    preview:SetSize(o.width * scale, h * scale)
    preview.health:ClearAllPoints()
    preview.health:SetPoint("TOPLEFT", 2 * scale, -2 * scale)
    preview.health:SetSize((o.width - 4) * scale, o.health * scale)
    preview.power:SetShown(powerH > 0)
    preview.power:ClearAllPoints()
    preview.power:SetPoint("TOPLEFT", preview.health, "BOTTOMLEFT", 0, -scale)
    preview.power:SetSize((o.width - 4) * scale, math.max(1, powerH) * scale)
    for _, el in ipairs(ELEMENTS) do ns.Debug.Guard("Designer", drawBox, el) end
end

-- One element box (guarded per element: one bad element must not hide the others).
drawBox = function(el)
    do
        local b = boxes[el.key]
        local x, y = placeOf(el.key)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", preview, "TOPLEFT", x * scale, y * scale)
        if el.icon then
            local px = sizeOf(el.key) * scale
            b:SetSize(px + 4, px + 4)
            b.tex:SetSize(px, px)
            -- The sample in the chosen style (Icons.lua looks).
            local styles = OF.ICON_STYLES and OF.ICON_STYLES[el.key]
            if styles and OF.IconLook then
                local e = entry(el.key)
                local style = (e and e.style) or styles[1][1]
                local sample = ({ role = "HEALER", ready = "ready" })[el.key]
                local look = OF.IconLook(el.key, style, sample)
                b.tex:SetTexCoord(0, 1, 0, 1)
                b.tex:SetVertexColor(1, 1, 1, 1)
                if look and look.letter then
                    b.tex:Hide()
                    b.text:SetFont(Theme.display, px, "OUTLINE")
                    b.text:SetText(look.letter)
                    local c = look.color or C.lite
                    b.text:SetTextColor(c[1], c[2], c[3])
                    b.text:Show()
                elseif look then
                    b.text:Hide()
                    b.tex:Show()
                    if look.atlas then b.tex:SetAtlas(look.atlas) else b.tex:SetTexture(look.file) end
                    if look.coords then b.tex:SetTexCoord(unpack(look.coords)) end
                    if look.tint then b.tex:SetVertexColor(look.tint[1], look.tint[2], look.tint[3], 1) end
                end
            end
        else
            if el.slot then
                local e = entry(el.key)
                b.text:SetText(e and e.content and OF.TextSample(e.content) or L(el.label))
            end
            b.text:SetFont(Theme.bodyBold, sizeOf(el.key) * scale, "")
            b:SetSize(math.max(20, (b.text:GetStringWidth() or 30) + 6), sizeOf(el.key) * scale + 6)
        end
        b:SetAlpha(shownOf(el.key) and 1 or 0.35)
        b.plate:SetRing(picked == el.key and C.gold or C.ctlEdge)
    end
end

local function pick(key)
    picked = key
    drawPreview()
    refreshInspector()
end

local function box(el)
    local b = CreateFrame("Button", nil, preview)
    b:SetMovable(true)
    b:SetClampedToScreen(true)
    b:RegisterForClicks("LeftButtonUp")
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.55, ring = C.ctlEdge, keepRing = true })
    b.text = b:CreateFontString(nil, "OVERLAY")
    b.text:SetFont(Theme.bodyBold, 12, "")
    b.text:SetPoint("CENTER")
    b.text:SetText(el.sample or "")
    b.text:SetTextColor(C.text[1], C.text[2], C.text[3])
    if el.icon then
        b.tex = b:CreateTexture(nil, "OVERLAY")
        b.tex:SetPoint("CENTER")
        local a = ICON_SAMPLE[el.key]
        if a == "raid" then
            b.tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
            if SetRaidTargetIconTexture then SetRaidTargetIconTexture(b.tex, 8) end
        elseif a == "ready" then
            b.tex:SetAtlas("UI-LFG-ReadyMark")
        else
            b.tex:SetAtlas(a)
            if el.key == "resting" then b.tex:SetTexCoord(0, 0.1666, 0, 0.1666) end
        end
    end
    b:SetScript("OnMouseDown", function(self)
        -- Drag first, then mark the pick (a redraw must not keep the drag from starting).
        self:StartMoving()
        picked = el.key
        ns.Debug.Guard("Designer", refreshInspector)
    end)
    b:SetScript("OnMouseUp", function(self)
        self:StopMovingOrSizing()
        local pl, pt = preview:GetLeft(), preview:GetTop()
        local bl, bt = self:GetLeft(), self:GetTop()
        if pl and bl then
            local e = entry(el.key, true)
            e.x = math.floor((bl - pl) / scale + 0.5)
            e.y = math.floor((bt - pt) / scale + 0.5)
            if e.show == nil then e.show = shownOf(el.key) end
            if not e.size then e.size = sizeOf(el.key) end
            apply()
        end
        ns.Debug.Guard("Designer", drawPreview)
        ns.Debug.Guard("Designer", refreshInspector)
    end)
    b:SetScript("OnEnter", function(self) if picked ~= el.key then self.plate:SetRing(C.ctlEdgeHi) end end)
    b:SetScript("OnLeave", function(self) if picked ~= el.key then self.plate:SetRing(C.ctlEdge) end end)
    return b
end

local function build()
    local UI = ns.UI
    win = UI.Dialog("Designer", "Elemente der Einheitenfenster: ziehen, anklicken, einstellen", W, 520, true)
    -- Above the settings window (both were DIALOG and their layers mixed; tested 01.12.2026).
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetToplevel(true)
    local y = -58
    local which = UI.Choice(win, FRAMES, function() return current end, function(v)
        current = v
        picked = nil
    end, function() drawPreview() refreshInspector() end)
    which:SetPoint("TOPLEFT", PAD, y)
    y = y - 40

    canvas = CreateFrame("Frame", nil, win)
    canvas:SetPoint("TOPLEFT", PAD, y)
    canvas:SetSize(CANVAS_W, CANVAS_H)
    Theme:Plate(canvas, { radius = Theme.radius.nest, fill = C.wellDeep, ring = C.hair, keepRing = true })
    preview = CreateFrame("Frame", nil, canvas)
    preview:SetPoint("CENTER")
    Theme:Plate(preview, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.9 })
    preview.health = preview:CreateTexture(nil, "ARTWORK")
    preview.health:SetTexture(Theme.bar)
    preview.health:SetVertexColor(C.pos[1] * 0.7, C.pos[2] * 0.7, C.pos[3] * 0.7, 1)
    preview.power = preview:CreateTexture(nil, "ARTWORK")
    preview.power:SetTexture(Theme.bar)
    preview.power:SetVertexColor(0.27, 0.5, 0.92, 1)
    boxes = {}
    for _, el in ipairs(ELEMENTS) do boxes[el.key] = box(el) end
    y = y - CANVAS_H - 14

    -- Inspector: the picked element.
    inspector = CreateFrame("Frame", nil, win)
    inspector:SetPoint("TOPLEFT", PAD, y)
    inspector:SetSize(CANVAS_W, 120)
    local title = UI.FieldHead(inspector, "Element")
    title:SetPoint("TOPLEFT", 0, 0)
    local none = Theme:Text(inspector, nil, C.dim, "label")
    none:SetPoint("TOPLEFT", 0, -28)
    none:SetText(L("Element in der Vorschau anklicken oder ziehen."))
    local show = UI.Check(inspector, 200, "Zeigen", function() return picked and shownOf(picked) end, function(v)
        if not picked then return end
        local e = entry(picked, true)
        e.show = v
        -- A free text slot needs a content and a place to show.
        if SLOT_INDEX[picked] then
            e.content = e.content or "hp_value"
            if not e.x then e.x, e.y = placeOf(picked) end
            e.size = e.size or sizeOf(picked)
        end
        apply()
    end, function() drawPreview() refreshInspector() end)
    show:SetPoint("TOPLEFT", 0, -28)
    local sizeLabel = Theme:Text(inspector, nil, C.dim, "label")
    sizeLabel:SetPoint("TOPLEFT", 220, -32)
    sizeLabel:SetText(L("Größe"))
    local size = UI.Stepper(inspector, function() return picked and sizeOf(picked) or 12 end, function(v)
        if not picked then return end
        local e = entry(picked, true)
        e.size = v
        if not e.x then e.x, e.y = placeOf(picked) end
        apply()
    end, 8, 40, 1, function(v) return ("%d\194\160px"):format(v) end, function() drawPreview() end)
    size:SetPoint("TOPLEFT", 270, -28)
    -- Style of a symbol (role, leader, combat, resting, ready): one choice per symbol kind.
    local styleLabel = Theme:Text(inspector, nil, C.dim, "label")
    styleLabel:SetPoint("TOPLEFT", 0, -100)
    styleLabel:SetText(L("Stil"))
    local styleChoices = {}
    for key, list in pairs(OF.ICON_STYLES or {}) do
        local ch = UI.Choice(inspector, list, function()
            local e = entry(key)
            return (e and e.style) or list[1][1]
        end, function(v)
            local e = entry(key, true)
            e.style = v
            if not e.x then e.x, e.y = placeOf(key) end
            apply()
        end, function() ns.Debug.Guard("Designer", drawPreview) end)
        ch:SetPoint("TOPLEFT", 60, -96)
        ch:Hide()
        styleChoices[key] = ch
    end
    -- Content of a free text slot (Texts.lua): what it shows.
    local contentLabel = Theme:Text(inspector, nil, C.dim, "label")
    contentLabel:SetPoint("TOPLEFT", 0, -100)
    contentLabel:SetText(L("Inhalt"))
    local content = UI.Dropdown(inspector, 200, OF.TEXT_CONTENTS or {}, function()
        local e = picked and entry(picked)
        return e and e.content or "hp_value"
    end, function(v)
        if not picked then return end
        local e = entry(picked, true)
        e.content = v
        -- Choosing a content switches the slot on (an empty slot shows nothing).
        if e.show == nil then e.show = true end
        if not e.x then e.x, e.y = placeOf(picked) end
        if not e.size then e.size = sizeOf(picked) end
        apply()
    end, function() ns.Debug.Guard("Designer", drawPreview) ns.Debug.Guard("Designer", refreshInspector) end)
    content:SetPoint("TOPLEFT", 60, -96)
    local reset = UI.Button(inspector, "Element zurücksetzen", 180, function()
        if picked then settings().elements[picked] = nil apply() drawPreview() refreshInspector() end
    end)
    reset:SetPoint("TOPLEFT", 0, -64)
    local resetAll = UI.Button(inspector, "Alle Elemente zurücksetzen", 210, function()
        settings().elements = nil
        apply()
        drawPreview()
        refreshInspector()
    end)
    resetAll:SetPoint("TOPLEFT", 190, -64)
    local note = Theme:Text(inspector, nil, C.dimmer, "hint")
    note:SetPoint("TOPLEFT", 0, -98)
    note:SetText(L("Unter „Gruppe“ gilt das Design für alle Gruppenzeilen, unter „Boss“ für alle Bossfenster. Im Kampf lassen sich die Fenster nicht umbauen."))

    refreshInspector = function()
        local has = picked ~= nil
        none:SetShown(not has)
        show:SetShown(has)
        sizeLabel:SetShown(has)
        size:SetShown(has)
        reset:SetShown(has)
        title:SetText(has and L(LABELS[picked] or picked) or L("Element"))
        if has then
            show:Refresh()
            size:Refresh()
        end
        local anyStyle = false
        for key, ch in pairs(styleChoices) do
            local on = picked == key
            ch:SetShown(on)
            if on then ch:Refresh() anyStyle = true end
        end
        local isSlot = has and SLOT_INDEX[picked] ~= nil
        contentLabel:SetShown(isSlot)
        content:SetShown(isSlot)
        if isSlot then content:Refresh() anyStyle = true end
        styleLabel:SetShown(anyStyle and not isSlot)
        note:ClearAllPoints()
        note:SetPoint("TOPLEFT", 0, anyStyle and -134 or -98)
    end

    win:HookScript("OnShow", function()
        if OF.SetPreview and not InCombatLockdown() then OF.SetPreview(true) end
        ns.Debug.Guard("Designer", drawPreview)
        ns.Debug.Guard("Designer", refreshInspector)
        which:Refresh()
    end)
    win:HookScript("OnHide", function()
        if OF.IsPreview and OF.IsPreview() then OF.SetPreview(false) end
    end)
end

function D.Open()
    if InCombatLockdown() then
        ns.Debug.Print(L("Der Designer geht nur außerhalb des Kampfes."))
        return
    end
    if not win then build() end
    win:ClearAllPoints()
    win:SetPoint("CENTER")
    win:Show()
    win:Raise()
end

function D._state() return win, boxes, function(k) picked = k end end  -- tests
