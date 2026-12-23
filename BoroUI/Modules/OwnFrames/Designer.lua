local _, ns = ...
local L = ns.L

-- Designer for the unit frames: an enlarged preview whose elements can be dragged, picked,
-- switched and sized. Stored in ownframes.frames[<frame>].elements, applied out of combat.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color

-- Layout: element list, work area with grid and snapping, position bar, undo and redo.
local W, LIST_W, CANVAS_W, CANVAS_H, PAD = 900, 190, 658, 330, 20
local GRID = 4  -- frame units between grid lines
local BOX_PAD = 3   -- pixels between a text or symbol and the frame drawn around it
local SNAP = 3  -- snap distance in frame units
local FRAMES = { { "player", "Spieler" }, { "target", "Ziel" }, { "tot", "Ziel des Ziels" }, { "focus", "Fokus" },
    { "pet", "Begleiter" }, { "party", "Gruppe" }, { "boss", "Boss" } }
local ELEMENTS = {
    { key = "name", label = "Name", sample = "Name" },
    { key = "health", label = "Lebenstext", sample = "100\194\160%" },
    { key = "level", label = "Stufe", sample = "60" },
    { key = "power", label = "Kraft-Text", sample = "100" },
}
-- Symbols (Icons.lua).
local ICON_SAMPLE = { role = "roleicon-tiny-healer", leader = "UI-HUD-UnitFrame-Player-Group-LeaderIcon",
    raidtarget = "raid", ready = "ready", combat = "UI-HUD-UnitFrame-Player-CombatIcon",
    resting = "UI-HUD-UnitFrame-Player-Rest-Flipbook", pvp = "UI-HUD-UnitFrame-Player-PVP-HordeIcon",
    assist = "Interface\\GroupFrame\\UI-Group-AssistantIcon", otherparty = "groupfinder-eye-single" }
