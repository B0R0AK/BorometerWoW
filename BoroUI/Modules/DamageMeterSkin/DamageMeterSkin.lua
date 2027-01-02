local _, ns = ...

-- Skin for Blizzard's damage meter, from post-hooks and own regions. Taint: never write keys into
-- its frames, never read its bars or texts.
local M = ns:NewModule("DamageMeterSkin")
local DMS = ns.DamageMeterSkin
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local BLIZZARD_ADDON = "Blizzard_DamageMeter"
-- Session windows are named "DamageMeterSessionWindow" .. index.
local MAX_WINDOWS = 3

local done = setmetatable({}, { __mode = "k" })
local breakdowns = setmetatable({}, { __mode = "k" })  -- source window -> its panel texture

local function onInitEntry(_, frame)
    DMS.SkinEntry(frame)
end

local function skinEntries(window)
    for _, frame in window:EnumerateEntryFrames() do DMS.SkinEntry(frame) end
end

-- Skins the spell breakdown beside a session window.
local function skinSourceWindow(sw)
    if not sw or done[sw] then return end
    done[sw] = true
    Skin.StripTextures(sw)  -- the only region is the shadowed dropdown background
    local card = CreateFrame("Frame", nil, sw)
    card:SetPoint("TOPLEFT", sw, "TOPLEFT", 12, -8)
    card:SetPoint("BOTTOMRIGHT", sw, "BOTTOMRIGHT", -12, 10)
    card:SetFrameLevel(math.max(0, sw:GetFrameLevel() - 1))
    local plate = Theme:Plate(card, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hairStrong,
        lit = true, shadow = "soft", alpha = DMS.Config().breakdownAlpha or 0.95 })
    breakdowns[sw] = plate
    DMS.ApplyBreakdown(plate)
    if Skin.IsWidget(sw.ScrollBar) then Skin.ScrollBar(sw.ScrollBar) end
    if Skin.IsWidget(sw.CloseButton) then Skin.CloseButton(sw.CloseButton) end
    if Skin.IsWidget(sw.ResizeButton) then
        for _, r in ipairs({ sw.ResizeButton:GetRegions() }) do DMS.Tint(r, C.dim, true) end
    end
    -- Rows that are already there are spell rows.
    for _, frame in sw:EnumerateEntryFrames() do DMS.SkinSpellEntry(frame) end
    DMS.PlaceHead(sw)
end

-- Applies the breakdown card's settings.
function DMS.ApplyBreakdown(plate)
    local o = DMS.Config()
    local a = o.breakdownAlpha or 0.95
    local bg = o.bdBg or "card"
    if bg == "card" then plate:SetFill(Theme.grad.lift1, a)
    elseif bg == "clear" then plate:SetFill(C.pitch, 0)
    else plate:SetFill(bg == "pitch" and C.pitch or C.comb, a) end
    if plate.lit then plate.lit:SetShown(bg == "card") end
    local border = o.bdBorder or "hair"
    if border == "none" then plate:SetRing(C.hairStrong, 0)
    else plate:SetRing(border == "accent" and C.gold or C.hairStrong) end
    if plate.shadow then plate.shadow:SetShown(o.bdShadow ~= false) end
end

local windows = setmetatable({}, { __mode = "k" })  -- session window -> our regions
function DMS.WindowRegions(win) return windows[win] end

-- Windows 2 and 3 may carry own head and frame settings; what they leave out comes from the meter.
function DMS.ConfigFor(win)
    local base = DMS.Config()
    local name = win.GetName and win:GetName()
    local own = (base.win or {})[tonumber(type(name) == "string" and name:match("%d$") or nil) or 1]
    if not own then return base end
    return setmetatable({}, { __index = function(_, key)
        if own[key] ~= nil then return own[key] end
        return base[key]
    end })
end

