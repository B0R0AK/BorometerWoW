local _, ns = ...
local L = ns.L

-- Addon pins on a wide or round minimap (from Minimap.lua, 02.12.2026). HereBeDragons places pins
-- (Foreverwisp, quest and gathering addons) in the whole square; the mask does not cut frames, so
-- on 4:3 and 16:9 they stood over the card in the cropped stripes (tested 30.11.2026). A light poll
-- (twice a second, only for a cropped shape and a shown map) sets alpha 0 on pins outside the
-- visible band (round: the circle) and gives it back inside. Pins: HereBeDragons' list, small
-- foreign children of the Minimap and of foreign containers on it. A hook keeps alpha 0 when the
-- owner sets it again; only frames this hid are touched, Blizzard's and BoroUI's are skipped.
-- Protected frames (code review 02.12.2026): never Hide/Show, only alpha, nothing in combat.
-- No table per tick: children and regions are walked as varargs, the candidate set is reused.
local Pins = {}
ns.MinimapPins = Pins
local Theme = ns.Theme

local PIN_MAX = 64
local pinHidden = setmetatable({}, { __mode = "k" })
local pinHooked = setmetatable({}, { __mode = "k" })
local pinPoll
local pinBusy = false

local OWN = { "^Minimap", "^Borometer", "^LibDBIcon", "^GameTime", "^TimeManager", "^QueueStatus",
    "^ExpansionLandingPage", "^AddonCompartment" }

local function cfg() return ns.Config:Get("minimap") end
local function keepShare()
    return (Theme.minimapShape[cfg().shape] or Theme.minimapShape.square).keep
end
-- Cropped: a wide band, or the round map (Paket 3: by the distance from the centre).
local function round() return (Theme.minimapShape[cfg().shape] or {}).round == true end
local function wide() return cfg().square and (keepShare() < 1 or round()) end
Pins.Wide = wide

local function locked(f)  -- a protected frame while the game locks them
    return InCombatLockdown() and type(f.IsProtected) == "function" and f:IsProtected() and true or false
end
local function protected(f)
    return type(f.IsProtected) == "function" and f:IsProtected() and true or false
end

local M
Pins.own = setmetatable({}, { __mode = "k" })  -- BoroUI's own frames on the map (badge, texts)
local nameOwn = setmetatable({}, { __mode = "k" })
local function foreignFrame(child)
    M = M or ns:GetModule("Minimap")
    if Pins.own[child] then return false end
    if child == M.border or child == Minimap.ZoomIn or child == Minimap.ZoomOut or child == Minimap.ZoomHitArea then
        return false
    end
    -- A frame's name never changes: the verdict of the patterns is kept per frame (the filter
    -- walks hundreds of children twice a second).
    local known = nameOwn[child]
    if known == nil then
        known = false
        local name = child.GetName and child:GetName()
        if type(name) == "string" then
            for i = 1, #OWN do
                if name:find(OWN[i]) then known = true break end
            end
        end
        nameOwn[child] = known
    end
    return not known
end

-- Zygor's markers by name, the verdict kept per frame like above.
local zgvName = setmetatable({}, { __mode = "k" })
local function isZygorMarker(pin)
    local known = zgvName[pin]
    if known == nil then
        local ok, name = pcall(pin.GetName, pin)
        known = ok and type(name) == "string" and name:find("^ZGVMarker") ~= nil
        zgvName[pin] = known
    end
    return known
end

-- Pins are small against the map (a fixed 64 missed pins on a large map); in screen units.
local function small(f)
    local ratio = (f:GetEffectiveScale() or 1) / (Minimap:GetEffectiveScale() or 1)
    local limit = math.max(PIN_MAX, (Minimap:GetWidth() or 0) * 0.3)
    return (f:GetWidth() or 0) * ratio <= limit and (f:GetHeight() or 0) * ratio <= limit
end

local function addSmall(out, ...)
    for i = 1, select("#", ...) do
        local sub = (select(i, ...))
        if small(sub) then out[sub] = true end
    end
end

local function addCandidate(child, out)
    if not foreignFrame(child) then return end
    -- Zygor's waypoint markers count whatever their size (their arrow can make them larger than
    -- a pin; they are clamped into the band, not hidden; checkPin).
    if isZygorMarker(child) then
        out[child] = true
        return
    end
    if small(child) then
        out[child] = true
    else
        addSmall(out, child:GetChildren())
    end
end

local function addChildren(out, ...)
    for i = 1, select("#", ...) do
        pcall(addCandidate, (select(i, ...)), out)
    end
end

local function pinCandidates(out)
    addChildren(out, Minimap:GetChildren())
    local hbd = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
    if hbd and type(hbd.minimapPins) == "table" then
        for pin in pairs(hbd.minimapPins) do
            if type(pin) == "table" and pin.GetCenter then out[pin] = true end
        end
    end
    for pin in pairs(pinHidden) do out[pin] = true end
    return out
