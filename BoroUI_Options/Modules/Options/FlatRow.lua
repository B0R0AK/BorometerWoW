local ns = BoroUI_NS
local L = ns.L

-- One row of a flat settings page (FlatSheet.lua): label left, control right, and around them the
-- mark for a changed value, the tooltip, the reset by right click, the slider and the wheel on numbers.
local F = {}
ns.FlatRow = F
local Theme = ns.Theme
local C = Theme.color

F.H = 30           -- from one row to the next
F.SLOT = 18        -- free room at the right end, for the button "apply to all"
F.LABEL = 110      -- a label gets at least this much, else it stands above its control
F.ROOM = 168       -- widest control that fits beside a label in a half row
F.SLIDE = 122      -- a slider with its number gets at least this much

-- Whether the row exists for the picked window (s.only in FlatSheet.lua).
function F.Allowed(cell, area) return cell.only == nil or cell.only[area] == true end

-- Changed or not ----------------------------------------------------------------------------
-- A value counts as changed when the row shows something else than at the start of the profile
-- (ProfileStart.lua). To know that, the row's own getter runs once while Config:Get hands out other settings.
local fresh = setmetatable({}, { __index = function(t, section)
    local copy = ns.Copy(ns.Config:Defaults(section) or {})
    rawset(t, section, copy)
    return copy
end })
-- sections: the settings get reads; without them those of a brand-new profile.
function F.Default(get, sections)
    sections = sections or fresh
    local Config = ns.Config
    local real, enabled = Config.Get, Config.IsModuleEnabled
    Config.Get = function(_, section) return sections[section] end
    Config.IsModuleEnabled = function() return true end  -- a new profile has every module on
    local ok, v = pcall(get)  -- an error must not leave the copies in place
    Config.Get, Config.IsModuleEnabled = real, enabled
    return ok, v
end

local function same(a, b)
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 0.0051 end  -- an export rounds to hundredths
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
F.Same = same

-- area: the picked window; its default may differ from the next one's. fresh: the value of a part knows
-- its default itself (PartValues.lua).
local function default(cell, area)
    if cell.fresh then return { ok = true, v = cell.fresh() } end
    local now = ns.ProfileStart.Now()
    if cell.defaults.of ~= now then cell.defaults = { of = now } end
    local d = cell.defaults[area or ""]
    if not d then
        local ok, v = ns.ProfileStart.Read(cell.src.get, cell.design ~= nil)
        -- A choice without a step for the default cannot be put back: no mark.
        d = { ok = ok and not (v == nil and cell.control.choices), v = v }
        cell.defaults[area or ""] = d
    end
    return d
end
function F.IsChanged(cell, area)
    if not cell.src then return false end
    local d = default(cell, area)
    if not d.ok then return false end
    local ok, now = pcall(cell.src.get)
    return ok and not same(now, d.v)
end
-- Puts the default back; the caller runs UI.Edit and refreshes. Returns what redraws the part.
function F.PutDefault(cell, area)
    cell.src.set(ns.Copy(default(cell, area).v))
    if cell.design then cell.design() end
    return cell.redraw or cell.src.onChange
end

-- A greyed-out row --------------------------------------------------------------------------
-- The row that locks this one (FlatNav.lua), nil when it is not known.
local function blocker(cell)
    local page = cell:GetParent()
    return cell.off and page and page.BlockerOf and page.BlockerOf(cell) or nil
end
-- A click on a greyed-out row leads to the row that locks it.
function F.Jump(cell)
    if not blocker(cell) then return end
    GameTooltip:Hide()
    cell:GetParent().ToBlocker(cell)
end

