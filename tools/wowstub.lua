-- Minimal WoW client stub for headless tests. Frames record scripts, events and visibility.
local S = {}
_G.STUB = S
S.frames, S.inCombat = {}, false

local widget = {}
widget.__index = function(t, k)
    local m = rawget(widget, k)
    if m then return m end
    -- Every other widget method (CamelCase) is a no-op. Lowercase keys are addon fields and read as nil,
    -- like on a real frame.
    -- Names BoroUI gives its own methods are not engine methods: missing ones read as nil, as in the game.
    if type(k) == "string" and k:match("^%u") and not S.own[k] then return function() end end
end
S.own = {
    Active = true, ActiveCount = true, AdoptHeader = true, AdoptLate = true, After = true, Apply = true,
    ApplyChanged = true, ApplyElements = true, ApplyHidden = true, ApplyInset = true, ApplyModes = true,
    ApplyOutline = true, ApplyShadow = true, Arm = true, Arrange = true, At = true, Attach = true,
    Backup = true, Backups = true, Band = true, BlockerOf = true, ToBlocker = true, BarChoices = true, BarFile = true, BarPath = true,
    Box = true, Build = true, CellOf = true, CheckBox = true, Code = true, Commit = true, Config = true,
    Copy = true, CopyProfile = true, Count = true, DecodeProfile = true, Defaults = true, Defer = true,
    DeleteBackup = true, DeleteProfile = true, Disarm = true, DispelColorMap = true, Display = true,
    Draw = true, DropdownGroup = true, DuplicateProfile = true, DynHeight = true,
    EditBox = true, ElementScale = true, EndPick = true, Entries = true, EnumerateEntryFrames = true,
    Every = true, ExportProfile = true, Field = true, Fill = true, Filter = true, Fit = true, FitTo = true,
    FitWidth = true, Flags = true, Flush = true, FontChoices = true, FontObject = true, FontPath = true,
    Full = true, GoTo = true, Hairline = true, Heading = true, Hold = true, Holder = true,
    ImportProfile = true, Info = true, SetInk = true, InlineGroup = true, KeepTop = true, Later = true, Layout = true,
    Light = true, List = true, LoadOptions = true, MapShape = true, MergeIntoCurrent = true,
    MigrateProfile = true, MoveTo = true, New = true, NewModule = true, NewProfile = true, Next = true,
    OutlineChoices = true, Paint = true, Pending = true, Pick = true, PinTop = true, PixelLine = true,
    Place = true, Plate = true, PrintList = true, ProfileList = true, ProfileName = true, ProfileWith = true,
    Queue = true, QuietBoxes = true, QuietEvents = true, Ready = true, Reapply = true, Rebuild = true,
    Record = true, Redo = true, Redraw = true, Refresh = true, Refresh0 = true, RefreshPixelLines = true,
    Relayout = true, RenameProfile = true, Report = true, ReportPins = true, Reread = true, Reset = true,
    ResetAll = true, ResetOne = true, ResetRows = true, ResetToBlizzard = true, Resize = true,
    Resized = true, RestoreBackup = true, RevealObj = true, RevertToSnapshot = true, Scales = true,
    Scan = true, Scripts = true, Search = true, SectionAt = true, Site = true,
    SpecProfile = true, SpecWants = true, Sync = true, TabGroup = true, TakeSnapshot = true,
    Target = true, TextFontChoices = true, Tip = true, TipHead = true, TipLine = true,
    TreeGroup = true, Undo = true, Update = true, UseProfile = true, WithOptions = true,
}

