local _, ns = ...

-- Info bar: the minimap's info fields (gold, bags, durability, ...) as a row or a column of
-- small marks that can stand anywhere. A mark that needs attention gets a coloured edge.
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
    size = 12, height = 24, space = 6, vertical = false,
})

local EDGE = 10                 -- from the edge of a mark to its text
local holder
local buttons = {}              -- key -> button
local shown = {}                -- the keys in the bar, in order
local ticker, ticks = nil, 0
local pending = false

local function cfg() return ns.Config:Get("infobar") end

-- The fields a player can pick, in the minimap's order.
function M.Keys() return F.Order() end

local function button(key)
    local b = buttons[key]
    if b then return b end
    b = CreateFrame("Button", nil, holder)
    b.def = F.DEFS[key]
    b.text = b:CreateFontString(nil, "OVERLAY")
    b.text:SetPoint("CENTER", 0, 0)
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, grad = Theme.grad.lift2, ring = C.hairStrong, keepRing = true })
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnEnter", F.OnEnter)
    b:SetScript("OnLeave", F.OnLeave)
    -- A click may change what the field shows (latency: home or world).
    b:SetScript("OnClick", function(self, mouse)
        F.OnClick(self, mouse)
        M.Refresh()
    end)
    buttons[key] = b
    return b
end

-- Writes one field's text; true when its width or visibility changed.
local function draw(key)
    local b = buttons[key]
    local def = b.def
    local ok, text = pcall(def.text, def)
    if not ok or type(text) ~= "string" or not ns.IsPlain(text) then text = "" end
    local has = text ~= ""
    local changed = has ~= b.has
    b.has = has
    if has and text ~= b.last then
        b.last = text
        b.text:SetText(text)
        local w = F.TextWidth(b.text, text)
        if w ~= b.wide then b.wide, changed = w, true end
    end
    F.PaintInk(b)
    -- Attention: the edge and the text take the warning colour.
    local okWarn, level = pcall(def.warn or tostring, def)
    level = okWarn and (level == "bad" or level == "warn") and level or nil
    local ink = level == "bad" and C.neg or level == "warn" and C.lite or nil
    if ink then b.text:SetTextColor(ink[1], ink[2], ink[3]) end
    if b.level ~= level then
        b.level = level
        b.plate:SetRing(ink or C.hairStrong, ink and 1 or nil)
    end
    return changed
end
function M.Button(key) return buttons[key] end  -- tests

-- Places the marks side by side or one under the other (then all as wide as the widest).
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
            Theme:SetRole(b.text, "label", C.inkSoft, o.size)
            b.plate:SetShown(o.plate)
            b.plate:SetFill(Theme.grad.lift2, o.alpha)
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
