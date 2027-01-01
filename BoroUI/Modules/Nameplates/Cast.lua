local _, ns = ...

-- The cast bar of a nameplate (the small frame over a unit). A cast of another unit is a "secret value"
-- (hidden from addons) in a fight: name, picture, time and "cannot be interrupted" go to the widgets
-- unread. The bar and the time left are moved by the game itself, no script runs per frame.
local M = ns.Nameplates
local Theme = ns.Theme
local C = Theme.color
local CL = ns.CastLayout

M.CAST_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE",
    "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "UNIT_SPELLCAST_EMPOWER_START",
    "UNIT_SPELLCAST_EMPOWER_UPDATE", "UNIT_SPELLCAST_EMPOWER_STOP" }

function M.CastNew(f)
    local c = CreateFrame("Frame", nil, f)
    c:Hide()
    c.rim = M.Block(c, "BACKGROUND", -1)
    c.rim:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 1)
    M.Around(c.rim, c, 1)
    c.bar = CreateFrame("StatusBar", nil, c)
    c.bar:SetStatusBarTexture(Theme.bar)
    c.track = M.Block(c.bar, "BACKGROUND", 0)
    c.track:SetAllPoints(c.bar)
    c.track:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 0.62)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.top = CreateFrame("Frame", nil, c)  -- texts and the shield lie over the bar
    c.top:SetAllPoints(c)
    c.top:SetFrameLevel(c.bar:GetFrameLevel() + 2)
    c.name, c.time = c.top:CreateFontString(nil, "OVERLAY"), c.top:CreateFontString(nil, "OVERLAY")
    for _, fs in ipairs({ c.name, c.time }) do
        fs:SetFont(Theme.body, 10, "")
        fs:SetWordWrap(false)
    end
    -- The sign "cannot be interrupted": a small shield drawn from a block and a diamond under it.
    local s = CreateFrame("Frame", nil, c.top)
    s.head, s.tip = M.Block(s, "OVERLAY", 2), M.Block(s, "OVERLAY", 1)
    s.tip:SetRotation(math.rad(45))
    for _, t in ipairs({ s.head, s.tip }) do t:SetVertexColor(C.ctlEdgeHi[1], C.ctlEdgeHi[2], C.ctlEdgeHi[3], 1) end
    s:Hide()
    c.shield = s
    c.h, c.side = 4, 8
    f.cast = c
end

-- at: where the design puts the bar under the health bar { mode, x, y, inset, side, caps }.
-- mode "inside": icon, name and time inside the bar. "sides": icon left of the bar, time right of it,
-- name under it. "line": a thin line, icon, name and time under it.
function M.CastLayout(f, d, at)
    local c, p = f.cast, d.parts.cast
    local mode = at.mode
    c.on, c.h, c.aim = p.show, math.max(2, p.height), p.target ~= false
    c:SetSize(d.width - at.inset, c.h)
    local file = ns.Look:BarFile(f, M.Config().texture, c.h)  -- the same picture as the health bar
    if file ~= c.barFile then
        c.barFile = file
        c.bar:SetStatusBarTexture(file)
    end
    M.Place(f, c, p, "TOPLEFT", "BOTTOMLEFT", at.x, at.y)
    M.Font(c.name, at.caps and Theme.caps or Theme.bodyBold, p.size, C.text)
    M.Font(c.time, Theme.display, p.size + 1, C.gold)
    local side = mode == "inside" and c.h or mode == "sides" and at.side or p.size + 4
    c.side = side
    c.rim:SetShown(mode ~= "line")
    c.icon:SetShown(p.icon)
    c.icon:SetSize(side, side)
    c.icon:ClearAllPoints()
    c.bar:ClearAllPoints()
    c.bar:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0)
    c.bar:SetPoint("TOPLEFT", c, "TOPLEFT", mode == "inside" and p.icon and side or 0, 0)
    c.name:ClearAllPoints()
    c.time:ClearAllPoints()
    local timeRoom = math.ceil(p.size * 2.4)
    if mode == "inside" then
        c.icon:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
        c.name:SetPoint("LEFT", c.bar, "LEFT", M.GAP, 0)
        c.name:SetPoint("RIGHT", c.bar, "RIGHT", -timeRoom, 0)
        c.time:SetPoint("RIGHT", c.bar, "RIGHT", -M.GAP, 0)
    elseif mode == "sides" then
        c.icon:SetPoint("RIGHT", c, "LEFT", -M.PAD, 0)
        c.name:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, -2)
        c.name:SetPoint("TOPRIGHT", c, "BOTTOMRIGHT", 0, -2)
        c.time:SetPoint("LEFT", c, "RIGHT", M.PAD, 0)
    else
        c.icon:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, -2)
        c.name:SetPoint("TOPLEFT", c, "BOTTOMLEFT", p.icon and side + M.GAP or 1, -M.GAP)
        c.name:SetPoint("TOPRIGHT", c, "BOTTOMRIGHT", -timeRoom, -M.GAP)
        c.time:SetPoint("TOPRIGHT", c, "BOTTOMRIGHT", 0, -2)
    end
    c.name:SetJustifyH(mode == "sides" and "CENTER" or "LEFT")
    -- The shield sits on the icon's lower right corner; without the icon the bar's colour alone tells.
    local s, w = c.shield, math.max(5, math.floor(side * 0.5))
    c.shielded = p.icon and p.shield ~= false
    s:SetSize(w, w)
    s:ClearAllPoints()
    s:SetPoint("CENTER", c.icon, "BOTTOMRIGHT", -1, 2)
    s.head:ClearAllPoints()
    s.head:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
    s.head:SetPoint("BOTTOMRIGHT", s, "RIGHT", 0, 0)
    s.tip:SetSize(w * 0.7, w * 0.7)
    s.tip:ClearAllPoints()
    s.tip:SetPoint("CENTER", s, "CENTER", 0, 0)
    if not c.on then M.CastHide(f) end
