local _, ns = ...

-- Forever's character window: the window, its head and the rail of mode tabs (Retail: generic skin, bottom of file).
-- Opens in combat, slots are protected: no field, hook or script on Blizzard's frames, no child on layout frames,
-- widget calls for the look only, protected frames untouched in combat. Paints on own signals (probes, mouse presses).
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts

local CS = {}
ns.CharacterSkin = CS
local SPLIT_GAP = 14  -- the line between the halves ends this far from band and foot
CS.HEAD_DROP = -7  -- level line and BoroUI's head row, from the centre of the strip under the title band

local BAND = 24
local cards = setmetatable({}, { __mode = "k" })   -- Blizzard's window -> { frame, plate, band, parts, entry }
local seen = setmetatable({}, { __mode = "k" })    -- anything styled once (own table: Skin.Once is shared)
local tabs = setmetatable({}, { __mode = "k" })    -- side tab -> { on = plate, mark = texture }
local probes = setmetatable({}, { __mode = "k" })  -- Blizzard's frame -> BoroUI's child that reports OnShow
CS.painters = {}                                   -- further parts of the window (doll, lists, extras)

local function once(obj)
    if not isWidget(obj) or seen[obj] then return false end
    seen[obj] = true
    return true
end
CS.Once = once

-- Never touch a protected frame in combat.
local function free(f)
    return isWidget(f) and not (InCombatLockdown() and type(f.IsProtected) == "function" and f:IsProtected())
end
CS.Free = free

local function level(win)
    local l = type(win.GetFrameLevel) == "function" and win:GetFrameLevel()
    return math.max(0, (type(l) == "number" and l or 1) - 1)
end

local function isTexture(r)
    return isWidget(r) and type(r.IsObjectType) == "function" and r:IsObjectType("Texture")
end
CS.IsTexture = isTexture

-- Hides the textures of a frame, except the listed ones.
function CS.Strip(f, keep)
    if not isWidget(f) or type(f.GetRegions) ~= "function" then return end
    for _, r in ipairs({ f:GetRegions() }) do
        if isTexture(r) and not (keep and keep[r]) then r:SetAlpha(0) end
    end
end

-- A quiet glyph button (arrows, zoom, rotate): art in smoke, own highlight texture.
function CS.Glyph(b)
    if not free(b) or not once(b) then return end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
        local t = type(b[get]) == "function" and b[get](b)
        if isTexture(t) then Skin.Tint(t, C.dim, true) end
    end
    for _, r in ipairs({ b:GetRegions() }) do
        if isTexture(r) then Skin.Tint(r, C.dim, true) end
    end
    if type(b.GetHighlightTexture) == "function" then Parts.Wash(b:GetHighlightTexture(), 2) end
end

-- A quiet button: every state texture goes.
function CS.Button(b)
    if not free(b) or seen[b] then return end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
        local t = type(b[get]) == "function" and b[get](b)
        if isTexture(t) then t:SetAlpha(0) end
    end
    seen[b] = true
    Parts.Button(b)
end

-- BoroUI's own sizeless child in a Blizzard frame: its OnShow tells that Blizzard showed the frame.
function CS.Probe(f, onShow, onHide)
    if not isWidget(f) or probes[f] then return end
    local p = CreateFrame("Frame", nil, f)
    p:SetScript("OnShow", onShow)
    if onHide then p:SetScript("OnHide", onHide) end
    probes[f] = p
    return p
end
function CS.ProbeOf(f) return probes[f] end  -- tests