-- Places the head's parts. "low": everything sits just above the rows, the session letter level
-- with the buttons. Without the arrow the title starts at the left edge, on the arrow's click area.
local function placeHead(win, o)
    local header, timer, minimize = win.Header, win.SessionTimer, win.MinimizeButton
    local settings, session, title = win.SettingsDropdown, win.SessionDropdown, win.DamageMeterTypeDropdown.TypeName
    local low = o.headLow == true
    timer:ClearAllPoints()
    minimize:ClearAllPoints()
    settings:ClearAllPoints()
    session:ClearAllPoints()
    if low then
        timer:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 1, 4)
        minimize:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -3, 1)
        settings:SetPoint("RIGHT", minimize, "LEFT", -2, 0)
        session:SetPoint("RIGHT", settings, "LEFT", -2, 0)
    else
        -- Blizzard's own places.
        timer:SetPoint("TOPLEFT", header, "TOPLEFT", 1, -9)
        minimize:SetPoint("TOPRIGHT", header, "TOPRIGHT", -3, -5)
        settings:SetPoint("RIGHT", minimize, "LEFT", -2, -2)
        session:SetPoint("RIGHT", settings, "LEFT", -2, 3)
    end
    -- The session letter (C, O) stands free on its button's middle. Tied to the button's 18 px
    -- it is cut away as soon as an outline makes it wider.
    local letter = session.SessionName
    letter:ClearAllPoints()
    letter:SetPoint("CENTER", session, "CENTER", 0, 0)
    -- The title's button hangs on the timer; low, it stands on the head's lower edge with it.
    local dropdown = win.DamageMeterTypeDropdown
    dropdown:ClearAllPoints()
    if low then
        dropdown:SetPoint("BOTTOMLEFT", timer, "BOTTOMRIGHT", 0, -4)
    else
        dropdown:SetPoint("TOPLEFT", timer, "TOPRIGHT", 0, 6)
    end
    title:ClearAllPoints()
    if low and o.showArrow == false then
        -- On the timer's baseline, whatever the button's height is.
        title:SetPoint("BOTTOMLEFT", timer, "BOTTOMRIGHT", 2, 0)
    elseif o.showArrow == false then
        title:SetPoint("LEFT", dropdown, "LEFT", 2, 0)
    else
        title:SetPoint("LEFT", win.DamageMeterTypeDropdown.Arrow, "RIGHT", 0, 3)
        title:SetPoint("RIGHT", session, "LEFT", -5, 0)
    end
end

