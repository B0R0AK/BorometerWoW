local _, ns = ...
local L = ns.L

-- The stats column of the rebuilt character tab: BoroUI's own card and rows over Blizzard's stats list.
-- Every row is filled by Blizzard's own update function (PAPERDOLL_STATINFO), so label, value and tooltip
-- are Blizzard's. A stat can be a "secret value" (data the game hides from addons, in some fights): the
-- update function then fails for addon code, and Blizzard's own list shows instead of this column.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain
local SL = ns.CharacterSlots
local X = ns.CharacterExtras

local ST = {}
ns.CharacterStats = ST

local ROW, HEAD, GAP, WIDTH, VIEW = 18, 24, 6, 193, 360
local RESIST = { { stat = "ARCANE_RESIST" }, { stat = "FIRE_RESIST" }, { stat = "FROST_RESIST" },
    { stat = "NATURE_RESIST" }, { stat = "SHADOW_RESIST" } }
-- Blizzard's list listens to these for the player; here they refill the column, once per frame.
local UNIT = { "UNIT_STATS", "UNIT_DAMAGE", "UNIT_ATTACK_SPEED", "UNIT_RANGEDDAMAGE", "UNIT_ATTACK", "UNIT_ATTACK_POWER",
    "UNIT_RANGED_ATTACK_POWER", "UNIT_SPELL_HASTE", "UNIT_MAXHEALTH", "UNIT_MAXPOWER", "UNIT_RESISTANCES" }
local OTHER = { "COMBAT_RATING_UPDATE", "PLAYER_DAMAGE_DONE_MODS", "SPELL_POWER_CHANGED", "SKILL_LINES_CHANGED",
    "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }

local frame, scroll, body, thumb
local rows, heads = {}, {}
local total, offset = 0, 0

local function enter(self)
    local tip = rawget(_G, "PaperDollStatTooltip")
    if type(self.onEnterFunc) == "function" then
        pcall(self.onEnterFunc, self)
    elseif type(tip) == "function" then
        pcall(tip, self)
    end
end
local function leave() if GameTooltip then GameTooltip:Hide() end end

-- A row. Blizzard's update functions write into the keys Label and Value, so they carry these names.
local function row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, body)
    r:SetSize(WIDTH, ROW)
    r.Value = Theme:Text(r, nil, C.gold, "headline")
    r.Value:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    r.Label = Theme:Text(r, nil, C.inkSoft, "label")
    r.Label:SetPoint("LEFT", r, "LEFT", 0, 0)
    r.Label:SetPoint("RIGHT", r.Value, "LEFT", -6, 0)
    r.Label:SetJustifyH("LEFT")
    r:EnableMouse(true)
    r:SetScript("OnEnter", enter)
    r:SetScript("OnLeave", leave)
    rows[i] = r
    return r
end

-- A section head: small capitals and a line to the right edge.
local function head(i, title, y)
    local h = heads[i]
    if not h then
        h = { text = Theme:Text(body, Theme.fs.micro, C.dimmer, "labelBold") }
        h.line = Theme:PixelLine(body:CreateTexture(nil, "ARTWORK"), true)
        h.line:SetTexture(Theme.bar)
        h.line:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], C.hairStrong[4] or 1)
        h.line:SetPoint("LEFT", h.text, "RIGHT", 8, 0)
        h.line:SetPoint("RIGHT", h.text, "LEFT", WIDTH, 0)
        heads[i] = h
    end
    h.text:ClearAllPoints()
    h.text:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(y + 9))
    h.text:SetText(IsPlain(title) and type(title) == "string" and Theme.Upper(title) or "")
    h.text:Show()
    h.line:Show()
end

local function clear(r)
    r.onEnterFunc, r.UpdateTooltip, r.tooltip, r.tooltip2, r.tooltip3 = nil, nil, nil, nil, nil
    r.Label:SetText("")
    r.Value:SetText("")
    r.Value:SetTextColor(C.gold[1], C.gold[2], C.gold[3], 1)
    r:Show()
end

