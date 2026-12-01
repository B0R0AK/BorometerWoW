local _, ns = ...

-- Ember skin for Blizzard's damage meter. No parser of our own: Blizzard keeps the data and
-- builds the windows, we restyle them from post-hooks (hooksecurefunc) and from regions we add.
-- Blizzard's meter code handles secret values, so we never write keys into its frames or tables
-- (that would taint it) and never read anything from its bars or texts.
local M = ns:NewModule("DamageMeterSkin")
local DMS = ns.DamageMeterSkin
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local BLIZZARD_ADDON = "Blizzard_DamageMeter"
-- MAX_DAMAGE_METER_SESSION_WINDOWS is local in DamageMeter.lua; windows are named
-- "DamageMeterSessionWindow" .. index by DamageMeterMixin:SetupSessionWindow.
local MAX_WINDOWS = 3

local done = setmetatable({}, { __mode = "k" })
local breakdowns = setmetatable({}, { __mode = "k" })  -- source window -> its panel texture

local function onInitEntry(_, frame)
    DMS.SkinEntry(frame)
end

local function skinEntries(window)
    for _, frame in window:EnumerateEntryFrames() do DMS.SkinEntry(frame) end
end

-- Spell breakdown that opens beside a session window.
-- The breakdown (source) window beside the meter (wish 30.11.2026: nicer): a Borometer card
-- (lift gradient, gold light edge, hairline ring, shadow) hugging the list, a slim scroll bar,
-- the close button as the quiet glyph. Rows are styled like the meter's.
local function skinSourceWindow(sw)
    if not sw or done[sw] then return end
    done[sw] = true
    Skin.StripTextures(sw)  -- the only region is the shadowed dropdown background
    local card = CreateFrame("Frame", nil, sw)
    local anchor = Skin.IsWidget(sw.Background) and sw.Background or sw
    card:SetPoint("TOPLEFT", anchor, "TOPLEFT", 12, -8)
    card:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -12, 10)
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
    skinEntries(sw)
end

-- Breakdown card after the settings: surface, border, shadow, opacity.
function DMS.ApplyBreakdown(plate)
    local o = DMS.Config()
    local a = o.breakdownAlpha or 0.95
    local bg = o.bdBg or "card"
    if bg == "card" then plate:SetFill(Theme.grad.lift1, a)
    else plate:SetFill(bg == "pitch" and C.pitch or C.comb, a) end
    if plate.lit then plate.lit:SetShown(bg == "card") end
    local border = o.bdBorder or "hair"
    if border == "none" then plate:SetRing(C.hairStrong, 0)
    else plate:SetRing(border == "accent" and C.gold or C.hairStrong) end
    if plate.shadow then plate.shadow:SetShown(o.bdShadow ~= false) end
end

local windows = setmetatable({}, { __mode = "k" })  -- session window -> our regions
function DMS.WindowRegions(win) return windows[win] end

