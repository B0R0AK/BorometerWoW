local _, ns = ...
local L = ns.L

-- Info fields of the minimap: frames, layout and updates. Places: off | head | foot | badge.
-- Updates by event or one shared slow tick; no OnUpdate.
local F = {}
ns.MinimapFields = F
local Theme = ns.Theme
local C = Theme.color
local Skin = ns.Skin

F.DEFS, F.KEYS = {}, {}
local GAP, PADX = 10, 6

local function cfg() return ns.Config:Get("minimap") end
local function mod() return ns:GetModule("Minimap") end

-- def: key, label, text(def), tip(def, add), click(def, button), wheel(def, delta), events,
-- tick = "fast"|"slow", display, ink(def), places, default, available().
-- parts(def): the number and its unit apart, for the info bar; without text both make the text.
function F.Register(def)
    if def.available and not def.available() then return end
    def.text = def.text or function()
        local value, unit = def.parts(def)
        return value and unit and value .. "\194\160" .. unit or value
    end
    def.places = def.places or { "off", "head", "foot" }
    F.DEFS[def.key] = def
    F.KEYS[#F.KEYS + 1] = def.key
end

function F.Place(key)
    local def = F.DEFS[key]
    if not def then return "off" end
    local o = cfg()
    local p = type(o.fieldPos) == "table" and o.fieldPos[key] or def.default or "off"
    for _, ok in ipairs(def.places) do
        if ok == p then return p end
    end
    return "off"
end
function F.SetPlace(key, place)
    local o = cfg()
    if type(o.fieldPos) ~= "table" then o.fieldPos = {} end
    o.fieldPos[key] = place
end

-- The saved order: known keys once, new fields at the end.
function F.Order()
    local o = cfg()
    local out, seen = {}, {}
    for _, k in ipairs(type(o.fieldOrder) == "table" and o.fieldOrder or {}) do
        if F.DEFS[k] and not seen[k] then
            seen[k] = true
            out[#out + 1] = k
        end
    end
    for _, k in ipairs(F.KEYS) do
        if not seen[k] then out[#out + 1] = k end
    end
    return out
end
-- Moves a field one place up (-1) or down (1).
function F.Move(key, dir)
    local order = F.Order()
    for i, k in ipairs(order) do
        local j = i + dir
        if k == key and order[j] then
            order[i], order[j] = order[j], order[i]
            break
        end
    end
    cfg().fieldOrder = order
end

-- Frames ------------------------------------------------------------------------------------
local buttons = {}       -- key -> button
local headBox, footBox, badgePlate
F.buttons = buttons

local function tooltip(self)
    local def = self.def
    self.text:SetTextColor(C.text[1], C.text[2], C.text[3])
    if not GameTooltip or not GameTooltip.SetOwner then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:SetText(L(def.label), C.text[1], C.text[2], C.text[3])
    if def.tip then
        def.tip(def, function(left, right)
            if right ~= nil then
                GameTooltip:AddDoubleLine(left, right, C.inkSoft[1], C.inkSoft[2], C.inkSoft[3], C.text[1], C.text[2], C.text[3])
            else
                GameTooltip:AddLine(left, C.inkSoft[1], C.inkSoft[2], C.inkSoft[3], true)
            end
        end)
    end
    if def.hint then GameTooltip:AddLine(L(def.hint), C.dim[1], C.dim[2], C.dim[3], true) end
    GameTooltip:Show()
end
local function paintInk(b)
    local c = (b.def.ink and b.def.ink(b.def)) or C.inkSoft
    b.text:SetTextColor(c[1], c[2], c[3])
end
local function leave(self)
    paintInk(self)
    if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
end
local function click(self, button)
    if self.def.click then ns.Debug.Guard("Minimap:Field", self.def.click, self.def, button, self) end
end
-- A field with a wheel function listens to the mouse wheel; the others leave it to what is behind.
-- after: called once the field has reacted.
local function addWheel(b, after)
    if not b.def.wheel then return end
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", function(self, delta)
        ns.Debug.Guard("Minimap:Field", self.def.wheel, self.def, delta)
        if after then after() end
    end)
end
-- The info bar (Modules/Hud/InfoBar.lua) shows the same fields with buttons of its own.
F.OnEnter, F.OnLeave, F.OnClick, F.AddWheel = tooltip, leave, click, addWheel

local function styleText(b)
    local o = cfg()
    local ML = ns.MinimapLook
    local size = math.max(9, (o.clockSize or Theme.fs.sm) - 1)
    if b.def.display then
        ML.TextEdge(b.text, Theme.display, size + 1, true)
    else
        ML.TextEdge(b.text, Theme.body, size, false)
    end
end

local function button(key)
    local b = buttons[key]
    if b then return b end
    b = CreateFrame("Button", nil, UIParent)
    b.def = F.DEFS[key]
    b.text = b:CreateFontString(nil, "OVERLAY")
    b.text:SetPoint("CENTER", 0, 0)
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnEnter", tooltip)
    b:SetScript("OnLeave", leave)
    b:SetScript("OnClick", click)
    addWheel(b)
    b:Hide()
    buttons[key] = b
    if ns.MinimapPins then ns.MinimapPins.own[b] = true end  -- a badge is no addon pin
    styleText(b)
    return b
end

local function textWidth(fs, text)
    local w = (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or (fs.GetStringWidth and fs:GetStringWidth())
    if type(w) ~= "number" or w <= 0 then w = #text * 6.5 end
    -- Steps of 4 px, so a changing digit does not shake the row.
    return math.ceil(w / 4) * 4
end
F.TextWidth = textWidth

-- Redraws one field; true when width or visibility changed.
local function draw(key)
    local def, b = F.DEFS[key], buttons[key]
    if not def or not b or F.Place(key) == "off" then return false end
    local ok, text = pcall(def.text, def)
    if not ok or type(text) ~= "string" or not ns.IsPlain(text) then text = "" end
    local shown = text ~= ""
    local changed = shown ~= b.has
    b.has = shown
    if shown and text ~= b.last then
        b.last = text
        b.text:SetText(text)
        local w = textWidth(b.text, text)
        if w ~= b.w then
            b.w = w
            b:SetWidth(w + (F.Place(key) == "badge" and 2 * PADX or 0))
            changed = true
        end
    end
    paintInk(b)
    return changed
end

-- Rows: head = one box in the head band; foot = centred in the foot bar, scaled to fit.
local function row(box, place, height)
    local x, n = 0, 0
    for _, key in ipairs(F.Order()) do
        local b = buttons[key]
        if b and F.Place(key) == place then
            local on = b.has == true
            b:SetShown(on)
            if on then
                b:SetParent(box)
                b:SetFrameLevel(box:GetFrameLevel() + 2)
                b:SetHeight(height)
                b:ClearAllPoints()
                b:SetPoint("LEFT", box, "LEFT", x + (n > 0 and GAP or 0), 0)
                x = x + (n > 0 and GAP or 0) + (b.w or 0)
                n = n + 1
            end
        end
    end
    return x, n
end

local function layoutBadge()
    local M = mod()
    for _, key in ipairs(F.KEYS) do
        local b = buttons[key]
        if b and F.Place(key) == "badge" then
            local on = b.has == true and M.border ~= nil
            b:SetShown(on)
            if on then
                local ML = ns.MinimapLook
                local c = cfg().difficultyPos or "TOP"
                local inset = ML.Rim() + 5
                if c ~= "TOP" then inset = ML.Corner(inset, ML.SlotSize()) end  -- round map
                b:SetParent(Minimap)
                b:SetFrameLevel(Minimap:GetFrameLevel() + 5)
                b:SetHeight(ML.SlotSize() - 2)
                b:ClearAllPoints()
                b:SetPoint(c, M.border, c, (c:find("LEFT") and inset or c:find("RIGHT") and -inset or 0) + ML.CornerCut(c),
                    c:find("TOP") and -inset or inset)
                if not b.plate then
                    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.75, ring = C.hair })
                end
                b.plate:SetShown(true)
            end
        elseif b and b.plate then
            b.plate:SetShown(false)
        end
    end
end

function F.Layout()
    local M = mod()
    if not M.started then return end
    local h = ns.MinimapLook.ZoneRow() - 4
    local headWas = headBox and headBox:IsShown() or false
    if headBox then
        local w, n = row(headBox, "head", h)
        headBox:SetSize(math.max(1, w), h)
        headBox:SetShown(n > 0 and M.head ~= nil)
    end
    local footWas = M.foot and M.foot:IsShown() or false
    local wantFoot = false
    for _, key in ipairs(F.KEYS) do
        if F.Place(key) == "foot" and buttons[key] and buttons[key].has then wantFoot = true end
    end
    -- The boxed buttons may stand in the foot bar: it shows for them too, the fields move left.
    local ML = ns.MinimapLook
    local buttons = ML.ButtonsInFoot()
    if (wantFoot or buttons) and not M.foot then M.EnsureFoot() end
    if M.foot then
        if not footBox then
            footBox = CreateFrame("Frame", nil, M.foot)
            F.footBox = footBox
        end
        footBox:ClearAllPoints()
        if buttons then
            footBox:SetPoint("LEFT", M.foot, "LEFT", PADX + 2, 0)
        else
            footBox:SetPoint("CENTER", M.foot, "CENTER", 0, 0)
        end
        local w, n = row(footBox, "foot", h)
        footBox:SetSize(math.max(1, w), h)
        local room = (M.foot:GetWidth() or 0) - 2 * PADX - (buttons and 3 * (ML.SlotSize() + ML.GAP) or 0)
        footBox:SetScale((room > 0 and w > room) and math.max(0.6, room / w) or 1)
        M.foot:SetShown(n > 0 or buttons)
    end
    layoutBadge()
    -- A bar that came or went: the map is laid out again.
    local headNow = headBox and headBox:IsShown() or false
    local footNow = M.foot and M.foot:IsShown() or false
    return headNow ~= headWas, footNow ~= footWas
end

-- Updates -------------------------------------------------------------------------------------
local dirty, pending = {}, false
local function relayout()
    local headChanged, footChanged = F.Layout()
    local M = mod()
    if footChanged then
        M:Apply()   -- the holder's size and the card follow the foot bar
    elseif headChanged then
        M.LayoutHead()
    end
end
local function flush()
    pending = false
    local again = false
    for key in pairs(dirty) do
        dirty[key] = nil
        if draw(key) then again = true end
    end
    if again then relayout() end
end
function F.Mark(key)
    if not buttons[key] then return end
    dirty[key] = true
    if pending then return end
    pending = true
    C_Timer.After(0.1, flush)
end
-- Redraws at once.
function F.Update(key)
    if draw(key) then relayout() end
end

-- One ticker: 1.5 s (0.25 s with a quick field); slow fields every 30 s.
local ticker, step, fastAcc, slowAcc = nil, 1.5, 0, 0
local function tick()
    if not Minimap:IsVisible() or (ns.MinimapVisibility and ns.MinimapVisibility.hidden) then return end
    fastAcc, slowAcc = fastAcc + step, slowAcc + step
    local fast, slow = fastAcc >= 1.5, slowAcc >= 30
    if fast then fastAcc = 0 end
    if slow then slowAcc = 0 end
    local again = false
    for key, b in pairs(buttons) do
        local t = b.def.tick
        if (t == "quick" or (t == "fast" and fast) or (t == "slow" and slow)) and F.Place(key) ~= "off" then
            if draw(key) then again = true end
        end
    end
    if again then relayout() end
end
F.Tick = tick
function F.Ticking() return ticker and step or nil end

-- Places every field by its setting.
function F.Apply()
    local M = mod()
    if not M.started then return end
    if M.head and not headBox then
        headBox = CreateFrame("Frame", nil, M.head)
        headBox:SetFrameLevel(M.head:GetFrameLevel() + 1)
        headBox:Hide()
        F.headBox = headBox
        M.AddHeadItem("fields", function() return headBox end, false)
    end
    local wantStep
    for _, key in ipairs(F.KEYS) do
        local def = F.DEFS[key]
        local on = F.Place(key) ~= "off"
        if on then
            local b = button(key)
            styleText(b)
            b.last, b.w = nil, nil  -- font or place may have changed: measure again
            if not def.listening then
                def.listening = true
                for _, e in ipairs(def.events or {}) do
                    ns.Events:Register(e, def, function() F.Mark(key) end)
                end
                if def.start then def.start(def) end
            end
            if def.tick == "quick" then wantStep = 0.25 elseif def.tick then wantStep = wantStep or 1.5 end
            draw(key)
        else
            if def.listening then
                def.listening = false
                ns.Events:UnregisterAll(def)
            end
            local b = buttons[key]
            if b then
                b:Hide()
                b.has = false
                if b.plate then b.plate:SetShown(false) end
            end
        end
    end
    if ticker and wantStep ~= step then
        ns.Scheduler:Cancel(ticker)
        ticker = nil
    end
    if wantStep and not ticker then
        step, fastAcc, slowAcc = wantStep, 0, 0
        ticker = ns.Scheduler:Every(step, tick, F)
    end
    F.Layout()
end
