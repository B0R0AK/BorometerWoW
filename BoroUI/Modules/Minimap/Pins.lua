local _, ns = ...
local L = ns.L

-- Addon pins on the round minimap: a light poll hides pins outside the circle
-- (alpha 0) and gives them back inside. Only frames this hid are touched.
-- Protected frames: never Hide/Show, only alpha, nothing in combat.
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
-- Cropped: the round map cuts the square map's corners.
local function wide() return cfg().square and (Theme.minimapShape[cfg().shape] or {}).round == true end
Pins.Wide = wide
-- Cut: the visible map is smaller than the square map frame; half its width and height and its lean, or nil.
local function cut()
    if wide() then return end
    local T = ns.MinimapTakeover
    local w, h = T.ViewSize()
    if type(w) ~= "number" or type(h) ~= "number" then return end
    local lean = ns.MinimapLook.Lean()
    if w == h and lean == 0 then return end
    return w * (1 - lean) / 2, h / 2, ns.MinimapLook.Slope()
end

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
    -- The verdict of the name patterns, kept per frame.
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

-- Zygor's markers by name, kept per frame.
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

local smallOf = setmetatable({}, { __mode = "k" })
local smallScale, smallLimit
-- The minimap's scale and the size limit of a pin, read once per pass.
local mapScale, pinLimit = 1, PIN_MAX
local function readMap()
    mapScale = Minimap:GetEffectiveScale() or 1
    if mapScale == 0 then mapScale = 1 end
    pinLimit = math.max(PIN_MAX, (Minimap:GetWidth() or 0) * 0.3)
    if mapScale ~= smallScale or pinLimit ~= smallLimit then
        smallScale, smallLimit = mapScale, pinLimit
        wipe(smallOf)
    end
end

-- Pins are small against the map (screen units). The verdict is kept per frame until the map's
-- scale or size changes: a pin does not turn into a panel.
local function small(f)
    local known = smallOf[f]
    if known ~= nil then return known end
    local ratio = (f:GetEffectiveScale() or 1) / mapScale
    known = (f:GetWidth() or 0) * ratio <= pinLimit and (f:GetHeight() or 0) * ratio <= pinLimit
    smallOf[f] = known
    return known
end

-- A hidden frame BoroUI did not hide needs no look: nothing would happen to it (the unused pins of
-- an addon's pool are most of the map's children). Declared below.
local pinOff
local function idle(f)
    return not f:IsShown() and not pinOff[f] and not pinHidden[f]
end

-- The children of a large child, kept as a list like the map's own (select(i, ...) in a loop
-- costs the square of their number).
local subKids = setmetatable({}, { __mode = "k" })
local function readSub(parent, ...)
    local n = select("#", ...)
    local t = subKids[parent]
    if not t or t.n ~= n or t.age >= Pins.KIDS_KEEP then
        t = { ... }
        t.n, t.age = n, 0
        subKids[parent] = t
    end
    t.age = t.age + 1
    return t
end
local function addSmall(out, parent)
    local t = readSub(parent, parent:GetChildren())
    for i = 1, t.n do
        local sub = t[i]
        if not idle(sub) and small(sub) then out[sub] = true end
    end
end

local function addCandidate(child, out)
    if idle(child) or not foreignFrame(child) then return end
    -- Zygor's markers count whatever their size; they are clamped, not hidden.
    if isZygorMarker(child) then
        out[child] = true
        return
    end
    if small(child) then
        out[child] = true
    else
        addSmall(out, child)
    end
end

-- The minimap's children, kept as a list until their number changes (or KIDS_KEEP passes went by):
-- walking the varargs with select(i, ...) costs the square of their number, and a quest addon
-- parents hundreds of pooled pins to the map.
local kids, kidsN, kidsAge = {}, -1, 0
local viaMap = setmetatable({}, { __mode = "k" })  -- pins reached as children of the map
Pins.KIDS_KEEP = 120
-- True when the list was read anew.
local function readKids(...)
    local n = select("#", ...)
    kids, kidsN, kidsAge = { ... }, n, 0
    wipe(viaMap)
    for i = 1, n do viaMap[kids[i]] = true end
    return true
end