for _, ic in ipairs(OF.ICONS or {}) do
    ELEMENTS[#ELEMENTS + 1] = { key = ic.key, label = ic.label, icon = ic }
end
-- Free text slots (Texts.lua).
local SLOT_INDEX = {}
for i, key in ipairs(OF.TEXT_SLOTS or {}) do
    SLOT_INDEX[key] = i
    ELEMENTS[#ELEMENTS + 1] = { key = key, label = "Text " .. i, slot = i }
end
-- Bars (Bars.lua).
local BAR = {}
for _, b in ipairs(OF.BAR_ELEMENTS or {}) do
    BAR[b.key] = true
    ELEMENTS[#ELEMENTS + 1] = { key = b.key, label = b.label, bar = true }
end
-- Buffs and debuffs (AuraElements.lua).
local AURA = {}
for _, a in ipairs(OF.AURA_ELEMENTS or {}) do
    AURA[a.key] = true
    ELEMENTS[#ELEMENTS + 1] = { key = a.key, label = a.label, aura = true }
end
-- Private auras (PrivateAuras.lua).
if OF.LayoutPrivate then
    AURA.private = true
    ELEMENTS[#ELEMENTS + 1] = { key = "private", label = "Private Auren", aura = true, private = true }
end
local LABELS = {}
for _, el in ipairs(ELEMENTS) do LABELS[el.key] = el.label end
-- Elements that are texts.
local TEXT_EL = { name = true, health = true, level = true, power = true }
for key in pairs(SLOT_INDEX) do TEXT_EL[key] = true end
-- The frames to choose from: the fixed ones and the raid tiers.
local function isTier(key) return OF.Raid ~= nil and OF.Raid.IsTier(key) end
local function frameChoices()
    local out = {}
    for i, fr in ipairs(FRAMES) do out[i] = fr end
    if OF.Raid and OF.Raid.IsActive() then
        for _, c in ipairs(OF.Raid.Choices()) do out[#out + 1] = c end
    end
    return out
end
-- Frames of friendly units (aura filters are restricted there).
local function friendlyKey(key) return key == "player" or key == "pet" or OF.IsGroupKey(key) end

local D = {}
OF.Designer = D
local K = ns.DesignKit  -- Options/DesignKit.lua
local menu  -- right-click menu
local win, canvas, preview, boxes, inspector
local current, picked = "player", nil

-- The real frame for a setting key (party and boss: the first one).
local function realFrame(key)
    if key == "party" then return OF.GetFrame("party1") or OF.GetFrame("partyself") end
    if key == "boss" then return OF.GetFrame("boss1") end
    -- A raid tier: its first sample tile, else its first member, while the tier is in use.
    if isTier(key) then return OF.Raid.Active() == key and (OF.Raid.Sample() or OF.Raid.Children(1)[1]) or nil end
    return OF.GetFrame(key)
end

local function settings() return OF.FrameConfig(current) end
-- Reading does not create the elements table.
local function entry(key, make)
    local o = settings()
    if not make then return type(o.elements) == "table" and o.elements[key] or nil end
    if type(o.elements) ~= "table" then o.elements = {} end
    if not o.elements[key] then o.elements[key] = {} end
    return o.elements[key]
end

-- Undo and redo: a copy of the frame's elements per change, per frame key.
local copy = ns.Copy
-- A state is always a table ({} when empty). FRAME carries size, design and, for a raid
-- tier, its arrangement.
local FRAME = "__frame"
local function snapshot()
    local els = settings().elements
    local state = type(els) == "table" and copy(els) or {}
    if isTier(current) then
        local fr = OF.Raid.State(current)
        fr.elements = nil
        state[FRAME] = fr
    elseif OF.FrameFields then
        state[FRAME] = OF.FrameFields(current)
    end
    return state
end
local function restore(state)
    local els = copy(state)
    local fr = els[FRAME]
    els[FRAME] = nil
    if fr and isTier(current) then OF.Raid.SetState(current, fr)
    elseif fr and OF.SetFrameFields then OF.SetFrameFields(current, fr) end
    settings().elements = els
end
local history = K.History(snapshot, restore, copy)
local function resetHistory()
    history:Reset(current)
    history.created = nil
end
local afterChange  -- set in build
local grid  -- the canvas' grid lines, set in build
local selectFrame  -- set in build

-- The real frames are rebuilt at most once per engine frame.
local batch = K.Batch(function()
    -- Only what differs from the applied state.
    OF:ApplyChanged()
    -- Draw again once the real frame is rebuilt.
    if win and win:IsShown() and D.redraw then D.redraw() end
end)
local flushApply, queueApply = batch.Flush, batch.Queue
D.FlushApply = flushApply

-- merge: key for steps that count as one undo step.
local function apply(fromHistory, merge)
    if not fromHistory then
        if history.key ~= current then resetHistory() end
        history:Record(merge)
    else
        history.merge = nil
    end
    queueApply()
    if afterChange then ns.Debug.Guard("Designer", afterChange) end
    -- The aura settings cards follow.
    if OF.AuraChanged then OF.AuraChanged(D) end
end
D.Apply = apply

-- Place of an element: its entry, else measured on the real frame, else a default.
local function iconOf(key)
    for _, ic in ipairs(OF.ICONS or {}) do if ic.key == key then return ic end end
end

-- The real frame's height.
local function frameHeight(o)
    if OF.Geometry then return OF.Geometry(current, o).h end
    return o.health + ((o.power or 0) > 0 and (o.power + 1) or 0) + 4
end
-- The real frame's width (fixed in the design "Blizzard").
local function frameWidth(o)
    o = o or settings()
    if OF.Geometry then return OF.Geometry(current, o).w end
    return o.width
end

local function placeOf(key)
    local e = entry(key)
    if e and e.x then return e.x, e.y end
    local ic = iconOf(key)
    if ic then return OF.IconDefault(ic, frameWidth(), frameHeight(settings())) end
    if SLOT_INDEX[key] then return OF.TextDefault(SLOT_INDEX[key], frameWidth(), frameHeight(settings()), current) end
    if BAR[key] then
        local x, y = OF.BarDefault(key, frameWidth(), frameHeight(settings()))
        return x, y
    end
    if AURA[key] then
        -- On a side of the frame, else the default place.
        local x, y = OF.AuraPlace(key, e, frameWidth(), frameHeight(settings()), settings().elements)
        return x, y
    end
    -- Measured only when all four edges are known.
    local f = realFrame(current)
    local fs = f and OF.TextElements(f)[key]
    if fs and fs:IsShown() then
        local fl, ft, sl, st = f:GetLeft(), f:GetTop(), fs:GetLeft(), fs:GetTop()
        -- A text's edges can be secret: issecretvalue decides, not type().
        local function plain(v) return not ns.IsSecret(v) and type(v) == "number" end
        if plain(fl) and plain(ft) and plain(sl) and plain(st) then
            return math.floor(sl - fl + 0.5), math.floor(st - ft + 0.5)
        end
    end
    -- Defaults inside the frame.
    local w = frameWidth()
    local defaults = { name = { 6, -6 }, health = { math.max(6, w - 50), -6 }, level = { math.max(6, w - 22), -6 },
        power = { 6, -(settings().health - 4) } }
    return defaults[key][1], defaults[key][2]
end

local function sizeOf(key)
    local e = entry(key)
    if e and type(e.size) == "number" and e.size >= 1 then return e.size end
    local ic = iconOf(key)
    if ic then return ic.size end
    if SLOT_INDEX[key] then return 11 end
    if AURA[key] then return OF.AuraValue(e, key, "size") end
    local f = realFrame(current)
    local fs = f and OF.TextElements(f)[key]
    if fs then
        local _, size = fs:GetFont()
        -- A text that was never laid out reports 0: SetFont refuses that.
        if size and size >= 1 then return math.floor(size + 0.5) end
    end
    return 12
end

-- Width and height of a bar element.
local function barSize(key)
    local e = entry(key)
    local _, _, w, h = OF.BarDefault(key, frameWidth(), frameHeight(settings()))
    return (e and e.w) or w, (e and e.h) or h
end

local function shownOf(key)
    local e = entry(key)
    if e and e.show ~= nil then return e.show end
    local ic = iconOf(key)
    if ic then return ic.default(current) end
    if key == "private" then return OF.PrivateShown(current, settings()) end
    -- An aura element shows once it has an entry.
    if AURA[key] then return e ~= nil end
    if SLOT_INDEX[key] or BAR[key] then return false end
    local o = settings()
    local map = { name = "showName", health = "showHealth", level = "showLevel", power = "showPower" }
    return o[map[key]] ~= false
end

-- Elements in the preview: base texts always, symbols when shown, the rest once added.
local function present(el)
    if el.private then return OF.PrivateShown(current, settings()) end
    if el.slot or el.bar or el.aura then return entry(el.key) ~= nil end
    if el.icon then return entry(el.key) ~= nil or shownOf(el.key) end
    return true
end

-- Rough size of an element in frame units.
local function extent(el)
    local e = entry(el.key)
    if el.aura then
        local w, _, h = OF.AuraBlock(e, el.key)
        return w, h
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

-- Where the cast bar hangs at this frame: x, y, width, height in the frame's units, or nil when
-- the frame has none, it is off, or it stands free on screen.
function D.CastPlace(key, g)
    local CB, CL = ns.CastBarModule, ns.CastLayout
    if not (CB and CL and ns.Config:IsModuleEnabled("CastBar") and CB.IsOn(key)) then return end
    local p = CL.Place(key)
    if p.mode == "free" then return end
    -- "Lichtkante": on the health bar.
    if p.side == "veil" then return 0, 0, g.w, g.h - (g.power or 0) end
    local h, gap = CL.Clamp(CL.Layout(key).height, 4, 60, 14), CL.Clamp(p.gap, -20, 60, 3)
    return 0, p.side == "above" and (gap + h) or (-g.h - gap), g.w, h
end

-- Draws the enlarged frame.
local function drawPreview()
    local o = settings()
    -- The same geometry as the real frame.
    local g = OF.Geometry(current, o)
    local powerH = g.power
    local h = g.h
    -- Fit the frame and every shown element into the canvas.
    local fw = g.w
    local left, top, right, bottom = 0, 0, fw, -h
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
    -- The cast bar is shown too, so auras can be placed clear of it.
    local cx, cy, cw, ch = D.CastPlace(current, g)
    if cx then top, bottom = math.max(top, cy), math.min(bottom, cy - ch) end
    local bw, bh = right - left, top - bottom
    scale = math.max(0.6, math.min(3, (CANVAS_W - 30) / bw, (CANVAS_H - 24) / bh))
    preview:SetSize(fw * scale, h * scale)
    preview:ClearAllPoints()
    preview:SetPoint("TOPLEFT", canvas, "TOPLEFT", (CANVAS_W - bw * scale) / 2 - left * scale,
        -((CANVAS_H - bh * scale) / 2) - top * scale)
    preview.health:ClearAllPoints()
    preview.health:SetPoint("TOPLEFT", g.barX * scale, g.barY * scale)
    preview.health:SetSize(g.barW * scale, g.health * scale)
    preview.power:SetShown(powerH > 0)
    preview.power:ClearAllPoints()
    preview.power:SetPoint("TOPLEFT", g.powerX * scale, g.powerY * scale)
    preview.power:SetSize(g.powerW * scale, math.max(1, g.round and g.power or powerH) * scale)
    if preview.portrait then
        preview.portrait:SetShown(g.portrait > 0)
        if g.portrait > 0 then
            local side = math.max(1, g.portraitSize)
            preview.portrait:ClearAllPoints()
            preview.portrait:SetPoint("TOPLEFT", g.portraitX * scale, g.portraitY * scale)
            preview.portrait:SetSize(side * scale, side * scale)
        end
    end
    preview.cast:SetShown(cx ~= nil)
    if cx then
        preview.cast:ClearAllPoints()
        preview.cast:SetPoint("TOPLEFT", preview, "TOPLEFT", cx * scale, cy * scale)
        preview.cast:SetSize(cw * scale, ch * scale)
    end
    -- Round and Blizzard designs (Styles.lua).
    if OF.StylePreview then ns.Debug.Guard("Designer", OF.StylePreview, preview, g, scale) end
    for _, el in ipairs(ELEMENTS) do
        local on = present(el)
        boxes[el.key]:SetShown(on)
        if on then ns.Debug.Guard("Designer", drawBox, el) end
    end
    if D.afterDraw then ns.Debug.Guard("Designer", D.afterDraw) end
end

-- One element box, guarded per element.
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
            -- Private auras keep their fixed gap of 2.
            local sp = el.private and 2 or (OF.AuraValue(e, el.key, "spacing") or 2)
            b:SetSize(math.max(12, per * (sz + sp) * scale), math.max(12, rows * (sz + sp) * scale))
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
            b:SetSize(px, px)
            b.tex:SetSize(px, px)
            -- The sample in the chosen style.
            local styles = OF.ICON_STYLES and OF.ICON_STYLES[el.key]
            if styles and OF.IconLook then
                local e = entry(el.key)
                local style = (e and e.style) or styles[1][1]
                local sample = ({ role = "HEALER", ready = "ready", pvp = "Horde" })[el.key]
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
            -- Font and outline as on the real text (Texts.lua), so the sample is as wide and as high.
            local e = entry(el.key)
            local file = e and e.font and ns.Look:FontPath(e.font) or Theme.bodyBold
            local px = sizeOf(el.key) * scale
            Theme:ApplyOutline(b.text, file, px, e and e.outline, "", 1)
            local ink = OF.SampleColor(e)
            b.text:SetTextColor(ink[1], ink[2], ink[3])
            local th = b.text:GetStringHeight()
            b:SetSize(math.max(8, b.text:GetStringWidth() or 30), (th and th > 0) and th or px)
        end
        b:SetAlpha(shownOf(el.key) and 1 or 0.35)
        b.plate:SetRing(picked == el.key and C.gold or C.ctlEdge)
        -- A box of another layer stacks under or over the rest, like its element.
        if not (el.bar or el.aura) then
            b.baseLevel = b.baseLevel or b:GetFrameLevel()
            b:SetFrameLevel(math.max(1, b.baseLevel + (OF.Layers.Of(entry(el.key)) - OF.Layers.STANDARD) * 2))
        end
    end
end

local function pick(key)
    if key ~= picked then history.merge = nil end
    picked = key
    drawPreview()
    refreshInspector()
end

D.Pick = pick
function D.Picked() return picked end
function D.Scale() return scale end

local function box(el)
    local b = CreateFrame("Button", nil, preview)
    b:SetMovable(true)
    b:SetClampedToScreen(true)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    -- Texts and symbols: the box is exactly as large as its content and starts where the real
    -- element starts; the frame around it lies outside (BOX_PAD), so it shifts nothing.
    local exact = not (el.bar or el.aura)
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.55, ring = C.ctlEdge, keepRing = true,
        inset = exact and -BOX_PAD or 0 })
    b.text = b:CreateFontString(nil, "OVERLAY")
    b.text:SetFont(Theme.bodyBold, 12, "")
    -- A text grows from its top left corner, like the real one; a symbol's letter stays centred.
    if exact and not el.icon then b.text:SetPoint("TOPLEFT") else b.text:SetPoint("CENTER") end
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
        elseif a and a:find("\\", 1, true) then
            b.tex:SetTexture(a)
        else
            b.tex:SetAtlas(a)
            if el.key == "resting" then b.tex:SetTexCoord(0, 0.1666, 0, 0.1666) end
        end
    end
    b:SetScript("OnMouseDown", function(self, button)
        if button == "RightButton" then return end
        -- Drag start: a click without movement writes nothing.
        self.downX, self.downY = self:GetLeft(), self:GetTop()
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
        local dx, dy = self.downX, self.downY
        self.downX, self.downY = nil, nil
        local moved = not (dx and bl and math.abs(bl - dx) < 0.5 and math.abs(bt - dy) < 0.5)
        if pl and bl and moved then
            local e = entry(el.key, true)
            e.x = math.floor((bl - pl) / scale + 0.5)
            e.y = math.floor((bt - pt) / scale + 0.5)
            if D.Snap then e.x, e.y = D.Snap(el.key, e.x, e.y, self) end
            -- A dragged aura block has a free place: it follows no side any more.
            if AURA[el.key] then e.side = nil end
            if e.show == nil then e.show = shownOf(el.key) end
            if BAR[el.key] then
                e.w, e.h = barSize(el.key)
            elseif not e.size then e.size = sizeOf(el.key) end
            apply()
        end
        ns.Debug.Guard("Designer", drawPreview)
        ns.Debug.Guard("Designer", refreshInspector)
    end)
    b:SetScript("OnEnter", function(self)
        if picked ~= el.key then self.plate:SetRing(C.ctlEdgeHi) end
        if D.HoverRow then D.HoverRow(el.key, true) end
    end)
    b:SetScript("OnLeave", function(self)
        if picked ~= el.key then self.plate:SetRing(C.ctlEdge) end
        if D.HoverRow then D.HoverRow(el.key, false) end
    end)
    return b
end

-- Nothing picked: size and design of the frame. Returns the panel's refresh.
function D.BuildFramePanel(UI, inspector)
    local sizeSets = {}
    local setHint
    local function frameChanged(field)
        return function()
            apply(false, "frame:" .. current .. ":" .. field)
            ns.Debug.Guard("Designer", drawPreview)
            setHint()
        end
    end
    for _, mode in ipairs({ "frame", "tier" }) do
        local set = {}
        local fields = mode == "tier" and OF.SizeFields((OF.Raid and OF.Raid.Tiers()[1] or {}).id or "raid20")
            or OF.SizeFields("player")
        for i, field in ipairs(fields) do
            local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
            local lb = Theme:Text(inspector, nil, C.dim, "label")
            lb:SetPoint("TOPLEFT", col * 330, -64 - row * 36)
            lb:SetText(L(field.short or field[2]))
            local st = OF.SizeStepper(UI, inspector, function() return current end, field, frameChanged(field[1]))
            st:SetPoint("TOPLEFT", col * 330 + 110, -60 - row * 36)
            set[#set + 1] = lb
            set[#set + 1] = st
            if field[1] == "portraitSize" then set.portrait = st end
        end
        sizeSets[mode] = set
    end
    local designLabel = Theme:Text(inspector, nil, C.dim, "label")
    designLabel:SetPoint("TOPLEFT", 0, -172)
    designLabel:SetText(L("Design"))
    local design = UI.Dropdown(inspector, 220, function() return OF.DesignChoices(current) end,
        function() return OF.DesignOf(current) end, function(v) OF.SetDesign(current, v) end,
        function() apply() D.redraw() end)
    design:SetPoint("TOPLEFT", 110, -168)
    local designHint = Theme:Text(inspector, nil, C.dimmer, "hint")
    designHint:SetPoint("TOPLEFT", 340, -172)
    designHint:SetWidth(CANVAS_W - 340)
    designHint:SetJustifyH("LEFT")
    designHint:SetWordWrap(true)
    local frameParts = { designLabel, design, designHint }
    -- The hint also says what the two sizes come to.
    function setHint()
        local size = OF.SizeResult(current)
        designHint:SetText((size and (size .. "\n") or "")
            .. L(isTier(current) and "Design dieser Stufe" or "Design: gilt für alle Fenster außer den Raid-Stufen"))
    end
    D._frameFields = { sets = sizeSets, design = design }  -- tests
    return function(has)
        local tier = isTier(current)
        for mode, set in pairs(sizeSets) do
            local on = not has and ((mode == "tier") == tier)
            for _, part in ipairs(set) do
                part:SetShown(on)
                if on and part.Refresh then part:Refresh() end
            end
        end
        -- The portrait's own size counts only in the design "Rund".
        sizeSets.frame.portrait:SetEnabled(OF.StyleFor(current).round == true)
        for _, part in ipairs(frameParts) do part:SetShown(not has) end
        if not has then
            design:Refresh()
            setHint()
        end
    end
end

local function build()
    local UI = ns.UI
    win = UI.Dialog("Designer", nil, W, 760, true)
    -- Keys: arrows, undo and redo, Delete, Tab.
    K.Keys(win, { nudge = function(dx, dy) return D.Nudge(dx, dy) end, undo = function() D.Undo() end,
        redo = function() D.Redo() end,
        delete = function()
            if not picked then return false end
            D.Remove(picked)
            return true
        end,
        tab = function(dir) D.PickNext(dir) end })
    -- Above the settings window.
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetToplevel(true)
    -- Frame choice, copy, undo and redo stand in the head beside the title: more height for the preview.
    local y = -12
    -- Frame dropdown.
    local which, copyBtn, newBtn
    local function shown()
        if isTier(current) then OF.Raid.PreviewTier(current) end
        newBtn:SetShown(isTier(current))
        drawPreview()
        refreshInspector()
    end
    which = UI.Dropdown(win, 160, frameChoices, function() return current end, function(v)
        current = v
        picked = nil
        resetHistory()
    end, shown)
    which:SetPoint("TOPLEFT", 120, y)
    -- "Kopieren von …": a menu picks frame and scope, the button asks once more.
    copyBtn = UI.Button(win, "Kopieren von …", 180, function(self)
        if D._copyAsk.Click() then return end
        D.CopyMenu(self)
    end)
    copyBtn:SetPoint("LEFT", which, "RIGHT", 8, 0)
    D._copyAsk = ns.DesignKit.Confirm(copyBtn, "Kopieren von …", 8)
    D._copyBtn = copyBtn  -- tests
    newBtn = UI.Button(win, "Neue Stufe als Kopie", 160, function() D.NewTierCopy() end)
    newBtn:SetPoint("LEFT", copyBtn, "RIGHT", 6, 0)
    selectFrame = function(key)
        current = key
        picked = nil
        resetHistory()
        which:Refresh()
        shown()
    end
    D.SelectFrame = selectFrame
    local topY = y
    y = -56
    local X0 = PAD + LIST_W + 12  -- left edge of the work area

    canvas = CreateFrame("Frame", nil, win)
    canvas:SetPoint("TOPLEFT", X0, y)
    canvas:SetSize(CANVAS_W, CANVAS_H)
    canvas.well = Theme:Plate(canvas, { radius = Theme.radius.nest, fill = C.wellDeep, ring = false })
    -- How the preview works, in its lower left corner.
    canvas.hint = Theme:Text(canvas, nil, C.dimmer, "hint")
    canvas.hint:SetPoint("BOTTOMLEFT", 10, 8)
    canvas.hint:SetText(L("Ziehen, anklicken, einstellen; Rechtsklick fügt hinzu oder entfernt"))
    D._canvas = canvas  -- tests
    grid = K.Grid(canvas, CANVAS_W, CANVAS_H)
    preview = CreateFrame("Frame", nil, canvas)
    preview:SetPoint("CENTER")
    preview.plate = Theme:Plate(preview, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.9 })
    preview.health = preview:CreateTexture(nil, "ARTWORK")
    preview.health:SetTexture(Theme.bar)
    preview.health:SetVertexColor(C.pos[1] * 0.7, C.pos[2] * 0.7, C.pos[3] * 0.7, 1)
    preview.power = preview:CreateTexture(nil, "ARTWORK")
    preview.power:SetTexture(Theme.bar)
    preview.power:SetVertexColor(C.power[1], C.power[2], C.power[3], 1)
    -- The cast bar's place: not an element of this designer, only shown.
    preview.cast = CreateFrame("Frame", nil, preview)
    preview.cast.plate = Theme:Plate(preview.cast, { radius = Theme.radius.control, fill = C.comb, ring = C.hairStrong,
        keepRing = true })
    preview.cast.text = Theme:Text(preview.cast, nil, C.dimmer, "label")
    preview.cast.text:SetPoint("CENTER")
    preview.cast.text:SetText(L("Zauberleiste"))
    preview.cast:Hide()
    -- Portrait place.
    preview.portrait = preview:CreateTexture(nil, "ARTWORK")
    preview.portrait:SetTexture(Theme.bar)
    preview.portrait:SetVertexColor(C.comb[1], C.comb[2], C.comb[3], 1)
    preview.portrait:Hide()
    boxes = {}
    for _, el in ipairs(ELEMENTS) do boxes[el.key] = box(el) end
    -- Nothing spills over the inspector.
    canvas:SetClipsChildren(true)
    -- Right click on the empty canvas: "Hinzufügen".
    canvas:EnableMouse(true)
    canvas:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then D.AddMenu(self) end
    end)
    local listTop = y
    y = y - CANVAS_H - 8
    D.BuildTools(UI, X0, topY, y, listTop)
    y = y - 44

    -- Inspector: the picked element.
    inspector = CreateFrame("Frame", nil, win)
    inspector:SetPoint("TOPLEFT", X0, y)
    inspector:SetSize(CANVAS_W, 280)
    D._inspector = inspector  -- DesignerCast.lua shows its own fields in this place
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
        -- A block on a side stays anchored there.
        if not e.x and not e.side then e.x, e.y = placeOf(picked) end
        apply()
    end, 8, 40, 1, function(v) return ("%d\194\160px"):format(v) end, function() drawPreview() end)
    size:SetPoint("TOPLEFT", 270, -28)
    -- Style of a symbol.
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
    -- Bars: width and height.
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
    -- Buff timer bar: spell, only mine, colour, icon.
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
        -- missText/missKey: typed text that named no spell, and its bar.
        self.missText, self.missKey = nil, nil
        if not id and not text:find("%S") and picked then
            -- Empty: no spell.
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
            -- Keep the typed text and the note; the refresh below would wipe both.
            self.missText, self.missKey = text, picked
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
    -- Buff or debuff.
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
    -- Longest duration (0 = off): tells two debuffs apart where the spell may not be asked.
    local durLabel = Theme:Text(inspector, nil, C.dim, "label")
    durLabel:SetPoint("TOPLEFT", 440, -136)
    durLabel:SetText(L("Dauer bis"))
    local dur = UI.Stepper(inspector, function()
        local e = picked and entry(picked)
        return e and tonumber(e.maxDur) or 0
    end, barSet("maxDur"), 0, 3600, 5, function(v)
        if v <= 0 then return L("Aus") end
        return ("%d\194\160s"):format(v)
    end, redraw, { edit = true })
    dur:SetPoint("TOPLEFT", 520, -132)
    local buffParts = { spellLabel, spell, spellHint, mine, iconCheck, nameCheck, timeCheck, kindChoice, colorChoice, swatch,
        durLabel, dur }
    buffParts.dur = dur

    -- Buffs and debuffs: filter, count, per row, growth, time.
    local function auraSet(field)
        return function(v)
            if not picked then return end
            local e = entry(picked, true)
            if not e.x and not e.side then e.x, e.y = placeOf(picked) end
            if e.show == nil then e.show = true end
            -- A click on a filter switches it on or off; "Alle" replaces the rest.
            if field == "filter" then
                local set, hide = OF.AuraFilterSet(picked, e), OF.AuraHiddenSet(e)
                if v == "all" or set.all then set = { [v] = true } else set[v] = not set[v] or nil end
                if not next(set) then set = { all = true } end
                hide[v] = nil  -- a shown filter is not hidden as well
                OF.SetAuraFilters(picked, e, set, hide)
            else
                e[field] = v
            end
            apply()
        end
    end
    local function auraGet(field) return function() return picked and AURA[picked] and OF.AuraValue(entry(picked), picked, field) end end
    local filterLabel = Theme:Text(inspector, nil, C.dim, "label")
    filterLabel:SetPoint("TOPLEFT", 0, -100)
    filterLabel:SetText(L("Filter"))
    local auraFilters = {}
    for key, list in pairs(OF.AURA_FILTERS or {}) do
        -- Several filters at once: the list ticks what is on, the button names all of them.
        local ch = UI.Dropdown(inspector, 240, function()
            local set, out = OF.AuraFilterSet(key, entry(key)), {}
            for i, c in ipairs(list) do out[i] = { c[1], set[c[1]] and L("%s (an)"):format(L(c[2])) or c[2] } end
            return out
        end, function() return OF.AuraShownText(key, entry(key)) end, auraSet("filter"), redraw)
        ch:SetPoint("TOPLEFT", 60, -96)
        auraFilters[key] = ch
    end
    -- One sentence beside the choice: what the picked filter shows.
    local filterHelp = Theme:Text(inspector, nil, C.dimmer, "hint")
    filterHelp:SetPoint("TOPLEFT", 310, -93)
    filterHelp:SetWidth(190)
    filterHelp:SetJustifyH("LEFT")
    filterHelp:SetWordWrap(true)
    if filterHelp.SetMaxLines then filterHelp:SetMaxLines(3) end
    filterLabel.help = filterHelp
    D._filterHelp = filterHelp  -- tests
    D._auraFilters, D._pickFilter = auraFilters, auraSet("filter")  -- tests
    -- Icons per row and rows.
    local function auraRows() return picked and AURA[picked] and OF.AuraRows(entry(picked), picked) or 1 end
    local perLabel = Theme:Text(inspector, nil, C.dim, "label")
    perLabel:SetPoint("TOPLEFT", 0, -136)
    perLabel:SetText(L("Je Reihe"))
    local per = UI.Stepper(inspector, function() return auraGet("perRow")() or 6 end, function(v)
        if not picked then return end
        local r = auraRows()
        entry(picked, true).max = v * r
        auraSet("perRow")(v)
    end, 1, 20, 1, function(v) return ("%d"):format(v) end, redraw, { edit = true })
    per:SetPoint("TOPLEFT", 70, -132)
    local rowsLabel = Theme:Text(inspector, nil, C.dim, "label")
    rowsLabel:SetPoint("TOPLEFT", 225, -136)
    rowsLabel:SetText(L("Reihen"))
    local rowsStep = UI.Stepper(inspector, auraRows, function(v)
        if not picked then return end
        auraSet("max")(v * (auraGet("perRow")() or 6))
    end, 1, 10, 1, function(v) return ("%d"):format(v) end, redraw, { edit = true })
    rowsStep:SetPoint("TOPLEFT", 280, -132)
    -- Gap between the icons.
    local gapLabel = Theme:Text(inspector, nil, C.dim, "label")
    gapLabel:SetPoint("TOPLEFT", 430, -136)
    gapLabel:SetText(L("Abstand"))
    local gapStep = UI.Stepper(inspector, function() return auraGet("spacing")() or 2 end, auraSet("spacing"), 0, 12, 1,
        Theme.Px, redraw)
    gapStep:SetPoint("TOPLEFT", 500, -132)
    -- Free place, or a side of the frame the block follows.
    local sidePick = UI.Dropdown(inspector, 150, OF.AURA_SIDES_FREE, function()
        local e = picked and entry(picked)
        return e and not e.x and e.side or "free"
    end, function(v)
        if not picked then return end
        local e = entry(picked, true)
        if e.show == nil then e.show = true end
        if v == "free" then
            if not e.x then e.x, e.y = placeOf(picked) end
            e.side = nil
        else
            OF.SetAuraSide(e, picked, v)
        end
        apply()
    end, redraw)
    sidePick:SetPoint("TOPLEFT", 508, -96)
    -- Growth direction.
    local grow = UI.Dropdown(inspector, 200, OF.AURA_GROW_GRID or OF.AURA_GROW or {}, function()
        local e = picked and entry(picked)
        local x = auraGet("grow")() or "right"
        return (e and e.growY == "up") and (x .. "_up") or x
    end, function(v)
        if not picked then return end
        local e = entry(picked, true)
        if not e.x and not e.side then e.x, e.y = placeOf(picked) end
        if e.show == nil then e.show = true end
        e.grow, e.growY = (v:gsub("_up$", "")), v:find("_up$") and "up" or nil
        apply()
    end, redraw)
    grow:SetPoint("TOPLEFT", 0, -168)
    local timeAura = UI.Check(inspector, 110, "Restzeit", function() return auraGet("time")() and true or false end,
        auraSet("time"), redraw)
    timeAura:SetPoint("TOPLEFT", 230, -168)
    -- Buffs: longest duration shown (0 = off).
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
    -- Spell lists: only / without (IDs or names, comma separated).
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
    local auraParts = { filterLabel, perLabel, per, rowsLabel, rowsStep, grow, timeAura, onlyLabel, onlyBox, withoutLabel,
        withoutBox, onlyBox.hintFs, withoutBox.hintFs, gapLabel, gapStep, sidePick }
    D._auraGap, D._auraSide = gapStep, sidePick  -- read by refreshInspector (upvalue limit) and tests
    local buffOnly = { maxLabel, maxDur }

    -- Content of a free text slot.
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
        -- Choosing a content switches the slot on.
        if e.show == nil then e.show = true end
        if not e.x then e.x, e.y = placeOf(picked) end
        if not e.size then e.size = sizeOf(picked) end
        apply()
    end, function() ns.Debug.Guard("Designer", drawPreview) ns.Debug.Guard("Designer", refreshInspector) end)
    content:SetPoint("TOPLEFT", 60, -96)
    -- Font and outline of a text; "Wie alle" stores nothing.
    local function textSet(field, v)
        if not picked then return end
        local e = entry(picked, true)
        e[field] = v
        if e.show == nil then e.show = shownOf(picked) end
        if not e.x then e.x, e.y = placeOf(picked) end
        if not e.size then e.size = sizeOf(picked) end
        apply()
    end
    local function textGet(field)
        local e = picked and entry(picked)
        return e and e[field]
    end
    local fontLabel = Theme:Text(inspector, nil, C.dim, "label")
    fontLabel:SetText(L("Schriftart"))
    local fontPick = K.FontPicker(inspector, 200, textGet, textSet, redraw)
    local outlineLabel = Theme:Text(inspector, nil, C.dim, "label")
    outlineLabel:SetText(L("Kontur"))
    local outlinePick = K.OutlinePicker(inspector, 200, textGet, textSet, redraw)
    -- The name only: left from its spot, or centred on it (the sample's middle).
    local alignLabel = Theme:Text(inspector, nil, C.dim, "label")
    alignLabel:SetText(L("Textausrichtung"))
    local alignPick = UI.Choice(inspector, { { "LEFT", "Links" }, { "CENTER", "Mitte" } },
        function() return textGet("justify") == "CENTER" and "CENTER" or "LEFT" end,
        function(v)
            textSet("justify", v == "CENTER" and "CENTER" or nil)
            local e, b = entry(picked), boxes[picked]
            if e then e.centerWidth = v == "CENTER" and b and (b:GetWidth() or 0) / scale or nil end
            apply()
        end, redraw)
    local textParts = { fontLabel, fontPick, outlineLabel, outlinePick }
    textParts.align = { alignLabel, alignPick }  -- shown for the name only
    D._textStyle = { font = fontPick, outline = outlinePick, align = alignPick }  -- tests
    -- Colour of the text; "Standard" stores nothing.
    do
        local label = Theme:Text(inspector, nil, C.dim, "label")
        label:SetText(L("Farbe"))
        local function set(v, rgb)
            if not picked then return end
            local e = entry(picked, true)
            -- "Eigene Farbe" from the list starts with the colour shown now.
            if v == "custom" and not rgb then rgb = copy(OF.SampleColor(e)) end
            e.color, e.rgb = v, rgb
            apply()
        end
        local parts
        local function changed()
            redraw()
            parts[2]:Refresh()
            parts[3]:Refresh()
        end
        local list = UI.Dropdown(inspector, 200, function()
            local out = { { "default", "Standard" }, { "class", "Klassenfarbe" } }
            -- The power's colour for texts that can show power.
            if picked == "power" or SLOT_INDEX[picked] then out[3] = { "power", "Kraftfarbe" } end
            out[#out + 1] = { "custom", "Eigene Farbe" }
            return out
        end, function() return textGet("color") or "default" end,
            function(v) set(v ~= "default" and v or nil) end, function() changed() end)
        local swatch = UI.ColorSwatch(inspector, function() return OF.SampleColor(picked and entry(picked)) end,
            function(rgb) set("custom", rgb) end, function() changed() end,
            function() return textGet("color") == "custom" end)
        parts = { label, list, swatch }
        textParts.color, D._textStyle.color, D._textStyle.swatch = parts, list, swatch
    end
    local reset = UI.Button(inspector, "Element zurücksetzen", 180, function()
        if picked then D.ResetElement(picked) end
    end)
    reset:SetPoint("TOPLEFT", 0, -64)
    -- Reset asks first: a second click within a few seconds resets.
    local resetAsk
    local resetAll = UI.Button(inspector, "Alle Elemente zurücksetzen", 210, function()
        if not resetAsk.Click() then resetAsk.Arm(L("Wirklich alle zurücksetzen?"), D.ResetAll) end
    end)
    resetAsk = ns.DesignKit.Confirm(resetAll, "Alle Elemente zurücksetzen")
    resetAll:SetPoint("TOPLEFT", 190, -64)
    D._resetAll = resetAll  -- tests
    -- Layer of a text or symbol: what lies over what (Layers.lua).
    local Y = OF.Layers
    local layerLabel = Theme:Text(inspector, nil, C.dim, "label")
    layerLabel:SetPoint("TOPLEFT", 420, -68)
    layerLabel:SetText(L("Ebene"))
    local layer = UI.Stepper(inspector, function() return Y.Of(picked and entry(picked)) end, function(v)
        if not picked then return end
        local e = entry(picked, true)
        e.layer = v ~= Y.STANDARD and v or nil
        if not e.x then e.x, e.y = placeOf(picked) end
        if e.show == nil then e.show = shownOf(picked) end
        if not e.size then e.size = sizeOf(picked) end
        apply()
    end, Y.MIN, Y.MAX, 1, function(v) return L(Y.NAMES[v] or Y.NAMES[Y.STANDARD]) end, redraw)
    layer:SetPoint("TOPLEFT", 470, -64)
    layer.label = layerLabel
    D._layer = layer  -- also read by refreshInspector (upvalue limit) and tests
    local note = Theme:Text(inspector, nil, C.dimmer, "hint")
    note:SetPoint("TOPLEFT", 0, -98)
    -- Wrapped inside the card.
    note:SetWidth(CANVAS_W)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)
    note:SetText(L("Unter „Gruppe“ gilt das Design für alle Gruppenzeilen, unter „Boss“ für alle Bossfenster. Im Kampf lassen sich die Fenster nicht umbauen."))

    local frameRefresh = D.BuildFramePanel(UI, inspector)

    refreshInspector = function()
        local has = picked ~= nil
        none:SetShown(not has)
        -- The frame's own fields while nothing is picked.
        frameRefresh(has)
        show:SetShown(has)
        sizeLabel:SetShown(has)
        size:SetShown(has)
        reset:SetShown(has)
        -- Nothing picked: the frame's own fields stand in the button's row, it moves below them.
        D._resetAll:ClearAllPoints()
        D._resetAll:SetPoint("TOPLEFT", has and 190 or 0, has and -64 or -208)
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
        local layered = has and (TEXT_EL[picked] == true or (OF.ICON_STYLES ~= nil and iconOf(picked) ~= nil))
        local ly = D._layer
        ly.label:SetShown(layered)
        ly:SetShown(layered)
        if layered then ly:Refresh() end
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
            if spell.missKey ~= picked then spell.missText = nil end
            if not spell:HasFocus() then spell:SetText(spell.missText or (e and e.spell and tostring(e.spell)) or "") end
            local hint = e and e.spell and OF.SpellLabel and OF.SpellLabel(e.spell) or ""
            -- A debuff bar without a spell shows any debuff of the player.
            if e and e.kind == "debuff" and type(e.spell) ~= "number" then
                hint = L("Ohne Zauber: zeigt jeden eigenen Debuff")
            end
            if e and type(e.spell) == "number" and OF.BuffSpellAllowed and not OF.BuffSpellAllowed(e, current) then
                hint = L("%s: Blizzard lässt den Zauberfilter an Verbündeten nicht zu. Zeigt deine Debuffs; mit „Dauer bis“ eingrenzen"):format(hint)
            end
            buffParts.dur:Refresh()
            if spell.missText then hint = L("Name nicht gefunden: ID eingeben (oder der Effekt ist gerade auf dir oder dem Ziel)") end
            spellHint:SetText(hint)
            for _, part in ipairs({ mine, iconCheck, nameCheck, timeCheck, kindChoice, colorChoice, swatch }) do part:Refresh() end
        end
        local isAura = has and AURA[picked] == true
        for _, part in ipairs(auraParts) do part:SetShown(isAura) end
        if isAura and picked == "private" then
            -- Private auras: only size, count and per line.
            for _, part in ipairs({ filterLabel, grow, timeAura, onlyLabel, onlyBox, withoutLabel, withoutBox,
                onlyBox.hintFs, withoutBox.hintFs, auraParts[14], auraParts[15], auraParts[16] }) do part:SetShown(false) end
        end
        for key, ch in pairs(auraFilters) do
            ch:SetShown(isAura and picked == key)
            if isAura and picked == key then ch:Refresh() end
        end
        local help = isAura and OF.AURA_FILTER_HELP[picked] or nil
        filterLabel.help:SetShown(help ~= nil)
        if help then
            -- One filter: its sentence. Several: how to pick more.
            local names = OF.AuraFilterList(picked, entry(picked))
            filterLabel.help:SetText(L(#names > 1 and "Mehrere Filter: ein Klick in der Liste schaltet einen an oder aus."
                or help[names[1]] or ""))
        end
        for _, part in ipairs(buffOnly) do part:SetShown(isAura and picked == "buffs") end
        if isAura and picked == "buffs" then maxDur:Refresh() end
        if isAura then
            per:Refresh() rowsStep:Refresh() grow:Refresh() timeAura:Refresh() anyStyle = true
            D._auraGap:Refresh() D._auraSide:Refresh()
            local e = entry(picked)
            for _, box in ipairs({ onlyBox, withoutBox }) do
                if not box:HasFocus() then box:SetText(listText(e and e[box.field])) end
                box.hintFs:SetText("")
            end
            if picked == "debuffs" and friendlyKey(current) then
                onlyBox.hintFs:SetText(L("Auf Gruppe und dir lässt das Spiel „Nur“ und „Ohne“ bei Debuffs nicht zu"))
            elseif picked ~= "private" and (current == "target" or current == "focus" or current == "tot" or current == "boss") then
                -- Decided at run time by the unit's side.
                onlyBox.hintFs:SetText(L(picked == "buffs" and "„Nur“ und „Ohne“ wirken bei Buffs nur auf freundlichen Einheiten"
                    or "„Nur“ und „Ohne“ wirken bei Debuffs nur auf feindlichen Einheiten"))
            end
        end
        local isSlot = has and SLOT_INDEX[picked] ~= nil
        contentLabel:SetShown(isSlot)
        content:SetShown(isSlot)
        if isSlot then content:Refresh() anyStyle = true end
        styleLabel:SetShown(anyStyle and not isSlot and not isP2 and not isAura)
        -- Texts: font and outline.
        local isText = has and TEXT_EL[picked] == true
        local ty = isSlot and -132 or -96
        fontLabel:ClearAllPoints()
        fontLabel:SetPoint("TOPLEFT", 0, ty - 4)
        fontPick:ClearAllPoints()
        fontPick:SetPoint("TOPLEFT", 70, ty)
        outlineLabel:ClearAllPoints()
        outlineLabel:SetPoint("TOPLEFT", 290, ty - 4)
        outlinePick:ClearAllPoints()
        outlinePick:SetPoint("TOPLEFT", 345, ty)
        for _, part in ipairs(textParts) do part:SetShown(isText) end
        if isText then fontPick:Refresh() outlinePick:Refresh() end
        for i, part in ipairs(textParts.color) do
            part:ClearAllPoints()
            part:SetPoint("TOPLEFT", i == 1 and 0 or i == 2 and 70 or 285, ty - (i == 1 and 40 or 36))
            part:SetShown(isText)
            if isText and i > 1 then part:Refresh() end
        end
        local isName = picked == "name"
        for i, part in ipairs(textParts.align) do
            part:ClearAllPoints()
            part:SetPoint("TOPLEFT", i == 1 and 0 or 110, ty - (i == 1 and 76 or 72))
            part:SetShown(isName)
        end
        if isName then textParts.align[2]:Refresh() end
        note:ClearAllPoints()
        note:SetPoint("TOPLEFT", 0, (not has and -244) or (isAura and -244) or (isBuff and -200) or (isText and (ty - (isName and 110 or 74)))
            or (anyStyle and -134 or -98))
    end

    win:HookScript("OnShow", function()
        resetHistory()
        if OF.SetPreview and not InCombatLockdown() then OF.SetPreview(true) end
        -- A raid tier that is gone meanwhile.
        if current:find("^raid") and not isTier(current) then current = "player" end
        which:Refresh()
        ns.Debug.Guard("Designer", shown)
    end)
    win:HookScript("OnHide", function()
        if menu then menu:Hide() end
        flushApply()
        if OF.IsPreview and OF.IsPreview() then OF.SetPreview(false) end
    end)
end

-- A small menu in BoroUI's look. Closes on a choice, Escape and with the designer.
local catcher
local function showMenu(anchor, rows)
    if not menu then
        menu = CreateFrame("Frame", "BorometerDesignerMenu", UIParent)
        menu:SetFrameStrata("TOOLTIP")
        menu:SetFrameLevel(50)
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        Theme:Plate(menu, { radius = Theme.radius.popover, grad = Theme.grad.lift2, ring = C.hairStrong, lit = true })
        menu.rows = {}
        if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BorometerDesignerMenu") end
        -- A full-screen invisible catcher under the menu takes the click that closes it.
        catcher = CreateFrame("Button", nil, UIParent)
        catcher:SetAllPoints(UIParent)
        catcher:SetFrameStrata("TOOLTIP")
        catcher:RegisterForClicks("AnyUp")
        catcher:SetScript("OnClick", function() menu:Hide() end)
        catcher:Hide()
        menu:SetScript("OnShow", function(self)
            catcher:SetFrameLevel(math.max(0, self:GetFrameLevel() - 1))
            catcher:Show()
        end)
        menu:SetScript("OnHide", function() catcher:Hide() end)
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
D.ShowMenu = showMenu

-- Adds an element at its default place.
function D.Add(key)
    -- Default auras come back on their side.
    if AURA[key] and key ~= "private" and not entry(key) and OF.AuraHasDefault(current, key) then
        OF.AuraEntry(current, key, true).show = true
        apply()
        pick(key)
        return
    end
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

-- Removes an element; built-in texts and symbols are switched off.
function D.Remove(key)
    local el
    for _, it in ipairs(ELEMENTS) do if it.key == key then el = it end end
    if not el then return end
    if (el.slot or el.bar or el.aura) and not el.private then
        if type(settings().elements) == "table" then settings().elements[key] = nil end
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
        { text = "Zurücksetzen", fn = function() D.ResetElement(el.key, added) end },
        { text = "Hinzufügen …", fn = function() D.AddMenu(anchor) end },
    })
end

-- Element list, tool bar and position bar -------------------------------------------------------
local gridOn, snapOn = true, true
local listRows, hoverKey = {}, nil
local posBar, posX, posY, undoBtn, redoBtn, tag = nil, nil, nil, nil, nil, nil

local function isOptional(el) return el.slot or el.bar or el.aura end

-- Elements the list shows.
local function listed()
    local out = {}
    for _, el in ipairs(ELEMENTS) do
        if present(el) or not isOptional(el) then out[#out + 1] = el end
    end
    return out
end

local function toggleShown(el)
    if isOptional(el) then
        if present(el) then D.Remove(el.key) else D.Add(el.key) end
        return
    end
    local e = entry(el.key, true)
    local on = not shownOf(el.key)
    e.show = on
    if on and not e.x then e.x, e.y = placeOf(el.key) end
    apply()
    drawPreview()
    refreshInspector()
end

local function refreshList()
    local els = listed()
    for i, row in ipairs(listRows) do
        local el = els[i]
        row:SetShown(el ~= nil)
        if el then
            row.el = el
            local on = present(el) and shownOf(el.key)
            row.fs:SetText(L(el.label))
            local sel = picked == el.key
            Theme:SetRole(row.fs, sel and "labelBold" or "label", sel and C.lite or (on and C.text or C.dimmer))
            row.sel:SetShown(sel)
            row.hover:SetShown(not sel and hoverKey == el.key)
            row.dotOn:SetShown(on)
        end
    end
end
D.RefreshList = refreshList

-- Picks the next (1) or previous (-1) element.
function D.PickNext(dir)
    local keys = {}
    for _, el in ipairs(listed()) do if present(el) then keys[#keys + 1] = el.key end end
    if #keys == 0 then return nil end
    local at = 0
    for i, k in ipairs(keys) do if k == picked then at = i end end
    local i
    if at == 0 then i = dir > 0 and 1 or #keys else i = (at - 1 + dir) % #keys + 1 end
    pick(keys[i])
    return keys[i]
end

function D.HoverRow(key, on)
    hoverKey = on and key or nil
    refreshList()
end

-- Snaps a dropped element to the frame's edges or centre, else to the grid.
function D.Snap(key, x, y, b)
    if not snapOn then return x, y end
    local o = settings()
    local fw, fh = frameWidth(o), frameHeight(o)
    local w, h = (b:GetWidth() or 0) / scale, (b:GetHeight() or 0) / scale
    local sx, hitX = K.SnapNear(x, { 0, (fw - w) / 2, fw - w }, SNAP)
    local sy, hitY = K.SnapNear(y, { 0, -(fh - h) / 2, -(fh - h) }, SNAP)
    if not hitX and gridOn then sx = math.floor(x / GRID + 0.5) * GRID end
    if not hitY and gridOn then sy = math.floor(y / GRID + 0.5) * GRID end
    return sx, sy
end

-- Aligns the picked element on the frame.
function D.Align(where)
    if not picked or not boxes[picked] then return end
    local o = settings()
    local fw, fh = frameWidth(o), frameHeight(o)
    local b = boxes[picked]
    local w, h = (b:GetWidth() or 0) / scale, (b:GetHeight() or 0) / scale
    local e = entry(picked, true)
    if not e.x then e.x, e.y = placeOf(picked) end
    if where == "left" then e.x = 0
    elseif where == "hcenter" then e.x = math.floor((fw - w) / 2 + 0.5)
    elseif where == "right" then e.x = math.floor(fw - w + 0.5)
    elseif where == "top" then e.y = 0
    elseif where == "vcenter" then e.y = -math.floor((fh - h) / 2 + 0.5)
    elseif where == "bottom" then e.y = -math.floor(fh - h + 0.5) end
    if e.show == nil then e.show = shownOf(picked) end
    if BAR[picked] then
        if not e.w then e.w, e.h = barSize(picked) end
    elseif not e.size then e.size = sizeOf(picked) end
    apply()
    drawPreview()
    refreshInspector()
end

-- What an element is reset to: nothing, except the auras BoroUI gives by default.
local function defaultEntry(key)
    if AURA[key] and key ~= "private" and OF.AuraHasDefault(current, key) then return OF.AuraFresh(current, key) end
end

-- One element back to its default.
function D.ResetElement(key, unpick)
    local def = defaultEntry(key)
    if def then
        if type(settings().elements) ~= "table" then settings().elements = {} end
        settings().elements[key] = def
    elseif type(settings().elements) == "table" then
        settings().elements[key] = nil
    else
        return
    end
    apply()
    if unpick and not def then picked = nil end
    drawPreview()
    refreshInspector()
end

-- All elements back to the layout's places (undoable).
function D.ResetAll()
    local els
    for _, a in ipairs(OF.AURA_ELEMENTS) do
        local def = defaultEntry(a.key)
        if def then
            els = els or {}
            els[a.key] = def
        end
    end
    settings().elements = els
    apply()
    drawPreview()
    refreshInspector()
end

-- Takes over another frame's layout ("elements" | "all"), or makes a new tier as a copy.
local function knownFrame(key)
    if isTier(key) then return true end
    for _, fr in ipairs(FRAMES) do if fr[1] == key then return true end end
    return false
end
function D.CopyFrom(id, what)
    if id == current or not knownFrame(id) then return false end
    if history.key ~= current then resetHistory() end
    if not OF.CopyFrame(id, current, what or "all") then return false end
    picked = nil
    apply()
    drawPreview()
    refreshInspector()
    return true
end
function D.NewTierCopy()
    if not isTier(current) then return nil end
    local from = current
    local id = OF.Raid.AddTier(from)
    if not id then
        ns.Debug.Print(L("Mehr als sieben Raid-Stufen gehen nicht."))
        return nil
    end
    selectFrame(id)
    history.created = { id = id, from = from }
    if afterChange then ns.Debug.Guard("Designer", afterChange) end
    return id
end
-- Menu of "Kopieren von …".
function D.CopyMenu(anchor)
    local rows = {}
    local function label(id)
        for _, c in ipairs(frameChoices()) do if c[1] == id then return L(c[2]) end end
        return id
    end
    for _, scope in ipairs({ { "elements", "Nur Elemente (Texte, Symbole, Balken, Auren)" },
        { "all", "Elemente, Größe und Design" } }) do
        rows[#rows + 1] = { text = scope[2] }
        for _, c in ipairs(frameChoices()) do
            if c[1] ~= current then
                rows[#rows + 1] = { text = "   " .. L(c[2]), fn = function()
                    local q = L(scope[1] == "all" and "Alles von %s?" or "Elemente von %s?")
                    D._copyAsk.Arm(q:format(label(c[1])), function() D.CopyFrom(c[1], scope[1]) end)
                end }
            end
        end
    end
    D.ShowMenu(anchor, rows)
end
function D.Current() return current end

function D.Undo()
    -- A tier just made as a copy: undo removes it.
    local made = history.created
    if #history.undo == 0 and made and made.id == current then
        OF.Raid.RemoveTier(made.id)
        selectFrame(made.from)
        OF:Apply()
        return
    end
    if not history:Undo() then return end
    apply(true)
    drawPreview()
    refreshInspector()
end

function D.Redo()
    if not history:Redo() then return end
    apply(true)
    drawPreview()
    refreshInspector()
end

-- Grid lines and the tag over the picked element.
local function drawGrid()
    if not (grid and preview) then return end
    grid:Draw(gridOn, preview:GetLeft(), preview:GetTop(), K.GridPx(GRID, scale))
end

D.afterDraw = function()
    drawGrid()
    if tag then
        local b = picked and boxes[picked]
        if b and b:IsShown() then
            local x, y = placeOf(picked)
            tag.fs:SetText(("%s  ·  %d, %d"):format(L(LABELS[picked] or picked), x or 0, y or 0))
            tag:SetSize((tag.fs:GetStringWidth() or 60) + 14, 18)
            tag:ClearAllPoints()
            tag:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 0, 3)
            tag:Show()
        else
            tag:Hide()
        end
    end
    refreshList()
    if posBar then
        local has = picked ~= nil
        for _, part in ipairs(posBar.parts) do part:SetShown(has) end
        posBar.hint:SetShown(not has)
        if has then posX:Refresh() posY:Refresh() end
    end
    if undoBtn then
        undoBtn:SetAlpha(#history.undo > 0 and 1 or 0.4)
        redoBtn:SetAlpha(#history.redo > 0 and 1 or 0.4)
    end
end
afterChange = function() D.afterDraw() end
D.redraw = function()
    ns.Debug.Guard("Designer", drawPreview)
    ns.Debug.Guard("Designer", refreshInspector)
end
-- A settings card changed an aura entry.
if OF.OnAuraChanged then
    OF.OnAuraChanged(D, function() if win and win:IsShown() then D.redraw() end end)
end

function D.BuildTools(UI, X0, topY, barY, listTop)
    -- Undo and redo buttons.
    redoBtn = UI.Button(win, "Wiederholen", 104, function() D.Redo() end)
    -- Left of the close button.
    redoBtn:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD - 28, topY)
    undoBtn = UI.Button(win, "Rückgängig", 104, function() D.Undo() end)
    undoBtn:SetPoint("RIGHT", redoBtn, "LEFT", -6, 0)

    -- The element list on the left.
    local list = CreateFrame("Frame", nil, win)
    list:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, listTop)
    list:SetSize(LIST_W, CANVAS_H + 8 + 44 + 280)
    -- The window ends one margin below the list and the fields: no empty strip at the bottom.
    win:SetHeight(-listTop + list:GetHeight() + PAD)
    list.card = Theme:Plate(list, { radius = Theme.radius.nest, fill = C.pitch, alpha = 0.42, ring = false })
    D._list = list  -- DesignerCast.lua adds the cast bar's row
    local head = UI.FieldHead(list, "Elemente")
    head:SetPoint("TOPLEFT", 10, -8)
    local add = UI.Button(list, "+ Hinzufügen", LIST_W - 20, function(self) D.AddMenu(self) end)
    add:SetPoint("TOPLEFT", 10, -32)
    for i = 1, 26 do
        local row = K.ListRow(list, { height = 20, hover = true, tip = true,
            onDot = function(r) if r.el then toggleShown(r.el) end end })
        row:SetPoint("TOPLEFT", 6, -64 - (i - 1) * 20)
        row:SetPoint("RIGHT", list, "RIGHT", -6, 0)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:SetScript("OnClick", function(self, button)
            if not self.el then return end
            if not present(self.el) then toggleShown(self.el) end
            pick(self.el.key)
            if button == "RightButton" then D.ElementMenu(self.el, self) end
        end)
        row:SetScript("OnEnter", function(self)
            if not self.el then return end
            hoverKey = self.el.key
            local b = boxes[self.el.key]
            if b and picked ~= self.el.key then b.plate:SetRing(C.ctlEdgeHi) end
            refreshList()
        end)
        row:SetScript("OnLeave", function(self)
            if not self.el then return end
            hoverKey = nil
            local b = boxes[self.el.key]
            if b and picked ~= self.el.key then b.plate:SetRing(C.ctlEdge) end
            refreshList()
        end)
        listRows[i] = row
    end
    K.GridChecks(list, LIST_W - 20, function() return gridOn end, function(v) gridOn = v end,
        function() return snapOn end, function(v) snapOn = v end, function() drawGrid() end)

    -- Tag over the picked element.
    tag = CreateFrame("Frame", nil, canvas)
    tag:SetFrameLevel(canvas:GetFrameLevel() + 30)
    Theme:Plate(tag, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.92, ring = C.gold })
    tag.fs = Theme:Text(tag, nil, C.lite, "hint")
    tag.fs:SetPoint("CENTER")
    tag:Hide()

    -- Position bar: X, Y and align buttons.
    local function setPos(axis)
        return function(v)
            if not picked then return end
            local e = entry(picked, true)
            if not e.x then e.x, e.y = placeOf(picked) end
            e[axis] = v
            if e.show == nil then e.show = shownOf(picked) end
            if BAR[picked] then
                if not e.w then e.w, e.h = barSize(picked) end
            elseif not e.size then e.size = sizeOf(picked) end
            apply()
        end
    end
    posBar = K.PosBar(win, X0, barY, CANVAS_W, {
        getX = function() return picked and (placeOf(picked)) or 0 end, setX = setPos("x"),
        getY = function()
            if not picked then return 0 end
            local _, y = placeOf(picked)
            return y or 0
        end, setY = setPos("y"), xMin = -300, xMax = 500, yMin = -300, yMax = 300,
        onChange = function() drawPreview() end, align = function(where) D.Align(where) end })
    posBar.hint:SetText(L("Ein Element in der Liste oder der Vorschau wählen; dann hier genau setzen und ausrichten."))
    posX, posY = posBar.posX, posBar.posY
end

-- key: the frame to show, else the one shown last.
local function knownKey(key)
    if type(key) ~= "string" then return false end
    if isTier(key) or OF.GetFrame(key) then return true end
    for _, fr in ipairs(FRAMES) do if fr[1] == key then return true end end
    return false
end
function D.Open(key)
    if InCombatLockdown() then
        ns.Debug.Print(L("Der Designer geht nur außerhalb des Kampfes."))
        return
    end
    if knownKey(key) and key ~= current then
        if win and win:IsShown() then
            selectFrame(key)
        else
            picked = nil
            current = key
        end
    end
    if not win then build() end
    win:ClearAllPoints()
    win:SetPoint("CENTER")
    win:Show()
    win:Raise()
end

-- Arrow keys: 1 px (Shift: 10 px) in frame units.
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
    -- Consecutive steps of one element are one undo step.
    apply(false, "nudge:" .. current .. ":" .. picked)
    ns.Debug.Guard("Designer", drawPreview)
    ns.Debug.Guard("Designer", refreshInspector)
    return true
end

D.Frames = frameChoices
function D._state() return win, boxes, function(k) picked = k end, preview end  -- tests
