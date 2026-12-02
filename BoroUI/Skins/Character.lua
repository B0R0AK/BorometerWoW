local _, ns = ...

-- The character window of WoW Forever (Blizzard_UIPanels_Game/Camelot: CharacterFrame.xml,
-- PaperDollFrame.xml; game type "camelot"): the window itself, its head and the rail of the six
-- mode tabs. The character tab is painted by Skins/CharacterDoll.lua, the five list tabs by
-- Skins/CharacterLists.lua, item level, durability and the set bar by CharacterSlots.lua and
-- CharacterExtras.lua. Retail's window has another layout and keeps the generic window skin
-- (bottom of this file).
--
-- The window opens in combat and its slots use gear (protected actions). So, like the world map
-- and Edit Mode skins (Skins/WorldMap.lua, Skins/EditMode.lua):
--   * nothing is written into the Lua tables of Blizzard's frames: no field, no Mixin, no
--     hooksecurefunc on a method, no SetScript and no HookScript on any of them,
--   * the card is a frame of BoroUI under the window; layout frames (the side panes' Content,
--     the inspect window's LevelTextWrapper) get no child and no region,
--   * Blizzard's regions only get widget calls for the look (SetAlpha, SetTexture, SetVertexColor,
--     SetFont, font objects and state textures of buttons; a few anchors are set once),
--   * protected frames are not touched in combat.
-- Two documented ways in remain: post-hooks on Blizzard's global slot update functions
-- (CharacterSlots.lua) and the ScrollBoxes' own callback registry for rows that come while
-- scrolling (CallbackRegistry calls callbacks through securecallfunction).
-- Without hooks the skin paints on its own signals: EventRegistry (CharacterFrame.Show/Hide), an
-- own untouched child frame in every tab and pane whose OnShow tells that Blizzard showed it, and
-- one frame after every mouse press and release while the window is open.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts

local CS = {}
ns.CharacterSkin = CS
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

-- A quiet glyph button (arrows, zoom, rotate): Blizzard's art in smoke, the pointer shows as the
-- button's own highlight texture.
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

-- A quiet button (SharedButtonSmallTemplate, UIPanelButtonTemplate): every state texture goes.
function CS.Button(b)
    if not free(b) or seen[b] then return end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
        local t = type(b[get]) == "function" and b[get](b)
        if isTexture(t) then t:SetAlpha(0) end
    end
    seen[b] = true
    Parts.Button(b)
end

-- BoroUI's own child in one of Blizzard's frames: it has no size, no art and no mouse; its OnShow
-- runs when Blizzard shows the frame (tab changed, pane changed, also from a key binding).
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

-- Window, title in Anton left in the band, close as a quiet "×". Used by the inspect window too.
function CS.Window(win, name)
    local o = card(win, name)
    local title = isWidget(win.TitleContainer) and win.TitleContainer.TitleText or win.TitleText
    if isWidget(title) and type(title.SetFont) == "function" then
        if once(title) and type(title.ClearAllPoints) == "function" then
            title:ClearAllPoints()
            title:SetPoint("LEFT", win, "TOPLEFT", 14, -BAND / 2 - 1)
            if type(title.SetJustifyH) == "function" then title:SetJustifyH("LEFT") end
        end
        -- Blizzard colours the title again on every tab change (SetTitleColor); the ink comes
        -- back with every paint.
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

-- One tab of the rail (LargeSideTabButtonTemplate): a quiet plate, the chosen one with the gold
-- tint and a gold mark. The choice is read from Blizzard's SelectedTexture on every paint, or
-- handed in as `chosen` for a tab that shows it another way (the guild bank's check buttons).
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

function CS.Rail(holder)
    if not isWidget(holder) or type(holder.Tabs) ~= "table" then return end
    for _, tab in ipairs(holder.Tabs) do CS.SideTab(tab) end
end

-- The two halves of the window: Blizzard's stone and parchment go, a hairline parts them.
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
            o.split = Theme:Hairline(o.frame, o.frame, "right", C.hairStrong)
            o.split:ClearAllPoints()
            o.split:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -1)
            o.split:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 0, 1)
        end
        o.split:SetShown(right:IsShown() and true or false)
    end
end

function CS.Paint()
    local win = rawget(_G, "CharacterFrame")
    if not isWidget(win) then return end
    local o = CS.Window(win, "CharacterFrame")
    hosts(win, o)
    CS.Glyph(win.RightPaneToggleButton or rawget(_G, "CharacterFrameRightPaneToggleButton"))
    CS.Rail(win.ModeTabs)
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
-- Settings changed, gear changed: paint now if the window is up, else with its next show.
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
    -- Tabs that load later (currencies, statistics) get their probe with the first paint after.
    CS.painters[#CS.painters + 1] = function()
        for _, name in ipairs(SUBFRAMES) do CS.Probe(rawget(_G, name), later) end
    end
    for _, name in ipairs(SUBFRAMES) do CS.Probe(rawget(_G, name), later) end
    -- The skin can run late (it waits for the end of combat): the window may be open already.
    if type(win.IsShown) == "function" and win:IsShown() then open() end
end

-- Retail's character window (another layout: tabs at the foot, no pane hosts): the generic
-- window skin with its hooks, as before; only the slots take part in the new decoration.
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
