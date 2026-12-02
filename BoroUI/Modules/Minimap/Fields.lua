local _, ns = ...
local L = ns.L

-- Info fields of the minimap (ns.MinimapFields, 02.12.2026): small texts with a tooltip and a
-- click, each placed by its setting: off | head (in the head band, as one more item of
-- M.HEAD_ORDER) | foot (the foot bar on the other side of the map) | badge (a small mark on the
-- map, only where a field allows it). The fields themselves are data (FieldData.lua and
-- Difficulty.lua register them); this file owns frames, layout and updates.
-- Updates: by event where the game has one (registered only while the field is placed), else one
-- shared slow tick of ns.Scheduler (1.5 s; "slow" fields every 20th run), only while such a field
-- is placed and the map shows. No OnUpdate. Events only mark a field; one short timer redraws.
-- Quiet ink (inkSoft, body font); a field may ask for Anton (display) where a number counts.
local F = {}
ns.MinimapFields = F
local Theme = ns.Theme
local C = Theme.color
local Skin = ns.Skin

F.DEFS, F.KEYS = {}, {}
local GAP, PADX = 10, 6

local function cfg() return ns.Config:Get("minimap") end
local function mod() return ns:GetModule("Minimap") end

-- def: key, label (German, shown in the settings and as the tooltip's title),
-- text(def) -> string or nil (nil or "" hides the field), tip(def, add) with add(left, right),
-- click(def, button), events = { ... }, tick = "fast" | "slow" | nil, display = true (Anton),
-- ink(def) -> colour or nil, places = { "off", "head", "foot" [, "badge"] }, default = "off",
-- available() -> false when the client lacks the API (the field is then left out everywhere).
function F.Register(def)
    if def.available and not def.available() then return end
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

-- The saved order, cleaned: known keys once, new fields at the end in the order they registered.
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
-- Moves a field one place up (-1) or down (1) in the order.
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
    if self.def.click then ns.Debug.Guard("Minimap:Field", self.def.click, self.def, button) end
end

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
    b:Hide()
    buttons[key] = b
    if ns.MinimapPins then ns.MinimapPins.own[b] = true end  -- a badge is no addon pin
    styleText(b)
    return b
end

local function textWidth(fs, text)
    local w = (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or (fs.GetStringWidth and fs:GetStringWidth())
    if type(w) ~= "number" or w <= 0 then w = #text * 6.5 end
    -- In steps of 4 px: a number that changes by a digit does not shake the row every tick.
    return math.ceil(w / 4) * 4
end

-- Redraws one field; returns true when its width or visibility changed (the row is laid out again).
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

-- Rows ----------------------------------------------------------------------------------------
-- Head: one box that the head band's layout chains like the clock (Minimap.lua, layoutHead); the
-- fields stand in it side by side, so a field that grows only resizes the box and the anchors
-- of the band follow. Foot: the fields centred in the foot bar, scaled down when they do not fit.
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
                b:SetParent(Minimap)
                b:SetFrameLevel(Minimap:GetFrameLevel() + 5)
                b:SetHeight(ML.SlotSize() - 2)
                b:ClearAllPoints()
                b:SetPoint(c, M.border, c, c:find("LEFT") and inset or (c:find("RIGHT") and -inset or 0),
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
    local h = ns.MinimapLook.HeadHeight() - 4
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
    if wantFoot and not M.foot then M.EnsureFoot() end
    if M.foot then
        if not footBox then
            footBox = CreateFrame("Frame", nil, M.foot)
            footBox:SetPoint("CENTER", M.foot, "CENTER", 0, 0)
            F.footBox = footBox
        end
        local w, n = row(footBox, "foot", h)
        footBox:SetSize(math.max(1, w), h)
        local room = (M.foot:GetWidth() or 0) - 2 * PADX
        footBox:SetScale((room > 0 and w > room) and math.max(0.6, room / w) or 1)
        M.foot:SetShown(n > 0)
    end
    layoutBadge()
    -- A bar that came or went changes the card: the module lays the map out again.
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
-- At once (settings page, tests).
function F.Update(key)
    if draw(key) then relayout() end
end

local ticker, ticks = nil, 0
local function tick()
    if not Minimap:IsVisible() or (ns.MinimapVisibility and ns.MinimapVisibility.hidden) then return end
    ticks = ticks + 1
    local slow = ticks % 20 == 0
    local again = false
    for key, b in pairs(buttons) do
        local t = b.def.tick
        if (t == "fast" or (t == "slow" and slow)) and F.Place(key) ~= "off" then
            if draw(key) then again = true end
        end
    end
    if again then relayout() end
end
F.Tick = tick
function F.Ticking() return ticker ~= nil end

-- Places every field by its setting: frames, events and the tick only for fields that show.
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
    local wantTick = false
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
            end
            if def.tick then wantTick = true end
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
    if wantTick and not ticker then
        ticker = ns.Scheduler:Every(1.5, tick, F)
    elseif not wantTick and ticker then
        ns.Scheduler:Cancel(ticker)
        ticker = nil
    end
    F.Layout()
end

-- Helpers for the fields' data ----------------------------------------------------------------
-- A panel of Blizzard's opened from a field: not in combat (a blocked action would be the
-- addon's), and only when the client has the function.
function F.Open(name, ...)
    local fn = rawget(_G, name)
    if type(fn) ~= "function" then return false end
    if InCombatLockdown() then
        ns.Debug.Print("Im Kampf nicht möglich.")
        return false
    end
    fn(...)
    return true
end
-- A plain number from an API call, or nil.
function F.Num(v)
    if ns.IsPlain(v) and type(v) == "number" then return v end
    return nil
end