-- Applies head and frame settings to a window.
local function applyWindow(win)
    local w = windows[win]
    if not w then return end
    local o = DMS.ConfigFor(win)
    placeHead(win, o)
    local card = o.chrome == "card"
    -- "bare": no card behind the rows, the head a band of its own.
    local bare = o.chrome == "bare"
    -- "theme": the head in the colour of the chosen colour theme instead of near black.
    local p = o.header == "theme" and C.raise or C.pitch
    -- Head alpha by style.
    local headA = o.header == "clear" and 0 or (card and math.min(0.5, o.headerAlpha or 0.5) or (o.headerAlpha or 0.96))
    w.headFill:SetVertexColor(p[1], p[2], p[3], headA)
    -- Head buttons and timer: only colour and opacity are ours, Blizzard keeps size and place.
    local d, a = C.dim, o.headButtons or 1
    -- A hidden button is only invisible (alpha 0); it still takes clicks.
    local hide = { gear = o.showGear == false, minimize = o.showMinimize == false, arrow = o.showArrow == false }
    -- "own": BoroUI's plain signs instead of Blizzard's boxed button art.
    local own = o.headIcons == "own"
    for key, tex in pairs(w.headInks or {}) do
        local covered = own and w.glyphs and w.glyphs[key]
        tex:SetVertexColor(d[1], d[2], d[3], (hide[key] or covered) and 0 or a)
    end
    for key, glyph in pairs(w.glyphs or {}) do
        glyph:SetShown(own and not hide[key])
        glyph:SetVertexColor(d[1], d[2], d[3], a)
    end
    if w.minimizeGlow then w.minimizeGlow:SetAlpha(own and 0 or 1) end
    if w.timer then w.timer:SetTextColor(d[1], d[2], d[3], o.timer == false and 0 or 1) end
    local line = o.headLine or "hair"
    w.hair:SetShown(o.header ~= "clear" and line ~= "none")
    local lc = line == "accent" and C.gold or C.hairStrong
    w.hair:SetVertexColor(lc[1], lc[2], lc[3], lc[4] or 1)
    local ink = o.titleColor == "dim" and C.dim or o.titleColor == "accent" and C.gold or C.text
    Theme:SetRole(w.title, "headline", ink, o.titleSize)
    local titleFile = o.titleFont == "body" and Theme.bodyBold or o.titleFont == "caps" and Theme.caps or Theme.display
    if titleFile ~= Theme.display then w.title:SetFont(titleFile, o.titleSize, Theme:Flags("")) end
    -- An own outline for the head's texts (title, session letter, time).
    -- Also without one: a text that had an outline takes the standard edge again.
    if o.headEdge or ns.Look.Touched(w.session) then
        Theme:ApplyOutline(w.title, titleFile, o.titleSize, o.headEdge)
        Theme:ApplyOutline(w.session, Theme.bodyBold, 12, o.headEdge)
        Theme:ApplyOutline(w.timer, Theme.body, 11, o.headEdge)
    end
    if w.border then
        w.border:SetShown(not bare and (o.border or card))
        local ring = o.borderColor == "accent" and C.gold or C.hairStrong
        w.borderPlate:SetRing(ring, (o.border == false) and 0 or nil)
        -- The card follows the alpha Blizzard gives its background.
        if card then
            w.borderPlate:SetFill(Theme.grad.lift1, (w.bgAlpha or 1) * (o.cardAlpha or 1))
        else
            w.borderPlate:SetFill(C.comb, 0)
        end
        if w.borderPlate.lit then w.borderPlate.lit:SetShown(card and w.borderPlate.fill:IsShown()) end
    end
    if w.pill then w.pill:SetShown(o.sessionPill ~= false) end
    for _, plate in ipairs(w.controls or {}) do plate:SetShown((card or bare) and not hide[plate.headKey or ""]) end
    if w.headPlate then w.headPlate:SetShown(bare and o.header ~= "clear") end
    if bare then w.headFill:SetVertexColor(p[1], p[2], p[3], 0) end
    if w.background then
        local bg = o.windowBg == "pitch" and C.pitch or C.comb
        -- Blizzard drives this texture's alpha; only the colour is ours.
        w.background:SetColorTexture(bg[1], bg[2], bg[3], (card or bare) and 0 or (o.cardAlpha or 1))
    end
end

-- Window 1 in the bottom right corner; in Edit Mode it goes back onto Blizzard's meter frame.
local function editing()
    local e = rawget(_G, "EditModeManagerFrame")
    return e and type(e.IsEditModeActive) == "function" and e:IsEditModeActive()
end

local function placeBlizzard()
    local w, owner = _G.DamageMeterSessionWindow1, rawget(_G, "DamageMeter")
    if not (Skin.IsWidget(w) and Skin.IsWidget(owner)) then return end
    ns.Combat:Defer(function()
        w:ClearAllPoints()
        w:SetPoint("TOPLEFT", owner, "TOPLEFT")
        w:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT")
        if ns.MeterLink then ns.MeterLink:Apply() end
    end)
end

-- The corner moves BoroUI's meter holder, not the window (Blizzard sizes the window through its frame).
local function placeCorner()
    if not DMS.Config().corner or editing() then return end
    -- Only while BoroUI holds the meter.
    if not (ns.Holder and ns.Holder:IsHeld("meter")) then return end
    local h = rawget(_G, "BorometerHolder_meter")
    if not Skin.IsWidget(h) then return end
    ns.Combat:Defer(function()
        h:ClearAllPoints()
        h:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -8, 104)
    end)
end
DMS.PlaceCorner = placeCorner
DMS.PlaceBlizzard = placeBlizzard