end

function M.CastHide(f)
    local c = f.cast
    if not c then return end
    c:Hide()
    M.ComboDodge(f)
    if c.binding and type(c.binding.SetEnabled) == "function" then pcall(c.binding.SetEnabled, c.binding, false) end
end

-- Colour objects for SetVertexColorFromBoolean: the game picks one of two colours from a hidden yes or no.
local colors = {}
local function colorOf(state)
    if not CreateColor then return nil end
    local c = CL.Color(state)
    local o = colors[state] or CreateColor(c[1], c[2], c[3], 1)
    colors[state] = o
    o:SetRGBA(c[1], c[2], c[3], 1)
    return o
end

-- The bar's colour: the cast's own, or the "locked" one when it cannot be interrupted.
local function paint(c, base, notInterruptible)
    local fill = c.bar:GetStatusBarTexture()
    local locked, normal = colorOf("locked"), colorOf(base)
    if type(notInterruptible) == "boolean" and locked and normal then
        fill:SetVertexColorFromBoolean(notInterruptible, locked, normal)
    else
        local col = CL.Color(base)
        fill:SetVertexColor(col[1], col[2], col[3], 1)
    end
    -- The shield: the game shows or hides it from the same hidden yes or no.
    local s = c.shield
    s:SetShown(c.shielded and type(notInterruptible) == "boolean")
    if s:IsShown() then s:SetAlphaFromBoolean(notInterruptible, 1, 0) end
end

-- The spell's name, with the name of its target behind it when there is one. Both may be hidden
-- values: type() works on them, and the game formats them unread.
local function title(c, text, target)
    if c.aim and type(target) ~= "nil" then
        c.name:SetFormattedText("%s \194\187 %s", text, target)
    else
        c.name:SetText(text)
    end
end

-- Shows the unit's cast or channel, or hides the bar when there is none.
function M.CastUpdate(f)
    local c, u = f.cast, f.unit
    if not c.on or f.nameOnly then return M.CastHide(f) end
    local name, text, picture, _, _, _, _, notInterruptible = UnitCastingInfo(u)
    local channel = false
    if not name then
        name, text, picture, _, _, _, notInterruptible = UnitChannelInfo(u)
        channel = name and true or false
    end
    if not name then return M.CastHide(f) end
    local d = channel and UnitChannelDuration and UnitChannelDuration(u) or (UnitCastingDuration and UnitCastingDuration(u))
    if d then
        local way = Enum.StatusBarTimerDirection
        c.bar:SetTimerDuration(d, Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate or 0,
            way and (channel and way.RemainingTime or way.ElapsedTime) or nil)
    end
    c.icon:SetTexture(picture)
    local aim = rawget(_G, "UnitSpellTargetName")
    title(c, text, c.aim and aim and aim(u) or nil)
    -- The time left: Blizzard's own text binding writes it; made with the first cast of this plate.
    if not c.bound then
        c.bound = true
        ns.CastBarModule.Binding(c)
    end
    if c.binding and d then
        pcall(c.binding.SetDuration, c.binding, d)
        if type(c.binding.SetEnabled) == "function" then pcall(c.binding.SetEnabled, c.binding, true) end
    end
    paint(c, channel and "channel" or "cast", notInterruptible)
    c:Show()
    M.ComboDodge(f)
end

-- An invented cast for the picture in the settings: share 0 to 1 of the bar is filled.
function M.CastSample(f, text, time, share, notInterruptible, target)
    local c = f.cast
    if not c.on or f.nameOnly then return M.CastHide(f) end
    c.bar:SetMinMaxValues(0, 1)
    c.bar:SetValue(share)
    c.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    title(c, text, target)
    c.time:SetText(time)
    paint(c, "cast", notInterruptible)
    c:Show()
end
