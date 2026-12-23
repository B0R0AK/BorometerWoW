local _, ns = ...

-- The minimap's buttons: boxes of the head band, zoom pair, mail tile, the clock's hover ink.
local Look = ns.MinimapLook
local Theme = ns.Theme
local C = Theme.color
local Skin = ns.Skin

local function cfg() return ns.Config:Get("minimap") end

-- Our own anchor frame per button; Blizzard's button is centred and scaled into it.
-- Nothing is written into Blizzard's frames.
local slots = setmetatable({}, { __mode = "k" })
Look.slots = slots

local function hoverOn(self)
    local s = slots[self]
    if not s then return end
    s.hover = true
    Look.PaintSlot(s)
end
local function hoverOff(self)
    local s = slots[self]
    if not s then return end
    s.hover = false
    Look.PaintSlot(s)
end

-- BoroUI's own symbol for the tracking menu and the calendar; Blizzard's picture goes to alpha 0
-- and stays there (a hook runs after each of Blizzard's own SetAlpha calls).
local GLYPH = "Interface\\AddOns\\BoroUI\\Media\\nav-%s.tga"
local cleared = setmetatable({}, { __mode = "k" })
local function keepClear(self, alpha)
    if alpha ~= 0 then self:SetAlpha(0) end
end
local function clearArt(b)
    if not Skin.IsWidget(b) then return end
    for _, key in ipairs({ "StateTexture", "AddTexture", "Background" }) do
        local t = b[key]
        if Skin.IsWidget(t) and not cleared[t] then
            cleared[t] = true
            t:SetAlpha(0)
            hooksecurefunc(t, "SetAlpha", keepClear)
        end
    end
end

-- The day of the month on the calendar sheet.
local calendar
local function setDay()
    if not (calendar and calendar.day) then return end
    local now = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
    local day = now and now.monthDay
    calendar.day:SetText(ns.IsPlain(day) and day and tostring(day) or "")
end

local function addGlyph(M, s, kind)
    -- On the head band like the plate, one layer above it.
    s.glyph = M.head:CreateTexture(nil, "OVERLAY")
    s.glyph:SetTexture(GLYPH:format(kind))
    s.glyph:SetPoint("TOPLEFT", s.box, "TOPLEFT", 3, -3)
    s.glyph:SetPoint("BOTTOMRIGHT", s.box, "BOTTOMRIGHT", -3, 3)
    if kind == "calendar" then
        s.day = M.head:CreateFontString(nil, "OVERLAY")
        s.day:SetPoint("CENTER", s.box, "CENTER", 0, -2.5)
        s.day:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
        calendar = s
        if type(s.button.SetDate) == "function" then hooksecurefunc(s.button, "SetDate", setDay) end
    end
end

-- Buttons set to "under the pointer" hide while the pointer is away from the card (Visibility.lua).
-- dimmed: the bars are faded out ("only under the pointer"), their buttons with them.
function Look.HideSlots(away, dimmed)
    away = away and true or false
    Look.slotsHidden = away and cfg().buttonHover == true
    for b, s in pairs(slots) do
        local hide = away and Look.ButtonMode(s.key) == "hover"
        if Skin.IsWidget(b) then b:SetAlpha((hide or dimmed) and 0 or 1) end
    end
    for b, s in pairs(slots) do
        local hide = away and Look.ButtonMode(s.key) == "hover"
        if s.button == b and (s.hidden or false) ~= hide then
            s.hidden = hide
            Look.PaintSlot(s)
        end
    end
    local boro = ns.MinimapButton and ns.MinimapButton.Frame and ns.MinimapButton:Frame()
    -- In the addon tray the button is never faded.
    if boro then boro:SetAlpha(boro:GetParent() == Minimap and away and Look.ButtonMode("boro") == "hover" and 0 or 1) end
end

function Look.PaintSlot(s)
    local plates = cfg().headButtons ~= "plain"
    local hidden = s.hidden == true
    -- Ring look: a round stud instead of the box.
    local round = Look.Ring()
    if round and not s.disc then
        local shape = Theme.minimapShape.round
        s.disc, s.discRing = s.plate.owner:CreateTexture(nil, "ARTWORK", nil, 1), s.plate.owner:CreateTexture(nil, "ARTWORK", nil, 2)
        s.disc:SetTexture(shape.fill)
        s.discRing:SetTexture(shape.ring)
        for _, t in ipairs({ s.disc, s.discRing }) do
            t:SetPoint("TOPLEFT", s.box, "TOPLEFT", -1, 1)
            t:SetPoint("BOTTOMRIGHT", s.box, "BOTTOMRIGHT", 1, -1)
        end
    end
    if s.disc then
        local on = round and not hidden and s.box:IsShown() and (plates or s.hover) and true or false
        local g = s.hover and Theme.grad.lift3 or Theme.grad.lift2
        local e = s.hover and C.ctlEdgeHi or C.ctlEdge
        s.disc:SetShown(on)
        s.discRing:SetShown(on)
        s.disc:SetGradient("VERTICAL", CreateColor(g[2][1], g[2][2], g[2][3], 1), CreateColor(g[1][1], g[1][2], g[1][3], 1))
        s.discRing:SetVertexColor(e[1], e[2], e[3], e[4] or 1)
    end
    if s.glyph then
        local on = s.box:IsShown() and not hidden and true or false
        local c = s.hover and C.text or C.inkSoft
        s.glyph:SetShown(on)
        s.glyph:SetVertexColor(c[1], c[2], c[3], 1)
        if s.day then s.day:SetShown(on) end
    end
    local p = s.plate
    if round or hidden then
        p:SetShown(false)
    elseif s.hover then
        p:SetShown(true)
        p:SetFill(Theme.grad.lift3)
        p:SetRing(C.ctlEdgeHi)
    else
        p:SetShown(plates)
        p:SetFill(Theme.grad.lift2, 0.75)
        p:SetRing(C.ctlEdge)
    end
end

-- The box of a button (built once), or nil without a head band.
function Look.Slot(M, b)
    if not M.head or not Skin.IsWidget(b) then return nil end
    local s = slots[b]
    if s then return s end
    local box = CreateFrame("Frame", nil, M.head)
    box:SetFrameLevel(M.head:GetFrameLevel())
    s = { box = box, button = b }
    -- On the head band, below every item.
    s.plate = Theme:Plate(M.head, { anchor = box, radius = Theme.radius.control, grad = Theme.grad.lift2,
        ring = C.ctlEdge, base = 5 })
    s.plate.owner = M.head
    slots[b] = s
    local cluster = MinimapCluster
    s.key = "compartment"
    if b == GameTimeFrame then
        s.key = "calendar"
        addGlyph(M, s, "calendar")
    elseif cluster and b == cluster.Tracking then
        s.key = "tracking"
        addGlyph(M, s, "search")
    end
    -- Retail's tracking frame holds its dropdown button.
    for _, f in ipairs({ b, b.Button }) do
        if Skin.IsWidget(f) and f.HookScript then
            slots[f] = slots[f] or s
            f:HookScript("OnEnter", hoverOn)
            f:HookScript("OnLeave", hoverOff)
        end
    end
    return s
end

-- Size and place of a button in its box; returns the box.
function Look.FitSlot(M, b)
    local s = Look.Slot(M, b)
    if not s then return nil end
    local size = Look.SlotSize()
    s.box:SetSize(size, size)
    local w, h = b:GetWidth() or 0, b:GetHeight() or 0
    local long = math.max(w, h)
    if long > 0 and b.SetScale then b:SetScale((size - 4) / long) end
    b:ClearAllPoints()
    b:SetPoint("CENTER", s.box, "CENTER", 0, 0)
    s.box:SetShown(b:IsShown() ~= false)
    if s.glyph then
        clearArt(b)
        clearArt(b.Button)
    end
    if s.day then
        Theme:ApplyOutline(s.day, Theme.display, math.max(7, size * 0.42), nil, "", 1)
        setDay()
    end
    Look.PaintSlot(s)
    return s.box
end

function Look.PaintSlots(M)
    for b, s in pairs(slots) do
        if s.button == b then
            s.box:SetShown(b:IsShown() ~= false)
            Look.PaintSlot(s)
        end
    end
end

-- The clock has no box; its ink lights up under the pointer.
local clockHooked = false
function Look.StyleClock()
    local clock = TimeManagerClockButton
    if not clock then return end
    if Skin.Once(clock) then Skin.StripTextures(clock) end
    local t = TimeManagerClockTicker
    if not Skin.IsWidget(t) then return end
    local o = cfg()
    local face = ns.Look and ns.Look:FontPath(o.clockFont or "body") or Theme.body
    Look.TextEdge(t, face, o.clockSize or Theme.fs.sm, o.clockFont == "display")
    -- Gold is for numbers: the clock may take it.
    local function ink(over)
        local c = cfg().clockColor == "gold" and (over and C.lite or C.gold) or (over and C.text or C.inkSoft)
        t:SetTextColor(c[1], c[2], c[3])
    end
    ink(false)
    if not clockHooked and clock.HookScript then
        -- Under Blizzard's own lines: the resets. Right click opens the calendar.
        clock:HookScript("OnEnter", function()
            if not (GameTooltip and GameTooltip.AddDoubleLine and C_DateAndTime) then return end
            local F = ns.MinimapFields
            for _, r in ipairs({ { "Tages-Reset in", C_DateAndTime.GetSecondsUntilDailyReset },
                { "Wochen-Reset in", C_DateAndTime.GetSecondsUntilWeeklyReset } }) do
                local sec = type(r[2]) == "function" and r[2]() or nil
                if ns.IsPlain(sec) and type(sec) == "number" and sec >= 0 and F and F.Span then
                    GameTooltip:AddDoubleLine(ns.L(r[1]), F.Span(sec), C.inkSoft[1], C.inkSoft[2], C.inkSoft[3],
                        C.gold[1], C.gold[2], C.gold[3])
                end
            end
            Theme:TipLine(GameTooltip, ns.L("Rechtsklick: Kalender"))
            GameTooltip:Show()
        end)
        clock:HookScript("OnMouseUp", function(_, button)
            local f = rawget(_G, "ToggleCalendar")
            if button == "RightButton" and type(f) == "function" then f() end
        end)
        clockHooked = true
        clock:HookScript("OnEnter", function() ink(true) end)
        clock:HookScript("OnLeave", function() ink(false) end)
    end
end

-- Zoom pair on one plate.
local pill
function Look.Zoom(M)
    local zin, zout = Minimap.ZoomIn, Minimap.ZoomOut
    if not (Skin.IsWidget(zin) and Skin.IsWidget(zout)) then return end
    if not pill then
        pill = CreateFrame("Frame", nil, Minimap)
        pill:SetFrameLevel(Minimap:GetFrameLevel() + 1)
        M.zoomPlate = Theme:Plate(pill, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.7, ring = C.hair })
        local function sync() pill:SetShown(zin:IsShown() ~= false or zout:IsShown() ~= false) end
        for _, b in ipairs({ zin, zout }) do
            b:HookScript("OnShow", sync)
            b:HookScript("OnHide", sync)
            b:SetFrameLevel(Minimap:GetFrameLevel() + 2)
        end
        M.zoomPill = pill
    end
    pill:ClearAllPoints()
    pill:SetPoint("TOPLEFT", zin, "TOPLEFT", -2, 2)
    pill:SetPoint("BOTTOMRIGHT", zout, "BOTTOMRIGHT", 2, -2)
    pill:SetShown(zin:IsShown() ~= false or zout:IsShown() ~= false)