function DMS.ApplyAll()
    placeCorner()
    for win in pairs(windows) do applyWindow(win) end
    for _, plate in pairs(breakdowns) do DMS.ApplyBreakdown(plate) end
    DMS.ApplyRows()
    for sw in pairs(breakdowns) do DMS.PlaceHead(sw) end
end

local function skinTitleBar(win)
    Skin.StripTextures(win)  -- the window itself only carries the header art
    -- Head: pitch with a hairline, type as field head, session as a pill.
    local header = win.Header
    local fill = win:CreateTexture(nil, "BORDER", nil, -2)  -- over the card (BACKGROUND)
    fill:SetTexture(Theme.bar)
    fill:SetAllPoints(header)
    local hair = Theme:Hairline(win, header, "bottom", C.hairStrong)
    -- Style "bare": the head as a band of its own.
    local headPlate = Theme:Plate(win, { anchor = header, radius = Theme.radius.popover, grad = Theme.grad.lift1,
        ring = C.hairStrong, keepRing = true, lit = true, layer = "BORDER" })
    headPlate:SetShown(false)

    local typeDropdown, sessionDropdown = win.DamageMeterTypeDropdown, win.SessionDropdown
    DMS.Font(win.SessionTimer, "hint", C.dim)
    windows[win] = windows[win] or {}
    windows[win].headFill, windows[win].hair, windows[win].title = fill, hair, typeDropdown.TypeName
    windows[win].headPlate = headPlate
    DMS.Font(sessionDropdown.SessionName, "label", C.inkSoft)
    windows[win].session = sessionDropdown.SessionName
    DMS.Tint(typeDropdown.Arrow, C.dim, true)

    -- The dropdown re-sets its atlas on every state; alpha survives that.
    sessionDropdown.Background:SetAlpha(0)
    windows[win].pill = Theme:Plate(sessionDropdown, { radius = Theme.radius.popover, fill = C.well, ring = C.hair, quiet = false })
    DMS.Tint(sessionDropdown.Arrow, C.dim)  -- Blizzard toggles its desaturation itself

    -- These buttons swap atlases on state changes; tint survives that.
    DMS.Tint(win.SettingsDropdown.Icon, C.dim, true)
    local minimize = win.MinimizeButton
    DMS.Tint(minimize:GetNormalTexture(), C.dim, true)
    DMS.Tint(minimize:GetPushedTexture(), C.amber, true)
    -- Kept for applyWindow, which sets their opacity.
    windows[win].timer = win.SessionTimer
    windows[win].headInks = {}
    for key, tex in pairs({ gear = win.SettingsDropdown.Icon, minimize = minimize:GetNormalTexture(), arrow = typeDropdown.Arrow }) do
        if Skin.IsWidget(tex) then windows[win].headInks[key] = tex end
    end
    -- Own signs for gear and minimize; they light up under the mouse.
    local function glyph(button, file, width, height)
        local t = button:CreateTexture(nil, "OVERLAY")
        if file then t:SetTexture(file) else t:SetTexture(Theme.bar) end
        t:SetSize(width, height)
        t:SetPoint("CENTER", button, "CENTER", 0, 0)
        t:Hide()
        button:HookScript("OnEnter", function() t:SetVertexColor(C.text[1], C.text[2], C.text[3], 1) end)
        button:HookScript("OnLeave", function() applyWindow(win) end)
        return t
    end
    windows[win].glyphs = {
        gear = glyph(win.SettingsDropdown, "Interface\\AddOns\\BoroUI\\Media\\nav-gear.tga", 14, 14),
        minimize = glyph(minimize, nil, 10, 2),
    }
    windows[win].minimizeGlow = minimize:GetHighlightTexture()
    -- Card style: head buttons on control plates.
    windows[win].controls = {}
    for _, b in ipairs({ typeDropdown, win.SettingsDropdown, minimize }) do
        if Skin.IsWidget(b) then
            -- A size can be a secret value (hidden from addons in combat, comparing it is an error).
            local wdt = b:GetWidth()
            if not ns.IsPlain(wdt) or type(wdt) ~= "number" then wdt = 0 end
            local inset = wdt > 26 and math.floor((wdt - 22) / 2) or 0
            local target = b == typeDropdown and (Skin.IsWidget(typeDropdown.Arrow) and typeDropdown.Arrow) or b
            local plate = Theme:Plate(b, { anchor = target, radius = Theme.radius.control, grad = Theme.grad.lift2,
                ring = C.ctlEdge, inset = b == typeDropdown and -2 or inset, layer = "BACKGROUND" })
            plate.headKey = b == win.SettingsDropdown and "gear" or b == minimize and "minimize" or "arrow"
            table.insert(windows[win].controls, plate)
            if b.HookScript then
                b:HookScript("OnEnter", function() plate:SetFill(Theme.grad.lift3) plate:SetRing(C.ctlEdgeHi) end)
                b:HookScript("OnLeave", function() plate:SetFill(Theme.grad.lift2) plate:SetRing(C.ctlEdge) end)
            end
        end
    end