-- The card: plate and title band, BoroUI's own frames under the window.
local ART = { "NineSlice", "PortraitContainer", "Bg", "TopTileStreaks", "TitleBg" }
local function card(win, name)
    local o = cards[win]
    if o then return o end
    for _, key in ipairs(ART) do Skin.Hide(win[key]) end
    local inset = win.Inset
    if isWidget(inset) then
        Skin.Hide(inset.NineSlice)
        Skin.Hide(inset.Bg)
    end
    local f = CreateFrame("Frame", nil, win)
    f:SetAllPoints(win)
    local plate = Theme:Plate(f, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local band = CreateFrame("Frame", nil, f)
    band:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    band:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    band:SetHeight(BAND + 1)
    band:SetClipsChildren(true)
    local inner = CreateFrame("Frame", nil, band)
    inner:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    inner:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    Theme:Plate(inner, { radius = R.surface, fill = C.pitch, alpha = 0.62, ring = false, keepRing = true })
    Theme:Hairline(f, band, "bottom", C.hairStrong)
    o = { frame = f, plate = plate, band = band, parts = { band, inner } }
    -- Look per window (opacity, ring, title size) from the page "Fenster".
    if Skin.RegisterWindow then o.entry = Skin.RegisterWindow(name, win, plate, nil, false) end
    cards[win] = o
    return o
end

-- Window, title left in the band, close as a quiet "×". Used by the inspect window too.
function CS.Window(win, name)
    local o = card(win, name)
    local title = isWidget(win.TitleContainer) and win.TitleContainer.TitleText or win.TitleText
    if isWidget(title) and type(title.SetFont) == "function" then
        if once(title) and type(title.ClearAllPoints) == "function" then
            title:ClearAllPoints()
            title:SetPoint("LEFT", win, "TOPLEFT", 14, -BAND / 2 - 1)
            if type(title.SetJustifyH) == "function" then title:SetJustifyH("LEFT") end
        end
        -- Blizzard colours the title again on every tab change; every paint sets the ink.
        if o.entry then
            o.entry.title = title
            Skin.TitleFont(title, o.entry)
        else
            Skin.Font(title, "section", C.text)
        end
    end
    local close = win.CloseButton
    if free(close) and once(close) then
        Parts.Close(close)
        local point, rel, relPoint, x, y = close:GetPoint(1)
        if point == "TOPRIGHT" and type(x) == "number" and type(y) == "number" then
            close:SetSize(26, 26)
            close:ClearAllPoints()
            close:SetPoint(point, rel, relPoint, math.min(x, 0) - 6, math.min(y, 0) - 4)
        end
    end
    local l = level(win)
    o.frame:SetFrameLevel(l)
    for _, part in ipairs(o.parts) do part:SetFrameLevel(l) end
    return o
end
function CS.Card(win) return cards[win] end   -- tests

-- One tab of the rail: quiet plate, the chosen one gold. The choice is read from Blizzard's SelectedTexture or handed in.
function CS.SideTab(tab, chosen)
    if not isWidget(tab) then return end
    local t = tabs[tab]
    if not t then
        if not free(tab) then return end
        Skin.Hide(tab.Background)
        Skin.Hide(tab.SelectedTexture)
        if isTexture(tab.HighlightTexture) then Parts.Wash(tab.HighlightTexture, 3) end
        Theme:Plate(tab, { radius = R.popover, fill = C.comb, alpha = 0.9, ring = C.hair, inset = 2 })
        t = { on = Theme:Plate(tab, { radius = R.popover, fill = C.tint, ring = false, base = 1, inset = 2 }) }
        t.mark = tab:CreateTexture(nil, "OVERLAY")
        t.mark:SetTexture(Theme.bar)
        t.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        t.mark:SetSize(3, 16)
        t.mark:SetPoint("LEFT", tab, "LEFT", 1, 0)
        tabs[tab] = t
    end
    if chosen == nil then
        local sel = tab.SelectedTexture
        chosen = isWidget(sel) and sel:IsShown() and true or false
    end
    t.on:SetShown(chosen)
    t.mark:SetShown(chosen)
    t.chosen = chosen
end
function CS.TabState(tab) return tabs[tab] end  -- tests

local rails = setmetatable({}, { __mode = "k" })  -- holder -> true while its tabs stand below the window

-- Tabs as words in a row under the window instead of picture buttons at its side. Blizzard lays the
-- tabs out again now and then, so every paint places them.
local function railBelow(holder, win)
    rails[holder] = true
    holder:ClearAllPoints()
    holder:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 6, -3)
    local prev
    for _, tab in ipairs(holder.Tabs) do
        local t = tabs[tab]
        if t and free(tab) then
            if not t.label then
                t.label = Theme:Text(tab, nil, C.dim, "label")
                t.label:SetPoint("CENTER", tab, "CENTER", 0, 0)
                t.width, t.height = tab:GetSize()
            end
            local text = tab.tooltipText
            t.label:SetText(ns.IsPlain(text) and type(text) == "string" and text or "")
            t.label:Show()
            local ink = t.chosen and C.text or C.dim
            t.label:SetTextColor(ink[1], ink[2], ink[3], 1)
            Skin.Hide(tab.Icon)
            local w = t.label:GetStringWidth()
            tab:SetSize((type(w) == "number" and w or 60) + 20, 26)
            t.mark:ClearAllPoints()
            t.mark:SetSize(16, 2)
            t.mark:SetPoint("BOTTOM", tab, "BOTTOM", 0, 3)
            if tab:IsShown() then
                tab:ClearAllPoints()
                if prev then tab:SetPoint("LEFT", prev, "RIGHT", 2, 0) else tab:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0) end
                prev = tab
            end
        end
    end
