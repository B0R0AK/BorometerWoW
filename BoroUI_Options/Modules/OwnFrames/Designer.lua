local ns = BoroUI_NS
local L = ns.L

-- The stage of the unit frames on their settings pages: the enlarged frame (DesignerStage.lua) whose
-- parts can be dragged, picked, switched and sized, and the fields of the picked part. Stored in
-- ownframes.frames[<frame>].elements, applied out of combat. Its place on the page: DesignerPage.lua,
-- state buttons and the tool bar at the picked part: DesignerTools.lua.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color

local CARD_W = 340  -- the card with the fields
local FIELD_W, CARD_PAD = 200, 16
local STATES_W, HINT_H = 124, 34  -- room for the state buttons at the left, the hint at the bottom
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
local ICON_SAMPLE = { raidtarget = "raid", pvp = "UI-HUD-UnitFrame-Player-PVP-HordeIcon", otherparty = "groupfinder-eye-single" }
local SIGN_VALUE = { role = "HEALER", ready = "ready" }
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
local BY_KEY = {}
for _, el in ipairs(ELEMENTS) do BY_KEY[el.key] = el end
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

local D = { CARD_W = CARD_W, ELEMENTS = ELEMENTS }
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

local copy = ns.Copy
local afterChange  -- set in build
local grid  -- the canvas' grid lines, set in build

-- The real frames are rebuilt at most once per engine frame. The stage follows them (DesignerPage.lua).
local batch = K.Batch(function() OF:ApplyChanged() end)
local flushApply, queueApply = batch.Flush, batch.Queue
D.FlushApply = flushApply

local function apply()
    if D.away then return end  -- a value is handed on to other frames (D.Peer)
    queueApply()
    if afterChange then ns.Debug.Guard("Designer", afterChange) end
end
D.Apply = apply

-- Runs a change made on the stage as one step of the settings window's undo (Undo.lua). merge: changes
-- with the same key are one step until another part is picked.
local picks = 0
local function change(fn, merge)
    if not win then return fn() end  -- from a row of the page, which is a step of its own
    ns.UI.Edit(win, fn, merge and ("%s:%s:%d"):format(merge, current, picks) or {})
end
D.Change = change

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
    if ic then return OF.IconDefault(ic, frameWidth(), frameHeight(settings()), current) end
    if SLOT_INDEX[key] then return OF.TextDefault(SLOT_INDEX[key], frameWidth(), frameHeight(settings()), current) end
    if BAR[key] then
        local x, y = OF.BarDefault(key, frameWidth(), frameHeight(settings()))
        return x, y
    end
    if AURA[key] then
        -- On a side of the frame, else the default place.
        local x, y = OF.AuraPlace(key, e, frameWidth(), frameHeight(settings()), settings().elements, OF.Geometry(current))
        return x, y
    end
    -- Where the design puts the text: measured on the stage, else on the real frame.
    local spot = D.Stage.Spot(key)
    if spot then return spot[1], spot[2] end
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
    local f = D.Stage.Frame() or realFrame(current)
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

-- For the other files of the designer.
D.Get = { entry = entry, place = placeOf, size = sizeOf, barSize = barSize, shown = shownOf, isBar = BAR, isText = TEXT_EL,
    present = function(key) return present(BY_KEY[key]) end, label = function(key) return LABELS[key] end }

local scale = 2
local originX, originY = 0, 0  -- top left corner of the frame on the stage
-- Free strip at the top of the stage, beside "Vorher zeigen".
function D.StageTop() return 34 end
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
    if p.side == "veil" and g.slant then return g.barX, g.barY, g.barW, g.health end
    if p.side == "veil" then return 0, 0, g.w, g.h - (g.power or 0) - (g.extra or 0) end
    local h, gap = (CL.Height(CL.Layout(key))), CL.Clamp(p.gap, -20, 60, 3)
    return 0, p.side == "above" and (gap + h) or (-g.h - gap), g.w, h
end

-- Whether the frame's cast bar stands free on the screen; the pictures show it under the frame.
function D.CastFree(key)
    local CB, CL = ns.CastBarModule, ns.CastLayout
    return CB ~= nil and CL ~= nil and key ~= "tot" and ns.Config:IsModuleEnabled("CastBar") and CB.IsOn(key) and CL.Place(key).mode == "free"
end

-- The room the frame takes with every shown element: left, top, right, bottom in its units; then
-- the place of its cast bar, nil without one, and whether that bar stands free.
local function bounds(g)
    local left, top, right, bottom = 0, 0, g.w, -g.h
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
    -- Blizzard's own aura row under target and focus.
    local ax, ay, aw, size = D.Stage.BlizzardAuras(current, g)
    if ax then right, bottom = math.max(right, ax + aw), math.min(bottom, ay - size) end
    local free = D.CastFree(current)
    if free then
        local CL = ns.CastLayout
        cx, cy, cw, ch = 0, bottom - 8, CL.Width(current), (CL.Height(CL.Layout(current)))
        right, bottom = math.max(right, cw), cy - ch
    end
    return left, top, right, bottom, cx, cy, cw, ch, free