function widget:SetScript(name, fn) self.scripts[name] = fn end
function widget:HookScript(name, fn) self.hooks[#self.hooks + 1] = { name, fn } end
function widget:GetScript(name) return self.scripts[name] end
function widget:RegisterEvent(e) self.events[e] = true end
function widget:RegisterUnitEvent(e, ...) self.events[e] = true; self.unitEvents[e] = { ... } end
function widget:UnregisterEvent(e) self.events[e] = nil end
function widget:UnregisterAllEvents() self.events = {} end
function widget:IsEventRegistered(e) return self.events[e] == true end
-- OnShow/OnHide fire on a change of state, scripts first, then hooks (as in the client).
local function fire(self, name)
    if self.scripts[name] then self.scripts[name](self) end
    for _, h in ipairs(self.hooks) do if h[1] == name then h[2](self) end end
end
function widget:Show()
    local was = self.shown
    self.shown = true
    if not was then
        fire(self, "OnShow")
        if S.headers and S.headers[1] then S.parentShown(self) end
    end
end
function widget:Hide()
    local was = self.shown
    self.shown = false
    if was then fire(self, "OnHide") end
end
function widget:IsVisible() return self.shown end
function widget:IsShown() return self.shown end
-- OnAttributeChanged fires on every SetAttribute, script first, then hooks (as in the client).
function widget:SetAttribute(k, v)
    self.attr[k] = v
    if self.scripts.OnAttributeChanged then self.scripts.OnAttributeChanged(self, k, v) end
    for _, h in ipairs(self.hooks) do if h[1] == "OnAttributeChanged" then h[2](self, k, v) end end
end
function widget:GetAttribute(k) return self.attr[k] end
function widget:GetFrameLevel() return self._frameLevel or 1 end
function widget:SetFrameLevel(l) self._frameLevel = l end
function widget:GetNumRegions() return 0 end
function widget:GetRegions() end
function widget:IsObjectType() return false end
-- A font string of the real client has no font until a template, SetFont or SetFontObject gives one;
-- SetText without one is an error ("Font not set"; an empty settings page, tested 02.12.2026).
function widget:CreateFontString(_, layer, template)
    local r = S.newWidget(); r.parent = self; r.layer = layer
    r.bareFontString = template == nil
    return r
end
function widget:CreateTexture(_, layer, _, sub)
    -- The engine allows sublevels -8..7 only (an error in the game, 01.12.2026).
    if sub ~= nil and (sub < -8 or sub > 7) then error("CreateTexture(): Sublevel must be between -8 and 7", 2) end
    local r = S.newWidget(); r.parent = self; r.layer = layer; return r
end
function widget:GetParent() return self.parent end
function widget:SetParent(p) self.parent = p end
function widget:SetText(t)
    if self.bareFontString and not self.font and not self.fontObject then
        error("FontString:SetText(): Font not set", 2)
    end
    -- EditBox:SetText is AllowedWhenUntainted: a secret from addon code raises in the client.
    if self.kind == "EditBox" and issecretvalue and issecretvalue(t) then error("EditBox:SetText with a secret value", 2) end
    self.text = t
end
function widget:GetText() return self.text end
function widget:SetTextColor(r, g, b, a) self.tc = { r, g, b, a } end
-- As in the client the font string then shows the formatted text (plain arguments; a secret one
-- cannot be formatted here, the arguments are kept for the tests).
function widget:SetFormattedText(f, ...)
    self.formatted = { f, ... }
    local ok, text = pcall(string.format, f, ...)
    if ok then self.text = text end
end
function widget:SetValue(v) self.value = v end
function widget:SetMinMaxValues(a, b) self.min, self.max = a, b end
function widget:SetReverseFill(v) self.reverse = v end
function widget:SetTexture(t) self.texture = t end
function widget:SetRotation(r) self.rotation = r end
function widget:SetJustifyH(j) self.justify = j end
function widget:SetAlpha(a) self.alpha = a end
function widget:SetTimerDuration(d, interp, dir) self.timer = { d, interp, dir } end
function widget:GetStatusBarTexture() self.fill = rawget(self, "fill") or S.newWidget(); return self.fill end
-- *FromBoolean accept secret booleans, like the client. Anything but a boolean is an error there.
local function checkBool(v) assert(type(v) == "boolean", "boolean expected, got " .. type(v)) end
function widget:SetAlphaFromBoolean(v, a, b) checkBool(v); self.alphaBool = { v, a, b } end
function widget:SetVertexColorFromBoolean(v, a, b) checkBool(v); assert(a and b); self.colorBool = { v, a, b } end
function widget:SetHideCountdownNumbers(h) self.hideNumbers = h end
function widget:ClearAllPoints() self.points = {} end
function widget:SetPoint(...) self.points = self.points or {}; self.points[#self.points + 1] = { ... } end
function widget:SetSize(w, h) self.w, self.h = w, h end
function widget:SetWidth(w) self.w = w end
function widget:SetHeight(h) self.h = h end
function widget:GetWidth() return self.w end
function widget:GetLeft() return self.left end
function widget:GetRight() return self.left and self.w and self.left + self.w end
function widget:GetBottom() return self.bottom end
function widget:GetTop() return self.bottom and self.h and self.bottom + self.h end
function widget:GetHeight() return self.h end
function widget:SetScale(s) self.scale = s end
function widget:GetScale() return self.scale or 1 end
-- A tooltip's line spacing: nil until set, as in the client.
function widget:SetCustomLineSpacing(n) self.lineSpacing = n end
function widget:GetCustomLineSpacing() return self.lineSpacing end
function widget:SetFrameStrata(st) self.strata = st end
function widget:GetFrameStrata() return self.strata or "MEDIUM" end
function widget:GetName() return self.name end
function widget:GetPoint() local p = self.points and self.points[1]; if p then return unpack(p) end end
function widget:GetNumPoints() return #(self.points or {}) end
function widget:SetShown(v) self.shown = v and true or false end
function widget:GetNumChildren() return select("#", self:GetChildren()) end
function widget:GetChildren() end
function widget:SetMaskTexture(t) self.mask = t end
function widget:CreateMaskTexture() local r = S.newWidget(); r.parent = self; return r end
function widget:AddMaskTexture(m) self.masks = self.masks or {}; self.masks[m] = true end
function widget:RemoveMaskTexture(m) if self.masks then self.masks[m] = nil end end
function widget:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
function widget:SetMovable(on) self.movable = on end
function widget:IsMovable() return rawget(self, "movable") == true end
function widget:StartMoving() self.moving = true end
function widget:StopMovingOrSizing() self.moving = false end
function widget:GetEffectiveScale() return self.effScale or 1 end
function widget:IsProtected() return self.protected == true end
function widget:SetAlpha(a) self.alpha = a end
function widget:GetAlpha() return self.alpha or 1 end
function widget:IsMouseOver() return self.mouseOver == true end
function widget:SetFont(font, size, flags) self.font = { font, size, flags } end
function widget:GetFont() local f = rawget(self, "font") if f then return f[1], f[2], f[3] end end
function widget:SetShadowOffset(x, y) self.shadow = { x, y } end
function widget:SetShadowColor(r, g, b, a) self.shadowColor = { r, g, b, a } end
function widget:SetSpriteSheetCell(cell) self.cell = cell end
function widget:SetCooldown(start, dur) self.cd = { start, dur } end
function widget:Clear() self.cd = nil end
function widget:SetSwipeTexture(t, r, g, b, a) self.swipeTexture, self.swipe = t, { r, g, b, a } end
function widget:SetSwipeColor(r, g, b, a) self.swipe = { r, g, b, a } end
function widget:SetAtlas(a) self.atlas = a end
function widget:GetAtlas() return self.atlas end
function widget:SetTexCoord(...) self.texCoord = { ... } end
function widget:SetBlendMode(m) self.blend = m end
function widget:SetStatusBarTexture(t) self.barTexture = t end
function widget:SetGradient(dir, from, to) self.gradient = { dir, from, to } end
function widget:SetTextureSliceMargins(l, t, r, b) self.slice = { l, t, r, b } end
function widget:SetFontObject(o) self.fontObject = o end
function widget:SetStatusBarDesaturated(v) self.desaturated = v end
function widget:SetStatusBarColor(r, g, b, a) self.color = { r, g, b, a } end
function widget:SetVertexColor(r, g, b, a) self.vcolor = { r, g, b, a } end
function widget:GetParent() return self.parent end
function widget:SetParent(p) self.parent = p end
function widget:CreateAnimationGroup()
    local g = S.newWidget()
    g.parent = self
    return g
end
function widget:CreateAnimation(kind)
    local a = S.newWidget()
    a.kind = kind
    function a:SetDegrees(d) self.degrees = d end
    function a:SetDuration(d) self.duration = d end
    self.anim = a
    return a
end
function widget:EnableMouseWheel(v) self.wheel = v and true or false end
function widget:EnableMouse(v)
    self._mouse = v and true or false
    self._mouseClick = self._mouse
end
function widget:SetMouseClickEnabled(v) self._mouseClick = v and true or false end
function widget:IsMouseEnabled() return self._mouse ~= false end
function widget:IsMouseWheelEnabled() return self.wheel == true end
-- Measured text (nil like an unloaded font unless a test sets S.stringWidth / S.stringHeight).
function widget:GetStringWidth() if S.stringWidth then return S.stringWidth(self) end end
widget.GetUnboundedStringWidth = widget.GetStringWidth
function widget:GetStringHeight() if S.stringHeight then return S.stringHeight(self) end end
function widget:GetLineHeight() if S.lineHeight then return S.lineHeight(self) end end
function widget:Play() self.playing = true end
function widget:Stop() self.playing = false end
function widget:IsPlaying() return self.playing == true end

function S.newWidget()
    return setmetatable({ scripts = {}, hooks = {}, events = {}, unitEvents = {}, attr = {}, shown = true, unitWatch = false }, widget)
end

function CreateFrame(kind, name, parent, template)
    local f = S.newWidget()
    f.kind, f.name, f.parent, f.template = kind, name, parent, template
    S.frames[#S.frames + 1] = f
    if name then _G[name] = f end
    if kind == "AuraContainer" then S.initAuraContainer(f) end
    if template == "SecureGroupHeaderTemplate" then S.initGroupHeader(f) end
    return f
end

-- Secure group header (Blizzard's SecureGroupHeaders.lua), reduced to what the raid frames need
-- (02.12.2026): children made from the template name, the unit attribute per child from S.roster
-- ({ unit =, group = } per raid member; empty = no raid), groupFilter, startingIndex, shown and
-- hidden children. Header and children are protected: an addon call that the client blocks in
-- combat raises here; the header's own (secure) work goes through the plain widget methods.
S.roster = {}
function GetNumGroupMembers() return #S.roster end
local GUARDED = { "SetAttribute", "SetSize", "SetWidth", "SetHeight", "SetPoint", "ClearAllPoints", "Show", "Hide",
    "SetShown", "SetScale", "SetParent" }
local function protect(f)
    f.protected = true
    for _, m in ipairs(GUARDED) do
        f[m] = function(self, ...)
            if S.inCombat then error("ADDON_ACTION_BLOCKED: " .. m .. " on a protected frame in combat", 2) end
            return widget[m](self, ...)
        end
    end
end
S.protect = protect  -- tests: a secure button of a module, guarded like in the client

-- Secure handler frames (SecureHandlerClickTemplate and relatives): frame references, and
-- S.secure(frame, "_onclick") runs a snippet the way the client's secure code does: Show and Hide
-- are not blocked in combat, and a shown or hidden frame runs its own _onshow / _onhide.
function widget:SetFrameRef(label, f) self:SetAttribute("frameref-" .. label, f) end
local function handle(f)
    return setmetatable({}, { __index = function(_, k)
        if k == "GetFrameRef" then return function(_, label) return handle(f.attr["frameref-" .. label]) end end
        if k == "SetBindingClick" then
            return function(_, _, key, name) f.bindings = f.bindings or {}; f.bindings[key] = name end
        end
        if k == "ClearBindings" then return function() f.bindings = {} end end
        if k == "Show" or k == "Hide" then
            return function()
                local was = f.shown
                widget[k](f)
                local snippet = f.attr[k == "Show" and "_onshow" or "_onhide"]
                if snippet and was ~= f.shown then S.secure(f, k == "Show" and "_onshow" or "_onhide") end
            end
        end
        return function(_, ...) return widget[k](f, ...) end
    end })
end
function S.secure(f, attr, ...)
    return assert(loadstring("local self = ...\n" .. f.attr[attr]))(handle(f), ...)
end
function SetRaidTargetIconTexture(t, i) t.raidIcon = i end
function HasLFGRestrictions() return false end
function UnitInBattleground() return nil end
function InitiateRolePoll() end
C_PartyInfo = { DoReadyCheck = function() end, DoCountdown = function() end, ConvertToRaid = function() end,
    ConvertToParty = function() end }

-- Visible like in the client: shown, and every parent shown too.
local function reallyVisible(f)
    while f do
        if f.shown == false then return false end
        f = f.parent
    end
    return true
end
-- Opposite point and the signs of the offsets, per anchor point of the header.
local OPPOSITE = { TOP = { "BOTTOM", 0, -1 }, BOTTOM = { "TOP", 0, 1 }, LEFT = { "RIGHT", 1, 0 }, RIGHT = { "LEFT", -1, 0 } }

-- One pass of the header, as SecureGroupHeader_Update does it (23.12.2026): units by the roster,
-- enough children (at least one; a negative startingIndex asks for more), shown ones chained from
-- the header's point, the rest hidden without points and without a unit, then the header's own
-- size (0.1 along its axis without units). It runs on show, on a header attribute and on a roster
-- event, each only while the header and all its parents are shown.
function S.headerUpdate(h)
    local units, filter = {}, h.attr.groupFilter
    if #S.roster > 0 and h.attr.showRaid then
        for _, m in ipairs(S.roster) do
            if not filter or ("," .. filter .. ","):find("," .. m.group .. ",", 1, true) then units[#units + 1] = m.unit end
        end
    end
    local point = h.attr.point or "TOP"
    local opposite, sx, sy = unpack(OPPOSITE[point])
    local mx, my = math.abs(sx), math.abs(sy)
    local xOff, yOff = h.attr.xOffset or 0, h.attr.yOffset or 0
    local start = h.attr.startingIndex or 1
    local shown, per = #units - (start - 1), h.attr.unitsPerColumn
    if not (per and shown > per) then per = shown end
    local finish = math.min((start - 1) + per, #units)  -- one column (maxColumns 1)
    shown = finish - (start - 1)
    local need = math.max(1, shown)
    if not h.attr["child" .. need] then
        for i = 1, need do
            if not h.attr["child" .. i] then
                local c = CreateFrame(h.attr.templateType or "Button", h.name and (h.name .. "UnitButton" .. i), h, h.attr.template)
                protect(c)
                h[i] = c
                -- The restricted snippet is not run; a CallMethod in it reaches the header's method.
                local code = h.attr.initialConfigFunction
                local method = type(code) == "string" and code:match('CallMethod%("([%w_]+)"')
                if method and h[method] then h[method](h, c.name) end
                h.attr["child" .. i] = c
            end
        end
    end
    local n, last = 0, h
    for i = start, finish do
        n = n + 1
        local c = h.attr["child" .. n]
        if n == 1 then
            widget.SetPoint(c, point, h, point, 0, 0)
        else
            widget.SetPoint(c, point, last, opposite, mx * xOff, my * yOff)
        end
        widget.SetAttribute(c, "unit", units[i])
        widget.Show(c)
        last = c
    end
    n = n + 1
    while h.attr["child" .. n] do
        local c = h.attr["child" .. n]
        widget.Hide(c)
        widget.ClearAllPoints(c)
        widget.SetAttribute(c, "unit", nil)
        n = n + 1
    end
    local c1 = h.attr.child1
    local cw, ch = c1.w or 0, c1.h or 0
    if shown > 0 then
        widget.SetSize(h, mx * (per - 1) * cw + (per - 1) * xOff * sx + cw, my * (per - 1) * ch + (per - 1) * yOff * sy + ch)
    else
        widget.SetSize(h, math.max(my * cw, 0.1), math.max(mx * ch, 0.1))
    end
    h.updates = (h.updates or 0) + 1
end
S.headers = {}
function S.initGroupHeader(h)
    protect(h)
    S.headers[#S.headers + 1] = h
    h:RegisterEvent("GROUP_ROSTER_UPDATE")
    h:RegisterEvent("UNIT_NAME_UPDATE")
    h:SetScript("OnEvent", function(self) if reallyVisible(self) then S.headerUpdate(self) end end)
    local set, show = h.SetAttribute, h.Show
    function h:SetAttribute(k, v)
        set(self, k, v)
        if reallyVisible(self) then S.headerUpdate(self) end
    end
    function h:Show()
        local was = self.shown
        show(self)
        if not was and reallyVisible(self) then S.headerUpdate(self) end
    end
end
-- A parent shown again: its shown headers become visible and run their pass (OnShow in the client).
function S.parentShown(f)
    for _, h in ipairs(S.headers) do
        if h ~= f and h.shown and S.isDescendant(h, f) and reallyVisible(h) then S.headerUpdate(h) end
    end
end

function S.isDescendant(obj, owner)
    local p = obj.parent
    while p do
        if p == owner then return true end
        p = p.parent
    end
    return false
end

-- AuraContainer / AuraButton (12.1): the engine owns aura data. The stub records the
-- configuration and enforces Blizzard's rule that display regions descend from the button.
local auraButton = setmetatable({}, { __index = widget })
-- S.auraLock (set by a test): like the client, a button the container has built refuses every call
-- of an addon while auras are secret (here: in a fight, or S.aurasSecret). Off, buttons stay open.
auraButton.__index = function(t, k)
    if S.auraLock and rawget(t, "sealed") and (S.inCombat or S.aurasSecret) then
        return function() error("Attempt to access forbidden object from code tainted by an AddOn", 2) end
    end
    return rawget(auraButton, k) or widget.__index(t, k)
end
local function adopt(slot)
    return function(self, region, options)
        assert(S.isDescendant(region, self), slot .. ": region must descend from the aura button")
        self.display[slot] = region
        self.displayOptions[slot] = options
    end
end
auraButton.SetIcon = adopt("icon")
auraButton.SetDurationCooldown = adopt("cooldown")
auraButton.SetDurationText = adopt("durationText")
auraButton.SetDurationBar = adopt("durationBar")
auraButton.SetSpellName = adopt("spellName")
auraButton.SetApplicationCount = adopt("count")
auraButton.AddDispelTypeTexture = adopt("dispel")
function auraButton:RemoveDispelTypeTexture(t) if self.display.dispel == t then self.display.dispel, self.displayOptions.dispel = nil, nil end end
function auraButton:ClearDispelTypeTextures() self.display.dispel, self.displayOptions.dispel = nil, nil end
function auraButton:ClearDurationText() self.display.durationText = nil end
function auraButton:ClearApplicationCount() self.display.count = nil end
function auraButton:ClearDurationCooldown() self.display.cooldown = nil end
function auraButton:SetSize(w, h) self.w, self.h = w, h end

-- What the engine does when an aura is assigned while auras are secret.
function S.assignSecretAura(button)
    local d = button.display
    if d.cooldown then d.cooldown:SetCooldownFromDurationObject(S.secret("auraDuration")) end
    if d.durationText then d.durationText:SetText(S.secret("auraRemaining")) end
    if d.count then d.count:SetText(S.secret("auraCount")) end
end

local container = {}
function container:SetUnit(u) self.unit = u end
function container:SetEnabled(e) self.enabled = e end
function container:UpdateAllAuras() self.fullUpdates = self.fullUpdates + 1 end
function container:SetAuraGroupCandidateFilters(key, f) self.groups[key].options.candidateFilters = f end
function container:SetAuraGroupLayout(key, l) self.groups[key].options.layout = l end
function container:SetAuraGroupFilterString(key, f) self.groups[key].filter = f end
function container:SetAuraGroupMaxFrameCount(key, n) self.groups[key].options.maxFrameCount = n end
function container:SetAuraGroupSortMethod(key, m, d)
    -- As the game: both must be valid, the direction is not optional here.
    assert(d == 0 or d == 1, "sortDirection must be a valid AuraContainerSortDirection.")
    self.groups[key].options.sortMethod, self.groups[key].options.sortDirection = m, d
end
function container:SetAuraGroupEnabled(key, on) self.groups[key].enabled = on end
function container:SetFlowLayoutAnchorPoint(p) self.flowAnchor = p end
function container:SetFlowLayoutGrowthDirection(h, v) self.growth = { h, v } end
function container:SetFlowLayoutMaximumLineSize(n) self.maxLine = n end
function container:AddAuraGroup(key, filter, options)
    assert(type(key) == "string" and key ~= "" and not self.groups[key], "bad group key")
    assert(type(filter) == "string" and filter ~= "", "bad filter")
    assert(options.sortMethod ~= nil, "sortMethod must be a valid AuraContainerSortMethod")
    local group = { filter = filter, options = options, buttons = {} }
    for i = 1, 10 do  -- first batch, like CustomAuraContainerConstants.FrameCreationBatchSize
        local b = setmetatable(S.newWidget(), auraButton)
        b.kind, b.parent, b.display, b.displayOptions = "AuraButton", self, {}, {}
        if options.initializeFrame then options.initializeFrame(b) end
        b.sealed = true  -- the client restricts a button right after this callback
        group.buttons[i] = b
    end
    self.groups[key] = group
    self.groupOrder[#self.groupOrder + 1] = key
end

-- A slot: one button, built at once and returned.
function container:AddAuraSlot(key, filter, options)
    assert(type(key) == "string" and key ~= "" and not self.slots[key], "bad slot key")
    assert(type(filter) == "string" and filter ~= "", "bad filter")
    assert(options.maxFrameCount == nil and options.layout == nil, "a slot has no layout")
    local b = setmetatable(S.newWidget(), auraButton)
    b.kind, b.parent, b.display, b.displayOptions = "AuraButton", self, {}, {}
    if options.initializeFrame then options.initializeFrame(b) end
    self.slots[key] = { filter = filter, options = options, button = b }
    return b
end
function container:SetAuraSlotFilterString(key, f) self.slots[key].filter = f end
function container:SetAuraSlotCandidateFilters(key, f) self.slots[key].options.candidateFilters = f end

function S.initAuraContainer(f)
    f.slots = {}
    f.groups, f.groupOrder, f.fullUpdates = {}, {}, 0
    for k, v in pairs(container) do f[k] = v end
end

-- Deliver a global event the way the client would.
function S.fire(event, ...)
    for _, f in ipairs(S.frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

-- A unit event the way the client delivers it: only to frames that registered it for this unit
-- (RegisterUnitEvent) or for every unit.
function S.fireUnit(event, unit, ...)
    for _, f in ipairs(S.frames) do
        local units = f.unitEvents and f.unitEvents[event]
        local hit = not units
        for _, u in ipairs(units or {}) do hit = hit or u == unit end
        if hit and f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, unit, ...) end
    end
end

-- Callback events (MINIMAP_PING and others marked CallbackEvent): the global RegisterEventCallback;
-- the callback gets the owner (nil) and the payload.
S.eventCallbacks = {}
function RegisterEventCallback(event, fn)
    S.eventCallbacks[event] = S.eventCallbacks[event] or {}
    table.insert(S.eventCallbacks[event], fn)
    return true
end
function S.fireCallback(event, ...)
    for _, fn in ipairs(S.eventCallbacks[event] or {}) do fn(nil, ...) end
end
-- A unit compared with another: plain tokens only (a secret token raises, as in the client).
function UnitIsUnit(a, b)
    assert(not issecretvalue(a) and not issecretvalue(b), "UnitIsUnit with a secret token")
    return a == b
end

-- One engine frame of OnUpdate on every visible frame that has the script.
function S.update(elapsed)
    for _, f in ipairs(S.frames) do
        if f.shown and f.scripts.OnUpdate then f.scripts.OnUpdate(f, elapsed) end
    end
end

-- A secret value: any Lua operation on it raises, like the real thing.
local secretMT = {}
local function boom() error("attempt to use a secret value", 2) end
secretMT.__add, secretMT.__sub, secretMT.__mul, secretMT.__div = boom, boom, boom, boom
secretMT.__lt, secretMT.__le, secretMT.__concat, secretMT.__len, secretMT.__unm = boom, boom, boom, boom, boom
secretMT.__index = boom
-- realType: what type() reports for the secret in the client (default "number").
function S.secret(label, realType) return setmetatable({ __label = label, __type = realType }, secretMT) end
function issecretvalue(v) return getmetatable(v) == secretMT end
-- string.format with a secret argument is allowed in the client; the result stays secret.
local rawformat = string.format
string.format = function(fmt, ...)
    for i = 1, select("#", ...) do
        if getmetatable((select(i, ...))) == secretMT then return S.secret("formatted", "string") end
    end
    return rawformat(fmt, ...)
end
-- type() on a secret returns the real type in the client.
local rawtype = type
function type(v)
    if getmetatable(v) == secretMT then return rawget(v, "__type") or "number" end
    return rawtype(v)
end

UIParent = CreateFrame("Frame", "UIParent")
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
BackdropTemplateMixin = {}
function Mixin(t, ...) for _, m in ipairs({ ... }) do for k, v in pairs(m) do t[k] = v end end return t end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function strsplit(sep, s) local out = {} for p in (s .. sep):gmatch("(.-)" .. sep) do out[#out + 1] = p end return unpack(out) end
function InCombatLockdown() return S.inCombat end
function GetRealmName() return "Realm" end
function ReloadUI() S.reloaded = true end
time, date = os.time, os.date
function IsInRaid() return S.inRaid and true or false end
function IsInGroup() return S.inGroup and true or false end
function debugprofilestop() return os.clock() * 1000 end
-- Own field: the addon keeps its watched unit in f.watched.
function RegisterUnitWatch(f) f.unitWatch = true end
function RegisterStateDriver(f, state, cond) f.stateDriver = { state, cond } end
function SetPortraitTexture(texture, unit) texture.portrait = unit end
SlashCmdList = {}
function CreateFont(name)
    local f = S.newWidget()
    function f:SetTextColor(r, g, b, a) self.tc = { r, g, b, a } end
    function f:CopyFontObject(src) self.copied = src end
    if name then _G[name] = f end
    return f
end
S.cvars = { useUiScale = "0", uiscale = "1" }
function GetCVar(k) return S.cvars[k] end
function SetCVar(k, v) S.cvars[k] = tostring(v) end
S.screenHeight = 1440
function GetPhysicalScreenSize() return 2560, S.screenHeight end
function IsShiftKeyDown() return S.shift == true end
function IsControlKeyDown() return false end
function IsAltKeyDown() return S.alt == true end
S.cursor = { 0, 0 }
function GetCursorPosition() return S.cursor[1], S.cursor[2] end
S.xp = { cur = 450, max = 1000, rested = 200, level = 12, capped = false }
function UnitXP() return S.xp.cur end
function UnitXPMax() return S.xp.max end
function GetXPExhaustion() return S.xp.rested end
function UnitLevel() return S.xp.level end
function UnitCanAttack() return S.canAttack or false end
function UnitThreatSituation(who, mob) return S.threat end
function GetThreatStatusColor(s) return 1, 0.5 / s, 0 end
function IsXPUserDisabled() return false end
GameRulesUtil = { IsPlayerAtEffectiveMaxLevel = function() return S.xp.capped end }
function BreakUpLargeNumbers(n) return tostring(n) end
-- Post-hook like the client: original runs first, its results are returned unchanged.
function hooksecurefunc(t, k, fn)
    if type(t) == "string" then t, k, fn = _G, t, k end
    local orig = t[k]
    t[k] = function(...)
        local r = { orig(...) }
        fn(...)
        return unpack(r)
    end
end
S.timers = {}
C_Timer = {
    After = function(sec, fn) S.timers[#S.timers + 1] = { sec, fn } end,
    NewTimer = function(sec, fn)
        local t = { sec, fn }
        function t:Cancel() self.cancelled = true end
        S.timers[#S.timers + 1] = t
        return t
    end,
}
-- Runs every pending timer once. With zeroOnly, only zero-delay ones (layout passes).
function S.runTimers(zeroOnly)
    local list = S.timers
    S.timers = {}
    for _, t in ipairs(list) do
        if t.cancelled then -- dropped
        elseif zeroOnly and t[1] ~= 0 then S.timers[#S.timers + 1] = t
        else t[2]() end
    end
end
-- Addons that load on demand: S.demand[name] = { dir = folder, disabled = bool, loaded = bool }.
-- LoadAddOn runs the files of the folder's TOC with a namespace table of their own, as the game does.
S.demand = {}
C_AddOns = {
    GetAddOnMetadata = function() return "0.0.0" end,
    IsAddOnLoaded = function(n)
        if S.demand[n] and S.demand[n].loaded then return true, true end
        return S.loaded and S.loaded[n] or false
    end,
    LoadAddOn = function(n)
        local a = S.demand[n]
        if not a then return false, "MISSING" end
        if a.loaded then return true end
        if a.disabled then return false, "DISABLED" end
        a.loaded, a.loads = true, (a.loads or 0) + 1
        local addonTable = {}
        for line in io.lines(a.dir .. "/" .. n .. ".toc") do
            if line:match("%.lua%s*$") then
                assert(loadfile(a.dir .. "/" .. line:gsub("\\", "/"):gsub("%s+$", "")))(n, addonTable)
            end
        end
        S.fire("ADDON_LOADED", n)
        return true
    end,
}

-- Unit API: every combat value is secret, like in an instance fight.
RAID_CLASS_COLORS = { WARRIOR = { r = .78, g = .61, b = .43 } }
CLASS_ICON_TCOORDS = { PRIEST = { 0.49609375, 0.7421875, 0.25, 0.5 } }
FACTION_BAR_COLORS = { [4] = { r = 1, g = 1, b = 0 } }
PowerBarColor = { MANA = { r = 0, g = 0, b = 1 } }
CurveConstants = { ScaleTo100 = {} }
Enum = { StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
    StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
    CustomAuraButtonDispelTypeTextureStyle = { Border = 0, BorderWithIcon = 1, Icon = 2, PreserveAsset = 3, CustomAsset = 4 },
    CustomAuraButtonDispelTypeStealableFilter = { Stealable = 0, NotStealable = 1 },
    EncounterTimelineViewType = { None = 0, Timeline = 1, Bars = 2 },
    EncounterTimelineEventState = { Active = 0, Paused = 1, Finished = 2, Canceled = 3 },
    EncounterTimelineEventSource = { Encounter = 0, Script = 1, EditMode = 2 },
    EncounterEventSeverity = { Low = 0, Medium = 1, High = 2 },
    SecondsFormatterAbbreviation = { None = 0, Truncate = 1, OneLetter = 2 },
    SecondsFormatterInterval = { Seconds = 0, Minutes = 1, Hours = 2, Days = 3 },
    PowerType = { Mana = 0, Energy = 3, ComboPoints = 4, Runes = 5, SoulShards = 7, HolyPower = 9, Chi = 12,
        ArcaneCharges = 16, Essence = 19 } }
function CreateColor(r, g, b, a)
    local c = { r = r, g = g, b = b, a = a }
    function c:SetRGBA(r2, g2, b2, a2) self.r, self.g, self.b, self.a = r2, g2, b2, a2 end
    function c:GetRGBA() return self.r, self.g, self.b, self.a end
    return c
end
FAILED, INTERRUPTED = "Failed", "Interrupted"
AuraContainerSortMethod = { Default = 0, BigDefensive = 1, UnitFrameDebuff = 2, ImportantOnly = 3, Expiration = 4,
    ExpirationOnly = 5, Name = 6, NameOnly = 7, AuraInstanceIDOnly = 8 }
AuraContainerSortDirection = { Normal = 0, Reverse = 1 }
AnchorUtil = { FlowDirection = { Left = -1, Right = 1, Up = 1, Down = -1 } }
Constants = { EncounterTimelineIconMasks = { EncounterTimelineRoleIcons = 896, EncounterTimelineOtherIcons = 127 } }
C_StringUtil = {
    CreateAbbreviatedNumberFormatter = function()
        return { FormatNumber = function(_, v) assert(issecretvalue(v) or type(v) == "number"); return "1.2M" end }
    end,
    CreateSecondsFormatter = function() return S.newWidget() end,
    CreateNumericRuleFormatter = function()
        return { SetBreakpoints = function(self, list) self.breakpoints = list end }
    end,
}
C_DurationUtil = {
    CreateDuration = function()
        return { SetTimeFromStart = function(self, start, dur) self.start, self.dur = start, dur end }
    end,
    CreateDurationTextBinding = function()
    local b = S.newWidget()
    function b:SetDuration(d) self.duration = d end
    function b:SetEnabled(on) self.enabled = on end
    function b:SetToDefaults() self.duration, self.enabled = nil, false end
    return b
end }
function UnitHealth() return S.secret("hp") end
function UnitHealthMax() return S.secret("maxhp") end
function UnitPower(_, ptype) if ptype and S.plainPower then return S.plainPower end return S.secret("pow") end
function UnitPowerMax(_, ptype) if ptype and S.plainMax then return S.plainMax end return S.secret("maxpow") end
function UnitGetTotalAbsorbs() return S.secret("absorb") end
function UnitIsPlayer() return S.secret("isplayer") end
function UnitClass(unit)
    if unit == "player" and S.class then return S.class, S.class end
    return "Warrior", S.secret("class")
end
function UnitReaction() return S.secret("reaction") end
function UnitPowerType() return S.powerType or 0, S.secret("powertoken") end
function UnitHealthPercent(_, _, curve)
    if curve and curve.points then return curve.points[#curve.points][2] end  -- a colour curve of a test: its colour
    return 73.4
end
function UnitHealthMissing() return S.secret("missing") end
function UnitPowerPercent() return 42 end
function AbbreviateNumbers(v) assert(issecretvalue(v) or type(v) == "number"); return "1.2M" end
function UnitName(unit) if unit == "player" then return "Tester" end return S.secret("name") end
function UnitPVPName(unit) return UnitName(unit) end

-- Casts. S.casts[unit] = { kind = "cast" | "channel" | "empower", castBarID = n }.
-- Name, icon, notInterruptible and the duration are secret, like an enemy cast in an instance.
S.casts = {}
local function castOf(unit, kind)
    local c = S.casts[unit]
    if c and (c.kind == kind or (kind == "channel" and c.kind == "empower")) then return c end
end
local function duration(label) return S.secret(label, "userdata") end
function UnitCastingInfo(unit)
    local c = castOf(unit, "cast")
    if not c then return nil end
    return S.secret("castname", "string"), S.secret("castdisplay", "string"), S.secret("casticon"),
        S.secret("start"), S.secret("end"), false, S.secret("castguid", "string"),
        S.secret("notint", "boolean"), S.secret("spellid"), c.castBarID, 0
end
function UnitChannelInfo(unit)
    local c = castOf(unit, "channel")
    if not c then return nil end
    return S.secret("channame", "string"), S.secret("chandisplay", "string"), S.secret("chanicon"),
        S.secret("start"), S.secret("end"), false, S.secret("notint", "boolean"), S.secret("spellid"),
        c.kind == "empower", c.kind == "empower" and 3 or 0, c.castBarID
end
function UnitCastingDuration(unit) if castOf(unit, "cast") then return duration("castdur") end end
function UnitChannelDuration(unit) if castOf(unit, "channel") then return duration("chandur") end end
function UnitEmpoweredChannelDuration(unit, includeHold)
    assert(includeHold == true)
    if castOf(unit, "channel") then return duration("empdur") end
end
PlayerCastingBarFrame = CreateFrame("StatusBar", "PlayerCastingBarFrame")
PlayerCastingBarFrame.unit = "player"
PlayerCastingBarFrame:RegisterEvent("UNIT_SPELLCAST_START")  -- Blizzard's bar listens for casts
function PlayerCastingBarFrame:SetUnit(unit) self.unit = unit end
PlayerCastingBarFrame.HoldFadeOutAnim = PlayerCastingBarFrame:CreateAnimationGroup()
-- Frame extras (V04). Identity-restricted flags and incoming heals are secret, like on an instance map.
function UnitGetIncomingHeals() return S.secret("incheal") end
function GetRaidTargetIndex() if S.raidIndex ~= nil then return S.raidIndex or nil end return S.secret("raidindex") end
function UnitGroupRolesAssigned() return S.secret("role") end
function UnitIsGroupLeader() return S.secret("leader", "boolean") end
function UnitIsGroupAssistant() if S.assist ~= nil then return S.assist end return S.secret("assist", "boolean") end
function UnitIsPVP() if S.pvp ~= nil then return S.pvp end return S.secret("pvp", "boolean") end
function UnitIsPVPFreeForAll() if S.ffa ~= nil then return S.ffa end return S.secret("ffa") end
function UnitInOtherParty() return S.otherParty or false end
function UnitFactionGroup() return "Horde", "Horde" end
function GetUnitPowerBarInfo(unit) return S.altBar and S.altBar[unit] or nil end
function UnitIsAFK() return S.afk or false end
function UnitIsDND() return S.dnd or false end
function UnitIsUnconscious() return S.unconscious or false end
function UnitHasVehicleUI(unit) return unit == "player" and S.vehicle or false end
function UnitIsDeadOrGhost() if S.dead == "secret" then return S.secret("dead") end return S.dead or false end
function UnitIsConnected() return S.online ~= false end
function UnitEffectiveLevel(unit)
    if unit == "player" then return 80 end
    if S.level then return S.level end
    return S.secret("level")
end
function UnitClassification() return "elite" end
function UnitPartialPower() if S.partial then return S.partial end return S.secret("partial") end
function UnitPowerDisplayMod() return 10 end
function GetRuneCooldown() return S.secret("runestart"), S.secret("runedur"), S.secret("runeready") end
C_SpecializationInfo = { GetSpecialization = function() return S.spec or 1 end }
UnitFrameUtil = {
    GetUnitRoleIconDisplayInfo = function(_, options)
        assert(options.displayRoleIcon)
        return { roleIconTexture = S.secret("roletex"), showRoleIcon = S.secret("showrole", "boolean"), iconWidth = S.secret("w") }
    end,
    UpdateUnitPvPIndicator = function(elements) S.pvpUpdated = elements.pvpIcon end,
}
-- Encounter timeline: a tiny event store. Display fields are secret, like in a boss fight.
local TLS = Enum.EncounterTimelineEventState
S.tl = { events = {}, view = Enum.EncounterTimelineViewType.Bars, iconCalls = 0, nextEditID = 900 }
EncounterTimeline = CreateFrame("Frame", "EncounterTimeline")

local function tlInfo(e)
    return {
        id = e.id, source = e.source, duration = e.duration, maxQueueDuration = 0,
        spellName = S.secret("spellName"), spellID = S.secret("spellID"), iconFileID = S.secret("iconFileID"),
        icons = S.secret("icons"), severity = S.secret("severity"), isApproximate = S.secret("isApproximate"),
    }
end

-- Adds an event with `remaining` seconds left and fires ENCOUNTER_TIMELINE_EVENT_ADDED.
function S.tlAdd(id, remaining, source)
    local e = { id = id, remaining = remaining, duration = remaining + 5, state = TLS.Active,
        source = source or Enum.EncounterTimelineEventSource.Encounter, timer = { durationObject = id } }
    S.tl.events[id] = e
    S.fire("ENCOUNTER_TIMELINE_EVENT_ADDED", tlInfo(e))
end

function S.tlState(id, state)
    S.tl.events[id].state = state
    S.fire("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", id)
end

function S.tlRemove(id)
    S.tl.events[id] = nil
    S.fire("ENCOUNTER_TIMELINE_EVENT_REMOVED", id)
end

local function valid(id) return S.tl.events[id] end

C_EncounterTimeline = {
    GetViewType = function() return S.tl.view end,
    SetViewType = function(v)
        assert(type(v) == "number", "view type must be a plain number")
        local old = S.tl.view
        S.tl.view = v
        S.fire("ENCOUNTER_TIMELINE_VIEW_DEACTIVATED", old)
        S.fire("ENCOUNTER_TIMELINE_VIEW_ACTIVATED", v)
    end,
    GetEventList = function()
        local out = {}
        for id in pairs(S.tl.events) do out[#out + 1] = id end
        return out
    end,
    GetSortedEventList = function(max, _, excludeTerminal)
        local out = {}
        for id, e in pairs(S.tl.events) do
            local terminal = e.state == TLS.Finished or e.state == TLS.Canceled
            if not (terminal and excludeTerminal ~= false) then out[#out + 1] = id end
        end
        table.sort(out, function(a, b) return S.tl.events[a].remaining < S.tl.events[b].remaining end)
        for i = #out, (max or #out) + 1, -1 do out[i] = nil end
        return out
    end,
    GetEventInfo = function(id) local e = valid(id) return e and tlInfo(e) end,
    GetEventState = function(id) local e = valid(id) return e and e.state end,
    IsEventBlocked = function(id) local e = valid(id) return e and e.blocked or false end,
    GetEventTimer = function(id) local e = valid(id) return e and e.timer end,
    GetEventColor = function(id)
        if not valid(id) then return end
        return { GetRGB = function() return S.secret("r"), S.secret("g"), S.secret("b") end }
    end,
    SetEventIconTextures = function(id, mask, textures)
        assert(valid(id) and type(mask) == "number" and #textures == 2)
        S.tl.iconCalls = S.tl.iconCalls + 1
    end,
    AddEditModeEvents = function()
        for i = 1, 3 do
            S.tl.nextEditID = S.tl.nextEditID + 1
            S.tlAdd(S.tl.nextEditID, i * 4, Enum.EncounterTimelineEventSource.EditMode)
        end
        return 20
    end,
    CancelEditModeEvents = function()
        local ids = {}
        for id, e in pairs(S.tl.events) do
            if e.source == Enum.EncounterTimelineEventSource.EditMode then ids[#ids + 1] = id end
        end
        for _, id in ipairs(ids) do S.tlRemove(id) end
    end,
}

-- Own unit frames (Modules/OwnFrames): unit queries return plain values here; secrets are
-- simulated in the dedicated tests.
function UnitExists(unit) return unit == "player" or S.unitExists and S.unitExists[unit] or false end
function AbbreviateLargeNumbers(n) return tostring(n) end
-- Blizzard's check of an aura filter string, as read in Blizzard_FrameXMLUtil/AuraUtil.lua (Forever):
-- words split on "|" and spaces, a leading "!" negates a word, a bare "!" and unknown words are invalid.
-- Not a global by default (older tests run without it); a test installs S.AuraUtil() as AuraUtil.
function S.AuraUtil()
    local U = { AuraFilterNegationPrefix = "!", AuraFilters = {} }
    for _, w in ipairs({ "HELPFUL", "HARMFUL", "PLAYER", "RAID", "CANCELABLE", "INCLUDE_NAME_PLATE_ONLY", "MAW",
        "EXTERNAL_DEFENSIVE", "CROWD_CONTROL", "RAID_IN_COMBAT", "RAID_PLAYER_DISPELLABLE", "BIG_DEFENSIVE",
        "IMPORTANT", "DISPELLABLE" }) do U.AuraFilters[w] = w end
    function U.IsValidFilterString(filterString)
        for component in (filterString .. "|"):gmatch("([^| ]*)[| ]") do
            local negated = component:sub(1, 1) == U.AuraFilterNegationPrefix
            if negated then component = component:sub(2) end
            if negated and component == "" then return false end
            if component ~= "" and not U.AuraFilters[component] then return false end
        end
        return true
    end
    return U
end
S.clock = S.clock or 1000
function GetTime() return S.clock end
function IsMouseButtonDown(b) return S.mouseDown == b end
GameTooltip = GameTooltip or S.newWidget()
for _, m in ipairs({ "SetOwner", "IsOwned", "SetText", "AddLine", "AddDoubleLine", "Show", "Hide" }) do GameTooltip[m] = GameTooltip[m] or function() end end
function CompactUnitFrame_SetUnit(frame, unit) frame.unit = unit end

-- Edit Mode layouts (Core/MoverLayouts.lua): C_EditMode.GetLayouts returns a fresh table with the
-- saved layouts and activeLayout, an index into Blizzard's presets (Modern, Classic) followed by
-- the saved ones. S.editMode.active / .layouts drive it; S.editModeSelect(index) is the player
-- choosing another layout (the client then fires EDIT_MODE_LAYOUTS_UPDATED).
Enum.EditModePresetLayouts = { Modern = 0, Classic = 1 }
Enum.EditModeLayoutType = { Preset = 0, Account = 1, Character = 2, Override = 3 }
-- Writing (Modules/DamageMeterSkin/BlizzLayout.lua): the layouts carry their systems; SaveLayouts
-- records what it was given (S.editMode.saved) and keeps it, SetActiveLayout and OnLayoutAdded are
-- recorded too. The client's event after a save only comes with S.editMode.fireOnSave.
Enum.EditModeSystem = { ActionBar = 0, CooldownViewer = 20, DamageMeter = 23, SwingTimer = 29 }
-- Forever's swing timer: one system, three indices (EditModeManagerConstantsDocumentation.lua).
Enum.EditModeSwingTimerSystemIndices = { MainHand = 1, OffHand = 2, Ranged = 3 }
Enum.EditModeSwingTimerSetting = { Scale = 0, Opacity = 1, Visibility = 2, Width = 3, Height = 4, ShowBarTitle = 5,
    ShowTime = 6 }
Enum.EditModeDamageMeterSetting = { Visibility = 0, Style = 1, Numbers = 2, FrameWidth = 3, FrameHeight = 4,
    Padding = 5, Transparency = 6, ObsoleteReuse1 = 7, ShowSpecIcon = 8, ShowClassColor = 9, BarHeight = 10,
    TextSize = 11, BackgroundTransparency = 12 }
S.editMode = { active = 1, layouts = {}, calls = 0, saved = {}, setActive = {}, added = {} }
local function deep(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = deep(v) end
    return out
end
S.deep = deep
local function layoutsUpdated() S.fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), false) end
C_EditMode = {
    GetLayouts = function()
        S.editMode.calls = S.editMode.calls + 1
        local out = { activeLayout = S.editMode.active, layouts = {} }
        for i, l in ipairs(S.editMode.layouts) do
            out.layouts[i] = deep(l)
            out.layouts[i].systems = out.layouts[i].systems or {}
        end
        return out
    end,
    SaveLayouts = function(info)
        assert(type(info) == "table" and type(info.layouts) == "table" and type(info.activeLayout) == "number")
        table.insert(S.editMode.saved, deep(info))
        S.editMode.layouts = deep(info.layouts)
        if S.editMode.fireOnSave then layoutsUpdated() end
    end,
    SetActiveLayout = function(index)
        table.insert(S.editMode.setActive, index)
        S.editMode.active = index
        layoutsUpdated()
    end,
    OnLayoutAdded = function(index, activate, imported)
        table.insert(S.editMode.added, { index, activate, imported })
        if activate then S.editMode.active = index end
        layoutsUpdated()
    end,
    IsValidLayoutName = function(name) return name ~= "" end,
}
function S.editModeSelect(index)
    S.editMode.active = index
    S.fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), false)
end

-- Quest tracker (02.12.2026): what Blizzard's tracker modules read, driven by S.q. scenario and
-- challenge: C_Scenario.IsInScenario and C_ChallengeMode; tasks and taskInfo: GetTasksTable and
-- GetTaskInfo ({ inArea, n, name, world, time, percent } per quest id); worldWatch: watched world
-- quests; popups: { questID, "COMPLETE" | "OFFER" } like GetAutoQuestPopUp; opened: what
-- ShowQuestComplete and ShowQuestOffer were asked to open.
S.q = { scenario = false, challenge = nil, tasks = {}, taskInfo = {}, worldWatch = {}, popups = {}, opened = {} }
function S.resetQuests()
    local q = S.q
    q.scenario, q.challenge = false, nil
    q.tasks, q.taskInfo, q.worldWatch, q.popups, q.opened = {}, {}, {}, {}, {}
    -- "Paket 3": tracked content by C_ContentTracking type, achievements by id, what was stopped.
    q.tracked, q.ach, q.stopped = {}, {}, {}
    if S.resetExtras then S.resetExtras() end
end
-- The inset of the game's own minimap arrows: every call is kept ({ "set", min, max, scalar } or { "clear" }).
S.insetCalls = {}
C_Minimap = {
    SetMinimapInsetInfo = function(a, b, k) S.insetCalls[#S.insetCalls + 1] = { "set", a, b, k } end,
    ClearMinimapInsetInfo = function() S.insetCalls[#S.insetCalls + 1] = { "clear" } end,
}
C_Scenario = { IsInScenario = function() return S.q.scenario end }
C_ChallengeMode = {
    IsChallengeModeActive = function() return S.q.challenge ~= nil end,
    GetActiveChallengeMapID = function() return S.q.challenge end,
}
function GetTasksTable() return S.q.tasks end
function GetTaskInfo(id)
    local t = S.q.taskInfo[id]
    if t then return t.inArea, t.inArea, t.n, t.name, false end
end
C_TaskQuest = {
    GetQuestTimeLeftSeconds = function(id) local t = S.q.taskInfo[id] return t and t.time end,
    GetQuestInfoByQuestID = function(id) local t = S.q.taskInfo[id] return t and t.name end,
    IsActive = function(id) return S.q.taskInfo[id] ~= nil end,
}
function GetQuestProgressBarPercent(id) local t = S.q.taskInfo[id] return t and t.percent end
function GetNumAutoQuestPopUps() return #S.q.popups end
function GetAutoQuestPopUp(i) local p = S.q.popups[i] if p then return p[1], p[2] end end
function RemoveAutoQuestPopUp(id)
    for i, p in ipairs(S.q.popups) do
        if p[1] == id then table.remove(S.q.popups, i) return end
    end
end
function ShowQuestComplete(id) S.q.opened[#S.q.opened + 1] = { "complete", id } end
function ShowQuestOffer(id) S.q.opened[#S.q.opened + 1] = { "offer", id } end

-- Blizzard's menu system, reduced to a context menu: the generator fills a root description; the
-- last menu is S.menu ({ title, entries = { { text, fn } } }), S.menuPick(text) clicks an entry.
MenuUtil = {
    CreateContextMenu = function(owner, generator)
        local root = { owner = owner, entries = {} }
        function root:CreateTitle(t) self.title = t end
        function root:CreateButton(text, fn) self.entries[#self.entries + 1] = { text = text, fn = fn } end
        generator(owner, root)
        S.menu = root
        return root
    end,
}
function S.menuPick(text)
    for _, e in ipairs(S.menu and S.menu.entries or {}) do
        if e.text == text then e.fn() return true end
    end
    return false
end

-- Quest tracker, "Paket 3" (02.12.2026): achievements and content tracking, driven by S.q.
-- tracked[type] = { ids } per Enum.ContentTrackingType; ach[id] = { name, desc, earned,
-- criteria = { { text, kind, done, have, need, flags, asset, qstring } } }; stopped: StopTracking
-- calls { type, id, stopType }.
S.q.tracked, S.q.ach, S.q.stopped = {}, {}, {}
Enum.ContentTrackingType = { Appearance = 0, Mount = 1, Achievement = 2, Decor = 3 }
Enum.ContentTrackingStopType = { Invalidated = 0, Collected = 1, Manual = 2 }
Enum.ContentTrackingTargetType = { JournalEncounter = 0, Vendor = 1, Achievement = 2, Profession = 3, Quest = 4 }
C_ContentTracking = {
    -- Asked for the map of a trackable: the test reads who was asked.
    GetBestMapForTrackable = function(t, id) S.q.mapOpened[#S.q.mapOpened + 1] = { t, id } return 0, 947 end,
    GetTrackedIDs = function(t) return S.q.tracked[t] or {} end,
    StopTracking = function(t, id, stop)
        S.q.stopped[#S.q.stopped + 1] = { t, id, stop }
        local list = S.q.tracked[t] or {}
        for i, v in ipairs(list) do if v == id then table.remove(list, i) break end end
    end,
}
function GetAchievementInfo(id)
    local a = S.q.ach[id]
    if a then return id, a.name, 10, a.earned or false, 1, 1, 2026, a.desc, 0, 136243, "", false, a.earned or false end
end
function GetAchievementNumCriteria(id) local a = S.q.ach[id] return a and a.criteria and #a.criteria or 0 end
function GetAchievementCriteriaInfo(id, i)
    local c = S.q.ach[id].criteria[i]
    return c.text, c.kind or 0, c.done or false, c.have or 0, c.need or 0, "", c.flags or 0, c.asset or 0,
        c.qstring or "", i, true, 0, 0
end
function GetAchievementLink(id) return "|Hachievement:" .. id .. "|h[A]|h" end
function ShowAchievementFrameForAchievement(id) S.q.opened[#S.q.opened + 1] = { "achievement", id } end

-- Recipes: S.q.recipes[id] = schematic (C_TradeSkillUI.GetRecipeSchematic), S.q.recipesTracked
-- [false|true] = { ids }, S.q.items[id] = { name, count } (nil name: not loaded yet; loading it
-- fills S.q.loads), S.q.currencies[id] = { name, quantity }, S.q.learned[id], S.q.untracked.
Enum.CraftingReagentType = { Modifying = 0, Basic = 1, Finishing = 2, Automatic = 3 }
function S.resetExtras()
    local q = S.q
    q.recipes, q.recipesTracked, q.items, q.currencies = {}, { [false] = {}, [true] = {} }, {}, {}
    q.learned, q.untracked, q.loads, q.recipeOpened = {}, {}, {}, {}
    -- Collections: content[type][id] = { title, target = { type, id }, text, way }; superContent
    -- = { type, id }. Activities: perks[id] = info, perksTracked = { ids }, perksRemoved.
    q.content, q.superContent, q.perks, q.perksTracked, q.perksRemoved, q.mapOpened = {}, nil, {}, {}, {}, {}
    -- Scenario: sc = { info, step, criteria } (C_ScenarioInfo). Mythic+ (with S.q.challenge):
    -- key = { name, limit, level, affixes, deaths, lost, elapsed }.
    q.sc, q.key = nil, nil
end
S.resetExtras()
C_TradeSkillUI = {
    GetRecipesTracked = function(recraft) return S.q.recipesTracked[recraft == true] end,
    GetRecipeSchematic = function(id, recraft) return S.q.recipes[id] or { name = "", reagentSlotSchematics = {} } end,
    IsRecipeProfessionLearned = function(id) return S.q.learned[id] == true end,
    OpenRecipe = function(id) S.q.recipeOpened[#S.q.recipeOpened + 1] = id end,
    SetRecipeTracked = function(id, on, recraft) S.q.untracked[#S.q.untracked + 1] = { id, on, recraft } end,
    GetRecipeLink = function(id) return "|Hrecipe:" .. id .. "|h[R]|h" end,
}
C_Item = C_Item or {}
C_Item.GetItemCount = function(id, bank, uses, reagentBank, account)
    assert(bank and reagentBank and account and not uses, "all places of a reagent counted")
    local i = S.q.items[id]
    return i and i.count or 0
end
C_Item.GetItemNameByID = function(id) local i = S.q.items[id] return i and i.name end
C_Item.RequestLoadItemDataByID = function(id) S.q.loads[#S.q.loads + 1] = id end
C_CurrencyInfo = C_CurrencyInfo or {}
C_CurrencyInfo.GetCurrencyInfo = function(id) return S.q.currencies[id] end
C_ContentTracking.GetCollectableSourceTypes = function() return { 0, 1, 3 } end
C_ContentTracking.GetTitle = function(t, id) local c = S.q.content[t] and S.q.content[t][id] return c and c.title or "" end
C_ContentTracking.GetCurrentTrackingTarget = function(t, id)
    local c = S.q.content[t] and S.q.content[t][id]
    if c and c.target then return c.target[1], c.target[2] end
end
C_ContentTracking.GetObjectiveText = function(tt, tid, links)
    assert(links == false, "objective text without links")
    for _, byId in pairs(S.q.content) do
        for _, c in pairs(byId) do if c.target and c.target[1] == tt and c.target[2] == tid then return c.text end end
    end
end
C_ContentTracking.GetWaypointText = function(t, id) local c = S.q.content[t] and S.q.content[t][id] return c and c.way end
-- Blizzard's helper opens the map from addon code; BoroUI must not call it.
ContentTrackingUtil = { OpenMapToTrackable = function() error("OpenMapToTrackable called from addon code") end }
C_PerksActivities = {
    GetTrackedPerksActivities = function() return { trackedIDs = S.q.perksTracked } end,
    GetPerksActivityInfo = function(id) return S.q.perks[id] end,
    GetPerksActivityChatLink = function(id) return "|Hperksactivity:" .. id .. "|h[P]|h" end,
    RemoveTrackedPerksActivity = function(id) S.q.perksRemoved[#S.q.perksRemoved + 1] = id end,
}
function MonthlyActivitiesFrame_OpenFrameToActivity(id) S.q.opened[#S.q.opened + 1] = { "activity", id } end
Enum.WorldElapsedTimerTypes = { None = 0, ChallengeMode = 1, ProvingGround = 2 }
C_ScenarioInfo = {
    GetScenarioInfo = function() return S.q.sc and S.q.sc.info end,
    GetScenarioStepInfo = function() return S.q.sc and S.q.sc.step end,
    GetCriteriaInfo = function(i) return S.q.sc and S.q.sc.criteria[i] end,
}
C_ChallengeMode.GetMapUIInfo = function(id) local k = S.q.key if k then return k.name, id, k.limit, 0, 0, 1 end end
C_ChallengeMode.GetActiveKeystoneInfo = function() local k = S.q.key if k then return k.level, k.affixes or {}, true end end
C_ChallengeMode.GetAffixInfo = function(a) return ({ [9] = "Tyrannical", [10] = "Fortified" })[a], "", 0 end
C_ChallengeMode.GetDeathCount = function() local k = S.q.key return k and k.deaths or 0, k and k.lost or 0 end
function GetWorldElapsedTimers() if S.q.key then return 3, 7 end end
function GetWorldElapsedTime(id)
    local k = S.q.key
    if id == 7 and k then return 0, k.elapsed, 1 end
    return 0, 0, 0
end


-- Instances (minimap: difficulty field, visibility by kind of instance). S.instance = nil outside,
-- else { name, kind, diffID, diffName, max, size, heroic, challenge, showHeroic, showMythic, lfr }.
function IsInInstance()
    local i = S.instance
    if i then return true, i.kind end
    return false, "none"
end
function GetInstanceInfo()
    local i = S.instance
    if not i then return "Azeroth", "none", 0, "", 0, 0, false, 0, 0 end
    return i.name, i.kind, i.diffID, i.diffName, i.max, 0, false, 1, i.size
end
function GetDifficultyInfo(id)
    local i = S.instance
    if not i or i.diffID ~= id then return nil end
    return i.diffName, i.kind, i.heroic or false, i.challenge or false, i.showHeroic or false, i.showMythic or false,
        nil, i.lfr or false, 1, i.max
end

-- Minimap info fields (02.12.2026): plain client values, driven by S.info.
S.info = { fps = 61.4, home = 21, world = 37, money = 1234567, free = { [0] = 10, 4, 0, 0, 2, 7 }, slots = 16,
    dur = { [1] = { 50, 100 }, [5] = { 90, 100 } }, daily = 5 * 3600 + 12 * 60, weekly = 2 * 86400 + 4 * 3600,
    invites = 0, friends = 2, bnet = 3, inGuild = true, guild = { 40, 7 }, loot = 0,
    specs = { { 62, "Arcane" }, { 63, "Fire" }, { 64, "Frost" } }, map = 1, pos = { 0.5, 0.25 },
    zone = "Durotar", sub = "Razor Hill", calls = {} }
function GetFramerate() return S.info.fps end
function GetNetStats() return 1, 2, S.info.home, S.info.world end
function GetMoney() return S.info.money end
C_Container = C_Container or {}
C_Container.GetContainerNumFreeSlots = function(bag) return S.info.free[bag] or 0, bag == 5 and 1024 or 0 end
C_Container.GetContainerNumSlots = function() return S.info.slots end
function GetInventoryItemDurability(slot) local d = S.info.dur[slot] if d then return d[1], d[2] end end
C_DateAndTime = C_DateAndTime or {}
C_DateAndTime.GetSecondsUntilDailyReset = function() return S.info.daily end
C_DateAndTime.GetSecondsUntilWeeklyReset = function() return S.info.weekly end
C_Calendar = C_Calendar or {}
C_Calendar.GetNumPendingInvites = function() return S.info.invites end
C_FriendList = C_FriendList or {}
C_FriendList.GetNumOnlineFriends = function() return S.info.friends end
function BNGetNumFriends() return 10, S.info.bnet end
function IsInGuild() return S.info.inGuild end
function GetNumGuildMembers() return S.info.guild[1], S.info.guild[2] end
function GetNumSpecializations() return #S.info.specs end
C_SpecializationInfo.GetSpecializationInfo = function(i) local s = S.info.specs[i] if s then return s[1], s[2] end end
C_SpecializationInfo.SetSpecialization = function(i) S.info.calls[#S.info.calls + 1] = "spec" .. i S.spec = i return true end
function GetLootSpecialization() return S.info.loot end
function SetLootSpecialization(id) S.info.calls[#S.info.calls + 1] = "loot" .. id S.info.loot = id end
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = C_Map.GetBestMapForUnit or function() return S.info.map end
C_Map.GetPlayerMapPosition = C_Map.GetPlayerMapPosition or function()
    local p = S.info.pos
    return p and { GetXY = function() return p[1], p[2] end } or nil
end
function GetZoneText() return S.info.zone end
function GetSubZoneText() return S.info.sub end
function GetMinimapZoneText() return S.info.sub ~= "" and S.info.sub or S.info.zone end

-- WoW Forever (game type "camelot"): character and inspect window -------------------------------
-- Gear APIs with a small store, and the frame tree of the Camelot window as Blizzard's XML builds
-- it (Blizzard_UIPanels_Game/Camelot/CharacterFrame.xml, PaperDollFrame.xml, ReputationFrame.xml,
-- SkillsFrame.xml, PVPRankFrame.xml, Blizzard_TokenUI/Camelot, Blizzard_Statistics/Camelot,
-- Blizzard_InspectUI/Camelot), reduced to the keys a skin can meet.
function S.gearReset()
    S.gear = { quality = { player = {}, target = {} }, ids = { player = {}, target = {} }, links = { target = {} },
        levels = {}, linkLevels = {}, avg = { 61.9, 60.4 }, inspectAvg = 0, sets = {}, used = {}, notify = 0,
        locked = false, canUse = true }
end
S.gearReset()
-- (Re)defines the globals: tests replace some of them and leave their own behind.
function S.gearInstall()
    function GetInventoryItemQuality(unit, slot) local t = S.gear.quality[unit] return t and t[slot] end
    function GetInventoryItemID(unit, slot) local t = S.gear.ids[unit] return t and t[slot] end
    function GetInventoryItemLink(unit, slot) local t = S.gear.links[unit] return t and t[slot] end
    function GetAverageItemLevel() return S.gear.avg[1], S.gear.avg[2], S.gear.avg[2] end
    function GetInventoryItemDurability(slot) local d = S.info.dur[slot] if d then return d[1], d[2] end end
    ItemLocation = { CreateFromEquipmentSlot = function(_, slot) return { slot = slot } end }
    C_Item = C_Item or {}
    C_Item.DoesItemExist = function(loc) return S.gear.levels[loc.slot] ~= nil end
    C_Item.GetCurrentItemLevel = function(loc) return S.gear.levels[loc.slot] end
    C_Item.GetDetailedItemLevelInfo = function(link) return S.gear.linkLevels[link] end
    C_PaperDollInfo = { GetInspectItemLevel = function() return S.gear.inspectAvg end, GetMinItemLevel = function() end }
    ITEM_QUALITY_COLORS = { [2] = { r = 0.12, g = 1, b = 0 }, [3] = { r = 0, g = 0.44, b = 0.87 },
        [4] = { r = 0.64, g = 0.21, b = 0.93 } }
    C_EquipmentSet = {
        CanUseEquipmentSets = function() return S.gear.canUse end,
        GetEquipmentSetIDs = function()
            local out = {}
            for _, set in ipairs(S.gear.sets) do out[#out + 1] = set.id end
            return out
        end,
        GetEquipmentSetInfo = function(id)
            for _, set in ipairs(S.gear.sets) do
                if set.id == id then return set.name, set.icon, set.id, set.worn == true, 10, 10, 0, 0, 0 end
            end
        end,
        EquipmentSetContainsLockedItems = function() return S.gear.locked end,
        UseEquipmentSet = function(id)
            S.gear.used[#S.gear.used + 1] = id
            for _, set in ipairs(S.gear.sets) do set.worn = set.id == id end
            return true
        end,
    }
    -- Blizzard's own window asks the server; an addon must not (counted, never expected).
    function NotifyInspect() S.gear.notify = S.gear.notify + 1 end
    function UnitAffectingCombat() return S.inCombat end
end

-- The frame tree. `mk` builds the stand-ins (the smoke test passes its recording proxies):
--   mk.frame(kind, keys) mk.tex() mk.text() mk.button(kind, keys, stateTextures) mk.art(frame, regions)
--   mk.w(obj)  the backing widget, to give it methods and state
-- Returns fx: globals (name -> frame, to be put into _G), lists of rows, and the parts by name.
function S.foreverCharacter(mk)
    local fx = { globals = {}, rows = {}, boxes = {}, layoutRegions = 0 }
    local function layer(t, l) mk.w(t).GetDrawLayer = function() return l end return t end
    local function scrollBar() return mk.frame("Frame", { Track = mk.frame("Frame", { Thumb = mk.frame("Frame") }) }) end
    local function scrollBox(key)
        fx.rows[key] = {}
        local box = mk.frame("Frame", { ScrollTarget = mk.frame("Frame") })
        local w = mk.w(box)
        function w:GetView() return {} end
        function w:ForEachFrame(fn) for _, row in ipairs(fx.rows[key]) do fn(row) end end
        fx.boxes[key] = box
        return box
    end
    local function tab(selected)
        local t = mk.frame("Frame", { Background = mk.tex(), Icon = mk.tex(), SelectedTexture = mk.tex(),
            TabGlow = mk.tex(), HighlightTexture = mk.tex() })
        mk.w(t.SelectedTexture).shown = selected and true or false
        return t
    end
    local function bar()
        local fill, bg = mk.tex(), layer(mk.tex(), "BACKGROUND")
        local b = mk.frame("Frame", { FillArea = mk.frame("Frame"), Fill = fill, Mask = mk.tex(), Text = mk.text() })
        mk.art(b, { bg, fill })
        return b, bg
    end
    local function highlight() return mk.frame("Frame", { TextureRegions = { mk.tex(), mk.tex(), mk.tex() } }) end
    local function header()
        local bg, hl, icon = layer(mk.tex(), "BACKGROUND"), layer(mk.tex(), "HIGHLIGHT"), layer(mk.tex(), "BORDER")
        local h = mk.button("Button", { StateIcon = icon, Name = mk.text() })
        mk.art(h, { bg, hl, icon })
        fx.headerArt = fx.headerArt or {}
        fx.headerArt[h] = { bg = bg, hl = hl }
        return h
    end
    -- A layout frame: nothing may be added to it (regions and children are counted).
    local function layout(children)
        local f = mk.frame("Frame")
        local w = mk.w(f)
        w.GetChildren = function() return unpack(children or {}) end
        w.CreateTexture = function() fx.layoutRegions = fx.layoutRegions + 1 return S.newWidget() end
        w.CreateFontString = w.CreateTexture
        fx.layouts = fx.layouts or {}
        fx.layouts[#fx.layouts + 1] = f
        return f
    end
    local function check()
        return mk.button("CheckButton", { Label = mk.text() }, { "Normal", "Pushed", "Highlight", "Checked" })
    end
    local function sidePane(extra)
        local rows = { mk.frame("Frame", { Label = mk.text(), Value = mk.text() }),
            mk.frame("Frame", { Background = mk.tex(), Label = mk.text() }) }
        local keys = { Title = mk.text(), Subtitle = mk.text(), EmptyText = mk.text(), Divider = mk.tex(),
            DescriptionScrollBar = scrollBar(), Content = layout(rows) }
        for k, v in pairs(extra or {}) do keys[k] = v end
        local p = mk.frame("Frame", keys)
        fx.paneRows = fx.paneRows or {}
        fx.paneRows[p] = rows
        return p
    end
    local function lines(f, keyed)
        local a, b = mk.frame("Frame"), mk.frame("Frame")
        local arts = { mk.tex(), mk.tex() }
        mk.art(a, { arts[1] })
        mk.art(b, { arts[2] })
        mk.w(f).GetChildren = function() return a, b, unpack(keyed) end
        return arts
    end
    local function entry(content)
        content.BackgroundHighlight = highlight()
        return mk.button("Button", { Content = mk.frame("Frame", content) })
    end
    local function listTab(name, key, pane, paneKey, content, withFilter)
        local box, sb = scrollBox(key), scrollBar()
        local keys = { ScrollBox = box, ScrollBar = sb }
        if pane then keys[paneKey] = pane end
        if withFilter then
            keys.filterDropdown = mk.button("Button", { Background = mk.tex(), Arrow = mk.tex(), Text = mk.text() })
        end
        local f = mk.frame("Frame", keys)
        fx[key .. "Lines"] = lines(f, { box, sb, pane })
        fx.rows[key][1], fx.rows[key][2] = header(), entry(content)
        fx.globals[name] = f
        return f
    end

    -- The window (PortraitFrameBaseTemplate) with its two halves and the rail of six tabs.
    fx.hostArt = { mk.tex(), mk.tex(), mk.tex() }
    local left, right = mk.frame("Frame"), mk.frame("Frame", { StoneBg = fx.hostArt[3] })
    mk.art(left, { fx.hostArt[1] })
    mk.art(right, { fx.hostArt[2], fx.hostArt[3] })
    fx.tabs = { tab(true), tab(), tab(), tab(), tab(), tab() }
    fx.window = mk.frame("Frame", {
        NineSlice = mk.frame("Frame"), PortraitContainer = mk.frame("Frame"), Bg = mk.tex(), TopTileStreaks = mk.tex(),
        TitleContainer = mk.frame("Frame", { TitleText = mk.text() }),
        CloseButton = mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }),
        LeftPaneHost = left, RightPaneHost = right,
        RightPaneToggleButton = mk.button("Button", nil, { "Normal", "Pushed", "Highlight" }),
        ModeTabs = mk.frame("Frame", { Tabs = fx.tabs }),
        -- BoroUI's window mover (a function, not the skin) hooks mouse scripts on the windows it
        -- knows when an addon loads; these stand-ins refuse that, so the tests see the skin alone.
        HookScript = false,
    })
    mk.w(fx.window).shown = false
    mk.w(fx.window)._frameLevel = 5
    fx.globals.CharacterFrame = fx.window

    -- The character tab.
    fx.slots = {}
    for i, name in ipairs({ "Head", "Chest", "MainHand", "Ammo", "Hands" }) do
        local id = ({ 1, 5, 16, 0, 10 })[i]
        local socket = layer(mk.tex(), "BACKGROUND")
        local b = mk.button("ItemButton", { icon = layer(mk.tex(), "BORDER"), BorderFrame = mk.frame("Frame"),
            IconBorder = mk.tex() }, { "Normal" })
        mk.art(b, { socket, b.icon, b.IconBorder })
        local w = mk.w(b)
        w.name, w.w = "Character" .. name .. "Slot", 37
        function w:GetID() return id end
        fx.slots[name], fx[name .. "Socket"] = b, socket
        fx.globals[w.name] = b
    end
    fx.strip = mk.frame("Frame", { TopBackgroundStrip = mk.tex(), TopBackgroundStripBottomEdge = mk.tex() })
    fx.setRows, fx.titleRows = {}, {}
    local setBg = layer(mk.tex(), "BACKGROUND")
    local setRow = mk.button("Button", { HighlightBar = layer(mk.tex(), "BACKGROUND"), SelectedBar = layer(mk.tex(), "BACKGROUND"),
        Check = mk.tex(), icon = mk.tex(), text = mk.text() })
    mk.art(setRow, { setBg, setRow.HighlightBar, setRow.SelectedBar })
    fx.setRowBg = setBg
    local titleRow = mk.button("Button", { Stripe = mk.tex(), Check = mk.tex(), SelectedBar = mk.tex(), text = mk.text() },
        { "Highlight" })
    fx.sets = mk.frame("Frame", { ScrollBox = scrollBox("sets"), ScrollBar = scrollBar(),
        EquipSet = mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }),
        SaveSet = mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }) })
    fx.rows.sets[1] = setRow
    fx.titles = mk.frame("Frame", { ScrollBox = scrollBox("titles"), ScrollBar = scrollBar() })
    fx.rows.titles[1] = titleRow
    fx.doll = mk.frame("Frame", { TopBackgroundStripHost = fx.strip, EquipmentManagerPane = fx.sets,
        TitleManagerPane = fx.titles })
    fx.globals.PaperDollFrame = fx.doll
    fx.model = mk.frame("ModelScene", { BackgroundTopLeft = mk.tex(), BackgroundTopRight = mk.tex(),
        BackgroundBotLeft = mk.tex(), BackgroundBotRight = mk.tex(), BackgroundOverlay = mk.tex(),
        ControlFrame = mk.frame("Frame") })
    fx.globals.CharacterModelScene = fx.model
    fx.levelText = mk.text()
    fx.globals.CharacterLevelText = fx.levelText
    fx.statsArt = { mk.tex(), mk.tex() }
    fx.stats = mk.frame("Frame", { Border = fx.statsArt[1], ClassBackground = mk.tex(), ScrollBox = scrollBox("stats"),
        ScrollBar = scrollBar() })
    mk.art(fx.stats, { fx.statsArt[1], fx.statsArt[2], fx.stats.ClassBackground })
    fx.rows.stats[1] = mk.frame("Frame", { Background = mk.tex(), Title = mk.text() })
    fx.rows.stats[2] = mk.frame("Frame", { Background = mk.tex(), Label = mk.text(), Value = mk.text() })
    fx.globals.CharacterStatsPaneScrollBox = fx.stats
    fx.sideTabs = {}
    for i = 1, 4 do
        local frameArt = layer(mk.tex(), "BORDER")
        local t = mk.button("CheckButton", { Icon = layer(mk.tex(), "BACKGROUND") }, {})
        mk.art(t, { t.Icon, frameArt })
        mk.w(t).GetChecked = function() return fx.sidebar == i end
        fx.sideTabs[i] = { tab = t, art = frameArt }
        fx.globals["PaperDollSidebarTab" .. i] = t
    end
    fx.sidebar = 1

    -- The five list tabs.
    local repBar, repBarBg = bar()
    fx.repBar, fx.repBarBg = repBar, repBarBg
    fx.repPane = sidePane({ StandingBar = (bar()), AtWarCheckbox = check(),
        ViewRenownButton = mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }) })
    listTab("ReputationFrame", "reputation", fx.repPane, "ReputationDetailFrame",
        { Name = mk.text(), ReputationBar = repBar }, true)
    fx.skillPane = sidePane({ RankBar = (bar()) })
    listTab("SkillsFrame", "skills", fx.skillPane, "SkillDetailFrame", { Name = mk.text(), SkillsBar = (bar()) })
    fx.tokenPane = sidePane({ InactiveCheckbox = check(), BackpackCheckbox = check() })
    listTab("TokenFrame", "tokens", fx.tokenPane, "DetailFrame",
        { Name = mk.text(), Count = mk.text(), CurrencyIcon = mk.tex(), WatchedCurrencyCheck = mk.tex() })
    listTab("StatisticsFrame", "statistics", nil, nil, { Name = mk.text(), Value = mk.text() })
    fx.pvpPane = sidePane()
    fx.pvp = mk.frame("Frame", { SeasonTimerField = mk.text(), DetailFrame = fx.pvpPane,
        MainInfoFrame = mk.frame("Frame", { CurrentSeasonField = mk.text(), CurrentRankField = mk.text(),
            CurrentRankProgressField = mk.text(), Line = mk.tex() }) })
    fx.globals.PVPRankFrame = fx.pvp

    -- The inspect window (ButtonFrameTemplate) with its three side tabs.
    fx.inspectTabs = { tab(true), tab(), tab() }
    fx.inspect = mk.frame("Frame", {
        NineSlice = mk.frame("Frame"), PortraitContainer = mk.frame("Frame"), Bg = mk.tex(),
        TitleContainer = mk.frame("Frame", { TitleText = mk.text() }),
        CloseButton = mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }),
        Inset = mk.frame("Frame", { NineSlice = mk.frame("Frame"), Bg = mk.tex() }),
        ModeTabs = mk.frame("Frame", { Tabs = fx.inspectTabs }), unit = "target", HookScript = false,
    })
    mk.w(fx.inspect).shown = false
    fx.globals.InspectFrame = fx.inspect
    fx.inspectDoll = mk.frame("Frame", { LevelTextWrapper = layout(),
        ViewButton = mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }) })
    fx.globals.InspectPaperDollFrame = fx.inspectDoll
    fx.inspectModel = mk.frame("PlayerModel", { BackgroundTopLeft = mk.tex(), BackgroundOverlay = mk.tex() })
    fx.globals.InspectModelFrame = fx.inspectModel
    fx.globals.InspectModelFrameBorderTop = mk.tex()
    fx.globals.InspectLevelText = mk.text()
    fx.inspectSlots = {}
    for i, name in ipairs({ "Head", "Chest" }) do
        local id = ({ 1, 5 })[i]
        local b = mk.button("ItemButton", { icon = mk.tex(), BorderFrame = mk.frame("Frame"), IconBorder = mk.tex() },
            { "Normal" })
        local w = mk.w(b)
        w.name = "Inspect" .. name .. "Slot"
        function w:GetID() return id end
        fx.inspectSlots[name] = b
        fx.globals[w.name] = b
    end
    fx.inspectPvp = mk.frame("Frame", { MainInfoFrame = mk.frame("Frame", { CurrentRankField = mk.text(), Line = mk.tex() }) })
    fx.globals.InspectPVPFrame = fx.inspectPvp
    fx.inspectGuild = mk.frame("Frame", { guildName = mk.text(), guildLevel = mk.text(), guildNumMembers = mk.text() })
    fx.globals.InspectGuildFrame = fx.inspectGuild
    return fx
end

-- Tooltips (Skins/Tooltips.lua, Skins/TooltipPlace.lua): Blizzard's data processor with pre and
-- post calls, the global default anchor, and the named tooltips of the shared template.
-- S.tipData(tooltip, data) is InternalProcessInfo reduced to the calls: a pre call may end the
-- processing (returns false then), otherwise the post calls run for "ALL" and the data's type.
S.tip = { post = {}, pre = {}, quality = {} }
Enum.TooltipDataType = { Item = 0, Spell = 1, Unit = 2, UnitAura = 7, Macro = 25 }
TooltipDataProcessor = {
    AllTypes = "ALL",
    AddTooltipPostCall = function(kind, fn) S.tip.post[#S.tip.post + 1] = { kind, fn } end,
    AddTooltipPreCall = function(kind, fn) S.tip.pre[#S.tip.pre + 1] = { kind, fn } end,
}
function S.tipData(tooltip, data)
    local kind = rawget(data, "plainType")
    for _, c in ipairs(S.tip.pre) do
        if (c[1] == "ALL" or c[1] == kind) and c[2](tooltip, data) then return false end
    end
    -- Like the client: the calls for every type first, then the ones for the data's type.
    for _, c in ipairs(S.tip.post) do
        if c[1] == "ALL" then c[2](tooltip, data) end
    end
    for _, c in ipairs(S.tip.post) do
        if c[1] ~= "ALL" and c[1] == kind then c[2](tooltip, data) end
    end
    return true
end
function GameTooltip_SetDefaultAnchor(tooltip, parent)
    tooltip:SetOwner(parent, "ANCHOR_NONE")
    tooltip:SetPoint("BOTTOMRIGHT", "GameTooltipDefaultContainer")
end
C_Item = C_Item or {}
C_Item.GetItemQualityByID = function(info) return S.tip.quality[info] end
do
    local function tooltip(name)
        local t = rawget(_G, name) or CreateFrame("GameTooltip", name)
        t.NineSlice = CreateFrame("Frame")
        return t
    end
    tooltip("GameTooltip").StatusBar = CreateFrame("StatusBar", "GameTooltipStatusBar")
    local header = CreateFrame("Frame")
    header.art = S.newWidget()
    function header.art:IsObjectType(kind) return kind == "Texture" end
    function header:GetNumRegions() return 1 end
    function header:GetRegions() return self.art end
    tooltip("ShoppingTooltip1").CompareHeader = header
    local close = CreateFrame("Button")
    for _, key in ipairs({ "Normal", "Pushed", "Disabled", "Highlight" }) do
        local tex = S.newWidget()
        close["Get" .. key .. "Texture"] = function() return tex end
    end
    tooltip("ItemRefTooltip").CloseButton = close
end

-- Tooltip contents (Modules/Tooltips, Modules/SpellIDs): line types, line pre calls and a build
-- like TooltipDataHandlerMixin:InternalProcessInfo (tooltip pre calls, per line the line pre calls
-- and Blizzard's AddLine with lineIndex, then the post calls, then Show).
Enum.TooltipDataType.Object = 4
Enum.TooltipDataLineType = { None = 0, UnitName = 2, ItemBinding = 20, EquipSlot = 21, ItemLevel = 31, UnitLevel = 47,
    UnitType = 48, AuraCaster = 51, SellPrice = 11, UsageRequirement = 43 }
S.tip.linePre, S.tip.info = {}, setmetatable({}, { __mode = "k" })
S.tip.linePost = {}
TooltipDataProcessor.AddLinePostCall = function(kind, fn) S.tip.linePost[#S.tip.linePost + 1] = { kind, fn } end
S.tip.minWidth = setmetatable({}, { __mode = "k" })
TooltipDataProcessor.AddLinePreCall = function(kind, fn) S.tip.linePre[#S.tip.linePre + 1] = { kind, fn } end
-- A GameTooltip with lines: Blizzard's side (S.tip.building) may add secret text; a secret handed
-- in by anything else raises, as BoroUI must never pass one on.
function S.tipFrame(name)
    local t = CreateFrame("GameTooltip", name)
    t.lines = {}
    local function guard(...)
        if S.tip.building then return end
        for i = 1, select("#", ...) do
            if issecretvalue((select(i, ...))) then error("secret value handed to a tooltip line", 3) end
        end
    end
    local function font(side, i)
        local key = name .. "Text" .. side .. i
        local fs = rawget(_G, key)
        if not fs then
            fs = S.newWidget()
            _G[key] = fs
        end
        return fs
    end
    function t:AddLine(text, r, g, b, wrap)
        guard(text, r, g, b)
        local i = #self.lines + 1
        self.lines[i] = { left = text, lc = { r, g, b }, wrap = wrap }
        local fs = font("Left", i)
        fs.text, fs.tc = text, { r, g, b }
        font("Right", i).text = nil
    end
    function t:AddDoubleLine(left, right, lr, lg, lb, rr, rg, rb)
        guard(left, right, lr, lg, lb, rr, rg, rb)
        local i = #self.lines + 1
        self.lines[i] = { left = left, right = right, lc = { lr, lg, lb }, rc = { rr, rg, rb } }
        local l, r = font("Left", i), font("Right", i)
        l.text, l.tc, r.text, r.tc = left, { lr, lg, lb }, right, { rr, rg, rb }
    end
    function t:NumLines() return #self.lines end
    -- The minimum width ends with the lines, as in the client (kept beside the tooltip's table).
    function t:ClearLines() self.lines = {} S.tip.minWidth[self] = nil end
    function t:GetMinimumWidth() return S.tip.minWidth[self] or 0, false end
    function t:SetMinimumWidth(w)
        guard(w)
        S.tip.minWidth[self] = w
    end
    function t:GetPrimaryTooltipData() local i = S.tip.info[self] return i and i.tooltipData end
    function t:GetProcessingTooltipInfo() return S.tip.info[self] end
    function t:IsTooltipType(kind) local d = self:GetPrimaryTooltipData() return d ~= nil and d.type == kind end
    -- The text a line shows now (after BoroUI's SetText on its font string).
    function t:Left(i) local fs = rawget(_G, name .. "TextLeft" .. i) return fs and fs.text end
    function t:Right(i) local fs = rawget(_G, name .. "TextRight" .. i) return fs and fs.text end
    function t:Color(i, right) local fs = rawget(_G, name .. "Text" .. (right and "Right" or "Left") .. i) return fs and fs.tc end
    return t
end
function S.tipBuild(tooltip, data, info)
    info = info or {}
    info.tooltipData = data
    local kind = data.type
    for _, c in ipairs(S.tip.pre) do
        if (c[1] == "ALL" or rawequal(c[1], kind)) and c[2](tooltip, data) then return false end
    end
    S.tip.info[tooltip] = info
    tooltip:ClearLines()
    for _, line in ipairs(data.lines or {}) do
        local consumed = false
        for _, c in ipairs(S.tip.linePre) do
            if rawequal(c[1], line.type) and c[2](tooltip, line) then consumed = true break end
        end
        if not consumed then
            S.tip.building = true
            if line.rightText then tooltip:AddDoubleLine(line.leftText, line.rightText) else tooltip:AddLine(line.leftText) end
            S.tip.building = false
            line.lineIndex = tooltip:NumLines()
            for _, c in ipairs(S.tip.linePost) do
                if rawequal(c[1], line.type) then c[2](tooltip, line) end
            end
        end
    end
    for _, c in ipairs(S.tip.post) do
        if c[1] == "ALL" then c[2](tooltip, data) end
    end
    for _, c in ipairs(S.tip.post) do
        if c[1] ~= "ALL" and rawequal(c[1], kind) then c[2](tooltip, data) end
    end
    tooltip:Show()
    return true
end

-- A small world of units for the tooltip tests: S.world(units) swaps the unit functions for ones
-- that answer from the table (a unit with secret = true answers every identity question with a
-- secret) and returns the function that puts the old ones back.
-- unit = { guid, name, realm, player, class, className, race, level, color = { r, g, b }, target = "token", secret,
--          guild, rank, pvpName, faction }
function S.world(units, opts)
    opts = opts or {}
    local saved, names = {}, { "UnitTokenFromGUID", "UnitIsPlayer", "UnitClassBase", "UnitSelectionColor", "UnitExists",
        "UnitName", "UnitIsUnit", "UnitPVPName", "GetGuildInfo", "UnitFactionGroup", "C_Secrets", "UnitLevel", "UnitClass",
        "UnitRace" }
    for _, n in ipairs(names) do saved[n] = rawget(_G, n) end
    local function unit(token)
        if issecretvalue(token) then error("secret unit token as an argument", 3) end
        local u = units[token]
        if u then return u end
        local base = type(token) == "string" and token:match("^(.-)target$")
        local owner = base and unit(base)
        return owner and owner.target and units[owner.target] or nil
    end
    local function ident(token, value, kind)
        local u = unit(token)
        if not u then return nil end
        if u.secret then return S.secret("identity", kind or "string") end
        return value(u)
    end
    function UnitTokenFromGUID(guid)
        if issecretvalue(guid) then error("secret GUID as an argument", 2) end
        for token, u in pairs(units) do if u.guid == guid then return token end end
    end
    function UnitExists(token) return unit(token) ~= nil end
    function UnitIsPlayer(token)
        local u = unit(token)
        if u and u.playerSecret then return S.secret("isplayer", "boolean") end
        return u ~= nil and u.player == true
    end
    function UnitClassBase(token) return ident(token, function(u) return u.class end) end
    function UnitSelectionColor(token)
        local u = unit(token)
        local c = u and u.color or { 1, 1, 0 }
        return c[1], c[2], c[3], 1
    end
    function UnitName(token)
        local u = unit(token)
        if not u then return nil end
        if u.secret then return S.secret("name", "string"), S.secret("realm", "string") end
        return u.name, u.realm
    end
    -- level, className and race: plain numbers and texts of the unit (nil when the test gives none).
    function UnitLevel(token) return ident(token, function(u) return u.level end, "number") end
    function UnitClass(token) return ident(token, function(u) return u.className end) end
    function UnitRace(token) return ident(token, function(u) return u.race end) end
    function UnitPVPName(token) return ident(token, function(u) return u.pvpName or u.name end) end
    function GetGuildInfo(token)
        local u = unit(token)
        if not u then return nil end
        if u.secret then return S.secret("guild", "string"), S.secret("rank", "string") end
        return u.guild, u.rank
    end
    function UnitFactionGroup(token)
        local u = unit(token)
        if not u or not u.faction then return nil end
        return u.faction, u.faction
    end
    function UnitIsUnit(a, b)
        if issecretvalue(a) or issecretvalue(b) then error("UnitIsUnit with a secret token", 2) end
        if opts.compareSecret then return S.secret("same", "boolean") end
        local ua, ub = unit(a), unit(b)
        return ua ~= nil and ua == ub
    end
    C_Secrets = {
        ShouldUnitIdentityBeSecret = function(token)
            if opts.noPredicate then return false end
            local u = unit(token)
            return u ~= nil and u.secret == true
        end,
        ShouldUnitComparisonBeSecret = function() return opts.compareRestricted == true end,
        ShouldAurasBeSecret = function() return opts.aurasSecret == true end,
    }
    return function() for _, n in ipairs(names) do _G[n] = saved[n] end end
end

-- WoW Forever's NPC windows (merchant, trainer, loot, loot rolls, gossip) and the Camelot talent
-- window, reduced to the keys the skins read (Blizzard_UIPanels_Game/Mainline, Blizzard_TrainerUI,
-- Blizzard_PlayerSpells/Camelot; 02.12.2026). Built from the test's stand-ins like
-- S.foreverCharacter: mk.frame(kind, keys) mk.tex() mk.text() mk.button(kind, keys, stateTextures)
-- mk.art(frame, regions) mk.w(obj).
local function npcKit(mk)
    local k = { globals = {} }
    function k.g(name, obj) k.globals[name] = obj return obj end
    function k.text(text, r, g, b)
        local t = mk.text()
        local w = mk.w(t)
        w.text = text
        if r then w.tc = { r, g, b, 1 } end
        function w:IsObjectType(kind) return kind == "FontString" end
        function w:GetTextColor() if self.tc then return self.tc[1], self.tc[2], self.tc[3], self.tc[4] end end
        return t
    end
    -- ButtonFrameTemplate / PortraitFrameTemplate: frame art, inset, title, close.
    function k.window(keys, regions)
        local art = { NineSlice = mk.frame("Frame"), PortraitContainer = mk.frame("Frame"), Bg = mk.tex(),
            TopTileStreaks = mk.tex(), TitleBg = mk.tex() }
        local all = { art.Bg, art.TopTileStreaks, art.TitleBg }
        for _, r in ipairs(regions or {}) do all[#all + 1] = r end
        local full = { Inset = mk.frame("Frame", { Bg = mk.tex(), NineSlice = mk.frame("Frame") }),
            TitleContainer = mk.frame("Frame", { TitleText = k.text("Title") }),
            CloseButton = mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }) }
        for key, v in pairs(art) do full[key] = v end
        for key, v in pairs(keys or {}) do full[key] = v end
        local win = mk.frame("Frame", full)
        mk.art(win, all)
        mk.w(win).shown = false
        mk.w(full.CloseButton).points = { { "TOPRIGHT", nil, "TOPRIGHT", 1, 0 } }
        return win, art
    end
    function k.scrollBar()
        return mk.frame("EventFrame", { Backplate = mk.tex(), Track = mk.frame("Frame", { Thumb = mk.frame("Frame") }),
            Back = mk.button("Button", { Texture = mk.tex() }), Forward = mk.button("Button", { Texture = mk.tex() }) })
    end
    function k.scrollBox(rows)
        local box = mk.frame("Frame", { ScrollTarget = mk.frame("Frame") })
        local w = mk.w(box)
        function w:GetView() return {} end
        function w:ForEachFrame(fn) for _, row in ipairs(rows) do fn(row) end end
        return box
    end
    function k.panelButton(text)
        local fs = k.text(text or "Button")
        local b = mk.button("Button", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex() }, { "Highlight" })
        mk.w(b).GetFontString = function() return fs end
        return b, fs
    end
    -- PanelTabButtonTemplate and TabSystemButtonTemplate: the "active" pieces show the choice.
    function k.tab(selected, text)
        local keys = { Text = k.text(text or "Tab") }
        for _, key in ipairs({ "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive",
            "LeftHighlight", "MiddleHighlight", "RightHighlight" }) do keys[key] = mk.tex() end
        local t = mk.button("Button", keys)
        local w = mk.w(t)
        function w:SetNormalFontObject(o) self.normalFont = o end
        function w:SetHighlightFontObject(o) self.highlightFont = o end
        function w:SetDisabledFontObject(o) self.disabledFont = o end
        function k.select(tab, on)
            for _, key in ipairs({ "LeftActive", "MiddleActive", "RightActive" }) do mk.w(tab[key]).shown = on end
            mk.w(tab).enabled = not on
        end
        k.select(t, selected and true or false)
        return t
    end
    function k.dropdown()
        return mk.button("Button", { Background = mk.tex(), Arrow = mk.tex(), Text = k.text("All") })
    end
    return k
end
S.npcKit = npcKit

-- The auction house (Blizzard_AuctionHouseUI, the modern window WoW Forever loads) with the parts
-- the skin looks at. `fx.list()` builds one AuctionHouseItemListTemplate with a row and a head.
function S.auctionHouse(mk)
    local k = npcKit(mk)
    local fx = { kit = k, globals = k.globals, lists = {} }
    local function children(f, list)
        mk.w(f).GetChildren = function() return unpack(list) end
        return f
    end
    function fx.row()
        local cellText = k.text("Linen Cloth", 0.64, 0.21, 0.93)
        local cell = mk.frame("Frame", { Text = cellText, Icon = mk.tex(), IconBorder = mk.tex() })
        local money = mk.frame("Frame", { MoneyDisplay = mk.frame("Frame") })
        local row = mk.button("Button", { HighlightTexture = mk.tex(), SelectedHighlight = mk.tex() }, { "Normal" })
        children(row, { cell, money })
        return row, cell, money
    end
    function fx.list()
        local l = {}
        l.row, l.cell, l.money = fx.row()
        l.head = mk.button("Button", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex(), Arrow = mk.tex() })
        local hw = mk.w(l.head)
        function hw:SetNormalFontObject(o) self.normalFont = o end
        function hw:SetHighlightFontObject(o) self.highlightFont = o end
        l.heads = children(mk.frame("Frame"), { l.head })
        l.box = k.scrollBox({ l.row })
        l.frame = mk.frame("Frame", { Background = mk.tex(), NineSlice = mk.frame("Frame"), HeaderContainer = l.heads,
            ScrollBox = l.box, ScrollBar = k.scrollBar(), ResultsText = k.text("No results", 1, 0.82, 0),
            RefreshFrame = mk.frame("Frame", { RefreshButton = mk.button("Button", nil, { "Normal", "Pushed", "Highlight" }),
                TotalQuantity = k.text("12") }) })
        mk.w(l.frame).shown = true
        mk.w(l.frame).IsVisible = function(self) return self.shown end
        fx.lists[#fx.lists + 1] = l
        return l
    end
    local function aligned(keys)
        keys = keys or {}
        keys.Label = k.text("Label", 1, 0.82, 0)
        return mk.frame("Frame", keys)
    end
    local function largeBox() return mk.frame("EditBox", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex() }) end
    local function display() return mk.button("Button", { Background = mk.tex(), NineSlice = mk.frame("Frame"), Name = k.text("Item") }) end
    local function panel(keys)
        keys.Background, keys.NineSlice = mk.tex(), mk.frame("Frame")
        local f = mk.frame("Frame", keys)
        mk.w(f).shown = false
        mk.w(f).IsVisible = function(self) return self.shown end
        return f
    end
    -- Categories.
    fx.category = mk.button("Button", { NormalTexture = mk.tex(), HighlightTexture = mk.tex(), SelectedTexture = mk.tex(),
        Lines = mk.tex() })
    local cw = mk.w(fx.category)
    function cw:SetNormalFontObject(o) self.normalFont = o end
    function cw:SetHighlightFontObject(o) self.highlightFont = o end
    mk.w(fx.category.SelectedTexture).shown = false
    fx.categoryBox = k.scrollBox({ fx.category })
    fx.categories = panel({ ScrollBox = fx.categoryBox, ScrollBar = k.scrollBar() })
    mk.w(fx.categories).shown = true
    -- Search bar.
    fx.searchBox = mk.frame("EditBox", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex(), searchIcon = mk.tex() })
    fx.searchButton = k.panelButton("Search")
    fx.favorites = mk.button("Button", { Icon = mk.tex() }, { "Normal", "Pushed", "Highlight" })
    fx.filter = k.dropdown()
    fx.searchBar = mk.frame("Frame", { SearchBox = fx.searchBox, SearchButton = fx.searchButton,
        FavoritesSearchButton = fx.favorites, FilterButton = fx.filter })
    -- Browse results and the buy views.
    fx.browse = fx.list()
    fx.buyout, fx.bid, fx.back = k.panelButton("Buyout"), k.panelButton("Bid"), k.panelButton("Back")
    fx.bidGold = mk.frame("EditBox", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex() })
    fx.itemBuyList = fx.list()
    fx.itemBuy = mk.frame("Frame", { BackButton = fx.back, ItemDisplay = display(),
        BuyoutFrame = mk.frame("Frame", { BuyoutButton = fx.buyout }),
        BidFrame = mk.frame("Frame", { BidAmount = mk.frame("Frame", { gold = fx.bidGold }), BidButton = fx.bid }),
        ItemList = fx.itemBuyList.frame })
    fx.buyButton = k.panelButton("Buy")
    fx.buyQuantity = largeBox()
    fx.buyDisplay = panel({ ItemDisplay = display(), QuantityInput = aligned({ InputBox = fx.buyQuantity }),
        UnitPrice = aligned(), TotalPrice = aligned(), BuyButton = fx.buyButton })
    fx.commoditiesBuy = mk.frame("Frame", { BackButton = k.panelButton("Back"), BuyDisplay = fx.buyDisplay,
        ItemList = fx.list().frame })
    -- The sell view (a layout frame) with "Create Auction".
    fx.post = k.panelButton("Create Auction")
    fx.priceGold, fx.quantity, fx.max = largeBox(), largeBox(), k.panelButton("Max")
    fx.duration = k.dropdown()
    fx.check = mk.button("CheckButton", nil, { "Normal", "Pushed", "Highlight", "Checked" })
    fx.sellArt = { mk.tex(), mk.tex(), mk.tex() }
    fx.sellLabel = k.text("Create Auction", 1, 0.82, 0)
    fx.sell = panel({ CreateAuctionTabLeft = fx.sellArt[1], CreateAuctionTabMiddle = fx.sellArt[2],
        CreateAuctionTabRight = fx.sellArt[3], CreateAuctionLabel = fx.sellLabel, ItemDisplay = display(),
        QuantityInput = aligned({ InputBox = fx.quantity, MaxButton = fx.max }),
        PriceInput = aligned({ MoneyInputFrame = mk.frame("Frame", { GoldBox = fx.priceGold, SilverBox = largeBox(), CopperBox = largeBox() }) }),
        Duration = aligned({ Dropdown = fx.duration }), Deposit = aligned(), TotalPrice = aligned(),
        BuyoutModeCheckButton = fx.check, PostButton = fx.post })
    fx.sellList = fx.list()
    -- Auctions and bids.
    fx.subTab1, fx.subTab2 = k.tab(true, "Auctions"), k.tab(false, "Bids")
    fx.cancel = k.panelButton("Cancel Auction")
    fx.summaryRow = mk.button("Button", { Text = k.text("Linen"), Icon = mk.tex(), IconBorder = mk.tex(),
        SelectedHighlight = mk.tex() }, { "Highlight" })
    fx.summary = panel({ ScrollBox = k.scrollBox({ fx.summaryRow }), ScrollBar = k.scrollBar() })
    fx.allAuctions = fx.list()
    fx.auctions = mk.frame("Frame", { AuctionsTab = fx.subTab1, BidsTab = fx.subTab2, CancelAuctionButton = fx.cancel,
        SummaryList = fx.summary, AllAuctionsList = fx.allAuctions.frame, BidsList = fx.list().frame })
    -- Buy dialog and money line.
    fx.dialogArt = { mk.tex(), mk.tex() }
    fx.buyNow = k.panelButton("Buy Now")
    fx.dialog = mk.frame("Frame", { Border = mk.art(mk.frame("Frame", { Bg = mk.tex() }), fx.dialogArt),
        BuyNowButton = fx.buyNow, CancelButton = k.panelButton("Cancel"), OkayButton = k.panelButton("Okay") })
    fx.moneyEdge = mk.tex()
    fx.moneyInset = mk.art(mk.frame("Frame", { NineSlice = mk.frame("Frame"), Bg = mk.tex() }), { fx.moneyEdge })
    fx.money = mk.frame("Frame")
    fx.moneyBorder = mk.frame("Frame", { MoneyFrame = fx.money })
    fx.tab1, fx.tab2, fx.tab3 = k.tab(true, "Buy"), k.tab(false, "Sell"), k.tab(false, "Auctions")
    fx.win, fx.art = k.window({ Tabs = { fx.tab1, fx.tab2, fx.tab3 }, SearchBar = fx.searchBar, CategoriesList = fx.categories,
        BrowseResultsFrame = mk.frame("Frame", { ItemList = fx.browse.frame }), ItemBuyFrame = fx.itemBuy,
        CommoditiesBuyFrame = fx.commoditiesBuy, ItemSellFrame = fx.sell, ItemSellList = fx.sellList.frame,
        AuctionsFrame = fx.auctions, BuyDialog = fx.dialog, MoneyFrameInset = fx.moneyInset, MoneyFrameBorder = fx.moneyBorder })
    k.g("AuctionHouseFrame", fx.win)
    fx.title, fx.close = fx.win.TitleContainer.TitleText, fx.win.CloseButton
    return fx
end

-- Auctionator (third-party) inside Blizzard's auction house: tab buttons from Blizzard's template
-- and two panels built from the controls its tabs use.
function S.auctionator(mk)
    local k = npcKit(mk)
    local fx = { kit = k, globals = k.globals }
    local function children(f, list)
        mk.w(f).GetChildren = function() return unpack(list) end
        return f
    end
    local function kind(p, name)
        mk.w(p).IsObjectType = function(_, q) return q == name end
        return p
    end
    fx.tabs = {}
    for i, name in ipairs({ "Shopping", "Selling", "Cancelling", "Auctionator" }) do
        fx.tabs[i] = k.g("AuctionatorTabs_" .. name, k.tab(i == 1, name))
    end
    -- Shopping: search field, buttons, results listing, an inset, the lists column.
    fx.search = kind(mk.frame("EditBox", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex() }), "EditBox")
    fx.searchButton = k.panelButton("Search")
    fx.row = mk.button("Button", { HighlightTexture = mk.tex(), SelectedHighlight = mk.tex() }, { "Normal" })
    fx.head = mk.button("Button", { Arrow = mk.tex() })
    fx.headArt = mk.tex()
    mk.art(fx.head, { fx.headArt, fx.head.Arrow })
    fx.resultsBox = k.scrollBox({ fx.row })
    fx.listing = mk.frame("Frame", { HeaderContainer = children(mk.frame("Frame"), { fx.head }),
        ScrollArea = mk.frame("Frame", { ScrollBox = fx.resultsBox, ScrollBar = k.scrollBar() }),
        ResultsText = k.text("Nothing", 1, 0.82, 0) })
    fx.inset = mk.frame("Frame", { Bg = mk.tex(), NineSlice = mk.frame("Frame") })
    fx.listRow = mk.button("Button", { Bg = kind(mk.tex(), "Texture"), Highlight = kind(mk.tex(), "Texture"),
        Selected = kind(mk.tex(), "Texture"), Text = k.text("My list") })
    fx.listsBox = k.scrollBox({ fx.listRow })
    fx.listsBar = k.scrollBar()
    fx.lists = children(mk.frame("Frame", { ScrollBox = fx.listsBox, ScrollBar = fx.listsBar }), { fx.listsBox, fx.listsBar })
    fx.miniTab1, fx.miniTab2 = k.tab(true, "Lists"), k.tab(false, "Recents")
    fx.check = kind(mk.button("CheckButton", nil, { "Normal", "Pushed", "Highlight", "Checked" }), "CheckButton")
    fx.dropdown = k.dropdown()
    fx.forbidden = mk.frame("Frame", { NineSlice = mk.frame("Frame"), Bg = mk.tex() })
    mk.w(fx.forbidden).IsForbidden = function() return true end
    fx.goldLabel = k.text("Search", 1, 0.82, 0)
    fx.options = mk.art(children(mk.frame("Frame"), { fx.search, fx.searchButton, fx.check, fx.dropdown }), { fx.goldLabel })
    fx.shopping = k.g("AuctionatorShoppingFrame", children(mk.frame("Frame"),
        { fx.options, fx.listing, fx.inset, fx.lists, fx.miniTab1, fx.miniTab2, fx.forbidden }))
    mk.w(fx.shopping).shown = true
    -- Selling: an item square of the bag view, the post button.
    fx.square = mk.button("Button", { Icon = kind(mk.tex(), "Texture"), EmptySlot = mk.tex(), IconBorder = mk.tex(), Text = k.text("20") })
    fx.post, fx.skip = k.panelButton("Post"), k.panelButton("Skip")
    fx.sale = children(mk.frame("Frame", { PostButton = fx.post, SkipButton = fx.skip }), { fx.post, fx.skip })
    fx.selling = k.g("AuctionatorSellingFrame", children(mk.frame("Frame"), { fx.sale, fx.square }))
    mk.w(fx.selling).shown = false
    return fx
end

-- Chattynator 251 (third-party chat) under its theme "Blizzard" or, with `dark`, its default "Dark": one
-- window with tabs from a pool, symbol buttons, the resize grip and Blizzard's edit box.
function S.chattynator(mk, dark)
    local k = npcKit(mk)
    local fx = { kit = k, globals = k.globals, active = {} }
    local function children(f, list)
        mk.w(f).GetChildren = function() return unpack(list) end
        return f
    end
    function fx.tab(selected, plus)
        local art = { mk.tex(), mk.tex() }
        local glow = mk.tex()
        for _, r in ipairs(art) do mk.w(r).texture = "tab" end
        mk.w(glow).texture = "glow"
        local bg = mk.art(mk.frame("Frame", { glow = glow }), { art[1], art[2], glow })
        local keys = { background = bg, selected = selected, isDraggable = not plus }
        if dark then
            keys.background = nil
            keys.Left, keys.Middle, keys.LeftFlash = art[1], art[2], glow
        end
        local t = mk.button("Button", keys)
        local w = mk.w(t)
        -- The name's room is measured by Chattynator in its own font.
        local fs = mk.text()
        mk.w(fs).w = 80
        fx.names = fx.names or {}
        fx.names[t] = fs
        function w:GetFontString() return fs end
        function w:SetNormalFontObject(o) self.normalFont = o end
        function w:SetHighlightFontObject(o) self.highlightFont = o end
        fx.active[#fx.active + 1] = t
        return t, art, glow
    end
    fx.tab1, fx.tabArt, fx.glow = fx.tab(true)
    fx.tab2 = fx.tab(false)
    local pool = {}
    function pool:EnumerateActive()
        local i = 0
        return function() i = i + 1 return fx.active[i] end
    end
    fx.bgArt = { mk.tex(), mk.tex() }
    for _, r in ipairs(fx.bgArt) do mk.w(r).texture = "border" end
    fx.copy = mk.button("Button", { Icon = mk.tex() }, not dark and { "Normal", "Pushed", "Highlight" } or { "Normal", "Pushed" })
    mk.w(fx.copy.Icon).texture = "copy"
    -- Blizzard's channel button: Chattynator changes its picture with the voice state.
    fx.voice = k.g("ChatFrameChannelButton", mk.button("Button", { Icon = mk.tex() }, { "Normal", "Pushed" }))
    mk.w(fx.voice.Icon).texture = "channels"
    for _, icon in ipairs({ fx.copy.Icon, fx.voice.Icon }) do
        mk.w(icon).GetTexture = function(self) return self.texture end
    end
    fx.channels = mk.button("Button", nil, { "Normal" })  -- Blizzard's own button, no Icon
    fx.gripArt = mk.tex()
    mk.w(fx.gripArt).texture = "resize"
    fx.grip = dark and mk.art(mk.button("Button"), { fx.gripArt }) or mk.button("Button", nil, { "Normal", "Pushed", "Highlight" })
    fx.bgDark = mk.tex()
    fx.wrapper = mk.frame("Frame")
    fx.win = mk.frame("Frame", { ScrollingMessagesWrapper = fx.wrapper,
        background = dark and fx.bgDark or mk.art(mk.frame("Frame"), fx.bgArt),
        TabsBar = mk.frame("Frame", { tabsPool = pool }),
        ButtonsBar = children(mk.frame("Frame"), { fx.copy, fx.channels, fx.voice }), resizeWidget = fx.grip })
    fx.forbidden = mk.frame("Frame", { ScrollingMessagesWrapper = mk.frame("Frame") })
    mk.w(fx.forbidden).IsForbidden = function() return true end
    fx.holder = children(mk.frame("Frame"), { fx.win, fx.forbidden, mk.frame("Frame") })
    fx.api = { API = { GetHyperlinkHandler = function() return fx.holder end } }
    fx.box = k.g("ChatFrame1EditBox", mk.frame("EditBox"))
    fx.left, fx.focus = k.g("ChatFrame1EditBoxLeft", mk.tex()), k.g("ChatFrame1EditBoxFocusLeft", mk.tex())
    return fx
end

-- Baganator (third-party, version 879): its public skin interface and one region of every kind it reports.
function S.baganator(mk, current)
    local k = npcKit(mk)
    local fx = { kit = k, listeners = {}, frames = {} }
    fx.api = { API = { Skins = {
        GetCurrentSkin = function() return current end,
        GetAllFrames = function() return fx.frames end,
        RegisterListener = function(fn) fx.listeners[#fx.listeners + 1] = fn end,
    } } }
    function fx.report(kind, region, tags)
        for _, fn in ipairs(fx.listeners) do fn({ regionType = kind, region = region, tags = tags }) end
    end
    -- ButtonFrameTemplate with Baganator's symbol buttons in the head.
    fx.nine = { mk.tex(), mk.tex() }
    fx.win, fx.art = k.window()
    mk.art(fx.win.NineSlice, fx.nine)
    for _, r in ipairs({ fx.art.Bg, fx.art.TopTileStreaks, fx.art.TitleBg, fx.nine[1], fx.nine[2] }) do mk.w(r).texture = "art" end
    fx.title, fx.close = fx.win.TitleContainer.TitleText, fx.win.CloseButton
    -- A bag window with Baganator's view buttons on the left and its settings button on the right.
    fx.views = { mk.button("Button"), mk.button("Button"), mk.button("Button") }
    fx.customise = mk.button("Button")
    -- They are direct children of the window, not fields of it, and arrive after it by their tags.
    -- Unreported parts: money line, the warband bank with its money and checkbox.
    fx.money, fx.warbandMoney = k.text("12"), k.text("345")
    fx.reagents = mk.button("CheckButton", { Text = k.text("Reagents") }, { "Normal", "Pushed", "Highlight", "Checked" })
    fx.bags = k.window({ CloseButton = fx.close, CurrencyWidget = mk.frame("Frame", { Money = fx.money }),
        Warband = mk.frame("Frame", { Money = fx.warbandMoney, IncludeReagentsCheckbox = fx.reagents }) })
    function fx.headButtons()
        for _, b in ipairs({ fx.views[1], fx.views[2], fx.views[3], fx.customise }) do
            mk.w(b).GetParent = function() return fx.bags end
        end
        fx.report("IconButton", fx.views[1], { "bank" })
        fx.report("IconButton", fx.views[2], { "allCharacters" })
        fx.report("IconButton", fx.views[3], { "bagSlots" })
        fx.report("IconButton", fx.customise, { "customise" })
    end
    -- An item place: Blizzard's protected container button with Baganator's empty-slot art.
    fx.item = mk.button("ItemButton", { icon = mk.tex(), IconBorder = mk.tex(), SlotBackground = mk.tex() }, { "Normal" })
    mk.w(fx.item).protected = true
    fx.early = k.panelButton("Deposit")
    fx.icon = k.panelButton("")
    mk.w(fx.icon).Icon = nil
    fx.iconArt = mk.tex()
    fx.iconButton = mk.button("Button", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex(), Icon = fx.iconArt,
        Icon2 = mk.tex() }, { "Highlight" })
    fx.search = mk.frame("EditBox", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex(), searchIcon = mk.tex() })
    fx.tab1, fx.tab2 = k.tab(true, "Character"), k.tab(false, "Warband")
    fx.side = mk.button("Button", { Background = mk.tex(), SelectedTexture = mk.tex(), Icon = mk.tex() }, { "Highlight" })
    mk.w(fx.side.SelectedTexture).shown = false
    fx.bar = k.scrollBar()
    fx.divider = mk.tex()
    fx.label = mk.button("Button")
    fx.head = mk.button("Button", { arrow = mk.tex() })
    for _, b in ipairs({ fx.label, fx.head }) do
        local w = mk.w(b)
        function w:SetNormalFontObject(o) self.normalFont = o end
        function w:SetHighlightFontObject(o) self.highlightFont = o end
    end
    fx.corner = k.text("489", 0.64, 0.21, 0.93)
    mk.w(fx.corner).font = { "Fonts\\ARIALN.TTF", 12, "OUTLINE" }
    fx.dropdown = k.dropdown()
    fx.dialog = mk.frame("Frame", { NineSlice = mk.frame("Frame"), text = k.text("Sure?") })
    fx.dialogBg = mk.tex()
    mk.art(fx.dialog, { fx.dialogBg, fx.dialog.text })
    fx.forbidden = mk.button("ItemButton", { icon = mk.tex(), SlotBackground = mk.tex() })
    mk.w(fx.forbidden).IsForbidden = function() return true end
    return fx
end

function S.foreverMerchant(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, items = {}, kit = k }
    local function item(name)
        local nameFrame, slot = k.g(name .. "NameFrame", mk.tex()), mk.tex()
        local label = k.text("Item", 1, 0.82, 0)  -- Blizzard's gold fallback
        local button = mk.button("ItemButton", { icon = mk.tex(), IconBorder = mk.tex() }, { "Normal" })
        local f = k.g(name, mk.frame("Frame", { SlotTexture = slot, Name = label, ItemButton = button }))
        mk.art(f, { slot, nameFrame, label })
        fx.items[#fx.items + 1] = f
        return f
    end
    for i = 1, 12 do item("MerchantItem" .. i) end
    fx.buyback = item("MerchantBuyBackItem")
    local function iconButton(name)
        local slot, icon = mk.tex(), mk.tex()
        local b = k.g(name, mk.button("Button", { Icon = icon }, { "Pushed", "Highlight" }))
        mk.art(b, { slot, icon, b:GetPushedTexture(), b:GetHighlightTexture() })
        return b, slot
    end
    fx.repairAll, fx.repairSlot = iconButton("MerchantRepairAllButton")
    fx.repairItem = iconButton("MerchantRepairItemButton")
    fx.repairGuild = iconButton("MerchantGuildBankRepairButton")
    fx.junk = iconButton("MerchantSellAllJunkButton")
    mk.w(fx.junk).shown = false
    local function pageButton(name, word)
        local bg, label = mk.tex(), k.text(word)
        local b = k.g(name, mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }))
        mk.art(b, { label, bg, b:GetNormalTexture(), b:GetPushedTexture(), b:GetDisabledTexture(), b:GetHighlightTexture() })
        return b, bg, label
    end
    fx.prev, fx.prevBg, fx.prevWord = pageButton("MerchantPrevPageButton", "Prev")
    fx.next = pageButton("MerchantNextPageButton", "Next")
    fx.pageText = k.g("MerchantPageText", k.text("Page 1 of 2"))
    fx.tab1, fx.tab2 = k.g("MerchantFrameTab1", k.tab(true, "Merchant")), k.g("MerchantFrameTab2", k.tab(false, "Buyback"))
    fx.quiet = {}
    for _, name in ipairs({ "MerchantMoneyInset", "MerchantMoneyBg", "MerchantExtraCurrencyInset", "MerchantExtraCurrencyBg" }) do
        local edge = mk.tex()
        local f = k.g(name, mk.frame("Frame", { NineSlice = mk.frame("Frame"), Bg = mk.tex() }))
        mk.art(f, { edge })
        fx.quiet[name] = { frame = f, edge = edge }
    end
    fx.money = k.g("MerchantMoneyFrame", mk.frame("Frame"))
    fx.portrait, fx.buybackBg, fx.bottomBorder = mk.tex(), mk.tex(), mk.tex()
    fx.filter = k.dropdown()
    fx.win, fx.art = k.window({ FilterDropdown = fx.filter }, { fx.portrait, fx.buybackBg, fx.bottomBorder })
    k.g("MerchantFrame", fx.win)
    fx.title, fx.close = fx.win.TitleContainer.TitleText, fx.win.CloseButton
    return fx
end

-- The mailbox (Blizzard_MailFrame/MailFrame.xml, the mainline window WoW Forever loads): MailFrame
-- with InboxFrame (MailItem1..7, page arrows, "open all"), SendMailFrame (fields, text area,
-- attachments, money, postage) and OpenMailFrame (the opened letter with invoice). Border pieces
-- of the edit boxes are named textures without keys, as in Blizzard's XML.
function S.foreverMail(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, kit = k, rows = {}, send = {}, open = {} }
    local function font(name, r, g, b)
        local f = CreateFont(name)
        _G[name] = nil
        f.name, f.tc = name, { r, g, b, 1 }
        function f:GetTextColor() return self.tc[1], self.tc[2], self.tc[3], self.tc[4] end
        return k.g(name, f)
    end
    fx.paperInk = font("MailTextFontNormal", 0.18, 0.12, 0.06)
    fx.white, fx.red = font("NumberFontNormalRight", 1, 1, 1), font("NumberFontNormalRightRed", 1, 0.1, 0.1)
    local function scroll(name, left, right)
        local l, r = k.g(left, mk.tex()), k.g(right, mk.tex())
        local f = k.g(name, mk.frame("ScrollFrame", { ScrollBar = k.scrollBar() }))
        mk.art(f, { l, r })
        return f, l, r
    end
    -- Inbox ------------------------------------------------------------------------------------
    local function mailItem(i, read)
        local name = "MailItem" .. i
        local art = { mk.tex(), mk.tex(), mk.tex() }
        local sender, subject = k.g(name .. "Sender", k.text("Sender", 1, 0.82, 0)), k.g(name .. "Subject", k.text("Subject", 1, 1, 1))
        local slot, cod, codBg = k.g(name .. "ButtonSlot", mk.tex()), k.g(name .. "ButtonCOD", k.text("C.O.D.")),
            k.g(name .. "ButtonCODBackground", mk.tex())
        local b = k.g(name .. "Button", mk.button("CheckButton", { Icon = mk.tex(), IconBorder = mk.tex(),
            IconOverlay = mk.tex(), IconOverlay2 = mk.tex() }, { "Highlight", "Checked" }))
        mk.art(b, { slot, b.Icon, b.IconBorder, cod, codBg, b.IconOverlay, b.IconOverlay2, b:GetHighlightTexture(), b:GetCheckedTexture() })
        local bw = mk.w(b)
        bw.checked = false
        function bw:GetChecked() return self.checked end
        mk.w(b.Icon).IsDesaturated = function(self) return self.desat == true end
        mk.w(b.Icon).desat = read
        local expireText = k.text("|cff20ff203 d|r")
        local expire = k.g(name .. "ExpireTime", mk.button("Button"))
        mk.w(expire).GetFontString = function() return expireText end
        local f = k.g(name, mk.frame("Frame", { Button = b }))
        mk.art(f, { art[1], art[2], art[3], sender, subject })
        fx.rows[i] = { frame = f, button = b, art = art, sender = sender, subject = subject, slot = slot, cod = cod,
            codBg = codBg, expire = expire, expireText = expireText }
    end
    for i = 1, 7 do mailItem(i, i > 2) end  -- two unread letters, five read ones
    local function pageButton(word)
        local label = k.text(word)
        local b = mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" })
        mk.art(b, { label, b:GetNormalTexture(), b:GetPushedTexture(), b:GetDisabledTexture(), b:GetHighlightTexture() })
        return b, label
    end
    fx.prev, fx.prevWord = pageButton("Prev")
    fx.next = pageButton("Next")
    fx.openAll = k.g("OpenAllMail", k.panelButton("Open All Mail"))
    fx.inboxBg = k.g("InboxFrameBg", mk.tex())
    fx.tooMuch = k.g("InboxTooMuchMailText", k.text("Too much mail", 1, 0.82, 0))
    fx.inbox = k.g("InboxFrame", mk.frame("Frame", { PrevPageButton = fx.prev, NextPageButton = fx.next, OpenAllMail = fx.openAll }))
    mk.art(fx.inbox, { fx.inboxBg })
    -- Send mail --------------------------------------------------------------------------------
    local sm = fx.send
    local function editBox(name, labelText)
        local label = labelText and k.text(labelText, 1, 0.82, 0)
        local pieces = { k.g(name .. "Left", mk.tex()), k.g(name .. "Middle", mk.tex()), k.g(name .. "Right", mk.tex()) }
        local box = k.g(name, mk.frame("EditBox"))
        mk.art(box, label and { label, pieces[1], pieces[2], pieces[3] } or pieces)
        return box, pieces, label
    end
    sm.name, sm.namePieces, sm.nameLabel = editBox("SendMailNameEditBox", "To:")
    sm.subject = editBox("SendMailSubjectEditBox", "Subject:")
    sm.body = k.g("SendMailBodyEditBox", mk.frame("EditBox"))
    sm.scroll, sm.paperLeft, sm.paperRight = scroll("SendMailScrollFrame", "SendStationeryBackgroundLeft", "SendStationeryBackgroundRight")
    sm.attachments = {}
    for i = 1, 16 do
        local bg = mk.tex()
        local b = k.g("SendMailAttachment" .. i, mk.button("Button", { IconBorder = mk.tex(), IconOverlay = mk.tex(),
            IconOverlay2 = mk.tex(), Count = k.text("") }, { "Highlight" }))
        mk.art(b, { bg, b.Count, b.IconBorder, b.IconOverlay, b.IconOverlay2, b:GetHighlightTexture() })
        sm.attachments[i] = { button = b, bg = bg }
    end
    sm.moneyText = k.g("SendMailMoneyText", k.text("Amount:", 1, 0.82, 0))
    local coins = {}
    for _, key in ipairs({ "gold", "silver", "copper" }) do
        local left, right, middle, coin = mk.tex(), mk.tex(), mk.tex(), mk.tex()
        local box = mk.frame("EditBox", { left = left, right = right, texture = coin, label = k.text("") })
        mk.art(box, { left, right, middle, coin })
        coins[key] = box
        sm[key] = { box = box, left = left, middle = middle, coin = coin }
    end
    sm.money = k.g("SendMailMoney", mk.frame("Frame", coins))
    local function radio(name, text, r, g, b)
        local label = k.g(name .. "Text", k.text(text, r, g, b))
        return k.g(name, mk.button("CheckButton", { text = label }, { "Normal", "Highlight", "Checked" })), label
    end
    sm.sendMoney, sm.sendMoneyText = radio("SendMailSendMoneyButton", "Send Money", 1, 0.82, 0)
    sm.cod, sm.codText = radio("SendMailCODButton", "C.O.D.", 0.5, 0.5, 0.5)  -- grey: no attachment yet
    local function moneyFrame(name, labelText)
        local keys = {}
        for _, key in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do
            local b = mk.button("Button")
            local w = mk.w(b)
            w.normalFont = fx.white
            function w:GetNormalFontObject() return self.normalFont end
            function w:SetNormalFontObject(o) self.normalFont = o end
            keys[key] = b
        end
        local f = k.g(name, mk.frame("Frame", keys))
        local label = labelText and k.text(labelText, 1, 0.82, 0)
        if label then mk.art(f, { label }) end
        return f, label
    end
    sm.cost, sm.costLabel = moneyFrame("SendMailCostMoneyFrame", "Postage:")
    sm.own = moneyFrame("SendMailMoneyFrame")
    sm.quiet = {}
    for _, name in ipairs({ "SendMailMoneyInset", "SendMailMoneyBg" }) do
        local edge = mk.tex()
        local f = k.g(name, mk.frame("Frame", { NineSlice = mk.frame("Frame"), Bg = mk.tex() }))
        mk.art(f, { edge })
        sm.quiet[name] = { frame = f, edge = edge }
    end
    sm.cancel = k.g("SendMailCancelButton", k.panelButton("Cancel"))
    sm.sendButton = k.g("SendMailMailButton", k.panelButton("Send"))
    sm.errorText = k.g("SendMailErrorText", k.text("Too much", 1, 0.1, 0.1))
    sm.errorCoin = k.g("SendMailErrorCoin", mk.tex())
    sm.bars = { mk.tex(), mk.tex(), mk.tex(), mk.tex() }
    sm.frame = k.g("SendMailFrame", mk.frame("Frame"))
    mk.art(sm.frame, { sm.errorText, sm.errorCoin, sm.bars[1], sm.bars[2], sm.bars[3], sm.bars[4] })
    mk.w(sm.frame).shown = false
    -- The window --------------------------------------------------------------------------------
    fx.tab1, fx.tab2 = k.g("MailFrameTab1", k.tab(true, "Inbox")), k.g("MailFrameTab2", k.tab(false, "Send Mail"))
    fx.portrait, fx.barBorder = mk.tex(), mk.tex()
    fx.win, fx.art = k.window({ InboxFrame = fx.inbox, SendMail = sm.frame }, { fx.portrait, fx.barBorder })
    k.g("MailFrame", fx.win)
    fx.title, fx.close = fx.win.TitleContainer.TitleText, fx.win.CloseButton
    -- The opened letter -------------------------------------------------------------------------
    local om = fx.open
    om.senderLabel = k.g("OpenMailSenderLabel", k.text("From:", 1, 1, 1))
    om.subjectLabel = k.g("OpenMailSubjectLabel", k.text("Subject:", 1, 1, 1))
    om.subject = k.g("OpenMailSubject", k.text("Hello", 1, 0.82, 0))
    om.senderName = k.text("Someone", 1, 0.82, 0)
    om.sender = k.g("OpenMailSender", mk.frame("Frame", { Name = om.senderName }))
    om.hint = k.g("OpenMailAttachmentText", k.text("No attachments", 0.5, 0.5, 0.5))
    om.scroll, om.paperLeft, om.paperRight = scroll("OpenMailScrollFrame", "OpenStationeryBackgroundLeft", "OpenStationeryBackgroundRight")
    om.body = k.g("OpenMailBodyText", mk.frame("SimpleHTML"))
    mk.w(om.body).SetTextColor = function(self, kind, r, g, b) self.htmlColor = { kind, r, g, b } end
    om.invoice = {}
    for _, name in ipairs({ "OpenMailInvoiceItemLabel", "OpenMailInvoicePurchaser", "OpenMailInvoiceSalePrice",
        "OpenMailInvoiceDeposit", "OpenMailInvoiceHouseCut", "OpenMailInvoiceAmountReceived", "OpenMailInvoiceNotYetSent",
        "OpenMailInvoiceMoneyDelay" }) do
        om.invoice[name] = k.g(name, k.text(name, 0.18, 0.12, 0.06))
    end
    om.line = k.g("OpenMailArithmeticLine", mk.tex())
    om.invoiceFrame = k.g("OpenMailInvoiceFrame", mk.frame("Frame"))
    om.signs = {}
    for _, name in ipairs({ "OpenMailTransactionAmountMoneyFrame", "OpenMailDepositMoneyFrame", "OpenMailHouseCutMoneyFrame",
        "OpenMailSalePriceMoneyFrame" }) do
        local sign = k.text("+", 0.18, 0.12, 0.06)
        om.signs[name] = sign
        mk.art(k.g(name, mk.frame("Frame")), { sign })
    end
    om.paidText, om.separator, om.paidSign = k.text("Commission paid", 0.18, 0.12, 0.06), mk.tex(), k.text("-", 0.18, 0.12, 0.06)
    local paidMoney = mk.frame("Frame")
    mk.art(paidMoney, { om.paidSign })
    om.opening = k.text("Order", 0.18, 0.12, 0.06)
    om.consortium = k.g("ConsortiumMailFrame", mk.frame("Frame", { OpeningText = om.opening, CrafterText = k.text("By"),
        CommissionReceived = k.text("Enclosed"), CrafterNote = k.text("Note"), ConsortiumNote = k.text("Note"),
        CommissionPaidDisplay = mk.frame("Frame", { CommissionPaidText = om.paidText, Separator = om.separator,
            MoneyDisplayFrame = paidMoney }) }))
    local function itemButton(name)
        local b = k.g(name, mk.button("ItemButton", { icon = mk.tex(), IconBorder = mk.tex(), Count = k.text("") }, { "Normal", "Highlight" }))
        mk.w(b).name = name
        return b
    end
    om.letter, om.moneyButton = itemButton("OpenMailLetterButton"), itemButton("OpenMailMoneyButton")
    om.attachments = {}
    for i = 1, 16 do om.attachments[i] = itemButton("OpenMailAttachmentButton" .. i) end
    om.spam = k.g("OpenMailReportSpamButton", k.panelButton("Report Spam"))
    om.cancel = k.g("OpenMailCancelButton", k.panelButton("Close"))
    om.delete = k.g("OpenMailDeleteButton", k.panelButton("Delete"))
    om.reply = k.g("OpenMailReplyButton", k.panelButton("Reply"))
    om.portrait, om.bar = mk.tex(), mk.tex()
    om.win, om.art = k.window({ ScrollFrame = om.scroll, ReplyButton = om.reply, DeleteButton = om.delete,
        ReportSpamButton = om.spam, CancelButton = om.cancel }, { om.portrait, om.bar, om.hint, om.senderLabel, om.subjectLabel, om.subject })
    k.g("OpenMailFrame", om.win)
    om.title, om.close = om.win.TitleContainer.TitleText, om.win.CloseButton
    return fx
end

-- The bank (Blizzard_UIPanels_Game: Mainline/BankFrameTemplates.xml for the whole family, WoW
-- Forever's window from Camelot/BankFrame.xml): BankFrame with BankPanel, pooled item buttons as
-- children of the panel, Forever's pooled side tabs and bag slots as children of the window.
-- Retail's parts (tab system, head, deposit row, symbol tabs) are in the same stand-in, so one
-- fixture covers both clients.
function S.foreverBank(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, kit = k, items = {}, bags = {}, pages = {}, symbolTabs = {} }
    local function children(f, list)
        mk.w(f).GetChildren = function() return unpack(list) end
        return f
    end
    local function font(name, r, g, b)
        local f = CreateFont(name)
        _G[name] = nil
        f.name, f.tc = name, { r, g, b, 1 }
        function f:GetTextColor() return self.tc[1], self.tc[2], self.tc[3], self.tc[4] end
        return k.g(name, f)
    end
    fx.white, fx.red = font("NumberFontNormalRight", 1, 1, 1), font("NumberFontNormalRightRed", 1, 0.1, 0.1)
    local function moneyDisplay()
        local keys = {}
        for _, key in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do
            local b = mk.button("Button")
            local w = mk.w(b)
            w.normalFont = fx.white
            function w:GetNormalFontObject() return self.normalFont end
            function w:SetNormalFontObject(o) self.normalFont = o end
            keys[key] = b
        end
        return mk.frame("Frame", keys)
    end
    function fx.item()
        return mk.button("ItemButton", { icon = mk.tex(), IconBorder = mk.tex(), Background = mk.tex(),
            IconQuestTexture = mk.tex(), BagIndicator = mk.tex(), searchOverlay = mk.tex(), Cooldown = mk.frame("Cooldown"),
            Count = k.text("20") }, { "Normal", "Highlight" })
    end
    for i = 1, 8 do fx.items[i] = fx.item() end
    fx.forbidden = fx.item()
    mk.w(fx.forbidden).IsForbidden = function() return true end
    for i = 1, 6 do
        fx.bags[i] = mk.button("ItemButton", { icon = mk.tex(), IconBorder = mk.tex(), Background = mk.tex(),
            DisabledOverlay = mk.tex(), HighlightTexture = mk.tex(), Cooldown = mk.frame("Cooldown") }, { "Normal" })
    end
    for i = 1, 3 do
        local t = mk.frame("Frame", { Background = mk.tex(), SelectedTexture = mk.tex(), Icon = mk.tex(), HighlightTexture = mk.tex() })
        mk.w(t.SelectedTexture).shown = i == 1
        fx.pages[i] = t
    end
    local function symbolTab()
        local t = mk.button("Button", { Border = mk.tex(), Icon = mk.tex(), SearchOverlay = mk.tex(), SelectedTexture = mk.tex() }, { "Highlight" })
        fx.symbolTabs[#fx.symbolTabs + 1] = t
        return t
    end
    symbolTab()
    fx.purchaseTab = symbolTab()
    -- Prompts.
    local function promptFrame(withCost)
        local art = { mk.tex(), mk.tex(), mk.tex() }
        local keys = { Title = k.text("Title"), PromptText = k.text("Text", 1, 1, 1), Background = art[1] }
        local p = { art = art }
        if withCost then
            p.cost, p.buy = moneyDisplay(), k.panelButton("Purchase")
            p.costLabel = k.text("Cost:", 1, 0.82, 0)
            keys.TabCostFrame = mk.frame("Frame", { MoneyDisplay = p.cost, PurchaseButton = p.buy, TabCost = p.costLabel })
        end
        p.frame = mk.frame("Frame", keys)
        mk.art(p.frame, { art[1], art[2], art[3], keys.Title, keys.PromptText })
        return p
    end
    fx.purchase, fx.lock = promptFrame(true), promptFrame(false)
    -- The panel.
    fx.sort = mk.button("Button", nil, { "Normal", "Pushed", "Highlight" })
    fx.moneyEdge = mk.tex()
    fx.moneyBorder = mk.frame("Frame", { NineSlice = mk.frame("Frame"), Bg = mk.tex() })
    mk.art(fx.moneyBorder, { fx.moneyEdge })
    fx.withdraw, fx.deposit = k.panelButton("Withdraw"), k.panelButton("Deposit")
    fx.accountMoney = moneyDisplay()
    fx.bagCost, fx.bagBuy = moneyDisplay(), k.panelButton("Purchase")
    fx.headText = k.text("Tab 1", 1, 1, 1)
    fx.depositAll = k.panelButton("Deposit All")
    fx.reagents = mk.button("CheckButton", { Text = k.text("Include reagents", 1, 0.82, 0) }, { "Normal", "Pushed", "Checked", "Highlight" })
    fx.panel = mk.frame("Frame", { NineSlice = mk.frame("Frame"), EdgeShadows = mk.frame("Frame"), AutoSortButton = fx.sort,
        MoneyFrame = mk.frame("Frame", { Border = fx.moneyBorder, MoneyDisplay = fx.accountMoney, WithdrawButton = fx.withdraw,
            DepositButton = fx.deposit }),
        PurchaseTab = fx.purchaseTab, PurchasePrompt = fx.purchase.frame, LockPrompt = fx.lock.frame,
        TabSettingsMenu = mk.frame("Frame"), MoneyDisplay = fx.bagCost, PurchaseButton = fx.bagBuy,
        Header = mk.frame("Frame", { Text = fx.headText }),
        AutoDepositFrame = mk.frame("Frame", { DepositButton = fx.depositAll, IncludeReagentsCheckbox = fx.reagents }) })
    fx.panelKids = { fx.panel.MoneyFrame, fx.sort, fx.panel.NineSlice, fx.panel.EdgeShadows, fx.purchaseTab, fx.purchase.frame,
        fx.lock.frame, fx.panel.TabSettingsMenu, fx.symbolTabs[1], fx.forbidden }
    for _, b in ipairs(fx.items) do fx.panelKids[#fx.panelKids + 1] = b end
    mk.w(fx.panel).GetChildren = function() return unpack(fx.panelKids) end
    -- The window.
    fx.search = mk.frame("EditBox", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex(), searchIcon = mk.tex(),
        Instructions = k.text("Search", 0.5, 0.5, 0.5) })
    fx.bagText, fx.bagCostLabel = k.text("Bag slots:", 1, 0.82, 0), k.text("Cost:", 1, 0.82, 0)
    fx.background, fx.divider = mk.tex(), mk.tex()
    fx.tab1, fx.tab2 = k.tab(true, "Bank"), k.tab(false, "Warband Bank")
    fx.win, fx.art = k.window({ BankPanel = fx.panel, BankItemSearchBox = fx.search, BagText = fx.bagText, BagCost = fx.bagCostLabel,
        Background = fx.background, TabSystem = mk.frame("Frame", { tabs = { fx.tab1, fx.tab2 } }) },
        { fx.background, fx.divider, fx.bagText, fx.bagCostLabel })
    local kids = { fx.panel, fx.search, fx.win.CloseButton }
    for _, list in ipairs({ fx.bags, fx.pages }) do
        for _, f in ipairs(list) do kids[#kids + 1] = f end
    end
    children(fx.win, kids)
    k.g("BankFrame", fx.win)
    fx.title, fx.close = fx.win.TitleContainer.TitleText, fx.win.CloseButton
    return fx
end

-- The guild bank (Blizzard_GuildBankUI/Mainline/Blizzard_GuildBankUI.xml, the file WoW Forever
-- loads): GuildBankFrame as a BasicFrameTemplate (frame art as textures of the window, an empty
-- TitleText), the emblem, seven columns of 14 item buttons, eight bank tabs (a frame with tab art
-- and a check button), four panel tabs, title and limit on gold bands, the money row, the purchase
-- page, the log (ScrollingMessageFrame), the info text, the search box and the popup for name and
-- symbol (IconSelectorPopupFrameTemplate).
function S.foreverGuildBank(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, kit = k, slots = {}, columns = {}, bankTabs = {}, tabs = {}, asked = 0 }
    local function font(name, r, g, b)
        local f = CreateFont(name)
        _G[name] = nil
        f.name, f.tc = name, { r, g, b, 1 }
        function f:GetTextColor() return self.tc[1], self.tc[2], self.tc[3], self.tc[4] end
        return k.g(name, f)
    end
    fx.white, fx.red = font("NumberFontNormalRight", 1, 1, 1), font("NumberFontNormalRightRed", 1, 0.1, 0.1)
    local function moneyDisplay()
        local keys = {}
        for _, key in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do
            local b = mk.button("Button")
            local w = mk.w(b)
            w.normalFont = fx.white
            function w:GetNormalFontObject() return self.normalFont end
            function w:SetNormalFontObject(o) self.normalFont = o end
            keys[key] = b
        end
        return mk.frame("Frame", keys)
    end
    -- Columns and item buttons. Every look at a button is counted (fx.asked): IsForbidden is the
    -- first thing a skin asks.
    for c = 1, 7 do
        local buttons = {}
        for i = 1, 14 do
            local b = mk.button("ItemButton", { icon = mk.tex(), IconBorder = mk.tex(), searchOverlay = mk.tex(),
                ItemContextOverlay = mk.tex(), Count = k.text("20") }, { "Normal", "Pushed", "Highlight" })
            mk.w(b).IsForbidden = function() fx.asked = fx.asked + 1 return false end
            buttons[i] = b
            fx.slots[#fx.slots + 1] = b
        end
        local bg = mk.tex()
        fx.columns[c] = mk.art(mk.frame("Frame", { Background = bg, Buttons = buttons }), { bg })
    end
    -- The bank's tabs: 1 chosen, 2 plain, 3 not viewable (disabled, grey symbol), 4 the tab to buy.
    for i = 1, 8 do
        local art = mk.tex()
        local b = mk.button("CheckButton", { IconTexture = mk.tex(), Count = k.text(""), SearchOverlay = mk.tex() },
            { "Normal", "Pushed", "Highlight", "Checked" })
        local w = mk.w(b)
        w.checked = i == 1
        function w:GetChecked() return self.checked end
        function w:SetDesaturation(v) self.desaturation = v end
        local t = mk.art(mk.frame("Frame", { Button = b }), { art })
        mk.w(t).shown = i <= 4
        fx.bankTabs[i] = { frame = t, button = b, art = art }
        k.g("GuildBankTab" .. i, t)
    end
    mk.w(fx.bankTabs[3].button).enabled = false
    mk.w(fx.bankTabs[3].button.IconTexture).desaturation = 1
    for i, text in ipairs({ "Guild Bank", "Log", "Money Log", "Info" }) do
        fx.tabs[i] = k.g("GuildBankFrameTab" .. i, k.tab(i == 1, text))
    end
    -- Money row.
    fx.moneyEdge = { mk.tex(), mk.tex(), mk.tex() }
    fx.moneyLimit, fx.moneyUnlimited = k.text("Available:", 1, 0.82, 0), k.text("Unlimited", 1, 1, 1)
    fx.moneyBG = mk.frame("Frame", { LimitLabel = fx.moneyLimit, UnlimitedLabel = fx.moneyUnlimited })
    mk.art(fx.moneyBG, { fx.moneyEdge[1], fx.moneyEdge[2], fx.moneyEdge[3], fx.moneyLimit, fx.moneyUnlimited })
    fx.bankMoney, fx.withdrawMoney = moneyDisplay(), moneyDisplay()
    fx.deposit, fx.withdraw = k.panelButton("Deposit"), k.panelButton("Withdraw")
    -- Purchase page.
    fx.cost, fx.buy = k.g("GuildBankFrameTabCostMoneyFrame", moneyDisplay()), k.panelButton("Purchase")
    fx.costLabel = k.g("GuildBankFrameTabCost", k.text("Cost:", 1, 0.82, 0))
    fx.buyText, fx.bought = k.text("Do you wish to purchase a tab?", 1, 1, 1), k.text("2/8 tabs", 1, 1, 1)
    fx.buyInfo = mk.frame("Frame", { TabText = fx.buyText, PurchasedText = fx.bought, PurchaseButton = fx.buy })
    mk.w(fx.buyInfo).shown = false
    -- Log and info.
    fx.messages, fx.logBar = mk.frame("ScrollingMessageFrame"), k.scrollBar()
    fx.log = mk.frame("Frame", { MessageFrame = fx.messages, ScrollBar = fx.logBar })
    fx.save, fx.infoBar = k.g("GuildBankInfoSaveButton", k.panelButton("Save Changes")), k.scrollBar()
    fx.infoBox = k.g("GuildBankTabInfoEditBox", mk.frame("EditBox"))
    fx.info = k.g("GuildBankInfo", mk.frame("Frame", { SaveButton = fx.save,
        ScrollFrame = mk.frame("ScrollFrame", { ScrollBar = fx.infoBar, EditBox = fx.infoBox }) }))
    -- The window.
    fx.art = {}
    for _, key in ipairs({ "Bg", "TitleBg", "TopTileStreaks", "TopLeftCorner", "TopRightCorner", "TopBorder", "BotLeftCorner",
        "BotRightCorner", "BottomBorder", "LeftBorder", "RightBorder", "TabTitleBG", "TabTitleBGLeft", "TabTitleBGRight",
        "TabLimitBG", "TabLimitBGLeft", "TabLimitBGRight", "Portrait", "RedMarbleBG", "BlackBG" }) do fx.art[key] = mk.tex() end
    fx.outer = mk.tex()  -- one of the named frame pieces ($parentTopLeftOuter ...)
    fx.title, fx.close = k.text(""), mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" })
    mk.w(fx.close).points = { { "TOPRIGHT", nil, "TOPRIGHT", 1, 0 } }
    fx.tabTitle, fx.limit = k.text("Tab 1  |cff20ff20(Full Access)|r", 1, 0.82, 0), k.text("Remaining: |cffffffff3 Stacks|r", 1, 0.82, 0)
    fx.error = k.text("No tabs", 1, 0.82, 0)
    fx.emblem = mk.frame("Frame", { Left = mk.tex(), Right = mk.tex() })
    local keys = { TitleText = fx.title, CloseButton = fx.close, Emblem = fx.emblem, Columns = fx.columns, BankTabs = {},
        TabTitle = fx.tabTitle, LimitLabel = fx.limit, ErrorMessage = fx.error, MoneyFrameBG = fx.moneyBG,
        MoneyFrame = fx.bankMoney, WithdrawMoneyFrame = fx.withdrawMoney, DepositButton = fx.deposit,
        WithdrawButton = fx.withdraw, BuyInfo = fx.buyInfo, Log = fx.log, Info = fx.info }
    local regions = { fx.outer, fx.title, fx.tabTitle, fx.limit, fx.error }
    for key, tex in pairs(fx.art) do keys[key] = tex regions[#regions + 1] = tex end
    for i, col in ipairs(fx.columns) do keys["Column" .. i] = col end
    for i, t in ipairs(fx.bankTabs) do keys.BankTabs[i] = t.frame end
    fx.win = mk.art(mk.frame("Frame", keys), regions)
    mk.w(fx.win).shown = false
    k.g("GuildBankFrame", fx.win)
    fx.search = k.g("GuildItemSearchBox", mk.frame("EditBox", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex(),
        searchIcon = mk.tex(), Instructions = k.text("Search", 0.5, 0.5, 0.5) }))
    -- The popup: hidden until a right click on a tab.
    local p = { bg = mk.tex(), border = { mk.tex(), mk.tex() }, nameArt = { mk.tex(), mk.tex(), mk.tex() }, slotArt = mk.tex() }
    p.head, p.choose = k.text("Enter a name", 1, 1, 1), k.text("Choose an icon", 1, 1, 1)
    p.name = mk.art(mk.frame("EditBox"), p.nameArt)
    p.okay, p.cancel, p.dropdown = k.panelButton("Okay"), k.panelButton("Cancel"), k.dropdown()
    p.iconHead, p.iconText = k.text("Current icon", 1, 0.82, 0), k.text("Click to pick", 1, 1, 1)
    p.layout = mk.frame("Frame", { SelectedIconHeader = p.iconHead, SelectedIconDescription = p.iconText })
    p.selected = mk.button("Button", { Icon = mk.tex(), Highlight = mk.tex() }, { "Pushed" })
    mk.art(p.selected, { p.slotArt, p.selected.Icon, p.selected.Highlight })
    mk.w(p.selected).GetHighlightTexture = function() return p.selected.Highlight end
    p.box = mk.frame("Frame", { EditBoxHeaderText = p.head, IconSelectionText = p.choose, IconSelectorEditBox = p.name,
        OkayButton = p.okay, CancelButton = p.cancel, IconTypeDropdown = p.dropdown,
        SelectedIconArea = mk.frame("Frame", { SelectedIconButton = p.selected, SelectedIconText = p.layout }),
        IconDragArea = mk.frame("Frame") })
    mk.art(p.box, { p.border[1], p.border[2], p.head, p.choose })
    p.bar, p.list = k.scrollBar(), mk.frame("Frame")
    p.frame = mk.frame("Frame", { BG = p.bg, BorderBox = p.box, IconSelector = mk.frame("Frame", { ScrollBar = p.bar, ScrollBox = p.list }) })
    mk.w(p.frame).shown = false
    fx.popup = p
    k.g("GuildBankPopupFrame", p.frame)
    return fx
end

-- An object the client forbids (TradePlayerInputMoneyFrame): only IsForbidden answers, every
-- other access raises as in the game.
function S.forbiddenObject()
    return setmetatable({}, { __index = function(_, k)
        if k == "IsForbidden" then return function() return true end end
        error("Attempt to access forbidden object from code tainted by an AddOn", 2)
    end, __newindex = function() error("Attempt to access forbidden object from code tainted by an AddOn", 2) end })
end

-- The trade window (Mainline/TradeFrame.xml, which WoW Forever loads): seven places per side, the
-- four accept highlights Blizzard shows and hides, the recipient's art, names, buttons and the
-- forbidden money input.
function S.foreverTrade(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, kit = k, player = {}, recipient = {}, highlights = {}, quiet = {} }
    local function place(name, enchant)
        local slot, nameFrame = mk.tex(), k.g(name .. "NameFrame", mk.tex())
        local label = k.g(name .. "Name", k.text("Linen Cloth", 0.12, 1, 0))  -- quality colour, Blizzard's
        local glow = mk.tex()
        local button = k.g(name .. "ItemButton", mk.button("ItemButton", { icon = mk.tex(), IconBorder = mk.tex(),
            Alert = mk.frame("Frame", { LoopFlipbook = glow }) }, { "Normal", "Highlight" }))
        local art = { slot, nameFrame, label }
        local enchantArt
        if enchant then
            enchantArt = mk.tex()
            art[#art + 1] = enchantArt
        end
        local f = k.g(name, mk.frame("Frame", { SlotTexture = slot }))
        mk.art(f, art)
        return { frame = f, slot = slot, nameFrame = nameFrame, name = label, button = button, glow = glow,
            enchantArt = enchantArt }
    end
    for i = 1, 7 do
        fx.player[i] = place("TradePlayerItem" .. i, i == 7)
        fx.recipient[i] = place("TradeRecipientItem" .. i, i == 7)
    end
    for _, name in ipairs({ "TradeHighlightPlayer", "TradeHighlightRecipient", "TradeHighlightPlayerEnchant",
        "TradeHighlightRecipientEnchant" }) do
        local art = { mk.tex(), mk.tex(), mk.tex() }
        local f = k.g(name, mk.frame("Frame"))
        mk.art(f, art)
        mk.w(f).shown = false
        fx.highlights[name] = { frame = f, art = art }
    end
    for _, name in ipairs({ "TradePlayerItemsInset", "TradeRecipientItemsInset", "TradePlayerEnchantInset",
        "TradeRecipientEnchantInset", "TradePlayerInputMoneyInset", "TradeRecipientMoneyInset", "TradeRecipientMoneyBg" }) do
        local edge = mk.tex()
        local f = k.g(name, mk.frame("Frame", { NineSlice = mk.frame("Frame"), Bg = mk.tex() }))
        mk.art(f, { edge })
        fx.quiet[name] = { frame = f, edge = edge }
    end
    fx.playerName = k.g("TradeFramePlayerNameText", k.text("Bor Oak", 1, 0.82, 0))
    fx.recipientName = k.g("TradeFrameRecipientNameText", k.text("Yawan Bak", 1, 0.82, 0))
    fx.playerEnchant = k.g("TradeFramePlayerEnchantText", k.text("Will not be traded"))
    fx.recipientEnchant = k.g("TradeFrameRecipientEnchantText", k.text("Will not be traded"))
    fx.moneyInput = k.g("TradePlayerInputMoneyFrame", S.forbiddenObject())
    fx.moneyBoxes = {}
    for _, coin in ipairs({ "Gold", "Silver", "Copper" }) do
        fx.moneyBoxes[coin] = k.g("TradePlayerInputMoneyFrame" .. coin, S.forbiddenObject())
    end
    fx.recipientMoney = k.g("TradeRecipientMoneyFrame", mk.frame("Frame"))
    fx.trade = k.panelButton("Trade")
    k.g("TradeFrameTradeButton", fx.trade)
    fx.cancel = k.g("TradeFrameCancelButton", (k.panelButton("Cancel")))
    for _, b in ipairs({ fx.trade, fx.cancel }) do
        local w = mk.w(b)
        function w:SetNormalFontObject(o) self.normalFont = o end
    end
    fx.portrait, fx.portraitFrame = mk.tex(), mk.tex()
    fx.overlay = mk.frame("Frame", { portrait = fx.portrait, portraitFrame = fx.portraitFrame })
    fx.recipientBg, fx.recipientBorder, fx.recipientCorner = mk.tex(), mk.tex(), mk.tex()
    fx.win, fx.art = k.window({ RecipientOverlay = fx.overlay }, { fx.recipientBg, fx.recipientBorder, fx.recipientCorner })
    k.g("TradeFrame", fx.win)
    fx.title, fx.close = fx.win.TitleContainer.TitleText, fx.win.CloseButton
    return fx
end

-- One of the four reused dialogs (GameDialog.xml, StaticPopupTemplate): a ResizeLayoutFrame.
-- `fx.made` counts regions an addon creates on the dialog itself or on its layout children
-- ButtonContainer and ItemFrame (Blizzard's Layout would measure them).
-- fx.show(info) does what Blizzard's Init does per show: SubText's font object, the close
-- button's atlases, the item name's colour, buttons shown and enabled.
function S.foreverPopup(mk, index)
    local k = npcKit(mk)
    local fx = { globals = k.globals, kit = k, buttons = {}, made = 0 }
    local function layoutFrame(f)
        local w = mk.w(f)
        local tex, fs = w.CreateTexture, w.CreateFontString
        function w:CreateTexture(...) fx.made = fx.made + 1 return tex(self, ...) end
        function w:CreateFontString(...) fx.made = fx.made + 1 return fs(self, ...) end
        return f
    end
    local function button()
        local b = mk.button("Button", { Flash = mk.tex(), Text = k.text("Accept") }, { "Normal", "Pushed", "Disabled", "Highlight" })
        local w = mk.w(b)
        function w:SetNormalFontObject(o) self.normalFont = o end
        function w:SetDisabledFontObject(o) self.disabledFont = o end
        return b
    end
    for i = 1, 4 do fx.buttons[i] = button() end
    fx.extra = button()
    fx.container = layoutFrame(mk.frame("Frame", { Buttons = fx.buttons, Button1 = fx.buttons[1], Button2 = fx.buttons[2],
        Button3 = fx.buttons[3], Button4 = fx.buttons[4] }))
    fx.top, fx.bottom = mk.tex(), mk.tex()
    fx.bg = mk.frame("Frame", { Top = fx.top, Bottom = fx.bottom })
    fx.text, fx.confirm, fx.sub = k.text("Are you sure you want to accept this trade?"), k.text(""), k.text("")
    mk.w(fx.text).font = { "Fonts\\FRIZQT__.TTF", 12, "" }
    fx.instructions = k.text("")
    fx.editNine = mk.frame("Frame")
    fx.edit = mk.frame("EditBox", { NineSlice = fx.editNine, Instructions = fx.instructions })
    fx.coins = {}
    for _, key in ipairs({ "gold", "silver", "copper" }) do
        fx.coins[key] = mk.frame("EditBox", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex() })
    end
    fx.moneyInput = mk.frame("Frame", { gold = fx.coins.gold, silver = fx.coins.silver, copper = fx.coins.copper })
    fx.money = mk.frame("Frame")
    fx.itemName, fx.itemNameFrame = k.text("Hearthstone", 1, 1, 1), mk.tex()
    fx.itemButton = mk.button("ItemButton", { icon = mk.tex(), IconBorder = mk.tex(), Count = k.text("") }, { "Normal" })
    fx.item = layoutFrame(mk.frame("Frame", { Text = fx.itemName, NameFrame = fx.itemNameFrame, Item = fx.itemButton }))
    fx.close = mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" })
    fx.dropdown = k.dropdown()
    fx.alert, fx.separator = mk.tex(), mk.tex()
    fx.cover, fx.spinner = mk.frame("Frame"), mk.frame("Frame")
    fx.dialog = layoutFrame(mk.frame("Frame", { BG = fx.bg, Text = fx.text, ConfirmText = fx.confirm, SubText = fx.sub,
        ButtonContainer = fx.container, ExtraButton = fx.extra, EditBox = fx.edit, MoneyFrame = fx.money,
        MoneyInputFrame = fx.moneyInput, ItemFrame = fx.item, CloseButton = fx.close, Dropdown = fx.dropdown,
        AlertIcon = fx.alert, Separator = fx.separator, CoverFrame = fx.cover, Spinner = fx.spinner }))
    for _, f in ipairs({ fx.dialog, fx.bg }) do mk.w(f).shown = false end
    k.g("StaticPopup" .. (index or 1), fx.dialog)
    function fx.show(info)
        info = info or {}
        local sub = mk.w(fx.sub)
        sub.font = { "Fonts\\FRIZQT__.TTF", info.subSize or 10, "" }  -- SetFontObject
        sub.tc = { 1, 0.82, 0, 1 }
        fx.close:SetNormalTexture("RedButton-Exit")
        fx.close:SetPushedTexture("RedButton-exit-pressed")
        mk.w(fx.itemName).tc = { 0.64, 0.21, 0.93, 1 }
        for i, b in ipairs(fx.buttons) do
            mk.w(b).shown = i <= (info.buttons or 2)
            mk.w(b).enabled = not (i == 1 and info.delay)
        end
        mk.w(fx.dialog).shown, mk.w(fx.bg).shown = true, true
    end
    function fx.hide() mk.w(fx.dialog).shown, mk.w(fx.bg).shown = false, false end
    return fx
end

-- ForeverDungeonJournal's window as its source builds it (1.8.3; structure only): everything is a
-- frame with BackdropTemplate whose colours the addon sets (fx.colors(f, fill, border) does what
-- its SetBackdropColor / SetBackdropBorderColor do), dungeon cards are buttons with `.art`,
-- mode tabs are UIPanelButtons (chosen = disabled), lists are classic scroll frames.
-- fx.card(name) builds one more card, as the addon does when its home page fills.
function S.foreverJournal(mk)
    local k = npcKit(mk)
    local fx = { kit = k, globals = k.globals, cards = {} }
    local PIECES = { "Center", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "TopLeftCorner", "TopRightCorner",
        "BottomLeftCorner", "BottomRightCorner" }
    local function kind(f, name, w, h)
        local b = mk.w(f)
        b.w, b.h = w, h
        function b:IsObjectType(what) return what == name or what == "Frame" end
        function b:GetSize() return self.w, self.h end
        return f
    end
    local function kids(f, list)
        mk.w(f).GetChildren = function() return unpack(list) end
        return f
    end
    local function sized(t, w, h)
        local b = mk.w(t)
        b.w, b.h = w, h
        function b:GetSize() return self.w, self.h end
        return t
    end
    local function label(text, r, g, b, size)
        local t = k.text(text, r, g, b)
        mk.w(t).font = { "Fonts\\FRIZQT__.TTF", size or 12, "" }
        return t
    end
    function fx.colors(f, fill, border)
        local b = mk.w(f)
        if fill then b.fillColor = fill end
        if border then b.borderColor = border end
        -- Blizzard's backdrop code: vertex colours on the pieces, never their alpha.
        if fill then f.Center:SetVertexColor(fill[1], fill[2], fill[3], fill[4]) end
    end
    local function backdrop(what, keys, fill, border, pre, w, h)
        keys = keys or {}
        for _, key in ipairs(PIECES) do keys[key] = mk.tex() end
        local f = what == "Button" and mk.button("Button", keys, pre) or mk.frame(what, keys)
        kind(f, what, w or 300, h or 200)
        local b = mk.w(f)
        b.fillColor, b.borderColor = fill, border or { 0.48, 0.40, 0.27, 1 }
        function b:GetBackdropColor() return unpack(self.fillColor) end
        function b:GetBackdropBorderColor() return unpack(self.borderColor) end
        return f
    end
    fx.pieces = PIECES
    function fx.card(name)
        local c = { art = mk.tex(), shade = mk.tex(), highlight = mk.tex(), title = label(name, 1, 0.88, 0.24, 16),
            meta = label("LV 13-20", 1, 0.95, 0.82, 10), counts = label("3 quests", 0.97, 0.89, 0.54, 12) }
        mk.w(c.art).texture = "home-art"
        c.badge = kind(mk.button("Button"), "Button", 80, 20)
        mk.art(c.badge, { c.counts })
        c.frame = backdrop("Button", { art = c.art, fullShade = c.shade, highlight = c.highlight, title = c.title },
            { 0.02, 0.02, 0.02, 0.45 }, { 0.34, 0.34, 0.34, 1 }, nil, 380, 150)
        mk.art(c.frame, { c.art, c.shade, c.highlight, c.title, c.meta })
        kids(c.frame, { c.badge })
        fx.cards[#fx.cards + 1] = c.frame
        return c
    end
    -- Head: search, close, size grip, language selector with its menu.
    fx.search = backdrop("EditBox", nil, { 0.05, 0.05, 0.05, 0.9 })
    fx.close = kind(mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }), "Button", 32, 32)
    mk.w(fx.close:GetNormalTexture()).atlas = "RedButton-Exit"
    fx.grip = kind(mk.button("Button", nil, { "Normal" }), "Button", 16, 16)
    fx.languageText = label("English", 1, 0.82, 0.27)
    fx.language = backdrop("Button", nil, { 0.12, 0.115, 0.105, 0.98 }, nil, { "Highlight" }, 96, 24)
    mk.art(fx.language, { fx.languageText })
    fx.optionText = label("Deutsch", 1, 1, 1)
    fx.option = kind(mk.button("Button", nil, { "Highlight" }), "Button", 90, 18)
    mk.art(fx.option, { fx.optionText })
    fx.menu = kids(backdrop("Frame", nil, { 0.055, 0.05, 0.043, 0.99 }, nil, nil, 96, 120), { fx.option })
    -- Home page: two faction buttons (the chosen one by its colours), the scroll list of cards.
    fx.alliance = backdrop("Button", { icon = mk.tex() }, { 0.24, 0.15, 0.28, 0.95 }, { 1, 0.82, 0.25, 1 }, nil, 28, 22)
    fx.horde = backdrop("Button", { icon = mk.tex() }, { 0.09, 0.07, 0.05, 0.9 }, { 0.42, 0.30, 0.15, 0.8 }, nil, 28, 22)
    fx.homeTitle = label("Browse Dungeons", 1, 0.78, 0.20, 20)
    fx.thumb, fx.trackArt = mk.tex(), mk.tex()
    fx.up = mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" })
    fx.down = mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" })
    fx.slider = kind(mk.frame("Slider", { ScrollUpButton = fx.up, ScrollDownButton = fx.down, ThumbTexture = fx.thumb }), "Slider", 16, 400)
    mk.art(fx.slider, { fx.trackArt, fx.thumb })
    fx.card1 = fx.card("Ragefire Chasm")
    fx.content = kids(kind(mk.frame("Frame"), "Frame", 780, 900), fx.cards)
    fx.scroll = kids(kind(mk.frame("ScrollFrame"), "ScrollFrame", 800, 480), { fx.slider, fx.content })
    fx.home = kids(backdrop("Frame", nil, { 0.16, 0.12, 0.07, 0.96 }, { 0.47, 0.34, 0.16, 1 }, nil, 814, 520),
        { fx.alliance, fx.horde, fx.scroll })
    mk.art(fx.home, { fx.homeTitle })
    -- Mode tabs of a dungeon page: UIPanelButtons, the chosen one disabled.
    fx.bosses, fx.quests = (k.panelButton("Bosses")), (k.panelButton("Quests"))
    for _, tab in ipairs({ fx.bosses, fx.quests }) do
        kind(tab, "Button", 96, 22)
        local b = mk.w(tab)
        function b:SetDisabledFontObject(o) self.disabledFont = o end
    end
    mk.w(fx.bosses).enabled = false
    fx.title = label("Dungeon Journal", 0.96, 0.79, 0.25, 16)
    fx.band, fx.topLine = sized(mk.tex(), 826, 34), sized(mk.tex(), 826, 1)
    fx.children = { fx.search, fx.close, fx.grip, fx.language, fx.menu, fx.home, fx.bosses, fx.quests }
    fx.win = kids(backdrop("Frame", { mainTitle = fx.title, homePanel = fx.home, bossesTab = fx.bosses, questsTab = fx.quests },
        { 0.045, 0.042, 0.037, 0.99 }, nil, nil, 850, 590), fx.children)
    mk.art(fx.win, { fx.band, fx.topLine, fx.title })
    for _, b in ipairs({ fx.close, fx.grip }) do mk.w(b).parent = fx.win end
    mk.w(fx.win).shown = false
    k.g("ForeverDungeonJournalFrame", fx.win)
    -- A dungeon page in the quest view (1.8.3: UI/MainFrame.lua, UI/QuestsTab.lua). Under every
    -- panel lies the QuestBG file on BACKGROUND with a negative sublevel, under the content panel
    -- also the dungeon's drawing and a colour veil; the quest detail is an opaque inset with the
    -- parchment at alpha 1, four 3 px edge lines and dark inks. `fx.questView()` builds it into
    -- the window (as a copy of the addon that builds pages on demand would).
    local function art(sub, alpha, w, h, layer)
        local t = sized(mk.tex(), w or 400, h or 300)
        local b = mk.w(t)
        b.alpha = alpha
        function b:GetDrawLayer() return layer or "BACKGROUND", sub end
        return t
    end
    function fx.questView()
        local q = { ink = { 0.10, 0.065, 0.025 } }
        local border = { 0.47, 0.34, 0.16, 1 }
        -- Left: head, faction buttons (the chosen one by fill and border), two quest rows.
        q.leftPaper = art(-2, 0.13, 338, 400)
        q.listTitle = label("Quests", 1, 0.82, 0, 16)
        q.hordeIcon = mk.tex()
        q.horde = backdrop("Button", { icon = q.hordeIcon }, { 0.36, 0.22, 0.08, 0.95 }, { 1, 0.82, 0.27, 1 }, nil, 50, 38)
        mk.art(q.horde, { q.hordeIcon })
        q.allianceBtn = backdrop("Button", { icon = mk.tex() }, { 0.14, 0.09, 0.045, 0.92 }, border, nil, 50, 38)
        q.rowName, q.row2Name = label("An Ancient Grudge", 1, 0.82, 0.27, 13), label("Relics of the Thanes", 0.72, 0.66, 0.56, 13)
        q.row = backdrop("Button", nil, { 0.36, 0.22, 0.08, 0.95 }, border, nil, 296, 52)
        mk.art(q.row, { q.rowName })
        q.row2 = backdrop("Button", nil, { 0.14, 0.09, 0.045, 0.92 }, border, nil, 296, 52)
        mk.art(q.row2, { q.row2Name })
        q.left = kids(backdrop("Frame", nil, { 0.11, 0.08, 0.05, 0.94 }, border, nil, 344, 400),
            { q.horde, q.allianceBtn, q.row, q.row2 })
        mk.art(q.left, { q.leftPaper, q.listTitle })
        -- Right: the detail inset with its parchment, edges, head and the scrolling text.
        q.rightPaper = art(-2, 0.10, 420, 400)
        q.parchment = art(-3, 1, 400, 380)
        q.edges = { art(7, 1, 392, 3, "OVERLAY"), art(7, 1, 392, 3, "OVERLAY"), art(7, 1, 3, 380, "OVERLAY"), art(7, 1, 3, 380, "OVERLAY") }
        q.sep = art(0, nil, 372, 1, "ARTWORK")
        q.check = art(0, nil, 24, 24, "OVERLAY")
        q.title = label("An Ancient Grudge", 1, 0.78, 0.16, 18)
        q.meta = label("Dungeon quest", 0.25, 0.16, 0.08, 11)
        q.shareText = label("Share", 1, 0.82, 0.27, 10)
        q.share = backdrop("Button", { text = q.shareText }, { 0.10, 0.34, 0.16, 0.98 }, { 0.48, 0.40, 0.27, 1 }, { "Highlight" }, 76, 24)
        mk.art(q.share, { q.shareText })
        q.body = label("Put the spirit of Faldrim Anvilmar to rest.", q.ink[1], q.ink[2], q.ink[3], 13)
        q.objective = label("Objective", 1, 1, 1, 13)
        q.rewardHead = label("|cffffd36bChoose one reward|r", 0.82, 0.52, 0.10, 18)
        q.itemName = label("Thane's Signet", 0.12, 1, 0, 10)
        q.item = backdrop("Button", { name = q.itemName, icon = mk.tex() }, { 0.17, 0.11, 0.06, 0.94 }, border, nil, 230, 46)
        mk.art(q.item, { q.itemName })
        q.xpBadge = art(0, nil, 22, 20, "ARTWORK")
        q.xpLabel, q.xpText = label("XP", 1, 0.93, 0.50, 10), label("1,250 XP", 1, 1, 1, 12)
        q.xp = backdrop("Frame", { badge = q.xpBadge, text = q.xpText }, { 0.26, 0.17, 0.42, 0.95 }, { 0.45, 0.32, 0.62, 1 }, nil, 116, 28)
        mk.art(q.xp, { q.xpBadge, q.xpLabel, q.xpText })
        q.texts, q.rows = { q.body, q.objective, q.rewardHead }, { q.item, q.xp }
        q.detail = kids(kind(mk.frame("Frame"), "Frame", 380, 600), q.rows)
        mk.art(q.detail, q.texts)
        q.thumb, q.up, q.down = mk.tex(), mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }),
            mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" })
        q.slider = kind(mk.frame("Slider", { ScrollUpButton = q.up, ScrollDownButton = q.down, ThumbTexture = q.thumb }), "Slider", 16, 300)
        mk.art(q.slider, { q.thumb })
        q.scroll = kids(kind(mk.frame("ScrollFrame"), "ScrollFrame", 384, 300), { q.slider, q.detail })
        q.inset = kids(backdrop("Frame", nil, { 0.70, 0.58, 0.39, 1 }, { 0.36, 0.23, 0.09, 1 }, nil, 408, 384), { q.share, q.scroll })
        mk.art(q.inset, { q.parchment, q.edges[1], q.edges[2], q.edges[3], q.edges[4], q.sep, q.check, q.title, q.meta })
        q.right = kids(backdrop("Frame", nil, { 0.11, 0.08, 0.05, 0.94 }, border, nil, 430, 400), { q.inset })
        mk.art(q.right, { q.rightPaper })
        -- The content panel under both, with its own paper, the dungeon's drawing and the veil.
        q.contentPaper, q.dungeonArt, q.veil = art(-2, 0.18, 808, 474), art(-4, 0.16, 814, 480), art(-7, 0.04, 814, 480)
        q.content = kids(backdrop("Frame", nil, { 0.17, 0.12, 0.07, 0.96 }, border, nil, 814, 480), { q.left, q.right })
        mk.art(q.content, { q.veil, q.dungeonArt, q.contentPaper })
        -- What the addon does on every refresh (ApplyTheme, RefreshQuestDetail): alphas and inks again.
        function q.refresh()
            mk.w(q.contentPaper).alpha, mk.w(q.dungeonArt).alpha, mk.w(q.leftPaper).alpha = 0.18, 0.16, 0.13
            mk.w(q.rightPaper).alpha, mk.w(q.parchment).alpha = 0.10, 1
            for _, t in ipairs({ q.body, q.also }) do mk.w(t).tc = { q.ink[1], q.ink[2], q.ink[3], 1 } end
            mk.w(q.meta).tc = { 0.25, 0.16, 0.08, 1 }
            mk.w(q.rewardHead).text = "|cffffd36bChoose one reward|r"
        end
        -- Built when a quest with more rewards is chosen: a head in GameFontBlack, one more item.
        function q.more()
            q.also = label("You will also receive:", 0, 0, 0, 12)
            q.texts[#q.texts + 1] = q.also
            q.item2Name = label("Worn Dwarven Coin", 1, 1, 1, 10)
            q.item2 = backdrop("Button", { name = q.item2Name }, { 0.17, 0.11, 0.06, 0.94 }, border, nil, 230, 46)
            mk.art(q.item2, { q.item2Name })
            q.rows[#q.rows + 1] = q.item2
        end
        fx.children[#fx.children + 1] = q.content
        fx.quest = q
        return q
    end
    return fx
end

function S.foreverTrainer(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, kit = k, rows = {} }
    -- ClassTrainerSkillButtonTemplate; UpdateNameWidth is Camelot's (it measures with the font the
    -- name has at that moment; recorded here).
    function fx.skill(name)
        local w
        local keys = { icon = mk.tex(), name = k.text(name or "Frostbolt", 1, 0.82, 0), subText = k.text("Requires Level 4"),
            nameSubText = k.text("(Rank 2)"), alternateCost = k.text(""), selectedTex = mk.tex(), lock = mk.tex(),
            disabledBG = mk.tex(), money = mk.frame("Frame") }
        keys.UpdateNameWidth = function(self)
            local f = mk.w(self.name).font
            w.measured[#w.measured + 1] = f and f[1] or "blizzard"
        end
        local row = mk.button("Button", keys, { "Normal", "Highlight" })
        w = mk.w(row)
        w.measured = {}
        return row
    end
    function fx.category(name)
        return mk.button("Button", { Label = k.text(name or "Fire"), LeftPiece = mk.tex(), RightPiece = mk.tex(),
            CenterPiece = mk.tex(), CollapseIcon = mk.tex(), CollapseIconAlphaAdd = mk.tex() })
    end
    fx.head, fx.skill1, fx.skill2 = fx.category(), fx.skill("Frostbolt"), fx.skill("Fireball")
    fx.rows[1], fx.rows[2], fx.rows[3] = fx.head, fx.skill1, fx.skill2
    fx.box, fx.scrollBar = k.scrollBox(fx.rows), k.scrollBar()
    fx.train, fx.trainText = k.panelButton("Train")
    fx.step = fx.skill("Step")
    fx.bottomInset = mk.frame("Frame", { NineSlice = mk.frame("Frame"), Bg = mk.tex() })
    fx.filter = k.dropdown()
    fx.moneyBg, fx.listBg = mk.tex(), mk.tex()
    fx.barArt = {}
    for _, key in ipairs({ "Left", "Right", "Middle", "Background" }) do
        fx.barArt[key] = k.g("ClassTrainerStatusBar" .. key, mk.tex())
    end
    fx.rank = k.text("150/300")
    fx.bar = k.g("ClassTrainerStatusBar", mk.frame("StatusBar", { rankText = fx.rank }))
    fx.money = mk.frame("Frame")
    fx.win, fx.art = k.window({ FilterDropdown = fx.filter, ScrollBox = fx.box, ScrollBar = fx.scrollBar,
        TrainButton = fx.train, bottomInset = fx.bottomInset, skillStepButton = fx.step, money = fx.money,
        BG = fx.listBg }, { fx.moneyBg, fx.listBg })
    k.g("ClassTrainerFrame", fx.win)
    k.g("ClassTrainerTrainButton", fx.train)
    fx.title, fx.close = fx.win.TitleContainer.TitleText, fx.win.CloseButton
    return fx
end

-- Loot (the client's global functions; undocumented, as in Blizzard's LootFrame.lua). S.loot.items:
-- { icon, name, count, quality, kind (Enum.LootSlotType: 1 item, 2 money, 3 currency), locked, questID, ... }.
S.loot = { items = {}, looted = {}, links = {}, sounds = {}, closed = 0 }
function GetNumLootItems() return #S.loot.items end
function GetLootSlotType(slot) local it = S.loot.items[slot] return it and it.kind or 0 end
function GetLootSlotInfo(slot)
    local it = S.loot.items[slot]
    if not it or not it.kind then return end
    return it.icon, it.name, it.count, it.currency, it.quality, it.locked, it.questItem, it.questID, it.active
end
function GetLootSlotLink(slot) return "|Hitem:" .. slot .. "|h[Loot]|h" end
function LootSlot(slot) S.loot.looted[#S.loot.looted + 1] = slot end
function CloseLoot() S.loot.closed = S.loot.closed + 1 end
function IsFishingLoot() return S.loot.fishing == true end
function IsModifiedClick() return S.shift == true end
function HandleModifiedItemClick(link) S.loot.links[#S.loot.links + 1] = link end
function PlaySound(id) S.loot.sounds[#S.loot.sounds + 1] = id end
SOUNDKIT = SOUNDKIT or { UI_CONTAINER_ITEM_OPEN = "open", FISHING_REEL_IN = "reel" }
TEXTURE_ITEM_QUEST_BANG, TEXTURE_ITEM_QUEST_BORDER = "quest-bang", "quest-border"
UISpecialFrames = UISpecialFrames or {}

-- Blizzard's LootFrame as BoroUI's own loot window needs it: an Edit Mode system that hears two events.
function S.foreverLoot(mk)
    local fx = { globals = {} }
    fx.win = mk.frame("Frame")
    local w = mk.w(fx.win)
    w.shown, w.w, w.h = false, 220, 290
    w:RegisterEvent("LOOT_OPENED")
    w:RegisterEvent("LOOT_CLOSED")
    fx.globals.LootFrame = fx.win
    return fx
end

function S.foreverLootRoll(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, kit = k, frames = {} }
    for i = 1, 4 do
        local buttons = {}
        for _, key in ipairs({ "NeedButton", "GreedButton", "TransmogButton", "PassButton" }) do
            buttons[key] = mk.button("Button", nil, { "Normal", "Pushed", "Highlight" })
        end
        local border = mk.tex()
        local bw = mk.w(border)
        bw.vcolor = { 0.64, 0.21, 0.93 }
        function bw:GetVertexColor() return self.vcolor[1], self.vcolor[2], self.vcolor[3] end
        local f = mk.frame("Frame", { Background = mk.tex(), Border = border, Name = k.text("Item"),
            IconFrame = mk.button("Button", { Icon = mk.tex(), Border = mk.tex(), Count = k.text("2") }),
            Timer = mk.frame("StatusBar", { Background = mk.tex(), Bar = mk.tex() }),
            LootButtonContainer = mk.frame("Frame", buttons) })
        local w = mk.w(f)
        w.shown, w._frameLevel = false, 12
        mk.w(f.Timer).h = 8
        fx.frames[i] = k.g("GroupLootFrame" .. i, f)
    end
    return fx
end

function S.foreverGossip(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, kit = k, rows = {} }
    -- GossipTitleButtonTemplate: Icon, the button's text, a highlight strip. `data`: the element
    -- data Blizzard's ScrollBox keeps for the row (buttonType, info, index).
    function fx.option(text, data)
        local fs = k.text(text or "Option")
        local b = mk.button("Button", { Icon = mk.tex() }, { "Highlight" })
        local w = mk.w(b)
        function w:GetFontString() return fs end
        function w:GetElementData() return data end
        return b, fs
    end
    fx.greeting = mk.frame("Frame", { GreetingText = k.text("Greetings, traveller.") })
    fx.spacer = mk.frame("Frame")
    fx.quest, fx.option1, fx.option2 = fx.option("A quest"), fx.option("Train me"), fx.option("Goodbye")
    fx.rows[1], fx.rows[2], fx.rows[3], fx.rows[4], fx.rows[5] = fx.greeting, fx.spacer, fx.quest, fx.option1, fx.option2
    fx.box, fx.scrollBar = k.scrollBox(fx.rows), k.scrollBar()
    fx.goodbye = k.panelButton("Goodbye")
    fx.materials = { mk.tex(), mk.tex(), mk.tex(), mk.tex() }
    fx.panel = mk.frame("Frame", { MaterialTopLeft = fx.materials[1], GoodbyeButton = fx.goodbye, ScrollBox = fx.box,
        ScrollBar = fx.scrollBar })
    mk.art(fx.panel, fx.materials)
    fx.background = mk.tex()
    mk.w(fx.background).atlas = "QuestBG-Dark"
    fx.friendship = mk.frame("StatusBar", { BarBorder = mk.tex() })
    fx.win, fx.art = k.window({ Background = fx.background, GreetingPanel = fx.panel, FriendshipStatusBar = fx.friendship },
        { fx.background })
    local w = mk.w(fx.win)
    function w:GetNumChildren() return 1 end
    function w:GetChildren() return fx.panel end
    k.g("GossipFrame", fx.win)
    fx.title, fx.close = fx.win.TitleContainer.TitleText, fx.win.CloseButton
    return fx
end

-- The quest dialog (Mainline/QuestFrame.xml, QuestInfo.xml): four pages in one window, the shared quest
-- text and the large reward block. `fx.page(name)` does what Blizzard's OnShow does: it shows one page
-- and sets its light text colours (with the dark quest text) again.
function S.foreverQuest(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, panels = {}, bg = {}, scroll = {}, buttons = {} }
    local g, text = k.g, k.text
    local function children(f, list)
        local w = mk.w(f)
        function w:GetNumChildren() return #list end
        function w:GetChildren() return unpack(list) end
    end
    local function reward(large, border)
        local b = mk.button("Button", { Icon = mk.tex(), NameFrame = mk.tex(), Name = text("Reward", 1, 1, 1), Count = text("", 1, 1, 1),
            IconBorder = border and mk.tex() or nil })
        mk.w(b).h = large or 41
        if border then
            local e = mk.w(b.IconBorder)
            e.shown = false
            function e:GetVertexColor() return unpack(self.quality or { 1, 1, 1 }) end
        end
        return b
    end
    local all = {}
    for name, keys in pairs({ Detail = { "Detail", "Accept", "Decline" }, Progress = { "Progress", "Complete", "Goodbye" },
        Reward = { "Reward", "CompleteQuest" }, Greeting = { "Greeting", nil, "GreetingGoodbye" } }) do
        local bg, seal = mk.tex(), mk.tex()
        mk.w(bg).atlas = "QuestBG-Parchment"
        local scroll = g("Quest" .. name .. "ScrollFrame", mk.frame("ScrollFrame", { ScrollBar = k.scrollBar() }))
        g("Quest" .. name .. "ScrollChildFrame", mk.frame("Frame"))
        local panel = g("QuestFrame" .. name .. "Panel", mk.frame("Frame", { Bg = bg, SealMaterialBG = seal }))
        mk.art(panel, { bg, seal })
        mk.w(panel).shown = false
        local list = { scroll }
        for i = 2, 3 do
            if keys[i] then
                fx.buttons[keys[i]] = g("QuestFrame" .. keys[i] .. "Button", k.panelButton(keys[i]))
                list[#list + 1] = fx.buttons[keys[i]]
            end
        end
        fx.panels[name], fx.bg[name], fx.scroll[name] = panel, bg, scroll
        if name == "Greeting" then fx.greetingList = list end
        children(panel, list)
        all[#all + 1] = panel
    end
    fx.portrait = g("QuestFramePortrait", mk.tex())
    fx.win, fx.art = k.window({}, { fx.portrait })
    fx.title, fx.close = fx.win.TitleContainer.TitleText, fx.win.CloseButton
    children(fx.win, all)
    g("QuestFrame", fx.win)
    -- The shared quest text.
    fx.texts = {}
    for _, name in ipairs({ "QuestInfoTitleHeader", "QuestInfoDescriptionHeader", "QuestInfoObjectivesHeader",
        "QuestInfoDescriptionText", "QuestInfoObjectivesText", "QuestInfoRewardText", "QuestProgressTitleText", "QuestProgressText",
        "QuestProgressRequiredItemsText", "QuestProgressRequiredMoneyText", "GreetingText", "CurrentQuestsText",
        "AvailableQuestsText" }) do fx.texts[name] = g(name, text(name)) end
    -- The rewards.
    fx.item, fx.common = reward(41, true), reward(41, true)
    fx.spell = reward(56)
    fx.spellArt = mk.tex()
    mk.art(fx.spell, { fx.spell.Icon, fx.spell.NameFrame, fx.spellArt })
    fx.xp = mk.frame("Frame", { ReceiveText = text("Experience:"), ValueText = text("1,250") })
    fx.choose, fx.glowArt = text("You can choose one:"), mk.tex()
    fx.glow = mk.art(mk.frame("Frame"), { fx.glowArt })
    mk.w(fx.glow).shown = false
    fx.rewards = g("QuestInfoRewardsFrame", mk.frame("Frame", { RewardButtons = { fx.item, fx.common }, XPFrame = fx.xp,
        Header = text("Rewards"), ItemHighlight = fx.glow, activeRewardElements = { fx.choose, fx.item, fx.common, fx.spell, fx.xp } }))
    -- Items to hand in.
    fx.need = {}
    for i = 1, 6 do
        local b = g("QuestProgressItem" .. i, mk.button("Button", { Icon = mk.tex(), NameFrame = mk.tex(), Name = text("Pelt", 1, 1, 1),
            Count = text("5", 1, 1, 1), IconBorder = mk.tex(), objectType = "item" }))
        mk.w(b).h, mk.w(b).shown, mk.w(b.IconBorder).shown = 41, i <= 2, false
        mk.w(b).GetID = function() return i end
        fx.need[i] = b
    end
    -- The rows of the list: two running quests (the first can be handed in), one new.
    fx.rows = {}
    for i, active in ipairs({ 1, 1, 0 }) do
        local fs = text("Quest " .. i)
        local b = mk.button("Button", { Icon = mk.tex(), isActive = active }, { "Highlight" })
        local w = mk.w(b)
        function w:GetFontString() return fs end
        function w:GetID() return active == 1 and i or 1 end
        fx.rows[i] = b
        fx.greetingList[#fx.greetingList + 1] = b
    end
    function fx.page(name)
        for key, panel in pairs(fx.panels) do mk.w(panel).shown = key == name end
        for _, fs in pairs(fx.texts) do mk.w(fs).tc = { 0.1, 0.2, 0.3, 1 } end
        mk.w(fx.rewards.Header).tc = { 0.1, 0.2, 0.3, 1 }
        for _, b in ipairs(fx.rows) do mk.w(b:GetFontString()).tc = { 0.1, 0.2, 0.3, 1 } end
    end
    return fx
end

-- Forever's group finder (Blizzard_GroupFinder_VanillaStyle, Mainline files): LFGParentFrame with three
-- icon tabs at its side, the eye in the corner and three pages, each a portrait window of its own.
-- `fx.entry(kind)` and `fx.whoRow()` build rows as Blizzard's ScrollBox hands them out.
-- Regions, sizes and anchors of the page "list yourself" follow Blizzard's XML: the first skin went
-- wrong in the game where this stand-in knew less than the XML (role pictures of the button's size,
-- kind buttons that size themselves by their hover picture).
function S.foreverGroupFinder(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, kit = k, pages = {}, tabs = {}, rows = {} }
    local g, text = k.g, k.text
    local function check()
        local b = mk.button("CheckButton", nil, { "Normal", "Pushed", "Highlight", "Checked" })
        mk.w(b).GetChecked = function(self) return self.checked or false end
        return b
    end
    -- A region with the size and the anchors the XML gives it.
    local function sized(region, w, h, ...)
        local r = mk.w(region)
        r.w, r.h = w, h
        if select("#", ...) > 0 then r.points = { ... } end
        return region
    end
    local function square()
        local b = mk.button("Button", { Icon = mk.tex() }, { "Normal", "Pushed", "Highlight" })
        return mk.art(b, { b.Icon, b:GetNormalTexture(), b:GetPushedTexture(), b:GetHighlightTexture() })
    end
    local function atlas(name)
        local t = mk.tex()
        mk.w(t).atlas = name
        return t
    end
    -- PortraitFrameTemplateNoCloseButton plus the page's own stone and lines.
    local function page(name, keys, stones)
        local art = { rock = mk.tex(), streaks = mk.tex() }
        local all = { art.rock, art.streaks }
        for i = 1, stones do
            art[i] = mk.tex()
            all[#all + 1] = art[i]
        end
        keys.NineSlice, keys.PortraitContainer = mk.frame("Frame"), mk.frame("Frame")
        keys.TitleContainer = mk.frame("Frame", { TitleText = text("Group Finder", 1, 0.82, 0) })
        local p = g(name, mk.art(mk.frame("Frame", keys), all))
        mk.w(p).shown, mk.w(p)._frameLevel = false, 6
        fx.pages[name] = { frame = p, art = art, frames = { keys.NineSlice, keys.PortraitContainer },
            title = keys.TitleContainer.TitleText }
        return p
    end
    local function inset()
        local bg, border = mk.tex(), mk.tex()
        return mk.art(mk.frame("Frame", { CustomBG = bg, Border = border }), { bg, border }), bg
    end

    -- Browse: two dropdowns, refresh, options, the result list, two buttons.
    function fx.entry(kind)
        local count = mk.frame("Frame", { TankIcon = atlas("groupfinder-icon-role-large-tank"), TankCount = text("1", 1, 1, 1),
            HealerIcon = atlas("groupfinder-icon-role-large-heal"), HealerCount = text("0", 1, 1, 1),
            DamagerIcon = atlas("groupfinder-icon-role-large-dps"), DamagerCount = text("2", 1, 1, 1) })
        local icons, solo = {}, {}
        for i = 1, 5 do icons[i] = atlas("groupfinder-icon-emptyslot") end
        for i = 1, 3 do solo[i] = mk.tex() end
        local display = mk.frame("Frame", { Comment = text("Full run", 0.8, 0.8, 0.8), RoleCount = count,
            Enumerate = mk.frame("Frame", { Icons = icons }), Solo = mk.frame("Frame", { Roles = solo, RolesText = text("Roles:") }),
            PlayerCount = mk.frame("Frame", { Icon = mk.tex(), Count = text("7", 1, 1, 1) }), DelistButton = square() })
        local row = mk.button("Button", { ResultBG = mk.tex(), Selected = mk.tex(), Highlight = mk.tex(), PartyIcon = mk.tex(),
            NewPlayerFriendlyIcon = sized(atlas("newplayerchat-chaticon-newcomer"), 20, 20, { "LEFT" }),
            Name = text("Aldric", 0.78, 0.61, 0.43), Level = text("Lvl 60", 0.5, 0.5, 0.5), ClassIcon = mk.tex(),
            ActivityName = text("Scholomance", 0.5, 0.5, 0.5), DataDisplay = display, isDelisted = false, resultID = 1,
            PlaystyleLabel = kind == "nested" and text("Casual", 0, 1, 0) or nil })
        mk.w(row.Selected).shown, mk.w(row.Highlight).shown = false, false
        return row
    end
    function fx.heading()
        local row = mk.button("Button", { ResultBG = mk.tex(), Highlight = mk.tex(), CategoryLabel = text("Groups", 1, 0.82, 0),
            ExpandIcon = mk.tex(), CollapseIcon = mk.tex() })
        return row
    end
    fx.browseRows = { fx.heading(), fx.entry("nested"), fx.entry() }
    fx.browseBox = k.scrollBox(fx.browseRows)
    fx.invite, fx.message = k.panelButton("Invite"), k.panelButton("Whisper")
    fx.refresh, fx.options = square(), mk.button("Button", { Icon = mk.tex() })
    fx.category, fx.activity = k.dropdown(), k.dropdown()
    local browseInset, browseInsetBg = inset()
    fx.browse = page("LFGBrowseFrame", { Inset = browseInset, CategoryDropdown = fx.category, ActivityDropdown = fx.activity,
        RefreshButton = fx.refresh, OptionsButton = fx.options, ScrollBox = fx.browseBox, ScrollBar = k.scrollBar(),
        SearchingSpinner = mk.frame("Frame", { Label = text("Searching", 1, 0.82, 0) }),
        NoResultsFound = text("No results", 0.5, 0.5, 0.5), SendMessageButton = fx.message, GroupInviteButton = fx.invite }, 4)
    fx.pages.LFGBrowseFrame.insetBg = browseInsetBg

    -- Who: a search box, a filter, the list of players.
    function fx.whoRow()
        local row = mk.button("Button", { Background = mk.tex(), Selected = mk.tex(), Name = text("Mirelle", 1, 0.82, 0),
            Level = text("Level 60", 1, 1, 1), Race = text("Human", 1, 1, 1), Class = text("Mage", 0.25, 0.78, 0.92),
            Variable = text("Elwynn", 0.5, 0.5, 0.5), GuildName = text("Guild", 0.5, 0.5, 0.5), InviteButton = square() },
            { "Highlight" })
        mk.w(row.Selected).shown = false
        return row
    end
    fx.whoRows = { fx.whoRow(), fx.whoRow() }
    fx.whoBox = k.scrollBox(fx.whoRows)
    fx.whoEdit = mk.frame("EditBox", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex() })
    fx.who = page("LFGWhoListFrame", { EditBox = fx.whoEdit, WhoSearch = square(), FilterDropdown = k.dropdown(),
        ScrollBox = fx.whoBox, ScrollBar = k.scrollBar(), WhoFrameTotals = text("2 players", 1, 0.82, 0) }, 5)

    -- List yourself: roles, the kinds of groups, the activities with the note, two buttons.
    -- LFGListingRoleTemplate: 64 x 64, a round background of 80, the grey disc `cover` (shown on a role the
    -- class is not made for) and the role picture in the button's size. With `ticks`: the check box in
    -- the lower left corner (LFGListingRoleButtonTemplate).
    local function role(name, ticks)
        local keys = { Background = sized(mk.tex(), 80, 80, { "CENTER" }), cover = mk.tex(),
            CheckButton = ticks and sized(check(), 24, 24, { "BOTTOMLEFT", nil, "BOTTOMLEFT", -5, -5 }) or nil }
        local b = sized(mk.button("Button", keys, { "Normal" }), 64, 64)
        mk.w(b:GetNormalTexture()).atlas, mk.w(keys.cover).shown = name, false
        return mk.art(b, { keys.Background, keys.cover, b:GetNormalTexture() })
    end
    fx.solo = { Tank = role("UI-LFG-RoleIcon-Tank", true), Healer = role("UI-LFG-RoleIcon-Healer", true),
        DPS = role("UI-LFG-RoleIcon-DPS", true) }
    fx.groupRole = role("UI-LFG-ICON-ROLES")
    fx.poll, fx.roleDropdown = k.panelButton("Role Poll"), k.dropdown()
    -- "Friendly to new players": 84 x 84, the leader's crown as its picture, a nameless newcomer badge of
    -- 20 in the upper right corner and a check box.
    fx.badge = sized(atlas("newplayerchat-chaticon-newcomer"), 20, 20, { "TOPRIGHT", nil, "TOPRIGHT", -8, -7 })
    fx.friendly = sized(mk.button("Button", { CheckButton = sized(check(), 24, 24, { "BOTTOMLEFT", nil, "BOTTOMLEFT", 6, 5 }) },
        { "Normal" }), 84, 84)
    mk.w(fx.friendly:GetNormalTexture()).atlas = "UI-LFG-RoleIcon-Leader"
    mk.art(fx.friendly, { fx.badge, fx.friendly:GetNormalTexture() })
    -- LFGListingCategoryTemplate, a ResizeLayoutFrame: it has no size of its own. Picture and cover fill
    -- the button, the label hangs at its left edge; only the hover picture has a size and a centre anchor.
    fx.KIND_W, fx.KIND_H = 312, 52
    function fx.kind(label)
        local fs = sized(text(label, 1, 0.82, 0), nil, nil, { "LEFT", nil, "LEFT", 20, 0 })
        local b = mk.button("Button", { Icon = atlas("groupfinder-button-dungeons"), Cover = mk.tex(),
            HighlightTexture = sized(mk.tex(), fx.KIND_W, fx.KIND_H, { "CENTER" }), Label = fs, categoryID = 2 }, { "Pushed" })
        local w = mk.w(b)
        function w:GetText() return mk.w(fs).text end
        function w:GetFontString() return fs end
        return mk.art(b, { b.Icon, b.Cover, b:GetPushedTexture(), b.HighlightTexture })
    end
    -- What Blizzard's ResizeLayoutMixin:Layout makes of the button: the extents of the hover picture, if
    -- it still has its size and its one centre anchor; else only the label is left to measure (20 + text).
    function fx.kindSize(b)
        local h = mk.w(b.HighlightTexture)
        if h.points and #h.points == 1 and h.points[1][1] == "CENTER" then return h.w, h.h end
        return 20 + 8 * #mk.w(b.Label).text, 14
    end
    fx.kinds = { fx.kind("Dungeons"), fx.kind("Raids") }
    function fx.activityRow()
        local fold = mk.button("Button", nil, { "Normal", "Highlight" })
        return mk.frame("Frame", { Level = text("58-60", 1, 0.82, 0), ExpandOrCollapseButton = fold, CheckButton = check(),
            NameButton = mk.button("Button", { Name = text("Scholomance", 1, 0.82, 0) }), InstanceLockWarningIcon = mk.frame("Frame") })
    end
    fx.activityRows = { fx.activityRow(), fx.activityRow() }
    fx.activityBox = k.scrollBox(fx.activityRows)
    fx.noteArt = { mk.tex(), mk.tex() }
    fx.noteBox = mk.frame("EditBox")
    fx.note = mk.art(mk.frame("ScrollFrame", { EditBox = fx.noteBox }), fx.noteArt)
    fx.lines = { mk.tex(), mk.tex() }
    fx.activities = mk.art(mk.frame("Frame", { BarTop = fx.lines[1], BarMiddle = fx.lines[2], PlayStyleDropdown = k.dropdown(),
        VoiceChatDropdown = k.dropdown(), VoiceChatLabel = text("Voice", 1, 0.82, 0),
        LevelRangesCheckbox = mk.frame("Frame", { Text = text("All levels", 1, 0.82, 0), Checkbox = check() }),
        ScrollBox = fx.activityBox, ScrollBar = k.scrollBar(), Comment = fx.note }), fx.lines)
    fx.rolesArt = mk.tex()
    fx.rolesSection = mk.art(mk.frame("Frame"), { fx.rolesArt })
    fx.categoryView = mk.frame("Frame", { CategoryButtons = fx.kinds })
    -- Both foot buttons are 28 high and stand 16 above the page's lower edge.
    fx.post, fx.back = k.panelButton("List Myself"), k.panelButton("Back")
    sized(fx.post, 109, 28, { "BOTTOMRIGHT", nil, "BOTTOMRIGHT", -21, 16 })
    sized(fx.back, 111, 28, { "BOTTOMLEFT", nil, "BOTTOMLEFT", 21, 16 })
    local listInset, listInsetBg = inset()
    fx.divider = mk.frame("Frame")
    fx.listing = page("LFGListingFrame", { Inset = listInset, RolesSection = fx.rolesSection, DividerFrame = fx.divider,
        SoloRoleButtons = mk.frame("Frame", fx.solo), CategoryView = fx.categoryView, ActivityView = fx.activities,
        GroupRoleButtons = mk.frame("Frame", { RoleIcon = fx.groupRole, RolePollButton = fx.poll, RoleDropdown = fx.roleDropdown }),
        NewPlayerFriendlyButton = fx.friendly, PostButton = fx.post, BackButton = fx.back,
        LockedView = mk.frame("Frame", { ErrorText = text("Only the leader", 1, 0.82, 0), ActivityText = text("Listed for", 1, 0.82, 0) }) }, 0)
    fx.pages.LFGListingFrame.insetBg = listInsetBg
    mk.w(fx.listing).w, mk.w(fx.listing).h = 458, 535  -- LFGParentFrame's size; the pages fill it

    -- The window: no art of its own, a close button under its name, the eye, three side tabs.
    for i, key in ipairs({ "ListingTab", "BrowsingTab", "WhoListingTab" }) do
        local t = mk.frame("Frame", { Background = mk.tex(), Icon = mk.tex(), SelectedTexture = mk.tex(), TabGlow = mk.tex(),
            HighlightTexture = mk.tex() })
        mk.w(t.SelectedTexture).shown = i == 1
        mk.w(t).points = { { "TOPLEFT", nil, "TOPRIGHT", 0, -60 * i } }
        fx.tabs[i], fx[key] = t, t
    end
    fx.close = g("LFGParentFrameCloseButton", mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }))
    mk.w(fx.close).points = { { "TOPRIGHT", nil, "TOPRIGHT", 1, 0 } }
    fx.eye = g("LFGParentFramePortrait", mk.button("Button"))
    fx.win = g("LFGParentFrame", mk.frame("Frame", { ListingTab = fx.tabs[1], BrowsingTab = fx.tabs[2], WhoListingTab = fx.tabs[3] }))
    mk.w(fx.win).shown, mk.w(fx.win)._frameLevel = false, 5
    -- Blizzard's LFGParentFrame_SetActiveTab: one page shows, its tab is checked.
    function fx.open(i)
        for n, name in ipairs({ "LFGListingFrame", "LFGBrowseFrame", "LFGWhoListFrame" }) do
            mk.w(fx.pages[name].frame).shown = n == i
            mk.w(fx.tabs[n].SelectedTexture).shown = n == i
        end
    end
    return fx
end

-- C_Traits as the talent window reads it, from plain test data:
-- d.groups = { { id, name, spent } }, d.free, d.staged = { nodeID, ... },
-- d.nodes = { { id, group, rank, max, x, y, entry, name, spell } } (one entry and one definition per node).
-- S.traitCalls counts the calls by name; a call that would change a talent raises.
function S.traits(d)
    local T = {}
    S.traitCalls = {}
    local function count(name) S.traitCalls[name] = (S.traitCalls[name] or 0) + 1 end
    local function node(key, id)
        for _, n in ipairs(d.nodes) do if n[key] == id then return n end end
    end
    function T.GetGroupDisplayInfoByTreeID(tree)
        count("GetGroupDisplayInfoByTreeID")
        local out = {}
        for i, g in ipairs(d.groups) do
            out[i] = { groupID = g.id, treeID = tree, orderIndex = i, displayName = g.name, icon = 136000 + i }
        end
        return out
    end
    function T.GetGroupCurrencyInfo(_, ids)
        count("GetGroupCurrencyInfo")
        local out = {}
        for _, g in ipairs(d.groups) do
            for _, id in ipairs(ids) do
                if id == g.id then out[#out + 1] = { traitNodeGroupID = g.id, currencyInfos = { { traitCurrencyID = 1, quantity = 0, spent = g.spent } } } end
            end
        end
        return out
    end
    function T.GetTreeCurrencyInfo(_, _, excludeStaged)
        count("GetTreeCurrencyInfo")
        assert(excludeStaged == false, "the staged state, like Blizzard's window")
        return { { traitCurrencyID = 1, quantity = d.free, spent = 0 } }
    end
    function T.GetTreeNodes()
        count("GetTreeNodes")
        local out = {}
        for i, n in ipairs(d.nodes) do out[i] = n.id end
        return out
    end
    function T.GetNodeInfo(_, id)
        count("GetNodeInfo")
        local n = node("id", id)
        return { ID = id, posX = n.x, posY = n.y, ranksPurchased = n.rank, currentRank = n.rank, activeRank = n.rank,
            maxRanks = n.max, groupIDs = { n.group }, entryIDs = { n.entry }, activeEntry = { entryID = n.entry, rank = n.rank } }
    end
    function T.GetEntryInfo(_, entry)
        count("GetEntryInfo")
        return { definitionID = entry + 1000, maxRanks = node("entry", entry).max }
    end
    function T.GetDefinitionInfo(def)
        count("GetDefinitionInfo")
        local n = node("entry", def - 1000)
        return { spellID = n.spell, overrideName = n.name }
    end
    function T.GetStagedChanges()
        count("GetStagedChanges")
        return d.staged or {}, {}, {}
    end
    for _, name in ipairs({ "PurchaseRank", "RefundRank", "RefundAllRanks", "SetSelection", "CommitConfig", "RollbackConfig",
        "ResetTree", "ResetTreeByCurrency", "CascadeRepurchaseRanks", "ClearCascadeRepurchaseHistory" }) do
        T[name] = function() error("C_Traits." .. name .. " changes talents: not for an addon's skin", 2) end
    end
    return T
end

-- PlayerSpellsFrame with the Camelot talent tab. fx.layoutAdds counts regions given to the points
-- display (a ResizeLayoutFrame); fx.nodes are talent buttons, which no skin may touch.
function S.foreverTalents(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, kit = k, layoutAdds = 0 }
    local t = {}
    for _, key in ipairs({ "Background", "BackgroundBorder", "DividerHorizontalLeft", "DividerHorizontalRight",
        "DividerVerticalLeft", "DividerVerticalRight", "ClassBackground", "OverlayBackgroundRight", "OverlayBackgroundMid" }) do
        t[key] = mk.tex()
    end
    t.specBackgrounds = { t.ClassBackground, t.OverlayBackgroundRight, t.OverlayBackgroundMid }
    -- The dual spec switch: the active spec carries a check mark, the locked one a lock (inline
    -- art at the end of the text, ClassTalentsFrameTabMixin:GetTabText).
    fx.primary = k.tab(true, "Primary |A:Talents-Checkmark-c60:15:20|a")
    fx.secondary = k.tab(false, "Secondary |A:Talents-lock-c60:14:10|a")
    mk.w(fx.secondary).enabled = false  -- dual spec not unlocked yet
    t.TabSystem = mk.frame("Frame", { tabs = { fx.primary, fx.secondary } })
    fx.apply = k.panelButton("Apply Changes")
    fx.copy = k.panelButton("Copy")
    fx.reset = mk.button("Button", { Icon = mk.tex() })
    fx.undo = mk.button("Button", { Icon = mk.tex() })
    fx.search = mk.frame("EditBox", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex() })
    fx.searchOptions = mk.button("Button", { Arrow = mk.tex() })
    fx.loadout = k.dropdown()
    fx.activeLabel = k.text("Active")
    fx.activate = k.panelButton("Activate")
    fx.currency = mk.frame("Frame", { Border = mk.tex(), UnspentLabel = k.text("Unspent"), })
    for _, m in ipairs({ "CreateTexture", "CreateFontString", "CreateMaskTexture" }) do
        mk.w(fx.currency)[m] = function() fx.layoutAdds = fx.layoutAdds + 1 return S.newWidget() end
    end
    function fx.treeHead(name)
        return mk.frame("Frame", { Name = k.text(name), Icon = mk.tex(), MainRing = mk.tex(), TextBackground = mk.tex(),
            Text = k.text("7"), Divider = mk.tex() })
    end
    fx.heads = { fx.treeHead("Arms"), fx.treeHead("Fury"), fx.treeHead("Protection") }
    fx.nodes = { mk.button("Button", { Icon = mk.tex(), StateBorder = mk.tex(), SpendText = k.text("1") }, { "Normal", "Highlight" }) }
    for key, v in pairs({ ApplyButton = fx.apply, InspectCopyButton = fx.copy, ResetButton = fx.reset, UndoButton = fx.undo,
        SearchBox = fx.search, SearchOptionsDropdown = fx.searchOptions, LoadSystem = mk.frame("Frame", { Dropdown = fx.loadout }),
        ActiveSpec = mk.frame("Frame", { ActiveLabel = fx.activeLabel, ActivateButton = fx.activate }),
        ClassCurrencyDisplay = fx.currency, treeHeaders = fx.heads, ButtonsParent = mk.frame("Frame") }) do
        t[key] = v
    end
    -- Blizzard's own getters of the tab (TalentFrameBaseMixin): the config and tree it shows.
    fx.configID, fx.treeID = 7, 11
    t.GetConfigID = function() return fx.configID end
    t.GetTalentTreeID = function() return fx.treeID end
    fx.talentArt = t
    fx.talents = mk.frame("Frame", t)
    mk.w(fx.talents)._frameLevel = 100
    mk.w(fx.talents).GetChildren = function() return fx.nodes[1] end
    fx.tabs = { k.tab(false, "Specialization"), k.tab(true, "Talents"), k.tab(false, "Spellbook") }
    fx.max = mk.button("Button", nil, { "Normal", "Pushed", "Highlight" })
    fx.win, fx.art = k.window({ TalentsFrame = fx.talents, TabSystem = mk.frame("Frame", { tabs = fx.tabs }),
        MaximizeMinimizeButton = mk.frame("Frame", { MaximizeButton = fx.max,
            MinimizeButton = mk.button("Button", nil, { "Normal", "Pushed", "Highlight" }) }) })
    k.g("PlayerSpellsFrame", fx.win)
    fx.title, fx.close = fx.win.TitleContainer.TitleText, fx.win.CloseButton
    return fx
end

-- The profession window of WoW Forever (Blizzard_Professions/Camelot/Blizzard_ProfessionsFrame.xml):
-- one window with the side tabs, the overview page (BookPage, Blizzard_ProfessionsBook/Camelot) and
-- the crafting page (S.foreverCrafting below).
function S.foreverProfessions(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, kit = k, panels = {} }
    -- ProfessionsRankBarTemplate: no StatusBar; art, a mask and the text on a frame of its own.
    function fx.rankBar(text, ratio, width, left)
        local label = k.text(text)
        local bar = mk.frame("Frame", { Background = mk.tex(), Border = mk.tex(), Fill = mk.tex(), Flare = mk.tex(),
            Mask = mk.tex(), Rank = mk.frame("Frame", { Text = label }), ratio = ratio, overrideFillAnchorLeft = left })
        mk.w(bar).w = width
        return bar, label
    end
    -- ProfessionButtonTemplate: protected (SecureFrameTemplate).
    function fx.spell(name, sub)
        local b = mk.button("CheckButton", { IconTexture = mk.tex(), IconBorder = mk.tex(), IconTextureOverlay = mk.tex(),
            OutlineMask = mk.tex(), Flash = mk.tex(), spellString = k.text(name, 1, 0.82, 0),
            subSpellString = k.text(sub or "") }, { "Pushed", "Highlight", "Checked" })
        S.protect(mk.w(b))
        return b
    end
    local function panel(key, primary, name)
        local p = { bg = mk.tex(), name = k.text(name, 1, 0.82, 0), header = k.text("Fishing", 1, 0.82, 0),
            missing = k.text("Learn it from a trainer.") }
        p.bar, p.barText = fx.rankBar(name .. " 76/150", 76 / 150, primary and 441 or 190, 2)
        p.spells = { fx.spell(name, "Journeyman"), fx.spell("Find Minerals") }
        local keys = { Background = p.bg, ProfessionName = p.name, missingHeader = p.header, missingText = p.missing,
            StatusBar = p.bar, SpellButton1 = p.spells[1], SpellButton2 = p.spells[2], spellButtons = p.spells }
        if primary then
            p.unlearn = mk.button("Button", { Icon = mk.tex(), Overlay = mk.tex() })
            keys.UnlearnButton, keys.specialization, keys.isPrimary = p.unlearn, k.text(""), true
        end
        p.frame = mk.frame("Frame", keys)
        fx.panels[key] = p
        return p.frame
    end
    local content = {}
    for _, key in ipairs({ "PrimaryProfession1", "PrimaryProfession2" }) do content[key] = panel(key, true, "Blacksmithing") end
    for _, key in ipairs({ "SecondaryProfession1", "SecondaryProfession2", "SecondaryProfession3" }) do
        content[key] = panel(key, false, "Cooking")
    end
    fx.book = mk.frame("Frame", { ProfessionsContentFrame = mk.frame("Frame", content) })
    -- LargeSideTabButtonTemplate.
    local function sideTab(chosen)
        local t = mk.frame("Frame", { Background = mk.tex(), SelectedTexture = mk.tex(), HighlightTexture = mk.tex(),
            Icon = mk.tex(), TabGlow = mk.tex() })
        mk.w(t.SelectedTexture).shown = chosen
        return t
    end
    fx.overviewTab, fx.tab1, fx.tab2 = sideTab(true), sideTab(false), sideTab(false)
    fx.crafting = S.foreverCrafting and S.foreverCrafting(mk, k, fx) or mk.frame("Frame")
    fx.win, fx.art = k.window({ BookPage = fx.book, CraftingPage = fx.crafting, ProfessionsOverviewTab = fx.overviewTab,
        rightProfessionTabs = { fx.tab1, fx.tab2 } })
    k.g("ProfessionsFrame", fx.win)
    fx.title, fx.close = fx.win.TitleContainer.TitleText, fx.win.CloseButton
    return fx
end

-- The crafting page of that window (Blizzard_ProfessionsCrafting.xml, Blizzard_ProfessionsRecipeList.xml,
-- Blizzard_ProfessionsRecipeSchematicForm.xml). Fills fx.c with the parts the tests look at.
function S.foreverCrafting(mk, k, fx)
    local c = { rows = {} }
    fx.c = c
    local function kids(f, list) mk.w(f).GetChildren = function() return unpack(list) end return f end
    -- ProfessionsRecipeListRecipeTemplate
    function c.recipe(name, nameWidth, locked)
        local label = k.text(name, 1, 1, 1)
        mk.w(label).GetStringWidth = function() return nameWidth end
        local lock, skill = mk.button("Button"), mk.button("Button", { Icon = mk.tex(), Text = k.text("1") })
        mk.w(lock).shown, mk.w(lock).w, mk.w(skill).w = locked and true or false, 17, 26
        local row = mk.button("Button", { Label = label, Count = k.text(" [3] "), SkillUps = skill, LockedIcon = lock,
            SelectedOverlay = mk.tex(), HighlightOverlay = mk.tex() })
        mk.w(row.Count).shown = false
        mk.w(row).w = 272
        return row
    end
    -- ProfessionsRecipeListCategoryTemplate (ListHeaderVisualTemplate)
    function c.category(name)
        local row = mk.button("Button", { CollapseButton = mk.button("Button", { Icon = mk.tex() }),
            ButtonText = k.text(name, 0.5, 0.5, 0.5), RankBar = mk.frame("StatusBar", { BorderLeft = mk.tex(),
            BorderRight = mk.tex(), BorderMid = mk.tex(), Background = mk.tex(), Rank = k.text("") }) },
            { "Normal", "Highlight" })
        local w = mk.w(row)
        function w:SetNormalFontObject(o) self.normalFont = o end
        function w:SetHighlightFontObject(o) self.highlightFont = o end
        return row
    end
    -- ProfessionsRecipeListDividerTemplate
    function c.divider()
        local row = mk.frame("Frame", { Label = k.text("Unlearned", 1, 0.82, 0) })
        c.dividerArt = { mk.tex(), mk.tex() }
        mk.art(row, c.dividerArt)
        return row
    end
    c.head, c.row1, c.row2, c.div = c.category("Weapons"), c.recipe("Copper Axe", 80), c.recipe("A very long recipe name", 400, true), c.divider()
    c.rows[1], c.rows[2], c.rows[3], c.rows[4] = c.head, c.row1, c.row2, c.div
    c.box, c.scrollBar = k.scrollBox(c.rows), k.scrollBar()
    c.search = mk.frame("EditBox", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex(), searchIcon = mk.tex() })
    c.filter = k.dropdown()
    c.list = mk.frame("Frame", { Background = mk.tex(), BackgroundNineSlice = mk.frame("Frame"),
        NoResultsText = k.text("No results"), FilterDropdown = c.filter, SearchBox = c.search, ScrollBox = c.box,
        ScrollBar = c.scrollBar })
    -- ProfessionsReagentSlotBaseTemplate in a ResizeLayoutFrame
    function c.slot(name)
        local b = mk.button("Button", { SlotBackground = mk.tex(), Icon = mk.tex(), IconBorder = mk.tex(), CropFrame = mk.tex() },
            { "Normal", "Highlight" })
        return mk.frame("Frame", { Name = k.text(name, 1, 1, 1), Button = b })
    end
    c.slot1, c.slot2 = c.slot("Copper Bar"), c.slot("Weak Flux")
    c.reagents = kids(mk.frame("Frame", { Label = k.text("Reagents:", 1, 0.82, 0) }), { c.slot1, c.slot2 })
    c.optional = kids(mk.frame("Frame", { Label = k.text("Optional:", 1, 0.82, 0) }), {})
    c.track = mk.button("CheckButton", { Text = k.text("Track recipe") }, { "Normal", "Pushed", "Highlight", "Checked" })
    c.output, c.desc, c.cooldown = k.text("Copper Axe", 1, 1, 1), k.text("An axe."), k.text("Cooldown", 1, 0.1, 0.1)
    c.formArt = { mk.tex(), mk.tex(), mk.tex() }
    c.form = mk.frame("Frame", { Background = c.formArt[1], MinimalBackground = c.formArt[2], NineSlice = mk.frame("Frame"),
        OutputIcon = mk.button("Button", { Icon = mk.tex() }), OutputText = c.output, Description = c.desc, Cooldown = c.cooldown,
        Reagents = c.reagents, OptionalReagents = c.optional, TrackRecipeCheckbox = c.track,
        QualityDialog = mk.frame("Frame", { Bg = mk.tex() }), Details = mk.frame("Frame", { BackgroundTop = mk.tex() }) })
    mk.art(c.form, c.formArt)
    c.bar, c.barText = fx.rankBar("Blacksmithing 76/150", 76 / 150, 453, nil)
    c.create, c.createText = k.panelButton("Create")
    c.createAll = k.panelButton("Create All")
    c.amount = mk.frame("EditBox", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex(),
        IncrementButton = mk.button("Button", nil, { "Normal", "Pushed", "Highlight" }),
        DecrementButton = mk.button("Button", nil, { "Normal", "Pushed", "Highlight" }) })
    c.help = mk.button("Button", { I = mk.tex(), Ring = mk.tex() })
    c.pageArt = mk.tex()
    local page = mk.frame("Frame", { RecipeList = c.list, SchematicForm = c.form, RankBar = c.bar, CreateButton = c.create,
        CreateAllButton = c.createAll, CreateMultipleInputBox = c.amount, TutorialButton = c.help })
    mk.art(page, { c.pageArt })
    for _, f in ipairs({ page, c.list, c.form }) do mk.w(f).shown = true end
    return page
end

-- The spellbook of WoW Forever (Blizzard_PlayerSpells/SpellBook with Camelot/SpellBook): the tab
-- SpellBookFrame of PlayerSpellsFrame; the specialization tab is Camelot's empty stub.
function S.foreverSpellBook(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, kit = k, layoutAdds = 0, calls = 0 }
    local function layout(f)  -- a layout frame: every region or method call from outside is counted
        for _, m in ipairs({ "CreateTexture", "CreateFontString", "CreateMaskTexture" }) do
            mk.w(f)[m] = function() fx.layoutAdds = fx.layoutAdds + 1 return S.newWidget() end
        end
        return f
    end
    -- SpellBookItemTemplate
    function fx.spell(name, sub)
        local text = layout(mk.frame("Frame", { Name = k.text(name, 0.2, 0.1, 0), SubName = k.text(sub or "", 0.2, 0.1, 0),
            RequiredLevel = k.text("", 0.2, 0.1, 0) }))
        local b = mk.button("Button", { Icon = mk.tex(), Border = mk.tex(), BorderShadow = mk.tex(), IconHighlight = mk.tex(),
            IconMask = mk.tex(), Arrow = mk.tex(), TrainableBackplate = mk.tex(), TrainableShadow = mk.tex(),
            LevelLinkLock = mk.tex(), ActionBarHighlight = mk.tex(), GlyphIcon = mk.tex(), BorderSheen = mk.tex() })
        local f = mk.frame("Frame", { Backplate = mk.tex(), TextContainer = text, Button = b, Name = text.Name, SubName = text.SubName })
        mk.w(f.Backplate).alpha = 0.25
        return f
    end
    -- SpellBookHeaderTemplate
    function fx.header(name)
        return mk.frame("Frame", { Text = k.text(name, 0.2, 0.1, 0), Border = mk.tex(), Backplate = mk.tex() })
    end
    fx.head, fx.spell1, fx.spell2, fx.passive = fx.header("Fire"), fx.spell("Fireball", "Rank 3"), fx.spell("Pyroblast"),
        fx.spell("Ignite", "Passive")
    fx.page1, fx.page2 = { fx.head, fx.spell1, fx.spell2 }, { fx.passive }
    local function view(list)
        local v = layout(mk.frame("Frame"))
        mk.w(v).GetChildren = function() return unpack(list) end
        mk.w(v).GetNumChildren = function() return #list end
        return v
    end
    fx.view1, fx.view2 = view(fx.page1), view(fx.page2)
    fx.pageText = k.text("Page 1 / 2", 0.2, 0.1, 0)
    fx.prev, fx.next = mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }),
        mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" })
    fx.paging = layout(mk.frame("Frame", { PageText = fx.pageText, PrevPageButton = fx.prev, NextPageButton = fx.next }))
    local function counted() fx.calls = fx.calls + 1 end
    fx.paged = mk.frame("Frame", { View1 = fx.view1, View2 = fx.view2, ViewFrames = { fx.view1, fx.view2 },
        PagingControls = fx.paging, RegisterCallback = counted, ForEachFrame = counted, GetFrames = counted })
    fx.bookArt = {}
    for _, key in ipairs({ "TopBar", "BookBGHalved", "BookBGLeft", "BookBGRight", "BookCornerFlipbook", "Bookmark" }) do
        fx.bookArt[key] = mk.tex()
    end
    fx.tab1, fx.tab2 = k.tab(true), k.tab(false)
    fx.search = mk.frame("EditBox", { Left = mk.tex(), Middle = mk.tex(), Right = mk.tex() })
    fx.settings = mk.button("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" })
    fx.help = mk.button("Button", { I = mk.tex(), Ring = mk.tex() })
    local keys = { CategoryTabSystem = mk.frame("Frame", { tabs = { fx.tab1, fx.tab2 } }), SearchBox = fx.search,
        SettingsDropdown = fx.settings, HelpPlateButton = fx.help, PagedSpellsFrame = fx.paged,
        SearchPreviewContainer = mk.frame("Frame", { Bg = mk.tex() }),
        AssistedCombatRotationSpellFrame = mk.frame("Frame", { Border = mk.tex() }) }
    for key, v in pairs(fx.bookArt) do keys[key] = v end
    fx.book = mk.frame("Frame", keys)
    mk.w(fx.book).shown = false
    fx.spec = layout(mk.frame("Frame"))  -- ClassSpecFrameTemplate: "Stub for Camelot"
    fx.win, fx.art = k.window({ SpellBookFrame = fx.book, SpecFrame = fx.spec, TalentsFrame = mk.frame("Frame"),
        TabSystem = mk.frame("Frame", { tabs = { k.tab(false, "Talents"), k.tab(true, "Spellbook") } }) })
    k.g("PlayerSpellsFrame", fx.win)
    fx.title, fx.close = fx.win.TitleContainer.TitleText, fx.win.CloseButton
    return fx
end

-- Blizzard_MirrorTimer/Mainline: MirrorTimerContainer (an Edit Mode system and VerticalLayoutFrame)
-- with three MirrorTimerTemplate frames. `fx.start(i, kind, label, value, max)` does what
-- MirrorTimerMixin:Setup does to the widgets.
function S.mirrorTimers(mk)
    local k = npcKit(mk)
    local fx = { globals = k.globals, kit = k, timers = {}, adds = 0, info = {} }
    local function timer()
        local bar = mk.frame("StatusBar")
        local bw = mk.w(bar)
        bw.min, bw.max, bw.value = 0, 1, 0
        function bw:GetValue() return self.value end
        function bw:GetMinMaxValues() return self.min, self.max end
        local t = { bar = bar, text = k.text(""), textBorder = mk.tex(), border = mk.tex(), bg = mk.tex() }
        t.frame = mk.frame("Frame", { StatusBar = bar, Text = t.text, TextBorder = t.textBorder, Border = t.border })
        mk.w(t.frame).GetRegions = function() return t.textBorder, t.bg, t.text, t.border end
        mk.w(t.frame).shown = false
        return t
    end
    local list = {}
    for i = 1, 3 do
        fx.timers[i] = timer()
        list[i] = fx.timers[i].frame
    end
    fx.box = mk.frame("Frame", { mirrorTimers = list })
    for _, m in ipairs({ "CreateTexture", "CreateFontString", "Layout", "SetPoint", "SetScale" }) do
        mk.w(fx.box)[m] = function() fx.adds = fx.adds + 1 end
    end
    k.g("MirrorTimerContainer", fx.box)
    k.g("GetMirrorTimerInfo", function(i)
        local e = fx.info[i]
        if not e then return "UNKNOWN", 0, 0, 0, 0, "" end
        return e.kind, e.value, e.max, e.scale, e.paused, e.label
    end)
    function fx.start(i, kind, label, value, max, scale)
        local t = fx.timers[i]
        fx.kinds = fx.kinds or {}
        fx.kinds[t.frame] = kind
        fx.info[i] = { kind = kind, value = value * 1000, max = max * 1000, scale = scale or -1, paused = 0, label = label }
        local bw = mk.w(t.bar)
        bw.barTexture, bw.min, bw.max, bw.value = "ui-castingbar-filling-applyingcrafting", 0, max, value
        mk.w(t.text).text = label
        mk.w(t.frame).shown = true
    end
    return fx
end

-- Nameplates (the small frames over units in the world). S.plates[unit] is the plate the client hands
-- to addons; a forbidden plate (friendly units in instances) is not in it. The plate is protected:
-- an addon call that the client blocks in combat raises. Its UnitFrame is Blizzard's own drawing.
-- S.plateUnits[unit] = { name, level, kind, reaction, player, class, threat, combat, mark, tapped, quest,
-- castTarget }; a value that is S.SECRET answers with a secret value, like most of them in an instance fight.
S.plates, S.plateUnits, S.SECRET = {}, {}, {}
-- Atlas: a named picture of the game. The stub knows every name but the ones set to false in S.atlases.
S.atlases = {}
C_Texture = C_Texture or {}
C_Texture.GetAtlasInfo = C_Texture.GetAtlasInfo or function(name) return S.atlases[name] ~= false and { width = 32, height = 32 } or nil end
C_NamePlate = {
    GetNamePlateForUnit = function(unit)
        assert(not issecretvalue(unit), "secret unit token")
        return S.plates[unit]
    end,
    GetNamePlates = function()
        local out = {}
        for _, p in pairs(S.plates) do out[#out + 1] = p end
        return out
    end,
    SetNamePlateSize = function()
        if S.inCombat then error("ADDON_ACTION_BLOCKED: SetNamePlateSize in combat", 2) end
    end,
}
-- A plate appears for the unit; forbidden: the client keeps it to itself.
function S.plate(unit, info, forbidden)
    local p = CreateFrame("Frame", nil, WorldFrame)
    p.UnitFrame = CreateFrame("Button", nil, p)
    p.UnitFrame.alpha = 1
    S.protect(p)
    -- Blizzard's extras on its frame; the tests read ignoreAlpha.
    for _, key in ipairs({ "WidgetContainer", "SoftTargetFrame" }) do
        local w = CreateFrame("Frame", nil, p.UnitFrame)
        w.SetIgnoreParentAlpha = function(self, v) self.ignoreAlpha = v end
        p.UnitFrame[key] = w
    end
    -- The click area. The client allows a change outside a fight and in the tick a plate gets its unit
    -- (S.plateTick); a call at another time raises here so a test sees it. hitPoints is what is set.
    p.hitPoints = { "blizzard" }
    p.hitCalls = 0
    function p:CanChangeHitTestPoints() return not S.inCombat or S.plateTick == true end
    function p:GetHitTestPoints() return self.hitPoints end
    local function change(m, fn)
        p[m] = function(self, arg)
            if not self:CanChangeHitTestPoints() then error("ADDON_ACTION_BLOCKED: " .. m, 2) end
            self.hitCalls = self.hitCalls + 1
            fn(self, arg)
        end
    end
    change("SetHitTestPoints", function(self, points) self.hitPoints = points end)
    change("SetAllHitTestPoints", function(self, region) self.hitPoints = { all = region } end)
    change("ClearAllHitTestPoints", function(self) self.hitPoints = {} end)
    p.SetStackingBoundsFrame = function() error("the stacking bounds of a plate are Blizzard's", 2) end
    S.plateUnits[unit] = info or {}
    if not forbidden then S.plates[unit] = p end
    S.plateTick = true
    S.fire(forbidden and "FORBIDDEN_NAME_PLATE_UNIT_ADDED" or "NAME_PLATE_UNIT_ADDED", unit)
    S.plateTick = nil
    return p
end
function S.unplate(unit)
    local p = S.plates[unit]
    S.fire("NAME_PLATE_UNIT_REMOVED", unit)
    S.plates[unit], S.plateUnits[unit] = nil, nil
    return p
end
-- Unit queries that answer from S.plateUnits for nameplate units and like the stub before for all others.
-- Returns the function that puts the old ones back. S.plateWorld = { target = unit, focus = unit, role = "TANK" }.
function S.plateApi()
    local names = { "UnitExists", "UnitIsUnit", "UnitName", "UnitEffectiveLevel", "UnitClassification", "UnitReaction",
        "UnitIsPlayer", "UnitThreatSituation", "UnitAffectingCombat", "UnitIsTapDenied", "GetRaidTargetIndex",
        "UnitGroupRolesAssigned", "UnitClass", "UnitSpellTargetName", "UnitDetailedThreatSituation", "SetUnitCursorTexture",
        "GetGuildInfo", "C_CVar",
        -- Not answered here: a test sets them itself, the restore takes them away again.
        "UnitSpellTargetClass", "PlayerIsSpellTarget", "UnitNameFromGUID", "UnitClassFromGUID", "C_ClassColor", "C_Spell",
        "C_SpellBook", "C_CurveUtil", "C_TooltipInfo", "C_Secrets", "SPELL_INTERRUPTED_BY" }
    local old = {}
    for _, n in ipairs(names) do old[n] = _G[n] end
    local questLog = C_QuestLog
    S.plateWorld = {}
    local function of(unit) return type(unit) == "string" and S.plateUnits[unit] or nil end
    -- kind: what type() says about the value when it is secret.
    local function answer(key, default, kind, fallback)
        return function(unit, ...)
            assert(not issecretvalue(unit), "secret unit token")
            local u = of(unit)
            if not u then return fallback and fallback(unit, ...) end
            local v = u[key]
            if v == S.SECRET then return S.secret(key, kind) end
            if v == nil then return default end
            return v
        end
    end
    function UnitExists(unit)
        if unit == "target" or unit == "focus" or unit == "mouseover" then
            if S.plateWorld[unit] == S.SECRET then return S.secret(unit, "boolean") end
            return S.plateWorld[unit] ~= nil
        end
        return of(unit) ~= nil or old.UnitExists(unit)
    end
    function UnitIsUnit(a, b)
        assert(not issecretvalue(a) and not issecretvalue(b), "UnitIsUnit with a secret token")
        if S.plateWorld[b] == S.SECRET then return S.secret("same", "boolean") end
        if b == "target" or b == "focus" or b == "mouseover" or b:find("^soft") then return S.plateWorld[b] == a end
        return a == b
    end
    -- The player's threat on a unit: tanking, state, percent, raw percent, amount. threatPct and
    -- threatValue of the unit answer; without threatPct the unit has no entry for the player.
    function UnitDetailedThreatSituation(who, unit)
        assert(who == "player", "threat of the player")
        local pct = answer("threatPct", nil, "number")(unit)
        if type(pct) == "nil" then return nil end
        return false, answer("threat", nil, "number")(unit), pct, pct, answer("threatValue", 0, "number")(unit)
    end
    -- The game draws the cursor's picture for the unit into a texture; `cursor` of the unit is its name.
    S.cursorCalls = 0
    function SetUnitCursorTexture(texture, unit)
        S.cursorCalls = S.cursorCalls + 1
        local v = answer("cursor", nil, "string")(unit)
        if v == nil then return false end
        texture.cursor = v
        return true
    end
    GetGuildInfo = answer("guild", nil, "string")
    -- Blizzard's switches of the soft target signs; S.plateWorld.cvars[name] = false switches one off.
    C_CVar = setmetatable({ GetCVarBool = function(name)
        local set = S.plateWorld.cvars
        if set and set[name] ~= nil then return set[name] end
        return true
    end }, { __index = old.C_CVar })
    -- The class of a player: its name and its key (the key of RAID_CLASS_COLORS).
    function UnitClass(unit)
        local u = of(unit)
        if not u then return old.UnitClass(unit) end
        if u.class == S.SECRET then return S.secret("class", "string"), S.secret("classKey", "string") end
        return u.class, u.class
    end
    UnitSpellTargetName = answer("castTarget", nil, "string")
    C_QuestLog = setmetatable({ UnitIsRelatedToActiveQuest = answer("quest", false, "boolean") }, { __index = questLog })
    UnitName = answer("name", "Scarlet Guard", "string", old.UnitName)
    UnitEffectiveLevel = answer("level", 60, "number", old.UnitEffectiveLevel)
    UnitClassification = answer("kind", "normal", "string", old.UnitClassification)
    UnitReaction = answer("reaction", 2, "number", old.UnitReaction)
    UnitIsPlayer = answer("player", false, "boolean", old.UnitIsPlayer)
    UnitAffectingCombat = answer("combat", false, "boolean")
    UnitIsTapDenied = answer("tapped", false, "boolean")
    GetRaidTargetIndex = answer("mark", nil, "number", old.GetRaidTargetIndex)
    function UnitThreatSituation(who, unit)
        assert(who == "player", "threat of the player")
        return answer("threat", nil, "number")(unit)
    end
    function UnitGroupRolesAssigned(unit)
        if unit == "player" and S.plateWorld.role then return S.plateWorld.role end
        return old.UnitGroupRolesAssigned(unit)
    end
    return function()
        for _, n in ipairs(names) do _G[n] = old[n] end
        C_QuestLog = questLog
        for unit in pairs(S.plates) do S.plates[unit], S.plateUnits[unit] = nil, nil end
        S.plateUnits, S.plateWorld = {}, nil
    end
end