end

-- Back to Blizzard's places at the side.
local function railSide(holder, win)
    rails[holder] = nil
    holder:ClearAllPoints()
    holder:SetPoint("TOPLEFT", win, "TOPRIGHT", 0, -30)
    local prev
    for _, tab in ipairs(holder.Tabs) do
        local t = tabs[tab]
        if t and t.label and free(tab) then
            t.label:Hide()
            if isWidget(tab.Icon) then tab.Icon:SetAlpha(1) end
            if type(t.width) == "number" and type(t.height) == "number" then tab:SetSize(t.width, t.height) end
            t.mark:ClearAllPoints()
            t.mark:SetSize(3, 16)
            t.mark:SetPoint("LEFT", tab, "LEFT", 1, 0)
            if tab:IsShown() then
                tab:ClearAllPoints()
                if prev then tab:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -2) else tab:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0) end
                prev = tab
            end
        end
    end
end

function CS.Rail(holder, win)
    if not isWidget(holder) or type(holder.Tabs) ~= "table" then return end
    for _, tab in ipairs(holder.Tabs) do CS.SideTab(tab) end
    if not (isWidget(win) and free(holder)) then return end
    if ns.CharacterSlots.Config().tabs == "bottom" then
        railBelow(holder, win)
    elseif rails[holder] then
        railSide(holder, win)
    end
end

-- The two halves of the window: stone and parchment go, a hairline parts them.
local function hosts(win, o)
    for _, key in ipairs({ "LeftPaneHost", "RightPaneHost" }) do
        local host = win[key]
        if isWidget(host) and once(host) then
            CS.Strip(host)
            for _, child in ipairs(Parts.Children(host)) do
                if type(child.GetNumChildren) == "function" and child:GetNumChildren() == 0 then CS.Strip(child) end
            end
        end
    end
    local right = win.RightPaneHost
    if isWidget(right) and type(right.IsShown) == "function" then
        if not o.split then
            -- Two halves of one line; each fades out towards its end, so nothing meets the title band.
            o.split = Theme:Hairline(o.frame, o.frame, "right", C.hairStrong)
            o.splitLow = Theme:Hairline(o.frame, o.frame, "right", C.hairStrong)
            if CreateColor and o.split.SetGradient then
                local c = C.hairStrong
                local full, clear = CreateColor(c[1], c[2], c[3], (c[4] or 1) * 1.6), CreateColor(c[1], c[2], c[3], 0)
                for _, t in ipairs({ o.split, o.splitLow }) do t:SetVertexColor(1, 1, 1, 1) end
                o.split:SetGradient("VERTICAL", full, clear)
                o.splitLow:SetGradient("VERTICAL", clear, full)
            end
        end
        -- From a little under the title band to a little over the foot, parted in the middle.
        local top, bandFoot = right:GetTop(), o.band:GetBottom()
        local plain = ns.IsPlain(top) and ns.IsPlain(bandFoot) and type(top) == "number" and type(bandFoot) == "number"
        local drop = plain and math.max(0, top - bandFoot) + SPLIT_GAP or SPLIT_GAP
        o.split:ClearAllPoints()
        o.split:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -drop)
        o.split:SetPoint("BOTTOMLEFT", right, "LEFT", 0, 0)
        o.splitLow:ClearAllPoints()
        o.splitLow:SetPoint("TOPLEFT", right, "LEFT", 0, 0)
        o.splitLow:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 0, SPLIT_GAP)
        local on = right:IsShown() and true or false
        o.split:SetShown(on)
        o.splitLow:SetShown(on)
    end