end
D.Bounds = bounds

-- Runs fn as if this window were the chosen one (the preview of the settings page).
function D.With(key, fn, ...)
    local was = current
    current = key
    ns.Debug.Guard("Designer", fn, ...)
    current = was
end

-- Draws the stage: the frame with its sample values, over it one box per part.
local function drawPreview()
    -- The same geometry as the real frame.
    local g = OF.Geometry(current, settings())
    ns.Debug.Guard("Designer", D.Stage.Layout, preview)
    -- Fit the frame and every shown element into the stage.
    local left, top, right, bottom, cx, cy, cw, ch, free = bounds(g)
    D.Stage.castAt = free and { cx, cy, cw, ch } or nil
    preview.cast.free = free
    local bw, bh = right - left, top - bottom
    -- 44: the tool bar stands above the highest part.
    local roomX, roomY, above = canvas:GetWidth() - STATES_W - 20, canvas:GetHeight() - HINT_H, D.StageTop() + 44
    scale = math.max(0.6, math.min(3, roomX / bw, (roomY - above) / bh))
    originX = STATES_W + (roomX - bw * scale) / 2 - left * scale
    originY = -above - (roomY - above - bh * scale) / 2 - top * scale
    preview:SetSize(g.w * scale, g.h * scale)
    preview:ClearAllPoints()
    preview:SetPoint("TOPLEFT", canvas, "TOPLEFT", originX, originY)
    preview.cast:SetShown(cx ~= nil)
    if cx then
        preview.cast:ClearAllPoints()
        preview.cast:SetPoint("TOPLEFT", preview, "TOPLEFT", cx * scale, cy * scale)
        preview.cast:SetSize(cw * scale, ch * scale)
    end
    ns.Debug.Guard("Designer", D.Stage.Draw, g, scale)
    for _, el in ipairs(ELEMENTS) do
        local on = present(el)
        boxes[el.key]:SetShown(on)
        if on then ns.Debug.Guard("Designer", drawBox, el) end
    end
    if D.afterDraw then ns.Debug.Guard("Designer", D.afterDraw) end
end

-- A box is clear glass over its part: a light edge under the pointer, a gold one when picked.
-- It shows its own sample only while dragged, and faintly for a part that is switched off.
local function paintBox(key)
    local b = boxes[key]
    local on, over = picked == key, b.over
    K.PaintGlass(b, on, b.downX or not on and over)
    local ghost = b.downX and 1 or (on or over) and not shownOf(key) and 0.5 or 0
    b.text:SetAlpha(ghost)
    if b.tex then b.tex:SetAlpha(ghost) end
end

-- Place and size of one box, guarded per element. Its hidden text is as wide as the real one.
drawBox = function(el)
    local b, e = boxes[el.key], entry(el.key)
    local x, y = placeOf(el.key)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", preview, "TOPLEFT", x * scale, y * scale)
    if el.aura then
        local size, max = OF.AuraValue(e, el.key, "size"), OF.AuraValue(e, el.key, "max")
        -- Private auras keep their fixed gap of 2.
        local step = size + (el.private and 2 or OF.AuraValue(e, el.key, "spacing") or 2)
        b:SetSize(math.max(12, OF.AuraValue(e, el.key, "perRow") * step * scale),
            math.max(12, OF.AuraRows(e, el.key) * step * scale))
        b.text:SetFont(Theme.bodyBold, math.max(9, math.min(14, size * scale * 0.6)), "")
        b.text:SetText(("%s · %d"):format(L(el.label), max))
    elseif el.bar then
        local w, h = barSize(el.key)
        b:SetSize(math.max(6, w * scale), math.max(6, h * scale))
    elseif el.icon then
        local px = sizeOf(el.key) * scale
        b:SetSize(px, px)
        b.tex:SetSize(px, px)
    else
        if el.slot then
            b.text:SetText(e and e.content and OF.TextSample(e.content) or L(el.label))
        else
            b.text:SetText(D.Stage.Text(el.key))
        end
        -- Font and outline as on the real text (Texts.lua), so the sample is as wide and as high.
        local file = e and e.font and ns.Look:FontPath(e.font) or el.key == "level" and Theme.display or Theme.bodyBold
        local px = sizeOf(el.key) * scale
        Theme:ApplyOutline(b.text, file, px, e and e.outline, "", 1)
        local ink = OF.SampleColor(e)
        b.text:SetTextColor(ink[1], ink[2], ink[3])
        local th = b.text:GetStringHeight()
        b:SetSize(math.max(8, b.text:GetStringWidth() or 30), (th and th > 0) and th or px)
    end
    paintBox(el.key)
    -- A box of another layer stacks under or over the rest, like its element.
    if not (el.bar or el.aura) then
        b.baseLevel = b.baseLevel or b:GetFrameLevel()
        b:SetFrameLevel(math.max(1, b.baseLevel + (OF.Layers.Of(e) - OF.Layers.STANDARD) * 2))
    end
end