-- Head and frame after the meter settings (/bm meter): head dark or clear, title size, border.
local function applyWindow(win)
    local w = windows[win]
    if not w then return end
    local o = DMS.Config()
    local card = o.chrome == "card"
    -- "bare" (01.12.2026, from a picture of a meter with free rows): no card behind the rows, the
    -- head a band of its own; the rows stand on the world.
    local bare = o.chrome == "bare"
    local p = C.pitch
    -- On the card the head is a light band over it (like the minimap's head), flat a dark one.
    local headA = o.header == "clear" and 0 or (card and math.min(0.5, o.headerAlpha or 0.5) or (o.headerAlpha or 0.96))
    w.headFill:SetVertexColor(p[1], p[2], p[3], headA)
    local line = o.headLine or "hair"
    w.hair:SetShown(o.header ~= "clear" and line ~= "none")
    local lc = line == "accent" and C.gold or C.hairStrong
    w.hair:SetVertexColor(lc[1], lc[2], lc[3], lc[4] or 1)
    Theme:SetRole(w.title, "headline", C.text, o.titleSize)
    if o.titleFont == "body" then w.title:SetFont(Theme.bodyBold, o.titleSize, Theme:Flags("")) end
    if w.border then
        w.border:SetShown(not bare and (o.border or card))
        local ring = o.borderColor == "accent" and C.gold or C.hairStrong
        w.borderPlate:SetRing(ring, (o.border == false) and 0 or nil)
        -- The card: gradient at the alpha Blizzard gives its background (Edit Mode transparency).
        if card then
            w.borderPlate:SetFill(Theme.grad.lift1, (w.bgAlpha or 1) * (o.cardAlpha or 1))
        else
            w.borderPlate:SetFill(C.comb, 0)
        end
        if w.borderPlate.lit then w.borderPlate.lit:SetShown(card and w.borderPlate.fill:IsShown()) end
    end
    if w.pill then w.pill:SetShown(o.sessionPill ~= false) end
    for _, plate in ipairs(w.controls or {}) do plate:SetShown(card or bare) end
    if w.headPlate then w.headPlate:SetShown(bare and o.header ~= "clear") end
    if bare then w.headFill:SetVertexColor(p[1], p[2], p[3], 0) end
    if w.background then
        local bg = o.windowBg == "pitch" and C.pitch or C.comb
        -- Blizzard drives this texture's alpha from Edit Mode transparency; only the colour is
        -- ours. On the card the texture is clear and the card shows that alpha instead.
        w.background:SetColorTexture(bg[1], bg[2], bg[3], (card or bare) and 0 or (o.cardAlpha or 1))
    end
end

-- Window 1 in the bottom right corner above the micro menu (wish 01.12.2026, base profiles for
-- tank and damage): Edit Mode owns window 1's place, so with this switch on BoroUI puts it back
-- whenever the window is set up again (login, Edit Mode layout). Its size stays Edit Mode's.
-- In Edit Mode the window goes back onto Blizzard's meter frame (DamageMeter): Edit Mode's box and
-- settings belong to that frame, and with the window in the corner the box stood elsewhere and the
-- meter's settings (bar height and more) could not be reached (tested 01.12.2026). Leaving Edit
-- Mode puts it in the corner again.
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

-- Since 01.12.2026 (second fix) the corner moves BoroUI's meter frame (Holders.lua: Holder_meter,
-- as large as Blizzard's meter), not the window: a window pulled off its frame could not be
-- resized any more (Blizzard sizes the window through its frame). The window stays on the frame.
local function placeCorner()
    if not DMS.Config().corner or editing() then return end
    -- Only while BoroUI holds the meter (Blizzard-Rahmen); otherwise its place is Edit Mode's.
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
end

local function skinTitleBar(win)
    Skin.StripTextures(win)  -- the window itself only carries the header art
    -- DESIGN.md, Titelleiste: pitch with a hairline under it; the meter type is the field head
    -- (Anton 15), the session a pill in a well (like the fight choice in Borometer).
    local header = win.Header
    local fill = win:CreateTexture(nil, "BORDER", nil, -2)  -- over the card (BACKGROUND)
    fill:SetTexture(Theme.bar)
    fill:SetAllPoints(header)
    local hair = Theme:Hairline(win, header, "bottom", C.hairStrong)
    -- Style "bare": the head as a card band of its own.
    local headPlate = Theme:Plate(win, { anchor = header, radius = Theme.radius.popover, grad = Theme.grad.lift1,
        ring = C.hairStrong, keepRing = true, lit = true, layer = "BORDER" })
    headPlate:SetShown(false)

    local typeDropdown, sessionDropdown = win.DamageMeterTypeDropdown, win.SessionDropdown
    DMS.Font(win.SessionTimer, "hint", C.dim)
    windows[win] = windows[win] or {}
    windows[win].headFill, windows[win].hair, windows[win].title = fill, hair, typeDropdown.TypeName
    windows[win].headPlate = headPlate
    DMS.Font(sessionDropdown.SessionName, "label", C.inkSoft)
    DMS.Tint(typeDropdown.Arrow, C.dim, true)

    -- WowStyle2 dropdown re-sets its background atlas on every button state; alpha survives that.
    sessionDropdown.Background:SetAlpha(0)
    windows[win].pill = Theme:Plate(sessionDropdown, { radius = Theme.radius.popover, fill = C.well, ring = C.hair })
    DMS.Tint(sessionDropdown.Arrow, C.dim)  -- Blizzard toggles its desaturation itself

    -- Settings dropdown and minimize button swap atlases on state changes; tint survives that.
    DMS.Tint(win.SettingsDropdown.Icon, C.dim, true)
    local minimize = win.MinimizeButton
    DMS.Tint(minimize:GetNormalTexture(), C.dim, true)
    DMS.Tint(minimize:GetPushedTexture(), C.amber, true)
    -- Card style: the head buttons on small control plates (square, BoroUI's controls).
    windows[win].controls = {}
    for _, b in ipairs({ typeDropdown, win.SettingsDropdown, minimize }) do
        if Skin.IsWidget(b) then
            local wdt = b:GetWidth() or 0
            local inset = wdt > 26 and math.floor((wdt - 22) / 2) or 0
            local target = b == typeDropdown and (Skin.IsWidget(typeDropdown.Arrow) and typeDropdown.Arrow) or b
            local plate = Theme:Plate(b, { anchor = target, radius = Theme.radius.control, grad = Theme.grad.lift2,
                ring = C.ctlEdge, inset = b == typeDropdown and -2 or inset, layer = "BACKGROUND" })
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
    -- Blizzard drives this texture's alpha from the Edit Mode transparency; we only recolor it.
    windows[win].background = container.Background
    DMS.Font(container.NotActive, "hint", C.dim)

    -- Card (style "card") or ring only (style "flat"), drawn on the window under the head band;
    -- hidden with the minimized window (the container hides, the head stays).
    local plate = Theme:Plate(win, { fill = C.comb, alpha = 0, ring = C.hairStrong, keepRing = true,
        radius = Theme.radius.popover, lit = true })
    windows[win].borderPlate = plate
    local wanted = true
    local function showCard() plate:SetShown(wanted and container:IsShown()) end
    windows[win].border = { SetShown = function(_, on) wanted = on and true or false showCard() end }
    container:HookScript("OnShow", showCard)
    container:HookScript("OnHide", showCard)
    -- The card follows the alpha Blizzard gives its background (Edit Mode transparency).
    local bg = container.Background
    if Skin.IsWidget(bg) then
        windows[win].bgAlpha = bg:GetAlpha() or 1
        hooksecurefunc(bg, "SetAlpha", function(_, a)
            local w = windows[win]
            if not w or type(a) ~= "number" or ns.IsSecret(a) then return end
            w.bgAlpha = a
            local o = DMS.Config()
            if o.chrome == "card" then w.borderPlate:SetFill(Theme.grad.lift1, a * (o.cardAlpha or 1)) end
        end)
    end
    applyWindow(win)

    -- InitEntry runs for every acquired, reused and local-player row, on every refresh.
    hooksecurefunc(win, "InitEntry", onInitEntry)
    DMS.SkinEntry(container.LocalPlayerEntry)
    skinEntries(win)
    skinSourceWindow(container.SourceWindow)
end

local function apply()
    -- Spell rows are created only once a breakdown opens, always after this hook is in place.
    -- Hooking the mixin reaches every future row through the template's mixin copy.
    if DamageMeterSpellEntryMixin then
        hooksecurefunc(DamageMeterSpellEntryMixin, "Init", DMS.SkinSpellEntry)
    end
    for i = 1, MAX_WINDOWS do skinSessionWindow(_G["DamageMeterSessionWindow" .. i]) end
    if DamageMeter then
        -- Secondary windows are created later, from the settings menu.
        hooksecurefunc(DamageMeter, "SetupSessionWindow", function(_, _, windowData)
            local win = windowData and windowData.sessionWindow
            skinSessionWindow(win)
            -- Edit Mode sets the windows up again when its layout loads; the head follows.
            if win and windows[win] then applyWindow(win) end
        end)
    end
    -- After a reload the head came back dark although "clear" was set (tested 01.12.2026) and
    -- only a change in the settings made it clear: something in the login sequence re-sets the
    -- window after the skin. The window settings are applied again once the world and the Edit
    -- Mode layout are in, and a moment later.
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

local registered = false

function M:OnEnable()
    if registered then return end
    registered = true
    -- Runs once, in an error boundary, as soon as Blizzard_DamageMeter is loaded.
    Skin:Register("DamageMeter", BLIZZARD_ADDON, apply)
end

function M:OnDisable()
    ns.Debug.Print("DamageMeterSkin: Deaktivieren wirkt nach /reload.")
end