end

-- Mail and crafting orders: a round tile with BoroUI's own gold sign on each of Blizzard's two
-- frames (Retail can show both side by side; WoW Forever has only the mail). Tooltip and mouse stay
-- Blizzard's. `plain`: the symbol stands in the head band, so only the sign shows.
local TILE, TILE_SIGN, GLOW = 28, 20 / 28, 1.3
local SIGN = "Interface\\AddOns\\BoroUI\\Media\\sign-%s.tga"
local tiles, plainSign = nil, false

-- Vertex alpha 0 keeps Blizzard's pictures invisible: its code and animations never write that value.
local regions = {}
local function mute(frame)
    local n = Skin.Collect(regions, frame:GetRegions())
    for i = 1, n do
        if Skin.IsWidget(regions[i]) and regions[i].SetVertexColor then regions[i]:SetVertexColor(0, 0, 0, 0) end
    end
end

local function newTile(M, source, sign)
    if not Skin.IsWidget(source) then return nil end
    mute(source)
    -- On the head band like Blizzard's frame: both share its scale and fade together.
    local t = CreateFrame("Frame", nil, M.head)
    t.source = source
    t:SetPoint("CENTER", source, "CENTER", 0, 0)
    t.plate = Theme:Plate(t, { radius = Theme.radius.surface, round = true, grad = Theme.grad.lift1, ring = C.gold,
        keepRing = true })
    t.sign = t:CreateTexture(nil, "OVERLAY")
    t.sign:SetTexture(SIGN:format(sign))
    t.sign:SetPoint("CENTER", t, "CENTER", 0, 0)
    t.sign:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    return t