-- Tooltip -----------------------------------------------------------------------------------
local function tip(cell)
    local lines = {}
    if cell.help then lines[1] = cell.help end
    local to = blocker(cell)
    if to then
        lines[#lines + 1] = L("Braucht „%s“"):format(cell.reason or to.obj.name)
        lines[#lines + 1] = L("Klick: dorthin springen")
    elseif cell.off then
        lines[#lines + 1] = L("Braucht: %s"):format(cell.reason or L("eine andere Einstellung in diesem Abschnitt"))
    end
    if cell.reload then lines[#lines + 1] = L("Wirkt nach dem Neuladen (/reload).") end
    if cell.changed then lines[#lines + 1] = L("Geändert. Rechtsklick stellt die Vorgabe wieder her.") end
    local short = cell.label and cell.label.IsTruncated and cell.label:IsTruncated()
    if #lines == 0 and not short then return end
    GameTooltip:SetOwner(cell, "ANCHOR_TOPLEFT")
    GameTooltip:SetText(cell.name or "")
    for _, text in ipairs(lines) do Theme:TipLine(GameTooltip, text, true) end
    GameTooltip:Show()
end

-- The sentence of a button as an object with GetText and SetText: it is the row's tooltip, and it
-- changes under the pointer (the question of a button that asks first).
function F.HintText(cell)
    return {
        GetText = function() return cell.help or "" end,
        SetText = function(_, text)
            cell.help = text ~= "" and text or nil
            if GameTooltip:IsOwned(cell) then tip(cell) end
        end,
    }
end

-- The value of a row in words, for the list of changed settings.
function F.ValueText(cell)
    local c, v = cell.control, cell.src.get()
    local own = cell.text and cell.text(v)
    if own then return own end
    if c.box and type(v) == "boolean" then return L(v and "An" or "Aus") end
    if c.fmt then return c.fmt(v) end
    local list = c.source and c.source.choices or c.choices
    if type(list) == "function" then list = list() end
    for _, e in ipairs(list or {}) do if e[1] == v then return L(tostring(e[2])) end end
    return type(v) == "table" and L("eigene") or tostring(v)
end

-- The wheel ---------------------------------------------------------------------------------
-- Over a number the wheel changes it. While the page is being scrolled it goes on scrolling, also
-- when a number comes to lie under the mouse.
function F.Turn(control, delta)
    local Settings = ns.Settings
    if Settings.wheelAt and GetTime() - Settings.wheelAt < 0.5 then return Settings.Wheel(delta) end
    if IsShiftKeyDown() then
        local fine = control.step < 1 and control.step / 5 or 1
        control.Commit(control.get() + delta * fine, fine)
    else
        -- A long way (a width) goes in larger steps.
        local long = (control.max - control.min) / control.step > 100
        control.Commit(control.get() + delta * control.step * (long and 5 or 1))
    end
end

-- A click on a number without an input box of its own opens one over it.
local function typeOver(control)
    local percent = control.fmt(1):find("100") ~= nil
    local box = control.typeBox
    if not box then
        box = ns.UI.Input(control, 40)
        box:SetAllPoints(control.hot)
        box:SetTextInsets(3, 3, 0, 0)
        box:SetJustifyH("CENTER")
        box:SetFrameLevel(control:GetFrameLevel() + 4)
        box:HookScript("OnEditFocusLost", function(self)
            self:Hide()
            control.value:Show()
        end)
        box:SetScript("OnEnterPressed", function(self)
            local n = tonumber((self:GetText() or ""):gsub(",", "."):match("%-?[%d%.]+") or "")
            if n then control.Commit(percent and n / 100 or n, control.step < 1 and control.step / 5 or nil) end
            self:ClearFocus()
        end)
        control.typeBox = box
    end
    local v = control.get()
    box:SetText(("%g"):format(percent and math.floor(v * 100 + 0.5) or v))
    control.value:Hide()
    box:Show()
    box:SetFocus()
    box:HighlightText()
end

local function number(control)
    local slider = ns.OptionSlider.Attach(control)
    local hot = control.input
    if not hot then
        hot = CreateFrame("Button", nil, control)
        if slider then
            hot:SetPoint("TOPRIGHT", 0, 0)
            hot:SetPoint("BOTTOMLEFT", control, "BOTTOMRIGHT", -control.numberW, 0)
        else
            hot:SetPoint("TOPLEFT", 25, 0)
            hot:SetPoint("BOTTOMRIGHT", -25, 0)
        end
        hot:SetScript("OnClick", function() if not control.disabled then typeOver(control) end end)
        control.hot = hot
    end
    local function wheel(_, delta)
        if control.disabled then ns.Settings.Wheel(delta) else F.Turn(control, delta) end
    end
    for _, part in ipairs({ hot, slider }) do
        part:EnableMouseWheel(true)
        part:SetScript("OnMouseWheel", wheel)
    end
end
F.Number = number  -- the card beside an element (QuickSettings.lua) has the same sliders

-- The row under the mouse -------------------------------------------------------------------
-- F.OnHover(fn): fn(row, true or false) runs when the mouse enters or leaves a row (row.name, row.sec.key,
-- its page: row:GetParent()).
local hoverers = {}
function F.OnHover(fn) hoverers[#hoverers + 1] = fn end
-- The light plate of a row.
function F.Light(cell, on)
    if on and not cell.wash then
        cell.wash = CreateFrame("Frame", nil, cell)
        cell.wash:SetPoint("TOPLEFT", -11, 1)
        cell.wash:SetPoint("BOTTOMRIGHT", 4, -1)
        cell.wash:SetFrameLevel(cell:GetFrameLevel())  -- under the row's parts
        Theme:Plate(cell.wash, { radius = Theme.radius.nest, fill = C.hair, ring = false })
    end
    if cell.wash then cell.wash:SetShown(on) end
end
local function hover(cell, on)
    F.Light(cell, on)
    for _, fn in ipairs(hoverers) do fn(cell, on) end
end

-- The cell ----------------------------------------------------------------------------------
-- Hooks tooltip and right click onto the parts of a control that take the mouse.
local function listen(cell, obj, depth)
    local kind = obj.GetObjectType and obj:GetObjectType()
    if kind == "Button" or kind == "EditBox" or kind == "Slider" then
        obj:HookScript("OnEnter", function() tip(cell) hover(cell, true) end)
        obj:HookScript("OnLeave", function() GameTooltip:Hide() hover(cell, false) end)
        obj:HookScript("OnMouseUp", function(_, mouse)
            if mouse == "RightButton" then cell.Reset() elseif mouse == "LeftButton" and cell.control.disabled then F.Jump(cell) end
        end)
    end
    if depth < 3 and obj.GetChildren then
        for _, kid in ipairs({ obj:GetChildren() }) do listen(cell, kid, depth + 1) end
    end
end

-- reset(cell): what a right click does.
function F.Cell(parent, name, reset)
    local cell = CreateFrame("Frame", nil, parent)
    cell:SetHeight(F.H - 4)
    cell.name, cell.defaults = name, {}
    cell.isTile = true  -- the search lights up the row, not the whole line
    cell:EnableMouse(true)
    cell.Reset = function() if cell.changed and not cell.off then reset(cell) end end
    cell:SetScript("OnEnter", function() tip(cell) hover(cell, true) end)
    cell:SetScript("OnLeave", function() GameTooltip:Hide() hover(cell, false) end)
    cell:SetScript("OnMouseUp", function(_, mouse)
        if mouse == "RightButton" then cell.Reset() elseif mouse == "LeftButton" then F.Jump(cell) end
    end)
    cell.mark = cell:CreateTexture(nil, "ARTWORK")
    cell.mark:SetTexture(Theme.bar)
    cell.mark:SetSize(3, 14)
    cell.mark:SetPoint("LEFT", -9, 0)
    cell.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    cell.mark:Hide()
    return cell
end

-- Puts a control into a cell. label: text of its own; a switch brings its label along.
function F.Fill(cell, control, label)
    control:SetParent(cell)
    cell.control = control
    if control.source then cell.src = control.source elseif control.get and control.set then cell.src = control end
    if label then
        cell.label = Theme:Text(cell, nil, C.inkSoft, "label")
        cell.label:SetText(L(label))
        cell.label:SetJustifyH("LEFT")
        cell.label:SetWordWrap(false)
        if control.FitTo then control:FitTo(control.swatch and 390 or F.ROOM) end
        if control.Commit then number(control) end
    elseif control.box then
        -- A switch: its box to the right, its label to the left like every other row.
        control.box:ClearAllPoints()
        control.box:SetPoint("RIGHT", 0, 0)
        control.label:ClearAllPoints()
        control.label:SetPoint("LEFT", 0, 0)
        control.label:SetJustifyH("LEFT")
        control.label:SetWordWrap(false)
        cell.switch = true
        control.note:Hide()  -- "nach /reload" would lie under the box; the row has its plate
        cell.label = control.label
    end
    cell.natural = control:GetWidth()
    listen(cell, control, 1)
end

-- The room a control needs, its colour swatch included.
local function extra(control) return control.swatch and control.swatch:GetWidth() + 8 or 0 end

-- Wide cells take the whole line: a control with a swatch, a long switch.
function F.IsWide(cell)
    if cell.full or cell.wide then return true end
    if cell.switch then return #cell.name > 46 end
    return cell.control ~= nil and cell.control.swatch ~= nil
end

local function plate(cell)
    local p = CreateFrame("Frame", nil, cell)
    p:SetSize(48, 16)
    Theme:Plate(p, { radius = Theme.radius.control, fill = C.well, ring = C.hairStrong, keepRing = true })
    local fs = Theme:Text(p, Theme.fs.micro, C.dim, "hint")
    fs:SetPoint("CENTER")
    fs:SetText("Reload")
    return p
end

-- Lays the parts out in the width w; returns the height the cell takes.
function F.Arrange(cell, w)
    cell:SetWidth(w)
    local control, inner = cell.control, w - F.SLOT
    if cell.reload and not cell.plate then cell.plate = plate(cell) end
    local badge = cell.plate and 54 or 0
    if cell.plate then cell.plate:ClearAllPoints() end
    if cell.peer then
        cell.peer:ClearAllPoints()
        cell.peer:SetPoint("TOPRIGHT", 0, -1)
    end
    if cell.full or not control then return cell.height or F.H end
    if control.isPictures then return ns.UI.ArrangePictures(cell, inner, badge) end  -- SwatchPick.lua
    control:ClearAllPoints()
    if cell.switch then
        control:SetPoint("TOPLEFT", 0, -2)
        control:SetSize(inner, 22)
        control.label:SetWidth(math.max(40, inner - 34 - badge))
        if cell.plate then cell.plate:SetPoint("RIGHT", control.box, "LEFT", -6, 0) end
        return F.H
    end
    if not cell.label then  -- a button alone
        control:SetPoint("TOPLEFT", 0, -1)
        control:SetWidth(math.min(cell.natural, inner))
        return F.H
    end
    local cw = control:GetWidth()
    -- A list may get narrower.
    if control.source and not control.swatch then
        cw = math.max(110, math.min(cell.natural, inner - F.LABEL))
        control:SetWidth(cw)
    elseif control.slider then
        -- As long as the label allows.
        local text = cell.label:GetStringWidth() or 0
        cw = math.max(F.SLIDE, math.min(inner > 420 and 260 or F.ROOM, inner - badge - 16 - text))
        control:SetWidth(cw)
    end
    local room = inner - cw - extra(control) - badge - 8
    cell.label:ClearAllPoints()
    cell.mark:ClearAllPoints()
    if room < 70 then
        -- Too narrow for both: the label above.
        cell.label:SetPoint("TOPLEFT", 0, -4)
        cell.label:SetWidth(inner - badge)
        cell.mark:SetPoint("TOPLEFT", -9, -5)
        control:SetPoint("TOPLEFT", 0, -22)
        if cell.plate then cell.plate:SetPoint("TOPRIGHT", -F.SLOT, -4) end
        cell:SetHeight(F.H * 2 - 6)
        return F.H * 2
    end
    cell.label:SetPoint("TOPLEFT", 0, -6)
    cell.label:SetWidth(room)
    cell.mark:SetPoint("TOPLEFT", -9, -6)
    control:SetPoint("TOPRIGHT", -F.SLOT - extra(control), -13 + math.floor(control:GetHeight() / 2 + 0.5))
    if cell.plate then cell.plate:SetPoint("RIGHT", control, "LEFT", -6, 0) end
    cell:SetHeight(F.H - 4)
    return F.H
end

-- Shows whether the row works right now (its master is on) and whether its value is changed.
function F.Paint(cell, area)
    if cell.pred then
        local on = cell.pred() and true or false
        cell.off = not on
        if cell.control and cell.control.SetEnabled then cell.control:SetEnabled(on) end
        if cell.label and not cell.switch then Theme:SetRole(cell.label, "label", on and C.inkSoft or C.dimmer) end
    end
    if cell.peer then cell.peer:SetEnabled(not cell.off and cell.peer.Known()) end
    -- number: the list of changed parts stands for several values.
    cell.changed = cell.number and cell.number() > 0 or F.IsChanged(cell, area)
    cell.mark:SetShown(cell.changed and not cell.number)
end