-- Lets Blizzard fill the row. true: show it; false: Blizzard hides this stat; nil: the client refused (secret).
local function fill(r, stat, info)
    local entry = info[stat.stat]
    if type(entry) ~= "table" or type(entry.updateFunc) ~= "function" then return false end
    if type(stat.showFunc) == "function" then
        local ok, show = pcall(stat.showFunc)
        if ok and IsPlain(show) and show == false then return false end
    end
    clear(r)
    local ok, value = pcall(entry.updateFunc, r, "player", stat.id)
    if not ok then
        ST.lastError = value
        return nil
    end
    if not r:IsShown() then return false end
    if stat.hideAt ~= nil and IsPlain(value) and value == stat.hideAt then return false end
    local label, text = r.Label:GetText(), r.Value:GetText()
    if label == nil or (IsPlain(label) and label == "") then return false end
    -- Without Blizzard's colon and colour codes: the label is quiet, the number gold. Secret text stays untouched.
    if IsPlain(label) and type(label) == "string" then r.Label:SetText((label:gsub(":%s*$", ""))) end
    if IsPlain(text) and type(text) == "string" then
        r.Value:SetText((text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
    end
    return true
end

-- Blizzard's categories for the player in Blizzard's order, then the resistances as its list adds them.
local function sections()
    local out = {}
    local cats = rawget(_G, "PAPERDOLL_STATCATEGORIES")
    for _, cat in ipairs(type(cats) == "table" and cats or {}) do
        if type(cat) == "table" and type(cat.stats) == "table" and (cat.unit == nil or cat.unit == "player") then
            out[#out + 1] = { title = cat.categoryName, stats = cat.stats }
        end
    end
    out[#out + 1] = { title = rawget(_G, "STAT_CATEGORY_RESISTANCE"), stats = RESIST }
    return out
end

local function placeThumb()
    local view = scroll:GetHeight()
    view = IsPlain(view) and type(view) == "number" and view > 0 and view or VIEW
    local range = math.max(0, total - view)
    offset = math.max(0, math.min(range, offset))
    scroll:SetVerticalScroll(offset)
    thumb:SetShown(range > 0)
    if range <= 0 then return end
    local size = math.max(20, view * view / total)
    thumb:SetHeight(size)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -3, -10 - (view - size) * offset / range)
end

-- Fills every row. Returns false when a stat was refused, so the caller shows Blizzard's list.
local function layout()
    local info = rawget(_G, "PAPERDOLL_STATINFO")
    if type(info) ~= "table" then return false end
    local y, n, h, refused = 0, 0, 0, false
    local function put(r)
        n = n + 1
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
        y = y + ROW
    end
    for _, sec in ipairs(sections()) do
        local top, before = y, n
        y = y + HEAD
        for _, stat in ipairs(sec.stats) do
            local r = row(n + 1)
            local shown = fill(r, stat, info)
            if shown == nil then refused = true end
            if shown then put(r) else r:Hide() end
        end
        if n > before then
            h = h + 1
            head(h, sec.title, top)
            y = y + GAP
        else
            y = top
        end
    end
    -- BoroUI's own section: durability of all worn gear and what the repair costs.
    local o = SL.Config()
    local top, before = y, n
    y = y + HEAD
    local share, low = nil, nil
    if o.average and o.durability ~= "off" then share, low = SL.Durability() end
    if share then
        local r = row(n + 1)
        clear(r)
        r.Label:SetText(L("Haltbarkeit"))
        r.Value:SetText(X.Percent(share))
        -- Red when a piece is about to break, however the rest stands.
        if low and low < SL.ALARM then r.Value:SetTextColor(C.neg[1], C.neg[2], C.neg[3], 1) end
        put(r)
    end
    local cost = o.average and ns.CharacterInfo.RepairCost()
    if cost then
        local r = row(n + 1)
        clear(r)
        r.Label:SetText(L("Reparatur"))
        r.Value:SetText(X.Money(cost))
        put(r)
    end
    if n > before then
        h = h + 1
        head(h, L("Ausrüstung"), top)
    else
        y = top
    end
    for i = n + 1, #rows do rows[i]:Hide() end
    for i = h + 1, #heads do
        heads[i].text:Hide()
        heads[i].line:Hide()
    end
    total = y
    body:SetHeight(math.max(1, y))
    placeThumb()
    ST.count, ST.heads = n, h  -- tests
    return not refused
end

local listening = false
local function listen(on)
    if on == listening then return end
    listening = on
    if not on then
        frame:UnregisterAllEvents()
        return
    end
    -- An event name this client does not know raises an error: each one is tried on its own.
    for _, e in ipairs(UNIT) do pcall(frame.RegisterUnitEvent, frame, e, "player") end
    for _, e in ipairs(OTHER) do pcall(frame.RegisterEvent, frame, e) end
end

-- Stat events come in bursts: one refill a frame later, and only while Blizzard's stats pane is up.
local pending = false
local function refill()
    pending = false
    local holder = rawget(_G, "CharacterStatsPaneScrollBox")
    if listening and isWidget(holder) and holder:IsVisible() then ST.Paint() else listen(false) end
end
local function later()
    if pending then return end
    pending = true
    C_Timer.After(0, refill)
end

local function build(holder)
    frame = CreateFrame("Frame", nil, holder)
    frame:SetPoint("TOPLEFT", holder, "TOPLEFT", 8, -2)
    frame:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -8, 8)
    local level = type(holder.GetFrameLevel) == "function" and holder:GetFrameLevel()
    frame:SetFrameLevel((type(level) == "number" and level or 1) + 20)
    -- Blizzard's list under the column is made invisible by its alpha; the column does not follow it.
    frame:SetIgnoreParentAlpha(true)
    frame:EnableMouse(true)  -- keeps the pointer off Blizzard's rows below
    Theme:Plate(frame, { radius = R.popover, fill = C.pitch, alpha = 0.55, ring = C.hair, quiet = true })
    scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -6)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 8)
    body = CreateFrame("Frame", nil, scroll)
    body:SetSize(WIDTH, 1)
    scroll:SetScrollChild(body)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta * ROW * 3
        placeThumb()
    end)
    thumb = frame:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(Theme.bar)
    thumb:SetWidth(3)
    thumb:SetVertexColor(C.thumb[1], C.thumb[2], C.thumb[3], 1)
    frame:SetScript("OnEvent", later)
    frame:SetScript("OnHide", function() listen(false) end)
    ST.frame, ST.scroll = frame, scroll
end

function ST.Rows() return rows, heads end  -- tests
function ST.Offset() return offset end

-- Shows the column over Blizzard's list, or Blizzard's list where the column is off or was refused.
function ST.Paint()
    local holder = rawget(_G, "CharacterStatsPaneScrollBox")
    if not isWidget(holder) then return end
    local on = SL.Rebuilt()
    if on and not frame then build(holder) end
    local ok = on and layout()
    ST.blocked = on and not ok
    holder:SetAlpha(ok and 0 or 1)
    if not frame then return end
    frame:SetShown(ok and true or false)
    listen(on)
end