end

-- A pin and its own textures go to alpha 0: an alpha animation on the pin (Foreverwisp's edge
-- marker pulses) overrides the frame's alpha without SetAlpha, so the hook alone did not hold it
-- (30.11.2026); textures at 0 stay invisible under such an animation, and an animation on a
-- texture stays invisible under the frame at 0. Old texture alphas come back with the pin.
local regionAlpha = setmetatable({}, { __mode = "k" })
local ignoredAlpha = setmetatable({}, { __mode = "k" })  -- textures that ignored their pin's alpha

local function keepHidden(self)
    if pinBusy or not (pinHidden[self] or regionAlpha[self]) then return end
    pinBusy = true
    self:SetAlpha(0)
    pinBusy = false
end

-- Pins that BoroUI hid with Hide() (not only alpha): Questie draws some icons in a way alpha does
-- not reach (tested 01.12.2026: QuestieFrame922 at alpha 0 with its texture at 0 still showed an
-- envelope over the head band). While hidden, a Show from the owner is undone; a Hide from the
-- owner means the owner wants it gone, so it is not shown again by BoroUI.
local pinOff = setmetatable({}, { __mode = "k" })
local visHooked = setmetatable({}, { __mode = "k" })
local function keepOff(self)
    if pinBusy or not pinOff[self] or locked(self) then return end
    pinBusy = true
    self:Hide()
    pinBusy = false
end
local function ownerHid(self)
    if pinBusy then return end
    pinOff[self] = nil
end

local hiddenRegions = setmetatable({}, { __mode = "k" })  -- pin -> number of regions when last hidden
local function hideRegions(...)
    for i = 1, select("#", ...) do
        local r = (select(i, ...))
        if type(r.SetAlpha) == "function" and type(r.GetAlpha) == "function" then
            if regionAlpha[r] == nil then
                regionAlpha[r] = r:GetAlpha() or 1
                if not pinHooked[r] then
                    pinHooked[r] = true
                    hooksecurefunc(r, "SetAlpha", keepHidden)
                end
            end
            r:SetAlpha(0)
            -- A texture that ignores its frame's alpha stays visible under a frame at 0 (Questie's
            -- pins; tested 01.12.2026: QuestieFrame922 was "hidden" at alpha 0 and still drawn).
            if type(r.SetIgnoreParentAlpha) == "function" and type(r.IsIgnoringParentAlpha) == "function"
                and r:IsIgnoringParentAlpha() then
                ignoredAlpha[r] = true
                r:SetIgnoreParentAlpha(false)
            end
        end
    end
end

local function hidePin(pin)
    local prot = protected(pin)
    if not pinHooked[pin] and type(pin.SetAlpha) == "function" then
        pinHooked[pin] = true
        hooksecurefunc(pin, "SetAlpha", keepHidden)
    end
    if not prot and not visHooked[pin] and type(pin.Show) == "function" and type(pin.Hide) == "function" then
        visHooked[pin] = true
        hooksecurefunc(pin, "Show", keepOff)
        hooksecurefunc(pin, "Hide", ownerHid)
    end
    pinHidden[pin] = true
    pinBusy = true
    -- Hide() only for pins whose place is known from their anchor (CENTER on the minimap): their
    -- position stays readable while hidden. Others are measured on screen and only go to alpha 0,
    -- or they could never come back. A protected pin is never hidden, only made invisible.
    local okP, p, rel = pcall(pin.GetPoint, pin, 1)
    if not prot and pin:IsShown() and okP and p == "CENTER" and rel == Minimap then
        pinOff[pin] = true
        pin:Hide()
    end
    -- Alpha and regions only when the pin is newly hidden or its owner added regions since (the
    -- hooks hold alpha 0 in between; a pin outside came here every tick).
    local count = select("#", pin:GetRegions())
    if hiddenRegions[pin] ~= count then
        hiddenRegions[pin] = count
        pin:SetAlpha(0)
        hideRegions(pin:GetRegions())
    end
    pinBusy = false
end

local function showRegions(...)
    for i = 1, select("#", ...) do
        local r = (select(i, ...))
        local a = regionAlpha[r]
        if a ~= nil then
            regionAlpha[r] = nil
            r:SetAlpha(a)
        end
        if ignoredAlpha[r] then
            ignoredAlpha[r] = nil
            r:SetIgnoreParentAlpha(true)
        end
    end
end

local function showPin(pin)
    pinHidden[pin] = nil
    hiddenRegions[pin] = nil
    pin:SetAlpha(1)
    if pinOff[pin] then
        pinOff[pin] = nil
        pinBusy = true
        pin:Show()
        pinBusy = false
    end
    showRegions(pin:GetRegions())
end