-- key: a part, nil: the whole frame.
local function pick(key)
    picks = picks + 1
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
    b.pad = exact and BOX_PAD or 0
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0, ring = C.ctlEdge, keepRing = true,
        inset = -b.pad })
    -- Over everything the frame on the stage draws (its highest part lies 30 levels up).
    b:SetFrameLevel(preview:GetFrameLevel() + 40)
    b.text = b:CreateFontString(nil, "OVERLAY")
    b.text:SetFont(Theme.bodyBold, 12, "")
    -- A text grows from its top left corner, like the real one; a symbol's letter stays centred.
    if exact and not el.icon then b.text:SetPoint("TOPLEFT") else b.text:SetPoint("CENTER") end
    b.text:SetText(el.sample or "")
    b.text:SetTextColor(C.text[1], C.text[2], C.text[3])
    if el.bar or el.aura then b.text:SetText(L(el.label)) end
    if el.icon then
        b.tex = b:CreateTexture(nil, "OVERLAY")
        b.tex:SetPoint("CENTER")
        local a = ICON_SAMPLE[el.key]
        if a == "raid" then
            b.tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
            if SetRaidTargetIconTexture then SetRaidTargetIconTexture(b.tex, 8) end
        elseif a then
            b.tex:SetAtlas(a)
        else
            local look = OF.IconLook(el.key, "boro", SIGN_VALUE[el.key])
            b.tex:SetTexture(look.file)
            b.tex:SetVertexColor(look.tint[1], look.tint[2], look.tint[3], 1)
        end
    end
    b:SetScript("OnMouseDown", function(self, button)
        if button == "RightButton" then return end
        -- Drag start: a click without movement writes nothing.
        self.downX, self.downY = self:GetLeft(), self:GetTop()
        self:StartMoving()
        local was = picked
        picked = el.key
        if was then paintBox(was) end
        paintBox(el.key)
        D.Tools.HideBar()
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
            change(function()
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
            end)
        end
        ns.Debug.Guard("Designer", drawPreview)
        ns.Debug.Guard("Designer", refreshInspector)
    end)
    b:SetScript("OnMouseWheel", function(_, dir) if picked == el.key then D.Tools.Wheel(dir) end end)
    b:SetScript("OnEnter", function() D.Hover(el.key, true) end)
    b:SetScript("OnLeave", function() D.Hover(el.key, false) end)
    return b
end