end

local function skinSessionWindow(win)
    if not win or done[win] then return end
    done[win] = true
    skinTitleBar(win)

    local container = win.MinimizeContainer
    -- Blizzard drives this texture's alpha; we only recolour it.
    windows[win].background = container.Background
    DMS.Font(container.NotActive, "hint", C.dim)

    -- Card or ring under the head band; hidden with the minimized window.
    local plate = Theme:Plate(win, { fill = C.comb, alpha = 0, ring = C.hairStrong, keepRing = true,
        radius = Theme.radius.popover, lit = true })
    windows[win].borderPlate = plate
    local wanted = true
    local function showCard() plate:SetShown(wanted and container:IsShown()) end
    windows[win].border = { SetShown = function(_, on) wanted = on and true or false showCard() end }
    container:HookScript("OnShow", showCard)
    container:HookScript("OnHide", showCard)
    -- The card follows the alpha of Blizzard's background.
    local bg = container.Background
    if Skin.IsWidget(bg) then
        windows[win].bgAlpha = bg:GetAlpha() or 1
        hooksecurefunc(bg, "SetAlpha", function(_, a)
            local w = windows[win]
            if not w or type(a) ~= "number" or ns.IsSecret(a) then return end
            w.bgAlpha = a
            local o = DMS.ConfigFor(win)
            if o.chrome == "card" then w.borderPlate:SetFill(Theme.grad.lift1, a * (o.cardAlpha or 1)) end
        end)
    end
    applyWindow(win)

    -- InitEntry runs for every row on every refresh.
    hooksecurefunc(win, "InitEntry", onInitEntry)
    DMS.SkinEntry(container.LocalPlayerEntry)
    skinEntries(win)
    skinSourceWindow(container.SourceWindow)
end

-- The settings page dresses its sample windows with the same functions (RowStage.lua).
DMS.StageWindow, DMS.StageSource = skinSessionWindow, skinSourceWindow

local function apply()
    -- Hooking the mixin reaches every future spell row.
    if DamageMeterSpellEntryMixin then
        hooksecurefunc(DamageMeterSpellEntryMixin, "Init", DMS.SkinSpellEntry)
    end
    for i = 1, MAX_WINDOWS do skinSessionWindow(_G["DamageMeterSessionWindow" .. i]) end
    if DamageMeter then
        -- Secondary windows are created later.
        hooksecurefunc(DamageMeter, "SetupSessionWindow", function(_, _, windowData)
            local win = windowData and windowData.sessionWindow
            skinSessionWindow(win)
            -- Edit Mode sets the windows up again; the head follows.
            if win and windows[win] then applyWindow(win) end
        end)
    end
    -- Something in the login sequence re-sets the window after the skin: apply again once the world
    -- and the layout are in.
    local function again() ns.Debug.Guard("DamageMeterSkin", DMS.ApplyAll) end
    ns.Events:Register("PLAYER_ENTERING_WORLD", DMS, function()
        again()
        if C_Timer and C_Timer.After then C_Timer.After(1, again) end
    end)
    ns.Events:Register("EDIT_MODE_LAYOUTS_UPDATED", DMS, again)
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Enter", function()
            if DMS.Config().corner then ns.Debug.Guard("DamageMeterSkin", placeBlizzard) end
        end, DMS)
        EventRegistry:RegisterCallback("EditMode.Exit", function()
            ns.Debug.Guard("DamageMeterSkin", placeCorner)
        end, DMS)
    end
