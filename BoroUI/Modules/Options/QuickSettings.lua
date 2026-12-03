local _, ns = ...
local L = ns.L

-- Quick settings beside an element in the move mode (wish 01.12.2026: BoroUI's elements as
-- companions of Blizzard's Edit Mode; a click opens a small window with the element's most
-- important values right next to it, like Blizzard's own, instead of the whole settings window).
-- Since 02.12.2026 it belongs to the selected element (Core/Mover.lua): it stays on the screen,
-- changes sides near an edge and follows the element while it is dragged or nudged.
-- Each element kind lists a few values; every window has "Alle Einstellungen" (the element's page)
-- and "Position zurücksetzen". Changes apply at once.
local Q = {}
ns.QuickSettings = Q
local Theme = ns.Theme
local C = Theme.color

local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end
local function px(v) return ("%d\194\160px"):format(v) end

local function stepper(label, get, set, min, max, step, fmt, apply)
    return { kind = "stepper", label = label, get = get, set = set, min = min, max = max, step = step, fmt = fmt or px,
        apply = apply }
end
local function choice(label, choices, get, set, apply)
    return { kind = "choice", label = label, choices = choices, get = get, set = set, apply = apply }
end
local function button(label, onClick) return { kind = "button", label = label, onClick = onClick } end

-- Settings page of an element: the move mode's own list, and the cast bars (CastBar_*, 02.12.2026)
-- on the unit frame page.
-- Pages that moved in the redesign of "Fenster und Blizzard" (02.12.2026) are named here before
-- the move mode's list (Core/Mover.lua still says "blizzard" and "holders"; the old keys stay
-- aliases): the unit frames' holders are on "Blizzard-Einheitenfenster", the group tab on
-- "Blizzard-Rahmen".
local MOVED = { Holder_player = "unitframes", Holder_target = "unitframes", Holder_focus = "unitframes",
    RaidControl = "holders" }
local function pageOf(id)
    if MOVED[id] then return MOVED[id] end
    local key = ns.Mover.PageOf and ns.Mover.PageOf(id)
    if key then return key end
    if id:find("^CastBar_") then return "ownframes" end
end
Q.PageOf = pageOf

local function castDesigner(key)
    return button("Zauberleiste gestalten …", function()
        if ns.CastDesigner then
            Q.Close()
            ns.CastDesigner.Open(key)
        end
    end)
end

-- Rows per element id (pattern -> function(id, captures) -> title, rows).
local KINDS = {
    -- Raid blocks (Modules/OwnFrames/Raid.lua, 02.12.2026): the tier of this place, or the tier in
    -- use for the shared place.
    { "^Unit_(raid.*)$", function(_, key)
        local OF = ns.OwnFramesModule
        local R = OF and OF.Raid
        if not (R and R.IsActive()) then return end
        local id = R.IsTier(key) and key or R.Active()
        local o = OF.FrameConfig(id)
        local function g(k) return function() return o[k] end end
        local function s(k) return function(v) o[k] = v end end
        local function apply() OF:ApplyChanged() end
        local function num(v) return ("%d"):format(v) end
        return {
            stepper("Kachelbreite", g("width"), s("width"), 30, 300, 1, px, apply),
            stepper("Kachelhöhe", g("health"), s("health"), 12, 120, 1, px, apply),
            stepper("Gruppen je Reihe", g("perLine"), s("perLine"), 1, R.GROUPS, 1, num, apply),
            stepper("Abstand der Kacheln", g("gap"), s("gap"), 0, 30, 1, px, apply),
            stepper("Abstand der Raidgruppen", g("groupGap"), s("groupGap"), 0, 80, 1, px, apply),
        }
    end },
    -- Class resources on their own place (Modules/OwnFrames/ClassPower.lua, 02.12.2026).
    { "^Unit_classpower$", function()
        local o = ns.Config:Get("ownframes")
        local OF = ns.OwnFramesModule
        return {
            choice("Lage", { { "below", "Unter dem Spielerfenster" }, { "above", "Über dem Spielerfenster" },
                { "free", "Frei" } }, function() return o.classPowerPos end, function(v) o.classPowerPos = v end,
                function() if OF and OF.ClassPower then OF.ClassPower.Apply() end end),
        }
    end },
    { "^Unit_(.+)$", function(_, key)
        local OF = ns.OwnFramesModule
        if not (OF and OF.FrameConfig) then return end
        local o = OF.FrameConfig(key)
        local function g(k) return function() return o[k] end end
        local function s(k) return function(v) o[k] = v end end
        local function apply() OF:ApplyChanged() end
        local rows = {
            -- Same limits as the unit frame page (Settings.lua, buildOwnFrames; aligned 02.12.2026).
            stepper("Breite", g("width"), s("width"), 40, 600, 1, px, apply),
            stepper("Lebensbalken", g("health"), s("health"), 6, 120, 1, px, apply),
            stepper("Kraftbalken", g("power"), s("power"), 0, 40, 1, px, apply),
            stepper("Skalierung", function() return o.scale or 1 end, s("scale"), 0.5, 2, 0.05, pct, apply),
        }
        -- Frames with a cast bar: its designer one click away.
        local CL = ns.CastLayout
        local ck = CL and CL.Norm(key)
        if ck and CL.LABELS[ck] and ns.CastBarModule and ns.CastBarModule.IsOn(ck) then rows[#rows + 1] = castDesigner(ck) end
        return rows
    end },
    -- Free cast bars (Modules/OwnFrames/CastBar.lua, 02.12.2026): width, height, place.
    { "^CastBar_(.+)$", function(_, key)
        local CL = ns.CastLayout
        if not (CL and CL.LABELS[key]) then return end
        local function apply() if ns.CastBarModule then ns.CastBarModule:Apply() end end
        return {
            stepper("Breite", function() return CL.Place(key).width end, function(v) CL.Place(key).width = v end,
                40, 800, 1, px, apply),
            stepper("Höhe", function() return CL.Layout(key).height end, function(v) CL.Layout(key).height = v end,
                4, 60, 1, px, apply),
            choice("Lage", CL.PLACE_CHOICES, function() return CL.PlaceChoice(key) end,
                function(v) CL.SetPlaceChoice(key, v) end, apply),
            castDesigner(key),
        }
    end },
    { "^ActionBar(%d+)$", function(_, i)
        local AB = ns:GetModule("ActionBars")
        i = tonumber(i)
        if not (AB and AB.BarConfig and i) then return end
        local o = AB.BarConfig(i)
        local function g(k) return function() return o[k] end end
        local function s(k) return function(v) o[k] = v end end
        local function apply() AB:Layout(i) end
        return {
            stepper("Knöpfe", g("count"), s("count"), 1, 12, 1, function(v) return ("%d"):format(v) end, apply),
            -- The same words as the page "Aktionsleisten" (02.12.2026).
            stepper("Je Reihe", g("columns"), s("columns"), 1, 12, 1, function(v) return ("%d"):format(v) end, apply),
            stepper("Größe", g("size"), s("size"), 20, 64, 1, px, apply),
            stepper("Abstand", g("spacing"), s("spacing"), 0, 16, 1, px, apply),
            stepper("Deckkraft", g("alpha"), s("alpha"), 0, 1, 0.05, pct, apply),
        }
    end },
    { "^Minimap$", function()
        local o = ns.Config:Get("minimap")
        local function g(k) return function() return o[k] end end
        local function s(k) return function(v) o[k] = v end end
        local function apply()
            local mm = ns:GetModule("Minimap")
            if ns.MinimapTakeover and ns.MinimapTakeover.Layout then ns.MinimapTakeover:Layout() end
            if mm then mm:Apply() end
        end
        return {
            choice("Form", { { "square", "Quadrat" }, { "43", "4:3" }, { "169", "16:9" }, { "21", "2:1" }, { "219", "21:9" } },
                g("shape"), s("shape"), apply),
            stepper("Größe der Karte", g("mapSize"), s("mapSize"), 120, 480, 10, px, apply),
            stepper("Symbole auf der Karte", g("iconScale"), s("iconScale"), 0.6, 2, 0.05, pct, apply),
            stepper("Skalierung", g("mapScale"), s("mapScale"), 0.5, 2, 0.05, pct, apply),
        }
    end },
    { "^QuestTracker$", function()
        local o = ns.Config:Get("questtracker")
        local function g(k) return function() return o[k] end end
        local function s(k) return function(v) o[k] = v end end
        local function apply() if ns.QuestTrackerModule then ns.QuestTrackerModule:Apply() end end
        return {
            stepper("Breite", g("width"), s("width"), 180, 420, 10, px, apply),
            stepper("Höchste Höhe", g("maxHeight"), s("maxHeight"), 200, 1000, 20, px, apply),
            stepper("Deckkraft", g("bgAlpha"), s("bgAlpha"), 0.1, 1, 0.05, pct, apply),
            choice("Dichte", { { "airy", "Luftig" }, { "compact", "Kompakt" } }, g("density"), s("density"), apply),
        }
    end },
    { "^XPBar$", function()
        local o = ns.Config:Get("xpbar")
        local function g(k) return function() return o[k] end end
        local function s(k) return function(v) o[k] = v end end
        local function apply() if ns.XPBar then ns.XPBar:Apply() end end
        return {
            stepper("Breite", g("width"), s("width"), 100, 1600, 10, px, apply),
            stepper("Höhe", g("height"), s("height"), 4, 40, 1, px, apply),
        }
    end },
    { "^PlayerAuras_(.+)$", function(_, kind)
        local all = ns.Config:Get("playerauras")
        local o = all[kind]
        if type(o) ~= "table" then return end
        local function g(k) return function() return o[k] end end
        local function s(k) return function(v) o[k] = v end end
        local function apply() if ns.PlayerAurasModule then ns.PlayerAurasModule:Apply() end end
        return {
            -- The same words as the page "Buffs und Debuffs" (02.12.2026).
            stepper("Größe", g("size"), s("size"), 16, 64, 1, px, apply),
            stepper("Je Reihe", g("perRow"), s("perRow"), 1, 24, 1, function(v) return ("%d"):format(v) end, apply),
            stepper("Abstand", g("spacing"), s("spacing"), 0, 16, 1, px, apply),
        }
    end },
    { "^Holder_(.+)$", function(_, key)
        local H = ns.Holder
        if not H then return end
        local o = H:Config(key)
        return {
            stepper("Skalierung", function() return o.scale or 1 end, function(v) o.scale = v end, 0.4, 2.5, 0.05, pct,
                function() H:Apply(key) end),
        }
    end },
}

function Q.RowsFor(id)
    for _, k in ipairs(KINDS) do
        local cap = { id:match(k[1]) }
        if #cap > 0 or id:match(k[1]) then
            local ok, rows = pcall(k[2], id, cap[1])
            if ok then return rows or {} end
            return {}
        end
    end
    return {}
end

local win, body, title, built = nil, nil, nil, {}
local current
-- After every change made here the element may have another size: its handle in the move mode
-- follows (reported 02.12.2026: "alle Elemente, die ich größer gemacht habe" stood beside their
-- handle). Many modules apply a frame later (out of combat, bundled), so the handle is placed
-- again at once, a moment later and once more.
-- Only the newest change plans the two later placings (performance review 03.12.2026: fast clicks
-- on a stepper piled up two timers each).
local followTurn = 0
local function follow(apply)
    return function(...)
        if apply then apply(...) end
        local id = type(current) == "table" and current.id or current
        if not (id and ns.Mover and ns.Mover.Resized) then return end
        ns.Mover:Resized(id, 0, 0)
        followTurn = followTurn + 1
        local mine = followTurn
        local function again()
            if mine == followTurn then ns.Mover:Resized(id, 0, 0) end
        end
        C_Timer.After(0.1, again)
        C_Timer.After(0.4, again)
    end
end
local anchor            -- the overlay the window stands beside
local placedAs          -- last anchoring, so following an element sets points only on a change
local GAP = 8

local function close()
    if win then win:Hide() end
    current, anchor = nil, nil
    if placedAs then placedAs[1] = nil end
end
Q.Close = close

-- Where a window of w x h stands beside an element (left, right, top in UIParent units) on a
-- screen of sw x sh: right of it, left when the right side has no room, on the element's right
-- half when neither has; its top at the element's top, moved so the whole window is on screen.
-- Returns point, relativePoint, x, y for SetPoint on the element.
function Q.Beside(l, r, t, w, h, sw, sh)
    local point, rel, x = "TOPLEFT", "TOPRIGHT", GAP
    if r + GAP + w > sw then
        if l - GAP - w >= 0 then
            point, rel, x = "TOPRIGHT", "TOPLEFT", -GAP
        else
            point, rel, x = "TOPRIGHT", "TOPRIGHT", math.min(-GAP, sw - r - GAP)
        end
    end
    local y = 0
    if t > sh then y = sh - t end
    if t + y - h < 0 then y = y + (h - (t + y)) end
    return point, rel, x, y
end

local function stand()
    local o = anchor
    if not (win and o) then return end
    local l, r, t = o:GetLeft(), o:GetRight(), o:GetTop()
    local sw, sh = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
    local point, rel, x, y = "TOPLEFT", "TOPRIGHT", GAP, 0
    if l and r and t then point, rel, x, y = Q.Beside(l, r, t, win:GetWidth() or 300, win:GetHeight() or 100, sw, sh) end
    -- Called every frame of a drag: compared without building anything, points set on a change.
    x, y = math.floor(x + 0.5), math.floor(y + 0.5)
    local as = placedAs
    if as and as[1] == point and as[2] == rel and as[3] == x and as[4] == y then return end
    as = as or {}
    as[1], as[2], as[3], as[4] = point, rel, x, y
    placedAs = as
    win:ClearAllPoints()
    win:SetPoint(point, o, rel, x, y)
end

-- The window keeps its place beside its element (after a drag, a nudge, a typed position).
function Q.Follow()
    if win and win:IsShown() and anchor then stand() end
end
function Q.Current() return anchor end

local function build()
    local UI = ns.UI
    win = CreateFrame("Frame", "BorometerQuickSettings", UIParent)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetSize(300, 100)
    Theme:Plate(win, { radius = Theme.radius.popover, grad = Theme.grad.surfTip, ring = C.hairStrong, keepRing = true,
        lit = true })
    title = Theme:Text(win, nil, C.text, "labelBold")
    title:SetPoint("TOPLEFT", 14, -12)
    local x = CreateFrame("Button", nil, win)
    x:SetSize(20, 20)
    x:SetPoint("TOPRIGHT", -8, -8)
    local glyph = Theme:Text(x, nil, C.dim, "label")
    glyph:SetPoint("CENTER")
    glyph:SetText("×")
    x:SetScript("OnClick", close)
    x:SetScript("OnEnter", function() glyph:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3]) end)
    x:SetScript("OnLeave", function() glyph:SetTextColor(C.dim[1], C.dim[2], C.dim[3]) end)
    local line = win:CreateTexture(nil, "ARTWORK")
    line:SetTexture(Theme.bar)
    line:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], C.hairStrong[4] or 1)
    line:SetPoint("TOPLEFT", 10, -34)
    line:SetPoint("TOPRIGHT", -10, -34)
    Theme:PixelLine(line, true)
    body = CreateFrame("Frame", nil, win)
    body:SetPoint("TOPLEFT", 0, -40)
    body:SetPoint("BOTTOMRIGHT", 0, 0)
    win.all = UI.Button(win, "Alle Einstellungen …", 136, function()
        local id = current and current.id
        close()
        if id then
            local key = pageOf(id)
            local area = key and ns.Settings and ns.Settings.AreaOf and ns.Settings.AreaOf(key, id) or nil
            if key and ns.Settings then ns.Settings:Open(key, area) end
        end
    end)
    win.reset = UI.Button(win, "Position zurücksetzen", 136, function()
        if current then ns.Mover:ResetOne(current.id) end
    end)
    win:Hide()