-- Between two readings of the list only children that show (or that BoroUI hid) are looked at:
-- a quest addon keeps hundreds of unused pins on the map, and asking each one "shown?" twice a
-- second was nearly all of a pass. A pooled pin that is shown reports itself through the hooks.
local live = setmetatable({}, { __mode = "k" })
local watched = setmetatable({}, { __mode = "k" })
local function wake(self) live[self] = true end
local function wakeIf(self, on) if on then live[self] = true end end
local function watch(child)
    if watched[child] then return end
    watched[child] = true
    if type(child.Show) == "function" then hooksecurefunc(child, "Show", wake) end
    if type(child.SetShown) == "function" then hooksecurefunc(child, "SetShown", wakeIf) end
end

local function addAll(out, full)
    if full then
        wipe(live)
        for i = 1, kidsN do
            local c = kids[i]
            if foreignFrame(c) then
                watch(c)
                if not idle(c) then live[c] = true end
            end
        end
    end
    for c in pairs(live) do
        if idle(c) then live[c] = nil else addCandidate(c, out) end
    end
end
function Pins._Live() local n = 0 for _ in pairs(live) do n = n + 1 end return n end  -- report, tests

local function pinCandidates(out)
    readMap()
    -- The list is only fetched when it is read anew: handing over well above a thousand children
    -- was nearly all of a pass.
    local full = false
    kidsAge = kidsAge + 1
    if Minimap:GetNumChildren() ~= kidsN or kidsAge >= Pins.KIDS_KEEP then full = readKids(Minimap:GetChildren()) end
    -- One guard for the whole walk; only if a frame throws, each child gets its own.
    if not pcall(addAll, out, full) then
        for i = 1, kidsN do pcall(addCandidate, kids[i], out) end
    end
    local hbd = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
    if hbd and type(hbd.minimapPins) == "table" then
        for pin in pairs(hbd.minimapPins) do
            -- Pins that are children of the map were looked at above.
            if not viaMap[pin] and type(pin) == "table" and pin.GetCenter and not (pin.IsShown and idle(pin)) then
                out[pin] = true
            end
        end
    end
    for pin in pairs(pinHidden) do out[pin] = true end
    return out
end
function Pins._ForgetKids() kidsN = -1 wipe(subKids) end  -- tests