-- host: the frame the stage fills (DesignerPage.lua places what is in it); body: where the fields stand.
local function build(host, body)
    local UI = ns.UI
    win = K.Host(host)
    K.Keys(win, { nudge = function(dx, dy) return D.Nudge(dx, dy) end,
        delete = function()
            if not picked then return false end
            D.Remove(picked)
            return true
        end,
        tab = function(dir) return D.Picked() ~= nil and D.PickNext(dir) ~= nil end })

    canvas = CreateFrame("Frame", nil, win)
    canvas:SetPoint("TOPLEFT")
    canvas:SetSize(600, 400)
    -- What the mouse does on the stage, in its lower left corner.
    canvas.hint = Theme:Text(canvas, nil, C.dimmer, "hint")
    canvas.hint:SetPoint("BOTTOMLEFT", 14, 10)
    canvas.hint:SetPoint("RIGHT", -14, 0)
    canvas.hint:SetJustifyH("LEFT")
    canvas.hint:SetWordWrap(false)
    D._canvas = canvas
    grid = K.Grid(canvas)
    preview = CreateFrame("Frame", nil, canvas)
    preview:SetPoint("CENTER")
    preview:SetSize(1, 1)  -- a frame without a size has no place: nothing on it could be measured
    -- The cast bar's place: not an element of this designer, only shown.
    preview.cast = CreateFrame("Frame", nil, preview)
    preview.cast:SetFrameLevel(preview:GetFrameLevel() + 36)
    preview.cast.plate = Theme:Plate(preview.cast, { radius = Theme.radius.control, fill = C.comb, ring = C.hairStrong,
        keepRing = true })
    preview.cast.text = Theme:Text(preview.cast, nil, C.dimmer, "label")
    preview.cast.text:SetPoint("CENTER")
    preview.cast.text:SetText(L("Zauberleiste"))
    preview.cast:Hide()
    boxes = {}
    for _, el in ipairs(ELEMENTS) do boxes[el.key] = box(el) end
    -- Nothing spills over the inspector.
    canvas:SetClipsChildren(true)
    -- Right click on the empty canvas: "Hinzufügen"; left click: the whole frame again.
    canvas:EnableMouse(true)
    canvas:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then D.AddMenu(self) else D.Unpick() end
    end)
    D.Tools.Build(canvas, preview)

    -- The fields of the picked part.
    inspector = CreateFrame("Frame", nil, body)
    inspector:SetPoint("TOPLEFT")
    inspector:SetSize(CARD_W, 1)
    D._inspector = inspector  -- DesignerCast.lua and DesignerAuras.lua show their own fields in this place
    local flow = K.Flow(inspector, CARD_PAD, -14)
    D._flow = flow
    local INNER = CARD_W - 2 * CARD_PAD
    local title = UI.FieldHead(inspector, "Element")
    flow.Row(36, { title })
    local show = UI.Check(inspector, 88, "Zeigen", function() return picked and shownOf(picked) end, function(v)
        if not picked then return end
        D.SetShown(picked, v)
        apply()
    end, function() drawPreview() refreshInspector() end)
    D.Peer(show, "texts")
    D._show = show  -- tests
    local reset = UI.Button(inspector, "Element zurücksetzen", FIELD_W, function()
        if picked then D.ResetElement(picked) end
    end)
    flow.Row(36, { show, 0, 1 }, { reset, 108 })
    local size = UI.Stepper(inspector, function() return picked and sizeOf(picked) or 12 end, function(v)
        if not picked then return end
        local e = entry(picked, true)
        e.size = v
        -- A block on a side stays anchored there.
        if not e.x and not e.side then e.x, e.y = placeOf(picked) end
        apply()
    end, 8, 40, 1, function(v) return ("%d\194\160px"):format(v) end, function() drawPreview() end)
    D.Peer(size, "auras")
    local sizeLabel = flow.Field("Größe", size)
    -- Style of a symbol; a choice wider than the column becomes a list.
    local styleLabel = Theme:Text(inspector, nil, C.dim, "label")
    styleLabel:SetText(L("Stil"))
    local styleRow = { { styleLabel, 0, 4 } }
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
        ch:FitTo(FIELD_W)
        ch:Hide()
        styleChoices[key] = ch
        styleRow[#styleRow + 1] = { ch, 108 }
    end
    flow.Row(36, unpack(styleRow))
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
    local px = Theme.Px
    local barW = UI.Stepper(inspector, function() return picked and BAR[picked] and (barSize(picked)) or 100 end,
        barSet("w"), 10, 600, 1, px, redraw, { edit = true })
    local widthLabel = flow.Field("Breite", barW)
    local barH = UI.Stepper(inspector, function()
        if not (picked and BAR[picked]) then return 4 end
        local _, h = barSize(picked)
        return h
    end, barSet("h"), 1, 60, 1, px, redraw, { edit = true })
    local heightLabel = flow.Field("Höhe", barH)
    -- Second power: mana or the class resource.
    local p2 = UI.Choice(inspector, OF.POWER2_TYPES or {}, function()
        local e = entry("power2")
        return (e and e.ptype) or "mana"
    end, barSet("ptype"), redraw)
    p2:FitTo(FIELD_W)
    local p2Label = flow.Field("Art", p2)
    -- Buff timer bar: spell, only mine, colour, icon.
    local spell = UI.Input(inspector, FIELD_W, "Zauber-ID oder Name, Enter")
    local spellLabel = flow.Field("Buff", spell)
    local spellHint = flow.Text(C.dimmer, "hint", INNER)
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
    local function flag(field, label)
        return UI.Check(inspector, 140, label, function()
            local e = picked and entry(picked)
            return not (e and e[field] == false)
        end, barSet(field), redraw)
    end
    local mine, iconCheck = flag("mine", "Nur meiner"), flag("icon", "Symbol")
    local nameCheck, timeCheck = flag("name", "Name"), flag("time", "Restzeit")
    flow.Row(30, { mine }, { iconCheck, 154 })
    flow.Row(34, { nameCheck }, { timeCheck, 154 })
    -- Buff or debuff.
    local kindChoice = UI.Choice(inspector, OF.BUFFBAR_KINDS or {}, function()
        local e = picked and entry(picked)
        return (e and e.kind) or "buff"
    end, barSet("kind"), redraw)
    kindChoice.undoName = L("Art")
    flow.Row(36, { kindChoice })
    local colorChoice = UI.Choice(inspector, OF.BUFFBAR_COLORS or {}, function()
        local e = picked and entry(picked)
        return (e and e.color) or "frost"
    end, barSet("color"), redraw)
    colorChoice:FitTo(INNER)
    colorChoice.undoName = L("Farbe")
    flow.Row(36, { colorChoice })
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
    flow.Row(34, { swatch })
    -- Longest duration (0 = off): tells two debuffs apart where the spell may not be asked.
    local dur = UI.Stepper(inspector, function()
        local e = picked and entry(picked)
        return e and tonumber(e.maxDur) or 0
    end, barSet("maxDur"), 0, 3600, 5, function(v)
        if v <= 0 then return L("Aus") end
        return ("%d\194\160s"):format(v)
    end, redraw, { edit = true })
    local durLabel = flow.Field("Dauer bis", dur)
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
            e[field] = v
            apply()
        end
    end
    local function auraGet(field) return function() return picked and AURA[picked] and OF.AuraValue(entry(picked), picked, field) end end
    -- Ready choices of filters; one by one: the list under "Mehr …" (DesignerAuras.lua).
    local filterLabel = Theme:Text(inspector, nil, C.dim, "label")
    filterLabel:SetText(L("Filter"))
    local filterRow, auraFilters = { { filterLabel, 0, 4 } }, {}
    for key in pairs(OF.AURA_PRESETS) do
        local ch = OF.AuraPresetPicker(inspector, key, function(make) return OF.AuraEntry(current, key, make) end,
            function() apply() redraw() end, function() return current == "boss" and OF.BOSS_PRESETS or OF.AURA_PRESETS[key] end)
        ch:SetWidth(FIELD_W)
        ch.undoName = L("Filter")
        auraFilters[key] = ch
        filterRow[#filterRow + 1] = { ch, 108 }
    end
    flow.Row(32, unpack(filterRow))
    D._auraFilters = auraFilters  -- tests
    -- Icons per row and rows.
    local function auraRows() return picked and AURA[picked] and OF.AuraRows(entry(picked), picked) or 1 end
    local per = UI.Stepper(inspector, function() return auraGet("perRow")() or 6 end, function(v)
        if not picked then return end
        local r = auraRows()
        entry(picked, true).max = v * r
        auraSet("perRow")(v)
    end, 1, 20, 1, function(v) return ("%d"):format(v) end, redraw, { edit = true })
    D.Peer(per, "auras")
    local perLabel = flow.Field("Je Reihe", per)
    local rowsStep = UI.Stepper(inspector, auraRows, function(v)
        if not picked then return end
        auraSet("max")(v * (auraGet("perRow")() or 6))
    end, 1, 10, 1, function(v) return ("%d"):format(v) end, redraw, { edit = true })
    D.Peer(rowsStep, "auras")
    local rowsLabel = flow.Field("Reihen", rowsStep)
    -- Gap between the icons.
    local gapStep = UI.Stepper(inspector, function() return auraGet("spacing")() or 2 end, auraSet("spacing"), 0, 12, 1,
        Theme.Px, redraw)
    local gapLabel = flow.Field("Abstand", gapStep)
    -- Free place, or a side of the frame the block follows.
    -- Boss windows stand in a column: they only have the sides left and right.
    local function bossSide(v) return v == "free" or v == "left" or v == "right" end
    local sidePick = UI.Dropdown(inspector, FIELD_W, function()
        local out = {}
        for _, c in ipairs(OF.AURA_SIDES_FREE) do if current ~= "boss" or bossSide(c[1]) then out[#out + 1] = c end end
        return out
    end, function()
        local e = picked and entry(picked)
        return e and not e.x and e.side or "free"
    end, function(v)
        if not picked or current == "boss" and not bossSide(v) then return false end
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
    D.Peer(sidePick, "auras", OF.AURA_SIDES)  -- a free place belongs to one frame
    local sideLabel = flow.Field("Platz", sidePick)
    -- Growth direction.
    local grow = UI.Dropdown(inspector, FIELD_W, OF.AURA_GROW_GRID or OF.AURA_GROW or {}, function()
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
    D.Peer(grow, "auras")
    local growLabel = flow.Field("Richtung", grow)
    local timeAura = UI.Check(inspector, 140, "Restzeit", function() return auraGet("time")() and true or false end,
        auraSet("time"), redraw)
    -- Buffs: longest duration shown (0 = off).
    local maxDur = UI.Stepper(inspector, function()
        local e = picked and entry(picked)
        return e and tonumber(e.maxDur) or 0
    end, auraSet("maxDur"), 0, 3600, 10, function(v)
        if v <= 0 then return L("Aus") end
        return v >= 60 and ("%d\194\160min"):format(math.floor(v / 60 + 0.5)) or ("%d\194\160s"):format(v)
    end, redraw, { edit = true })
    local maxLabel = flow.Field("Bis", maxDur)
    D._timeRow = flow.Row(34, { timeAura, 0, 1 })  -- DesignerAuras.lua adds its button
    -- Spell lists: only / without (IDs or names, comma separated).
    local function listText(list)
        local out = {}
        for _, it in ipairs(type(list) == "table" and list or {}) do
            local t = OF.SpellLabel and OF.SpellLabel(it.spell) or tostring(it.spell)
            out[#out + 1] = (t:gsub(" %(%d+%)$", ""))
        end
        return table.concat(out, ", ")
    end
    local function listInput(field, label)
        local box = UI.Input(inspector, INNER - 60, "IDs oder Namen, Komma, Enter")
        local lb = flow.Field(label, box, 60)
        box.hintFs = flow.Text(C.dimmer, "hint", INNER)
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
    local onlyLabel, onlyBox = listInput("only", "Nur")
    local withoutLabel, withoutBox = listInput("without", "Ohne")
    local auraParts = { filterLabel, perLabel, per, rowsLabel, rowsStep, grow, timeAura, onlyLabel, onlyBox, withoutLabel,
        withoutBox, onlyBox.hintFs, withoutBox.hintFs, gapLabel, gapStep, sidePick,
        sideLabel, growLabel }
    D._auraGap, D._auraSide = gapStep, sidePick  -- read by refreshInspector (upvalue limit) and tests
    -- What has no effect while the block is off.
    D._auraFields = { size = size, perRow = per, rows = rowsStep, gap = gapStep, side = sidePick, grow = grow, time = timeAura,
        maxDur = maxDur, debuffs = auraFilters.debuffs, buffs = auraFilters.buffs }
    local buffOnly = { maxLabel, maxDur }

    -- Content of a free text slot.
    local content = UI.Dropdown(inspector, FIELD_W, OF.TEXT_CONTENTS or {}, function()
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
    local contentLabel = flow.Field("Inhalt", content)
    -- What the health text says; its own setting of the frame, beside the elements.
    content.health = UI.Dropdown(inspector, FIELD_W, { { "all", "Wie alle" }, { "percent", "Prozent" }, { "value", "Zahl" },
        { "both", "Beides" } }, function() return settings().text or "all" end, function(v)
        settings().text = v ~= "all" and v or nil
        apply()
    end, redraw)
    D.Peer(content.health, "texts")
    content.healthLabel = flow.Field("Inhalt", content.health)
    D._healthText = content.health  -- tests
    -- Font and outline of a text; "Wie alle" stores nothing.
    local function textSet(field, v)
        if not picked then return end
        local e = entry(picked, true)
        e[field] = v
        if e.show == nil then e.show = shownOf(picked) end
        -- A text of the design keeps following it in place and size; a centred name needs a spot to hang on,
        -- and a level with values of its own leaves the disc of the round design: it keeps its spot.
        if not D.IsBaseText(picked) or picked == "level" or field == "justify" and v then
            if not e.x then e.x, e.y = placeOf(picked) end
            if not e.size then e.size = sizeOf(picked) end
        end
        apply()
    end
    local function textGet(field)
        local e = picked and entry(picked)
        return e and e[field]
    end
    local fontPick = K.FontPicker(inspector, FIELD_W, textGet, textSet, redraw)
    local fontLabel = flow.Field("Schriftart", fontPick)
    local outlinePick = K.OutlinePicker(inspector, FIELD_W, textGet, textSet, redraw)
    local outlineLabel = flow.Field("Kontur", outlinePick)
    -- The name only: left from its spot, or centred on it (the sample's middle).
    local alignPick = UI.Choice(inspector, { { "LEFT", "Links" }, { "CENTER", "Mitte" } },
        function() return textGet("justify") == "CENTER" and "CENTER" or "LEFT" end,
        function(v)
            textSet("justify", v == "CENTER" and "CENTER" or nil)
            local e, b = entry(picked), boxes[picked]
            if e then e.centerWidth = v == "CENTER" and b and (b:GetWidth() or 0) / scale or nil end
            apply()
        end, redraw)
    local alignLabel = flow.Field("Textausrichtung", alignPick)
    local textParts = { fontLabel, fontPick, outlineLabel, outlinePick }
    textParts.align = { alignLabel, alignPick }  -- shown for the name only
    D._textStyle = { font = fontPick, outline = outlinePick, align = alignPick }  -- tests
    -- Colour of the text; "Standard" stores nothing.
    do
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
        local list = UI.Dropdown(inspector, FIELD_W, function()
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
        parts = { flow.Field("Farbe", list), list, swatch }
        flow.Row(34, { swatch, 108 })
        textParts.color, D._textStyle.color, D._textStyle.swatch = parts, list, swatch
    end
    -- Layer of a text or symbol: what lies over what (Layers.lua).
    local Y = OF.Layers
    local layer = UI.Stepper(inspector, function() return Y.Of(picked and entry(picked)) end, function(v)
        if not picked then return end
        local e = entry(picked, true)
        e.layer = v ~= Y.STANDARD and v or nil
        if e.show == nil then e.show = shownOf(picked) end
        if not D.IsBaseText(picked) or picked == "level" then
            if not e.x then e.x, e.y = placeOf(picked) end
            if not e.size then e.size = sizeOf(picked) end
        end
        apply()
    end, Y.MIN, Y.MAX, 1, function(v) return L(Y.NAMES[v] or Y.NAMES[Y.STANDARD]) end, redraw)
    layer.label = flow.Field("Ebene", layer)
    D._layer = layer  -- also read by refreshInspector (upvalue limit) and tests

    refreshInspector = function()
        local has = picked ~= nil
        show:SetShown(has)
        sizeLabel:SetShown(has)
        size:SetShown(has)
        reset:SetShown(has)
        title:SetText(Theme.Upper(has and L(LABELS[picked]) or D.FrameLabel(current)))
        if has then
            local live = not AURA[picked] or shownOf(picked)
            for _, control in pairs(D._auraFields) do control:SetEnabled(live) end
            show:Refresh()
            size:Refresh()
        end
        local isSymbol = false
        for key, ch in pairs(styleChoices) do
            local on = picked == key
            ch:SetShown(on)
            if on then ch:Refresh() isSymbol = true end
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
        if isP2 then p2:Refresh() end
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
                onlyBox.hintFs, withoutBox.hintFs, auraParts[14], auraParts[15], auraParts[16],
                auraParts[17], auraParts[18] }) do part:SetShown(false) end
        end
        for key, ch in pairs(auraFilters) do
            ch:SetShown(isAura and picked == key)
            if isAura and picked == key then ch:Refresh() end
        end
        for _, part in ipairs(buffOnly) do part:SetShown(isAura and picked == "buffs") end
        if isAura and picked == "buffs" then maxDur:Refresh() end
        if isAura then
            per:Refresh() rowsStep:Refresh() grow:Refresh() timeAura:Refresh()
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
        if isSlot then content:Refresh() end
        content.healthLabel:SetShown(picked == "health")
        content.health:SetShown(picked == "health")
        if picked == "health" then content.health:Refresh() end
        styleLabel:SetShown(isSymbol)
        -- Texts: font, outline and colour.
        local isText = has and TEXT_EL[picked] == true
        for _, part in ipairs(textParts) do part:SetShown(isText) end
        if isText then fontPick:Refresh() outlinePick:Refresh() end
        for i, part in ipairs(textParts.color) do
            part:SetShown(isText)
            if isText and i > 1 then part:Refresh() end
        end
        for _, part in ipairs(textParts.align) do part:SetShown(picked == "name") end
        if picked == "name" then textParts.align[2]:Refresh() end
        local y = D._flow.Layout()
        if not (D.Cast.picked or D.Power.picked or D.Auras.open) then D.Laid(y) end
    end

    win:SetScript("OnHide", function()
        if menu then menu:Hide() end
        picked, D.Cast.picked, D.Power.picked, D.Stage.state = nil, false, false, "full"
        flushApply()
    end)
    for _, fn in ipairs(D.builders) do fn() end
end
D.Build = build
-- What the other files of the designer add, built with it.
D.builders = {}
-- The fields changed: their lower edge (DesignerPage.lua).
function D.Laid(y)
    D.fieldsH = -y + 14
    if D.onLaid then D.onLaid() end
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

-- Shows or hides a part. The texts of the frame have a switch of their own beside the elements: both say the same.
local SHOW_FIELD = { name = "showName", health = "showHealth", level = "showLevel", power = "showPower" }
D.SHOW_FIELD = SHOW_FIELD
function D.SetShown(key, on)
    local el = BY_KEY[key]
    -- An aura block that is gone comes back with its defaults.
    -- start: what an added part got. Its fields are compared with that (UnitPartLists.lua).
    local new = (el.slot or el.bar or el.aura) and not el.private and not entry(key)
    local e = AURA[key] and key ~= "private" and on and OF.AuraEntry(current, key, true) or entry(key, true)
    e.show = on
    if SHOW_FIELD[key] then settings()[SHOW_FIELD[key]] = on end
    -- A free text and a bar need a place and a size to show.
    if on and (el.slot or el.bar) then
        if not e.x then e.x, e.y = placeOf(key) end
        if el.slot then
            e.content, e.size = e.content or "hp_value", e.size or sizeOf(key)
        else
            e.w, e.h = barSize(key)
        end
    end
    if on and new then e.start = copy(e) end
end

function D.IsBaseText(key) return SHOW_FIELD[key] ~= nil end

-- Adds an element at its default place.
function D.Add(key)
    change(function()
        D.SetShown(key, true)
        local e = entry(key)
        -- Default auras come back on their side.
        if not e.x and not (AURA[key] and key ~= "private" and OF.AuraHasDefault(current, key)) then
            e.x, e.y = placeOf(key)
            if e.start then e.start.x, e.start.y = e.x, e.y end
        end
        apply()
    end)
    pick(key)
end

-- Removes an element; built-in texts and symbols are switched off.
function D.Remove(key)
    local el = BY_KEY[key]
    if not el then return end
    change(function()
        if (el.slot or el.bar or el.aura) and not el.private then
            if type(settings().elements) == "table" then settings().elements[key] = nil end
        else
            D.SetShown(key, false)
        end
        apply()
    end)
    pick(nil)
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
                list[#list + 1] = { text = "   " .. L(el.label), fn = function() D.Add(el.key) end }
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

-- List of parts, snapping -------------------------------------------------------------------------
D.gridOn, D.snapOn = true, true

local function isOptional(el) return el.slot or el.bar or el.aura end

-- Parts the list shows: what stands on the frame, its texts and symbols also while they are off, and the picked one.
local function listed()
    local out = {}
    for _, el in ipairs(ELEMENTS) do
        if present(el) or not isOptional(el) or el.key == picked then out[#out + 1] = el end
    end
    return out
end
-- The same as choices of a list: { { key, "Name" }, ... }.
function D.Choices()
    local out = {}
    for _, el in ipairs(listed()) do
        out[#out + 1] = { el.key, present(el) and shownOf(el.key) and el.label or L("%s (aus)"):format(L(el.label)) }
    end
    return out
end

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

function D.Hover(key, on)
    boxes[key].over = on
    paintBox(key)
end

-- Snaps a dropped element to the frame's edges or centre, else to the grid.
function D.Snap(key, x, y, b)
    if not D.snapOn then return x, y end
    local o = settings()
    local fw, fh = frameWidth(o), frameHeight(o)
    local w, h = (b:GetWidth() or 0) / scale, (b:GetHeight() or 0) / scale
    local sx, hitX = K.SnapNear(x, { 0, (fw - w) / 2, fw - w }, SNAP)
    local sy, hitY = K.SnapNear(y, { 0, -(fh - h) / 2, -(fh - h) }, SNAP)
    if not hitX and D.gridOn then sx = math.floor(x / GRID + 0.5) * GRID end
    if not hitY and D.gridOn then sy = math.floor(y / GRID + 0.5) * GRID end
    return sx, sy
end

-- Where the picked element stands when aligned on the frame: axis ("x" | "y") and offset.
local function alignSpot(where)
    local fw, fh = frameWidth(), frameHeight(settings())
    local b = boxes[picked]
    local w, h = (b:GetWidth() or 0) / scale, (b:GetHeight() or 0) / scale
    if where == "left" then return "x", 0
    elseif where == "hcenter" then return "x", math.floor((fw - w) / 2 + 0.5)
    elseif where == "right" then return "x", math.floor(fw - w + 0.5)
    elseif where == "top" then return "y", 0
    elseif where == "vcenter" then return "y", -math.floor((fh - h) / 2 + 0.5) end
    return "y", -math.floor(fh - h + 0.5)
end
function D.IsAligned(where)
    if not picked then return false end
    local axis, v = alignSpot(where)
    local x, y = placeOf(picked)
    return (axis == "x" and x or y) == v
end

-- The entry of the picked part with a place and a size of its own, before one of them changes.
local function placed()
    local e = entry(picked, true)
    if not e.x then e.x, e.y = placeOf(picked) end
    if e.show == nil then e.show = shownOf(picked) end
    if BAR[picked] then
        if not e.w then e.w, e.h = barSize(picked) end
    elseif not e.size then e.size = sizeOf(picked) end
    return e
end

-- Aligns the picked element on the frame.
function D.Align(where)
    if not picked or not boxes[picked] then return end
    local axis, v = alignSpot(where)
    change(function()
        placed()[axis] = v
        apply()
    end)
    D.redraw()
end

-- What an element is reset to: what the design or the base profile gives it, mostly nothing. Its own switch of a text too.
local function resetOne(key)
    local o, start = settings(), ns.PartLists.UnitStart(current)
    local def = type(start.elements) == "table" and copy(start.elements[key]) or nil
    if def or type(o.elements) == "table" then
        if type(o.elements) ~= "table" then o.elements = {} end
        o.elements[key] = def
    end
    local field = SHOW_FIELD[key]
    if field then o[field] = start[field] end
    if key == "health" then o.text = start.text end
    return def
end
D.ResetOne = resetOne

-- One element back to its default.
function D.ResetElement(key, unpick)
    local def
    change(function()
        def = resetOne(key)
        apply()
    end)
    if unpick and not def then pick(nil) else D.redraw() end
end

-- All elements back to the layout's places (undoable).
function D.ResetAll()
    ns.Config:Backup("vor: Elemente zurücksetzen")
    change(function()
        for _, el in ipairs(ELEMENTS) do resetOne(el.key) end
        resetOne("powerbar")
        if type(settings().elements) == "table" and not next(settings().elements) then settings().elements = nil end
        apply()
    end)
    D.redraw()
end

-- The stage's frame and its name.
function D.Current() return current end
function D.FrameLabel(key)
    for _, c in ipairs(frameChoices()) do if c[1] == key then return L(c[2]) end end
    local size = type(key) == "string" and key:match("^raid(%d+)$")  -- a raid tier while the raid frames are off
    return size and L("Raid") .. " " .. size or key
end
function D.SelectFrame(key)
    picks = picks + 1
    current, picked, D.Cast.picked, D.Stage.state = key, nil, false, "full"
    D.redraw()
end

D.afterDraw = function()
    if grid then grid:Draw(D.gridOn, preview:GetLeft(), preview:GetTop(), K.GridPx(GRID, scale)) end
    local x, y = 0, 0
    local has = picked and boxes[picked]:IsShown()
    if has then x, y = placeOf(picked) end
    D.Tools.Refresh(has and boxes[picked], originX + x * scale, originY + y * scale)
    D.Tools.RefreshStates()
end
afterChange = function() if win then D.afterDraw() end end
D.redraw = function()
    if not (win and win:IsVisible()) then return end
    ns.Debug.Guard("Designer", drawPreview)
    ns.Debug.Guard("Designer", refreshInspector)
end

-- X and Y of the picked part, for the position bar.
function D.Spot()
    if not picked then return 0, 0 end
    local x, y = placeOf(picked)
    return x, y or 0
end
function D.SetSpot(axis, v)
    if not picked then return end
    placed()[axis] = v
    apply()
end


-- Arrow keys: 1 px (Shift: 10 px) in frame units.
function D.Nudge(dx, dy)
    if not picked or not win or not win:IsVisible() then return false end
    -- Consecutive steps of one element are one undo step.
    change(function()
        local e = placed()
        e.x, e.y = e.x + dx, e.y + dy
        apply()
    end, "nudge")
    D.redraw()
    return true
end

D.Frames = frameChoices
function D._state() return win, boxes, function(k) picked = k end, preview end  -- tests
