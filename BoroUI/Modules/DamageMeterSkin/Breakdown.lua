local _, ns = ...

-- Head of the spell breakdown in the design "Plakat" (meter.bdHead): name, kind and time, the sum in
-- gold, a hairline. Name and sum can be secret (hidden from addons in combat): they are only shown.
local DMS, Theme = ns.DamageMeterSkin, ns.Theme
local C = Theme.color

DMS.BD_HEAD = 24  -- how far the rows move down for it
local heads = setmetatable({}, { __mode = "k" })  -- breakdown window -> our head

-- What is counted, in Blizzard's words: names of Enum.DamageMeterType and the ends of its texts.
local KINDS = { DamageDone = "DAMAGE_DONE", Dps = "DPS", DamageTaken = "DAMAGE_TAKEN", EnemyDamageTaken = "ENEMY_DAMAGE_TAKEN",
    AvoidableDamageTaken = "AVOIDABLE_DAMAGE_TAKEN", HealingDone = "HEALING_DONE", Hps = "HPS", Absorbs = "ABSORBS",
    Interrupts = "INTERRUPTS", Dispels = "DISPELS" }
local function kindName(kind)
    for key, value in pairs(ns.IsPlain(kind) and Enum.DamageMeterType or {}) do
        if value == kind and KINDS[key] then return rawget(_G, "DAMAGE_METER_TYPE_" .. KINDS[key]) end
    end
end

-- Length of the shown fight in seconds; the game never hides it.
local function seconds(sw)
    if type(C_DamageMeter) ~= "table" then return end
    local kind, id = sw.sessionType, sw.sessionID
    if ns.IsPlain(kind) then return C_DamageMeter.GetSessionDurationSeconds(kind) end
    if not ns.IsPlain(id) then return end
    for _, s in ipairs(C_DamageMeter.GetAvailableCombatSessions()) do
        if ns.IsPlain(s.sessionID) and s.sessionID == id then return s.durationSeconds end
    end
end

-- Runs after every refresh of the window.
function DMS.FillHead(sw)
    local h = heads[sw]
    if not (h and h:IsShown()) then return end
    h.name:SetText(sw.sourceName or "")
    local kind = kindName(sw.damageMeterType) or ""
    local ok, s = pcall(seconds, sw)
    if ok and ns.IsPlain(s) and type(s) == "number" and s > 0 then
        kind = ("%s%s%d:%02d"):format(kind, kind ~= "" and " · " or "", math.floor(s / 60), math.floor(s % 60))
    end
    h.kind:SetText(kind)
    -- The window's own sum is from the moment of the click; the rows carry the current one.
    local sum = sw.totalAmount
    for _, entry in sw:EnumerateEntryFrames() do
        sum = entry.sessionTotalValue or sum
        break
    end
    -- In a list by damage per second a total would be another number than the rows'.
    if ns.IsPlain(sw.showsValuePerSecondAsPrimary) and sw.showsValuePerSecondAsPrimary then sum = nil end
    h.sum:SetText(sum and AbbreviateLargeNumbers(sum) or "")
end

local function build(sw)
    local h = CreateFrame("Frame", nil, sw)
    -- Left and right as Blizzard's rows (DamageMeterSourceWindow.lua).
    h:SetPoint("TOPLEFT", sw, "TOPLEFT", 20, -4)
    h:SetPoint("TOPRIGHT", sw, "TOPRIGHT", -22, -4)
    h:SetHeight(30)
    local function text(ink, file, size, ...)
        local fs = Theme:Text(h, nil, ink, "headline")
        Theme:ApplyOutline(fs, file, size, "slugthick")
        fs:SetWordWrap(false)
        fs:SetPoint(...)
        return fs
    end
    h.name = text(C.text, Theme.caps, 22, "BOTTOMLEFT", 0, 4)
    -- Clear of Blizzard's close button in the corner.
    h.sum = text(C.gold, Theme.display, 24, "BOTTOMRIGHT", -6, 4)
    h.kind = text(C.dim, Theme.caps, 12, "BOTTOMLEFT", h.name, "BOTTOMRIGHT", 10, 2)
    h.kind:SetPoint("BOTTOMRIGHT", h.sum, "BOTTOMLEFT", -8, 2)
    h.kind:SetJustifyH("LEFT")
    h.line = Theme:Hairline(h, h, "bottom", C.ctlEdge)
    heads[sw] = h
    if type(sw.Refresh) == "function" then hooksecurefunc(sw, "Refresh", DMS.FillHead) end
    return h
end

-- Shows or hides the head of a window. Blizzard's list hangs on the window's background picture, so
-- moving that picture makes the room. Call it after everything that measures rows: the list has to
-- take its new size in Blizzard's own run, not in ours (taint: marks of addon code on Blizzard's values).
function DMS.PlaceHead(sw)
    local on, now = DMS.Config().bdHead == true, heads[sw]
    if on == (now ~= nil and now:IsShown()) then return end
    ns.Combat:Defer(function()
        local h = heads[sw] or build(sw)
        h:SetShown(on)
        local bg = sw.Background
        bg:ClearAllPoints()
        bg:SetPoint("TOPLEFT", sw, "TOPLEFT", 0, on and -DMS.BD_HEAD or 0)
        bg:SetPoint("BOTTOMRIGHT", sw, "BOTTOMRIGHT", 0, 0)
        DMS.FillHead(sw)
    end)
end
DMS._heads = heads  -- tests only
