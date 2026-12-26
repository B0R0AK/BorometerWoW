local _, ns = ...

-- Info bar: the minimap's info fields (clock, gold, bags, ...) as a row or a column of small dark
-- tiles that can stand anywhere: the number large in gold, its unit small beside it, plain text
-- light. A tile that needs attention gets a coloured edge and number.
-- Off until switched on. Updates by event or one slow tick; no OnUpdate.
local M = {}
ns.InfoBar = M
local Theme = ns.Theme
local C = Theme.color
local F = ns.MinimapFields

ns.Config:Register("infobar", {
    enabled = false,
    fields = { gold = true, bags = true, durability = true, guild = true, friends = true, fps = true, latency = true },
    plate = true, alpha = 0.85,
    size = 14, height = 24, space = 6, vertical = false,
    valueFont = "display", labelFont = "body", labelSize = 11,  -- keys of Look:TextFontChoices
    -- outline: a key of Look.OUTLINE_LIST; missing: the look's own setting.
    clockTime = "blizz",    -- blizz (as on the minimap) | local | server
    clockFormat = "blizz",  -- blizz (as on the minimap) | 24 | 12
})

local EDGE = 10                 -- from the edge of a tile to its text
local GAP = 4                   -- between a number and its unit
local holder
local buttons = {}              -- key -> button
local shown = {}                -- the keys in the bar, in order
local ticker, ticks = nil, 0
local pending = false

local function cfg() return ns.Config:Get("infobar") end

-- The fields a player can pick, in the minimap's order.
function M.Keys() return F.Order() end

-- The number: warning colour, the field's own colour, gold; plain text is light.
local function paint(b)
    local def = b.def
    local ink = b.level == "bad" and C.neg or b.level == "warn" and C.lite
        or def.ink and def.ink(def) or def.parts and C.gold or C.text
    b.text:SetTextColor(ink[1], ink[2], ink[3])
end

local function button(key)
    local b = buttons[key]
    if b then return b end
    b = CreateFrame("Button", nil, holder)
    b.def = F.DEFS[key]
    b.text = b:CreateFontString(nil, "OVERLAY")
    b.text:SetPoint("LEFT", EDGE, 0)
    b.unitText = b:CreateFontString(nil, "OVERLAY")
    b.unitText:SetPoint("RIGHT", -EDGE, 0)
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, ring = C.hair, keepRing = true })
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnEnter", F.OnEnter)
    b:SetScript("OnLeave", function(self)
        F.OnLeave(self)
        paint(self)
    end)
    F.AddWheel(b, function() M.Refresh() end)
    -- A click may change what the field shows (latency: home or world).
    b:SetScript("OnClick", function(self, mouse)
        F.OnClick(self, mouse)
        M.Refresh()
    end)
    buttons[key] = b
    return b
end

-- Writes one field's number and unit; true when its width or visibility changed.
local function draw(key)
    local b = buttons[key]
    local def = b.def
    local ok, value, unit = pcall(def.parts or def.text, def)
    -- A secret value (a number the game hides in combat) leaves the tile empty.
    if not ok or type(value) ~= "string" or not ns.IsPlain(value) then value = "" end
    unit = value ~= "" and unit or ""
    local has = value ~= ""
    local changed = has ~= b.has
    b.has = has
    if has and (value ~= b.last or unit ~= b.lastUnit) then
        b.last, b.lastUnit = value, unit
        b.text:SetText(value)
        b.unitText:SetText(unit)
        local w = F.TextWidth(b.text, value)
        if unit ~= "" then w = w + GAP + F.TextWidth(b.unitText, unit) end
        if w ~= b.wide then b.wide, changed = w, true end
    end
    local okWarn, level = pcall(def.warn or tostring, def)
    level = okWarn and (level == "bad" or level == "warn") and level or nil
    if b.level ~= level then
        b.level = level
        b.plate:SetRing(level == "bad" and C.neg or level == "warn" and C.lite or C.hair, level and 1 or nil)
    end
    paint(b)
    return changed
end
function M.Button(key) return buttons[key] end  -- tests

