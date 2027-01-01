local _, ns = ...

-- The cast bar of a nameplate (the small frame over a unit). A cast of another unit is a "secret value"
-- (hidden from addons) in a fight: name, picture, time and "cannot be interrupted" go to the widgets
-- unread. The bar and the time left are moved by the game itself, no script runs per frame.
local M = ns.Nameplates
local L = ns.L
local Theme = ns.Theme
local C = Theme.color
local Sign = Theme.plateSign
local CL = ns.CastLayout
local plain = ns.IsPlain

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
    c.case = M.Block(c, "BACKGROUND", -2)  -- BoroStyle: a dark slanted case around the bar (cut by Frame.lua)
    c.case:SetVertexColor(0, 0, 0, 1)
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
    c.name, c.time, c.aimText = c.top:CreateFontString(nil, "OVERLAY"), c.top:CreateFontString(nil, "OVERLAY"),
        c.top:CreateFontString(nil, "OVERLAY")  -- aimText: the spell's target, when it has a colour of its own
    for _, fs in ipairs({ c.name, c.time, c.aimText }) do
        fs:SetFont(Theme.body, 10, "")
        fs:SetWordWrap(false)
    end
    c.gloss = M.Block(c.top, "ARTWORK", -1)  -- BoroStyle: a fine light along the top of the fill
    c.gloss:SetVertexColor(C.inkHi[1], C.inkHi[2], C.inkHi[3], 0.22)
    c.gloss:SetPoint("TOPLEFT", c.bar:GetStatusBarTexture(), "TOPLEFT", 0, 0)
    c.gloss:SetPoint("TOPRIGHT", c.bar:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    c.cut = M.Block(c.top, "ARTWORK", 0)  -- lies over the bar while an interrupted cast stays
    c.cut:SetAllPoints(c.bar)
    c.cut:Hide()
    c.me = M.Block(c.top, "OVERLAY", 3)  -- a small diamond at the bar's left end: the spell is aimed at the player
    c.me:SetRotation(math.rad(45))
    M.Tint(c.me, Sign.aimed)
    c.me:Hide()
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
-- name under it. "line": a slanted bar in a dark case, icon, name and time under it.
function M.CastLayout(f, d, at)
    local c, p, o = f.cast, d.parts.cast, M.Config()
    local mode = at.mode
    c.on, c.h, c.aim = p.show, math.max(2, p.height), p.target ~= false
    -- The target in its class colour and the mark "aimed at you" need functions not every client has.
    c.aimOwn = c.aim and o.castAimClass ~= false and rawget(_G, "UnitSpellTargetClass") ~= nil and C_ClassColor ~= nil
    c.aimMe = o.castAimMe ~= false
    c:SetSize(d.width - at.inset, c.h)
    local file = ns.Look:BarFile(f, M.Config().texture, c.h)  -- the same picture as the health bar
    if file ~= c.barFile then
        c.barFile = file
        c.bar:SetStatusBarTexture(file)
    end
    M.Place(f, c, p, "TOPLEFT", "BOTTOMLEFT", at.x, at.y)
    M.Font(c.name, at.caps and Theme.caps or Theme.bodyBold, p.size, C.text)
    M.Font(c.aimText, at.caps and Theme.caps or Theme.bodyBold, p.size, C.text)
    M.Font(c.time, Theme.display, p.size + 1, C.gold)
    local side = mode == "inside" and c.h or mode == "sides" and at.side or p.size + 4
    c.side = side
    c.rim:SetShown(mode ~= "line")
    c.case:SetShown(mode == "line")
    c.gloss:SetShown(mode == "line")
    c.track:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], mode == "line" and 0.9 or 0.62)
    c.icon:SetShown(p.icon)
    c.icon:SetSize(side, side)
    c.icon:ClearAllPoints()
    c.bar:ClearAllPoints()
    c.bar:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0)
    c.bar:SetPoint("TOPLEFT", c, "TOPLEFT", mode == "inside" and p.icon and side or 0, 0)
    c.name:ClearAllPoints()
    c.time:ClearAllPoints()
    c.aimText:ClearAllPoints()
    local timeRoom = math.ceil(p.size * 2.4)
    local ends  -- where the name's line ends: point, region, its point, x, y
    if mode == "inside" then
        c.icon:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
        c.name:SetPoint("LEFT", c.bar, "LEFT", M.GAP, 0)
        ends = { "RIGHT", c.bar, "RIGHT", -timeRoom, 0 }
        c.time:SetPoint("RIGHT", c.bar, "RIGHT", -M.GAP, 0)
    elseif mode == "sides" then
        c.icon:SetPoint("RIGHT", c, "LEFT", -M.PAD, 0)
        c.name:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, -2)
        ends = { "TOPRIGHT", c, "BOTTOMRIGHT", 0, -2 }
        c.time:SetPoint("LEFT", c, "RIGHT", M.PAD, 0)
    else
        c.icon:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, -2)
        c.name:SetPoint("TOPLEFT", c, "BOTTOMLEFT", p.icon and side + M.GAP or 1, -M.GAP)
        ends = { "TOPRIGHT", c, "BOTTOMRIGHT", -timeRoom, -M.GAP }
        c.time:SetPoint("TOPRIGHT", c, "BOTTOMRIGHT", 0, -2)
    end
    -- The target's own text stands at the end of the line; the spell's name then ends where it begins.
    c.aimText:SetPoint(unpack(ends))
    if c.aimOwn then c.name:SetPoint(ends[1], c.aimText, (ends[1]:gsub("RIGHT", "LEFT")), 0, 0) else c.name:SetPoint(unpack(ends)) end
    c.aimText:SetText("")
    local m = math.max(6, math.min(10, c.h + 2))
    c.me:SetSize(m, m)
    c.me:ClearAllPoints()
    c.me:SetPoint("CENTER", c.bar, "LEFT", 0, 0)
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
    c.held, c.live = nil, false
    c.cut:Hide()
    c:Hide()
    M.ComboDodge(f)
    if c.binding and type(c.binding.SetEnabled) == "function" then pcall(c.binding.SetEnabled, c.binding, false) end