-- A pin and its textures go to alpha 0 (an alpha animation overrides the frame's alpha);
-- the old texture alphas come back with the pin.
local regionAlpha = setmetatable({}, { __mode = "k" })
local ignoredAlpha = setmetatable({}, { __mode = "k" })  -- textures that ignored their pin's alpha

local function keepHidden(self)
    if pinBusy or not (pinHidden[self] or regionAlpha[self]) then return end
    pinBusy = true
    self:SetAlpha(0)
    pinBusy = false
end

-- Pins hidden with Hide(): a Show from the owner is undone, a Hide from the owner is kept.
pinOff = setmetatable({}, { __mode = "k" })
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
            -- A texture that ignores its parent's alpha stays visible under a frame at 0.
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
    -- Hide() only for pins whose place is known from their anchor; others only go to alpha 0.
    -- A protected pin is never hidden.
    local okP, p, rel = pcall(pin.GetPoint, pin, 1)
    if not prot and pin:IsShown() and okP and p == "CENTER" and rel == Minimap then
        pinOff[pin] = true
        pin:Hide()
    end
    -- Alpha and regions only when newly hidden or the owner added regions.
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

-- A pin's scale against the minimap's (inside a pass the map's scale is already read).
local inPass = false
local function pinScale(pin)
    local ok, a = pcall(pin.GetEffectiveScale, pin)
    local b = inPass and mapScale or Minimap:GetEffectiveScale()
    if not ok or type(a) ~= "number" or not b or b == 0 then return 1 end
    return a / b
end

-- Half a pin's height in minimap units; k is its scale against the map, when already known.
local function halfHeight(pin, k)
    local ok, h = pcall(pin.GetHeight, pin)
    if not ok or type(h) ~= "number" then return 0 end
    return h / 2 * (k or pinScale(pin))
end

-- Scale and half height of a pin, kept for KEEP passes: they change with a setting of the pin's
-- addon, not while the player walks, and reading both was most of a pass.
local kOf, hOf = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local keptPasses = 0
Pins.KEEP = 20
local function measure(pin)
    local k = kOf[pin]
    if k then return k, hOf[pin] end
    k = pinScale(pin)
    local h = halfHeight(pin, k)
    kOf[pin], hOf[pin] = k, h
    return k, h
end
local function forgetMeasures()
    keptPasses = 0
    wipe(kOf)
    wipe(hOf)
end
Pins._Forget = forgetMeasures  -- tests

-- Is the pin outside the circle of radius `band`? With `halfW` the visible map is a rectangle
-- halfW by band (or a parallelogram that leans), and the pin's centre counts.
local function outside(pin, mx, my, ms, band, halfW, lean)
    if not pin:IsShown() and not pinOff[pin] then return false end
    -- Pins anchored CENTER on the minimap: the offset says where they are.
    local okP, p, rel, rp, ox, oy = pcall(pin.GetPoint, pin, 1)
    if okP and p == "CENTER" and rel == Minimap and rp == "CENTER" and type(oy) == "number" then
        -- The offset counts in the pin's own scale.
        local k, half = measure(pin)
        if halfW then return math.abs((ox or 0) - lean * oy) * k > halfW or math.abs(oy) * k > band end
        return math.sqrt((ox or 0) ^ 2 + oy ^ 2) * k + half > band
    end
    -- A hidden pin without a screen position stays out.
    if not my then return pinOff[pin] and true or false end
    local cx, cy = pin:GetCenter()
    if not cy then return pinOff[pin] and true or false end
    local k = pin:GetEffectiveScale() / ms
    if not (cx and mx) then return pinOff[pin] and true or false end
    if halfW then return math.abs(cx * k - mx - lean * (cy * k - my)) > halfW or math.abs(cy * k - my) > band end
    return math.sqrt((cx * k - mx) ^ 2 + (cy * k - my) ^ 2) + halfHeight(pin) > band
end

local pinErrors, lastPinError = 0, nil

-- Zygor's waypoint arrow: pulled towards the centre into the circle, not hidden.
local zgvBusy, zgvHooked = false, setmetatable({}, { __mode = "k" })
local function clampZygorMarker(self, point, rel, relPoint, x, y)
    if zgvBusy or point ~= "CENTER" or rel ~= Minimap or type(x) ~= "number" or type(y) ~= "number" then return end
    if not wide() or locked(self) then return end
    local band = (Minimap:GetHeight() or 0) / 2 - 8
    local ys = math.sqrt(x * x + y * y) * pinScale(self)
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

local function checkPin(pin, isWide, mx, my, ms, band, halfW, lean)
    -- A protected pin in combat is left alone.
    if locked(pin) then return end
    if isZygorMarker(pin) then
        hookZygor(pin)
        if pinHidden[pin] then showPin(pin) end
        return
    end
    local out = isWide and outside(pin, mx, my, ms, band, halfW, lean) or false
    if out then
        -- A pin BoroUI hid with Hide() and that is still hidden needs nothing more; one that only went
        -- to alpha 0 is looked at every tick (regions the owner added since go out too).
        if not (pinOff[pin] and not pin:IsShown()) then hidePin(pin) end
    elseif pinHidden[pin] then
        showPin(pin)
    end
end

-- Zygor's markers are looked up by name; each is hooked once.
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

-- Each pin on its own: one odd frame must not stop the rest.
local scratch = {}  -- reused candidate set (no table per tick)
local lastScale
function Pins.Filter()
    if not Minimap:IsVisible() then return end
    pcall(hookZygorMarkers)
    local isWide = wide()
    local mx, my = Minimap:GetCenter()
    local ms = Minimap:GetEffectiveScale()
    local band = (Minimap:GetHeight() or 0) / 2
    -- A cut map hides the pins outside its rectangle.
    local halfW, halfH, lean = cut()
    if halfW then isWide, band = true, halfH end
    local clock = type(debugprofilestop) == "function" and debugprofilestop
    local t0 = clock and clock()
    wipe(scratch)
    keptPasses = keptPasses + 1
    if keptPasses >= Pins.KEEP or ms ~= lastScale then forgetMeasures() end
    lastScale = ms
    inPass = true
    local set = pinCandidates(scratch)
    local t1, n = clock and clock(), 0
    for pin in pairs(set) do
        n = n + 1
        local ok, err = pcall(checkPin, pin, isWide, mx, my, ms, band, halfW, lean)
        if not ok then
            pinErrors = pinErrors + 1
            lastPinError = err
        end
    end
    inPass = false
    Pins.lastCost = clock and (clock() - t0) or 0
    -- For /boro minimap pins: where a pass spends its time.
    Pins.lastCollect, Pins.lastCount = clock and (t1 - t0) or 0, n
    Pins.passes = (Pins.passes or 0) + 1
end

-- The poll: pins only move on the map while the player moves, the map turns or zooms, or a pin is
-- added. Standing still, a full pass runs every REST seconds only.
Pins.REST = 2
local sinceFull, lastKids, lastZoom = 0, -1, nil
local function moving()
    local speed = type(GetUnitSpeed) == "function" and GetUnitSpeed("player")
    if type(speed) ~= "number" or not ns.IsPlain(speed) or speed > 0 then return true end
    if type(GetCVar) == "function" and GetCVar("rotateMinimap") == "1" then return true end
    return false
end
function Pins.Tick()
    if not Minimap:IsVisible() then return end
    Pins.ticks = (Pins.ticks or 0) + 1
    sinceFull = sinceFull + Pins.TICK
    local kids = Minimap:GetNumChildren()
    local zoom = type(Minimap.GetZoom) == "function" and Minimap:GetZoom() or nil
    local changed = kids ~= lastKids or zoom ~= lastZoom
    if sinceFull < Pins.REST and not changed and not moving() then return end
    -- A costly pass (hundreds of pins from a quest addon) runs half as often while walking; a new
    -- pin or a zoom is still served at once.
    if not changed and (Pins.lastCost or 0) > Pins.SLOW_MS and sinceFull < Pins.TICK * 2 then return end
    sinceFull, lastKids, lastZoom = 0, kids, zoom
    Pins.Filter()
end
Pins.TICK = 0.5
Pins.SLOW_MS = 0.5

-- The poll runs only for the round map and for a map cut to a format.
function Pins.Apply()
    local isWide = wide() or cut() ~= nil
    if isWide and not pinPoll then
            pinPoll = ns.Scheduler:Every(Pins.TICK, Pins.Tick, Pins)
    elseif not isWide and pinPoll then
        ns.Scheduler:Cancel(pinPoll)
        pinPoll = nil
        Pins.Filter()
    end
end
function Pins.Polling() return pinPoll ~= nil end

-- /boro minimap pins: what the filter sees.
function Pins.Report()
    local P = ns.Debug.Print
    local _, my = Minimap:GetCenter()
    local ms = Minimap:GetEffectiveScale()
    local band = (Minimap:GetHeight() or 0) / 2
    local hbd = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
    P(L("Minimap-Pins: Band %.0f, HereBeDragons %s, Filter %s"):format(band, hbd and "ja" or "nein",
        pinPoll and "an" or "aus"))
    -- Only pins that show, the farthest first.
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
    local hbdN = 0
    if hbd and type(hbd.minimapPins) == "table" then for _ in pairs(hbd.minimapPins) do hbdN = hbdN + 1 end end
    P(L("  Kinder der Karte %d (davon im Blick %d), HereBeDragons-Pins %d"):format(select("#", Minimap:GetChildren()), Pins._Live(), hbdN))
    P(L("  Letzter Durchlauf: %.2f ms (Sammeln %.2f ms, %d geprüft); %d Durchläufe in %d Takten"):format(
        Pins.lastCost or 0, Pins.lastCollect or 0, Pins.lastCount or 0, Pins.passes or 0, Pins.ticks or 0))
    if pinErrors > 0 then P(L("  %d Fehler, zuletzt: %s"):format(pinErrors, tostring(lastPinError))) end
    local kids = { Minimap:GetChildren() }
    for m = 1, math.min(25, #kids) do
        local child = kids[m]
        P(("  Kind %s %.0fx%.0f"):format(tostring(child:GetName() or "?"), child:GetWidth() or 0,
            child:GetHeight() or 0))
    end
end