-- A pin's own scale against the minimap's (offsets in SetPoint count in the pin's units).
local function pinScale(pin)
    local ok, a = pcall(pin.GetEffectiveScale, pin)
    local b = Minimap:GetEffectiveScale()
    if not ok or type(a) ~= "number" or not b or b == 0 then return 1 end
    return a / b
end

-- Half a pin's height in minimap units: a pin is outside as soon as its edge leaves the band
-- (tested 01.12.2026: a 40 px edge marker with its centre just inside drew in the head band).
local function halfHeight(pin)
    local ok, h = pcall(pin.GetHeight, pin)
    if not ok or type(h) ~= "number" then return 0 end
    return h / 2 * pinScale(pin)
end

local function outside(pin, mx, my, ms, band, isRound)
    if not pin:IsShown() and not pinOff[pin] then return false end
    -- Pins placed by HereBeDragons (Questie, Zygor, TomTom) hang CENTER on the minimap with an
    -- offset in its units: the offset says where they are, also when GetCenter gives nothing
    -- (tested 01.12.2026: /boro minimap pins showed "dy -" for every Questie pin, none was hidden,
    -- one stood over the head band).
    local okP, p, rel, rp, ox, oy = pcall(pin.GetPoint, pin, 1)
    if okP and p == "CENTER" and rel == Minimap and rp == "CENTER" and type(oy) == "number" then
        -- The offset counts in the pin's own scale (Questie scales its icons; tested 01.12.2026:
        -- an envelope at 123 of a band of 115 stood above the head band).
        local k = pinScale(pin)
        if isRound then return math.sqrt((ox or 0) ^ 2 + oy ^ 2) * k + halfHeight(pin) > band end
        return math.abs(oy * k) + halfHeight(pin) > band
    end
    -- A pin BoroUI hid has no screen position: without one it stays out (tested 01.12.2026: it
    -- came back each tick and went out again, the envelope flickered). It comes back when its
    -- anchor says inside, or after its owner moves it (the position is measured again then).
    if not my then return pinOff[pin] and true or false end
    local cx, cy = pin:GetCenter()
    if not cy then return pinOff[pin] and true or false end
    local k = pin:GetEffectiveScale() / ms
    if isRound and cx and mx then return math.sqrt((cx * k - mx) ^ 2 + (cy * k - my) ^ 2) + halfHeight(pin) > band end
    return math.abs(cy * k - my) + halfHeight(pin) > band
end

local pinErrors, lastPinError = 0, nil