end

-- Colour objects for SetVertexColorFromBoolean: the game picks one of two colours from a hidden yes or no.
local colors = {}
local function colorOf(state, c)
    if not CreateColor then return nil end
    c = c or (state == "cast" and Sign.cast) or CL.Color(state)
    local o = colors[state] or CreateColor(c[1], c[2], c[3], 1)
    colors[state] = o
    o:SetRGBA(c[1], c[2], c[3], 1)
    return o
end

-- The bar's colour: the cast's own (c.base), quieter while the player's interrupt is not ready, or
-- the "locked" one when the cast cannot be interrupted (c.locked, a yes or no that may be hidden).
local function paint(c)
    local fill = c.bar:GetStatusBarTexture()
    local locked, normal, no = colorOf("locked"), colorOf(c.base), c.locked
    local mix, mixed, ready = C_CurveUtil and C_CurveUtil.EvaluateColorFromBoolean, false, nil
    if c.kick then ready = M.KickReady() end
    if type(ready) == "boolean" and mix and normal then
        local ok, got = pcall(mix, ready, normal, colorOf("away", Sign.kickAway))
        if ok and got then normal, mixed = got, true end
    end
    if type(no) == "boolean" and locked and normal then
        fill:SetVertexColorFromBoolean(no, locked, normal)
    elseif mixed then
        fill:SetVertexColorFromBoolean(true, normal, normal)
    else
        local col = c.base == "cast" and Sign.cast or CL.Color(c.base)
        fill:SetVertexColor(col[1], col[2], col[3], 1)
    end
    -- The shield: the game shows or hides it from the same hidden yes or no.
    local s = c.shield
    s:SetShown(c.shielded and type(no) == "boolean")
    if s:IsShown() then s:SetAlphaFromBoolean(no, 1, 0) end
end

-- The spell's name, with the name of its target behind it when there is one. Both may be hidden
-- values: type() works on them, and the game formats them unread.
local function title(c, text, target)
    local aim = c.aim and type(target) ~= "nil"
    if aim and c.aimOwn then
        c.name:SetText(text)
        c.aimText:SetFormattedText("\194\187 %s", target)
    elseif aim then
        c.name:SetFormattedText("%s \194\187 %s", text, target)
    else
        c.name:SetText(text)
    end
    if not (aim and c.aimOwn) then c.aimText:SetText("") end
    M.Ink(c.aimText, C.text)
end

-- The target's text in the colour of its class. The class is hidden: the game makes the colour from
-- it and the text takes it unread.
local function classInk(c, u)
    local class = c.aimOwn and UnitSpellTargetClass(u)
    if type(class) ~= "string" then return end
    local ok, col = pcall(C_ClassColor.GetClassColor, class)
    if ok and col then pcall(c.aimText.SetVertexColorFromBoolean, c.aimText, true, col, col) end
end

-- The mark "aimed at you": v is the game's yes or no (it may be hidden), nil for no mark.
local function aimed(c, v)
    c.me:SetShown(c.aimMe and type(v) == "boolean")
    if c.me:IsShown() then c.me:SetAlphaFromBoolean(v, 1, 0) end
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
    if not name then
        if c.held then return end  -- an interrupted cast stays for a moment
        return M.CastHide(f)
    end
    c.held, c.live = nil, true
    c.cut:Hide()
    local d = channel and UnitChannelDuration and UnitChannelDuration(u) or (UnitCastingDuration and UnitCastingDuration(u))
    if d then
        local way = Enum.StatusBarTimerDirection
        c.bar:SetTimerDuration(d, Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate or 0,
            way and (channel and way.RemainingTime or way.ElapsedTime) or nil)
    end
    c.icon:SetTexture(picture)
    local aim = rawget(_G, "UnitSpellTargetName")
    title(c, text, c.aim and aim and aim(u) or nil)
    classInk(c, u)
    local me = c.aimMe and rawget(_G, "PlayerIsSpellTarget")
    local onMe = nil  -- a hidden yes or no must not pass through "and" or "or"
    if me then onMe = me(u) end
    aimed(c, onMe)
    -- The time left: Blizzard's own text binding writes it; made with the first cast of this plate.
    if not c.bound then
        c.bound = true
        ns.CastBarModule.Binding(c)
    end
    if c.binding and d then
        pcall(c.binding.SetDuration, c.binding, d)
        if type(c.binding.SetEnabled) == "function" then pcall(c.binding.SetEnabled, c.binding, true) end
    end
    c.base, c.locked, c.kick = channel and "channel" or "cast", notInterruptible, true
    paint(c)
    c:Show()
    M.ComboDodge(f)
