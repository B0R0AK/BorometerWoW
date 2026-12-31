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
    c.bar = CreateFrame("StatusBar", nil, c)
    c.bar:SetStatusBarTexture(Theme.bar)
    c.bar:SetAllPoints(c)
    c.track = M.Block(c.bar, "BACKGROUND", 0)
    c.track:SetAllPoints(c.bar)
    c.track:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 0.85)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.name, c.time = c:CreateFontString(nil, "OVERLAY"), c:CreateFontString(nil, "OVERLAY")
    for _, fs in ipairs({ c.name, c.time }) do
        fs:SetFont(Theme.body, 10, "")
        fs:SetWordWrap(false)
    end
    c.name:SetJustifyH("LEFT")
    c.h = 4
    f.cast = c
end

-- at: where the design puts the bar under the health bar { x, y, w, textY, caps }.
function M.CastLayout(f, d, at)
    local c, p = f.cast, d.parts.cast
    c.on, c.h = p.show, math.max(2, p.height)
    c:SetSize(at.w, c.h)
    M.Place(f, c, p, "TOPLEFT", "BOTTOMLEFT", at.x, at.y)
    M.Font(c.name, at.caps and Theme.caps or Theme.bodyBold, p.size, C.text)
    M.Font(c.time, Theme.display, p.size + 1, C.gold)
    c.name:ClearAllPoints()
    c.name:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 1, at.textY)
    c.name:SetWidth(math.max(10, at.w - p.size * 3))
    c.time:ClearAllPoints()
    c.time:SetPoint("TOPRIGHT", c, "BOTTOMRIGHT", 0, at.textY)
    local side = c.h + p.size + 3
    c.icon:SetShown(p.icon)
    c.icon:SetSize(side, side)
    c.icon:ClearAllPoints()
    c.icon:SetPoint("TOPRIGHT", c, "TOPLEFT", -3, 0)
    if not c.on then M.CastHide(f) end
end

function M.CastHide(f)
    local c = f.cast
    if not c then return end
    c:Hide()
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
    c.name:SetText(text)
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
end

-- An invented cast for the picture in the settings: share 0 to 1 of the bar is filled.
function M.CastSample(f, text, time, share, notInterruptible)
    local c = f.cast
    if not c.on or f.nameOnly then return M.CastHide(f) end
    c.bar:SetMinMaxValues(0, 1)
    c.bar:SetValue(share)
    c.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    c.name:SetText(text)
    c.time:SetText(time)
    paint(c, "cast", notInterruptible)
    c:Show()
end