end

-- Opens the quick window for an overlay's element, beside it (Q.Beside).
function Q.Open(o)
    if not o or not o.entry then return end
    if not win then build() end
    local UI = ns.UI
    current = o.entry
    for _, c in ipairs(built) do c:Hide() end
    wipe(built)
    title:SetText(L(o.entry.label))
    local y = -6
    for _, r in ipairs(Q.RowsFor(o.entry.id)) do
        local label = Theme:Text(body, nil, C.inkSoft, "label")
        label:SetPoint("TOPLEFT", 14, y - 6)
        label:SetText(L(r.label))
        built[#built + 1] = label
        local control
        if r.kind == "button" then
            label:SetText("")
            control = UI.Button(body, r.label, 200, r.onClick)
        elseif r.kind == "stepper" then
            control = UI.Stepper(body, r.get, r.set, r.min, r.max, r.step, r.fmt, follow(r.apply), { edit = true })
        else
            control = UI.Choice(body, r.choices, r.get, r.set, follow(r.apply))
        end
        control:SetPoint("TOPLEFT", r.kind == "button" and 14 or 130, y)
        if control.Refresh then control:Refresh() end
        built[#built + 1] = control
        y = y - 32
    end
    if #built == 0 then
        local note = Theme:Text(body, nil, C.dim, "hint")
        note:SetPoint("TOPLEFT", 14, y - 4)
        note:SetText(L("Ziehen zum Verschieben, Pfeiltasten für einzelne Pixel."))
        built[#built + 1] = note
        y = y - 24
    end
    win.all:ClearAllPoints()
    win.all:SetPoint("TOPLEFT", body, "TOPLEFT", 14, y - 8)
    win.reset:ClearAllPoints()
    win.reset:SetPoint("LEFT", win.all, "RIGHT", 8, 0)
    win.all:SetShown(pageOf(o.entry.id) ~= nil)
    win:SetHeight(40 - y + 8 + 26 + 14)
    -- Width: wide enough for the widest control row.
    local w = 300
    for _, c in ipairs(built) do
        if c.GetRight and c.GetWidth and c:GetObjectType() ~= "FontString" then w = math.max(w, 130 + (c:GetWidth() or 0) + 14) end
    end
    win:SetWidth(w)
    anchor = o
    if placedAs then placedAs[1] = nil end
    stand()
    win:Show()
    win:Raise()
end

function Q.IsOpen() return win and win:IsShown() end