end

-- An interrupted cast ---------------------------------------------------------------------------
-- The word "Interrupted" and who did it. who: a name (it may be hidden), class: the key of the class colours.
local function byte(v) return math.floor(v * 255 + 0.5) end
local function cutWord(c, who, class)
    local word = rawget(_G, "INTERRUPTED") or L("Unterbrochen")
    if type(who) ~= "string" or plain(who) and who == "" then return c.name:SetText(word) end
    local col = plain(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if col then who = ("|cff%02x%02x%02x%s|r"):format(byte(col.r), byte(col.g), byte(col.b), who) end
    local by = rawget(_G, "SPELL_INTERRUPTED_BY")
    c.name:SetFormattedText(type(by) == "string" and by or L("Unterbrochen von %s"), who)
end

-- The look of an interrupted cast: the bar full in the warning colour, no time, no signs.
local function cutLook(c)
    local col = CL.Color("failed")
    c.cut:SetVertexColor(col[1], col[2], col[3], 1)
    c.cut:Show()
    c.shield:Hide()
    c.me:Hide()
    c.aimText:SetText("")
    c.time:SetText("")
    if c.binding and type(c.binding.SetEnabled) == "function" then pcall(c.binding.SetEnabled, c.binding, false) end
end

local serial = 0  -- grows with every interrupted cast: a timer of an older one does nothing
local function cutEnd(f, id)
    if f.cast.held == id then M.CastHide(f) end
end

-- by: the GUID (the game's id of a unit) of who interrupted; it may be hidden, the game still names the unit.
local function cut(f, by, hold)
    local c = f.cast
    serial = serial + 1
    c.held, c.live = serial, false
    cutLook(c)
    local name, class = rawget(_G, "UnitNameFromGUID"), rawget(_G, "UnitClassFromGUID")
    local ok, who, got, _, file = false, nil, false, nil, nil
    if type(by) == "string" and name then ok, who = pcall(name, by) end
    if ok and class then got, _, file = pcall(class, by) end
    cutWord(c, ok and who or nil, got and file or nil)
    ns.Scheduler:After(hold, cutEnd, f, serial)  -- a timer of the game, nothing runs per frame
end

-- A cast event of the plate's unit. a4, a5: what the event carries after the spell's id.
function M.CastEvent(f, event, a4, a5)
    local c = f.cast
    local by = a4
    if event == "UNIT_SPELLCAST_EMPOWER_STOP" then by = a5 end
    -- A channel that ends tells who interrupted it; no one: it just ended.
    local stopped = event == "UNIT_SPELLCAST_INTERRUPTED"
        or (event == "UNIT_SPELLCAST_CHANNEL_STOP" or event == "UNIT_SPELLCAST_EMPOWER_STOP") and type(by) ~= "nil"
    local hold = M.Config().castHold
    if type(hold) ~= "number" then hold = 1 end
    if stopped and c.live and c.on and hold > 0 then return cut(f, by, hold) end
    M.CastUpdate(f)
end

-- The player's interrupt came off its cooldown or went on it: the running casts take their colour again.
local due = false
local function recolor()
    due = false
    for _, f in pairs(M.byUnit) do
        if f.cast.live then paint(f.cast) end
    end
end
local function cooled()
    if due then return end
    due = true
    ns.Scheduler:After(0, recolor)
end
function M.CastWatch()
    M.KickForget()
    if M.Config().castKick == false then return end
    ns.Events:Register("SPELL_UPDATE_COOLDOWN", M, cooled)
    ns.Events:Register("SPELLS_CHANGED", M, M.KickForget)
end

-- An invented cast for the picture in the settings: share 0 to 1 of the bar is filled. class: the key
-- of the target's class colour, me: the mark "aimed at you".
function M.CastSample(f, text, time, share, notInterruptible, target, class, me)
    local c = f.cast
    if not c.on or f.nameOnly then return M.CastHide(f) end
    c.held, c.live = nil, false
    c.cut:Hide()
    c.bar:SetMinMaxValues(0, 1)
    c.bar:SetValue(share)
    c.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    title(c, text, target)
    local col = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if col and c.aimOwn then c.aimText:SetTextColor(col.r, col.g, col.b, 1) end
    aimed(c, me)
    c.time:SetText(time)
    c.base, c.locked, c.kick = "cast", notInterruptible, false
    paint(c)
    c:Show()
end

-- An invented interrupted cast for the picture in the settings.
function M.CastSampleCut(f, who, class)
    local c = f.cast
    if not c.on or f.nameOnly then return M.CastHide(f) end
    c.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    cutLook(c)
    cutWord(c, who, class)
    c:Show()
end