end

-- Look "Schmal": no head block, muted fills with a colour edge, gold numbers.
DMS.LEAN = {
    colorMode = "class", fill = 0.45, lightCap = 0.3, barTexture = "flat", barRound = false, sheen = false,
    edge = true, edgeWidth = 3, laneColor = "pitch", laneAlpha = 0.6, self = "edge", hover = true, rank = true,
    nameFont = "body", nameColor = "row", valueColor = "gold", textEdge = "slugthick", headEdge = "slugthick",
    headLow = true,
    header = "theme", headerAlpha = 0, headLine = "hair", sessionPill = false, showArrow = false, headIcons = "own",
    titleFont = "body", titleSize = 12, titleColor = "dim", headButtons = 0.8, timer = true,
    chrome = "flat", cardAlpha = 0, border = false,
    row = { on = true, icon = { show = false, side = "left", size = 0 }, bar = { mode = "full", h = 4, gap = 2 },
        name = { point = "LEFT", x = 8, y = 0 }, value = { point = "RIGHT", x = -6, y = 0 },
        iconSet = "spec", nameMode = "full" },
    -- The breakdown (spell list): a dark clear card, the texts clear of the symbols.
    spellRow = { on = true, icon = { show = true, side = "left", size = 0 }, bar = { mode = "full", h = 4, gap = 2 },
        name = { point = "LEFT", x = 6, y = 0, fromBar = true }, value = { point = "RIGHT", x = -6, y = 0 } },
    bdBg = "pitch", breakdownAlpha = 0.8, bdBorder = "hair", bdShadow = false,
}
-- What the look gained after the version named.
local LEAN_LATER = {
    [2] = { "headIcons", "lightCap", "spellRow", "bdBg", "breakdownAlpha", "bdBorder", "bdShadow" },
    [3] = { "headLow", "nameColor", "textEdge", "headEdge" },
}
local LOOK_VERSION = 4
DMS.LOOK_VERSION = LOOK_VERSION

function DMS.ApplyLean(keys)
    local o = DMS.Config()
    for _, k in ipairs(keys or {}) do
        local v = DMS.LEAN[k]
        o[k] = type(v) == "table" and ns.Copy(v) or v
    end
    if not keys then
        for k, v in pairs(DMS.LEAN) do o[k] = type(v) == "table" and ns.Copy(v) or v end
    end
    o.lookVersion = LOOK_VERSION
end

-- At a login. Profiles from before this look take it once.
function DMS.Migrate()
    local o = DMS.Config()
    if not o.lookVersion then
        DMS.ApplyLean()
    elseif o.lookVersion < LOOK_VERSION then
        -- A profile already in the look takes its later parts once; other looks stay.
        local lean = o.showArrow == false
        for v = o.lookVersion, LOOK_VERSION - 1 do
            if lean and LEAN_LATER[v] then DMS.ApplyLean(LEAN_LATER[v]) end
        end
        o.lookVersion = LOOK_VERSION
    end
end

local registered = false

function M:OnEnable()
    if registered then return end
    registered = true
    DMS.Migrate()
    -- Runs once Blizzard_DamageMeter is loaded.
    Skin:Register("DamageMeter", BLIZZARD_ADDON, apply)
end

function M:OnDisable()
    ns.Debug.Print("DamageMeterSkin: Ausschalten wirkt nach /reload.")
end