end

function CS.Paint()
    local win = rawget(_G, "CharacterFrame")
    if not isWidget(win) then return end
    local o = CS.Window(win, "CharacterFrame")
    hosts(win, o)
    CS.Glyph(win.RightPaneToggleButton or rawget(_G, "CharacterFrameRightPaneToggleButton"))
    CS.Rail(win.ModeTabs, win)
    for _, paint in ipairs(CS.painters) do paint(win, o) end
    Parts.PaintInks()
end

function CS.IsOn() return CS.on == true end

local watch, pending = ns.Perf.Tag({}, "Skins"), false
local function paint() ns.Debug.Guard("Skin:CharacterFrame", CS.Paint) end
local function now()
    pending = false
    if CS.on then paint() end
end
local function later()
    if pending or not CS.on then return end
    pending = true
    C_Timer.After(0, now)
end
CS.Later = later
-- Paint now if the window is up, else with its next show.
function CS.Refresh()
    if CS.on and CS.open then paint() end
end

local MOUSE = { "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP" }
local GEAR = { "PLAYER_EQUIPMENT_CHANGED", "UPDATE_INVENTORY_DURABILITY", "PLAYER_AVG_ITEM_LEVEL_UPDATE",
    "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }
local function open()
    local was = CS.open
    CS.open = true
    paint()
    later()  -- once more after Blizzard's own OnShow work (title colour, tabs, rows)
    if was then return end
    for _, e in ipairs(MOUSE) do ns.Events:Register(e, watch, later) end
    for _, e in ipairs(GEAR) do ns.Events:Register(e, watch, later) end
end
local function close()
    CS.open = false
    ns.Events:UnregisterAll(watch)
end
CS.Open, CS.Close = open, close

local SUBFRAMES = { "PaperDollFrame", "ReputationFrame", "SkillsFrame", "PVPRankFrame", "TokenFrame", "StatisticsFrame" }

local function forever(win)
    CS.on = true
    CS.Paint()
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("CharacterFrame.Show", open, CS)
        EventRegistry:RegisterCallback("CharacterFrame.Hide", close, CS)
    end
    -- Tabs that load later get their probe with the first paint after.
    CS.painters[#CS.painters + 1] = function()
        for _, name in ipairs(SUBFRAMES) do CS.Probe(rawget(_G, name), later) end
    end
    for _, name in ipairs(SUBFRAMES) do CS.Probe(rawget(_G, name), later) end
    -- The skin can run late: the window may be open already.
    if type(win.IsShown) == "function" and win:IsShown() then open() end
end

-- Retail's character window: the generic window skin with its hooks.
local function retail(win)
    Skin.Panel(win)
    local SL = ns.CharacterSlots
    for _, slot in ipairs(SL.NAMES) do SL.Adopt(rawget(_G, "Character" .. slot .. "Slot"), "player") end
    SL.Hook("PaperDollItemSlotButton_Update")
    CS.Model(rawget(_G, "CharacterModelScene"))
    CS.StatsPane(rawget(_G, "CharacterStatsPane"))
    Skin.Font(rawget(_G, "CharacterLevelText"), "label", C.inkSoft)
    local doll = rawget(_G, "PaperDollFrame")
    local sets = isWidget(doll) and doll.EquipmentManagerPane
    if isWidget(sets) then
        Skin.Button(sets.EquipSet)
        Skin.Button(sets.SaveSet)
    end
end

Skin:Register("CharacterFrame", nil, function()
    local win = rawget(_G, "CharacterFrame")
    if not isWidget(win) then return end
    if isWidget(win.LeftPaneHost) then forever(win) else retail(win) end
end)
