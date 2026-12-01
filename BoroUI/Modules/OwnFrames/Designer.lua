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
-- More bars (step 4, Bars.lua): second power bar and buff timer bar, with width and height.
local BAR = {}
for _, b in ipairs(OF.BAR_ELEMENTS or {}) do
    BAR[b.key] = true
    ELEMENTS[#ELEMENTS + 1] = { key = b.key, label = b.label, bar = true }
end
-- Buffs and debuffs (AuraElements.lua): a block of icons with filter, count and growth.
local AURA = {}
for _, a in ipairs(OF.AURA_ELEMENTS or {}) do
    AURA[a.key] = true
    ELEMENTS[#ELEMENTS + 1] = { key = a.key, label = a.label, aura = true }
end
-- Private auras (PrivateAuras.lua): places the game fills itself; size, count and place only.
if OF.LayoutPrivate then
    AURA.private = true
    ELEMENTS[#ELEMENTS + 1] = { key = "private", label = "Private Auren", aura = true, private = true }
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
    if BAR[key] then
        local x, y = OF.BarDefault(key, settings().width, frameHeight(settings()))
        return x, y
    end
    if AURA[key] then
        local x, y = OF.AuraDefault(key, settings().width, frameHeight(settings()))
        return x, y
    end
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
    if AURA[key] then return OF.AuraValue(e, key, "size") end
    local f = realFrame(current)
    local fs = f and OF.TextElements(f)[key]
    if fs then
        local _, size = fs:GetFont()
        if size then return math.floor(size + 0.5) end
    end
    return 12
end

-- Width and height of a bar element.
local function barSize(key)
    local e = entry(key)
    local _, _, w, h = OF.BarDefault(key, settings().width, frameHeight(settings()))
    return (e and e.w) or w, (e and e.h) or h
end

local function shownOf(key)
    local e = entry(key)
    if e and e.show ~= nil then return e.show end
    local ic = iconOf(key)
    if ic then return ic.default(current) end
    if key == "private" then return OF.PrivateShown(current, settings()) end
    -- An aura element shows as soon as it has an entry (it then replaces the older rows).
    if AURA[key] then return e ~= nil end
    if SLOT_INDEX[key] or BAR[key] then return false end
    local o = settings()
    local map = { name = "showName", health = "showHealth", level = "showLevel", power = "showPower" }
    return o[map[key]] ~= false
end

-- Which elements show in the preview (wish 01.12.2026: less clutter, "Rechtsklick > Hinzufügen"):
-- the base texts always; symbols when they show on this frame or have an entry; free texts,
-- bars and auras only once added (an entry exists).
local function present(el)
    if el.private then return OF.PrivateShown(current, settings()) end
    if el.slot or el.bar or el.aura then return entry(el.key) ~= nil end
    if el.icon then return entry(el.key) ~= nil or shownOf(el.key) end
    return true
end

-- Rough size of an element in frame units (for fitting the preview).
local function extent(el)
    local e = entry(el.key)
    if el.aura then
        local sz, per, max = OF.AuraValue(e, el.key, "size"), OF.AuraValue(e, el.key, "perRow"), OF.AuraValue(e, el.key, "max")
        return per * (sz + 2), math.max(1, math.ceil(max / math.max(1, per))) * (sz + 2)
    elseif el.bar then
        return barSize(el.key)
    elseif el.icon then
        local sz = sizeOf(el.key)
        return sz, sz
    end
    local sz = sizeOf(el.key)
    return sz * 3, sz
end

local scale = 2
local refreshInspector
local drawBox

-- The enlarged frame: plate, health bar and power bar in their proportions.
local function drawPreview()
    local o = settings()
    local powerH = (o.power or 0) > 0 and o.power or 0
    local h = o.health + (powerH > 0 and powerH + 1 or 0) + 4
    -- Fit the frame and every shown element into the canvas (elements may sit outside the frame).
    local left, top, right, bottom = 0, 0, o.width, -h
    for _, el in ipairs(ELEMENTS) do
        if present(el) then
            local ok, x, y = pcall(placeOf, el.key)
            if ok and x then
                local w, eh = extent(el)
                left, right = math.min(left, x), math.max(right, x + w)
                top, bottom = math.max(top, y), math.min(bottom, y - eh)
            end
        end
    end
    local bw, bh = right - left, top - bottom
    scale = math.max(0.6, math.min(3, (CANVAS_W - 30) / bw, (CANVAS_H - 24) / bh))
    preview:SetSize(o.width * scale, h * scale)
    preview:ClearAllPoints()
    preview:SetPoint("TOPLEFT", canvas, "TOPLEFT", (CANVAS_W - bw * scale) / 2 - left * scale,
        -((CANVAS_H - bh * scale) / 2) - top * scale)
    preview.health:ClearAllPoints()
    preview.health:SetPoint("TOPLEFT", 2 * scale, -2 * scale)
    preview.health:SetSize((o.width - 4) * scale, o.health * scale)
    preview.power:SetShown(powerH > 0)
    preview.power:ClearAllPoints()
    preview.power:SetPoint("TOPLEFT", preview.health, "BOTTOMLEFT", 0, -scale)
    preview.power:SetSize((o.width - 4) * scale, math.max(1, powerH) * scale)
    for _, el in ipairs(ELEMENTS) do
        local on = present(el)
        boxes[el.key]:SetShown(on)
        if on then ns.Debug.Guard("Designer", drawBox, el) end
    end
end

-- One element box (guarded per element: one bad element must not hide the others).
drawBox = function(el)
    do
        local b = boxes[el.key]
        local x, y = placeOf(el.key)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", preview, "TOPLEFT", x * scale, y * scale)
        if el.aura then
            local e = entry(el.key)
            local sz, per, max = OF.AuraValue(e, el.key, "size"), OF.AuraValue(e, el.key, "perRow"), OF.AuraValue(e, el.key, "max")
            local rows = math.max(1, math.ceil(max / math.max(1, per)))
            b:SetSize(math.max(12, per * (sz + 2) * scale), math.max(12, rows * (sz + 2) * scale))
            b.fill:Show()
            local col = el.key == "debuffs" and C.neg or C.info
            b.fill:SetColorTexture(col[1], col[2], col[3], 0.35)
            b.text:SetFont(Theme.bodyBold, math.max(9, math.min(14, sz * scale * 0.6)), "")
            b.text:SetText(("%s · %d"):format(L(el.label), max))
        elseif el.bar then
            local w, h = barSize(el.key)
            b:SetSize(math.max(6, w * scale), math.max(6, h * scale))
            b.fill:Show()
            local e = entry(el.key)
            local col = C.info
            if OF.BUFFBARS[el.key] and e and e.color and OF.EntryColor then col = OF.EntryColor(e, "frost") end
            b.fill:SetColorTexture(col[1], col[2], col[3], 0.55)
            b.text:SetFont(Theme.bodyBold, math.max(8, math.min(14, h * scale - 2)), "")
            local label = L(el.label)
            if OF.BUFFBARS[el.key] and e and e.spell and OF.SpellLabel then label = OF.SpellLabel(e.spell) end
            b.text:SetText(label)
        elseif el.icon then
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
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.55, ring = C.ctlEdge, keepRing = true })
    b.text = b:CreateFontString(nil, "OVERLAY")
    b.text:SetFont(Theme.bodyBold, 12, "")
    b.text:SetPoint("CENTER")
    b.text:SetText(el.sample or "")
    b.text:SetTextColor(C.text[1], C.text[2], C.text[3])
    if el.bar or el.aura then
        b.fill = b:CreateTexture(nil, "ARTWORK")
        b.fill:SetPoint("TOPLEFT", 2, -2)
        b.fill:SetPoint("BOTTOMRIGHT", -2, 2)
        b.text:SetText(L(el.label))
    end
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
    b:SetScript("OnMouseDown", function(self, button)
        if button == "RightButton" then return end
        -- Drag first, then mark the pick (a redraw must not keep the drag from starting).
        self:StartMoving()
        picked = el.key
        ns.Debug.Guard("Designer", refreshInspector)
    end)
    b:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then
            picked = el.key
            ns.Debug.Guard("Designer", drawPreview)
            ns.Debug.Guard("Designer", refreshInspector)
            D.ElementMenu(el, self)
            return
        end
        self:StopMovingOrSizing()
        local pl, pt = preview:GetLeft(), preview:GetTop()
        local bl, bt = self:GetLeft(), self:GetTop()
        if pl and bl then
            local e = entry(el.key, true)
            e.x = math.floor((bl - pl) / scale + 0.5)
            e.y = math.floor((bt - pt) / scale + 0.5)
            if e.show == nil then e.show = shownOf(el.key) end
            if BAR[el.key] then
                e.w, e.h = barSize(el.key)
            elseif not e.size then e.size = sizeOf(el.key) end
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
    win = UI.Dialog("Designer", "Ziehen, anklicken, einstellen; Rechtsklick fügt hinzu oder entfernt", W, 680, true)
    UI.ArrowKeys(win, function(dx, dy) return D.Nudge(dx, dy) end)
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
    -- Nothing may spill over the inspector below (tested 01.12.2026: bars lay over it).
    canvas:SetClipsChildren(true)
    -- Right click on the empty canvas: "Hinzufügen"; the button does the same for mouse users
    -- who do not think of right clicks.
    canvas:EnableMouse(true)
    canvas:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then D.AddMenu(self) end
    end)
    -- Inside the canvas, top right (tested 01.12.2026: above it, it collided with the frame row).
    local addBtn = UI.Button(canvas, "+ Element", 104, function(self) D.AddMenu(self) end)
    addBtn:SetPoint("TOPRIGHT", canvas, "TOPRIGHT", -8, -8)
    addBtn:SetFrameLevel(canvas:GetFrameLevel() + 20)
    D.addButton = addBtn
    y = y - CANVAS_H - 14

    -- Inspector: the picked element.
    inspector = CreateFrame("Frame", nil, win)
    inspector:SetPoint("TOPLEFT", PAD, y)
    inspector:SetSize(CANVAS_W, 280)
    local title = UI.FieldHead(inspector, "Element")
    title:SetPoint("TOPLEFT", 0, 0)
    local none = Theme:Text(inspector, nil, C.dim, "label")
    none:SetPoint("TOPLEFT", 0, -28)
    none:SetText(L("Element in der Vorschau anklicken oder ziehen; Pfeiltasten verschieben es um 1 px, mit Umschalt um 10 px."))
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
        if BAR[picked] then
            if not e.x then e.x, e.y = placeOf(picked) end
            e.w, e.h = barSize(picked)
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
    -- Bars (Bars.lua): width and height instead of the size; per bar its own settings.
    local function barSet(field)
        return function(v)
            if not picked then return end
            local e = entry(picked, true)
            if not e.x then e.x, e.y = placeOf(picked) end
            e.w, e.h = barSize(picked)
            e[field] = v
            apply()
        end
    end
    local function redraw() ns.Debug.Guard("Designer", drawPreview) end
    local widthLabel = Theme:Text(inspector, nil, C.dim, "label")
    widthLabel:SetPoint("TOPLEFT", 200, -32)
    widthLabel:SetText(L("Breite"))
    local barW = UI.Stepper(inspector, function() return picked and BAR[picked] and (barSize(picked)) or 100 end,
        barSet("w"), 10, 600, 1, function(v) return ("%d\194\160px"):format(v) end, redraw, { edit = true })
    barW:SetPoint("TOPLEFT", 250, -28)
    local heightLabel = Theme:Text(inspector, nil, C.dim, "label")
    heightLabel:SetPoint("TOPLEFT", 395, -32)
    heightLabel:SetText(L("Höhe"))
    local barH = UI.Stepper(inspector, function()
        if not (picked and BAR[picked]) then return 4 end
        local _, h = barSize(picked)
        return h
    end, barSet("h"), 1, 60, 1, function(v) return ("%d\194\160px"):format(v) end, redraw, { edit = true })
    barH:SetPoint("TOPLEFT", 440, -28)
    -- Second power: mana or the class resource.
    local p2Label = Theme:Text(inspector, nil, C.dim, "label")
    p2Label:SetPoint("TOPLEFT", 0, -100)
    p2Label:SetText(L("Art"))
    local p2 = UI.Choice(inspector, OF.POWER2_TYPES or {}, function()
        local e = entry("power2")
        return (e and e.ptype) or "mana"
    end, barSet("ptype"), redraw)
    p2:SetPoint("TOPLEFT", 60, -96)
    -- Buff timer bar: which buff (ID or name), only mine, colour, icon.
    local spellLabel = Theme:Text(inspector, nil, C.dim, "label")
    spellLabel:SetPoint("TOPLEFT", 0, -100)
    spellLabel:SetText(L("Buff"))
    local spell = UI.Input(inspector, 220, "Zauber-ID oder Name, Enter")
    spell:SetPoint("TOPLEFT", 60, -96)
    local spellHint = Theme:Text(inspector, nil, C.dimmer, "hint")
    spellHint:SetPoint("LEFT", spell, "RIGHT", 10, 0)
    spell:SetScript("OnEnterPressed", function(self)
        local text = self:GetText() or ""
        local id = OF.ResolveSpell and OF.ResolveSpell(text)
        if not id and not text:find("%S") and picked then
            -- Empty: no spell (a debuff bar then shows the player's own debuff).
            local e = entry(picked, true)
            e.spell, e.spells, e.spellsOf = nil, nil, nil
            apply()
            spellHint:SetText("")
        elseif id then
            local e = entry(picked, true)
            e.spell = id
            if e.show == nil then e.show = true end
            if not e.x then e.x, e.y = placeOf(picked) end
            e.w, e.h = barSize(picked)
            apply()
            spellHint:SetText("")
        else
            spellHint:SetText(L("Unbekannt: ID eingeben"))
        end
        self:ClearFocus()
        redraw()
        refreshInspector()
    end)
    -- Switches of a timer bar; all default on.
    local function flag(field, label, x, y, w)
        local c = UI.Check(inspector, w or 110, label, function()
            local e = picked and entry(picked)
            return not (e and e[field] == false)
        end, barSet(field), redraw)
        c:SetPoint("TOPLEFT", x, y)
        return c
    end
    local mine = flag("mine", "Nur meiner", 0, -132, 120)
    local iconCheck = flag("icon", "Symbol", 125, -132, 95)
    local nameCheck = flag("name", "Name", 225, -132, 90)
    local timeCheck = flag("time", "Restzeit", 320, -132, 110)
    -- Buff or debuff (wish 01.12.2026: "und Debuffs von mir auf der Party?").
    local kindChoice = UI.Choice(inspector, OF.BUFFBAR_KINDS or {}, function()
        local e = picked and entry(picked)
        return (e and e.kind) or "buff"
    end, barSet("kind"), redraw)
    kindChoice:SetPoint("TOPLEFT", 0, -164)
    local colorChoice = UI.Choice(inspector, OF.BUFFBAR_COLORS or {}, function()
        local e = picked and entry(picked)
        return (e and e.color) or "frost"
    end, barSet("color"), redraw)
    colorChoice:SetPoint("TOPLEFT", 170, -164)
    local swatch = UI.ColorSwatch(inspector, function()
        local e = picked and entry(picked)
        return e and e.rgb
    end, function(rgb)
        if not picked then return end
        local e = entry(picked, true)
        if not e.x then e.x, e.y = placeOf(picked) end
        e.w, e.h = barSize(picked)
        e.rgb, e.color = rgb, "custom"
        apply()
    end, function() redraw() colorChoice:Refresh() end, function()
        local e = picked and entry(picked)
        return e and e.color == "custom"
    end)
    swatch:SetPoint("TOPLEFT", 470, -164)
    local buffParts = { spellLabel, spell, spellHint, mine, iconCheck, nameCheck, timeCheck, kindChoice, colorChoice, swatch }

    -- Buffs and debuffs: filter, count, per row, growth, time.
    local function auraSet(field)
        return function(v)
            if not picked then return end
            local e = entry(picked, true)
            if not e.x then e.x, e.y = placeOf(picked) end
            if e.show == nil then e.show = true end
            e[field] = v
            apply()
        end
    end
    local function auraGet(field) return function() return picked and AURA[picked] and OF.AuraValue(entry(picked), picked, field) end end
    local filterLabel = Theme:Text(inspector, nil, C.dim, "label")
    filterLabel:SetPoint("TOPLEFT", 0, -100)
    filterLabel:SetText(L("Filter"))
    local auraFilters = {}
    for key, list in pairs(OF.AURA_FILTERS or {}) do
        local ch = UI.Choice(inspector, list, function() return OF.AuraValue(entry(key), key, "filter") end,
            auraSet("filter"), redraw)
        ch:SetPoint("TOPLEFT", 60, -96)
        auraFilters[key] = ch
    end
    local countLabel = Theme:Text(inspector, nil, C.dim, "label")
    countLabel:SetPoint("TOPLEFT", 0, -136)
    countLabel:SetText(L("Anzahl"))
    local count = UI.Stepper(inspector, function() return auraGet("max")() or 6 end, auraSet("max"), 1, 40, 1,
        function(v) return ("%d"):format(v) end, redraw, { edit = true })
    count:SetPoint("TOPLEFT", 60, -132)
    local perLabel = Theme:Text(inspector, nil, C.dim, "label")
    perLabel:SetPoint("TOPLEFT", 210, -136)
    perLabel:SetText(L("Je Reihe"))
    local per = UI.Stepper(inspector, function() return auraGet("perRow")() or 6 end, auraSet("perRow"), 1, 20, 1,
        function(v) return ("%d"):format(v) end, redraw, { edit = true })
    per:SetPoint("TOPLEFT", 280, -132)
    local grow = UI.Choice(inspector, OF.AURA_GROW or {}, function() return auraGet("grow")() or "right" end,
        auraSet("grow"), redraw)
    grow:SetPoint("TOPLEFT", 0, -168)
    local timeAura = UI.Check(inspector, 110, "Restzeit", function() return auraGet("time")() and true or false end,
        auraSet("time"), redraw)
    timeAura:SetPoint("TOPLEFT", 230, -168)
    -- Buffs: longest duration shown (0 = off), e.g. 60 s keeps HoTs and cooldowns, hides raid buffs.
    local maxLabel = Theme:Text(inspector, nil, C.dim, "label")
    maxLabel:SetPoint("TOPLEFT", 350, -172)
    maxLabel:SetText(L("Bis"))
    local maxDur = UI.Stepper(inspector, function()
        local e = picked and entry(picked)
        return e and tonumber(e.maxDur) or 0
    end, auraSet("maxDur"), 0, 3600, 10, function(v)
        if v <= 0 then return L("Aus") end
        return v >= 60 and ("%d\194\160min"):format(math.floor(v / 60 + 0.5)) or ("%d\194\160s"):format(v)
    end, redraw, { edit = true })
    maxDur:SetPoint("TOPLEFT", 380, -168)
    -- Spell lists: only these / without these (IDs or names, comma separated, Enter).
    local function listText(list)
        local out = {}
        for _, it in ipairs(type(list) == "table" and list or {}) do
            local t = OF.SpellLabel and OF.SpellLabel(it.spell) or tostring(it.spell)
            out[#out + 1] = (t:gsub(" %(%d+%)$", ""))
        end
        return table.concat(out, ", ")
    end
    local function listInput(field, label, x)
        local lb = Theme:Text(inspector, nil, C.dim, "label")
        lb:SetPoint("TOPLEFT", x, -204)
        lb:SetText(L(label))
        local box = UI.Input(inspector, 220, "IDs oder Namen, Komma, Enter")
        box:SetPoint("TOPLEFT", x + 44, -200)
        box.hintFs = Theme:Text(inspector, nil, C.dimmer, "hint")
        box.hintFs:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 2, -2)
        box.field = field
        box:SetScript("OnEnterPressed", function(self)
            if not picked then return end
            local list, bad = {}, nil
            for part in (self:GetText() or ""):gmatch("[^,]+") do
                local id = OF.ResolveSpell(part)
                if id then list[#list + 1] = { spell = id } elseif part:find("%S") then bad = part end
            end
            auraSet(field)(#list > 0 and list or nil)
            self:ClearFocus()
            refreshInspector()
            if bad then self.hintFs:SetText(L("Unbekannt: ") .. bad) end
        end)
        return lb, box
    end
    local onlyLabel, onlyBox = listInput("only", "Nur", 0)
    local withoutLabel, withoutBox = listInput("without", "Ohne", 290)
    local auraParts = { filterLabel, countLabel, count, perLabel, per, grow, timeAura, onlyLabel, onlyBox, withoutLabel,
        withoutBox, onlyBox.hintFs, withoutBox.hintFs }
    local buffOnly = { maxLabel, maxDur }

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
    -- Wrapped inside the card (tested 01.12.2026: the English line ran past the window edge).
    note:SetWidth(CANVAS_W)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)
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
        local isBar = has and BAR[picked] == true
        sizeLabel:SetShown(has and not isBar)
        size:SetShown(has and not isBar)
        widthLabel:SetShown(isBar)
        barW:SetShown(isBar)
        heightLabel:SetShown(isBar)
        barH:SetShown(isBar)
        if isBar then barW:Refresh() barH:Refresh() end
        local isP2, isBuff = has and picked == "power2", has and OF.BUFFBARS[picked] ~= nil
        p2Label:SetShown(isP2)
        p2:SetShown(isP2)
        if isP2 then p2:Refresh() anyStyle = true end
        for _, part in ipairs(buffParts) do part:SetShown(isBuff) end
        if isBuff then
            local e = entry(picked)
            if not spell:HasFocus() then spell:SetText(e and e.spell and tostring(e.spell) or "") end
            local hint = e and e.spell and OF.SpellLabel and OF.SpellLabel(e.spell) or ""
            -- Debuffs on friendly frames: the game does not allow the spell filter there.
            if e and e.kind == "debuff" and (current == "player" or current == "pet" or current == "party") then
                hint = L("Gruppe: zeigt deinen eigenen Debuff")
            end
            spellHint:SetText(hint)
            for _, part in ipairs({ mine, iconCheck, nameCheck, timeCheck, kindChoice, colorChoice, swatch }) do part:Refresh() end
        end
        local isAura = has and AURA[picked] == true
        for _, part in ipairs(auraParts) do part:SetShown(isAura) end
        if isAura and picked == "private" then
            -- Private auras: only size, count and per line; the game decides what shows.
            for _, part in ipairs({ filterLabel, grow, timeAura, onlyLabel, onlyBox, withoutLabel, withoutBox,
                onlyBox.hintFs, withoutBox.hintFs }) do part:SetShown(false) end
        end
        for key, ch in pairs(auraFilters) do
            ch:SetShown(isAura and picked == key)
            if isAura and picked == key then ch:Refresh() end
        end
        for _, part in ipairs(buffOnly) do part:SetShown(isAura and picked == "buffs") end
        if isAura and picked == "buffs" then maxDur:Refresh() end
        if isAura then
            count:Refresh() per:Refresh() grow:Refresh() timeAura:Refresh() anyStyle = true
            local e = entry(picked)
            for _, box in ipairs({ onlyBox, withoutBox }) do
                if not box:HasFocus() then box:SetText(listText(e and e[box.field])) end
                box.hintFs:SetText("")
            end
            if picked == "debuffs" and (current == "player" or current == "pet" or current == "party") then
                onlyBox.hintFs:SetText(L("Auf Gruppe und dir lässt das Spiel „Nur“ bei Debuffs nicht zu"))
            end
        end
        local isSlot = has and SLOT_INDEX[picked] ~= nil
        contentLabel:SetShown(isSlot)
        content:SetShown(isSlot)
        if isSlot then content:Refresh() anyStyle = true end
        styleLabel:SetShown(anyStyle and not isSlot and not isP2 and not isAura)
        note:ClearAllPoints()
        note:SetPoint("TOPLEFT", 0, isAura and -244 or (isBuff and -200) or (anyStyle and -134 or -98))
    end

    win:HookScript("OnShow", function()
        if OF.SetPreview and not InCombatLockdown() then OF.SetPreview(true) end
        ns.Debug.Guard("Designer", drawPreview)
        ns.Debug.Guard("Designer", refreshInspector)
        which:Refresh()
    end)
    win:HookScript("OnHide", function()
        if menu then menu:Hide() end
        if OF.IsPreview and OF.IsPreview() then OF.SetPreview(false) end
    end)
end

-- A small menu in BoroUI's look (Blizzard's context menu differs between the clients): rows of
-- actions, dimmed group titles. Closes on a choice, on Escape and when the designer closes.
local menu
local function showMenu(anchor, rows)
    if not menu then
        menu = CreateFrame("Frame", "BorometerDesignerMenu", UIParent)
        menu:SetFrameStrata("TOOLTIP")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        Theme:Plate(menu, { radius = Theme.radius.popover, grad = Theme.grad.lift2, ring = C.hairStrong, lit = true })
        menu.rows = {}
        if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BorometerDesignerMenu") end
        -- A click anywhere else closes it (tested 01.12.2026: it stayed open). The listener only
        -- exists while the menu shows.
        menu:SetScript("OnShow", function(self)
            ns.Events:Register("GLOBAL_MOUSE_DOWN", self, function()
                if not self:IsMouseOver() then self:Hide() end
            end)
        end)
        menu:SetScript("OnHide", function(self) ns.Events:Unregister("GLOBAL_MOUSE_DOWN", self) end)
    end
    for _, rw in ipairs(menu.rows) do rw:Hide() end
    local y, wMax = -6, 160
    for i, item in ipairs(rows) do
        local rw = menu.rows[i]
        if not rw then
            rw = CreateFrame("Button", nil, menu)
            rw:SetHeight(22)
            rw.wash = Theme:Plate(rw, { radius = Theme.radius.control, fill = C.pickWash, ring = false })
            rw.wash:SetShown(false)
            rw.fs = Theme:Text(rw, nil, C.text, "label")
            rw.fs:SetPoint("LEFT", 10, 0)
            rw:SetScript("OnEnter", function(self) if self.fn then self.wash:SetShown(true) end end)
            rw:SetScript("OnLeave", function(self) self.wash:SetShown(false) end)
            rw:SetScript("OnClick", function(self)
                if not self.fn then return end
                menu:Hide()
                ns.Debug.Guard("Designer", self.fn)
            end)
            menu.rows[i] = rw
        end
        rw.fn = item.fn
        rw.fs:SetText(L(item.text))
        if item.fn then
            Theme:SetRole(rw.fs, "label", C.text)
        else
            Theme:SetRole(rw.fs, "hint", C.dimmer)
        end
        rw:ClearAllPoints()
        rw:SetPoint("TOPLEFT", 6, y)
        rw:SetPoint("RIGHT", menu, "RIGHT", -6, 0)
        rw:Show()
        wMax = math.max(wMax, (rw.fs:GetStringWidth() or 100) + 34)
        y = y - (item.fn and 22 or 20)
    end
    menu:SetSize(wMax, -y + 6)
    menu:ClearAllPoints()
    local cx, cy
    if GetCursorPosition then cx, cy = GetCursorPosition() end
    local sc = UIParent:GetEffectiveScale()
    if cx and sc and sc > 0 then
        menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", cx / sc + 4, cy / sc - 4)
    else
        menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    end
    menu:Show()
    menu:Raise()
end
D._menu = function() return menu end  -- tests

-- Adds an element to the frame: an entry at its default place, shown.
function D.Add(key)
    local x, y = placeOf(key)
    local e = entry(key, true)
    e.show = true
    e.x, e.y = e.x or x, e.y or y
    if SLOT_INDEX[key] then
        e.content = e.content or "hp_value"
        e.size = e.size or 11
    elseif BAR[key] then
        e.w, e.h = barSize(key)
    end
    apply()
    pick(key)
end

-- Removes an element: added ones go away, the built-in texts and symbols are switched off.
function D.Remove(key)
    local el
    for _, it in ipairs(ELEMENTS) do if it.key == key then el = it end end
    if not el then return end
    if (el.slot or el.bar or el.aura) and not el.private then
        settings().elements[key] = nil
    else
        entry(key, true).show = false
    end
    apply()
    picked = nil
    drawPreview()
    refreshInspector()
end

function D.AddMenu(anchor)
    local groups = {
        { "Texte", function(el) return el.slot end },
        { "Balken", function(el) return el.bar end },
        { "Buffs und Debuffs", function(el) return el.aura end },
        { "Symbole", function(el) return el.icon end },
        { "Texte des Fensters", function(el) return not (el.slot or el.bar or el.aura or el.icon) end },
    }
    local rows = { { text = "Hinzufügen" } }
    local any = false
    for _, g in ipairs(groups) do
        local list = {}
        for _, el in ipairs(ELEMENTS) do
            local optional = el.slot or el.bar or el.aura
            local hidden = (optional and not present(el)) or (not optional and not shownOf(el.key))
            if g[2](el) and hidden then
                list[#list + 1] = { text = "   " .. L(el.label), fn = function()
                    if el.slot or el.bar or el.aura then D.Add(el.key) else
                        entry(el.key, true).show = true
                        local x, y = placeOf(el.key)
                        local e = entry(el.key)
                        e.x, e.y = e.x or x, e.y or y
                        apply()
                        pick(el.key)
                    end
                end }
            end
        end
        if #list > 0 then
            any = true
            rows[#rows + 1] = { text = g[1] }
            for _, it in ipairs(list) do rows[#rows + 1] = it end
        end
    end
    if not any then rows[#rows + 1] = { text = "Alles ist schon da." } end
    showMenu(anchor, rows)
end

function D.ElementMenu(el, anchor)
    local added = el.slot or el.bar or el.aura
    showMenu(anchor, {
        { text = L(el.label) },
        { text = added and "Entfernen" or "Ausblenden", fn = function() D.Remove(el.key) end },
        { text = "Zurücksetzen", fn = function()
            settings().elements[el.key] = nil
            apply()
            if added then picked = nil end
            drawPreview()
            refreshInspector()
        end },
        { text = "Hinzufügen …", fn = function() D.AddMenu(anchor) end },
    })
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

-- Arrow keys: the picked element 1 px (Shift: 10 px) in frame units.
function D.Nudge(dx, dy)
    if not picked or not win or not win:IsShown() then return false end
    local e = entry(picked, true)
    if not e then return false end
    if not e.x then e.x, e.y = placeOf(picked) end
    e.x, e.y = e.x + dx, e.y + dy
    if e.show == nil then e.show = shownOf(picked) end
    if BAR[picked] then
        if not e.w then e.w, e.h = barSize(picked) end
    elseif not e.size then e.size = sizeOf(picked) end
    apply()
    ns.Debug.Guard("Designer", drawPreview)
    ns.Debug.Guard("Designer", refreshInspector)
    return true
end

function D._state() return win, boxes, function(k) picked = k end end  -- tests
