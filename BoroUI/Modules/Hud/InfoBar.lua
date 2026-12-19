local _, ns = ...

-- Info bar: the minimap's info fields (gold, bags, durability, ...) as one short bar that can
-- stand anywhere. Off until switched on. Updates by event or one slow tick; no OnUpdate.
local M = {}
ns.InfoBar = M
local Theme = ns.Theme
local C = Theme.color
local F = ns.MinimapFields

ns.Config:Register("infobar", {
    enabled = false,
    fields = { gold = true, bags = true, durability = true, guild = true, friends = true, fps = true, latency = true },
    plate = true, alpha = 0.85,
    size = 12, height = 24, gap = 18,
})

local PAD = 12
local holder, plate
local buttons, lines = {}, {}   -- key -> button; separator lines between the fields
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
        if w ~= b.w then b.w, changed = w, true end
    end
    F.PaintInk(b)
    return changed
end

-- Places the fields side by side, a thin line between two.
local function layout()
    local o = cfg()
    local x, n = PAD, 0
    for _, key in ipairs(shown) do
        local b = buttons[key]
        b:SetShown(b.has == true)
        if b.has then
            if n > 0 then
                local line = lines[n]
                if not line then
                    line = holder:CreateTexture(nil, "ARTWORK")
                    line:SetTexture(Theme.bar)
                    line:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], C.hairStrong[4])
                    lines[n] = line
                end
                line:ClearAllPoints()
                line:SetPoint("LEFT", holder, "LEFT", x + o.gap / 2, 0)
                line:SetSize(1, o.height - 12)
                line:Show()
                x = x + o.gap
            end
            b:ClearAllPoints()
            b:SetPoint("LEFT", holder, "LEFT", x, 0)
            b:SetSize(b.w or 0, o.height)
            x = x + (b.w or 0)
            n = n + 1
        end
    end
    for i = math.max(n, 1), #lines do lines[i]:Hide() end
    holder:SetSize(math.max(60, x + PAD), o.height)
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
    plate = Theme:Plate(holder, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.85, ring = C.hair })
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
    plate:SetShown(o.plate)
    plate:SetFill(C.pitch, o.alpha)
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
            b.last, b.w = nil, nil  -- the font may have changed: measure again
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