-- Places the tiles side by side or one under the other (then all as wide as the widest).
local function layout()
    local o = cfg()
    local wide = 0
    for _, key in ipairs(shown) do
        local b = buttons[key]
        if b.has then wide = math.max(wide, b.wide or 0) end
    end
    local at = 0
    for _, key in ipairs(shown) do
        local b = buttons[key]
        b:SetShown(b.has == true)
        if b.has then
            local w = (o.vertical and wide or (b.wide or 0)) + 2 * EDGE
            b:ClearAllPoints()
            b:SetSize(w, o.height)
            if o.vertical then
                b:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -at)
                at = at + o.height + o.space
            else
                b:SetPoint("LEFT", holder, "LEFT", at, 0)
                at = at + w + o.space
            end
        end
    end
    local long = math.max(at - o.space, 0)
    if o.vertical then
        holder:SetSize(math.max(40, wide + 2 * EDGE), math.max(o.height, long))
    else
        holder:SetSize(math.max(40, long), o.height)
    end
end

-- Reads every field again.
function M.Refresh()
    if not holder or not holder:IsShown() then return end
    local changed = false
    for _, key in ipairs(shown) do
        if draw(key) then changed = true end
    end
    if changed then layout() end
end

-- An event of a field: read again once, shortly after.
local function mark()
    if pending then return end
    pending = true
    C_Timer.After(0.1, function()
        pending = false
        M.Refresh()
    end)
end

-- Fields without an event (fps, latency) are read every 1.5 s, slow ones every 30 s.
local function tick()
    if not holder:IsVisible() then return end
    ticks = ticks + 1
    local slow = ticks % 20 == 0
    local changed = false
    for _, key in ipairs(shown) do
        local t = buttons[key].def.tick
        if t == "quick" or t == "fast" or (t == "slow" and slow) then
            if draw(key) then changed = true end
        end
    end
    if changed then layout() end
end
M.Tick = tick

local function build()
    holder = CreateFrame("Frame", "BoroUIInfoBar", UIParent)
    holder:SetFrameStrata("LOW")
    ns.Mover:Register(holder, "InfoBar", { "BOTTOM", "BOTTOM", 0, 150 }, "Infoleiste")
    M.holder = holder
end

-- Look:FontPath gives the bold cut for BoroUI's text font; small quiet words take the regular one.
local function fontFile(key) return key == "body" and Theme.body or ns.Look:FontPath(key) end

function M:Apply()
    local o = cfg()
    ns.Events:UnregisterAll(M)
    if ticker then
        ns.Scheduler:Cancel(ticker)
        ticker = nil
    end
    if not o.enabled then
        if holder then holder:Hide() end
        return
    end
    if not holder then build() end
    for _, b in pairs(buttons) do
        b:Hide()
        b.has = false
    end
    wipe(shown)
    local wantTick = false
    for _, key in ipairs(F.Order()) do
        if o.fields[key] then
            local b = button(key)
            local def = b.def
            Theme:SetRole(b.text, "headline", C.text, o.size)
            Theme:SetRole(b.unitText, "hint", C.dim, o.labelSize)
            Theme:ApplyOutline(b.text, fontFile(o.valueFont), o.size, o.outline)
            Theme:ApplyOutline(b.unitText, fontFile(o.labelFont), o.labelSize, o.outline)
            b.plate:SetShown(o.plate)
            b.plate:SetFill(C.pitch, o.alpha)
            b.level = false  -- paint the edge again
            b.last, b.wide = nil, nil  -- the font may have changed: measure again
            shown[#shown + 1] = key
            for _, e in ipairs(def.events or {}) do ns.Events:Register(e, M, mark) end
            if def.start then def.start(def) end
            if def.tick then wantTick = true end
        end
    end
    holder:Show()
    for _, key in ipairs(shown) do draw(key) end
    layout()
    if wantTick then ticker = ns.Scheduler:Every(1.5, tick, M) end
end

ns.Events:Register("PLAYER_LOGIN", M, function() M:Apply() end)