-- Zygor's waypoint arrow at the map's edge (ZGVMarker…Mini, anchored CENTER on Minimap with an
-- offset on the round map's radius; tested 01.12.2026: on the wide map it stood above the band).
-- It points somewhere, so it is not hidden but pulled towards the centre along its direction
-- until it sits inside the visible band, each time Zygor places it.
local zgvBusy, zgvHooked = false, setmetatable({}, { __mode = "k" })
local function clampZygorMarker(self, point, rel, relPoint, x, y)
    if zgvBusy or point ~= "CENTER" or rel ~= Minimap or type(x) ~= "number" or type(y) ~= "number" then return end
    if not wide() or locked(self) then return end
    local band = (Minimap:GetHeight() or 0) * keepShare() / 2 - 8
    -- Round: pulled in along its direction to the circle.
    local ys = round() and math.sqrt(x * x + y * y) * pinScale(self) or math.abs(y * pinScale(self))
    if band <= 0 or ys <= band then return end
    local k = band / ys
    zgvBusy = true
    self:ClearAllPoints()
    self:SetPoint("CENTER", Minimap, "CENTER", x * k, y * k)
    zgvBusy = false
end
local function hookZygor(m)
    if zgvHooked[m] or type(m.SetPoint) ~= "function" then return end
    zgvHooked[m] = true
    hooksecurefunc(m, "SetPoint", clampZygorMarker)
    local ok, p, rel, rp, x, y = pcall(m.GetPoint, m, 1)
    if ok then clampZygorMarker(m, p, rel, rp, x, y) end
end

local function checkPin(pin, isWide, mx, my, ms, band, isRound)
    -- A protected pin in combat is left alone (hooks included: they test the same).
    if locked(pin) then return end
    if isZygorMarker(pin) then
        hookZygor(pin)
        if pinHidden[pin] then showPin(pin) end
        return
    end
    local out = isWide and outside(pin, mx, my, ms, band, isRound) or false
    if out then
        hidePin(pin)  -- every tick: regions the owner added since go out too
    elseif pinHidden[pin] then
        showPin(pin)
    end
end

-- Zygor's markers by name (ZGVMarker<n>Mini, ZGVMarker<n>MiniFar): the near ones do not hang on
-- the minimap itself (tested 01.12.2026, /boro minimap pins listed only the …MiniFar ones), so
-- they are looked up directly; each is hooked once. The names are built once, not per tick.
local ZGV_NAMES
local function hookZygorMarkers()
    if not rawget(_G, "ZGVMarker1MiniFar") and not rawget(_G, "ZGVMarker1Mini") then return end
    if not ZGV_NAMES then
        ZGV_NAMES = {}
        for i = 1, 30 do
            ZGV_NAMES[#ZGV_NAMES + 1] = "ZGVMarker" .. i .. "Mini"
            ZGV_NAMES[#ZGV_NAMES + 1] = "ZGVMarker" .. i .. "MiniFar"
        end
    end
    for i = 1, #ZGV_NAMES do
        local m = rawget(_G, ZGV_NAMES[i])
        if m then hookZygor(m) end
    end
end

-- Each pin on its own: one odd foreign frame must not stop the rest; /boro minimap pins shows the last error.
local scratch = {}  -- reused candidate set (no table per tick)
function Pins.Filter()
    if not Minimap:IsVisible() then return end
    pcall(hookZygorMarkers)
    local keep = keepShare()
    local isWide, isRound = wide(), round()
    local mx, my = Minimap:GetCenter()
    local ms = Minimap:GetEffectiveScale()
    local band = (Minimap:GetHeight() or 0) * keep / 2
    wipe(scratch)
    for pin in pairs(pinCandidates(scratch)) do
        local ok, err = pcall(checkPin, pin, isWide, mx, my, ms, band, isRound)
        if not ok then
            pinErrors = pinErrors + 1
            lastPinError = err
        end
    end
end

-- The poll runs only while a cropped shape is on; with a square map every pin comes back once.
function Pins.Apply()
    local isWide = wide()
    if isWide and not pinPoll then
            pinPoll = ns.Scheduler:Every(0.5, Pins.Filter, Pins)
    elseif not isWide and pinPoll then
        ns.Scheduler:Cancel(pinPoll)
        pinPoll = nil
        Pins.Filter()
    end
end
function Pins.Polling() return pinPoll ~= nil end

-- /boro minimap pins: what the filter sees, for diagnosis in the game (tables are fine here).
function Pins.Report()
    local P = ns.Debug.Print
    local _, my = Minimap:GetCenter()
    local ms = Minimap:GetEffectiveScale()
    local band = (Minimap:GetHeight() or 0) * keepShare() / 2
    local hbd = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
    P(L("Minimap-Pins: Band %.0f, HereBeDragons %s, Filter %s"):format(band, hbd and "ja" or "nein",
        pinPoll and "an" or "aus"))
    -- Only pins that show, the farthest from the centre first, with what they hang on (tested
    -- 01.12.2026: the first 15 of hundreds were unused pool frames and said nothing).
    local n, shown = 0, {}
    local function nameOf(f)
        if f == nil then return "nil" end
        local ok, nm = pcall(f.GetName, f)
        return (ok and nm) or "?"
    end
    for pin in pairs(pinCandidates({})) do
        n = n + 1
        if pin:IsVisible() or pinOff[pin] then
            local _, cy = pin:GetCenter()
            local okP, pp, prel, prp, ox, oy = pcall(pin.GetPoint, pin, 1)
            local d = (okP and pp == "CENTER" and prel == Minimap and type(oy) == "number") and oy * pinScale(pin)
                or (cy and my and (cy * pin:GetEffectiveScale() / ms - my)) or nil
            shown[#shown + 1] = { pin = pin, d = d, anchor = okP and ("%s>%s:%s %s,%s"):format(tostring(pp),
                nameOf(prel), tostring(prp), type(ox) == "number" and ("%.0f"):format(ox) or "?",
                type(oy) == "number" and ("%.0f"):format(oy) or "?") or "-" }
        end
    end
    table.sort(shown, function(x, y) return math.abs(x.d or 0) > math.abs(y.d or 0) end)
    for i = 1, math.min(12, #shown) do
        local e = shown[i]
        P(("  %s dy %s [%s] a%.2f %s"):format(nameOf(e.pin), e.d and ("%.0f"):format(e.d) or "-", e.anchor,
            e.pin:GetAlpha() or 0, (pinHidden[e.pin] and "versteckt" or "") .. (zgvHooked[e.pin] and " zygor" or "")
            .. (protected(e.pin) and " geschützt" or "")))
    end
    P(L("  %d sichtbar"):format(#shown))
    P(L("  %d Kandidaten"):format(n))
    if pinErrors > 0 then P(L("  %d Fehler, zuletzt: %s"):format(pinErrors, tostring(lastPinError))) end
    local kids = { Minimap:GetChildren() }
    for m = 1, math.min(25, #kids) do
        local child = kids[m]
        P(("  Kind %s %.0fx%.0f"):format(tostring(child:GetName() or "?"), child:GetWidth() or 0,
            child:GetHeight() or 0))
    end
end