end

function Look.SyncBadge()
    if not tiles then return end
    local both = #tiles == 2 and tiles[1].source:IsShown() and tiles[2].source:IsShown()
    for _, t in ipairs(tiles) do
        -- Two at once: each tile shrinks to its frame, so they never overlap.
        local side = both and math.min(TILE, t.source:GetWidth()) or TILE
        local sign = plainSign and math.min(TILE * TILE_SIGN, Look.ZoneRow() - 6) or side * TILE_SIGN
        local on = t.source:IsShown() and true or false
        t:SetSize(side, side)
        t.sign:SetSize(sign, sign)
        t.plate:SetShown(not plainSign)
        t:SetShown(on)
        if t.glow then
            t.glow:SetSize(side * GLOW, side * GLOW)
            t.glow:SetShown(on and not plainSign and cfg().mailGlow ~= false)
        end
    end
end

function Look.Indicator(M, ind, plain)
    if not Skin.IsWidget(ind) or not M.head then return end
    plainSign = plain == true
    if not tiles then
        M.mailTile = newTile(M, ind.MailFrame, "mail")
        M.orderTile = newTile(M, ind.CraftingOrderFrame, "hammer")
        tiles = {}
        if M.mailTile then
            -- A calm glow behind the tile: the soft ring of the picture peeks out around its edge.
            local glow = M.mailTile:CreateTexture(nil, "BACKGROUND", nil, -8)
            glow:SetTexture(Theme.glow)
            glow:SetBlendMode("ADD")
            glow:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 0.4)
            glow:SetPoint("CENTER", M.mailTile, "CENTER", 0, 0)
            M.mailTile.glow = glow
            tiles[1] = M.mailTile
        end
        tiles[#tiles + 1] = M.orderTile
        for _, t in ipairs(tiles) do
            t.source:HookScript("OnShow", Look.SyncBadge)
            t.source:HookScript("OnHide", Look.SyncBadge)
        end
    end
    -- Over the map, under Blizzard's own frame, which takes the mouse.
    for _, t in ipairs(tiles) do t:SetFrameLevel(Minimap:GetFrameLevel() + 4) end
    Look.SyncBadge()
end
