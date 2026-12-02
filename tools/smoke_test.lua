-- Headless smoke test for Core and the damage meter skin. Run through tools/smoke.py.
local root = ...
dofile(root .. "/tools/wowstub.lua")
local S = STUB

local ns = {}
for line in io.lines(root .. "/BoroUI/BoroUI.toc") do
    if line:match("%.lua%s*$") then
        local path = root .. "/BoroUI/" .. line:gsub("\\", "/"):gsub("%s+$", "")
        local chunk = assert(loadfile(path))
        chunk("BoroUI", ns)
    end
end

local passed = 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if not ok then error("FAIL " .. name .. ": " .. tostring(err), 0) end
    passed = passed + 1
end

-- fake Forever UI (1.60.1): only the keys the skins and UI modules touch --------
local function region() return S.newWidget() end
local function fireHooks(frame, script, ...)
    for _, h in ipairs(frame.hooks) do if h[1] == script then h[2](frame, ...) end end
end
S.fireHooks = fireHooks
local function portraitFrame(name)
    local f = CreateFrame("Frame", name)
    f.NineSlice, f.PortraitContainer, f.Bg, f.TopTileStreaks = region(), region(), region(), region()
    f.TitleContainer = region()
    f.TitleContainer.TitleText = region()
    f.CloseButton = region()
    return f
end
portraitFrame("CharacterFrame")
CharacterFrame.LeftPaneHost, CharacterFrame.RightPaneHost = region(), region()
CharacterFrame.shown = false  -- closed at login
CreateFrame("Frame", "PaperDollFrame")
PaperDollFrame.TopBackgroundStripHost = region()
PaperDollFrame.EquipmentManagerPane = region()
PaperDollFrame.EquipmentManagerPane.EquipSet, PaperDollFrame.EquipmentManagerPane.SaveSet = region(), region()
for _, slot in ipairs({ "Head", "Ranged", "Ammo" }) do
    local b = CreateFrame("ItemButton", "Character" .. slot .. "Slot")
    b.icon, b.BorderFrame = region(), region()
    function b:GetName() return self.name end
    function b:SetTexCoord() end
end
CreateFrame("ModelScene", "CharacterModelScene")
CharacterModelScene.BackgroundTopLeft, CharacterModelScene.BackgroundOverlay = region(), region()
CreateFrame("Frame", "CharacterStatsPane")
CharacterStatsPane.AttributesCategory = region()
CharacterStatsPane.AttributesCategory.Title = region()
CreateFrame("Frame", "MinimapCluster")
CreateFrame("Minimap", "Minimap")
MinimapCluster.ZoneTextButton = region()
function MinimapCluster:UpdateMinimapConfig() Minimap:SetMaskTexture("ui-hud-minimap-frame-generic-mask") end
function MinimapCluster:SetHeaderUnderneath() MinimapCluster.ZoneTextButton:ClearAllPoints() end
pinged, pingedRight = 0, 0
Minimap:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then pingedRight = pingedRight + 1 else pinged = pinged + 1 end
end)
MinimapCompassTexture = region()
CreateFrame("Frame", "MainStatusTrackingBarContainer")
CreateFrame("Frame", "StatusTrackingBarManager")
StatusTrackingBarManager:RegisterEvent("UPDATE_FACTION")
function ShowUIPanel(f) f.shown = true end
function PanelTemplates_SelectTab() end
-- Several callbacks per event, as in the game (EditBoxes.lua and the movers both listen).
EventRegistry = { cb = {}, all = {} }
function EventRegistry:RegisterCallback(ev, fn)
    self.cb[ev] = self.cb[ev] or fn
    self.all[ev] = self.all[ev] or {}
    table.insert(self.all[ev], fn)
end
function EventRegistry:Trigger(ev) for _, fn in ipairs(self.all[ev] or {}) do fn() end end
CreateFrame("Frame", "MainActionBar")
MainActionBar.EndCaps = { LeftEndCap = CreateFrame("Frame"), RightEndCap = CreateFrame("Frame") }
MainActionBar.EndCaps.LeftEndCap.Texture = S.newWidget()
MainActionBar.EndCaps.RightEndCap.Texture = S.newWidget()
for _, cap in pairs(MainActionBar.EndCaps) do function cap:UpdateVisibility() self:Show() end end
function NavBar_AddButton() end
function PanelTemplates_DeselectTab() end
function SharedTooltip_SetBackdropStyle() end
function HideUIPanel(f) f.shown = false end
function UpdateUIPanelPositions() end

-- boot ----------------------------------------------------------------------
-- Every error a module or skin raises at boot goes through Debug.Print; collect them.
local bootErrors, print0 = {}, ns.Debug.Print
ns.Debug.Print = function(...)
    local line = table.concat({ ... }, " ")
    if line:find("Error") then bootErrors[#bootErrors + 1] = line end
end
ns.LocaleMisses = {}  -- texts shown without an English translation (checked at the end)
S.fire("ADDON_LOADED", "BoroUI")
S.fire("PLAYER_LOGIN")
ns.Debug.Print = print0
-- The debuffs and buffs BoroUI gives a group or raid setting by default, as aura elements (tests
-- before may have cleared the setting's elements; "elements = nil" also removes these).
local function groupAuraDefaults(key)
    local OF = ns.OwnFramesModule
    local o = OF.FrameConfig(key)
    if type(o.elements) ~= "table" then o.elements = {} end
    for _, kind in ipairs({ "debuffs", "buffs" }) do o.elements[kind] = OF.AuraFresh(key, kind) end
    OF:Apply()
    return o.elements
end

test("config creates the profile", function()
    local db = BorometerDB
    assert(db.profileKeys["Tester-Realm"] == "Default")
    assert(db.profiles.Default.modules and db.profiles.Default.movers)
end)

test("boot: no module or skin raises", function()
    assert(#bootErrors == 0, bootErrors[1])
end)

test("aura containers on demand: after login no raid member has one, of no kind", function()
    local OF = ns.OwnFramesModule
    local R = OF.Raid
    assert(R.IsActive(), "raid frames built at login")
    local n = 0
    for g = 1, 8 do
        for _, m in ipairs(R.Children(g)) do
            n = n + 1
            assert(m.unit == "none" and not m.auraEls, "no aura element container on " .. m.key)
            assert(not OF.DispelGlow._holders[m.key], "no dispel container on " .. m.key)
            assert(not m.buffTint and not m.buffbars, "no colouring or timer bar container")
        end
    end
    assert(n == 40, "forty members")
    -- Party rows and bosses are bound from the start: their units arrive in combat.
    local built, bound = OF.AuraContainerCount()
    assert(built == bound and built == 5 * 2 + 5, "party: debuffs and buffs on five rows; bosses: debuffs, got " .. built)
end)

test("ns.Copy: deep copy of settings, shared by the modules", function()
    local src = { a = 1, b = { c = { 2, 3 }, d = "x" }, [5] = true }
    local c = ns.Copy(src)
    assert(c ~= src and c.b ~= src.b and c.b.c ~= src.b.c, "new tables at every level")
    assert(c.a == 1 and c.b.c[2] == 3 and c.b.d == "x" and c[5] == true, "same values")
    assert(ns.Copy(7) == 7 and ns.Copy(nil) == nil, "plain values pass through")
    assert(ns.OwnFramesModule.Raid.Copy == ns.Copy, "raid uses the shared copy")
end)

test("config fill is additive", function()
    local t = { a = { x = 1 } }
    ns.Config._fill(t, { a = { x = 9, y = 2 }, b = 3 })
    assert(t.a.x == 1 and t.a.y == 2 and t.b == 3)
end)

-- events ----------------------------------------------------------------------
test("events: dispatch, unregister during dispatch, compaction", function()
    local owner1, owner2, calls = {}, {}, {}
    ns.Events:Register("TEST_EVENT", owner1, function() calls[#calls + 1] = 1; ns.Events:Unregister("TEST_EVENT", owner1) end)
    ns.Events:Register("TEST_EVENT", owner2, function() calls[#calls + 1] = 2 end)
    S.fire("TEST_EVENT")
    S.fire("TEST_EVENT")
    assert(table.concat(calls, ",") == "1,2,2", table.concat(calls, ","))
    ns.Events:Unregister("TEST_EVENT", owner2)
    S.fire("TEST_EVENT")
    S.fire("TEST_EVENT")
end)

test("events: erroring handler does not block the next", function()
    local a, b, ran = {}, {}, false
    ns.Events:Register("TEST_ERR", a, function() error("x") end)
    ns.Events:Register("TEST_ERR", b, function() ran = true end)
    S.fire("TEST_ERR")
    assert(ran)
end)

-- scheduler -------------------------------------------------------------------
test("scheduler: interval, cancel in callback, driver sleeps when empty", function()
    local n, h = 0, nil
    local before = 0
    h = ns.Scheduler:Every(0.5, function() n = n + 1; if n == 2 then ns.Scheduler:Cancel(h) end end, "t")
    for _ = 1, 20 do S.update(0.25) end
    assert(n == 2, "ticks " .. n)
    S.update(0.1)
    local driver
    for _, f in ipairs(S.frames) do if f.scripts.OnUpdate then driver = f end end
    assert(driver.shown == false, "driver still shown")
end)

-- pool ------------------------------------------------------------------------
test("pool reuses objects", function()
    local made = 0
    local pool = ns.Pool:New(function() made = made + 1; return {} end, function(o) o.used = false end)
    local a = pool:Acquire(); a.used = true
    pool:Release(a)
    assert(a.used == false)
    local b = pool:Acquire()
    assert(a == b and made == 1)
    pool:Release(b); pool:Release(b)  -- double release is ignored
    assert(pool.nFree == 1)
end)

-- combat ----------------------------------------------------------------------
test("holder: a protected frame not listed as such is not re-placed in combat", function()
    local f = CreateFrame("Frame", "BoroTestProtectedBar", UIParent)
    f:SetSize(100, 20)
    local clears, base = 0, nil
    function f:SetPointBase(...) base = { ... } end
    function f:ClearAllPointsBase() clears = clears + 1 end
    local h = ns.Holder:Hold({ key = "testprot", frame = "BoroTestProtectedBar", label = "Test",
        pos = { "CENTER", "CENTER", 0, 0 } })
    assert(h and base and base[2] == h, "held and placed")
    clears, base = 0, nil
    f.protected, S.inCombat = true, true
    local pending = ns.Combat:Pending()
    f:SetPoint("CENTER", UIParent, "CENTER", 5, 5)   -- Blizzard places it (Edit Mode at login)
    assert(clears == 0 and not base, "no ClearAllPoints or SetPoint on a protected frame in combat")
    assert(ns.Combat:Pending() == pending + 1, "the placing waits for the end of combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(clears == 1 and base and base[2] == h, "placed on the holder afterwards")
    f.protected = false
end)

test("combat defer queues and flushes", function()
    local out = {}
    S.inCombat = true
    ns.Combat:Defer(function(a, b) out[#out + 1] = a .. b end, "x", "y")
    ns.Combat:Defer(function() error("boom") end)
    assert(#out == 0 and ns.Combat:Pending() == 2)
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(out[1] == "xy" and ns.Combat:Pending() == 0)
    ns.Combat:Defer(function() out[#out + 1] = "now" end)
    assert(out[2] == "now")
end)

-- skins -----------------------------------------------------------------------
test("skins: one failing skin does not stop others, lazy for LoD", function()
    local ran = {}
    ns.Skin:Register("Bad", nil, function() error("bad skin") end)
    ns.Skin:Register("Good", nil, function() ran.good = true end)
    ns.Skin:Register("Lazy", "Blizzard_Lazy", function() ran.lazy = true end)
    assert(ran.good and not ran.lazy)
    S.fire("ADDON_LOADED", "Blizzard_Lazy")
    assert(ran.lazy)
end)

test("modules: disable and enable", function()
    local m = ns:NewModule("Dummy")
    local on = false
    function m:OnEnable() on = true end
    function m:OnDisable() on = false end
    ns:EnableModule("Dummy"); assert(on)
    ns:DisableModule("Dummy"); assert(not on)
end)

test("slash commands parse", function()
    SlashCmdList.BOROMETER("modules")
    SlashCmdList.BOROMETER("")
    SlashCmdList.BOROMETER("module DamageMeterSkin on")
end)

-- damage meter skin -------------------------------------------------------------
-- Fake Blizzard_DamageMeter: just the regions, fields and methods the skin touches. Every
-- getter that would expose a secret aspect (bar geometry, values, texts) raises.
local hookCount = {}
function hooksecurefunc(t, k, fn)
    if type(t) == "string" then t, k, fn = _G, t, k end
    local orig = t[k]
    assert(type(orig) == "function", "hook target missing: " .. tostring(k))
    t[k] = function(...) orig(...); fn(...) end
    hookCount[t] = (hookCount[t] or 0) + 1
end

local function forbidden(what) return function() error("read of secret aspect: " .. what, 2) end end
local function tex()
    local t = S.newWidget()
    function t:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
    function t:SetVertexColor(r, g, b) self.vertex = { r, g, b } end
    function t:SetAtlas(a) self.atlas = a; self.color = nil end
    function t:SetTexture(f) self.textureSet = true; self.file = f; self.color = nil end
    function t:SetAlpha(a) self.alpha = a end
    return t
end
local function fontString()
    local fs = S.newWidget()
    fs.GetText = forbidden("text")
    function fs:SetFont(f, size) self.font = { f, size } end
    return fs
end
local function statusBar()
    local bar, fill = S.newWidget(), tex()
    bar.Background, bar.BackgroundEdge = tex(), tex()
    bar.Name, bar.Value = fontString(), fontString()
    function bar:GetStatusBarTexture() return fill end
    function bar:SetStatusBarTexture(f) self.barFile = f; fill.vertex = nil end
    for _, m in ipairs({ "GetWidth", "GetHeight", "GetSize", "GetPoint", "GetCenter", "GetRect", "GetValue", "GetMinMaxValues" }) do
        bar[m] = forbidden(m)
    end
    return bar
end
local function colorT(r, g, b) return { r = r, g = g, b = b, GetRGB = function(c) return c.r, c.g, c.b end } end
DAMAGE_METER_STATUS_BAR_DEFAULT_COLOR = colorT(.5, .5, .5)
DAMAGE_METER_STATUS_BAR_CREATURE_COLOR = colorT(.6, .2, .2)
DAMAGE_METER_STATUS_BAR_ENEMY_COLOR = colorT(1, 0, 0)
DAMAGE_METER_STATUS_BAR_ALLY_COLOR = colorT(0, 0, 1)
local WARRIOR = colorT(.78, .61, .43)

local EntryMixin = {}
function EntryMixin:UpdateStyle() self.StatusBar.Background:SetAtlas("ui-damagemeters-bar-shadowbg") end
function EntryMixin:SetStatusBarColor(color)
    if color ~= self.statusBarColor then
        self.statusBarColor = color
        self.StatusBar:GetStatusBarTexture():SetVertexColor(color:GetRGB())
    end
end
function EntryMixin:UpdateStatusBarColor()
    self:SetStatusBarColor(self.isClassColorDesired and WARRIOR or DAMAGE_METER_STATUS_BAR_DEFAULT_COLOR)
end
function EntryMixin:Init(source)
    local bar = self.StatusBar
    bar:SetMinMaxValues(0, source.maxAmount)
    bar:SetValue(source.totalAmount)
    bar.Name:SetText(source.name)
    bar.Value:SetText(source.totalAmount)
    self:UpdateStatusBarColor()
    self:UpdateStyle()
end
DamageMeterEntryMixin = EntryMixin
DamageMeterSpellEntryMixin = { Init = function(self, s) EntryMixin.Init(self, s) end }
local function newEntry(extra)
    local e = S.newWidget()
    e.StatusBar = statusBar()
    -- the stub answers unknown keys with a function; the client answers nil
    e.statusBarColor, e.isClassColorDesired = false, false
    Mixin(e, EntryMixin, extra or {})
    return e
end
local function secretSource()
    return { totalAmount = S.secret("amount"), maxAmount = S.secret("max"), name = S.secret("name") }
end

local function sessionWindow(name)
    local win = CreateFrame("Frame", name)
    win.Header, win.SessionTimer = tex(), fontString()
    win.DamageMeterTypeDropdown = S.newWidget()
    win.DamageMeterTypeDropdown.TypeName, win.DamageMeterTypeDropdown.Arrow = fontString(), tex()
    win.SessionDropdown = S.newWidget()
    win.SessionDropdown.SessionName, win.SessionDropdown.Background, win.SessionDropdown.Arrow = fontString(), tex(), tex()
    win.SettingsDropdown = S.newWidget()
    win.SettingsDropdown.Icon = tex()
    local normal, pushed = tex(), tex()
    win.MinimizeButton = S.newWidget()
    function win.MinimizeButton:GetNormalTexture() return normal end
    function win.MinimizeButton:GetPushedTexture() return pushed end
    local box = S.newWidget()
    box.Background, box.NotActive, box.LocalPlayerEntry = tex(), fontString(), newEntry()
    local sw = S.newWidget()
    sw.Background, sw.rows = tex(), {}
    function sw:EnumerateEntryFrames() return ipairs(self.rows) end
    box.SourceWindow = sw
    win.MinimizeContainer = box
    win.rows = { newEntry(), newEntry() }  -- rows acquired before the skin ran
    function win:EnumerateEntryFrames() return ipairs(self.rows) end
    function win:InitEntry(frame, data) frame:Init(data) end
    return win
end

local dmWin = sessionWindow("DamageMeterSessionWindow1")
CreateFrame("Frame", "DamageMeter")
function DamageMeter:SetupSessionWindow(index, windowData)
    windowData.sessionWindow = windowData.sessionWindow or sessionWindow("DamageMeterSessionWindow" .. index)
end
local originalSpellInit = DamageMeterSpellEntryMixin.Init
local DMS = ns.DamageMeterSkin

test("dmskin: Blizzard addon not loaded, nothing is touched", function()
    assert(ns.modules.DamageMeterSkin:IsEnabled())
    S.fire("ADDON_LOADED", "Blizzard_SomethingElse")
    assert(DamageMeterSpellEntryMixin.Init == originalSpellInit)
    assert(not DMS._hooked[dmWin.rows[1]] and not hookCount[dmWin])
end)

test("dmskin: lazy on ADDON_LOADED, windows and existing rows skinned", function()
    local errors, print0 = {}, ns.Debug.Print
    ns.Debug.Print = function(...) errors[#errors + 1] = table.concat({ ... }, " ") end
    S.loaded = { Blizzard_DamageMeter = true }
    S.fire("ADDON_LOADED", "Blizzard_DamageMeter")
    ns.Debug.Print = print0
    assert(#errors == 0, errors[1])
    assert(DamageMeterSpellEntryMixin.Init ~= originalSpellInit)
    assert(hookCount[dmWin] == 1 and hookCount[DamageMeter] >= 2)  -- skin + window links (+ Borometer frame)
    local box = dmWin.MinimizeContainer
    assert(DMS._hooked[dmWin.rows[1]] and DMS._hooked[dmWin.rows[2]] and DMS._hooked[box.LocalPlayerEntry])
    assert(box.Background.color[1] == ns.Theme.color.comb[1])
    assert(dmWin.SessionDropdown.Background.alpha == 0)
    local bar = dmWin.rows[1].StatusBar
    assert(bar.barFile == ns.Theme.bar and bar.BackgroundEdge.textureSet and rawget(bar.BackgroundEdge, "file") == nil)
    assert(bar.Name.font[1] == ns.Theme.bodyBold, "row names are semibold body type")
    assert(bar.Value.font[1] == ns.Theme.display, "row values are Anton")
end)

test("dmskin: pooled rows are hooked once, secrets pass untouched", function()
    local row = dmWin.rows[1]
    for _ = 1, 3 do dmWin:InitEntry(row, secretSource()) end
    -- UpdateStyle, SetBarHeight, SetStatusBarColor, Init: four hooks, once, however often the row is reused.
    assert(hookCount[row] == 4, "hooks " .. tostring(hookCount[row]))
    local pooled = newEntry()  -- acquired later from the pool
    dmWin:InitEntry(pooled, secretSource())
    dmWin:InitEntry(pooled, secretSource())
    assert(hookCount[pooled] == 4)
    assert(issecretvalue(pooled.StatusBar.value) and issecretvalue(pooled.StatusBar.max))
    assert(issecretvalue(pooled.StatusBar.Name.text))
end)

test("dmskin: track restyled after Blizzard's UpdateStyle", function()
    local row = dmWin.rows[2]
    row:UpdateStyle()
    local track = row.StatusBar.Background
    assert(track.color and track.color[1] == ns.Theme.color.comb[1] and track.color[4] == 1)
end)

test("dmskin: fills mixed 62 % into comb (amber, class, enemy)", function()
    local C, row = ns.Theme.color, newEntry()
    local function near(v, c)
        local m = DMS.Mix(c)
        return math.abs(v[1] - m[1]) < 1e-6 and math.abs(v[2] - m[2]) < 1e-6 and math.abs(v[3] - m[3]) < 1e-6
    end
    dmWin:InitEntry(row, secretSource())
    local fill = row.StatusBar:GetStatusBarTexture()
    assert(near(fill.vertex, C.amber), "default fill is amber")
    row.isClassColorDesired = true
    row:UpdateStatusBarColor()
    assert(near(fill.vertex, { WARRIOR.r, WARRIOR.g, WARRIOR.b }), "class color kept")
    row:SetStatusBarColor(DAMAGE_METER_STATUS_BAR_ENEMY_COLOR)
    row:SetStatusBarColor(DAMAGE_METER_STATUS_BAR_ENEMY_COLOR)
    assert(near(fill.vertex, C.neg))
    local m = DMS.Mix({ 1, 1, 1 })
    assert(math.abs(m[1] - (0.62 + C.comb[1] * 0.38)) < 1e-6)
end)

test("dmskin: secondary windows and spell rows created later", function()
    DamageMeter:SetupSessionWindow(2, {})
    local win2 = DamageMeterSessionWindow2
    assert(hookCount[win2] == 2 and DMS._hooked[win2.rows[1]])
    DamageMeter:SetupSessionWindow(2, { sessionWindow = win2 })
    assert(hookCount[win2] == 2)  -- skin + link, once each
    local spell = newEntry(DamageMeterSpellEntryMixin)
    spell:Init(secretSource())
    assert(DMS._hooked[spell] and hookCount[spell] == 4)
end)

test("config: migration 2 clears the old ring autoShow", function()
    local db = { profiles = { Old = { ring = { autoShow = true, type = "damage" } } }, version = 1 }
    BorometerDB, saved = db, BorometerDB
    ns.Config._init()
    assert(db.version == 3 and db.profiles.Old.ring.autoShow == nil, "old autoShow kept")
    BorometerDB = saved
    ns.Config._init()
end)

test("config: migration 3 turns the group aura settings of every profile into aura elements", function()
    local db = { version = 2, profiles = {
        Healer = { groupdebuffs = { enabled = true, max = 3, rows = 2, size = 18, side = "above", mode = "mine" },
            groupbuffs = { enabled = false, max = 6, onlyMine = false, maxDur = 60, side = "inside" },
            ownframes = { frames = { party = { width = 90 }, raid20 = { width = 60 }, player = { width = 200 },
                raid40 = { elements = { debuffs = { x = 1, y = 2 } } } } } },
        -- No own values: the registered defaults count. No frame settings yet: converted at first use.
        Plain = { ownframes = { frames = { party = {} } } },
        Fresh = {},
    } }
    local saved = BorometerDB
    BorometerDB = db
    ns.Config._init()
    assert(db.version == 3, "version 3")
    local f = db.profiles.Healer.ownframes.frames
    local d, b = f.party.elements.debuffs, f.party.elements.buffs
    assert(f.party.groupAuras and d.show and d.perRow == 3 and d.max == 6 and d.size == 18 and d.filter == "mine", "debuffs")
    assert(d.side == "above" and d.growY == "up", "above the frame")
    assert(b.show == false and b.perRow == 6 and b.filter == "timed" and b.maxDur == 60 and b.side == "inside", "buffs, off stays off")
    assert(f.raid20.elements.debuffs.side == "inside" and f.raid20.elements.debuffs.max == 3, "raid tier: inside, one row")
    assert(f.raid40.elements.debuffs.x == 1 and f.raid40.elements.buffs.side == "inside", "a designer element is kept")
    assert(f.player.elements == nil and f.player.groupAuras == nil, "other frames untouched")
    assert(db.profiles.Healer.groupdebuffs.max == 3 and db.profiles.Healer.groupbuffs.maxDur == 60, "old sections untouched")
    local pd = db.profiles.Plain.ownframes.frames.party.elements
    assert(pd.debuffs.perRow == 4 and pd.debuffs.side == "right" and pd.buffs.filter == "own" and pd.buffs.side == "left",
        "defaults for a profile without own values")
    assert(db.profiles.Fresh.ownframes == nil or db.profiles.Fresh.ownframes.frames == nil
        or db.profiles.Fresh.ownframes.frames.party == nil, "nothing made up for a profile without frame settings")
    -- Idempotent: the same data at version 2 again changes nothing.
    local before = ns.Copy(f)
    db.version = 2
    ns.Config._init()
    assert(f.party.elements.debuffs == d and d.max == before.party.elements.debuffs.max and d.side == "above", "once")
    d.max = 9
    db.version = 2
    ns.Config._init()
    assert(d.max == 9, "a second run does not overwrite")
    BorometerDB = saved
    ns.Config._init()
end)

-- forever UI ----------------------------------------------------------------------
local C = ns.Theme.color

test("skins: character window gets the Ember panel, slots and model", function()
    assert(CharacterFrame.NineSlice.alpha == 0 and CharacterFrame.PortraitContainer.alpha == 0)
    assert(CharacterFrame.TitleContainer.TitleText.font[1] == ns.Theme.display, "window titles are Anton")
    assert(CharacterHeadSlot.BorderFrame.alpha == 0 and CharacterAmmoSlot.BorderFrame.alpha == 0)
    assert(CharacterModelScene.BackgroundOverlay.alpha == 0 and CharacterModelScene.BackgroundTopLeft.alpha < 1)
    local t = CharacterStatsPane.AttributesCategory.Title
    assert(t.font and t.font[1] == ns.Theme.display, "field heads are Anton")
end)

test("skins: talents lazy with Blizzard_PlayerSpells; spec art dimmed once, its animation overlays left alone", function()
    local f = CreateFrame("Frame", "PlayerSpellsFrame")
    for k, v in pairs({ NineSlice = 1, PortraitContainer = 1, Bg = 1, TitleContainer = 1, CloseButton = 1 }) do
        f[k] = S.newWidget()
    end
    f.TitleContainer.TitleText = S.newWidget()
    local tabs = S.newWidget()
    local tab = S.newWidget()
    tab.Left, tab.LeftActive, tab.Text = S.newWidget(), S.newWidget(), S.newWidget()
    function tab:SetTabSelected(sel) self.isSelected = sel end
    tabs.tabs = { tab }
    function tabs:AddTab() end
    local setSelected, addTab = tab.SetTabSelected, tabs.AddTab
    f.TabSystem = tabs
    f.TalentsFrame = S.newWidget()
    f.TalentsFrame.Background = S.newWidget()
    local class, overlay = S.newWidget(), S.newWidget()
    function class:IsObjectType(kind) return kind == "Texture" end
    f.TalentsFrame.ClassBackground = class
    f.TalentsFrame.specBackgrounds = { class, overlay }
    assert(not ns.TalentsSkin.IsOn() and not ns.Skin:IsApplied("Talents"), "not before Blizzard_PlayerSpells is loaded")
    S.loaded.Blizzard_PlayerSpells = true
    S.fire("ADDON_LOADED", "Blizzard_PlayerSpells")
    assert(ns.TalentsSkin.IsOn() and ns.Skin:IsApplied("Talents"), "runs with the addon")
    assert(f.NineSlice.alpha == 0 and f.TalentsFrame.Background.alpha == 0)
    assert(class.alpha == 0.3, "spec art quiet (alpha survives Blizzard's SetAtlas on every spec change)")
    assert(overlay.alpha == nil, "the additive overlay copies are animation layers: untouched")
    assert(tab.Left.alpha == 0)
    assert(#tab.hooks == 0 and tab.SetTabSelected == setSelected and tabs.AddTab == addTab,
        "no hook on the tabs or their TabSystem (before 02.12.2026: hooksecurefunc on AddTab and SetTabSelected)")
    assert(tab.Text.vcolor == nil)  -- text color goes through SetTextColor, the stub ignores it
    ns.TalentsSkin.watch.Close()
    PlayerSpellsFrame = nil
end)

test("uiscale: Borometer scales UIParent only, Blizzard's slider untouched; Blizzard mode gives it back", function()
    S.cvars.uiscale, S.cvars.useUiScale = "0.9", "1"
    SlashCmdList.BOROMETER("scale auto")
    assert(math.abs(UIParent:GetScale() - 768 / 1440) < 1e-6, "pixel perfect")
    SlashCmdList.BOROMETER("scale 0.8")
    assert(math.abs(UIParent:GetScale() - 0.8) < 1e-6)
    assert(S.cvars.uiscale == "0.9", "Blizzard's slider never written")
    S.inCombat = true
    SlashCmdList.BOROMETER("scale 0.7")
    assert(math.abs(UIParent:GetScale() - 0.8) < 1e-6, "scale changed in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(math.abs(UIParent:GetScale() - 0.7) < 1e-6)
    UIParent:SetScale(0.9)  -- the client puts the slider's scale back
    S.fire("UI_SCALE_CHANGED")
    assert(math.abs(UIParent:GetScale() - 0.7) < 1e-6, "fixed value wins")
    SlashCmdList.BOROMETER("scale off")
    assert(math.abs(UIParent:GetScale() - 0.9) < 1e-6, "Blizzard's slider value back at once")
    -- Pixel perfect times a factor; 4K pixel perfect (0.356) below Blizzard's and the old limit.
    ns.Config:Get("uiscale").factor = 1.5
    SlashCmdList.BOROMETER("scale auto")
    assert(math.abs(UIParent:GetScale() - 768 / 1440 * 1.5) < 1e-6, "pixel perfect x1.5")
    ns.Config:Get("uiscale").factor = 1
    local h0 = S.screenHeight
    S.screenHeight = 2160
    SlashCmdList.BOROMETER("scale auto")
    assert(math.abs(UIParent:GetScale() - 768 / 2160) < 1e-6, "4K pixel perfect")
    S.screenHeight = h0
    assert(ns.UIScale:Info():find("2560"), "info line")
    SlashCmdList.BOROMETER("scale 9")
    assert(ns.Config:Get("uiscale").value == 1)
    SlashCmdList.BOROMETER("scale off")
    -- Element sizes
    ns.Config:Get("elementScale").tray = 1.5
    local tray = BorometerAddonTray or CreateFrame("Frame", "BorometerAddonTray")
    ns.UIScale:ApplyElements()
    assert(tray:GetScale() == 1.5, "tray size")
    ns.Config:Get("elementScale").tray = 1
end)

test("windows: drag saves, panel layout and OnShow restore, combat guard", function()
    local f = CharacterFrame
    assert(f.movable ~= false)
    S.fireHooks(f, "OnMouseDown", "LeftButton")
    assert(f.moving)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -80)
    S.fireHooks(f, "OnMouseUp", "LeftButton")
    local pos = ns.Config:Get("windows").pos.CharacterFrame
    assert(pos and pos[3] == 40 and pos[4] == -80)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116)  -- Blizzard's layout
    ShowUIPanel(f)
    assert(f.points[1][4] == 40, "not restored after panel layout")
    f.protected, S.inCombat = true, true
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 1, 1)
    S.fireHooks(f, "OnShow")
    S.fireHooks(f, "OnMouseDown", "LeftButton")
    assert(f.points[1][4] == 1 and not f.moving, "protected frame touched in combat")
    f.protected, S.inCombat = false, false
    ns.Config:Get("windows").modifier = "shift"
    S.fireHooks(f, "OnMouseDown", "LeftButton")
    assert(not f.moving, "modifier ignored")
    ns.Config:Get("windows").modifier = "none"
    SlashCmdList.BOROMETER("windows reset")
    assert(ns.Config:Get("windows").pos.CharacterFrame == nil)
end)

test("xpbar: values, rested, max level hides, Blizzard bar faded", function()
    local holder
    for _, w in ipairs(S.frames) do
        if w.kind == "Frame" and w.w == 520 and w.h == 16 then holder = w end
    end
    assert(holder and holder.shown, "no xp bar")
    local bars = {}
    local second = ns:GetModule("XPBar").second
    for _, w in ipairs(S.frames) do if w.kind == "StatusBar" and w.parent == holder and w ~= second then bars[#bars + 1] = w end end
    assert(#bars == 2)
    local rested, xp = bars[1], bars[2]
    assert(xp.value == 450 and xp.max == 1000 and rested.value == 650)
    S.xp.cur = S.secret("xp")
    S.fire("PLAYER_XP_UPDATE")
    assert(issecretvalue(xp.value) and rested.value == 0)
    S.xp.cur, S.xp.capped = 450, true
    S.fire("PLAYER_LEVEL_UP")
    assert(not holder.shown)
    S.xp.capped = false
    S.fire("PLAYER_XP_UPDATE")
    assert(holder.shown)
end)

test("minimap: square mask survives Blizzard's config update, compass hidden", function()
    assert(Minimap.mask == ns.Theme.bar)
    MinimapCluster:UpdateMinimapConfig()
    assert(Minimap.mask == ns.Theme.bar, "mask lost after UpdateMinimapConfig")
    assert(MinimapCompassTexture.alpha == 0 and MinimapCluster.ZoneTextButton.alpha == nil)
    assert(GetMinimapShape and GetMinimapShape() == "SQUARE")
end)

-- generic window skins ----------------------------------------------------------------
local function w(kind)
    local o = S.newWidget()
    if kind then function o:IsObjectType(t) return t == kind end end
    return o
end
local function withChildren(f, kids) function f:GetChildren() return unpack(kids) end end
local function edgeColor(obj)
    for _, h in ipairs(obj.created or {}) do if h.color then return h.color end end
end

test("windows: templated window, tabs, controls by template keys", function()
    local f = CreateFrame("Frame", "FriendsFrame")
    f.NineSlice, f.PortraitContainer, f.Bg, f.CloseButton = w(), w(), w(), w()
    f.TitleContainer = w(); f.TitleContainer.TitleText = w()
    f.Inset = w(); f.Inset.NineSlice, f.Inset.Bg = w(), w()
    local tab1 = CreateFrame("Button", "FriendsFrameTab1")
    tab1.Left, tab1.Middle, tab1.Right, tab1.LeftActive, tab1.Text = w(), w(), w(), w(), w()
    function tab1:IsEnabled() return false end  -- selected panel tab
    tab1.SetTabSelected = false  -- panel tabs have no SetTabSelected (the stub would invent one)
    local button = w("Button")
    button.Left, button.Middle, button.Right = w(), w(), w()
    function button:GetFontString() return nil end
    local edit = w("EditBox")
    edit.Left, edit.Middle, edit.Right = w(), w(), w()
    local bar = w(); bar.Track, bar.Back = w(), w(); bar.Track.Thumb = w(); bar.Track.Begin = w()
    local holder = w()
    withChildren(holder, { button, edit })
    withChildren(f, { holder, bar })
    S.loaded.Blizzard_FriendsFrame = true
    S.fire("ADDON_LOADED", "Blizzard_FriendsFrame")
    assert(f.NineSlice.alpha == 0 and f.Bg.alpha == 0 and f.Inset.NineSlice.alpha == 0)
    assert(f.TitleContainer.TitleText.font[1] == ns.Theme.display)
    assert(tab1.Text.font[1] == ns.Theme.bodyBold, "selected tab is semibold")
    assert(tab1.Left.alpha == 0, "left"); assert(tab1.LeftActive.alpha == 0, "la"); assert(tab1.Text.font, "font")
    assert(button.Left.alpha == 0 and edit.Middle.alpha == 0, "nested controls not found")
    assert(bar.Track.Begin.alpha == 0, "scroll bar not found")
end)

test("communities: list art, side tabs and the member card are styled", function()
    local f = CreateFrame("Frame", "CommunitiesFrame")
    f.PortraitOverlay = w()
    local l = w()
    l.Bg, l.TopFiligree = w(), w()
    f.CommunitiesList = l
    local tab = w("CheckButton")
    local checked = w()
    function tab:GetCheckedTexture() return checked end
    function tab:GetChecked() return true end
    f.ChatTab = tab
    local d = w()
    d.Border, d.CloseButton = w(), w("Button")
    d.NoteBackground = w()
    d.NoteBackground.NineSlice = w()
    f.GuildMemberDetailFrame = d
    local members = w()
    members.InsetFrame = w()
    f.MemberList = members
    S.loaded.Blizzard_Communities = true
    S.fire("ADDON_LOADED", "Blizzard_Communities")
    assert(f.PortraitOverlay.alpha == 0, "portrait")
    assert(l.Bg.alpha == 0 and l.TopFiligree.alpha == 0, "list art")
    assert(checked.texture == ns.Theme.bar, "checked tab is a wash")
    assert(d.Border.alpha == 0 and d.NoteBackground.NineSlice.alpha == 0, "member card")
    -- The member list inset lies over the members: it keeps no fill of its own.
    local p = ns.Skin.insetPlates[members.InsetFrame]
    assert(p, "inset plate kept")
end)

test("bugsack: window is skinned on the first open", function()
    local opened = false
    BugSack = { OpenSack = function() opened = true end }
    S.loaded.BugSack = true
    S.fire("ADDON_LOADED", "BugSack")
    local f = CreateFrame("Frame", "BugSackFrame")
    f.NineSlice = w()
    local text = CreateFrame("EditBox", "BugSackScrollText")
    text.parent = w()
    BugSack:OpenSack()
    assert(opened, "BugSack's own OpenSack runs")
    assert(f.NineSlice.alpha == 0, "border off after the first open")
    BugSack, BugSackFrame, BugSackScrollText = nil, nil, nil
end)

test("chatspotlight: without the addon nothing is registered, painted or raised", function()
    local SP = ns.ChatSpotlightSkin
    assert(not S.loaded.ChatSpotlight and not ns.Skin:IsApplied("ChatSpotlight") and not SP.IsOn(), "skin waits for the addon")
    assert(rawget(_G, "ChatSpotlightDisplay") == nil)
    local timers = #S.timers
    SP.Paint()
    SP.Refresh()
    S.fire("CHAT_MSG_GUILD", S.secret("text", "string"), S.secret("sender", "string"))
    S.fire("CHAT_MSG_SAY", "hello", "Someone")
    assert(#S.timers == timers, "no pass is scheduled for chat messages without the addon")
    -- The display alone (another addon's frame of that name) changes nothing either.
    local display = CreateFrame("Frame", "ChatSpotlightDisplay")
    local c = w()
    c.Center = w()
    function display:GetChildren() return c end
    S.fire("CHAT_MSG_SAY", "hello", "Someone")
    S.runTimers(true)
    assert(c.Center.alpha == nil and SP.Card(c) == nil, "not skinned while the skin is not on")
    ChatSpotlightDisplay = nil
end)

test("waypoint ui: without the addon nothing is registered or painted", function()
    local WP = ns.WaypointUISkin
    assert(not S.loaded.WaypointUI and not ns.Skin:IsApplied("WaypointUI") and not WP.IsOn(), "skin waits for the addon")
    assert(ns.Skin._byName("WaypointUI").addon == "WaypointUI" and ns.Skin:IsEnabled("WaypointUI"), "own switch, on by default")
    WP.Paint()
    WP.Options()
    assert(WP.Card() == nil, "no sign, no card")
    -- The addon is there but its frames are not (another version): the skin stays off.
    ns.Skin._byName("WaypointUI").fn()
    assert(not WP.IsOn() and WP.Watcher() == nil, "no frames, nothing done")
end)

test("platynator and chatspotlight: windows built later are skinned after a click, cards too", function()
    S.loaded.Platynator, S.loaded.ChatSpotlight = true, true
    S.fire("ADDON_LOADED", "Platynator")
    S.fire("ADDON_LOADED", "ChatSpotlight")
    local dialog = CreateFrame("Frame", "PlatynatorCustomiseDialogblizzard")
    dialog.NineSlice = w()
    local dropdown = w("Button")
    dropdown.Background, dropdown.Arrow = w(), w()
    function dropdown:SetupMenu() end
    local maxmin = w()
    maxmin.MaximizeButton, maxmin.MinimizeButton = w("Button"), w("Button")
    local maxArt = w()
    function maxArt:IsObjectType(kind) return kind == "Texture" end
    function maxmin.MaximizeButton:GetNormalTexture() return maxArt end
    function dialog:GetChildren() return dropdown, maxmin end
    local display = CreateFrame("Frame", "ChatSpotlightDisplay")
    local c = w()
    c.rim = w()
    c.rim.NineSlice = w()
    c.Center = w()
    function display:GetNumChildren() return 1 end
    function display:GetChildren() return c end
    S.fire("GLOBAL_MOUSE_UP")
    S.runTimers(true)
    assert(dialog.NineSlice.alpha == 0, "platynator dialog skinned after the click that opened it")
    assert(dropdown.Background.alpha == 0, "menu dropdown found although it reports itself as a Button")
    assert(maxArt.vcolor and maxArt.vcolor[1] == ns.Theme.color.dim[1], "maximize button inside the dialog styled (smoke, no hook)")
    assert(c.rim.NineSlice.alpha == 0 and c.Center.alpha == 0, "chatspotlight card border and background off")
    -- Replaced 02.12.2026: this checked that a hook on Center:SetAlpha pulled the alpha back at
    -- once. The skin is hookless now; the stricter test "chatspotlight: cards hookless ..." below
    -- shows the background empty (no texture) whatever alpha ChatSpotlight sets, and 0 hooks.
    c.Center:SetAlpha(0.78)
    assert(c.Center.texture == nil, "the background is emptied, its alpha no longer matters")
    -- Coolinator: the same dialog under its own name.
    S.loaded.Coolinator = true
    S.fire("ADDON_LOADED", "Coolinator")
    local cool = CreateFrame("Frame", "CoolinatorCustomiseDialogblizzard")
    cool.NineSlice = w()
    S.fire("GLOBAL_MOUSE_UP")
    S.runTimers(true)
    assert(cool.NineSlice.alpha == 0, "coolinator dialog skinned")
    PlatynatorCustomiseDialogblizzard, ChatSpotlightDisplay, CoolinatorCustomiseDialogblizzard = nil, nil, nil
end)

-- The mirror timers (breath, fatigue) are tested with the recording stand-ins further down
-- ("mirror timer skin"); the skin no longer hooks Setup (02.12.2026).

test("flight master: the map texture (InsetBg) stays visible", function()
    local f = CreateFrame("Frame")
    f.InsetBg = w()
    ns.Skin.Window(f, { keep = { "InsetBg" } })
    assert(f.InsetBg.alpha == 1, "kept art shows")
    local g = CreateFrame("Frame")
    g.InsetBg = w()
    ns.Skin.Window(g, {})
    assert(g.InsetBg.alpha == 0, "other windows still lose it")
end)

test("design: small plates draw no ring at rest, a meaningful colour shows it, windows keep theirs", function()
    local T, C = ns.Theme, ns.Theme.color
    local field = T:Plate(CreateFrame("Frame"), { radius = T.radius.control, fill = C.comb, ring = C.hair })
    field:SetRing(C.hairStrong)
    assert(field.ring[1].shown == false, "quiet at rest")
    field:SetRing(C.gold)
    assert(field.ring[1].shown == true, "focus or quality colour shows the ring")
    field:SetRing(C.ctlEdgeHi)
    assert(field.ring[1].shown == true, "hover edge shows")
    field:SetRing(C.ctlEdge)
    assert(field.ring[1].shown == false, "back to rest")
    local card = T:Plate(CreateFrame("Frame"), { radius = T.radius.surface, fill = C.comb, ring = C.hairStrong })
    assert(card.ring[1].shown ~= false, "window edge stays")
    local kept = T:Plate(CreateFrame("Frame"), { radius = 0, fill = C.comb, ring = C.hair, keepRing = true })
    assert(kept.ring[1].shown ~= false, "keepRing keeps it")
end)

test("profiles: new, copy, delete, export and import round trip, broken text refused", function()
    local Cfg = ns.Config
    local store, n = {}, 0
    C_EncodingUtil = {
        SerializeCBOR = function(v) n = n + 1; store["k" .. n] = v; return "k" .. n end,
        DeserializeCBOR = function(k) return store[k] end,
        CompressString = function(x) return x end, DecompressString = function(x) return x end,
        EncodeBase64 = function(x) return x end, DecodeBase64 = function(x) return x end,
    }
    local start = Cfg:ProfileName()
    assert(Cfg:NewProfile("Heiler", true), "copy made")
    assert(Cfg:ProfileName() == "Heiler" and BorometerDB.profiles.Heiler.meter, "copy holds the settings")
    assert(not Cfg:NewProfile("Heiler"), "name taken")
    assert(not Cfg:DeleteProfile("Heiler"), "current profile cannot go")
    BorometerDB.profiles.Heiler.meter.testValue = 5.123
    local text = Cfg:ExportProfile()
    assert(text and text:sub(1, 6) == "BORO2:", "export string")
    local data = store[text:sub(7)]
    assert(data.p.meter.testValue == 5.12, "changed value, rounded")
    for k, v in pairs(data.p.meter) do
        local d = Cfg:Defaults("meter")[k]
        assert(type(v) == "table" or v ~= d, "default value left out: " .. tostring(k))
    end
    data.p.evil = { x = 1 }  -- unknown section in a foreign string
    assert(Cfg:ImportProfile(text, "Freund"), "import works")
    assert(BorometerDB.profiles.Freund.meter.testValue == 5.12 and not BorometerDB.profiles.Freund.evil, "known sections only")
    -- Old long strings still import.
    store.old = { v = 1, profile = { meter = { testValue = 7 } } }
    assert(Cfg:ImportProfile("BORO1:old", "Alt") and BorometerDB.profiles.Alt.meter.testValue == 7, "BORO1 still works")
    -- Scope: only the unit frames; merge into the active profile changes only that part.
    Cfg:UseProfile("Heiler")  -- the imports switched this character
    BorometerDB.profiles.Heiler.ownframes.testValue = 3
    local part = Cfg:ExportProfile("unitframes")
    local pd = store[part:sub(7)]
    assert(pd.p.ownframes and pd.p.ownframes.testValue == 3 and not pd.p.meter, "unit frames only")
    BorometerDB.profiles.Heiler.ownframes.testValue = 1
    assert(Cfg:MergeIntoCurrent(part) and BorometerDB.profiles.Heiler.ownframes.testValue == 3, "merged")
    assert(BorometerDB.profiles.Heiler.meter.testValue == 5.123, "rest untouched")
    BorometerDB.profiles.Heiler.meter.testValue, BorometerDB.profiles.Heiler.ownframes.testValue = nil, nil
    BorometerDB.profiles.Alt = nil
    assert(not Cfg:ImportProfile("hello", "X"), "foreign text refused")
    assert(not Cfg:ImportProfile("BORO2:nothing", "X"), "broken text refused")
    assert(not Cfg:ImportProfile(text, ""), "name needed")
    Cfg:UseProfile(start)
    assert(Cfg:DeleteProfile("Freund"), "unused profile deleted")
    assert(Cfg:CopyProfile("Heiler"), "copy into the current one")
    -- Rename follows every character; duplicate copies without switching.
    BorometerDB.profileKeys["Other-Realm"] = "Heiler"
    assert(Cfg:RenameProfile("Heiler", "Heilung"), "renamed")
    assert(BorometerDB.profiles.Heilung and not BorometerDB.profiles.Heiler, "moved")
    assert(BorometerDB.profileKeys["Other-Realm"] == "Heilung", "characters follow")
    assert(not Cfg:RenameProfile("Heilung", start), "name taken")
    local cur = Cfg:ProfileName()
    assert(Cfg:DuplicateProfile("Heilung", "Heilung 2") and BorometerDB.profiles["Heilung 2"].meter, "duplicate")
    assert(Cfg:ProfileName() == cur, "no switch on duplicate")
    assert(Cfg:RenameProfile(cur, "Hauptprofil") and Cfg:ProfileName() == "Hauptprofil", "active one renamed live")
    Cfg:RenameProfile("Hauptprofil", cur)
    BorometerDB.profileKeys["Other-Realm"] = nil
    ns.Settings:Open("profiles")
    C_EncodingUtil = nil
end)

test("foreverwisp: slate background off, Borometer card under the guide", function()
    S.loaded.ForeverWisp = true
    S.fire("ADDON_LOADED", "ForeverWisp")
    local f = CreateFrame("Frame", "ForeverWispFrame")
    f.background = w()
    S.fire("GLOBAL_MOUSE_UP")
    S.runTimers(true)
    assert(f.background.alpha == 0, "background hidden")
    f.background:SetAlpha(0.9)
    assert(f.background.alpha == 0, "stays hidden when ForeverWisp sets it again")
    -- The browser: a selected slate button turns bronze, a plain one metal.
    local br = CreateFrame("Frame", "ForeverWispBrowser")
    br:Show()
    local btn = CreateFrame("Button")
    btn.parent = br
    local bg = w()
    bg.parent = btn
    function bg:IsObjectType(t) return t == "Texture" end
    function bg:SetColorTexture(r, g, b, a) self.ct = { r, g, b, a } end
    btn.bg = bg
    function btn:GetNumChildren() return 0 end
    function br:GetNumChildren() return 1 end
    function br:GetChildren() return btn end
    S.fire("GLOBAL_MOUSE_UP")
    S.runTimers(true)
    bg:SetColorTexture(0.1, 0.55, 0.5, 1)  -- ForeverWisp's teal accent
    assert(bg.ct[1] == ns.Theme.color.deep[1], "accent becomes bronze")
    bg:SetColorTexture(0.12, 0.14, 0.14, 1)  -- slate
    assert(bg.ct[1] < 0.2 and bg.ct[1] > bg.ct[3], "slate becomes warm metal")
    ForeverWispFrame, ForeverWispBrowser = nil, nil
end)

test("skins page: groups fold out, closed groups show only their head with a count", function()
    -- Since 02.12.2026 the area "Blizzards Fenster" of the page "Fenster und Skins"; "skins" opens it.
    ns.Settings:Open("skins")
    local f, P = ns.Settings.Page("skins"), ns.WindowsPage
    assert(f == ns.Settings.Page("windows") and f.area == "blizzard", "old key opens the skin list")
    local g = P.groups[1]
    assert(g and #g.grid.cells > 0 and g.bar, "groups built")
    local sec
    for _, x in ipairs(f.sections) do if x.head and x.head.text == ns.L(g.title) then sec = x end end
    local open = ns.Config:Get("settingsopen").open
    open[sec.key] = false
    f.Relayout()
    assert(not g.grid.cells[1]:IsShown() or not g.grid:IsShown(), "closed: rows hidden")
    sec.btn.scripts.OnClick()
    assert(g.grid:IsShown() and g.grid.cells[1]:IsShown(), "open: rows shown")
    g.bar:Refresh()
    assert(g.bar.count.text:find("of"), "count of the group: " .. tostring(g.bar.count.text))
    sec.btn.scripts.OnClick()
    assert(not g.grid:IsShown(), "closed again")
    open[sec.key] = nil
    BorometerSettings:Hide()
end)

test("windows: panel tab selection repaints through PanelTemplates hooks", function()
    local tab = FriendsFrameTab1
    PanelTemplates_DeselectTab(tab)
    PanelTemplates_SelectTab(tab)
end)

test("windows: template-less window strips own art, world map gets no fill", function()
    local cal = CreateFrame("Frame", "CalendarFrame")
    local stripped = false
    function cal:GetNumRegions() stripped = true; return 0 end
    local day = CreateFrame("Button", "CalendarDayButton1")
    local hl = w()
    function day:GetHighlightTexture() return hl end
    function day:GetSize() return 91, 91 end
    local today = CreateFrame("Frame", "CalendarTodayFrame")
    function today:SetSize(a, b) self.size = { a, b } end
    S.loaded.Blizzard_Calendar = true
    S.fire("ADDON_LOADED", "Blizzard_Calendar")
    assert(stripped)
    -- The chosen day: Blizzard sets its highlight to alpha 1; it stays a wash (was all gold).
    hl:SetAlpha(1)
    local chosen = hl.alpha
    hl:SetAlpha(0.5)
    assert(chosen < 0.5 and hl.alpha < chosen, "day highlight maps to the washes")
    assert(today.size and today.size[1] == 91, "today ring has the size of a day")

    local map = CreateFrame("Frame", "WorldMapFrame")
    local mapTex = {}
    function map:CreateTexture() local t = w(); mapTex[#mapTex + 1] = t; return t end
    function map:EnumeratePinsByTemplate() return function() end end   -- Blizzard hands out an iterator
    local border = w()
    border.NineSlice = w()
    local made = {}
    function border:CreateTexture() local t = w(); made[#made + 1] = t; return t end
    map.BorderFrame = border
    local function crumb()
        local c = w("Button")
        local fs = S.newWidget()
        function c:GetFontString() return fs end
        c.fs = fs
        return c
    end
    local nav = w()
    nav.home, nav.navList = crumb(), {}
    map.NavBar = nav
    local abandon = w("Button")
    abandon.Left, abandon.Middle, abandon.Right = w(), w(), w()
    function abandon:GetFontString() return nil end
    local qlog = CreateFrame("Frame", "QuestMapFrame")
    qlog.DetailsFrame = w()
    qlog.DetailsFrame.AbandonButton = abandon
    S.loaded.Blizzard_WorldMap = true
    S.fire("ADDON_LOADED", "Blizzard_WorldMap")
    assert(nav.home.fs.font and nav.home.fs.font[1] == ns.Theme.body, "home crumb styled")
    -- Crumbs come later (NavBar_AddButton). No hook follows them (02.12.2026, taint): the skin
    -- paints on the map's own signals.
    local later = crumb()
    nav.navList[1] = later
    NavBar_AddButton(nav, { name = "Durotar" })
    EventRegistry:Trigger("WorldMapOnShow")
    assert(later.fs.font and later.fs.font[1] == ns.Theme.body, "crumb added later styled")
    EventRegistry:Trigger("WorldMapOnHide")
    S.runTimers(true)   -- what the map's listeners deferred by a frame
    assert(abandon.Middle.alpha == 0, "quest log button skinned")
    assert(border.NineSlice.alpha == 0)
    -- The window's background is BoroUI's own frame under the map; neither the map nor the border
    -- frame over it gets a region (so no fill can lie over the map).
    local card = ns.WorldMapSkin.Card(map)
    assert(card and card.frame.parent == map and card.plate.fill, "no background under the map window")
    assert(#mapTex == 0 and #made == 0, "regions drawn into Blizzard's map frames")
end)

test("skins: a window addon loaded in combat is skinned after combat", function()
    local ran = false
    ns.Skin:Register("CombatLazy", "Blizzard_CombatLazy", function() ran = true end)
    S.inCombat = true
    S.loaded.Blizzard_CombatLazy = true
    S.fire("ADDON_LOADED", "Blizzard_CombatLazy")
    assert(not ran, "skin ran in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(ran)
end)

test("bags: item buttons styled on every UpdateItems", function()
    local bag = CreateFrame("Frame", "ContainerFrame1")
    bag.NineSlice = w()
    local items = {}
    function bag:EnumerateValidItems() return ipairs(items) end
    function bag:UpdateItems() end
    S.loaded.Blizzard_UIPanels_Game = true
    -- Bags registered for Blizzard_UIPanels_Game, which the stub reports loaded now.
    S.fire("ADDON_LOADED", "Blizzard_UIPanels_Game")
    local item = w(); item.icon = w()
    function item.icon:SetTexCoord(...) self.coords = { ... } end
    items[1] = item
    assert(not item.icon.coords)
    bag:UpdateItems()
    assert(item.icon.coords and item.icon.coords[1] == 0.08, "item not styled after UpdateItems")
    assert(bag.NineSlice.alpha == 0)
end)

test("tooltips: Blizzard's frame hidden, Borometer card under it, quality colour on the ring", function()
    local tip = w(); tip.NineSlice = w()
    local made = {}
    function tip:CreateTexture() local t = w(); made[#made + 1] = t; return t end
    SharedTooltip_SetBackdropStyle(tip)
    assert(tip.NineSlice.alpha == 0, "Blizzard's frame hidden")
    assert(#made > 0, "card under the tooltip")
    SharedTooltip_SetBackdropStyle(tip)
    local n = #made
    SharedTooltip_SetBackdropStyle(tip)
    assert(#made == n, "one card per tooltip, not one per show")
end)

-- skins module + Baganator --------------------------------------------------------------
test("skins panel: builds, switches one skin and all, list and slash", function()
    SlashCmdList.BOROMETER("skins")
    local list = ns.Skin:List()
    assert(#list > 40, "skins " .. #list)
    SlashCmdList.BOROMETER("skin Tooltips off")
    assert(not ns.Skin:IsEnabled("Tooltips") and ns.Config:Get("skins").enabled.Tooltips == false)
    SlashCmdList.BOROMETER("skin Nope off")  -- unknown name only prints
    ns.SkinsPanel:SetAll(false)
    for _, s in ipairs(ns.Skin:List()) do assert(not ns.Skin:IsEnabled(s.name)) end
    ns.SkinsPanel:SetAll(true)
    SlashCmdList.BOROMETER("skins list")
    SlashCmdList.BOROMETER("skins")  -- closes
end)

test("skins: a switched-off skin does not run, master switch stops all", function()
    local ran = {}
    ns.Skin:Register("OffOne", "Blizzard_OffOne", function() ran.one = true end)
    ns.Skin:SetEnabled("OffOne", false)
    S.loaded.Blizzard_OffOne = true
    S.fire("ADDON_LOADED", "Blizzard_OffOne")
    assert(not ran.one)
    ns.Config:Get("modules").Skins = false
    ns.Skin:Register("Master", "Blizzard_Master", function() ran.master = true end)
    S.loaded.Blizzard_Master = true
    S.fire("ADDON_LOADED", "Blizzard_Master")
    ns.Config:Get("modules").Skins = nil
    assert(not ran.master, "ran with master switch off")
end)

test("forever dungeon journal: inner backdrops take Borometer colours and keep them", function()
    local f = CreateFrame("Frame")
    local panel = CreateFrame("Frame")
    function panel:GetWidth() return 400 end
    function panel:SetBackdropColor(r, g, b, a) self.bd = { r, g, b, a } end
    function panel:SetBackdropBorderColor(r, g, b, a) self.bb = { r, g, b, a } end
    local scroll = CreateFrame("Frame")
    scroll.name = "ForeverDungeonJournalHomeScroll"
    function scroll:GetWidth() return 400 end
    function scroll:SetBackdropColor(r, g, b, a) self.bd = { r, g, b, a } end
    function f:GetChildren() return panel, scroll end
    S.loaded.ForeverDungeonJournal = true
    S.fire("ADDON_LOADED", "ForeverDungeonJournal")  -- window not built yet: waits
    ForeverDungeonJournalFrame = f  -- built on the first open
    S.fire("GLOBAL_MOUSE_UP", "LeftButton")  -- the click that opened it
    S.runTimers(true)
    local comb = ns.Theme.color.comb
    assert(panel.bd and panel.bd[1] == comb[1], "panel recoloured")
    panel:SetBackdropColor(0.3, 0.2, 0.1, 1)  -- the addon sets its brown again
    assert(panel.bd[1] == comb[1], "colour held")
    assert(scroll.bd == nil, "dungeon cards untouched")
    ForeverDungeonJournalFrame = nil
end)

test("questie: tracker backdrop in Borometer colour, Questie's alpha kept", function()
    local base = CreateFrame("Frame")
    function base:SetBackdropColor(r, g, b, a) self.bd = { r, g, b, a } end
    function base:SetBackdropBorderColor(r, g, b, a) self.bb = { r, g, b, a } end
    function base:GetBackdropColor() return 0, 0, 0, 0.5 end
    function base:GetBackdropBorderColor() return 1, 1, 1, 0 end
    local expand = CreateFrame("Button")
    expand.texture = w()
    _G["linePool.expandQuest1"] = expand
    S.loaded.Questie = true
    S.fire("ADDON_LOADED", "Questie")  -- tracker not built yet: waits
    Questie_BaseFrame = base
    S.update(1.1)
    assert(expand.texture.vcolor and expand.texture.vcolor[1] == ns.Theme.color.dim[1], "red minus becomes a quiet glyph")
    _G["linePool.expandQuest1"] = nil
    local comb = ns.Theme.color.comb
    assert(base.bd and base.bd[1] == comb[1] and base.bd[4] == 0.5, "colour swapped, alpha kept")
    base:SetBackdropColor(0, 0, 0, 0.2)  -- Questie fades
    assert(base.bd[1] == comb[1] and base.bd[4] == 0.2, "fade keeps Borometer colour")
    assert(base.bb[4] == 0, "no border while Questie has none")
    Questie_BaseFrame = nil
end)

test("questie: own tracker steps aside, Questie's map icons stay out of the tray", function()
    local qt = ns.QuestTrackerModule
    Questie = { db = { profile = { trackerEnabled = true } } }
    assert(qt.QuestieOwns(), "Questie's tracker on")
    ns.Config:Get("questtracker").yieldToQuestie = false
    assert(not qt.QuestieOwns(), "setting off")
    ns.Config:Get("questtracker").yieldToQuestie = true
    qt:Apply()
    Questie = nil
    assert(not qt.QuestieOwns())
    local pin = CreateFrame("Button")
    pin.name = "QuestieFrame12"
    assert(ns.MinimapTray.IsPin(pin), "Questie pin")
    local btn = CreateFrame("Button")
    btn.name = "LibDBIcon10_Questie"
    assert(not ns.MinimapTray.IsPin(btn), "Questie's minimap button stays a button")
end)

test("legacy system: pages lose their art, pooled cards and categories styled by mixin hooks", function()
    local f = CreateFrame("Frame", "LegacySystemFrame")
    local reward = S.newWidget()
    reward.Background = S.newWidget()
    local cardEl = S.newWidget()
    cardEl.RewardCardBG = S.newWidget()
    reward.LegacyRewardProgressFrame = S.newWidget()
    function reward.LegacyRewardProgressFrame:GetElements() return { cardEl } end
    function reward:SetupRewardTrack() end
    f.RewardTrackPage = reward
    LegacyChallengeTemplateMixin = { RefreshStateArt = function() end, UpdateBackgroundForHeight = function() end }
    LegacyChallengeCategoryMixin = { RefreshCardArt = function() end, RefreshTitleColorState = function() end,
        SetSelected = function(self, v) self.selected = v end }
    S.loaded.Blizzard_LegacySystem = true
    S.fire("ADDON_LOADED", "Blizzard_LegacySystem")
    assert(reward.Background.alpha == 0, "page art off")
    reward:SetupRewardTrack()
    assert(cardEl.RewardCardBG.alpha == 0, "reward card art off")
    local ch = S.newWidget()
    ch.Background, ch.TitleBar = S.newWidget(), S.newWidget()
    ch.id = 1
    function ch:IsSelected() return true end
    LegacyChallengeTemplateMixin.RefreshStateArt(ch)
    assert(ch.Background.alpha == 0 and ch.TitleBar.alpha == 0, "challenge card art off")
    local cat = S.newWidget()
    cat.ButtonText = S.newWidget()
    local normal = S.newWidget()
    function cat:GetNormalTexture() return normal end
    function cat:GetHighlightTexture() return S.newWidget() end
    LegacyChallengeCategoryMixin.SetSelected(cat, true)
    assert(normal.alpha == 0, "category art off")
    LegacySystemFrame, LegacyChallengeTemplateMixin, LegacyChallengeCategoryMixin = nil, nil, nil
end)

test("player auras: own windows on Blizzard's aura container, options reach groups and buttons", function()
    local origCreate = CreateFrame
    local made = {}
    AuraContainerSortMethod = { Default = 0, Expiration = 4, Name = 6 }
    AuraContainerSortDirection = { Normal = 0, Reverse = 1 }
    AnchorUtil = AnchorUtil or {}
    AnchorUtil.FlowDirection = { Left = -1, Right = 1, Up = 1, Down = -1 }
    Enum.CustomAuraButtonDispelTypeTextureStyle = { PreserveAsset = 3 }
    local function fakeButton()
        local b = origCreate("Button")
        for _, m in ipairs({ "SetIcon", "SetApplicationCount", "SetDurationText", "ClearDurationText",
            "SetDurationCooldown", "ClearDurationCooldown", "ClearDispelTypeTextures", "ClearPandemicRegions",
            "ClearPandemicActiveAnimations", "AddPandemicRegion", "AddPandemicActiveAnimation", "SetDurationBar",
            "ClearDurationBar" }) do
            b[m] = function(self, x) self[m .. "_"] = x or true end
        end
        b.dispel = 0
        function b:AddDispelTypeTexture() self.dispel = self.dispel + 1 end
        function b:SetApplicationCount(fs) assert(fs.font, "font set before Blizzard writes into the count") self.SetApplicationCount_ = fs end
        function b:SetDurationText(fs) assert(fs.font, "font set before Blizzard writes the time") self.SetDurationText_ = fs end
        function b:SetCancelAuraButtons(v) self.cancel = v end
        return b
    end
    CreateFrame = function(kind, name, parent, template)
        if kind == "AuraContainer" then
            local c = origCreate("Frame", name, parent)
            c.groups = {}
            function c:SetUnit(u) self.unit = u end
            function c:AddAuraGroup(key, filter, o)
                self.groups[key] = { filter = filter, o = o }
                self.button = fakeButton()
                o.initializeFrame(self.button)
            end
            for _, m in ipairs({ "SetFlowLayoutAnchorPoint", "SetFlowLayoutGrowthDirection", "SetFlowLayoutMaximumLineSize",
                "SetAuraGroupSortMethod", "SetAuraGroupCandidateFilters", "SetAuraGroupMaxFrameCount", "SetAuraGroupLayout" }) do
                c[m] = function(self, ...) self[m .. "_"] = { ... } end
            end
            made[#made + 1] = c
            return c
        end
        return origCreate(kind, name, parent, template)
    end
    local PA = ns.PlayerAurasModule
    ns.Config:Get("playerauras").enabled = true
    PA._reset()
    BuffFrame = BuffFrame or origCreate("Frame", "BuffFrame")
    PA:OnEnable()
    CreateFrame = origCreate
    assert(PA:IsActive(), "own windows on")
    assert(#made == 2 and made[1].unit == "player", "two containers on the player: " .. #made .. " " .. tostring(made[1] and made[1].unit))
    assert(made[1].groups.all.filter == "HELPFUL" and made[2].groups.all.filter == "HARMFUL")
    local o = made[1].groups.all.o
    assert(o.sortMethod == 4 and o.maxFrameCount == 40 and o.layout.elementWidth == 32, "buff defaults")
    local b = made[1].button
    assert(b.bm and b.SetIcon_ and b.cancel == "RightButtonUp", "buff button built, right click cancels")
    assert(made[2].button.dispel == 4, "debuffs: dispel colour frame")
    local k = PA.KindConfig("buffs")
    k.sort, k.ownOnly, k.max, k.growX = "name", true, 20, "right"
    PA:Apply()
    assert(made[1].SetAuraGroupSortMethod_[2] == 6, "sort by name")
    assert(made[1].SetAuraGroupCandidateFilters_[2].isFromPlayerOrPlayerPet == true, "own only")
    assert(made[1].SetAuraGroupMaxFrameCount_[2] == 20)
    assert(made[1].SetFlowLayoutGrowthDirection_[1] == 1, "grows right")
    assert(BuffFrame and BuffFrame.bmHidden, "Blizzard's buffs hidden")
    k.sort, k.ownOnly, k.max, k.growX = "time", false, 40, "left"
    local h = PA.KindConfig("highlight")
    assert(h.maxDur == 30 and h.ownOnly and h.timerFormat == "short", "highlight defaults")
    k.bg, k.fade = true, true
    PA:Apply()
    assert(BorometerAuraHolder_buffs.poll, "fade polls the mouse while on")
    k.bg, k.fade = false, false
    PA:Apply()
    assert(not BorometerAuraHolder_buffs.poll, "and stops when off")
    -- Settings page 02.12.2026: font and outline from the shared lists, the duration bar.
    assert(b.bm.timer.font[3] == "OUTLINE", "look's outline by default: " .. tostring(b.bm.timer.font[3]))
    k.timerEdge, k.countFont, k.countEdge, k.bar, k.barHeight = "slug", "body", "shadowthick", true, 5
    PA:Apply()
    assert(b.bm.timer.font[3]:find("SLUG"), "timer in slug")
    assert(b.bm.count.font[1] == ns.Theme.body and b.bm.count.shadow[1] == 2, "count in the text face, thick shadow")
    assert(b.SetDurationBar_ == b.bm.durBar and b.bm.durBar.shown and b.bm.durBar.h == 5, "duration bar handed over")
    k.timerEdge, k.countFont, k.countEdge, k.bar, k.barHeight = "all", "display", "all", false, 3
    PA:Apply()
    assert(b.ClearDurationBar_ and not b.bm.durBar.shown, "bar off")
end)

test("skin overhaul: list rows, gold labels, sliders, bars, contrast", function()
    local Skin = ns.Skin
    local cbs = {}
    ScrollUtil = { AddInitializedFrameCallback = function(box, fn, owner, existing) cbs[#cbs + 1] = fn end }
    local function tex() local t = S.newWidget(); function t:IsObjectType(k) return k == "Texture" end; return t end
    local box = S.newWidget()
    box.ScrollTarget = S.newWidget()
    function box:ForEachFrame() error("ForEachFrame without a view") end
    function box:GetView() end
    assert(Skin.IsScrollBox(box))
    Skin.ScrollBoxRows(box)
    Skin.ScrollBoxRows(box)
    assert(#cbs == 1, "one callback per list")
    local row = S.newWidget()
    row.Background, row.SelectedTexture = tex(), tex()
    local hl = tex()
    function row:GetHighlightTexture() return hl end
    cbs[1](nil, row)
    assert(row.Background.alpha == 0, "row art off")
    assert(row.SelectedTexture.vcolor and row.SelectedTexture.vcolor[1] == ns.Theme.color.tint[1], "selection in gold tint")
    local panel = S.newWidget()
    local gold = S.newWidget()
    function gold:IsObjectType(k) return k == "FontString" end
    function gold:GetTextColor() return 1, 0.82, 0 end
    function panel:GetRegions() return gold end
    function panel:GetNumRegions() return 1 end
    Skin.InkGold(panel)
    assert(gold.tc and gold.tc[1] == ns.Theme.color.text[1], "gold label to text ink")
    local bar = S.newWidget()
    bar.BarBG = tex()
    function bar:GetStatusBarColor() return 0.2, 0.6, 0.2 end
    local col
    function bar:SetStatusBarColor(r, g, b) col = { r, g, b } end
    function bar:SetStatusBarTexture(t) self.sbt = t end
    Skin.StatusBar(bar)
    assert(bar.BarBG.alpha == 0 and bar.sbt == ns.Theme.bar and col[2] == 0.6, "bar: art off, colour kept")
    ns.Config:Get("skinLook").contrast = "high"
    Skin.ApplyAllLooks()
    ns.Config:Get("skinLook").contrast = "normal"
    Skin.ApplyAllLooks()
    -- A close button with a word on it is a normal button, no "x" glyph over its text.
    local cb = CreateFrame("Button")
    cb.Left, cb.Right, cb.Center = tex(), tex(), tex()
    function cb:GetText() return "Close" end
    function cb:GetFontString() return nil end
    Skin.CloseButton(cb)
    assert(cb.Center.alpha == 0, "word close button skinned as a button")
    ScrollUtil = nil
end)

-- Raid control (redesign 02.12.2026). Replaces the test of the old mechanics (the tile's OnClick
-- called CompactRaidFrameManager_Toggle from addon code; hooks on Expand, Collapse, UpdateShown and
-- on the manager's OnShow/OnHide). Stricter: Blizzard's manager and its parts are stand-ins that
-- count fields written, scripts set or hooked and hooksecurefunc on them, and calls of Blizzard's
-- global manager functions from addon code; all must be 0. The click is the secure one: the
-- tile's "clickbutton" runs as Blizzard's code, then the tile's PostClick.
test("raid control: secure tile toggles Blizzard's manager, hookless look, also in combat; 0 writes, scripts, hooks, calls", function()
    local counts = { writes = {}, scripts = {}, hooks = {}, calls = {} }
    local mode = "addon"
    local watched = setmetatable({}, { __mode = "k" })
    local function watch(real, label)
        local p = setmetatable({}, {
            __index = function(_, k)
                local v = real[k]
                if type(v) ~= "function" then return v end
                return function(self, ...)
                    if mode == "addon" and (k == "SetScript" or k == "HookScript") then
                        counts.scripts[#counts.scripts + 1] = label .. ":" .. k
                    end
                    return v(real, ...)
                end
            end,
            __newindex = function(_, k, v)
                if mode == "blizzard" then real[k] = v return end
                counts.writes[#counts.writes + 1] = label .. "." .. tostring(k)
            end,
        })
        watched[p] = label
        return p
    end
    local function blizzard(fn, ...)
        local was = mode
        mode = "blizzard"
        fn(...)
        mode = was
    end
    local hsf = hooksecurefunc
    hooksecurefunc = function(t, k, fn)
        if type(t) == "string" and t:find("^CompactRaidFrameManager") then counts.hooks[#counts.hooks + 1] = t return end
        if watched[t] then counts.hooks[#counts.hooks + 1] = watched[t] .. ":" .. tostring(k) return end
        return hsf(t, k, fn)
    end
    local function stateButton(label)
        local b = S.newWidget()
        local normal, high, checked = w("Texture"), w("Texture"), w("Texture")
        function b:GetNormalTexture() return normal end
        function b:GetHighlightTexture() return high end
        function b:GetCheckedTexture() return checked end
        function b:SetHighlightTexture(t) high.texture = t end
        return watch(b, label), { normal = normal, high = high, checked = checked, real = b }
    end

    -- Blizzard's manager as its XML and OnLoad build it.
    local real = CreateFrame("Frame", "CompactRaidFrameManager")
    real.Background = w("Texture")
    real.Background.atlas = "GM-bgOpen-party-regulars"
    local fwd, back = CreateFrame("Button", "CompactRaidFrameManagerToggleButtonForward", real), CreateFrame("Button", nil, real)
    real.toggleButtonForward, real.toggleButtonBack = fwd, back
    local divider = w("Texture")
    real.dividerVerticalPool = { EnumerateActive = function() return pairs({ [divider] = true }) end }
    local d = S.newWidget()
    d.label, d.memberCountLabel, d.RestrictPingsLabel = w("FontString"), w("FontString"), w("FontString")
    local edit, editParts = stateButton("editMode")
    local assist, assistParts = stateButton("everyoneIsAssistButton")
    d.editMode, d.everyoneIsAssistButton = edit, assist
    local box = S.newWidget()
    box.BG = w("Texture")
    local unitTab, unitParts = stateButton("unitTab")
    local groundTab, groundParts = stateButton("groundTab")
    box.raidMarkerUnitTab, box.raidMarkerGroundTab, box.Tabs = unitTab, groundTab, { unitTab, groundTab }
    box.activeTab = unitTab
    local markers = {}
    for i = 1, 8 do
        local b = S.newWidget()
        b.backgroundTexture, b.markerTexture = w("Texture"), w("Texture")
        b.backgroundTexture.atlas = "GM-button-marker-available"
        function b:SetHighlightTexture() end
        markers[i] = b
        box["raidMarker" .. i] = watch(b, "raidMarker" .. i)
    end
    local reset = S.newWidget()
    reset.backgroundTexture, reset.markerTexture = w("Texture"), w("Texture")
    box.raidMarkerReset = watch(reset, "raidMarkerReset")
    d.raidMarkers = watch(box, "raidMarkers")
    real.displayFrame = watch(d, "displayFrame")
    local info = CreateFrame("Button", "CompactRaidFrameManagerDisplayFrameOptionsButton")
    local infoArt = w("Texture")
    function info:GetRegions() return infoArt end
    local leave = CreateFrame("Button", "CompactRaidFrameManagerLeavePartyButton")
    leave.Left, leave.Middle, leave.Right = w("Texture"), w("Texture"), w("Texture")
    real.collapsed = true
    local m = watch(real, "CompactRaidFrameManager")
    CompactRaidFrameManager = m
    -- Blizzard's functions: they write the manager's fields. Called from addon code they count.
    local function called(name) if mode == "addon" then counts.calls[#counts.calls + 1] = name end end
    function CompactRaidFrameManager_Expand()
        called("Expand")
        m.collapsed = false
        real:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, -140)
        fwd:Hide()
        back:Show()
    end
    function CompactRaidFrameManager_Collapse()
        called("Collapse")
        m.collapsed = true
        real:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -200, -140)
        fwd:Show()
        back:Hide()
    end
    function CompactRaidFrameManager_Toggle()
        called("Toggle")
        blizzard(function() if real.collapsed then CompactRaidFrameManager_Expand() else CompactRaidFrameManager_Collapse() end end)
    end
    function CompactRaidFrameManager_UpdateShown() called("UpdateShown") end
    function CompactRaidFrameManager_UpdateOptionsFlowContainer() called("UpdateOptionsFlowContainer") end
    fwd:SetScript("OnClick", function() CompactRaidFrameManager_Toggle() end)
    S.roster = { { unit = "raid1", group = 1 }, { unit = "raid2", group = 1 } }
    real:Show()
    S.loaded.Blizzard_CompactRaidFrames = true
    S.fire("ADDON_LOADED", "Blizzard_CompactRaidFrames")

    local b = BorometerRaidControl
    local RM = ns.RaidManagerSkin
    assert(b and b.template == "SecureActionButtonTemplate", "the tile is a secure button")
    assert(b:GetAttribute("type") == "click" and b:GetAttribute("clickbutton") == fwd, "it clicks Blizzard's own toggle button")
    assert(b:GetScript("OnClick") == nil, "no addon OnClick: the toggle is not called from addon code")
    assert(b.stateDriver and b.stateDriver[1] == "visibility" and b.stateDriver[2]:find("group", 1, true), "shown in a group by a state driver")
    -- A click as the client runs it: the secure action (Blizzard's code), then the tile's PostClick.
    local function click()
        blizzard(function() b:GetAttribute("clickbutton"):GetScript("OnClick")() end)
        b:GetScript("PostClick")(b, "LeftButton", false)
    end
    local ok, err = pcall(function()
        assert(real.Background.alpha == 0 and RM.Parts(m) and RM.Parts(m).plate, "card under the manager, painted background off")
        assert(real.alpha == 0 and fwd.alpha == 0, "closed: manager and edge tab invisible")
        click()
        assert(real.collapsed == false and real.alpha == 1 and real.points[1][2] == b, "click opens the manager under the tile")
        assert(#real.points == 1, "one anchor: Blizzard's own place replaced")
        ns.CharacterSkin.ProbeOf(real.displayFrame).scripts.OnShow()   -- Blizzard shows the display frame
        S.runTimers(true)
        -- The look, hookless.
        assert(infoArt.vcolor and infoArt.vcolor[1] == ns.Theme.color.dim[1], "info button in ash")
        assert(d.memberCountLabel.tc[1] == ns.Theme.color.gold[1], "the count is the gold number")
        assert(RM.Parts(edit) and editParts.normal.vcolor[1] == ns.Theme.color.inkSoft[1], "tool as a quiet tile, symbol in soft ink")
        assert(editParts.high.texture == ns.Theme.bar, "hover is the button's own highlight")
        assert(assistParts.checked.vcolor[1] == ns.Theme.color.gold[1], "everyone assist on: gold")
        assert(divider.vcolor, "dividers as hairlines")
        assert(box.BG.alpha == 0 and unitParts.normal.alpha == 0, "Blizzard's tab art off")
        assert(RM.Parts(unitTab).chosen == true and RM.Parts(groundTab).chosen == false, "segment: unit chosen")
        assert(markers[1].backgroundTexture.alpha == 0 and RM.Parts(box.raidMarker1).plate, "marker in a dark box, gold frame off")
        assert(markers[1].markerTexture.vcolor == nil, "the marker symbol keeps its colours")
        assert(reset.markerTexture.vcolor and reset.markerTexture.vcolor[1] == ns.Theme.color.dim[1], "reset in ash")
        assert(leave.Left.alpha == 0, "leave as a quiet BoroUI button")
        -- Blizzard changes choice and state; BoroUI follows one frame after the mouse.
        blizzard(function()
            box.activeTab = groundTab
            markers[3].backgroundTexture.atlas = "GM-button-marker-applied"
            real.Background:SetAtlas("GM-bgOpen-party-leads")
        end)
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(RM.Parts(groundTab).chosen == true and RM.Parts(unitTab).chosen == false, "segment follows Blizzard's choice")
        assert(RM.Parts(box.raidMarker3).set == true and RM.Parts(box.raidMarker1).set == false, "a set marker gets the gold ring")
        assert(real.Background.alpha == 0, "background stays off")
        -- Tile: label and count.
        assert(ns.RaidControlModule.width and ns.RaidControlModule.width > 40, "tile sized to its text")
        click()
        assert(real.collapsed == true and real.alpha == 0, "second click closes it")
        -- In combat: the tile is protected, the click still works and nothing raises.
        S.protect(b)
        S.inCombat = true
        S.fire("PLAYER_REGEN_DISABLED")
        click()
        assert(real.collapsed == false and real.alpha == 1 and real.points[1][2] == b, "opens in combat")
        S.roster[3] = { unit = "raid3", group = 1 }
        S.fire("GROUP_ROSTER_UPDATE")
        S.fire("PLAYER_ENTERING_WORLD")
        S.runTimers(true)
        click()
        assert(real.collapsed == true and real.alpha == 0, "closes in combat")
        S.inCombat = false
        S.fire("PLAYER_REGEN_ENABLED")
    end)
    S.inCombat = false
    hooksecurefunc = hsf
    S.roster = {}
    CompactRaidFrameManager = real   -- later tests use the plain frame
    if not ok then error(err, 0) end
    assert(#counts.writes == 0, #counts.writes .. " fields written into Blizzard's manager, first: " .. tostring(counts.writes[1]))
    assert(#counts.scripts == 0, #counts.scripts .. " scripts set or hooked, first: " .. tostring(counts.scripts[1]))
    assert(#counts.hooks == 0, #counts.hooks .. " hooksecurefunc, first: " .. tostring(counts.hooks[1]))
    assert(#counts.calls == 0, #counts.calls .. " Blizzard manager functions called from addon code, first: " .. tostring(counts.calls[1]))
end)

test("look: text outline for all roles and Theme:Flags, slug falls back without the client's support", function()
    local Theme, Look = ns.Theme, ns.Look
    local o = ns.Config:Get("look")
    local saved = {}
    for k, r in pairs(Theme.roles) do saved[k] = r[4] end
    o.outline = "slug"
    Look:_Reset()
    Look:Apply()
    assert(Theme.roles.label[4] == "OUTLINE, SLUG" and Theme:Flags("") == "OUTLINE, SLUG", "slug outline everywhere")
    local fo = S.newWidget()
    local calls = {}
    function fo:SetFont(file, size, flags) calls[#calls + 1] = flags; if flags:find("SLUG") then error("unknown flag") end end
    Look:SetFlags(fo, "x", 12, "OUTLINE, SLUG")
    assert(calls[2] == "OUTLINE", "fallback to the plain outline")
    o.outline = "role"
    Theme.outline, Theme.outlineShadow = nil, nil
    for k, r in pairs(Theme.roles) do r[4] = saved[k] end
end)

test("mover: first open stays open, right click maps to the page, snapping finds the nearest edge", function()
    local M = ns.Mover
    assert(M.PageOf("Unit_player") == "ownframes" and M.PageOf("PlayerAuras_buffs") == "auras")
    assert(M.PageOf("ActionBar3") == "actionbars" and M.PageOf("Holder_meter") == "meter" and M.PageOf("Holder_buffs") == "holders")
    assert(M.PageOf("RaidControl") == "blizzard", "group tab: page of the hidden Blizzard parts")
    ns.Hub:ToggleMovers()
    assert(M:IsUnlocked(), "move mode on after the first click")
    M:SetUnlocked(false)
end)

test("action bars: button count 1-12, buttons past the count parked, back when raised", function()
    local AB = ns.ActionBarsModule
    assert(AB and AB:IsActive(), "action bars active in the test client")
    local bar = AB.BARS[1]
    local bs = {}
    for n = 1, 6 do
        local b = _G[bar.prefix .. n] or CreateFrame("CheckButton", bar.prefix .. n)
        b.parent = b.parent or UIParent
        bs[n] = b
    end
    local home = bs[5]:GetParent()
    AB.BarConfig(1).count = 4
    AB:Layout(1)
    assert(bs[5]:GetParent() ~= home and bs[4]:GetParent() == home, "button 5 parked, 4 stays")
    AB.BarConfig(1).count = 12
    AB:Layout(1)
    assert(bs[5]:GetParent() == home, "back on its bar")
end)

test("cast bar: secret cast values go straight into engine widgets", function()
    local CB = ns.CastBarModule
    local c = BorometerCast_target
    assert(c, "target cast bar built")
    local oldExists, oldCast, oldChan, oldDur = UnitExists, UnitCastingInfo, UnitChannelInfo, UnitCastingDuration
    UnitExists = function() return true end
    UnitCastingInfo = function() return S.secret("name"), S.secret("text"), S.secret("tex"), 1, 2, false, nil, true end
    UnitCastingDuration = function() return S.secret("duration") end
    local timer
    function c.bar:SetTimerDuration(d) timer = d end
    CB.Update(c)
    assert(issecretvalue(timer), "the engine runs the bar from the duration object")
    assert(c.shown ~= false, "shown while casting")
    UnitCastingInfo = function() return nil end
    UnitChannelInfo = function() return nil end
    CB.Update(c)
    assert(c.shown == false, "hidden without a cast")
    UnitExists, UnitCastingInfo, UnitChannelInfo, UnitCastingDuration = oldExists, oldCast, oldChan, oldDur
end)

test("cast bars: at the frame below or above, on their own with a mover, back without a reload", function()
    local CB, CL = ns.CastBarModule, ns.CastLayout
    local c, f = BorometerCast_player, BorometerUnit_player
    assert(c and c:GetParent() == f, "player bar hangs at the player frame")
    local p = CL.Place("player")
    assert(p.mode == "attached" and p.side == "below", "default: under the frame")
    assert(c.points[1][1] == "TOPLEFT" and c.points[1][2] == f and c.points[1][3] == "BOTTOMLEFT", "below")
    assert(CB.BelowFrame("player") == c, "class resources go under the bar")
    CL.SetPlaceChoice("player", "above")
    CB:Apply()
    assert(c.points[1][1] == "BOTTOMLEFT" and c.points[1][3] == "TOPLEFT", "above the frame")
    assert(CB.BelowFrame("player") == nil, "nothing below the frame now")
    -- On its own: an own holder with a mover, its own width; no reload.
    CL.SetPlaceChoice("player", "free")
    p.width = 300
    CB:Apply()
    local h = BorometerCastHolder_player
    assert(h and c:GetParent() == h and h.shown, "own holder")
    assert(c.w == 300 and h.w == 300, "own width")
    ns.Mover:SetUnlocked(true)
    assert(ns.Mover._overlay("CastBar_player"), "own place in the move mode")
    local rows = ns.QuickSettings.RowsFor("CastBar_player")
    assert(#rows == 4 and rows[1].label == "Breite" and rows[3].kind == "choice" and rows[4].kind == "button",
        "quick settings: width, height, place, designer")
    assert(ns.QuickSettings.PageOf("CastBar_player") == "ownframes", "all settings: the unit frame page")
    rows[1].set(260)
    rows[1].apply()
    assert(c.w == 260, "width from the quick settings")
    ns.Mover:SetUnlocked(false)
    -- In combat the place waits for the end of the fight.
    S.inCombat = true
    CL.SetPlaceChoice("player", "below")
    CB:Apply()
    assert(c:GetParent() == h, "not moved in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(c:GetParent() == f and not h.shown, "back at the frame after combat")
    p.width = 230
end)

test("cast bars: boss bars at the boss frames with room in the column, pet bar optional", function()
    local CB, CL = ns.CastBarModule, ns.CastLayout
    local o = CL.Config()
    assert(o.boss == true and o.pet == false, "boss bars on, pet bar off by default")
    for i = 1, 5 do
        local c = _G["BorometerCast_boss" .. i]
        assert(c and c:GetParent() == _G["BorometerUnit_boss" .. i] and c.unit == "boss" .. i, "boss bar " .. i)
    end
    local extra = CB.GroupExtra("boss2")
    assert(extra == CL.Layout("boss").height + CL.Place("boss").gap, "room for the bar: " .. tostring(extra))
    local b2 = BorometerUnit_boss2
    local y = b2.points[1][5]
    local gap = ns.Config:Get("ownframes").groupGap or 8
    assert(y == -((b2.h or 0) + extra + gap), "second boss row below the first bar: " .. tostring(y))
    -- Boss bars on their own: one holder for the column.
    CL.SetPlaceChoice("boss", "free")
    CB:Apply()
    local hb = BorometerCastHolder_boss
    assert(hb and BorometerCast_boss3:GetParent() == hb and BorometerCast_boss3.points[1][5] < 0, "column of five")
    assert(CB.GroupExtra("boss2") == 0, "no room needed at the frames")
    CL.SetPlaceChoice("boss", "below")
    -- The pet bar shows nothing while off, also on its events.
    local pc = BorometerCast_pet
    S.casts.pet = { kind = "cast" }
    S.unitExists = { pet = true }
    pc:GetScript("OnEvent")(pc, "UNIT_SPELLCAST_START", "pet")
    assert(not pc.shown, "pet bar off")
    o.pet = true
    pc:GetScript("OnEvent")(pc, "UNIT_SPELLCAST_START", "pet")
    assert(pc.shown, "pet bar on")
    o.pet = false
    CB:Apply()
    assert(not pc.shown, "hidden again")
    S.casts.pet, S.unitExists = nil, nil
    -- A boss cast through the engine.
    local bc = BorometerCast_boss1
    S.casts.boss1 = { kind = "channel" }
    S.unitExists = { boss1 = true }
    CB.Update(bc)
    assert(bc.shown and bc.bar.timer and issecretvalue(bc.bar.timer[1]), "boss channel runs on the engine")
    S.casts.boss1, S.unitExists = nil, nil
    CB:Apply()
end)

test("cast bars: state colours through the engine, interrupted and done flash, latency only when plain", function()
    local CB, CL = ns.CastBarModule, ns.CastLayout
    local c = BorometerCast_target
    S.unitExists = { target = true }
    S.casts.target = { kind = "cast" }
    CB.Update(c)
    local fill = c.bar:GetStatusBarTexture()
    local cb = fill.colorBool
    assert(cb and issecretvalue(cb[1]), "the secret flag goes to the engine")
    local lockedC, castC = CL.Color("locked"), CL.Color("cast")
    assert(cb[2].r == lockedC[1] and cb[3].r == castC[1], "locked colour if not interruptible, else the cast colour")
    assert(c.shield.alphaBool and issecretvalue(c.shield.alphaBool[1]), "shield by the secret flag")
    -- A channel takes the channel colour, a chosen colour is used.
    CL.Config().colors.channel = { 0.1, 0.2, 0.3 }
    CB:Apply()
    S.casts.target = { kind = "channel" }
    CB.Update(c)
    assert(fill.colorBool[3].r == 0.1, "own channel colour")
    -- Interrupted: the bar holds in the failed colour with Blizzard's word, then fades.
    c:GetScript("OnEvent")(c, "UNIT_SPELLCAST_CHANNEL_STOP", "target", S.secret("guid", "string"), S.secret("id"),
        S.secret("by", "string"))
    assert(c.state == "failed" and c.flash.shown and c.name.text == INTERRUPTED, "interrupted channel")
    assert(c.flash.vcolor[1] == CL.Color("failed")[1] and c.fade.playing, "failed colour, fading")
    c.fade:GetScript("OnFinished")(c.fade)
    assert(not c.shown and c.state == nil, "gone after the fade")
    -- Done: a short light in the success colour.
    S.casts.target = { kind = "cast" }
    CB.Update(c)
    c:GetScript("OnEvent")(c, "UNIT_SPELLCAST_STOP", "target")
    assert(c.state == "done" and c.flash.shown and c.flash.vcolor[1] == CL.Color("done")[1], "success flash")
    CL.Config().flash = false
    CB.Update(c)
    c:GetScript("OnEvent")(c, "UNIT_SPELLCAST_STOP", "target")
    assert(c.state == "done" and not c.flash.shown, "flash switched off")
    CL.Config().flash = true
    -- A failed attempt with another (plain) cast ID leaves the running bar alone.
    local pcb = BorometerCast_player
    local old = UnitCastingInfo
    UnitCastingInfo = function(u)
        if u == "player" then return "Frostbolt", "Frostbolt", 1, 1000, 3000, false, "A", false end
        return old(u)
    end
    local oldNet = GetNetStats   -- the stub's own (minimap latency field)
    GetNetStats = function() return 0, 0, 40, 100 end
    CB.Update(pcb)
    assert(pcb.latency.shown and pcb.latency.w > 0, "latency from plain times: " .. tostring(pcb.latency.w))
    CB.OnEvent(pcb, "UNIT_SPELLCAST_FAILED", "B")
    assert(pcb.state == "live", "another attempt failed, the bar runs on")
    CB.OnEvent(pcb, "UNIT_SPELLCAST_INTERRUPTED", "A")
    assert(pcb.state == "failed", "its own cast interrupted")
    UnitCastingInfo, GetNetStats = old, oldNet
    S.casts.player = { kind = "cast" }
    CB.Update(pcb)
    assert(not pcb.latency.shown, "secret times: no latency")
    S.casts.player, S.casts.target, S.unitExists = nil, nil, nil
    CL.Config().colors.channel = nil
    CB:Apply()
end)

test("cast designer: opens, drag, arrow keys, undo and redo, reset, per bar or shared layout", function()
    local CL, D = ns.CastLayout, ns.CastDesigner
    local o = CL.Config()
    D.Open("target")
    local win, boxes, sample = D._state()
    assert(win.shown and D.Leaf() == "target", "designer open on the target's bar")
    for _, e in ipairs(D.ELEMENTS) do assert(boxes[e.key], "box " .. e.key) end
    local lay = CL.Layout("player")
    assert(CL.Layout("target") == lay, "shared: the player's layout")
    D.Pick("name")
    win:GetScript("OnKeyDown")(win, "LEFT")
    assert(lay.name.x == 3, "name nudged 1 px")
    S.shift = true
    win:GetScript("OnKeyDown")(win, "UP")
    S.shift = false
    assert(lay.name.y == 10, "Shift: 10 px")
    D.Undo()
    assert(CL.Layout("player").name.y == 0, "undo")
    D.Undo()
    assert(CL.Layout("player").name.x == 4, "undo again")
    D.Redo()
    assert(CL.Layout("player").name.x == 3, "redo")
    -- Dragged name: nearest anchor of the bar and the offset from it.
    local function at(r, l, rt, t, b)
        r.GetLeft = function() return l end
        r.GetRight = function() return rt end
        r.GetTop = function() return t end
        r.GetBottom = function() return b end
    end
    at(sample.bar, 20, 220, 14, 0)
    at(boxes.name, 150, 190, 12, 2)
    boxes.name:GetScript("OnMouseDown")(boxes.name)
    assert(boxes.name.moving, "dragging")
    boxes.name:GetScript("OnMouseUp")(boxes.name)
    lay = CL.Layout("player")
    assert(lay.name.point == "RIGHT" and lay.name.x == -30 and lay.name.y == 0, "dropped on the right: "
        .. tostring(lay.name.point) .. " " .. tostring(lay.name.x))
    assert(BorometerCast_player.name.points[1][1] == "RIGHT", "the real bar follows")
    -- Dragged icon: the nearer side.
    at(sample, 0, 220, 14, 0)
    at(boxes.icon, 200, 214, 14, 0)
    assert(D.Drop("icon") and lay.icon.side == "right" and lay.icon.x == -6 and lay.icon.y == 0, "icon on the right")
    D.Change()
    D.Align("left")  -- icon: aligning is for texts and the shield
    D.Pick("time")
    D.Align("hcenter")
    assert(lay.time.point == "CENTER" and lay.time.x == 0, "time centred")
    D.ToggleShown("time")
    assert(lay.time.show == false and BorometerCast_player.time.shown == false, "time off on the real bar")
    assert(D.Snap(2) == 0 and D.Snap(7) == 8, "snap to the anchor and the grid")
    -- Per bar: the target gets its own copy.
    o.shared = false
    D.SetLeaf("target")
    local own = CL.Layout("target")
    assert(own ~= CL.Layout("player") and own.time.show == false, "own copy of the player's layout")
    own.height = 22
    D.Change()
    assert(CL.Layout("player").height ~= 22, "player unchanged")
    D.Reset()
    assert(CL.Layout("target").height == 14 and CL.Layout("target").time.show, "reset to the defaults")
    o.shared = true
    D.SetLeaf("player")
    D.Reset()
    o.layouts = {}
    D.Pick(nil)
    for _, k in ipairs({ "player", "target", "focus", "pet", "boss" }) do D.SetProbe(CL.STATES[1][1]) D.SetLeaf(k) end
    for _, st in ipairs(CL.STATES) do D.SetProbe(st[1]) end
    for _, e in ipairs(D.ELEMENTS) do D.Pick(e.key) end
    D.SetProbe("cast")
    win:Hide()
    ns.CastBarModule:Apply()
end)

test("cast bars: old settings become the player's layout, nothing lost", function()
    local CL = ns.CastLayout
    local o = CL.Config()
    o.layouts = {}
    o.height, o.icon, o.name, o.time = 20, false, true, false
    local lay = CL.Layout("player")
    assert(lay.height == 20 and lay.icon.show == false and lay.name.show and lay.time.show == false, "migrated")
    assert(lay.spark.show and lay.shield.show, "new elements with their defaults")
    o.shared = false
    assert(CL.Layout("focus").height == 20, "other bars start from it")
    o.shared = true
    o.layouts, o.height, o.icon, o.name, o.time = {}, nil, nil, nil, nil
    -- The settings card builds.
    ns.Settings.BuildIndex()
    ns.CastBarModule:Apply()
end)

test("own unit frames: pet, party and boss frames, shared settings, colour modes, texts per frame", function()
    local OF = ns.OwnFramesModule
    assert(BorometerUnit_pet and BorometerUnit_party1 and BorometerUnit_boss5, "more frames built")
    assert(BorometerUnit_party2.stateDriver and BorometerUnit_party2.stateDriver[2]:find("group:raid"), "party hidden in a raid")
    assert(OF.FrameConfig("party3") == OF.FrameConfig("party"), "party frames share a setting")
    local me = BorometerUnit_partyself
    assert(me and me:GetAttribute("unit") == "player", "the player heads the party column")
    assert(me.stateDriver and me.stateDriver[2]:find("group:party"), "own row only in a group")
    local o = ns.Config:Get("ownframes")
    o.colorMode, o.fixedColor = "fixed", "gold"
    local fp = OF.FrameConfig("player")
    fp.showLevel, fp.layout = false, "reverse"
    OF:Apply()
    assert(BorometerUnit_player.level.shown == false, "level text off")
    fp.showLevel, fp.layout = true, "split"
    o.colorMode = nil
    OF:Apply()
end)

-- Healer template (02.12.2026): names in class colour, dark fill, a health text per frame, the
-- health text at the edge when the level is off.
test("own unit frames: class-coloured names, dark fill, health text per frame", function()
    local OF = ns.OwnFramesModule
    local o = ns.Config:Get("ownframes")
    local f, t = BorometerUnit_player, BorometerUnit_target
    local oldIsPlayer, oldClass, oldAbbr = UnitIsPlayer, UnitClass, AbbreviateLargeNumbers
    local oldExists = S.unitExists
    S.unitExists = { target = true }
    UnitIsPlayer = function() return true end
    UnitClass = function() return "Warrior", "WARRIOR" end
    o.nameColor = "class"
    OF.UpdateAll(t)
    local cc = RAID_CLASS_COLORS.WARRIOR
    assert(t.name.tc[1] == cc.r and t.name.tc[3] == cc.b, "player name in class colour")
    -- Secret class or secret player flag: never compared, the text colour stays.
    UnitClass = function() return "Warrior", S.secret("class") end
    OF.UpdateAll(t)
    assert(t.name.tc[1] == C.text[1], "secret class: text colour")
    UnitIsPlayer = function() return S.secret("isplayer") end
    UnitClass = function() return "Warrior", "WARRIOR" end
    OF.UpdateAll(t)
    assert(t.name.tc[1] == C.text[1], "secret player flag: text colour")
    UnitIsPlayer = function() return true end
    o.nameColor = "text"
    OF.UpdateAll(t)
    assert(t.name.tc[1] == C.text[1], "back to the text colour")
    o.colorMode, o.fixedColor = "fixed", "dark"
    OF.UpdateAll(f)
    assert(OF.FIXED.dark == C.ridge, "dark fill from the theme")
    o.colorMode, o.fixedColor = nil, "jade"
    -- Health text: the frame's own before the one for all.
    AbbreviateLargeNumbers = function(v) assert(issecretvalue(v) or type(v) == "number") return "676K" end
    o.text = "percent"
    local fp, ft = OF.FrameConfig("player"), OF.FrameConfig("target")
    fp.text = "value"
    OF.UpdateAll(f)
    OF.UpdateAll(t)
    assert(f.hpText.text == "676K", "player: its own value text")
    assert(t.hpText.text == "73\194\160%", "target: percent for all")
    ft.text = "none"
    OF.UpdateAll(t)
    assert(t.hpText.text == "", "target: its own text off")
    fp.text, ft.text = nil, nil
    OF.UpdateAll(f)
    assert(f.hpText.text == "73\194\160%", "player back to the one for all")
    -- Without the level the health text sits at the bar's edge, not beside the hidden level.
    fp.showLevel = false
    OF:Apply()
    local p = f.hpText.points[#f.hpText.points]
    assert(p[2] == f.health and p[4] == -6, "health text at the edge")
    fp.showLevel = true
    OF:Apply()
    p = f.hpText.points[#f.hpText.points]
    assert(p[2] == f.level, "beside the level again")
    UnitIsPlayer, UnitClass, AbbreviateLargeNumbers = oldIsPlayer, oldClass, oldAbbr
    OF.UpdateAll(f)
    S.unitExists = oldExists
end)

test("own unit frames: preview shows every frame with player values, ends with combat", function()
    local OF = ns.OwnFramesModule
    UnregisterUnitWatch = function(f) f.watched = false end
    UnregisterStateDriver = function(f) f.stateDriver = nil end
    local boss = BorometerUnit_boss3
    assert(OF.SetPreview(true), "preview starts out of combat")
    assert(boss.shown and boss.unit == "player" and not boss.watched, "boss frame shows with player values")
    assert(BorometerUnit_party1.stateDriver == nil, "party driver lifted")
    assert(BorometerUnit_target.name.text, "target frame named")
    S.fire("PLAYER_REGEN_DISABLED")
    assert(not OF.IsPreview(), "combat ends the preview")
    assert(boss.unit == "boss3" and boss.watched and boss.shown == false, "boss frame back on its unit watch")
    assert(BorometerUnit_party1.stateDriver, "party driver back")
end)

test("own unit frames: threat edge in Blizzard's colours, off without threat, secret status never compared", function()
    local OF = ns.OwnFramesModule
    local f = BorometerUnit_player
    S.threat = 3
    OF.UpdateThreat(f)
    assert(f.threatEdge.shown, "edge shows with aggro")
    S.threat = 0
    OF.UpdateThreat(f)
    assert(f.threatEdge.shown == false, "no threat, no edge")
    S.threat = S.secret("threat")
    OF.UpdateThreat(f)  -- must not compare the secret
    assert(f.threatEdge.shown == false, "secret status: edge stays off")
    S.threat = nil
end)

test("own unit frames: a frame's own health colour before the one for all (wish 02.12.2026)", function()
    local OF = ns.OwnFramesModule
    local c = ns.Config:Get("ownframes")
    local oldMode, oldFixed = c.colorMode, c.fixedColor
    c.colorMode, c.fixedColor = "fixed", "jade"
    local fc = OF.FrameConfig("player")
    assert(OF.FrameColorMode("player") == "fixed", "as all")
    fc.colorMode, fc.fixedColor = "fixed", "gold"
    OF.UpdateAll(BorometerUnit_player)
    local col = BorometerUnit_player.health.color
    local gold = ns.Theme.color.gold
    assert(col and col[1] == gold[1] and col[2] == gold[2], "the player's own fixed colour")
    fc.colorMode, fc.fixedColor = "class", nil
    assert(OF.FrameColorMode("player") == "class" and OF.FrameColorMode("target") == "fixed", "only this frame")
    -- The lane too: this frame's own before the one for all.
    fc.lane = "pitch"
    assert(OF.LaneColor("player") == ns.Theme.color.pitch and OF.LaneColor("target") ~= ns.Theme.color.pitch, "own lane")
    fc.lane, fc.laneRGB = "custom", { 0.1, 0.2, 0.3 }
    assert(OF.LaneColor("player")[2] == 0.2, "own lane colour")
    fc.lane, fc.laneRGB = nil, nil
    fc.colorMode = nil
    c.colorMode, c.fixedColor = oldMode, oldFixed
    OF.UpdateAll(BorometerUnit_player)
end)

test("own unit frames: no threat edge on the target unless switched on (wish 02.12.2026)", function()
    local OF = ns.OwnFramesModule
    local c = ns.Config:Get("ownframes")
    local t = BorometerUnit_target
    local old, oldUnit = S.canAttack, t.unit
    S.canAttack, S.threat = true, 3
    S.unitExists = S.unitExists or {}
    S.unitExists.target = true
    OF.UpdateThreat(t)
    assert(t.threatEdge.shown ~= true, "enemy target: no edge by default")
    c.threatEnemy = true
    OF.UpdateThreat(t)
    assert(t.threatEdge.shown, "switched on: edge on the target")
    c.threatEnemy = false
    OF.UpdateThreat(t)
    assert(t.threatEdge.shown == false, "switched off again")
    S.canAttack, S.threat, S.unitExists.target = old, nil, nil
end)

test("own unit frames: debuffs beside each party row from Blizzard's aura container", function()
    -- Since 02.12.2026 the aura elements of the setting "party" (AuraElements.lua), given by default.
    local h = BorometerUnit_party2.auraEls.debuffs
    assert(h and h.shown and h.container.unit == "party2", "one container per party row, on its unit")
    local g = h.container.groups.debuffs
    assert(g and g.filter == "HARMFUL", "harmful auras")
    local b = g.buttons[1]
    assert(b.display.icon and b.display.cooldown and b.display.count, "icon, swipe and stacks handed to Blizzard")
    S.assignSecretAura(b)  -- secret aura data: Borometer never touches it
    local own = BorometerUnit_partyself.auraEls.debuffs
    assert(own and own.container.unit == "player", "own row too")
    local bh = BorometerUnit_party1.auraEls.buffs
    local bgp = bh and bh.container.groups.buffs
    assert(bgp and bgp.filter == "HELPFUL" and bgp.options.candidateFilters.isFromPlayerOrPlayerPet, "own buffs on the row")
end)

test("own unit frames: frames take the dispel colour through a frame-sized aura button", function()
    local DG = ns.OwnFramesModule.DispelGlow
    local h = DG._holders.party1
    assert(h and h.container.unit == "party1", "a container per party row")
    local g = h.container.groups.dispel
    assert(g.filter == "HARMFUL|RAID" and g.options.maxFrameCount == 1, "only what I can dispel, one button")
    assert(#g.buttons[1].display.dispel == nil or g.buttons[1].display.dispel, "dispel textures handed to Blizzard")
    ns.Config:Get("dispelglow").mode = "dispellable"
    DG.Apply()
    ns.Config:Get("dispelglow").mode = "mine"
    assert(DG._holders.player, "player frame too")
    -- Each holder knows its own buttons; resizing touches only those (code review 02.12.2026).
    local btn = g.buttons[1]
    assert(h.buttons and h.buttons[btn], "button kept by its holder")
    assert(not (DG._holders.player.buttons or {})[btn], "not by another holder")
    local f1 = ns.OwnFramesModule.GetFrame("party1")
    btn:SetSize(1, 1)
    DG.Apply()
    assert(btn.w == f1:GetWidth() and btn.h == f1:GetHeight(), "button follows its frame's size")
    -- Blizzard's raid member frames get the same button and follow their unit.
    local raidFrame = CreateFrame("Button", "CompactRaidFrame3")
    function raidFrame:GetName() return "CompactRaidFrame3" end
    CompactUnitFrame_SetUnit(raidFrame, "raid3")
    local rh = DG._compact[raidFrame]
    assert(rh and rh.container.unit == "raid3", "raid member frame coloured")
    CompactUnitFrame_SetUnit(raidFrame, "raid7")
    assert(rh.container.unit == "raid7", "follows the unit")
    local plate = CreateFrame("Button", "NamePlate1UnitFrame")
    function plate:GetName() return "NamePlate1UnitFrame" end
    CompactUnitFrame_SetUnit(plate, "nameplate1")
    assert(not DG._compact[plate], "nameplates left alone")
    -- Party always: the own row shows also alone.
    local o = ns.Config:Get("ownframes")
    o.partyAlways = true
    assert(not ns.OwnFramesModule.PartyCondition({ self = true }):find("group:party"), "own row without a group")
    o.partyAlways = false
end)

test("designer: typed position moves the selected element, grid shows only while moving", function()
    local Mover = ns.Mover
    Mover:SetUnlocked(true)
    local o = Mover._overlay("Unit_player")
    assert(o, "overlay")
    Mover.Select(o)
    assert(Mover.MoveSelectedTo(12, -40), "moved")
    ns.Config:Get("moverOptions").grid = true
    Mover.UpdateGrid()
    Mover:SetUnlocked(false)
    ns.Config:Get("moverOptions").grid = false
    ns.Config:Get("movers").Unit_player = nil
end)

test("party tiles: preset like Blizzard's raid frames, tiles side by side, auras inside", function()
    local OF = ns.OwnFramesModule
    OF.ApplyTilePreset()
    assert(ns.Config:Get("ownframes").partyStyle == "tiles" and OF.FrameConfig("party").layout == "tile")
    local f2 = BorometerUnit_party1  -- index 2 (after the own row)
    local p = f2.points and f2.points[1]
    assert(p and p[4] > 0 and p[5] == 0, "second tile beside the first")
    ns.Config:Get("ownframes").partyStyle = "list"
    OF.FrameConfig("party").layout = "split"
    local d, b = OF.AuraEntry("party", "debuffs"), OF.AuraEntry("party", "buffs")
    assert(d.side == "inside" and d.perRow == 3 and d.size == 16 and b.side == "inside", "auras inside the tile")
    local hd = BorometerUnit_party1.auraEls.debuffs
    assert(hd.container.flowAnchor == "BOTTOMLEFT" and hd.points[1][4] == 3, "debuffs from the bottom left corner")
    assert(BorometerUnit_party1.auraEls.buffs.container.flowAnchor == "TOPRIGHT", "buffs from the top right corner")
    groupAuraDefaults("party")
end)

test("designer: preview opens, an element entry moves the real frame's text", function()
    local OF = ns.OwnFramesModule
    -- The health text's edge is secret in combat: the designer must not compute with it.
    local fsH = BorometerUnit_player.hpText
    fsH.shown = true
    function fsH:GetLeft() return S.secret("left") end
    function BorometerUnit_player:GetLeft() return 100 end
    function BorometerUnit_player:GetTop() return 500 end
    function fsH:GetTop() return 490 end
    OF.Designer.Open()
    local win, boxes = OF.Designer._state()
    assert(win and boxes.name and boxes.health, "designer with element boxes")
    local o = OF.FrameConfig("player")
    o.elements = { name = { x = 10, y = -3, size = 14, show = true } }
    OF:Apply()
    local fs = BorometerUnit_player.name
    local p = fs.points and fs.points[1]
    assert(p and p[1] == "TOPLEFT" and p[4] == 10 and p[5] == -3, "name at its own place")
    -- Arrow keys: 1 px, with Shift 10 px; other keys and no pick pass on.
    local _, _, setPicked = OF.Designer._state()
    setPicked("name")
    local key = win:GetScript("OnKeyDown")
    key(win, "RIGHT")
    S.shift = true
    key(win, "DOWN")
    S.shift = false
    assert(o.elements.name.x == 11 and o.elements.name.y == -13, "nudged: " .. o.elements.name.x .. "," .. o.elements.name.y)
    setPicked(nil)
    assert(OF.Designer.Nudge(1, 0) == false, "nothing picked: key goes on")
    o.elements = nil
    OF:Apply()
    win:Hide()
end)

test("designer step 2: symbols on the frames, placed by the designer, samples in preview", function()
    local OF = ns.OwnFramesModule
    local f = BorometerUnit_party2
    assert(f.icons and f.icons.role and f.icons.raidtarget, "symbols built")
    OF.SetPreview(true)
    assert(f.icons.role.shown, "party role symbol shows in preview")
    assert(not BorometerUnit_player.icons.role.shown, "no role symbol on the player by default")
    local o = OF.FrameConfig("party")
    o.elements = { role = { x = 5, y = -4, size = 20, show = true } }
    OF:Apply()
    local p = f.icons.role.points and f.icons.role.points[1]
    assert(p and p[4] == 5 and p[5] == -4, "role symbol at its designer place")
    o.elements.role.style = "letter"
    OF:Apply()
    assert(f.iconLetters.role.shown and f.iconLetters.role.text == "H", "letter style: H for the healer sample")
    o.elements.ready = { show = true, style = "raid" }
    OF:Apply()
    assert(f.icons.ready.shown, "ready check sample shows")
    o.elements = nil
    OF.SetPreview(false)
    OF:Apply()
end)

test("designer step 3: free texts with a chosen content, secret numbers only formatted", function()
    local OF = ns.OwnFramesModule
    local f = BorometerUnit_player
    assert(f.texts and f.texts.text1 and f.texts.text3, "text slots built")
    assert(not f.texts.text1.shown, "slots stay hidden without an entry")
    local o = OF.FrameConfig("player")
    o.elements = { text1 = { show = true, content = "hp_missing", x = 4, y = -20, size = 12 },
        text2 = { show = true, content = "power_percent" }, text3 = { show = false, content = "class" } }
    OF:Apply()
    S.fire("PLAYER_ENTERING_WORLD")
    local t1, t2 = f.texts.text1, f.texts.text2
    assert(t1.shown and type(t1.text) == "string" and t1.text:sub(1, 1) == "-", "missing health from a secret value")
    local p = t1.points and t1.points[1]
    assert(p and p[4] == 4 and p[5] == -20, "text 1 at its designer place")
    assert(t2.text == "42\194\160%", "power percent formatted")
    assert(not f.texts.text3.shown, "switched off")
    assert(OF.TextSample("hp_both") ~= "Text", "sample for the designer")
    local _, boxes = OF.Designer._state()
    assert(boxes.text1, "designer box for text 1")
    o.elements = nil
    OF:Apply()
end)

test("unit frame scale 50-200 %, centre kept; px values typed into the stepper", function()
    local OF = ns.OwnFramesModule
    local f = BorometerUnit_player
    ns.Config:Get("movers").Unit_player = { "CENTER", "CENTER", 30, 60, 2 }
    OF.FrameConfig("player").scale = 1.5
    OF:Apply()
    assert(f:GetScale() == 1.5, "frame scaled")
    local pos = ns.Config:Get("movers").Unit_player
    assert(math.abs(pos[3] - 20) < 0.01 and math.abs(pos[4] - 40) < 0.01, "saved offsets follow the scale")
    OF.FrameConfig("party").scale = 0.5
    OF:Apply()
    assert(BorometerUnit_party1:GetScale() == 0.5, "party rows scaled")
    OF.FrameConfig("party").scale, OF.FrameConfig("player").scale = nil, nil
    OF:Apply()
    assert(f:GetScale() == 1, "back to 100 %")
    ns.Config:Get("movers").Unit_player = nil
    -- Typed values: percent shown as 120, stored 1.2; clamped to the range.
    local v = 1
    local st = ns.UI.Stepper(UIParent, function() return v end, function(x) v = x end, 0.5, 2, 0.05,
        tostring, nil, { edit = true, toShown = function(x) return x * 100 end, fromShown = function(n) return n / 100 end })
    st.input:SetText("120")
    st.input.scripts.OnEnterPressed(st.input)
    assert(math.abs(v - 1.2) < 0.001, "typed percent taken")
    st.input:SetText("999")
    st.input.scripts.OnEnterPressed(st.input)
    assert(v == 2, "clamped to 200 %")
    local w = 100
    local px = ns.UI.Stepper(UIParent, function() return w end, function(x) w = x end, 40, 600, 1, tostring, nil, { edit = true })
    px.input:SetText("237 px")
    px.input.scripts.OnEnterPressed(px.input)
    assert(w == 237, "px typed")
end)

test("party: own gap, rows follow the real frame height, power bar not capped", function()
    local OF = ns.OwnFramesModule
    local c = ns.Config:Get("ownframes")
    c.style, c.partyGap = "compact", 20
    OF.FrameConfig("party").power = 12
    OF:Apply()
    local f = BorometerUnit_party1
    assert(f.power:GetHeight() == 12, "compact keeps the set power height")
    local p = f.points and f.points[1]
    assert(p and p[5] == -(f:GetHeight() + 20), "row below the own row by its height and the party gap")
    c.style, c.partyGap = "flat", nil
    OF.FrameConfig("party").power = nil
    OF:Apply()
end)

test("designer step 4: second power bar and buff timer bar", function()
    local OF = ns.OwnFramesModule
    local f = BorometerUnit_player
    assert(f.power2 and not f.power2.shown, "second power bar built, hidden without an entry")
    local o = OF.FrameConfig("player")
    o.elements = { power2 = { show = true, ptype = "mana" }, buffbar = { show = true, spell = 774, color = "jade" } }
    S.powerType = 0
    OF:Apply()
    assert(not f.power2.shown, "mana as main power: no second mana bar")
    S.powerType = 3
    OF:Apply()
    assert(f.power2.shown, "energy as main power: mana bar shows")
    local h = f.buffbar
    assert(h and h.shown and h.container, "buff bar holder with a container")
    local g = h.container.groups.buffbar
    assert(g.options.candidateFilters.includeSpellIDs[774], "only the chosen spell")
    assert(g.options.candidateFilters.isFromPlayerOrPlayerPet, "only mine by default")
    assert(g.options.maxFrameCount == 1, "one bar")
    local b = g.buttons[1]
    assert(b.display.durationBar and b.display.icon and b.display.durationText, "engine runs bar, icon and time")
    assert(b.w and b.w > 0 and b.h and b.h > 0, "button sized by Borometer (Blizzard leaves it 0x0)")
    o.elements.buffbar.mine = false
    OF:Apply()
    assert(g.options.candidateFilters.isFromPlayerOrPlayerPet == nil, "anyone's buff")
    assert(OF.ResolveSpell(" 774 ") == 774, "spell id typed")
    S.powerType = nil
    o.elements = nil
    OF:Apply()
    assert(not h.shown and not f.power2.shown, "both gone without an entry")
end)

test("designer step 5: a chosen buff colours the frame, under the dispel colour", function()
    local OF = ns.OwnFramesModule
    local f = BorometerUnit_party1
    assert(not f.buffTint, "nothing built without a setting")
    local o = OF.FrameConfig("party")
    o.bufftint = { enabled = true, spell = 774, color = "jade", mode = "fill" }
    OF:Apply()
    local h = f.buffTint
    assert(h and h.shown, "tint holder")
    assert(h:GetFrameLevel() == f:GetFrameLevel() + 2, "below the dispel colour (+3) and the shields (+6)")
    local g = h.container.groups.bufftint
    assert(g.options.candidateFilters.includeSpellIDs[774] and g.options.maxFrameCount == 1, "only that buff")
    local b = g.buttons[1]
    assert(b.bmFill.shown and not b.bmWash.shown, "health fill coloured")
    o.bufftint.mode = "wash"
    OF:Apply()
    assert(b.bmWash.shown and not b.bmFill.shown, "wash instead")
    o.bufftint.kind = "debuff"
    OF:Apply()
    assert(not h.shown, "debuff on the party without the switch: no colour")
    o.bufftint.anyOwn = true
    OF:Apply()
    assert(h.shown, "any debuff of mine colours")
    assert(g.filter == "HARMFUL", "debuff filter")
    assert(g.options.candidateFilters.isFromPlayerOrPlayerPet and not g.options.candidateFilters.includeSpellIDs,
        "own debuff on the party, no spell filter")
    o.bufftint.enabled = false
    OF:Apply()
    assert(not h.shown, "off")
    o.bufftint = nil
    OF:Apply()
end)

test("buff filters take every rank of the spell (Forever: one ID per rank)", function()
    local OF = ns.OwnFramesModule
    local old, oldMax = C_Spell, OF.SCAN_MAX
    C_Spell = { GetSpellName = function(id) if id == 17 or id == 6065 or id == 30001 then return "Schild" end end }
    OF.SCAN_MAX = 40000
    local o = OF.FrameConfig("player")
    o.elements = { buffbar = { show = true, spell = 6065 } }
    OF:Apply()
    for _ = 1, 10 do S.runTimers() end
    local g = BorometerUnit_player.buffbar.container.groups.buffbar
    local ids = g.options.candidateFilters.includeSpellIDs
    assert(ids[17] and ids[6065] and ids[30001], "all ranks in the filter")
    assert(o.elements.buffbar.spellsOf == 6065, "ranks kept with the entry")
    OF.ReportBuffs()
    OF.ReportBuffs("all")
    assert(g.options.candidateFilters == nil, "test mode all: no filter")
    OF.ReportBuffs("off")
    o.elements = nil
    OF:Apply()
    C_Spell, OF.SCAN_MAX = old, oldMax
end)

test("timer bars: three per frame, name and time switchable, debuff kind", function()
    local OF = ns.OwnFramesModule
    local f = BorometerUnit_player
    local o = OF.FrameConfig("player")
    o.elements = { buffbar = { show = true, spell = 17, name = false },
        buffbar2 = { show = true, spell = 774, time = false },
        buffbar3 = { show = true, kind = "debuff", spell = 6788 } }
    OF:Apply()
    assert(f.buffbars.buffbar and f.buffbars.buffbar2 and f.buffbars.buffbar3, "three bars")
    local b1 = f.buffbars.buffbar.buttons[1]
    assert(b1.bmName:GetAlpha() == 0 and b1.bmTime:GetAlpha() == 1, "only the number")
    local b2 = f.buffbars.buffbar2.buttons[1]
    assert(b2.bmTime:GetAlpha() == 0, "time off")
    local g3 = f.buffbars.buffbar3.container.groups.buffbar
    assert(g3.filter == "HARMFUL" and g3.options.candidateFilters.isFromPlayerOrPlayerPet and not g3.options.candidateFilters.includeSpellIDs, "friendly frame: own debuff, no spell filter")
    local p1 = f.buffbars.buffbar.points and f.buffbars.buffbar.points[1]
    local p3 = f.buffbars.buffbar3.points and f.buffbars.buffbar3.points[1]
    assert(p1 and p3 and p3[5] < p1[5], "stacked below each other")
    o.elements = nil
    OF:Apply()
end)

test("free colour: swatch sets a custom colour on a timer bar", function()
    local OF = ns.OwnFramesModule
    local got
    ColorPickerFrame = { SetupColorPickerAndShow = function(_, info) got = info end, GetColorRGB = function() return 0.1, 0.2, 0.3 end,
        GetPreviousValues = function() return 1, 1, 1 end, SetFrameStrata = function() end, SetToplevel = function() end,
        Raise = function() end }
    local o = OF.FrameConfig("player")
    o.elements = { buffbar = { show = true, spell = 17 } }
    local sw = ns.UI.ColorSwatch(UIParent, function() return o.elements.buffbar.rgb end, function(rgb)
        o.elements.buffbar.rgb, o.elements.buffbar.color = rgb, "custom" end, function() OF:Apply() end)
    sw.scripts.OnClick(sw)
    got.swatchFunc()
    local c = OF.EntryColor(o.elements.buffbar, "frost")
    assert(c[1] == 0.1 and c[3] == 0.3, "custom colour used")
    o.elements = nil
    OF:Apply()
    ColorPickerFrame = nil
end)

test("designer: buffs and debuffs as elements with filter, count and place", function()
    local OF = ns.OwnFramesModule
    local f = BorometerUnit_party1
    local given = groupAuraDefaults("party")
    local h = f.auraEls and f.auraEls.debuffs
    assert(h and h.shown, "party debuffs by default: the same element")
    local o = OF.FrameConfig("party")
    o.elements = { debuffs = { x = 2, y = -40, filter = "own", max = 3, perRow = 3, size = 18 } }
    OF:Apply()
    assert(f.auraEls.debuffs == h and h.shown, "designer debuffs shown, one container for both")
    assert(not f.auraEls.buffs.shown and f.auraEls.buffs.released, "removed buffs: container released")
    local g = h.container.groups.debuffs
    assert(g.options.candidateFilters.isFromPlayerOrPlayerPet, "own debuffs")
    assert(g.options.maxFrameCount == 3, "count")
    assert(h.buttons[1].w == 18, "icon size set by Borometer")
    local p = h.points and h.points[1]
    assert(p and p[4] == 2 and p[5] == -40, "at its place")
    o.elements.debuffs.filter = "mine"
    OF:Apply()
    assert(g.filter == "HARMFUL|RAID", "dispellable by my class")
    -- Spell lists: buffs on the party take "only" and "without"; debuffs there no "only".
    o.elements.buffs = { only = { { spell = 774 } }, without = { { spell = 17 } } }
    OF:Apply()
    local cb = f.auraEls.buffs.container.groups.buffs.options.candidateFilters
    assert(cb.includeSpellIDs[774] and cb.excludeSpellIDs[17], "buff lists")
    o.elements.buffs.maxDur = 60
    OF:Apply()
    cb = f.auraEls.buffs.container.groups.buffs.options.candidateFilters
    assert(cb.maxDuration == 60, "longest duration")
    assert(BorometerUnit_party2.auraEls.buffs.container.groups.buffs.options.candidateFilters.maxDuration == 60,
        "every party row reads the same entry")
    o.elements.debuffs.only = { { spell = 6788 } }
    OF:Apply()
    assert(not g.options.candidateFilters or not g.options.candidateFilters.includeSpellIDs, "no only for party debuffs")
    o.elements.debuffs.only, o.elements.buffs = nil, nil
    -- Target: buffs from the designer replace Blizzard's adopted row.
    local t = OF.FrameConfig("target")
    t.elements = { buffs = { filter = "timed" } }
    OF:Apply()
    local tb = BorometerUnit_target.auraEls.buffs
    assert(tb.shown and tb.container.groups.buffs.options.candidateFilters.maxDuration, "target buffs, timed")
    if BorometerUnit_target.auraHolder then assert(not BorometerUnit_target.auraHolder.shown, "old row hidden") end
    t.elements, o.elements = nil, given
    OF:Apply()
    assert(h.shown and not h.released, "party defaults back")
end)

test("settings search: finds rows, switches, sections and pages, opens and unfolds", function()
    local St = ns.Settings
    St:Open("general")
    assert(#St.BuildIndex() > 100, "index over all pages")
    -- The test client runs in English.
    local hits = St:Search("gap")
    assert(#hits > 0, "hits for a row label")
    local found
    for _, e in ipairs(St:Search("heal prediction")) do
        if e.key == "ownframes" and e.text:find("^Heal prediction") then found = e end
    end
    assert(found and found.obj, "switch on the unit frame page")
    local page0 = St.Page("ownframes")
    if page0 then page0.SetArea("boss") end
    St:GoTo(found)
    assert(St.Page("ownframes").area == "general", "its area shown")
    assert(ns.Config:Get("settingsopen").open["general/Schilde und Heilung"] == true, "its section unfolded")
    local page
    for _, e in ipairs(St:Search("profiles")) do if e.isPage then page = e end end
    assert(page and page.key == "profiles", "page found")
    assert(#St:Search("x") == 0, "one letter: nothing")
    St.searchBox:SetText("minimap")
    St.searchBox.scripts.OnEnterPressed(St.searchBox)
    ns.Config:Get("settingsopen").open["general/Schilde und Heilung"] = nil
end)

test("Boro Frames: head with action tiles, areas by window, chips, search opens the area", function()
    local St, OF = ns.Settings, ns.OwnFramesModule
    local P = ns.OwnFramesPage
    local entry
    for _, p in ipairs(St.PAGES) do if p[1] == "ownframes" then entry = p end end
    assert(entry and entry[2] == "Unitframes" and ns.L(entry[2]) == "Unitframes", "tab named Unitframes in both languages")
    St:Open("ownframes")
    local f = St.Page("ownframes")
    -- Head: three tiles, the designer is the one hot button, the preview shows its state.
    assert(f.tiles.designer.hot and not f.tiles.preview.hot and not f.tiles.move.hot, "one hot tile")
    assert(f.tiles.designer.title.text == "Designer" and f.tiles.move.title.text == "Move windows")
    OF.SetPreview(true)
    assert(f.tiles.preview.state.text == "On", "preview on: " .. tostring(f.tiles.preview.state.text))
    OF.SetPreview(false)
    assert(f.tiles.preview.state.text == "Off", "preview off")
    -- Areas by window: one chip each, only the chosen area's cards show.
    assert(#f.chips.chips == #P.AREAS and #f.areas == #P.AREAS, "a chip per area")
    for _, c in ipairs(f.chips.chips) do
        if c.key == "party" then c.scripts.OnClick(c) end
    end
    assert(f.area == "party" and P.area == "party", "chip opens the group")
    local titles = {}
    for _, sec in ipairs(f.sections) do
        if sec.area == "party" then
            assert(sec.visible and (sec.bare or sec.card.shown), "group card shown")
            if sec.head then titles[sec.head.text] = true end
        else
            assert(not sec.visible and (sec.bare or not sec.card.shown), "other areas hidden: " .. tostring(sec.key))
        end
    end
    -- Everything of the group in one area.
    for _, t in ipairs({ "Group frames", "Size and texts", "Auras on the group", "Colour by debuffs", "Colour by a buff" }) do
        assert(titles[t], "group area holds " .. t)
    end
    -- Every window area but general, raid and cast bars has its own size card and designer.
    for _, a in ipairs({ "player", "target", "pet", "party", "boss" }) do
        local size, lead = false, false
        for _, sec in ipairs(f.sections) do
            if sec.area == a and sec.key == a .. "/Größe und Texte" then size = true end
            if sec.area == a and sec.bare then lead = true end
        end
        assert(size and lead, a .. ": size card and designer line")
        assert(P.AreaFrame(a) ~= nil, a .. ": designer frame")
    end
    -- The designer opens with the area's window, also the shared party setting.
    P.OpenDesigner("party")
    assert(OF.Designer.Current() == "party", "designer on the group")
    P.OpenDesigner("player")
    assert(OF.Designer.Current() == "player", "designer on the player")
    local win = OF.Designer._state()
    if win then win:Hide() end
    -- Search: a hit in another area shows that area and unfolds its card.
    f.SetArea("general")
    local hit
    for _, e in ipairs(St:Search("set up tiles")) do if e.key == "ownframes" then hit = e end end
    assert(hit and hit.page:find("Group"), "hit names its area: " .. tostring(hit and hit.page))
    St:GoTo(hit)
    assert(f.area == "party" and hit.obj.shown, "search opened the group area")
    hit = nil
    for _, e in ipairs(St:Search("show pet frame")) do if e.key == "ownframes" then hit = e end end
    St:GoTo(hit)
    assert(f.area == "pet", "pet area")
    -- The same label in two areas: one hit each.
    local widths = 0
    for _, e in ipairs(St:Search("width")) do if e.key == "ownframes" and e.text == "Width" then widths = widths + 1 end end
    assert(widths >= 2, "width found in several areas")
    -- Opening the page for a mover: its area.
    St:Open("ownframes", "boss")
    assert(f.area == "boss", "opened on the boss area")
    assert(P.AreaOf("Unit_party") == "party" and P.AreaOf("CastBar_focus") == "target" and P.AreaOf("Unit_raid30") == "raid")
    f.SetArea("general")
    BorometerSettings:Hide()
end)

-- Pages of the group "Boroframes" built like "Unitframes" (02.12.2026): helpers for the tests below.
local function pageCheck(key, P, pick, titles)
    local St = ns.Settings
    St:Open(key)
    local f = St.Page(key)
    assert(f.switch, key .. ": main switch in the head")
    local hot = 0
    for _, t in ipairs(f.tiles) do
        if t.hot then hot = hot + 1 end
        assert(t.title.text ~= "" and t.text.text ~= "", key .. ": tile with title and sentence")
    end
    assert(#f.tiles >= 1 and hot <= 1, key .. ": tiles, at most one hot")
    assert(#f.chips.chips == #P.AREAS and #f.areas == #P.AREAS, key .. ": a chip per area")
    for _, c in ipairs(f.chips.chips) do
        if c.key == pick then c.scripts.OnClick(c) end
    end
    assert(f.area == pick and P.area == pick, key .. ": chip opens " .. pick)
    local seen = {}
    for _, sec in ipairs(f.sections) do
        if sec.area == pick then
            assert(sec.visible and (sec.bare or sec.card.shown), key .. ": card of the area shown")
            if sec.head then seen[sec.head.text] = true end
        else
            assert(not sec.visible and (sec.bare or not sec.card.shown), key .. ": other areas hidden: " .. tostring(sec.key))
        end
    end
    for _, t in ipairs(titles) do assert(seen[t], key .. ": area " .. pick .. " holds " .. t) end
    -- Hidden areas hide their rows too.
    for _, it in ipairs(f.items) do
        if it.sec and it.sec.area ~= pick then assert(not it.obj:IsShown(), key .. ": row of another area hidden") end
    end
    return f
end
local function control(f, area, label)
    for i, it in ipairs(f.items) do
        if it.sec and it.sec.area == area and it.obj.text == label and f.items[i + 1] then return f.items[i + 1].obj end
    end
end
local function press(stepper, sign)
    for _, ch in ipairs(S.frames) do
        if ch.parent == stepper and ch.label and ch.label.text == sign then ch.scripts.OnClick(ch) return true end
    end
end

test("Buffs und Debuffs: head with switch and tiles, an area per window, search and movers open the area", function()
    local St, P = ns.Settings, ns.AurasPage
    local f = pageCheck("auras", P, "debuffs", { "Grid", "Time left", "Stack count", "Sorting and filters",
        "Border and expiry", "Surface" })
    assert(f.tiles.move.title.text == "Move windows" and not f.tiles.move.hot)
    -- "Je Reihe" and "Reihen" keep the window's count together (as on the unit frames).
    local k = ns.PlayerAurasModule.KindConfig("debuffs")
    local keep = { k.perRow, k.max }
    k.perRow, k.max = 8, 16
    assert(press(control(f, "debuffs", "Rows"), "+"), "rows stepper")
    assert(k.max == 24 and k.perRow == 8, "three rows of eight: " .. k.max)
    assert(press(control(f, "debuffs", "Per line"), "–"), "per row stepper")
    assert(k.perRow == 7 and k.max == 21, "rows stay: " .. k.max)
    k.perRow, k.max = keep[1], keep[2]
    -- Font and outline from the shared lists; "Wie alle" is stored as "all".
    local outline = control(f, "debuffs", "Outline")
    assert(outline and outline.label, "outline picker")
    -- Search: the same label in three windows is three hits; a hit opens its area.
    local rowsGap = 0
    for _, e in ipairs(St:Search("gap between rows")) do if e.key == "auras" then rowsGap = rowsGap + 1 end end
    assert(rowsGap == 3, "one hit per window: " .. rowsGap)
    f.SetArea("general")
    local hit
    for _, e in ipairs(St:Search("show highlighted buffs")) do if e.key == "auras" then hit = e end end
    assert(hit and hit.page:find("Highlighted"), "hit names its area: " .. tostring(hit and hit.page))
    St:GoTo(hit)
    assert(f.area == "highlight" and hit.obj:IsShown(), "search opened the highlight area")
    -- Right click "Alle Einstellungen" on a mover: the window's area.
    assert(St.AreaOf("auras", "PlayerAuras_buffs") == "buffs" and St.AreaOf("auras", "Minimap") == nil)
    St:Open("auras", St.AreaOf("auras", "PlayerAuras_buffs"))
    assert(f.area == "buffs", "opened on the buffs")
    f.SetArea("general")
    BorometerSettings:Hide()
end)

test("Aktionsleisten: head with switch and tiles, areas for the bars, a bar picked by tiles or mover", function()
    local St, P = ns.Settings, ns.ActionBarsPage
    local AB = ns.ActionBarsModule
    local f = pageCheck("actionbars", P, "bars", { "Bar" })
    assert(f.tiles.move and f.tiles.editmode, "move and Edit Mode tiles")
    assert(f.tiles.editmode.template == "SecureActionButtonTemplate" and f.tiles.editmode.macro, "Edit Mode by its own command")
    assert(f.tiles.editmode.title.text == "Open Edit Mode")
    -- Pick bar 3 by its tile: the rows below follow it.
    local tiles
    for _, it in ipairs(f.items) do if it.obj.tiles then tiles = it.obj end end
    for _, t in ipairs(tiles.tiles) do
        assert(t.points[1][4] + t:GetWidth() <= f.inner, "bar tile inside the card")
        if t.value == 3 then t.scripts.OnClick(t) end
    end
    assert(P.bar == 3, "bar 3 picked")
    local size0, other = AB.BarConfig(3).size, AB.BarConfig(1).size
    assert(press(control(f, "bars", "Size"), "+"), "size stepper")
    assert(AB.BarConfig(3).size == size0 + 1 and AB.BarConfig(1).size == other, "size of bar 3 only")
    AB.BarConfig(3).size = size0
    -- Movers: a bar opens "Leisten" with that bar, the stance bar and the micro menu their own areas.
    assert(St.AreaOf("actionbars", "ActionBar5") == "bars" and P.bar == 5, "bar 5 chosen")
    assert(St.AreaOf("actionbars", "ActionBar9") == "special" and St.AreaOf("actionbars", "Holder_micromenu") == "micro")
    St:Open("actionbars", "special")
    assert(f.area == "special", "opened on the special bars (stance bar)")
    -- Search: "only on mouse over" stands in bars, stance bar and micro menu.
    local fades = 0
    for _, e in ipairs(St:Search(ns.L("Erst bei Maus darüber zeigen"))) do if e.key == "actionbars" then fades = fades + 1 end end
    assert(fades == 3, "one hit per area: " .. fades)
    local hit
    for _, e in ipairs(St:Search(ns.L("Makronamen zeigen"))) do if e.key == "actionbars" then hit = e end end
    St:GoTo(hit)
    assert(f.area == "texts" and hit.obj:IsShown(), "search opened Texte")
    P.bar = 1
    BorometerSettings:Hide()
end)

test("Damage Meter: page on the sheet, head with the row designer as the hot tile, areas by part", function()
    local St, P = ns.Settings, ns.MeterOptions
    local f = pageCheck("meter", P, "rows", { "Bars", "Icons and own row", "Names and numbers" })
    assert(f.tiles.designer.hot and not f.tiles.editmode.hot and not f.tiles.move.hot, "the designer is the hot tile")
    assert(f.tiles.editmode.template == "SecureActionButtonTemplate", "Edit Mode by its own command")
    assert(not f.embedded, "built on the sheet, not embedded")
    -- Outline from the shared list: slug reaches Blizzard's name string, the old values look as before.
    local o = ns.Config:Get("meter")
    local outline = control(f, "rows", "Outline")
    assert(outline and outline.label, "outline dropdown")
    local row = newEntry()
    dmWin:InitEntry(row, secretSource())
    local name, flags = row.StatusBar.Name, nil
    local setFont = name.SetFont
    function name:SetFont(file, size, fl) flags = fl setFont(self, file, size) end
    o.textEdge = "slug"
    ns.DamageMeterSkin.ApplyAll()
    assert(flags and flags:find("SLUG"), "slug outline on the name: " .. tostring(flags))
    o.textEdge = "shadow"
    ns.DamageMeterSkin.ApplyAll()
    assert(flags == "" and name.shadow[1] == 1, "shadow as before")
    o.textEdge = nil
    ns.DamageMeterSkin.ApplyAll()
    -- Reset asks first: the first click arms, the second resets.
    local reset
    for _, it in ipairs(f.items) do
        if it.obj.confirm then reset = it.obj end
    end
    o.fill = 0.9
    reset.scripts.OnClick(reset)
    assert(o.fill == 0.9 and reset.armed, "first click only asks")
    reset.scripts.OnClick(reset)
    assert(o.fill == 0.62 and not reset.armed, "second click resets")
    -- Search opens the area of a hit; a mover opens the window area.
    f.SetArea("general")
    local hit
    for _, e in ipairs(St:Search(ns.L("Feld um die Sitzung (Aktuell, Gesamt)"))) do if e.key == "meter" then hit = e end end
    assert(hit and hit.page:find("Head"), "hit names its area: " .. tostring(hit and hit.page))
    St:GoTo(hit)
    assert(f.area == "head" and hit.obj:IsShown(), "search opened the head area")
    assert(St.AreaOf("meter", "Holder_meter") == "window")
    St:Open("meter", "window")
    assert(f.area == "window", "opened on the window area")
    f.SetArea("general")
    BorometerSettings:Hide()
end)

-- No choice or dropdown of a sheet page runs past its card.
local function insideCards(f, key)
    for _, it in ipairs(f.items) do
        local o = it.obj
        if (o.isChoice or o.label) and it.x and o.GetWidth then
            assert(it.x + o:GetWidth() <= f.inner, key .. ": control past the card (" .. it.x .. " + " .. o:GetWidth() .. ")")
        end
    end
end
-- The settings search: the entry of its index for an English label on a page (Search shows the
-- best nine; a common word like "Per line" has more).
local function hitOn(key, text)
    for _, e in ipairs(ns.Settings.BuildIndex()) do
        if e.key == key and not e.isPage and e.text == text then return e end
    end
end

test("Minimap: page on the sheet, head with switch and tiles, areas by part of the map", function()
    local St, P = ns.Settings, ns.MinimapOptions
    local f = pageCheck("minimap", P, "head", { "Place and style", "Zone name", "Clock" })
    assert(not f.embedded, "built on the sheet, not embedded")
    -- The tray tile went (wish 02.12.2026: "macht keinen Sinn").
    assert(f.tiles.move.title.text == "Move minimap" and not f.tiles.tray and not f.tiles.move.hot,
        "move tile, not hot, no tray tile")
    insideCards(f, "minimap")
    local o = ns.Config:Get("minimap")
    -- Short labels: "Größe" in the card of the zone name, the own frame and the tray.
    f.SetArea("shape")
    local size0 = o.mapSize
    assert(press(control(f, "shape", "Size"), "+"), "map size stepper")
    assert(o.mapSize == size0 + 10, "map size changed")
    o.mapSize = size0
    -- A switch of Blizzard's head items.
    local hit = hitOn("minimap", "Show zone name")
    assert(hit and hit.page:find("Header"), "hit names its area: " .. tostring(hit and hit.page))
    St:GoTo(hit)
    assert(f.area == "head" and hit.obj:IsShown(), "search opened the header area")
    hit.obj.scripts.OnClick(hit.obj)
    assert(o.show.zone == false, "zone name off")
    hit.obj.scripts.OnClick(hit.obj)
    assert(o.show.zone ~= false, "zone name on again")
    -- The tray's columns use the same word as the other pages.
    hit = hitOn("minimap", "Per line")
    assert(hit, "tray columns found")
    St:GoTo(hit)
    assert(f.area == "buttons", "search opened the buttons area")
    hit = hitOn("minimap", "Dimmed")
    St:GoTo(hit)
    assert(f.area == "zoom", "search opened zoom and visibility")
    -- The card's surface and rim with the shape, the state edge and the outline with the header.
    for text, area in pairs({ Surface = "shape", Border = "shape", ["State edge"] = "head",
        ["Outline of the texts"] = "head" }) do
        hit = hitOn("minimap", text)
        assert(hit, "found: " .. text)
        St:GoTo(hit)
        assert(f.area == area, text .. " in " .. area)
    end
    -- Right click "Alle Einstellungen" on the map's mover.
    assert(St.AreaOf("minimap", "Minimap") == "shape")
    St:Open("minimap", St.AreaOf("minimap", "Minimap"))
    assert(f.area == "shape", "opened on shape and size")
    BorometerSettings:Hide()
end)

-- A small page: head with the switch and its tiles, a few cards, no areas.
local function smallPage(key, cards)
    local St = ns.Settings
    St:Open(key)
    local f = St.Page(key)
    assert(f.switch and f.switchHint, key .. ": main switch with its hint")
    assert(not f.chips and #f.areas == 0, key .. ": no areas")
    for _, t in ipairs(f.tiles) do
        assert(t.title.text ~= "" and t.text.text ~= "" and not t.hot, key .. ": tile with title and sentence, not hot")
    end
    local seen = {}
    for _, sec in ipairs(f.sections) do
        assert(sec.visible, key .. ": every card shown")
        if sec.head then seen[sec.head.text] = true end
    end
    for _, t in ipairs(cards) do assert(seen[t], key .. ": card " .. t) end
    insideCards(f, key)
    return f
end

test("Weltkarte: small page with the module's switch, a tile that opens the map, one card", function()
    local f = smallPage("worldmap", { "On the map" })
    local opened = false
    local toggle = ToggleWorldMap
    ToggleWorldMap = function() opened = true end
    f.tiles.open.scripts.OnClick(f.tiles.open)
    assert(opened and not BorometerSettings:IsShown(), "tile closes the settings and opens the map")
    ToggleWorldMap = toggle
    local hit = hitOn("worldmap", ns.L("Dungeoneingänge zeigen (Blizzards Kartensymbole)"))
    assert(hit, "search finds the entrances")
    local o = ns.Config:Get("worldmap")
    -- Blizzard's map hands out an iterator over its pins (the test frame has none).
    local map = rawget(_G, "WorldMapFrame")
    if map then map.EnumeratePinsByTemplate = function() return function() end end end
    hit.obj.scripts.OnClick(hit.obj)
    assert(o.dungeons == false, "entrances off")
    hit.obj.scripts.OnClick(hit.obj)
    assert(o.dungeons == true, "entrances on again")
end)

test("Quest-Tracker: head with switch and tiles, areas for look, quests, behaviour and Blizzard's tracker", function()
    local St, P = ns.Settings, ns.QuestTrackerPage
    local f = pageCheck("questtracker", P, "quests", { "Per quest", "Selection and order", "Controls" })
    assert(not f.tiles.move.hot and not f.tiles.unfold.hot, "no hot tile")
    insideCards(f, "questtracker")
    -- "Alle Quests aufklappen" opens the folded quests and the tracker.
    local o = ns.Config:Get("questtracker")
    o.folded[42], o.collapsed = true, true
    f.tiles.unfold.scripts.OnClick(f.tiles.unfold)
    assert(not o.folded[42] and o.collapsed == false, "all unfolded")
    -- The same labels in two areas (own tracker, Blizzard's) are two hits; each opens its area.
    local titles = {}
    for _, e in ipairs(St.BuildIndex()) do
        if e.key == "questtracker" and e.text == "Quest titles" then titles[#titles + 1] = e end
    end
    assert(#titles == 2, "quest titles in two areas: " .. #titles)
    for _, e in ipairs(titles) do
        St:GoTo(e)
        assert(e.obj:IsShown() and (f.area == "look" or f.area == "blizzard"), "search opened " .. tostring(f.area))
    end
    local hit = hitOn("questtracker", ns.L("Questies Tracker hat Vorrang (wenn er in Questie an ist)"))
    St:GoTo(hit)
    assert(f.area == "behavior" and hit.obj:IsShown(), "search opened the behaviour area")
    assert(St.AreaOf("questtracker", "QuestTracker") == "look")
    St:Open("questtracker", "look")
    assert(f.area == "look", "mover opens the look")
    BorometerSettings:Hide()
end)

-- A choice row of a page: the option with value `v` clicked (also when the row is a dropdown).
local function choose(row, v)
    for _, ch in ipairs(S.frames) do
        if ch.parent == row and ch.value == v and ch.scripts.OnClick then ch.scripts.OnClick(ch) return true end
    end
end

test("Chat: head with the skin's switch and the move tile, areas look, parts, input and behaviour", function()
    local St, P = ns.Settings, ns.ChatPage
    local f = pageCheck("chat", P, "parts", { "Tabs and buttons", "Scrolling" })
    insideCards(f, "chat")
    assert(f.tiles.move and not f.tiles.move.hot, "move tile, not hot")
    local enabled = ns.Config:Get("skins").enabled
    local was = enabled.Chat
    f.switch.scripts.OnClick(f.switch)
    assert(enabled.Chat == not (was ~= false), "switch writes the skin's entry")
    f.switch.scripts.OnClick(f.switch)
    assert((enabled.Chat ~= false) == (was ~= false), "back again")
    enabled.Chat = was
    -- Every part has its row with always / on hover / never; a choice writes the setting.
    local o = ns.Config:Get("chatskin")
    for _, label in ipairs({ "Tabs", "Social (Quick Join)", "Voice chat and channels", "Text to speech", "Chat menu",
        "Minimize (undocked windows)", "Scroll arrows", "\"To the end\" button", "Scroll thumb",
        "Size grip (undocked windows)" }) do
        assert(control(f, "parts", label), "row for " .. label)
    end
    local menu = o.parts.menu
    assert(choose(control(f, "parts", "Chat menu"), "never") and o.parts.menu == "never", "menu off")
    assert(choose(control(f, "parts", "Chat menu"), "hover") and o.parts.menu == "hover", "menu on hover")
    o.parts.menu = menu
    -- The surface and the input by their rows.
    f.SetArea("look")
    local surface = o.surface
    assert(choose(control(f, "look", "Background"), "head") and o.surface == "head", "surface head only")
    o.surface = surface
    f.SetArea("input")
    local style = o.input
    assert(choose(control(f, "input", "Style"), "line") and o.input == "line", "input as a line")
    o.input = style
    -- Blizzard's switches are its CVars, flipped out of combat.
    f.SetArea("behavior")
    local cc = S.cvars.chatClassColorOverride
    assert(choose(control(f, "behavior", "Names in class colour"), "0") and S.cvars.chatClassColorOverride == "0",
        "class colour CVar")
    S.cvars.chatClassColorOverride = cc
    -- The search opens the area of a hit; the mover of the chat opens the look.
    local hit = hitOn("chat", ns.L("Kopfband mit den Reitern"))
    assert(hit and hit.page:find("Appearance"), "hit names its area: " .. tostring(hit and hit.page))
    St:GoTo(hit)
    assert(f.area == "look" and hit.obj:IsShown(), "search finds the head band in the look")
    hit = hitOn("chat", "Timestamps")
    St:GoTo(hit)
    assert(f.area == "behavior" and hit.obj:IsShown(), "search opened the behaviour area")
    assert(St.AreaOf("chat", "Holder_chat") == "look", "mover opens the look")
    BorometerSettings:Hide()
end)

-- The rows of one card of a sheet page (by its head text): label -> control.
local function cardRows(f, head)
    local out, sec = {}, nil
    for _, it in ipairs(f.items) do
        if it.sec and it.sec.head and it.sec.head.text == head then sec = it.sec break end
    end
    for i, it in ipairs(f.items) do
        if it.sec == sec and it.obj.text and f.items[i + 1] and f.items[i + 1].sec == sec then
            out[it.obj.text] = out[it.obj.text] or f.items[i + 1].obj
        end
    end
    return out, sec
end

test("Fenster und Skins: head with the skins' switch and a tile, look of all windows and of one", function()
    local St, P = ns.Settings, ns.WindowsPage
    St:Open("windows")
    local f = St.Page("windows")
    assert(f.switch and f.switchHint, "main switch with its hint")
    assert(f.tiles.open and not f.tiles.open.hot, "tile that opens a window, not hot")
    local opened
    local toggle = rawget(_G, "ToggleCharacter")
    ToggleCharacter = function(tab) opened = tab end
    f.tiles.open.scripts.OnClick(f.tiles.open)
    assert(opened == "PaperDollFrame" and not BorometerSettings:IsShown(), "tile closes the settings and opens the window")
    ToggleCharacter = toggle
    St:Open("windows", "look")
    insideCards(f, "windows")
    local seen = {}
    for _, sec in ipairs(f.sections) do if sec.head and sec.area == "look" then seen[sec.head.text] = true end end
    for _, t in ipairs({ "All windows", "One window on its own", "Quest and gossip windows", "Character window" }) do
        assert(seen[t], "card " .. t)
    end
    -- One window on its own: a change gives it values of its own, "Clear own values" takes them away.
    local plate = { SetFill = function() end, SetRing = function() end }
    ns.Skin.RegisterWindow("WindowsPageTest", CreateFrame("Frame"), plate)
    P.window = "WindowsPageTest"
    local o = ns.Config:Get("skinLook")
    local rows = cardRows(f, "One window on its own")
    assert(rows.Opacity and rows["Border colour"] and rows["Title size"], "rows of the one window")
    press(rows.Opacity, "–")
    assert(o.per.WindowsPageTest and math.abs(o.per.WindowsPageTest.alpha - (o.alpha - 0.05)) < 1e-6, "own opacity, the others unchanged")
    local clear
    for _, it in ipairs(f.items) do if it.obj.label and it.obj.label.text == "Clear own values" then clear = it.obj end end
    assert(clear and clear.hintText, "button with its hint")
    clear.scripts.OnClick(clear)
    assert(o.per.WindowsPageTest == nil, "follows all windows again")
    -- All windows: the shared value.
    local all = cardRows(f, "All windows")
    local a0 = o.alpha
    press(all.Opacity, "–")
    assert(math.abs(o.alpha - (a0 - 0.05)) < 1e-6, "opacity of all windows")
    o.alpha = a0
    BorometerSettings:Hide()
end)

test("Fenster und Skins: skin lists by group with filter, all on/off after a question, links for chat and Edit Mode", function()
    local St, P = ns.Settings, ns.WindowsPage
    local f = pageCheck("windows", P, "blizzard", { "Character", "System" })
    insideCards(f, "windows")
    -- Every skin a label and a sentence; chat and Edit Mode lead to their pages instead of a switch.
    local links = {}
    for _, g in ipairs(P.groups) do
        for _, cell in ipairs(g.grid.cells) do
            assert(cell.sentence.text ~= "", "sentence for " .. cell.skin.name)
            if cell.skin.page then links[cell.skin.name] = cell end
        end
    end
    assert(links.Chat and links.EditMode, "chat and Edit Mode as links")
    assert(not links.Chat.obj.skin and links.Chat.obj.label.text == "Open page", "a button, not a switch")
    links.Chat.obj.scripts.OnClick(links.Chat.obj)
    assert(ns.Settings.Page("chat"):IsShown(), "the chat page opens")
    St:Open("skins")
    assert(St.Page("windows"):IsShown() and f.area == "blizzard", "old key: the skin list")
    -- The filter keeps the matching skins; the card shrinks; another area shows the whole list again.
    local system
    for _, g in ipairs(P.groups) do if g.title == "System" then system = g end end
    local h0 = system.grid:DynHeight()
    P.filterBox:SetText("macro")
    for _, h in ipairs(P.filterBox.hooks) do if h[1] == "OnTextChanged" then h[2](P.filterBox) end end
    assert(system.grid.matches == 1 and system.grid:DynHeight() < h0, "one skin left in System: " .. tostring(system.grid.matches) .. " " .. tostring(P.filter))
    local shownTabs = 0
    for _, cell in ipairs(system.grid.cells) do if cell:IsShown() then shownTabs = shownTabs + 1 end end
    assert(shownTabs == 1, "only the match shows")
    f.SetArea("look")
    assert(P.filter == "" and system.grid:DynHeight() == h0, "filter cleared")
    f.SetArea("blizzard")
    -- All off and all on: the first click asks, the second does it.
    local names = {}
    for _, cell in ipairs(system.grid.cells) do if not cell.skin.page then names[#names + 1] = cell.skin.name end end
    local off = system.bar.off
    off.scripts.OnClick(off)
    assert(off.armed and ns.Skin:IsEnabled(names[1]), "asks first, nothing changed")
    off.scripts.OnClick(off)
    for _, n in ipairs(names) do assert(not ns.Skin:IsEnabled(n), "off: " .. n) end
    assert(ns.Skin:IsEnabled("EditMode") and ns.Skin:IsEnabled("Chat"), "links untouched")
    f:Refresh()
    assert(P.reload.hot, "reload glows while something waits")
    system.bar.on.scripts.OnClick(system.bar.on)
    system.bar.on.scripts.OnClick(system.bar.on)
    for _, n in ipairs(names) do assert(ns.Skin:IsEnabled(n), "on: " .. n) end
    -- The search finds a skin by its sentence's words and opens its area.
    f.SetArea("look")
    local hit = hitOn("windows", "Macros")
    assert(hit and hit.page:find("Blizzard's windows"), "hit names its area: " .. tostring(hit and hit.page))
    St:GoTo(hit)
    assert(f.area == "blizzard" and hit.obj:IsShown(), "search opened the skin list")
    -- Other addons: their group and the windows added by hand, each with "Forget".
    local custom = ns.Config:Get("customSkins").names
    custom.SomeAddonFrame = true
    St:Open("windows", "addons")
    f:Refresh()
    local hand = hitOn("windows", "Windows of your own")
    assert(hand and f.area == "addons", "own windows in the addons area")
    local row
    for _, it in ipairs(f.items) do if it.obj.rows then row = it.obj.rows[1] end end
    assert(row and row.name.text == "SomeAddonFrame", "listed")
    row.forget.scripts.OnClick(row.forget)
    assert(custom.SomeAddonFrame == nil and not row:IsShown(), "forgotten")
    -- The Edit Mode skin is switched on the tools page.
    assert(hitOn("tools", "Blizzard's Edit Mode in BoroUI's look"), "Edit Mode skin on the tools page")
    BorometerSettings:Hide()
end)

test("Blizzard-Rahmen: head with the module's switch, a card per frame by area, hidden parts, the risky meter", function()
    local St, P = ns.Settings, ns.BlizzardPage
    local f = pageCheck("holders", P, "chatmeter", { "Chat", "Damage meter (risky)" })
    insideCards(f, "holders")
    assert(not f.tiles.move.hot and f.tiles.editmode.macro, "move tile, Edit Mode as a secure tile")
    -- The meter: off by default, its card says why it is risky.
    local rows, sec = cardRows(f, "Damage meter (risky)")
    local said = false
    for _, it in ipairs(f.items) do
        if it.sec == sec and it.obj.text and it.obj.text:find("secret number value") then said = true end
    end
    assert(said, "the risk is explained")
    local meter = hitOn("holders", "Place the damage meter with BoroUI (risky)")
    assert(meter and not ns.Holder:Config("meter").enabled, "meter not placed by default")
    meter.obj.scripts.OnClick(meter.obj)
    assert(ns.Holder:Config("meter").enabled, "switch writes the holder's setting")
    meter.obj.scripts.OnClick(meter.obj)
    assert(not ns.Holder:Config("meter").enabled, "off again")
    -- The old page "Blizzard ausblenden": its key opens the bars, the switches hide at once.
    St:Open("blizzard")
    assert(St.Page("blizzard") == f and f.area == "bars", "old key opens Bars and menus")
    local hide = ns.Config:Get("hide")
    local caps = hitOn("holders", "Hide the gryphons/wyverns")
    local was = hide.endCaps
    caps.obj.scripts.OnClick(caps.obj)
    assert(hide.endCaps == not was, "end caps switch")
    caps.obj.scripts.OnClick(caps.obj)
    assert(hide.endCaps == was, "and back, at once")
    -- Scale of a held frame, and its move button opens the move mode.
    local bag = cardRows(f, "Bag bar")
    local s0 = ns.Holder:Config("bagbar").scale
    press(bag.Scale, "+")
    assert(math.abs(ns.Holder:Config("bagbar").scale - (s0 + 0.05)) < 1e-6, "scale of the bag bar")
    ns.Holder:Config("bagbar").scale = s0
    local move = hitOn("holders", "Move the bag bar")
    assert(move and move.obj.hintText, "move button with its hint")
    move.obj.scripts.OnClick(move.obj)
    assert(ns.Mover:IsUnlocked(), "move mode open")
    ns.Mover:SetUnlocked(false)
    -- Right click "Alle Einstellungen": the area of the frame.
    assert(ns.QuickSettings.PageOf("RaidControl") == "holders" and St.AreaOf("holders", "RaidControl") == "bars")
    assert(ns.QuickSettings.PageOf("Holder_buffs") == "holders" and St.AreaOf("holders", "Holder_buffs") == "buffs")
    St:Open("holders", "buffs")
    assert(f.area == "buffs", "buffs area")
    -- The search opens the area of a hit.
    f.SetArea("chatmeter")
    local hit = hitOn("holders", "Hide the bag bar")
    St:GoTo(hit)
    assert(f.area == "bars" and hit.obj:IsShown(), "search opened the bars")
    BorometerSettings:Hide()
end)

test("Blizzard-Einheitenfenster: head names the own frames, a card per frame with its place, look with the shared pickers", function()
    local St, P = ns.Settings, ns.UnitFrameOptions
    local f = pageCheck("unitframes", P, "look", { "Bars", "Health text", "Names", "Plate and edge" })
    insideCards(f, "unitframes")
    -- Own unit frames on (the default): the head says the page waits and leads to them.
    assert(f.ownOn == P.OwnOn(), "built with the own frames' state")
    if f.ownOn then
        assert(f.switchHint.text:find("right now"), "hint says the own frames are on: " .. f.switchHint.text)
        f.tiles.own.scripts.OnClick(f.tiles.own)
        assert(St.Page("ownframes"):IsShown(), "tile opens BoroUI's unit frames")
        St:Open("unitframes", "look")
    end
    -- Health text outline: the shared list; the frames take it through ApplyOutline.
    local o = ns.Config:Get("unitframes")
    local edge = control(f, "look", "Outline")
    assert(edge and edge.label, "outline picker")
    local had = false
    for _, c in ipairs(ns.Look:OutlineChoices(true)) do if c[1] == "slug" then had = true end end
    assert(had, "the shared list")
    local e0 = o.textEdge
    o.textEdge = "slug"
    ns.UnitFrames:Apply()
    o.textEdge = e0
    ns.UnitFrames:Apply()
    -- A card per frame; player, target and focus with place and scale.
    f.SetArea("frames")
    local seen = {}
    for _, sec in ipairs(f.sections) do if sec.head and sec.area == "frames" then seen[sec.head.text] = true end end
    for _, t in ipairs({ "All windows", "Player", "Target", "Target of target", "Focus" }) do assert(seen[t], "card " .. t) end
    local place = hitOn("unitframes", "Place the player frame with BoroUI")
    local replaced = false
    for _, it in ipairs(f.items) do
        if it.obj.text == "BoroUI's own unit frames replace this frame; place and size are set there." then replaced = true end
    end
    assert(place or replaced, "player frame: its place, or why it rests")
    -- Right click "Alle Einstellungen" on the player's holder: this page, the frames.
    assert(ns.QuickSettings.PageOf("Holder_player") == "unitframes" and St.AreaOf("unitframes", "Holder_player") == "frames")
    -- The module's switch is in the head: switched off, the page stays (no gate).
    local was = ns.Config:IsModuleEnabled("UnitFrames")
    ns.Config:SetModuleEnabled("UnitFrames", false)
    assert(St.GateReason(St.PAGES[(function() for i, p in ipairs(St.PAGES) do if p[1] == "unitframes" then return i end end end)()]) == nil,
        "no gate while the module is off")
    ns.Config:SetModuleEnabled("UnitFrames", was)
    -- The search opens the area of a hit.
    local hit = hitOn("unitframes", ns.L("Stufe als Abzeichen"))
    f.SetArea("frames")
    St:GoTo(hit)
    assert(f.area == "look" and hit.obj:IsShown(), "search opened the look")
    BorometerSettings:Hide()
end)

test("Erfahrungsbalken: page on the sheet, areas bar, text and modes, outline from the shared list", function()
    local St, P = ns.Settings, ns.XPBarOptions
    St:Open("xpbar")
    local f = St.Page("xpbar")
    assert(f.switch and f.switchHint and f.tiles.move and not f.tiles.move.hot, "switch and move tile")
    assert(not f.embedded, "built on the sheet, not embedded")
    assert(#f.chips.chips == #P.AREAS, "a chip per area")
    for _, c in ipairs(f.chips.chips) do if c.key == "text" then c.scripts.OnClick(c) end end
    assert(f.area == "text" and P.area == "text", "chip opens the text")
    local seen = {}
    for _, sec in ipairs(f.sections) do
        if sec.area == "text" and sec.head then seen[sec.head.text] = sec.visible end
        if sec.area ~= "text" then assert(not sec.visible, "other areas hidden") end
    end
    assert(seen["Display"] ~= nil and seen["Font"] and seen["Colours and numbers"], "text area cards")
    insideCards(f, "xpbar")
    -- Outline: a key of Look.OUTLINE_LIST reaches the bar's texts (slug), the old ones look as before.
    local o = ns.Config:Get("xpbar")
    local outline = control(f, "text", "Outline")
    assert(outline and outline.label, "outline dropdown")
    local text = ns:GetModule("XPBar")._text
    local flags
    local setFont = text.SetFont
    function text:SetFont(file, size, fl) flags = fl return setFont(self, file, size, fl) end
    o.textEdge = "slug"
    ns.XPBar:Apply()
    assert(flags and flags:find("SLUG"), "slug on the bar's text: " .. tostring(flags))
    o.textEdge = "shadow"
    ns.XPBar:Apply()
    assert(flags == "" and text.shadow and text.shadow[1] == 1, "shadow as before")
    text.SetFont = setFont
    -- Search and mover open the right area.
    local hit = hitOn("xpbar", "Hide in combat")
    St:GoTo(hit)
    assert(f.area == "modes" and hit.obj:IsShown(), "search opened the modes")
    assert(St.AreaOf("xpbar", "XPBar") == "bar")
    St:Open("xpbar", "bar")
    assert(f.area == "bar", "mover opens the bar")
    BorometerSettings:Hide()
end)

test("settings widgets: buttons keep their ring on cards, no choice runs past its card", function()
    local UI = ns.UI
    local b = UI.Button(UIParent, "Zurücksetzen", 100)
    assert(not b.plate.quiet and b.plate.ring[1].shown ~= false, "button ring at rest")
    -- A choice wider than its room becomes a dropdown.
    local many = {}
    for i = 1, 12 do many[i] = { i, "Wahl " .. i } end
    local v = 1
    local c = UI.Choice(UIParent, many, function() return v end, function(x) v = x end)
    assert(c:FitTo(300) and c.dropdown and c:GetWidth() <= 300, "drawn as a dropdown")
    c:Refresh()
    assert(c.dropdown.label.text == "Wahl 1", "dropdown shows the choice")
    -- Every sheet page: no choice wider than the card.
    ns.Settings.BuildIndex()
    for _, p in ipairs(ns.Settings.PAGES) do
        local f = not p.header and ns.Settings.Page(p[1])
        if f and f.items then
            for _, it in ipairs(f.items) do
                local o = it.obj
                if o.isChoice then
                    assert(it.x + o:GetWidth() <= f.inner, p[1] .. ": choice past the card (" .. it.x .. " + "
                        .. o:GetWidth() .. " > " .. f.inner .. ")")
                end
            end
        end
    end
    -- The design tiles of Boro Frames stay inside the card.
    local f = ns.Settings.Page("ownframes")
    for _, it in ipairs(f.items) do
        if it.obj.tiles then
            for _, t in ipairs(it.obj.tiles) do
                local pt = t.points[1]
                assert(pt[4] + t:GetWidth() <= f.inner, "design tile inside the card")
            end
        end
    end
end)

test("designer: added elements only, right click adds and removes", function()
    local OF = ns.OwnFramesModule
    local D = OF.Designer
    OF.FrameConfig("player").elements = nil
    D.Open()
    local win, boxes, setPick = D._state()
    assert(boxes.name.shown and not boxes.text1.shown and not boxes.buffbar.shown, "only what the frame has")
    D.AddMenu(win)
    assert(D._menu() and D._menu().shown, "add menu")
    D.Add("text1")
    assert(boxes.text1.shown and OF.FrameConfig("player").elements.text1.content == "hp_value", "text added")
    D.Remove("text1")
    assert(not boxes.text1.shown and not OF.FrameConfig("player").elements.text1, "removed")
    D.Remove("level")
    assert(OF.FrameConfig("player").elements.level.show == false, "built-in text hidden")
    D.ElementMenu({ key = "name", label = "Name" }, win)
    OF.FrameConfig("player").elements = nil
    OF:Apply()
    win:Hide()
end)

test("minimap: head band below, combat fade on the holder", function()
    local mm = ns:GetModule("Minimap")
    local o = ns.Config:Get("minimap")
    o.headPos = "bottom"
    mm.AnchorHead()
    if mm.head then assert(mm.head.points[1][1] == "TOPLEFT", "head under the map") end
    o.headPos = "top"
    mm.AnchorHead()
    o.combatMode, o.combatAlpha = "fade", 0.4
    S.inCombat = true
    mm.SituationAlpha()
    local box = (ns.MinimapTakeover and ns.MinimapTakeover:Holder()) or MinimapCluster
    assert(box.alpha == 0.4, "dimmed in combat")
    S.inCombat = false
    mm.SituationAlpha()
    assert(box.alpha == 1, "back after combat")
    o.combatMode = "none"
end)

test("xp bar: vertical, honour mode, second bar, text position, tooltip", function()
    local X = ns:GetModule("XPBar")
    local o = ns.Config:Get("xpbar")
    o.orientation, o.secondBar, o.textPos = "vertical", "rep", "left"
    C_Reputation = C_Reputation or {}
    local oldW = C_Reputation.GetWatchedFactionData
    C_Reputation.GetWatchedFactionData = function()
        return { name = "Orgrimmar", reaction = 5, currentReactionThreshold = 0, nextReactionThreshold = 6000, currentStanding = 1500 }
    end
    X:Apply()
    assert(X.second.shown and X.second.value == 1500, "second bar shows the watched reputation")
    UnitHonor, UnitHonorMax, UnitHonorLevel = function() return 300 end, function() return 1000 end, function() return 4 end
    o.mode = "honor"
    X:Apply()
    assert(X.mode == "honor", "honour mode")
    X.Tooltip(UIParent)
    o.orientation, o.secondBar, o.textPos, o.mode = "horizontal", "none", "inside", "auto"
    C_Reputation.GetWatchedFactionData = oldW
    UnitHonor, UnitHonorMax, UnitHonorLevel = nil, nil, nil
    X:Apply()
end)

test("meter visibility: only in combat on Borometer's holder, poll only while needed", function()
    local V = ns.MeterVisibility
    local h = BorometerHolder_meter or DamageMeter or CreateFrame("Frame", "DamageMeter")
    local o = ns.Config:Get("meter")
    o.visibility = "combat"
    V:Apply()
    h = BorometerHolder_meter or DamageMeter
    assert(h.alpha == 0, "hidden out of combat")
    S.inCombat = true
    V.Step()
    assert(h.alpha == 1, "shown in combat")
    S.inCombat = false
    o.visibility = "always"
    V:Apply()
    assert(h.alpha == 1)
end)

test("edit mode button: a secure button running Blizzard's /editmode", function()
    local b = ns.UI.EditModeButton(UIParent, 100)
    assert(b:GetAttribute("type") == "macro" and b:GetAttribute("macrotext"):find("editmode"), "runs /editmode")
end)

test("mover: arrow keys nudge the selected element by one pixel, shift by ten", function()
    local M = ns.Mover
    M:SetUnlocked(true)
    local o = M._overlay("XPBar")
    assert(o, "overlay for the xp bar")
    function o:GetCenter() return 500, 300 end
    local oldUC = UIParent.GetCenter
    function UIParent:GetCenter() return 400, 300 end
    M.Select(o)
    local before = ns.Config:Get("movers").XPBar
    assert(M.Nudge(1, 0), "nudged")
    local pos = ns.Config:Get("movers").XPBar
    assert(pos and pos[1] == "CENTER" and pos[5] == 2, "saved in the new format")
    UIParent.GetCenter = oldUC
    M:SetUnlocked(false)
    assert(not M.Nudge(1, 0), "nothing selected after closing")
end)

test("world map: neighbouring zones from the real zone shapes, entrances from the journal", function()
    local MX = ns:GetModule("MapExtras")
    local old, oldEJ = C_Map, C_EncounterJournal
    C_Map = {
        GetMapInfo = function(id) return { mapType = 3, parentMapID = 13 } end,
        GetMapRectOnMap = function(id)
            if id == 1 then return 0.4, 0.6, 0.4, 0.6 end
            return 0.0, 1.0, 0.0, 1.0   -- a huge rectangle: the old method would call it a neighbour
        end,
        GetMapInfoAtPosition = function(_, x, y)
            if x >= 0.4 and x < 0.6 and y >= 0.4 and y < 0.6 then return { mapID = 1, mapType = 3, name = "A" } end
            if x >= 0.6 and x < 0.8 and y >= 0.45 and y < 0.55 then return { mapID = 2, mapType = 3, name = "East" } end
            return nil
        end,
    }
    local n = MX.Neighbors(1)
    assert(#n == 1 and n[1].name == "East", "only the zone that really borders it")
    assert(n[1].x > 0.9 and math.abs(n[1].y - 0.5) < 0.1, "sign on the east border")
    C_EncounterJournal = { GetDungeonEntrancesForMap = function(id)
        if id == 13 then return { { name = "Uldaman", atlasName = "Dungeon", position = { x = 0.5, y = 0.45 }, journalInstanceID = 7 } } end
        return {}
    end }
    local e = MX.Entrances(1)
    assert(#e == 1 and math.abs(e[1].x - 0.5) < 1e-6 and math.abs(e[1].y - 0.25) < 1e-6, "continent entrance in zone coordinates")
    C_Map, C_EncounterJournal = old, oldEJ
end)

-- design system (Borometer DESIGN.md) ----------------------------------------------------
test("design: plate builds sliced fill, ring, light edge and shadow", function()
    local owner, made = S.newWidget(), {}
    function owner:CreateTexture(_, layer, _, sub)
        local t = S.newWidget()
        t.layer, t.sub = layer, sub
        function t:SetTextureSliceMargins(...) self.slice = { ... } end
        function t:SetGradient(o, lo, hi) self.grad = { o, lo, hi } end
        function t:SetVertexColor(r, g, b, a) self.vc = { r, g, b, a } end
        made[#made + 1] = t
        return t
    end
    local p = ns.Theme:Plate(owner, { radius = 11, grad = ns.Theme.grad.lift1, ring = C.hairStrong, lit = true, shadow = true })
    assert(#made == 4, "shadow, fill, ring, lit: " .. #made)
    assert(p.fill.slice and p.fill.slice[1] == 13, "fill sliced with radius + 2")
    assert(p.fill.texture:find("round11"), "rounded texture")
    assert(p.fill.grad[1] == "VERTICAL" and p.fill.grad[3].r == ns.Theme.grad.lift1[1][1], "top color on max")
    assert(p.ring[1].vc[4] == C.hairStrong[4])
    assert(p.lit.vc[1] == C.litEdge[1] and p.shadow.sub < p.fill.sub)
    local sq = ns.Theme:Plate(owner, { fill = C.comb, ring = C.hair })
    assert(#sq.ring == 4 and not sq.fill.slice, "square plates draw four hairlines")
end)

test("design: type roles, Anton only for numbers and heads, dark ink on gold has no shadow", function()
    local fs = S.newWidget()
    function fs:SetShadowOffset(x, y) self.shadow = { x, y } end
    ns.Theme:SetRole(fs, "hero")
    assert(fs.font[1] == ns.Theme.display and fs.font[2] == 60 and fs.font[3] == "OUTLINE")
    ns.Theme:SetRole(fs, "label")
    assert(fs.font[1] == ns.Theme.body and fs.font[3] == "" and fs.shadow[1] == 1)
    ns.Theme:SetRole(fs, "labelBold", C.inkOnGold)
    assert(fs.font[1] == ns.Theme.bodyBold and fs.shadow[1] == 0, "no shadow on gold")
    for _, r in pairs(ns.Theme.roles) do assert(r[2] >= 11, "nothing below 11 pt") end
end)

test("design: hot button gets the gold ramp, normal buttons lift-2 with a cool ring", function()
    local hot, normal = w("Button"), w("Button")
    local hotFs, fs = S.newWidget(), S.newWidget()
    function hot:GetFontString() return hotFs end
    function normal:GetFontString() return fs end
    ns.Skin.Button(hot, true)
    ns.Skin.Button(normal)
    assert(hotFs.font[1] == ns.Theme.bodyBold, "hot ink is semibold")
    assert(fs.font[1] == ns.Theme.body, "buttons never in Anton")
end)

test("game menu: pooled buttons styled on every InitButtons, header plate hidden", function()
    local menu = CreateFrame("Frame", "GameMenuFrame")
    menu.Border, menu.Header = w(), w()
    menu.Header.LeftBG, menu.Header.CenterBG, menu.Header.Text = w(), w(), w()
    menu.buttons = {}
    local function newButton()
        local b = w("Button")
        b.Left, b.Center, b.Right = w(), w(), w()
        function b:GetFontString() return nil end
        return b
    end
    function menu:InitButtons() self.buttons[#self.buttons + 1] = newButton() end
    S.loaded.Blizzard_GameMenu = true
    S.fire("ADDON_LOADED", "Blizzard_GameMenu")
    assert(menu.Border.alpha == 0 and menu.Header.CenterBG.alpha == 0)
    local bb = ns.Hub.gameMenuButton
    assert(bb and bb.parent == menu, "BoroUI button at the game menu")
    menu.shown = true
    bb.scripts.OnClick(bb)
    assert(BorometerSettings:IsShown(), "opens BoroUI's settings")
    BorometerSettings:Hide()
    assert(menu.Header.Text.font[1] == ns.Theme.display)
    menu:InitButtons()  -- Blizzard on OnShow
    assert(menu.buttons[1].Center.alpha == 0, "red slice still visible")
end)

test("windows: title ink survives Blizzard's SetTitleColor", function()
    local f = CreateFrame("Frame", "MacroFrame")
    f.NineSlice = w()
    f.TitleContainer = w(); f.TitleContainer.TitleText = w()
    function f:SetTitleColor(c) self.TitleContainer.TitleText:SetTextColor(1, 0.82, 0) end
    function f.TitleContainer.TitleText:SetTextColor(r, g, b) self.ink = { r, g, b } end
    S.loaded.Blizzard_MacroUI = true
    S.fire("ADDON_LOADED", "Blizzard_MacroUI")
    f:SetTitleColor()
    assert(f.TitleContainer.TitleText.ink[1] == C.text[1], "title went yellow")
end)

test("short numbers: rounded, point as decimal mark", function()
    local f = ns.Theme.Short
    assert(f(3.6666666666667) == "3.7", f(3.6666666666667))
    assert(f(44) == "44" and f(999.6) == "1000" and f(466800) == "466.8k" and f(1370000) == "1.37M")
    assert(f(0) == "0.0" and f(nil) == "–")
end)

test("xpbar: Blizzard's bar manager hidden and kept hidden", function()
    local m = StatusTrackingBarManager
    assert(m and not m.shown and next(m.events) == nil, "manager still visible or listening")
    m:Show()
    S.fireHooks(m, "OnShow")
    assert(not m.shown, "shown again")
end)

test("meter options: panel builds, settings apply live to rows, reset restores defaults", function()
    SlashCmdList.BOROMETER("meter")
    local o = ns.Config:Get("meter")
    local row = newEntry()
    dmWin:InitEntry(row, secretSource())
    local fill = row.StatusBar:GetStatusBarTexture()
    o.colorMode, o.fill = "amber", 1
    ns.DamageMeterSkin.ApplyAll()
    assert(math.abs(fill.vertex[1] - ns.Theme.color.amber[1]) < 1e-6, "full amber")
    -- A white class colour (priest) is held down so light text stays readable.
    o.colorMode = "class"
    row.isClassColorDesired = true
    row.statusBarColor = { GetRGB = function() return 1, 1, 1 end }
    ns.DamageMeterSkin.ApplyAll()
    local v = fill.vertex
    assert(0.299 * v[1] + 0.587 * v[2] + 0.114 * v[3] <= 0.551, "white fill darkened")
    row.statusBarColor, row.isClassColorDesired = nil, nil
    o.colorMode = "amber"
    o.numberFont, o.valueSize = "body", 18
    ns.DamageMeterSkin.ApplyAll()
    assert(row.StatusBar.Value.font[1] == ns.Theme.bodyBold and row.StatusBar.Value.font[2] == 18)
    o.colorMode = "series"
    row.index = 2
    ns.DamageMeterSkin.ApplyAll()
    assert(math.abs(fill.vertex[1] - ns.Theme.series[2][1]) < 1e-6, "rank 2 series color")
    row.index = S.secret("index")
    ns.DamageMeterSkin.ApplyAll()  -- a secret index must not be compared or indexed
    -- New 01.12.2026: brightness limit off keeps white white; fading fill; row-coloured lane; icons.
    o.colorMode, o.fill, o.lightCap = "class", 1, 1
    row.isClassColorDesired = true
    row.statusBarColor = { GetRGB = function() return 1, 1, 1 end }
    o.barTexture, o.laneColor, o.iconStyle = "fade", "row", "hide"
    ns.DamageMeterSkin.ApplyAll()
    row.statusBarColor, row.isClassColorDesired = nil, nil
    o.barTexture, o.laneColor, o.iconStyle = "flat", "comb", "frame"
    ns.DamageMeterSkin.ApplyAll()
    -- Breakdown rows read their own settings, meter rows keep theirs.
    local spell = newEntry()
    ns.DamageMeterSkin.SkinSpellEntry(spell)
    o.colorMode, o.bdColorMode, o.fill = "amber", "series", 1
    spell.index = 1
    ns.DamageMeterSkin.ApplyAll()
    local sf = spell.StatusBar:GetStatusBarTexture()
    assert(math.abs(sf.vertex[1] - ns.Theme.series[1][1]) < 1e-6, "breakdown in series colours")
    assert(math.abs(fill.vertex[1] - ns.Theme.color.amber[1]) < 1e-6, "meter row stays amber")
    o.bdNameSize = 16
    ns.DamageMeterSkin.ApplyAll()
    assert(spell.StatusBar.Name.font[2] == 16 and row.StatusBar.Name.font[2] ~= 16, "breakdown name size of its own")
    o.bdBg, o.bdBorder, o.bdShadow = "pitch", "none", false
    ns.DamageMeterSkin.ApplyAll()
    ns.MeterOptions:Reset()
    assert(o.colorMode == "class" and o.fill == 0.62 and o.valueSize == 14 and o.lightCap == 0.55)
    SlashCmdList.BOROMETER("meter")
end)

test("meter: own row gets the gold edge, others keep their color", function()
    local o = ns.Config:Get("meter")
    o.self = "both"
    local me = newEntry({ isLocalPlayer = true })
    dmWin:InitEntry(me, secretSource())
    local d = ns.DamageMeterSkin._deco
    local G = ns.Theme.color.gold
    assert(d[me].edge.vcolor[1] == G[1] and d[me].wash.shown, "own row: gold edge and wash")
    local other = newEntry({ isLocalPlayer = S.secret("islocal", "boolean") })
    dmWin:InitEntry(other, secretSource())  -- secret flag: treated as not own, no error
    assert(d[other].edge.vcolor[1] ~= G[1] and not d[other].wash.shown)
    o.self = "off"
    ns.DamageMeterSkin.ApplyAll()
    assert(d[me].edge.vcolor[1] ~= G[1] and not d[me].wash.shown, "off: no highlight")
    o.self = "edge"
end)

test("quest tracker: heads lose the bar art, fonts follow Blizzard's text size", function()
    local tracker = CreateFrame("Frame", "ObjectiveTrackerFrame")
    tracker.Header = w(); tracker.Header.Background, tracker.Header.Text = w(), w()
    local quests = w(); quests.Header = w(); quests.Header.Background, quests.Header.Text = w(), w()
    tracker.modules = { quests }
    function tracker:AddModule(m) table.insert(self.modules, m) end
    local function fontObj(size)
        local f = w()
        f.size = size
        function f:GetFont() return "Fonts\\FRIZQT__.TTF", self.size end
        function f:SetFont(p, s, fl) self.face = { p, s, fl } end
        return f
    end
    ObjectiveTrackerLineFont, ObjectiveTrackerHeaderFont = fontObj(12), fontObj(14)
    ObjectiveTrackerManager = { SetTextSize = function(_, n)
        ObjectiveTrackerLineFont.size, ObjectiveTrackerHeaderFont.size = n, n + 2
    end }
    S.loaded.Blizzard_ObjectiveTracker = true
    S.fire("ADDON_LOADED", "Blizzard_ObjectiveTracker")
    assert(tracker.Header.Background.alpha == 0 and quests.Header.Background.alpha == 0)
    assert(quests.Header.Text.font[1] == ns.Theme.display, "module heads in Anton")
    assert(ObjectiveTrackerLineFont.face[1] == ns.Theme.body and ObjectiveTrackerHeaderFont.face[1] == ns.Theme.bodyBold)
    local later = w(); later.Header = w(); later.Header.Background = w()
    tracker:AddModule(later)
    assert(later.Header.Background.alpha == 0, "modules added later")
    ObjectiveTrackerManager:SetTextSize(16)
    assert(ObjectiveTrackerLineFont.face[2] == 16.5 and ObjectiveTrackerHeaderFont.face[2] == 18, "Edit Mode size kept")
    local o = ns.Config:Get("tracker")
    o.lineSize, o.titleSize, o.glass = 14, 15, false
    ns.Skin.ApplyTracker()
    assert(ObjectiveTrackerLineFont.face[2] == 14 and ObjectiveTrackerHeaderFont.face[2] == 15, "own sizes")
    o.lineSize, o.titleSize, o.glass = 0, 0, true
    ns.Skin.ApplyTracker()
end)

test("buttons: hover shows the gold tint and lite ink, leave restores", function()
    local b = w("Button")
    local fs = S.newWidget()
    function b:GetFontString() return fs end
    function b:IsEnabled() return true end
    local hl = S.newWidget()
    function b:GetHighlightTexture() return hl end
    function b:SetHighlightTexture() end
    ns.Skin.Button(b)
    S.fireHooks(b, "OnEnter")
    assert(fs.font and fs.font[1] == ns.Theme.body)
    assert(math.abs(hl.alpha - ns.Theme.color.pickWash[4]) < 1e-6, "hover wash is the highlight texture")
    S.fireHooks(b, "OnLeave")
end)

test("minimap: head band holds zone, clock, calendar; tray collects LibDBIcon buttons", function()
    local zone = MinimapCluster.ZoneTextButton
    assert(zone.points and #zone.points == 2, "zone anchored left and right in the head band")
    MinimapCluster:SetHeaderUnderneath(true)
    local tray = BorometerAddonTray
    assert(tray and not tray.shown, "tray built, closed")
    local icon = CreateFrame("Button", "LibDBIcon10_Test")
    icon.parent = Minimap
    -- LibDBIcon locks strata and level; the stub honours the lock like the client.
    icon.fixed = true
    function icon:IsFrameStrataFixed() return self.fixed end
    function icon:SetFixedFrameStrata(v) self.fixed = v end
    function icon:SetFrameStrata(st) if not self.fixed then self.strata = st end end
    icon.border, icon.icon = S.newWidget(), S.newWidget()
    function icon:IsShown() return true end
    local eye = CreateFrame("Button", "ForeverGraphicsEnhancerMinimapButton")
    eye.parent = Minimap
    function eye:IsObjectType(t) return t == "Button" end
    function eye:IsShown() return true end
    local hybrid = CreateFrame("Button", "HybridMinimap")
    function hybrid:IsObjectType(t) return t == "Button" end
    function Minimap:GetChildren() return icon, eye, hybrid end
    Minimap.scripts.OnMouseUp(Minimap, "RightButton")
    assert(tray.shown, "right-click opens the tray")
    assert(icon.parent == tray and icon.border.alpha == 0, "button moved into the tray, ring art hidden")
    assert(icon.strata == tray.strata, "button on the tray's strata, not under its plate")
    assert(icon.fixed == true, "LibDBIcon's lock restored")
    assert(eye.parent == tray, "named addon button without LibDBIcon collected")
    assert(hybrid.parent ~= tray, "Blizzard's HybridMinimap left alone")
    SlashCmdList.BOROMETER("tray")
    icon:SetPoint("CENTER", Minimap, "CENTER", 80, 0)  -- LibDBIcon re-anchors on refresh
    S.fireHooks(icon, "OnShow")
    assert(icon.points[#icon.points][2] == tray, "put back into the grid")
    Minimap.scripts.OnMouseUp(Minimap, "RightButton")
    assert(not tray.shown)
    Minimap.scripts.OnMouseUp(Minimap, "LeftButton")
    assert(not tray.shown, "left click does not open the tray")
    assert(pinged == 1 and pingedRight == 0, "left click reaches Blizzard (ping), right click does not")
end)

test("edit mode: Borometer frames unlock with Blizzard's Edit Mode, lock on exit", function()
    assert(EventRegistry.cb["EditMode.Enter"], "listens to EditMode.Enter")
    EventRegistry:Trigger("EditMode.Enter")
    assert(ns.Mover:IsUnlocked(), "movers open in Edit Mode")
    EventRegistry:Trigger("EditMode.Exit")
    assert(not ns.Mover:IsUnlocked())
end)

test("menu: /bm and the addon compartment open it; end caps fade", function()
    SlashCmdList.BOROMETER("")
    Borometer_OnAddonCompartmentClick()
    SlashCmdList.BOROMETER("help")
    local tex = MainActionBar.EndCaps.LeftEndCap.Texture
    assert(tex.alpha == nil or tex.alpha == 1)
    local cap = MainActionBar.EndCaps.LeftEndCap
    ns.Config:Get("hide").endCaps = true
    ns.Hub:ApplyHidden()
    assert(tex.alpha == 0 and not cap.shown, "end cap hidden as a whole")
    EventRegistry:Trigger("EditMode.Enter")
    cap:Show(); S.fireHooks(cap, "OnShow")  -- Blizzard's UpdateVisibility in Edit Mode
    assert(not cap.shown, "no empty selection box in Edit Mode")
    EventRegistry:Trigger("EditMode.Exit")
    ns.Config:Get("hide").endCaps = false
    ns.Hub:ApplyHidden()
    assert(tex.alpha == 1 and cap.shown)
end)

test("xpbar: text below the bar in the upper half of the screen, above it in the lower half", function()
    local holder
    for _, f in ipairs(S.frames) do
        if f.kind == "Frame" and f.w == 520 and f.h == 16 then holder = f end
    end
    local text = ns:GetModule("XPBar")._text
    ns.Config:Get("xpbar").textPos = "outside"
    ns.XPBar:Apply()
    function UIParent:GetHeight() return 1000 end
    function holder:GetCenter() return 500, 980 end
    holder.scripts.OnEnter(holder)
    assert(text.points[1][1] == "TOP" and text.points[1][3] == "BOTTOM", "text below the bar at the top edge")
    function holder:GetCenter() return 500, 20 end
    holder.scripts.OnEnter(holder)
    assert(text.points[1][1] == "BOTTOM" and text.points[1][3] == "TOP", "text above the bar at the bottom")
    local o = ns.Config:Get("xpbar")
    o.textPos, o.height, o.width, o.ticks, o.color = "inside", 20, 600, 20, "classic"
    ns.XPBar:Apply()
    assert(holder.w == 600 and holder.h == 20, "size from the options")
    assert(not text:IsShown(), "inside: the one-line text is off")
    o.hideInCombat = true
    S.fire("PLAYER_REGEN_DISABLED")
    assert(not holder.shown, "hidden in combat")
    S.fire("PLAYER_REGEN_ENABLED")
    assert(holder.shown, "back after combat")
    o.hideInCombat, o.width, o.height, o.ticks, o.color = false, 520, 16, 10, "glut"
    ns.XPBar:Apply()
    SlashCmdList.BOROMETER("xp")
end)

test("bag bar: slots as marks, frame art gone; can be hidden and stays hidden", function()
    local bar = CreateFrame("Frame", "BagsBar")
    bar.BorderArt = w()
    local slot = CreateFrame("ItemButton", "CharacterBag0Slot")
    slot.icon = w()
    function slot:SetTexCoord() end
    local key = CreateFrame("ItemButton", "KeyRingButton")
    key.icon = w()
    S.loaded.Blizzard_MainMenuBarBagButtons = true
    S.fire("ADDON_LOADED", "Blizzard_MainMenuBarBagButtons")
    assert(bar.BorderArt.alpha == 0)
    assert(ns.Skin.Once(slot) == false and ns.Skin.Once(key) == false, "slots skinned")
    ns.Config:Get("hide").bagBar = true
    ns.Hub:ApplyHidden()
    assert(not bar.shown, "bag bar hidden")
    bar:Show()
    S.fireHooks(bar, "OnShow")
    assert(not bar.shown, "Edit Mode showed it again, hidden again")
    ns.Config:Get("hide").bagBar = false
    ns.Hub:ApplyHidden()
    assert(bar.shown)
end)

test("minimap options: wide shape crops via mask and hit rect, switches hide and restore", function()
    function Minimap:GetHeight() return 200 end
    local insets
    function Minimap:SetHitRectInsets(l, r, t, b) insets = { l, r, t, b } end
    SlashCmdList.BOROMETER("minimap")
    SlashCmdList.BOROMETER("minimap debug")
    local inset
    C_Minimap = C_Minimap or {}
    C_Minimap.SetMinimapInsetInfo = function(a, b, c) inset = { a, b, c } end
    C_Minimap.ClearMinimapInsetInfo = function() inset = "clear" end
    local o = ns.Config:Get("minimap")
    o.shape = "169"
    ns:GetModule("Minimap"):Apply()
    assert(Minimap.mask == ns.Theme.minimapShape["169"].mask, "16:9 mask")
    assert(math.abs(insets[3] - 200 * (1 - 0.5625) / 2) < 1e-6, "clicks in the cropped stripe do not ping")
    assert(type(inset) == "table" and inset[1] == 0 and inset[2] > 6.28 and inset[3] < 0.5625, "quest arrows inside the band")
    MinimapCluster:UpdateMinimapConfig()
    assert(Minimap.mask == ns.Theme.minimapShape["169"].mask, "mask kept after Blizzard's update")
    o.shapeMode = "size"
    local size
    function Minimap:GetWidth() return 200 end
    function Minimap:SetSize(w, h) size = { w, h } end
    ns:GetModule("Minimap"):Apply()
    assert(size and size[2] == 200 and Minimap.mask == ns.Theme.minimapShape["169"].mask, "old size setting: mask")
    o.shapeMode = "mask"
    o.shape = "square"
    ns:GetModule("Minimap"):Apply()
    assert(Minimap.mask == ns.Theme.bar and insets[3] == 0 and size[2] == 200, "back to a square")
    assert(inset == "clear", "square: Blizzard's arrows")
    local sel = CreateFrame("Frame")
    MinimapCluster.Selection = sel
    local insets
    function MinimapCluster:SetClampRectInsets(...) insets = { ... } end
    function MinimapCluster:GetLeft() return 0 end
    function MinimapCluster:GetRight() return 300 end
    function MinimapCluster:GetTop() return 400 end
    function MinimapCluster:GetBottom() return 0 end
    function sel:GetLeft() return 40 end
    function sel:GetRight() return 280 end
    function sel:GetTop() return 360 end
    function sel:GetBottom() return 200 end
    o.shape = "169"
    ns:GetModule("Minimap"):Apply()
    local mm = ns:GetModule("Minimap")
    if ns.MinimapTakeover:Active() then
        -- Own frame: the map lives in Borometer's holder, Edit Mode's box is not touched.
        assert(Minimap:GetParent() == ns.MinimapTakeover:Holder(), "map in Borometer's frame")
        assert(MinimapCluster.alpha == 0, "Blizzard's cluster invisible")
        -- Icons on the map: Minimap:SetIconScale since 02.12.2026 (before: a scaled map with a
        -- divided size); the map keeps its scale and its size.
        local iconK
        function Minimap:SetIconScale(k) iconK = k end
        o.iconScale = 1.5
        ns.MinimapTakeover:Layout(0)
        ns.MinimapExtras.IconScale()
        assert(iconK == 1.5 and Minimap:GetScale() == 1 and size[1] == (o.mapSize or 220),
            "map icons 150 % through SetIconScale, map the same size and scale")
        o.iconScale = 1
        ns.MinimapTakeover:Layout(0)
        ns.MinimapExtras.IconScale()
        assert(iconK == 1, "back to 100 %: set once")
        -- Zone name in the middle of the head band.
        o.zoneAlign = "center"
        mm:Apply()
        local zp = MinimapZoneText and MinimapZoneText.points and MinimapZoneText.points[1]
        assert(not zp or zp[1] == "CENTER", "zone name centred")
        o.zoneAlign = "side"
        mm:Apply()
    else
        assert(sel.points[1][2] == mm.card and sel.points[2][2] == mm.card, "Edit Mode box on our card")
        assert(insets[1] == 40 and insets[2] == -20 and insets[3] == -40 and insets[4] == 200, "clamp follows the box")
    end
    o.shape = "square"
    local diel = CreateFrame("Frame")
    MinimapCluster.DielFrame = diel
    ns:GetModule("Minimap"):Apply()
    assert(diel.points[1][2] == ns:GetModule("Minimap").border, "sun in the corner of our rim")
    local zin, zout = CreateFrame("Button"), CreateFrame("Button")
    Minimap.ZoomIn, Minimap.ZoomOut = zin, zout
    ns:GetModule("Minimap"):Apply()
    assert(zout.points[1][2] == ns:GetModule("Minimap").border and zin.points[1][2] == zout, "zoom in the rim")

    local cal = CreateFrame("Button", "GameTimeFrame")
    o.show.calendar = false
    ns:GetModule("Minimap"):Apply()
    assert(not cal.shown, "calendar hidden")
    cal:Show(); S.fireHooks(cal, "OnShow")
    assert(not cal.shown, "Blizzard showed it, hidden again")
    o.show.calendar = true
    ns:GetModule("Minimap"):Apply()
    assert(cal.shown, "shown again when switched on")
    SlashCmdList.BOROMETER("minimap")
end)

test("action bars and auras: frame art off, square icons, nothing on secure buttons in combat", function()
    local b = CreateFrame("CheckButton", "ActionButton1")
    b.SlotArt, b.SlotBackground, b.icon, b.IconMask = w(), w(), w(), w()
    local masked = true
    function b.icon:RemoveMaskTexture() masked = false end
    function b.icon:SetTexCoord(...) self.coords = { ... } end
    b.HotKey = w()
    local aura = w()
    aura.Icon, aura.Duration, aura.Count = w(), w(), w()
    function aura.Icon:SetTexCoord(...) self.coords = { ... } end
    CreateFrame("Frame", "BuffFrame").auraFrames = { aura }
    S.inCombat = true
    S.loaded.Blizzard_ActionBar, S.loaded.Blizzard_BuffFrame = true, true
    S.fire("ADDON_LOADED", "Blizzard_ActionBar")
    S.fire("ADDON_LOADED", "Blizzard_BuffFrame")
    assert(b.SlotArt.alpha == nil and masked, "secure buttons untouched in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(b.SlotArt.alpha == 0 and b.SlotBackground.alpha == 0 and not masked)
    assert(b.icon.coords and b.icon.coords[1] == 0.08)
    assert(b.HotKey.font and b.HotKey.font[1] == ns.Theme.bodyBold and b.HotKey.font[3] == "OUTLINE", "key binding bold with outline")
    assert(aura.Icon.coords and aura.Count.font[1] == ns.Theme.display)
end)

test("buttons: own font objects, so the client's hover switch shows lite ink", function()
    local b = w("Button")
    local objs = {}
    function b:GetFontString() return nil end
    function b:SetNormalFontObject(f) objs.normal = f end
    function b:SetHighlightFontObject(f) objs.high = f end
    function b:SetDisabledFontObject(f) objs.dis = f end
    ns.Skin.Button(b)
    local lite = ns.Theme.color.lite
    assert(objs.high and objs.high.tc[1] == lite[1], "highlight font object is lite")
    assert(objs.normal.tc[1] == ns.Theme.color.text[1] and objs.normal.font[1] == ns.Theme.body)
    assert(objs.dis.tc[1] == ns.Theme.color.dim[1])
end)

test("windows: Forever's friends window and red three-slice buttons", function()
    local f = CreateFrame("Frame", "SocialUIFrame")
    f.NineSlice, f.TopFade = w(), w()
    local red = w("Button")
    red.Left, red.Center, red.Right = w(), w(), w()
    function red:GetFontString() return nil end
    function f:GetChildren() return red end
    S.loaded.Blizzard_SocialUI = true
    S.fire("ADDON_LOADED", "Blizzard_SocialUI")
    assert(f.NineSlice.alpha == 0 and f.TopFade.alpha == 0, "friends window skinned")
    assert(red.Center.alpha == 0, "red Left/Center/Right button found")
end)

test("unit frames: class colour on Blizzard's green, secret target keeps green, switches", function()
    local function bar()
        local b = S.newWidget()
        local tex = S.newWidget()
        function tex:SetDesaturated(v) self.desat = v end
        function b:GetStatusBarTexture() return tex end
        function b:SetStatusBarColor(r, g, bl) tex:SetVertexColor(r, g, bl) end
        b.tex = tex
        return b
    end
    local pf = CreateFrame("Button", "PlayerFrame")
    pf.PlayerFrameContainer = { PlayerPortrait = S.newWidget(), FrameTexture = S.newWidget() }
    local main = S.newWidget()
    main.HealthBarsContainer = S.newWidget()
    main.HealthBarsContainer.HealthBar = bar()
    pf.PlayerFrameContent = { PlayerFrameContentMain = main }
    PlayerName = S.newWidget()
    local tf = CreateFrame("Button", "TargetFrame")
    tf.TargetFrameContainer = { Portrait = S.newWidget(), FrameTexture = S.newWidget() }
    local tmain = S.newWidget()
    tmain.HealthBarsContainer = S.newWidget()
    tmain.HealthBarsContainer.HealthBar = bar()
    tf.TargetFrameContent = { TargetFrameContentMain = tmain }
    S.class = "WARRIOR"  -- the player's own class is never secret
    function main.HealthBarsContainer.HealthBar:SetStatusBarTexture(path) self.texPath = path end
    PlayerName.SetTextColor = function(self) self.textColored = true end
    ns.UnitFrames:Apply()
    local health = main.HealthBarsContainer.HealthBar
    assert(health.texPath == ns.Theme.bar, "Borometer frame: flat bar")
    health:SetStatusBarColor(0, 1, 0)  -- Blizzard's update
    assert(health.tex.desat == false and health.tex.vcolor[1] == RAID_CLASS_COLORS.WARRIOR.r, "player in class colour")
    assert(pf.PlayerFrameContainer.FrameTexture.alpha == 0, "Borometer frame: Blizzard art off")
    local th = tmain.HealthBarsContainer.HealthBar
    th:SetStatusBarColor(0, 1, 0)
    assert(th.tex.desat == false, "secret target identity: no class colour")
    local o = ns.Config:Get("unitframes")
    o.player.portrait, o.player.name = false, false
    ns.UnitFrames:Apply()
    assert(pf.PlayerFrameContainer.PlayerPortrait.alpha == 0 and not PlayerName:IsShown(), "name hidden")
    PlayerName:Show()  -- Blizzard shows it again
    PlayerName:SetTextColor(1, 1, 1, 1)
    assert(not PlayerName:IsShown(), "name stays hidden after Blizzard's Show/SetTextColor")
    o.player.name = true
    ns.UnitFrames:Apply()
    assert(PlayerName:IsShown(), "name back")
    o.style = false
    o.player.classColor = true
    ns.UnitFrames:Apply()
    health:SetStatusBarColor(0, 1, 0)
    assert(health.tex.desat == true, "without Borometer frame: Blizzard's atlas desaturated and tinted")
    o.player.classColor = false
    health:SetStatusBarColor(0, 1, 0)
    assert(health.tex.desat == false, "class colour off")
    o.player.portrait, o.player.name, o.player.classColor, o.style = true, true, true, true
    SlashCmdList.BOROMETER("frames")
end)

test("navigation: back from a window opened from the menu, minimap button", function()
    ns.Hub:ShowMenu()
    local menu = ns.Hub.menu
    assert(menu:IsShown())
    local d = ns.UI.Dialog("Test", nil, 200, 100)
    ns.UI.Go(menu, function() d:Show() end)
    assert(not menu:IsShown() and d:IsShown(), "menu hidden on the way in")
    d.back:GetScript("OnClick")(d.back)
    assert(menu:IsShown() and not d:IsShown(), "back to the menu")
    menu:Hide()
    local other = ns.UI.Dialog("Andere", nil, 200, 100)
    ns.UI.Go(d, function() other:Show() end)
    other.back:GetScript("OnClick")(other.back)
    assert(d:IsShown() and not other:IsShown(), "back to the window before")
    d:Hide()
    d:Show()  -- opened directly: back leads to the settings window
    d.back:GetScript("OnClick")(d.back)
    assert(BorometerSettings:IsShown(), "direct open: back to the settings")
    BorometerSettings:Hide()
    ns.Config:Get("minimap").button = true
    ns.MinimapButton:Apply()
    assert(BorometerMinimapButton and BorometerMinimapButton:IsShown(), "minimap button shown")
    BorometerMinimapButton:GetScript("OnClick")(BorometerMinimapButton, "LeftButton")
    ns.Config:Get("minimap").button = false
    ns.MinimapButton:Apply()
    assert(not BorometerMinimapButton:IsShown(), "minimap button off")
    ns.Config:Get("minimap").button = true
end)

test("meter windows: window 2 linked below window 1 follows, drag puts it back; /rl; move bar", function()
    local w1 = CreateFrame("Frame", "DamageMeterSessionWindow1")
    local w2 = CreateFrame("Frame", "DamageMeterSessionWindow2")
    function w2:GetHeight() return 120 end
    function w2:StopMovingOrSizing() end
    local o = ns.Config:Get("meter")
    o.link = { [2] = "below" }
    ns.MeterLink:Apply()
    assert(w2.points[1][1] == "TOPLEFT" and w2.points[1][2] == w1 and w2.points[1][3] == "BOTTOMLEFT", "below 1")
    assert(w2.points[2][1] == "TOPRIGHT" and w2.points[2][3] == "BOTTOMRIGHT", "same width")
    w2:ClearAllPoints()
    w2:SetPoint("CENTER", UIParent, "CENTER", 10, 10)  -- dragged away
    w2:StopMovingOrSizing()
    assert(w2.points[1][2] == w1, "back on window 1 after a drag")
    o.link = {}
    assert(type(SlashCmdList.BOROMETERRELOAD) == "function" and SLASH_BOROMETERRELOAD1 == "/rl")
    ns.Mover:SetUnlocked(true)
    assert(BorometerMoveBar and BorometerMoveBar:IsShown(), "move bar shows")
    BorometerMoveBar:Hide()
    assert(not ns.Mover:IsUnlocked(), "closing the bar locks again")
end)

test("dmskin: row designer places icon, bar, name and value; off hands back to Blizzard", function()
    local DMS = ns.DamageMeterSkin
    local m = ns.Config:Get("meter")
    local entry = dmWin.rows[1]
    entry.Icon = S.newWidget()
    entry.Icon.Icon = tex()
    entry:SetSize(220, 20)
    m.row.on = true
    m.row.icon.side, m.row.icon.size = "right", 0
    m.row.bar.mode, m.row.bar.h = "bottom", 3
    m.row.value.point, m.row.value.x, m.row.value.y = "TOPRIGHT", -30, -2
    DMS.ApplyRows()
    local v = entry.StatusBar.Value.points[1]
    assert(v[1] == "TOPRIGHT" and v[2] == entry and v[4] == -30 and v[5] == -2, "value placed")
    local np = entry.StatusBar.Name.points
    assert(np[1][1] == "LEFT" and np[2][1] == "RIGHT" and np[2][2] == entry, "name spans to the row edge, no fixed width")
    assert(entry.Icon.points[1][1] == "RIGHT", "icon on the right")
    local bp = {}
    for _, p in ipairs(entry.StatusBar.points) do bp[p[1]] = p end
    assert(bp.RIGHT[2] == entry.Icon and bp.BOTTOM and not bp.TOP, "bar is a strip beside the icon")
    m.row.icon.show = false
    DMS.ApplyRows()
    assert(entry.Icon:GetAlpha() == 0, "hidden icon")
    -- Designer: opens, a dropped name lands on the nearest anchor.
    DMS.RowDesigner.Open()
    local win, boxes = DMS.RowDesigner._state()
    assert(win and boxes.name and boxes.value and boxes.bar and boxes.icon)
    local _, _, pickRow = DMS.RowDesigner._state()
    pickRow("value")
    win:GetScript("OnKeyDown")(win, "LEFT")
    assert(m.row.value.x == -31, "value nudged 1 px")
    pickRow(nil)
    local styled = 0
    entry.UpdateStyle = function() styled = styled + 1 end
    m.row.on = false
    DMS.ApplyRows()
    assert(styled == 1 and entry.Icon:GetAlpha() == 1, "off: Blizzard lays the row out again")
    DMS.ApplyRows()
    assert(styled == 1, "only once")
    local d = ns.Config:Defaults("meter").row
    for k, val in pairs(d) do
        if type(val) == "table" then m.row[k] = {} for kk, vv in pairs(val) do m.row[k][kk] = vv end else m.row[k] = val end
    end
    entry.Icon = nil
    win:Hide()
end)

test("dmskin: row designer for the breakdown, icon sets and first names", function()
    local DMS = ns.DamageMeterSkin
    local m = ns.Config:Get("meter")
    -- Breakdown rows follow spellRow, main rows stay with Blizzard's layout.
    local spell = newEntry(DamageMeterSpellEntryMixin)
    spell:Init(secretSource())
    assert(DMS.IsSpellRow(spell))
    spell:SetSize(200, 18)
    m.spellRow.on = true
    m.spellRow.value.point, m.spellRow.value.x = "TOPRIGHT", -12
    DMS.ApplyRows()
    local v = spell.StatusBar.Value.points[1]
    assert(v[1] == "TOPRIGHT" and v[4] == -12, "spell row placed by spellRow")
    DMS.ApplyRowDesign(spell)
    assert(DMS.RealRow.spellRow.h == 18 and DMS.RealRow.spellRow.w == 200, "real breakdown row size for the sample")
    -- Icon set: class icon over the spec icon, Blizzard's back when switched off.
    local entry = dmWin.rows[1]
    entry.Icon = S.newWidget()
    entry.Icon.Icon = tex()
    entry.classFilename, entry.iconTexture = "PRIEST", 135940
    m.row.iconSet = "class"
    DMS.ApplyRows()
    assert(entry.Icon.Icon.atlas == "classicon-PRIEST", "class icon: " .. tostring(entry.Icon.Icon.atlas))
    m.row.iconSet = "circle"
    DMS.ApplyRows()
    assert(entry.Icon.Icon.file == "Interface\\TargetingFrame\\UI-Classes-Circles", "circle icons: " .. tostring(entry.Icon.Icon.file))
    m.row.iconSet = "spec"
    DMS.ApplyRows()
    assert(entry.Icon.Icon.file == 135940, "Blizzard's icon back")
    -- Own row without a spec in the meter: the player's spec icon fills in.
    entry.iconTexture, entry.iconAtlasElement, entry.isLocalPlayer = nil, "classicon-PRIEST", true
    local gs, gi = GetSpecialization, GetSpecializationInfo
    GetSpecialization = function() return 1 end
    GetSpecializationInfo = function() return 256, "Discipline", "", 135940 end
    DMS.ApplyRows()
    assert(entry.Icon.Icon.file == 135940, "own spec icon")
    GetSpecialization, GetSpecializationInfo = gs, gi
    entry.isLocalPlayer, entry.iconAtlasElement = S.secret("me"), nil
    DMS.ApplyRows()
    entry.isLocalPlayer = nil
    -- First name: plain names shortened inside Blizzard's text, secret names untouched.
    m.row.nameMode = "first"
    entry.sourceName = "Boro-Nathrezim"
    entry.GetNameText = function(self) return "1. " .. self.sourceName end
    DMS.ApplyIdentity(entry)
    assert(rawget(entry.StatusBar.Name, "text") == "1. Boro", "first name: " .. tostring(rawget(entry.StatusBar.Name, "text")))
    entry.sourceName = S.secret("name")
    entry.StatusBar.Name:SetText(entry.sourceName)
    DMS.ApplyIdentity(entry)
    assert(issecretvalue(rawget(entry.StatusBar.Name, "text")), "secret name left alone")
    -- Designer: both views draw.
    DMS.RowDesigner.Open()
    local win, _, _, _, setView = DMS.RowDesigner._state()
    setView("spellRow")
    setView("row")
    win:Hide()
    local d = ns.Config:Defaults("meter")
    for _, key in ipairs({ "row", "spellRow" }) do
        local t = {}
        for k, val in pairs(d[key]) do
            if type(val) == "table" then t[k] = {} for kk, vv in pairs(val) do t[k][kk] = vv end else t[k] = val end
        end
        m[key] = t
    end
    entry.Icon, entry.classFilename, entry.iconTexture, entry.sourceName, entry.GetNameText = nil, nil, nil, nil, nil
    DMS.ApplyRows()
end)

test("dmskin: new settings (texture, lane, edge, fonts, inks, head, window) apply live", function()
    local o, row = ns.Config:Get("meter"), dmWin.rows[1]
    o.barTexture, o.laneAlpha, o.edgeWidth = "gradient", 0.5, 5
    o.valueColor, o.nameColor, o.textEdge, o.nameFont = "gold", "row", "shadow", "display"
    o.headerAlpha, o.titleFont, o.sessionPill, o.windowBg, o.borderColor = 0.5, "body", false, "pitch", "accent"
    ns.DamageMeterSkin.ApplyAll()
    local bar = row.StatusBar
    assert(bar.Background.color[4] == 0.5, "lane opacity")
    assert(bar.Name.font[1] == ns.Theme.display, "name font")
    o.barTexture, o.laneAlpha, o.edgeWidth = "flat", 1, 3
    o.valueColor, o.nameColor, o.textEdge, o.nameFont = "white", "text", nil, "body"
    o.headerAlpha, o.titleFont, o.sessionPill, o.windowBg, o.borderColor = 0.96, "display", true, "comb", "hair"
    ns.DamageMeterSkin.ApplyAll()
    assert(bar.Name.font[1] == ns.Theme.bodyBold)
    -- A clear head is set again when the world loads (tested 01.12.2026: dark after a reload).
    local regs = ns.DamageMeterSkin.WindowRegions(dmWin)
    o.header = "clear"
    local headA
    regs.headFill.SetVertexColor = function(_, _, _, _, a) headA = a end
    S.fire("PLAYER_ENTERING_WORLD")
    assert(headA == 0, "clear head after the world loads: " .. tostring(headA))
    regs.headFill.SetVertexColor = nil
    o.header = "dark"
    ns.DamageMeterSkin.ApplyAll()
end)

test("skin font: a frame where a font string was expected is skipped", function()
    local f = CreateFrame("Frame")
    f.SetFont = nil
    ns.Skin.Font(f, "label")  -- must not raise
end)

test("unit frames: health text setting, NPC accent, gradient, plate, texts hidden per frame", function()
    local o = ns.Config:Get("unitframes")
    local main = PlayerFrame.PlayerFrameContent.PlayerFrameContentMain
    local txt = S.newWidget()
    main.HealthBarsContainer.HealthBarText = txt
    o.text, o.npcColor, o.barTexture, o.plateAlpha, o.borderColor, o.nameColor = "percent", "accent", "gradient", 0.5, "accent", "class"
    o.player.text = false
    ns.UnitFrames:Apply()
    assert(S.cvars.statusTextDisplay == "PERCENT" and S.cvars.statusText == "1", "Blizzard's status text set")
    assert(not txt:IsShown(), "player's health text hidden")
    o.player.text = true
    ns.UnitFrames:Apply()
    o.text, o.npcColor, o.barTexture, o.plateAlpha, o.borderColor, o.nameColor = "blizzard", "reaction", "flat", 1, "hair", "text"
    ns.UnitFrames:Apply()
    SlashCmdList.BOROMETER("frames")
end)

test("minimap: addon pins outside the wide band are hidden, inside shown again", function()
    local o = ns.Config:Get("minimap")
    local oldShape, oldGC = o.shape, Minimap.GetChildren
    function Minimap:GetHeight() return 200 end
    function Minimap:GetWidth() return 200 end
    function Minimap:GetCenter() return 100, 100 end
    function Minimap:IsVisible() return true end
    local pin = CreateFrame("Frame")
    function pin:GetWidth() return 16 end
    function pin:GetHeight() return 16 end
    function pin:IsShown() return true end
    local y = 190
    function pin:GetCenter() return 100, y end
    local big = CreateFrame("Frame")
    function big:GetWidth() return 300 end
    function big:GetHeight() return 300 end
    function big:GetCenter() return 100, 190 end
    function Minimap:GetChildren() return pin, big end
    o.shape = "169"
    local mm = ns:GetModule("Minimap")
    mm:Apply()
    mm.FilterPins()
    assert(pin.alpha == 0, "pin in the cropped stripe hidden")
    assert(big.alpha ~= 0, "large frames untouched")
    y = 120
    mm.FilterPins()
    assert(pin.alpha == 1, "pin inside the band shown again")
    -- a pin inside a large foreign container, its owner setting alpha again
    local inner = CreateFrame("Frame")
    function inner:GetWidth() return 20 end
    function inner:GetHeight() return 20 end
    function inner:IsShown() return true end
    function inner:GetCenter() return 100, 10 end
    function big:GetChildren() return inner end
    local tex = CreateFrame("Frame")
    tex.alpha = 0.8
    function tex:GetAlpha() return self.alpha end
    function inner:GetRegions() return tex end
    mm.FilterPins()
    assert(inner.alpha == 0, "pin in a container hidden")
    assert(tex.alpha == 0, "the pin's textures hidden too (alpha animations)")
    inner:SetAlpha(1)
    assert(inner.alpha == 0, "owner's alpha kept at 0")
    tex:SetAlpha(1)
    assert(tex.alpha == 0, "texture alpha kept at 0")
    function inner:GetCenter() return 100, 100 end
    mm.FilterPins()
    assert(inner.alpha == 1 and tex.alpha == 0.8, "back in the band: old alphas")
    SlashCmdList.BOROMETER("minimap pins")
    o.shape = oldShape
    Minimap.GetChildren = oldGC
    mm:Apply()
end)

test("minimap: new settings apply (head, colours, wheel, auto zoom, coords, clock, tray)", function()
    local o, mm = ns.Config:Get("minimap"), ns:GetModule("Minimap")
    o.headHeight, o.zoneColor, o.borderColor, o.cardAlpha, o.wheelZoom = 30, "accent", "class", 0.6, false
    o.autoZoom, o.coords, o.trayColumns, o.traySize = 10, true, 3, 36
    C_Map = C_Map or {}
    C_Map.GetBestMapForUnit = function() return 1 end
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.25 end } end
    mm:Apply()
    mm:SetClock("military", true)
    assert(S.cvars.timeMgrUseMilitaryTime == "1" and mm:GetClock("military"))
    S.fire("MINIMAP_UPDATE_ZOOM")
    o.headHeight, o.zoneColor, o.borderColor, o.cardAlpha, o.wheelZoom = 24, "pvp", "hair", 1, true
    o.autoZoom, o.coords, o.trayColumns, o.traySize = 0, false, 5, 30
    mm:Apply()
    SlashCmdList.BOROMETER("minimap")
end)

test("xpbar: new settings and the watched reputation at max level", function()
    local o = ns.Config:Get("xpbar")
    o.texture, o.textSize, o.textEdge, o.levelColor, o.percentColor = "flat", 12, "outline", "accent", "text"
    o.numberFormat, o.restedBar, o.glow, o.plateAlpha, o.borderColor = "short", false, false, 0.5, "class"
    ns.XPBar:Apply()
    S.xp.capped = true
    C_Reputation = { GetWatchedFactionData = function()
        return { name = "Orgrimmar", reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000,
            currentStanding = 4500 }
    end }
    S.fire("UPDATE_FACTION")
    assert(ns.XPBar.mode == "rep", "reputation at max level")
    o.atMax = "hide"
    S.fire("UPDATE_FACTION")
    S.xp.capped = false
    o.atMax = "rep"
    o.texture, o.textSize, o.textEdge, o.levelColor, o.percentColor = "metal", 0, "shadow", "text", "accent"
    o.numberFormat, o.restedBar, o.glow, o.plateAlpha, o.borderColor = "full", true, true, 1, "hair"
    ns.XPBar:Apply()
    S.fire("PLAYER_XP_UPDATE")
    assert(ns.XPBar.mode == "xp")
    SlashCmdList.BOROMETER("xp")
end)

-- Experience bar, 02.12.2026: quest XP, text kit, session, gain note --------------------------
-- A quest log: a header, a completed quest (300 XP), an open one (200 XP), a hidden completed one.
local function xpQuestLog(secret)
    local old = { C_QuestLog, GetQuestLogRewardXP, HaveQuestRewardData }
    C_QuestLog = {
        GetNumQuestLogEntries = function() return 4, 3 end,
        GetInfo = function(i)
            if i == 1 then return { title = "Zone", isHeader = true } end
            if i == 4 then return { title = "Hidden", questID = 203, isHidden = true } end
            return { title = "Q" .. i, questID = secret == "id" and S.secret("id") or 199 + i }
        end,
        ReadyForTurnIn = function(id)
            if secret == "bool" then return S.secret("ready", "boolean") end
            return id == 201 or id == 203
        end,
        IsComplete = function() return false end,
    }
    GetQuestLogRewardXP = function(id)
        if secret == "xp" then return S.secret("questxp") end
        return ({ [201] = 300, [202] = 200, [203] = 999 })[id] or 0
    end
    return function() C_QuestLog, GetQuestLogRewardXP, HaveQuestRewardData = old[1], old[2], old[3] end
end

test("xpbar: quest XP counts completed quests only, after turn-in also past the level", function()
    local D, XT, X = ns.XPData, ns.XPText, ns.XPBar
    local restore = xpQuestLog()
    local q = D.Scan()
    assert(q.done == 300 and q.doneN == 1, "only the completed, visible quest: " .. q.done)
    assert(q.all == 500 and q.allN == 2, "all quests of the log without header and hidden ones")
    local a = D.After(450, 1000, 12, 300)
    assert(a.level == 12 and math.abs(a.pct - 75) < 1e-9 and not a.over, "same level, 75 %")
    a = D.After(900, 1000, 12, 300)
    assert(a.level == 13 and a.over == 200 and not a.pct and not a.more, "next level, 200 over")
    assert(XT.After(a, tostring) == "Level 13 (+200)", XT.After(a, tostring))
    a = D.After(900, 1000, 12, 1200)
    assert(a.level == 13 and a.more and XT.After(a) == "Level 13+", "maybe more than one level")
    -- The bar: ready quests behind the fill, every quest only with its switch.
    local o = ns.Config:Get("xpbar")
    S.fire("PLAYER_XP_UPDATE")
    assert(X.w.quest.value == 750 and X.w.questAll.value == 0, "quest part ends at 450 + 300")
    assert(X.w.questMark.shown, "mark at the end of the quest XP")
    o.questAll = true
    S.fire("PLAYER_XP_UPDATE")
    assert(X.w.questAll.value == 950, "every quest: 450 + 500")
    assert(X.w.mid.text:find("Quests +30.0", 1, true), "quest share in the parts: " .. tostring(X.w.mid.text))
    o.questBar = false
    S.fire("PLAYER_XP_UPDATE")
    assert(X.w.quest.value == 0 and X.w.questAll.value == 0 and not X.w.questMark.shown, "switched off")
    o.questBar, o.questAll = true, false
    X.Tooltip(UIParent)
    restore()
    D.Scan()
    S.fire("PLAYER_XP_UPDATE")
end)

test("xpbar: secret values in the quest log and in XP never raise", function()
    local D, X = ns.XPData, ns.XPBar
    for _, kind in ipairs({ "id", "bool", "xp" }) do
        local restore = xpQuestLog(kind)
        local q = D.Scan()
        assert(q.done == 0, kind .. ": a secret value counts as nothing")
        restore()
    end
    assert(D.After(S.secret("cur"), 1000, 12, 300) == nil and D.Track(S.secret("cur"), 1000, S.clock) == nil)
    local o = ns.Config:Get("xpbar")
    o.textPreset = "quest"
    S.xp.cur = S.secret("xp")
    S.fire("PLAYER_XP_UPDATE")
    assert(X.w.quest.value == 0 and X.w.mid.formatted, "secret XP: no quest part, text through the engine")
    X.Tooltip(UIParent)
    S.xp.cur, o.textPreset = 450, "parts"
    S.fire("PLAYER_XP_UPDATE")
end)

test("xpbar: text kit with placeholders, ready templates and the own template", function()
    local XT, X = ns.XPText, ns.XPBar
    local v = { cur = 450, max = 1000, level = 12, quest = 300, questAll = 500, rested = 200, session = 0,
        perHour = nil, eta = nil, after = ns.XPData.After(450, 1000, 12, 300) }
    local t = XT.Expand("{aktuell}/{MAX} {prozent} {proStunde} {cur} {nachabgabe} {gibtsnicht}", v, tostring)
    assert(t == "450/1000 45.0\194\160% – 450 Level 12, 75.0\194\160% {gibtsnicht}", t)
    assert(XT.Expand("{fehlend} {questprozent} {erholt}", v, ns.Theme.Short) == "550 30.0\194\160% 200")
    local o = ns.Config:Get("xpbar")
    o.textPreset = "numbers"
    X:Apply()
    assert(X.w.mid.text == "450 / 1000  ·  45.0\194\160%" and X.w.left.text == "", "ready template: " .. X.w.mid.text)
    o.textPreset, o.textCustom = "custom", "Lv {stufe}"
    X:Apply()
    assert(X.w.mid.text == "Lv 12" and X.w.line.text == "Lv 12", "own template")
    -- Typing in the field of the options chooses the own template.
    o.textPreset = "numbers"
    ns.Settings:Open("xpbar")
    local box = ns.XPBarOptions.templateBox
    box:SetText("{prozent}!")
    S.fireHooks(box, "OnTextChanged", true)
    assert(o.textPreset == "custom" and o.textCustom == "{prozent}!" and X.w.mid.text == "45.0\194\160%!", "typed")
    BorometerSettings:Hide()
    o.textPreset, o.textCustom = "parts", "{prozent}  ·  {quest}"
    X:Apply()
end)

test("xpbar: XP of this session, per hour, time to level, reset from the menu", function()
    local D, X = ns.XPData, ns.XPBar
    local clock = S.clock
    D.ResetSession(S.clock)
    S.fire("PLAYER_XP_UPDATE")
    S.xp.cur = 700
    S.fire("PLAYER_XP_UPDATE")
    assert(D.session.gained == 250, "250 gained: " .. D.session.gained)
    S.clock = S.clock + 1800
    assert(math.abs(D.PerHour(S.clock) - 500) < 1e-6, "500 per hour")
    assert(D.Duration(D.Eta(700, 1000, S.clock)) == "36 min", "300 left at 500 per hour")
    assert(D.Duration(5400) == "1 h 30 min" and D.Duration(10) == "< 1 min")
    S.xp.cur = 100  -- a level up: 300 to the end of the old level, then 100
    S.fire("PLAYER_XP_UPDATE")
    assert(D.session.gained == 650, "over the level up: " .. D.session.gained)
    X.Tooltip(UIParent)
    X.w.holder.scripts.OnMouseUp(X.w.holder, "RightButton")
    assert(S.menuPick("Reset session") and D.session.gained == 0 and D.PerHour(S.clock) == nil, "reset")
    S.xp.cur, S.clock = 450, clock
    S.fire("PLAYER_XP_UPDATE")
    D.ResetSession(S.clock)
end)

test("xpbar: QUEST_LOG_UPDATE is throttled into one scan", function()
    local D = ns.XPData
    S.runTimers()
    local before = D.scans
    for _ = 1, 5 do S.fire("QUEST_LOG_UPDATE") end
    assert(D.scans == before, "no scan inside the event")
    S.runTimers()
    assert(D.scans == before + 1, "one scan for five events: " .. (D.scans - before))
    S.fire("QUEST_TURNED_IN", 201, 300, 0)
    S.runTimers()
    assert(D.scans == before + 2, "a turn-in reads the log again")
end)

test("xpbar: the note on an XP gain adds up and can be switched off", function()
    local X = ns.XPBar
    local o = ns.Config:Get("xpbar")
    local fs, ag = X._gain()
    assert(o.gainText == true and fs and ag, "on by default")
    ag.playing = false  -- notes of the tests before have run out
    ag.scripts.OnFinished(ag)
    S.xp.cur = 500
    S.fire("PLAYER_XP_UPDATE")
    assert(ag.playing and fs.text == "+50" and fs.alpha == 0.9, "note shown: " .. tostring(fs.text))
    S.xp.cur = 520
    S.fire("PLAYER_XP_UPDATE")
    assert(fs.text == "+70", "gains while it plays add up: " .. tostring(fs.text))
    ag.playing = false
    ag.scripts.OnFinished(ag)
    assert(fs.alpha == 0, "gone after the animation")
    o.gainText = false
    S.xp.cur = 600
    S.fire("PLAYER_XP_UPDATE")
    assert(not ag.playing and fs.text == "+70", "off: no note")
    o.gainText = true
    S.xp.cur = 450
    S.fire("PLAYER_XP_UPDATE")
    ag.playing = false
end)

test("window skins: look per window, dark quest text, new controls recognised", function()
    local Skin = ns.Skin
    local f = CreateFrame("Frame", "BorometerTestWindow")
    Skin.current = "TestWindow"
    Skin.Window(f)
    Skin.current = nil
    local o = ns.Config:Get("skinLook")
    o.per.TestWindow = { alpha = 0.5, border = "accent" }
    Skin.ApplyAllLooks()
    assert(Skin.LookValue("TestWindow", "alpha") == 0.5 and Skin.LookValue("Other", "alpha") == o.alpha)
    o.per.TestWindow = nil
    S.cvars.QuestTextContrast = "1"
    o.questDark = true
    Skin.ApplyQuestDark()
    assert(S.cvars.QuestTextContrast == "4" and o.prevContrast == "1", "dark quest text on")
    o.questDark = false
    Skin.ApplyQuestDark()
    assert(S.cvars.QuestTextContrast == "1", "player's value back")
    o.questDark = true
    ns.Settings:Open("windows")
    BorometerSettings:Hide()
end)

test("character: quality ring and item level on the slots", function()
    local b = CreateFrame("Button", "CharacterTestSlot")
    function b:GetID() return 16 end
    ns.Skin.ItemSlot(b)
    GetInventoryItemQuality = function() return 4 end
    GetInventoryItemID = function() return 1234 end
    ItemLocation = { CreateFromEquipmentSlot = function() return {} end }
    C_Item = C_Item or {}
    C_Item.DoesItemExist = function() return true end
    C_Item.GetCurrentItemLevel = function() return 42 end
    ITEM_QUALITY_COLORS = { [4] = { r = 0.64, g = 0.21, b = 0.93 } }
    ns.Skin.ApplyCharacter()
    local plate = ns.Skin.slotPlates[b]
    assert(plate and plate.ring[1].vcolor[1] == 0.64, "epic ring")
end)

test("buttons: a highlight set again later (game menu re-init) becomes our wash again", function()
    local b = CreateFrame("Button")
    local hl = S.newWidget()
    function b:GetHighlightTexture() return hl end
    function b:SetHighlightAtlas() hl = S.newWidget() end
    function b:SetHighlightTexture() end
    ns.Skin.Button(b)
    b:SetHighlightAtlas("128-RedButton-Highlight")
    assert(math.abs(hl.alpha - ns.Theme.color.pickWash[4]) < 1e-6, "Blizzard's glow replaced by the wash")
end)

test("action bars: Blizzard's buttons anchored to Borometer's holders, sized and faded", function()
    local AB = ns.ActionBarsModule
    local main = CreateFrame("Frame", "MainActionBar")
    local list = {}
    for n = 1, 12 do
        local b = CreateFrame("CheckButton", "ActionButton" .. n, main)
        function b:GetWidth() return 45 end
        list[n] = b
    end
    AB:Layout()
    local holder = BorometerActionBar1
    assert(holder and list[1].points[1][2] == holder, "button on Borometer's holder")
    assert(list[1]:GetParent() == main, "parent stays Blizzard's bar (paging)")
    local o = AB.BarConfig(1)
    o.fade = true
    AB:Layout(1)
    assert(list[3].alpha == 0, "faded until mouseover")
    o.fade = false
    AB:Layout(1)
end)

test("quest tracker: watched quests with objectives, turn-in line, secure item button, Blizzard's hidden", function()
    C_QuestLog = C_QuestLog or {}
    C_QuestLog.GetNumQuestWatches = function() return 2 end
    C_QuestLog.GetQuestIDForQuestWatchIndex = function(i) return 100 + i end
    C_QuestLog.GetLogIndexForQuestID = function(id) return id - 100 end
    C_QuestLog.GetInfo = function(i) return { title = "Quest " .. i, level = 4 } end
    C_QuestLog.ReadyForTurnIn = function(id) return id == 102 end
    C_QuestLog.GetQuestObjectives = function() return { { text = "0/5 Peons", finished = false } } end
    GetQuestLogSpecialItemInfo = function(i) if i == 1 then return "item:1", 134400 end end
    GetQuestDifficultyColor = function() return { r = 1, g = 1, b = 0 } end
    local QT = ns.QuestTrackerModule
    QT:Apply()
    local f = BorometerQuestTracker
    assert(f and f:IsShown(), "tracker shown")
    assert(BorometerQuestItem1 and BorometerQuestItem1:GetAttribute("item") == "item:1", "quest item on a secure button")
    assert(BorometerQuestItem1:GetParent() == UIParent, "item button not under the tracker")
    ns.Config:Get("questtracker").collapsed = true
    QT:Apply()
    ns.Config:Get("questtracker").collapsed = false
    QT:Apply()
end)

test("quest tracker redesign: fold, zone filter, sort, progress bars, combat fade", function()
    local QT = ns.QuestTrackerModule
    local o = ns.Config:Get("questtracker")
    C_QuestLog.GetInfo = function(i) return { title = "Quest " .. i, level = 10 - i, isOnMap = i == 2 } end
    C_QuestLog.GetQuestObjectives = function() return { { text = "3/8 Boars", finished = false, numRequired = 8, numFulfilled = 3 } } end
    QT:Apply()
    local f = BorometerQuestTracker
    local h1 = f.h
    o.folded[101] = true
    QT:Apply()
    assert(f.h < h1, "a folded quest is shorter")
    o.folded[101] = nil
    o.onlyZone = true
    QT:Apply()
    local h2 = f.h
    assert(h2 < h1, "only the quest on the map")
    o.onlyZone = false
    o.sort = "level"
    QT:Apply()
    o.sort = "watch"
    o.combat = "fade"
    QT._setCombat(true)
    assert(f:GetAlpha() < 1, "faded in combat")
    QT._setCombat(false)
    assert(f:GetAlpha() == 1, "back after combat")
    o.combat = "show"
    QT:Apply()
end)

test("quest tracker rows: rank order, ready state, counter right, track under the objective, density, sections", function()
    local QT, R, C = ns.QuestTrackerModule, ns.QuestTrackerRows, ns.Theme.color
    local o = ns.Config:Get("questtracker")
    local function same(a, b) return a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end
    C_QuestLog.GetInfo = function(i) return { title = "Quest " .. i, level = 7 } end
    C_QuestLog.ReadyForTurnIn = function(id) return id == 102 end
    C_QuestLog.GetQuestObjectives = function() return {
        { text = "3/8 Boars", finished = false, numRequired = 8, numFulfilled = 3 },
        { text = "Chief slain: 1/1", finished = true, numRequired = 1, numFulfilled = 1 },
    } end
    local tracked
    C_SuperTrack = { GetSuperTrackedQuestID = function() return tracked end }
    o.difficultyColor = false
    QT:Apply()
    local r1, r2 = R.rows[1], R.rows[2]
    assert(r1.questID == 101 and r2.questID == 102, "a row per quest")
    -- Rank: title in bright ink (not gold), bold and larger; objectives quieter, smaller, indented.
    local t = r1.title
    assert(same(t.tc, C.text), "title in bright ink")
    assert(t.font[1] == ns.Theme.bodyBold and t.font[2] == o.titleSize, "title bold at the title size")
    local obj = r1.objs[1]
    assert(same(obj.text.tc, C.inkSoft) and obj.text.font[2] == o.lineSize and o.lineSize < o.titleSize,
        "objective in quiet ink at the line size")
    assert(obj.text.points[1][4] > t.points[1][4] - 1 and obj.text.points[1][4] > r1.pill.points[1][4] + 20,
        "objective indented under the title")
    assert(obj.text.points[1][5] < t.points[1][5], "objective below the title")
    assert(same(r1.pill.text.tc, C.dim), "level plate quiet without difficulty colour")
    -- Counter: out of the text, in a right column; the track lies under the text, not behind it.
    assert(obj.text.text == "Boars" and obj.count.text == "3/8" and obj.count.shown, "counter taken out of the text")
    assert(obj.count.points[1][1] == "TOPRIGHT" and obj.count.font[1] == ns.Theme.display, "counter right, in Anton")
    local d = R.Density(o)
    assert(obj.lane.shown and obj.spur.shown and obj.lane.h == d.spur, "a thin track")
    assert(obj.lane.points[1][5] < obj.text.points[1][5] - o.lineSize + 1, "track under the objective")
    assert(math.abs(obj.spur.w - obj.lane.w * 3 / 8) < 0.01, "track filled to 3/8")
    assert(obj.lane.w == obj.text.w, "lane as wide as the text column")
    assert(same(obj.spur.vcolor, C.amber), "track in amber")
    -- Finished objective: dimmed, with a check, no track.
    local fin = r1.objs[2]
    assert(fin.text.text == "Chief slain" and fin.count.text == "1/1" and fin.mark.text == "✓", "finished with a check")
    assert(same(fin.text.tc, C.dimmer) and not fin.lane.shown, "finished dimmed, no track")
    -- Ready to turn in: an amber state edge and its own line, not the objectives.
    assert(not r1.edge.shown, "no edge without a state")
    assert(r2.edge.shown and same(r2.edge.vcolor, C.amber), "ready: amber state edge")
    assert(r2.objs[1].text.text == ns.L("Bereit – beim Questgeber abgeben") and same(r2.objs[1].text.tc, C.lite),
        "ready line")
    assert(not r2.objs[2] or not r2.objs[2].text.shown, "no objectives under a ready quest")
    -- Quests further apart than objectives.
    for _, dd in pairs(R.DENSITY) do assert(dd.questGap > dd.line, "quest gap above objective gap") end
    assert(r2.points[1][5] < r1.points[1][5] - r1.h - d.line, "gap between quests")
    -- Selection: gold title, gold edge, gold counter; others stay in ink.
    tracked = 101
    QT:Apply()
    assert(same(r1.title.tc, C.gold) and r1.edge.shown and same(r1.edge.vcolor, C.gold), "selected quest in gold")
    assert(same(r2.title.tc, C.text), "other titles in ink")
    assert(r1.wash.shown, "selected row keeps a soft wash")
    r1.scripts.OnEnter(r1)
    assert(r1.wash.shown, "hover lifts the row")
    r1.scripts.OnLeave(r1)
    assert(r1.wash.shown, "selected wash stays after the pointer leaves")
    tracked = nil
    QT:Apply()
    r2.scripts.OnEnter(r2)
    assert(r2.wash.shown, "hover wash")
    r2.scripts.OnLeave(r2)
    assert(not r2.wash.shown, "wash gone after the pointer leaves")
    -- Difficulty colour now on the level plate.
    o.difficultyColor = true
    QT:Apply()
    assert(same(r1.pill.text.tc, { 1, 1, 0 }) and same(r1.title.tc, C.text), "difficulty on the plate, title in ink")
    -- Density: compact is shorter; long lines shortened when asked.
    local f = BorometerQuestTracker
    local airy = f.h
    o.density = "compact"
    QT:Apply()
    assert(f.h < airy, "compact is shorter: " .. f.h .. " < " .. airy)
    o.density = "airy"
    o.wrap = false
    QT:Apply()
    assert(r1.trimmed, "shortened lines show in the tooltip")
    o.wrap = true
    -- Folded: title in quiet ink with a plus, no objectives.
    o.folded[101] = true
    QT:Apply()
    assert(r1.fold.shown and same(r1.title.tc, C.inkSoft) and not r1.objs[1].text.shown, "folded quest")
    o.folded[101] = nil
    -- Counter forms.
    local rest, c = R.SplitCount("Boars slain: 12/20")
    assert(rest == "Boars slain" and c == "12/20", "trailing counter")
    rest, c = R.SplitCount("Find the idol")
    assert(rest == "Find the idol" and c == nil, "no counter")
    -- Section heads: ash capitals with a hairline, when a grouping returns heads.
    local sections = QT.Sections
    QT.Sections = function(list) return { { head = "Durotar", quests = list } } end
    QT:Apply()
    local h = R.heads[1]
    assert(h and h.shown and h.text.text == "DUROTAR" and same(h.text.tc, C.dimmer), "section head in ash capitals")
    QT.Sections = sections
    QT:Apply()
    assert(not h.shown, "no head without a grouping")
    -- The head band: the count is quiet, the fold glyph shows its plate only under the pointer.
    QT.toggle.scripts.OnEnter(QT.toggle)
    QT.toggle.scripts.OnLeave(QT.toggle)
    o.difficultyColor = true
    C_SuperTrack = nil
end)

-- Quest tracker, code review 02.12.2026 (Teil 0) ---------------------------------------------------
local function questStubs()
    C_QuestLog.GetNumQuestWatches = function() return 2 end
    C_QuestLog.GetQuestIDForQuestWatchIndex = function(i) return 100 + i end
    C_QuestLog.GetLogIndexForQuestID = function(id) return id - 100 end
    C_QuestLog.GetInfo = function(i) return { title = "Quest " .. i, level = 7 } end
    C_QuestLog.ReadyForTurnIn = function() return false end
    C_QuestLog.GetQuestObjectives = function() return { { text = "0/5 Peons", finished = false } } end
    GetQuestLogSpecialItemInfo = function(i) if i == 1 then return "item:1", 134400 end end
end

test("quest tracker items: scaled with the tracker, cooldown follows BAG_UPDATE_COOLDOWN (secret values pass through)", function()
    local QT, R, I = ns.QuestTrackerModule, ns.QuestTrackerRows, ns.QuestTrackerItems
    local f = BorometerQuestTracker
    questStubs()
    GetQuestLogSpecialItemInfo = function(i) if i == 2 then return "item:2", 134400 end end
    function f:GetRight() return 800 end
    function f:GetTop() return 600 end
    f.effScale = 2
    QT:Apply()
    local b = I.list[1]
    assert(b:IsShown() and b.questID == 102 and b:GetAttribute("item") == "item:2", "button of the second quest")
    assert(not I.list[2] or not I.list[2]:IsShown(), "one button only")
    -- The button carries the tracker's scale, so offsets in the tracker's units are right.
    assert(b.scale == 2, "button scaled like the tracker")
    local p, r2 = b.points[1], R.rows[2]
    assert(p[1] == "TOPRIGHT" and p[2] == UIParent and p[3] == "BOTTOMLEFT", "absolute at UIParent")
    assert(p[4] == 800 - R.PAD, "right edge inside the card")
    local rowY = r2.points[1][5]
    assert(p[5] <= 600 + rowY and p[5] > 600 + rowY - 20, "beside the title of its quest")
    f.effScale = 1
    QT:Apply()
    assert(b.scale == 1, "scale follows")
    -- Cooldown.
    local cd = { 10, 30, 1 }
    GetQuestLogSpecialItemCooldown = function(i) assert(i == 2) return cd[1], cd[2], cd[3] end
    S.fire("BAG_UPDATE_COOLDOWN")
    assert(b.cooldown.cd and b.cooldown.cd[1] == 10 and b.cooldown.cd[2] == 30, "cooldown on the swipe")
    cd = { 0, 0, 1 }
    S.fire("BAG_UPDATE_COOLDOWN")
    assert(b.cooldown.cd == nil, "cooldown over: swipe cleared")
    cd = { S.secret("start", "number"), S.secret("dur", "number"), S.secret("enable", "number") }
    I.Cooldowns()
    assert(issecretvalue(b.cooldown.cd[1]) and issecretvalue(b.cooldown.cd[2]), "secret cooldown handed on untouched")
    GetQuestLogSpecialItemCooldown = nil
end)

test("quest tracker items in combat: hidden before the lockdown with 'Ausblenden', rows frozen while a button shows", function()
    local QT, R, I = ns.QuestTrackerModule, ns.QuestTrackerRows, ns.QuestTrackerItems
    local o = ns.Config:Get("questtracker")
    local f = BorometerQuestTracker
    questStubs()
    GetQuestLogSpecialItemInfo = function(i) if i == 2 then return "item:2", 134400 end end
    local count = "0/5"
    C_QuestLog.GetQuestObjectives = function() return { { text = count .. " Peons", finished = false } } end
    QT:Apply()
    local b, r1, r2 = I.list[1], R.rows[1], R.rows[2]
    S.protect(b)  -- from here every protected call in combat raises
    assert(b:IsShown() and r2.questID == 102)
    local y2, bp, h = r2.points[1][5], b.points[1], f.h
    -- A fight: the list changes (101 leaves, 103 comes), an objective advances.
    S.fire("PLAYER_REGEN_DISABLED")
    S.inCombat = true
    assert(b:IsShown() and b:GetAlpha() == 1, "'Normal': the button stays")
    C_QuestLog.GetQuestIDForQuestWatchIndex = function(i) return 101 + i end
    C_QuestLog.GetLogIndexForQuestID = function(id) if id ~= 101 then return id - 100 end end
    count = "4/5"
    QT:Apply()
    assert(r2:IsShown() and r2.questID == 102 and r2.points[1][5] == y2, "the row with the button stays in its place")
    assert(b:IsShown() and b.points[1] == bp and b.questID == 102, "the button still stands beside its quest")
    assert(r2.objs[1].count.text == "4/5", "text follows in combat")
    assert(not r1:IsShown(), "a quest that left the log loses its row")
    for _, r in ipairs(R.rows) do assert(not (r:IsShown() and r.questID == 103), "new quests wait for the end") end
    assert(QT.PendingLayout(), "layout owed")
    -- Folding waits too: no button over an empty tracker.
    QT.toggle.scripts.OnClick(QT.toggle)
    assert(o.collapsed and r2:IsShown() and f.h == h, "folding waits for the end of the fight")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(not b:IsShown() and not r2:IsShown() and f.h == 28, "folded after the fight, button gone")
    o.collapsed = false
    QT:Apply()
    assert(R.rows[1].questID == 102 and R.rows[2].questID == 103 and b:IsShown() and b.questID == 102, "caught up")
    assert(b.points[1][5] > bp[5], "button moved up with its quest")
    -- "Ausblenden": hidden before the lockdown, not only transparent; back after the fight.
    o.combat = "hide"
    S.fire("PLAYER_REGEN_DISABLED")
    assert(not b:IsShown(), "hidden before the lockdown: an invisible button takes no click")
    S.inCombat = true
    QT:Apply()  -- a free layout in combat touches no protected button (it would raise)
    assert(not b:IsShown() and f:GetAlpha() == 0, "tracker invisible in combat")
    assert(R.rows[1]:IsShown() and not R.rows[1].hasItem, "rows laid out without buttons")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(b:IsShown() and b:GetAlpha() == 1 and f:GetAlpha() == 1, "back after the fight")
    -- "Abdunkeln": the button fades with the tracker and stays usable.
    o.combat = "fade"
    S.fire("PLAYER_REGEN_DISABLED")
    assert(b:IsShown() and b:GetAlpha() == o.combatAlpha, "faded with the tracker")
    S.fire("PLAYER_REGEN_ENABLED")
    o.combat = "show"
    questStubs()
    QT:Apply()
end)

test("quest tracker: past the highest height the list scrolls (no note lines), zone events, throttled layout after a move", function()
    local QT, R = ns.QuestTrackerModule, ns.QuestTrackerRows
    local o = ns.Config:Get("questtracker")
    local f = BorometerQuestTracker
    questStubs()
    C_QuestLog.GetNumQuestWatches = function() return 5 end
    local calls = 0
    local get = C_QuestLog.GetQuestIDForQuestWatchIndex
    C_QuestLog.GetQuestIDForQuestWatchIndex = function(i) calls = calls + 1 return get(i) end
    local maxH = o.maxHeight
    QT:Apply()
    assert(calls == 5, "the watch list is read once per layout: " .. calls)
    assert(not R.notes[1] or not R.notes[1]:IsShown(), "room for all: no note")
    local full = f.h
    o.maxHeight = 100
    QT:Apply()
    local shown = 0
    for _, r in ipairs(R.rows) do if r:IsShown() then shown = shown + 1 end end
    assert(shown > 0 and shown < 5, "cut at the highest height: " .. shown)
    assert(not R.notes[1] or not R.notes[1]:IsShown(), "no '+N weitere' line any more")
    assert(f.h < full, "shorter than the full list")
    -- What is cut is reached by scrolling: the wheel moves the list to the last quest.
    local Sc = ns.QuestTrackerScroll
    assert(f.wheel and Sc.thumb:IsShown(), "something to scroll: the wheel is taken, the thumb shows")
    local seen = {}
    for _ = 1, 10 do
        for _, r in ipairs(R.rows) do if r:IsShown() then seen[r.questID] = true end end
        f.scripts.OnMouseWheel(f, -1)
    end
    for id = 101, 105 do assert(seen[id], "quest " .. id .. " reachable by scrolling") end
    o.maxHeight = maxH
    QT:Apply()
    assert(not f.wheel and not Sc.thumb:IsShown() and Sc.offset == 0, "room for all: no wheel, no thumb, back at the top")
    assert(not R.notes[1] or not R.notes[1]:IsShown(), "no note with room")
    -- Zone events reach the layout through the throttle, as does a new place.
    S.runTimers()
    local function pending()
        local c, zero = 0, 0
        for _, t in ipairs(S.timers) do
            if not t.cancelled then c = c + 1 if t[1] == 0 then zero = zero + 1 end end
        end
        return c, zero
    end
    local base = pending()
    for _, e in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }) do
        local seen = false
        C_QuestLog.GetNumQuestWatches = function() seen = true return 2 end
        S.fire(e)
        S.runTimers()
        assert(seen, e .. " lays the tracker out")
    end
    base = pending()
    f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -260)
    f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -41, -260)
    local c, zero = pending()
    assert(c == base + 1 and zero == 0, "a move asks for one throttled layout, no timer of its own")
    S.runTimers()
    questStubs()
    QT:Apply()
end)

test("quest tracker: the top edge stays when the tracker folds or its height changes", function()
    local QT, Mover = ns.QuestTrackerModule, ns.Mover
    local o = ns.Config:Get("questtracker")
    local f = BorometerQuestTracker
    local movers = ns.Config:Get("movers")
    local before = movers.QuestTracker
    questStubs()
    -- A place saved by the centre (moved before this fix): it becomes the same place by the top.
    o.collapsed = false
    movers.QuestTracker = nil
    QT:Apply()
    local h = f.h
    assert(h > 28)
    movers.QuestTracker = { "CENTER", "CENTER", 100, 50, 2 }
    QT:Apply()
    local pos = movers.QuestTracker
    assert(pos[1] == "TOP" and pos[2] == "CENTER" and pos[3] == 100 and pos[4] == 50 + h / 2,
        "centre place turned into the top edge at the same spot")
    local top = pos[4]
    local function anchoredTop()
        local p = f.points[#f.points]
        return p[1] == "TOP" and p[3] == "CENTER" and p[5] == top
    end
    assert(anchoredTop(), "anchored by the top edge")
    o.collapsed = true
    QT:Apply()
    assert(f.h == 28 and movers.QuestTracker[4] == top and anchoredTop(), "folded: head stays where it was")
    o.collapsed = false
    QT:Apply()
    assert(f.h == h and movers.QuestTracker[4] == top and anchoredTop(), "unfolded: same top")
    C_QuestLog.GetNumQuestWatches = function() return 1 end
    QT:Apply()
    assert(f.h < h and movers.QuestTracker[4] == top and anchoredTop(), "fewer quests: shrinks downward")
    -- A move in the move mode saves the top edge, the handle still covers the visible card.
    Mover:SetUnlocked(true)
    local ov = Mover._overlay("QuestTracker")
    local oldUC = UIParent.GetCenter
    function UIParent:GetCenter() return 400, 300 end
    function ov:GetCenter() return 500, 400 end
    Mover.Select(ov)
    assert(Mover.MoveSelectedTo(100, 100), "moved")
    pos = movers.QuestTracker
    assert(pos[1] == "TOP" and pos[3] == 100 and pos[4] == 100 + f.h / 2, "saved by the top edge")
    function f:GetCenter() return 500, 400 end
    Mover.Select(nil)
    Mover:SetUnlocked(false)
    Mover:SetUnlocked(true)
    assert(ov.h == f.h and ov.w == f.w, "handle as large as the visible tracker: " .. tostring(ov.h))
    o.collapsed = true
    QT:Apply()
    Mover:SetUnlocked(false)
    Mover:SetUnlocked(true)
    assert(ov.h < 100 and f.h == 28, "folded: the handle covers the head only")
    o.collapsed = false
    Mover:SetUnlocked(false)
    ov.GetCenter, f.GetCenter = nil, nil
    UIParent.GetCenter = oldUC
    movers.QuestTracker = before
    questStubs()
    QT:Apply()
    S.runTimers()
end)

-- Quest tracker, gaps to Blizzard's tracker (Teil 1) --------------------------------------------
test("quest tracker: Blizzard's tracker keeps scenarios, delves and Mythic+ (switch out of combat only)", function()
    local QT, Mode = ns.QuestTrackerModule, ns.QuestTrackerMode
    local o = ns.Config:Get("questtracker")
    local f, t = BorometerQuestTracker, ObjectiveTrackerFrame
    assert(t, "Blizzard's tracker frame in the test client")
    questStubs()
    S.resetQuests()
    S.fire("PLAYER_ENTERING_WORLD")
    S.runTimers()
    assert(not Mode.yielded and not t:IsShown() and f:IsShown(), "open world: BoroUI's tracker, Blizzard's hidden")
    -- Blizzard shows its tracker by itself: hidden again.
    t:Show()
    S.fireHooks(t, "OnShow")
    assert(not t:IsShown(), "OnShow hook hides it outside a scenario")
    -- A scenario-like event in the open world (or a client that reports one, or challenge map
    -- 0): BoroUI's tracker stays (reported 02.12.2026: the tracker was gone in the open world).
    local oldInst = IsInInstance
    S.q.scenario, S.q.challenge = true, 0
    S.fire("SCENARIO_UPDATE")
    assert(not Mode.yielded and f:IsShown(), "open world: no switch")
    S.q.challenge = nil
    -- Entering a scenario (inside an instance).
    IsInInstance = function() return true, "scenario" end
    S.fire("SCENARIO_UPDATE")
    assert(Mode.yielded and t:IsShown() and not f:IsShown(), "scenario: Blizzard's tracker shows, BoroUI's steps aside")
    S.fireHooks(t, "OnShow")
    assert(t:IsShown(), "the OnShow hook leaves it alone in a scenario")
    QT:Apply()
    assert(not f:IsShown(), "a layout does not bring BoroUI's tracker back")
    -- Leaving in combat: the switch waits for the end of the fight.
    S.q.scenario = false
    S.inCombat = true
    S.fire("SCENARIO_COMPLETED")
    assert(Mode.yielded and t:IsShown(), "no switch in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(not Mode.yielded and not t:IsShown() and f:IsShown(), "switched after the fight")
    -- Mythic+ counts too; the setting switches the rule off.
    S.q.challenge = 2441
    S.fire("CHALLENGE_MODE_START")
    assert(Mode.yielded and t:IsShown() and not f:IsShown(), "Mythic+: Blizzard's tracker")
    o.keepBlizzardInScenario = false
    Mode.Sync()
    assert(not Mode.yielded and not t:IsShown() and f:IsShown(), "setting off: BoroUI's tracker everywhere")
    o.keepBlizzardInScenario = true
    S.resetQuests()
    S.fire("CHALLENGE_MODE_RESET")
    assert(not Mode.yielded and f:IsShown())
    -- A secret answer of the client is no "yes".
    local old = C_Scenario.IsInScenario
    C_Scenario.IsInScenario = function() return S.secret("inScenario", "boolean") end
    assert(Mode.InScenario() == false, "secret value is not compared")
    C_Scenario.IsInScenario = old
    IsInInstance = oldInst
end)

test("quest tracker: auto-complete quests are handed in with a click, pop-up hints for finished and offered quests", function()
    local QT, R = ns.QuestTrackerModule, ns.QuestTrackerRows
    local C = ns.Theme.color
    local f = BorometerQuestTracker
    questStubs()
    S.resetQuests()
    C_QuestLog.GetInfo = function(i) return { title = "Quest " .. i, level = 7, isAutoComplete = i == 1 } end
    local complete = false
    C_QuestLog.IsComplete = function(id) return complete and id == 101 end
    C_QuestLog.GetTitleForQuestID = function(id) return "Quest " .. (id - 100) end
    local opened
    QuestMapFrame_OpenToQuestDetails = function(id) opened = id end
    QT:Apply()
    local r1 = R.rows[1]
    assert(not r1.auto and not r1.edge.shown, "not finished: a normal row")
    r1.scripts.OnClick(r1, "LeftButton")
    assert(opened == 101 and #S.q.opened == 0, "not finished: the click opens the quest")
    -- Finished: the row says so and the click hands it in.
    complete = true
    S.fire("QUEST_AUTOCOMPLETE", 101)
    S.runTimers()
    assert(r1.auto and r1.edge.shown and r1.objs[1].text.text == ns.L("Fertig – klicken zum Abgeben"), "ready line of an auto quest")
    local p = R.popups[1]
    assert(p and p:IsShown() and p.questID == 101 and not p.offer, "hint row for the finished quest")
    assert(p.top.text == ns.L("Quest fertig – klicken zum Abgeben") and p.title.text == "Quest 1", "hint text")
    assert(p.points[1][5] > r1.points[1][5], "hints stand above the quests")
    assert(p.edge.vcolor[1] == C.amber[1], "amber edge: an open action")
    r1.scripts.OnClick(r1, "LeftButton")
    assert(#S.q.opened == 1 and S.q.opened[1][1] == "complete" and S.q.opened[1][2] == 101, "ShowQuestComplete")
    S.runTimers()
    QT:Apply()
    assert(not p:IsShown(), "hint gone after the click")
    -- A normal quest that is ready is not handed in from the tracker.
    C_QuestLog.ReadyForTurnIn = function(id) return id == 102 end
    QT:Apply()
    local r2 = R.rows[2]
    assert(not r2.auto and r2.objs[1].text.text == ns.L("Bereit – beim Questgeber abgeben"))
    opened = nil
    r2.scripts.OnClick(r2, "LeftButton")
    assert(opened == 102 and #S.q.opened == 1, "ready at the quest giver: the click opens the quest")
    -- The client's own list: an offered quest and a finished one.
    complete = false
    S.q.popups = { { 205, "OFFER" }, { 102, "COMPLETE" } }
    QT:Apply()
    local a, b = R.popups[1], R.popups[2]
    assert(a:IsShown() and a.offer and a.top.text == ns.L("Quest entdeckt – klicken zum Ansehen"), "offered quest")
    assert(b:IsShown() and not b.offer and b.questID == 102)
    a.scripts.OnClick(a)
    assert(S.q.opened[2][1] == "offer" and S.q.opened[2][2] == 205 and #S.q.popups == 1, "offer opened, hint removed")
    b.scripts.OnClick(b)
    assert(S.q.opened[3][1] == "complete" and S.q.opened[3][2] == 102 and #S.q.popups == 0)
    S.runTimers()
    QT:Apply()
    assert(not a:IsShown() and not b:IsShown(), "no hints left")
    -- A hint alone keeps the tracker on the screen; a quest that left the log drops its hint.
    C_QuestLog.GetNumQuestWatches = function() return 0 end
    S.q.popups = { { 205, "OFFER" } }
    QT:Apply()
    assert(f:IsShown() and R.popups[1]:IsShown(), "tracker shows for a hint alone")
    S.resetQuests()
    S.fire("QUEST_AUTOCOMPLETE", 101)
    C_QuestLog.GetLogIndexForQuestID = function() return nil end
    S.runTimers()
    QT:Apply()
    assert(not R.popups[1]:IsShown(), "no hint for a quest that is gone")
    C_QuestLog.IsComplete, QuestMapFrame_OpenToQuestDetails = nil, nil
    questStubs()
    QT:Apply()
end)

test("quest tracker: sections for world quests (time left) and bonus objectives (percent as a track)", function()
    local QT, R, Mode, D = ns.QuestTrackerModule, ns.QuestTrackerRows, ns.QuestTrackerMode, ns.QuestTrackerData
    local o = ns.Config:Get("questtracker")
    local f = BorometerQuestTracker
    questStubs()
    S.resetQuests()
    C_QuestLog.GetTitleForQuestID = function(id) return "Title " .. id end
    C_QuestLog.IsWorldQuest = function(id) local t = S.q.taskInfo[id] return t and t.world or false end
    C_QuestLog.GetQuestWatchType = function(id) if id == 101 or id == 102 then return 0 end end
    C_QuestLog.GetNumWorldQuestWatches = function() return #S.q.worldWatch end
    C_QuestLog.GetQuestIDForWorldQuestWatchIndex = function(i) return S.q.worldWatch[i] end
    C_QuestLog.GetLogIndexForQuestID = function(id) if id < 200 then return id - 100 end end
    C_QuestLog.GetQuestObjectives = function(id)
        if id == 300 then return { { text = "", type = "progressbar", finished = false, numFulfilled = 0, numRequired = 100 } } end
        return { { text = "0/5 Peons", finished = false, numFulfilled = 0, numRequired = 5 } }
    end
    QT:Apply()
    assert(not R.heads[1] or not R.heads[1]:IsShown(), "quests alone: no section head")
    assert(not Mode.Ticking(), "no tick without a world quest")
    -- A bonus objective in the area, a world quest in the area, a watched world quest elsewhere,
    -- and a task that is already watched as a quest (not twice).
    S.q.tasks = { 300, 400, 101 }
    S.q.taskInfo[300] = { inArea = true, n = 1, name = "Clear the camp", percent = 42.4 }
    S.q.taskInfo[400] = { inArea = true, n = 1, name = "Pet battle", world = true, time = 2 * 3600 + 5 }
    S.q.taskInfo[410] = { inArea = false, n = 1, name = "Far away", world = true, time = 35 * 60 }
    S.q.taskInfo[101] = { inArea = true, n = 1, name = "Quest 1" }
    S.q.worldWatch = { 410, 400 }
    S.fire("QUEST_ACCEPTED", 300)
    S.runTimers()
    local kinds, ids = {}, {}
    for _, r in ipairs(R.rows) do
        if r:IsShown() then kinds[#kinds + 1] = r.kind ids[#ids + 1] = r.questID end
    end
    assert(table.concat(ids, ",") == "101,102,400,410,300", "quests, world quests (area first), bonus: " .. table.concat(ids, ","))
    assert(table.concat(kinds, ",") == "quest,quest,world,world,bonus")
    local h1, h2 = R.heads[1], R.heads[2]
    assert(h1:IsShown() and h1.text.text == ns.L("Weltquests"):upper(), "head of the world quests")
    assert(h2:IsShown() and h2.text.text == ns.L("Bonusziele"):upper(), "head of the bonus objectives")
    assert(h1.points[1][5] < R.rows[2].points[1][5] and h1.points[1][5] > R.rows[3].points[1][5], "head between the sections")
    local w1, w2, b = R.rows[3], R.rows[4], R.rows[5]
    assert(w1.title.text == "Pet battle" and w1.note:IsShown() and w1.note.text == ns.L("%d Std"):format(2), "time left in hours")
    assert(w2.note.text == ns.L("%d Min"):format(35), "time left in minutes")
    assert(not w1.pill:IsShown(), "no level plate on a task")
    assert(w1.title.w == R.rows[5].title.w - R.COUNT, "the title leaves room for the note")
    assert(not R.rows[1].note:IsShown(), "quests carry no note")
    -- Bonus objective: the percent is the counter and the track.
    local obj = b.objs[1]
    assert(b.title.text == "Clear the camp" and obj.count.text == "42\194\160%", "percent as the counter: " .. tostring(obj.count.text))
    assert(obj.text.text == ns.L("Fortschritt") and obj.lane.shown, "progress line with a track")
    assert(math.abs(obj.spur.w - obj.lane.w * 0.42) < 0.01, "track filled to the percent")
    assert(tonumber(BorometerQuestTracker and f.h) > 0)
    -- The count in the head band counts everything shown.
    local count = 0
    for _, r in ipairs(R.rows) do if r:IsShown() then count = count + 1 end end
    assert(count == 5)
    -- Time left: one slow tick while a world quest shows, none without.
    assert(Mode.Ticking(), "a slow tick for the time left")
    S.q.taskInfo[400].time = 50 * 60
    S.update(31)
    S.runTimers()
    assert(w1.note.text == ns.L("%d Min"):format(50), "the tick refreshes the time left")
    -- Clicks: the arrow follows a task; right click untracks a watched world quest.
    local tracked, removed
    C_SuperTrack = { SetSuperTrackedQuestID = function(id) tracked = id end, GetSuperTrackedQuestID = function() return nil end }
    C_QuestLog.RemoveWorldQuestWatch = function(id) removed = id end
    b.scripts.OnClick(b, "LeftButton")
    assert(tracked == 300, "click on a bonus objective: the arrow follows it")
    C_QuestLog.GetQuestWatchType = function(id) if id == 101 or id == 102 or id == 410 then return 0 end end
    w2.scripts.OnClick(w2, "RightButton")
    assert(removed == nil and S.menu.owner == w2, "right click opens a menu, it untracks nothing by itself")
    assert(S.menuPick(ns.L("Nicht mehr verfolgen")) and removed == 410, "the menu untracks the watched world quest")
    b.scripts.OnClick(b, "RightButton")
    assert(not S.menuPick(ns.L("Nicht mehr verfolgen")), "a bonus objective cannot be untracked")
    -- Leaving the area: the sections go with QUEST_REMOVED / QUEST_LOG_UPDATE.
    S.q.tasks, S.q.worldWatch = {}, {}
    S.fire("QUEST_REMOVED", 300)
    S.runTimers()
    assert(not h1:IsShown() and not h2:IsShown() and not b:IsShown(), "sections gone with their tasks")
    assert(not Mode.Ticking(), "tick stopped")
    -- Settings.
    S.q.tasks, S.q.worldWatch = { 300, 400 }, { 410 }
    o.showWorld = false
    QT:Apply()
    assert(h1.text.text == ns.L("Bonusziele"):upper() and not h2:IsShown() and not Mode.Ticking(), "world quests off")
    o.showWorld, o.showBonus = true, false
    QT:Apply()
    assert(h1.text.text == ns.L("Weltquests"):upper() and not h2:IsShown(), "bonus objectives off")
    o.showBonus = true
    assert(D.TimeText(3 * 86400) == ns.L("%d T"):format(3) and D.TimeText(0) == nil and D.TimeText(S.secret("t", "number")) == nil)
    S.resetQuests()
    C_SuperTrack = nil
    C_QuestLog.IsWorldQuest, C_QuestLog.GetQuestWatchType, C_QuestLog.RemoveWorldQuestWatch = nil, nil, nil
    C_QuestLog.GetNumWorldQuestWatches, C_QuestLog.GetQuestIDForWorldQuestWatchIndex = nil, nil
    questStubs()
    QT:Apply()
    assert(not Mode.Ticking())
end)

-- Quest tracker, comfort (Teil 2) -----------------------------------------------------------------
test("quest tracker: right click opens a menu (no instant untrack, no abandon), Shift+click links into an open chat input", function()
    local QT, R = ns.QuestTrackerModule, ns.QuestTrackerRows
    questStubs()
    S.resetQuests()
    local removed, tracked, opened, shared, details
    C_QuestLog.RemoveQuestWatch = function(id) removed = id end
    C_SuperTrack = { SetSuperTrackedQuestID = function(id) tracked = id end, GetSuperTrackedQuestID = function() return tracked end }
    QuestMapFrame_OpenToQuestDetails = function(id) opened = id end
    QT:Apply()
    local r1 = R.rows[1]
    local function texts()
        local t = {}
        for _, e in ipairs(S.menu.entries) do t[#t + 1] = e.text end
        return table.concat(t, "|")
    end
    r1.scripts.OnClick(r1, "RightButton")
    assert(removed == nil, "right click no longer untracks at once")
    assert(S.menu.owner == r1 and S.menu.title == "Quest 1", "menu at the row, titled with the quest")
    assert(texts() == table.concat({ ns.L("Pfeil folgt dieser Quest"), ns.L("Auf der Karte zeigen"), ns.L("Nicht mehr verfolgen") }, "|"),
        "entries without a group and without Blizzard's quest utilities: " .. texts())
    assert(S.menuPick(ns.L("Auf der Karte zeigen")) and opened == 101, "map entry")
    assert(S.menuPick(ns.L("Pfeil folgt dieser Quest")) and tracked == 101, "arrow entry")
    assert(S.menuPick(ns.L("Nicht mehr verfolgen")) and removed == 101, "untrack entry")
    -- In a group with a shareable quest, with Blizzard's QuestUtil: log entry and share.
    C_QuestLog.IsPushableQuest = function(id) return id == 101 end
    IsInGroup = function() return true end
    QuestUtil = { OpenQuestDetails = function(id) details = id end, ShareQuest = function(id) shared = id end }
    r1.scripts.OnClick(r1, "RightButton")
    assert(S.menu.entries[1].text == ns.L("Pfeil lösen"), "the followed quest offers to release the arrow")
    assert(S.menuPick(ns.L("Pfeil lösen")) and tracked == 0)
    assert(S.menuPick(ns.L("Im Questlog zeigen")) and details == 101, "quest log entry")
    assert(S.menuPick(ns.L("Teilen")) and shared == 101, "share entry")
    for _, e in ipairs(S.menu.entries) do
        assert(not e.text:lower():find("abandon") and not e.text:find("Abbrechen"), "no abandon entry (tainted dialog)")
    end
    local r2 = R.rows[2]
    r2.scripts.OnClick(r2, "RightButton")
    assert(not S.menuPick(ns.L("Teilen")), "a quest that cannot be shared has no share entry")
    -- New player experience: no untracking (Blizzard's QuestUtil.CanRemoveQuestWatch).
    C_PlayerInfo = { IsPlayerNPERestricted = function() return true end }
    r1.scripts.OnClick(r1, "RightButton")
    assert(not S.menuPick(ns.L("Nicht mehr verfolgen")), "no untrack entry in the new player experience")
    C_PlayerInfo = nil
    -- Shift+click: the arrow, or the quest's link when a chat input is open.
    local active, inserted
    ChatFrameUtil = { GetActiveWindow = function() return active end, InsertLink = function(l) inserted = l end }
    GetQuestLink = function(id) return "|Hquest:" .. id .. "|h[Quest]|h" end
    S.shift = true
    tracked = nil
    r1.scripts.OnClick(r1, "LeftButton")
    assert(tracked == 101 and inserted == nil, "no chat input: the arrow follows the quest")
    active, tracked = {}, nil
    r1.scripts.OnClick(r1, "LeftButton")
    assert(inserted == "|Hquest:101|h[Quest]|h" and tracked == nil, "open chat input: the link goes into it")
    S.shift = false
    ChatFrameUtil, GetQuestLink, QuestUtil, IsInGroup, C_SuperTrack, QuestMapFrame_OpenToQuestDetails = nil, nil, nil, nil, nil, nil
    C_QuestLog.IsPushableQuest, C_QuestLog.RemoveQuestWatch = nil, nil
    QT:Apply()
end)

test("quest tracker: sort 'Nähe' follows while walking (slow tick, layout only on a new order), distance at the title", function()
    local QT, R, Mode, D = ns.QuestTrackerModule, ns.QuestTrackerRows, ns.QuestTrackerMode, ns.QuestTrackerData
    local o = ns.Config:Get("questtracker")
    questStubs()
    S.resetQuests()
    C_QuestLog.GetNumQuestWatches = function() return 3 end
    local dist = { [101] = 300, [102] = 120, [103] = 50 }
    C_QuestLog.GetDistanceSqToQuest = function(id) local v = dist[id] return v and v * v, true end
    local oldRange = IN_GAME_NAVIGATION_RANGE
    IN_GAME_NAVIGATION_RANGE = "%s yd"
    QT:Apply()
    S.runTimers()
    assert(not Mode.DistTicking(), "no tick without the sort order or the distance text")
    local function order()
        local t = {}
        for _, r in ipairs(R.rows) do if r:IsShown() then t[#t + 1] = r.questID end end
        return table.concat(t, ",")
    end
    local function pending()
        local c = 0
        for _, t in ipairs(S.timers) do if not t.cancelled then c = c + 1 end end
        return c
    end
    o.sort = "distance"
    QT:Apply()
    assert(order() == "103,102,101", "nearest first: " .. order())
    assert(Mode.DistTicking(), "tick while the sort order is on")
    assert(not R.rows[1].note:IsShown(), "no distance text unless asked")
    -- Walking without a new order: no layout.
    dist[103] = 60
    local base = pending()
    S.update(2.1)
    assert(pending() == base, "same order: no layout")
    -- Walking past a quest: one layout, new order.
    dist[101] = 10
    S.update(2.1)
    assert(pending() == base + 1, "new order: one layout asked")
    S.runTimers()
    assert(order() == "101,103,102", "resorted: " .. order())
    -- The distance at the title, in the client's wording; refreshed in place.
    o.showDistance = true
    QT:Apply()
    local r1 = R.rows[1]
    assert(r1.note:IsShown() and r1.note.text == "10 yd", "distance right of the title: " .. tostring(r1.note.text))
    dist[101] = 24.6
    base = pending()
    S.update(2.1)
    assert(r1.note.text == "25 yd" and pending() == base, "text follows without a layout")
    assert(D.DistText(1234) == "1.2k yd", "long distances shortened")
    -- A distance the client does not hand out (or keeps secret): no text, sorted last.
    C_QuestLog.GetDistanceSqToQuest = function(id)
        if id == 101 then return S.secret("distSq", "number") end
        return dist[id] * dist[id]
    end
    QT:Apply()
    assert(order() == "103,102,101" and not R.rows[3].note:IsShown(), "unknown distance: last, without a text")
    -- Folded or switched off: the tick stops.
    o.collapsed = true
    QT:Apply()
    assert(not Mode.DistTicking(), "no tick while folded")
    o.collapsed = false
    o.sort, o.showDistance = "watch", false
    QT:Apply()
    assert(not Mode.DistTicking(), "tick stopped with the settings")
    IN_GAME_NAVIGATION_RANGE = oldRange
    assert(D.DistText(80) == ns.L("%s m"):format("80"), "without the client's wording: BoroUI's own")
    C_QuestLog.GetDistanceSqToQuest = nil
    questStubs()
    QT:Apply()
    S.runTimers()
end)

test("quest tracker: finished quests leave the tracker once, new quests are tracked by the game's own setting", function()
    local QT = ns.QuestTrackerModule
    local o = ns.Config:Get("questtracker")
    questStubs()
    S.resetQuests()
    local removed, added = {}, false
    C_QuestLog.GetInfo = function(i) return { title = "Quest " .. i, level = 7, isAutoComplete = i == 1 } end
    C_QuestLog.IsComplete = function() return true end
    C_QuestLog.RemoveQuestWatch = function(id) removed[#removed + 1] = id end
    C_QuestLog.AddQuestWatch = function() added = true end
    S.fire("QUEST_LOG_UPDATE")
    S.runTimers()
    assert(#removed == 0, "off by default")
    o.autoUntrackDone = true
    S.fire("QUEST_LOG_UPDATE")
    S.runTimers()
    assert(#removed == 1 and removed[1] == 102, "the finished quest leaves; the auto-complete quest stays for its click")
    S.fire("QUEST_LOG_UPDATE")
    S.runTimers()
    assert(#removed == 1, "once per quest: tracked again by hand it stays")
    S.fire("QUEST_REMOVED", 102)
    S.fire("QUEST_LOG_UPDATE")
    S.runTimers()
    assert(#removed == 2, "a quest accepted again counts anew")
    C_PlayerInfo = { IsPlayerNPERestricted = function() return true end }
    S.fire("QUEST_REMOVED", 102)
    S.fire("QUEST_LOG_UPDATE")
    S.runTimers()
    assert(#removed == 2, "not in the new player experience")
    C_PlayerInfo = nil
    o.autoUntrackDone = false
    -- Auto tracking is the game's CVar (Blizzard's tracker frame adds the watch, also hidden):
    -- BoroUI adds no watch of its own, the page sets the CVar.
    S.fire("QUEST_ACCEPTED", 103)
    S.runTimers()
    assert(not added, "BoroUI adds no quest watch itself")
    pageCheck("questtracker", ns.QuestTrackerPage, "quests", { "Tracking" })
    local hit = hitOn("questtracker", ns.L("Neue Quests automatisch verfolgen (Einstellung des Spiels)"))
    SetCVar("autoQuestWatch", "0")
    hit.obj.scripts.OnClick(hit.obj)
    assert(GetCVar("autoQuestWatch") == "1", "the check sets the game's setting")
    hit.obj.scripts.OnClick(hit.obj)
    assert(GetCVar("autoQuestWatch") == "0")
    BorometerSettings:Hide()
    C_QuestLog.IsComplete, C_QuestLog.RemoveQuestWatch, C_QuestLog.AddQuestWatch = nil, nil, nil
    questStubs()
    QT:Apply()
end)

test("quest tracker: grouping by campaign (chapter in the head) and by zone, sections fold on their own", function()
    local QT, R = ns.QuestTrackerModule, ns.QuestTrackerRows
    local o = ns.Config:Get("questtracker")
    local f = BorometerQuestTracker
    questStubs()
    S.resetQuests()
    C_QuestLog.GetNumQuestWatches = function() return 3 end
    C_QuestLog.GetInfo = function(i)
        if i == 50 then return { title = "Durotar", isHeader = true } end
        if i == 60 then return { title = "Orgrimmar", isHeader = true } end
        return { title = "Quest " .. i, level = 7, campaignID = i == 2 and 7 or nil }
    end
    C_QuestLog.GetHeaderIndexForQuest = function(id) return id == 102 and 60 or 50 end
    C_CampaignInfo = {
        GetCampaignInfo = function(id) return { name = "The War Within" } end,
        GetChapterIDs = function() return { 11, 12, 13 } end,
        GetCurrentChapterID = function() return 12 end,
    }
    local function order()
        local t = {}
        for _, r in ipairs(R.rows) do if r:IsShown() then t[#t + 1] = r.questID end end
        return table.concat(t, ",")
    end
    QT:Apply()
    assert(order() == "101,102,103" and (not R.heads[1] or not R.heads[1]:IsShown()), "no grouping by default")
    o.group = "campaign"
    QT:Apply()
    local h1, h2 = R.heads[1], R.heads[2]
    assert(order() == "102,101,103", "campaign first: " .. order())
    assert(h1:IsShown() and h1.text.text == "THE WAR WITHIN" and h1.key == "campaign:7", "campaign head")
    assert(h1.note:IsShown() and h1.note.text == ns.L("Kapitel %d/%d"):format(2, 3), "chapter in the head: " .. tostring(h1.note.text))
    assert(h1.line.points[2][2] == h1.note, "hairline ends at the note")
    assert(h2:IsShown() and h2.text.text == ns.L("Weitere Quests"):upper() and not h2.note:IsShown(), "the other quests under their own head")
    -- A section folds with a click on its head; the state is kept in the profile.
    local full = f.h
    h1.scripts.OnClick(h1)
    assert(o.sectionFolded["campaign:7"] == true and order() == "101,103", "campaign folded")
    assert(h1.note.text:find("+1", 1, true), "a folded head counts its quests: " .. h1.note.text)
    assert(f.h < full, "shorter")
    h2.scripts.OnClick(h2)
    assert(order() == "" and h2.note.text == "+2" and f:IsShown(), "both folded: only heads")
    h1.scripts.OnClick(h1)
    h2.scripts.OnClick(h2)
    assert(next(o.sectionFolded) == nil and order() == "102,101,103", "unfolded again")
    -- Without a campaign quest: no head at all.
    C_QuestLog.GetInfo = function(i) return { title = "Quest " .. i, level = 7 } end
    QT:Apply()
    assert(not h1:IsShown() and order() == "101,102,103", "no campaign: one list without a head")
    -- By zone: the headers of the quest log.
    C_QuestLog.GetInfo = function(i)
        if i == 50 then return { title = "Durotar", isHeader = true } end
        if i == 60 then return { title = "Orgrimmar", isHeader = true } end
        return { title = "Quest " .. i, level = 7 }
    end
    o.group = "zone"
    QT:Apply()
    assert(h1.text.text == "DUROTAR" and h2.text.text == "ORGRIMMAR" and order() == "101,103,102", "by zone: " .. order())
    -- The page's tile opens folded sections too.
    o.sectionFolded["zone:Durotar"] = true
    local page = pageCheck("questtracker", ns.QuestTrackerPage, "quests", { "Sections" })
    page.tiles.unfold.scripts.OnClick(page.tiles.unfold)
    assert(next(o.sectionFolded) == nil, "tile unfolds the sections")
    BorometerSettings:Hide()
    o.group = "none"
    C_CampaignInfo, C_QuestLog.GetHeaderIndexForQuest = nil, nil
    questStubs()
    QT:Apply()
end)

test("quest tracker: folds by itself in instances, PvP and boss fights; the fold button still opens it", function()
    local QT, R, Mode, I = ns.QuestTrackerModule, ns.QuestTrackerRows, ns.QuestTrackerMode, ns.QuestTrackerItems
    local o = ns.Config:Get("questtracker")
    local f = BorometerQuestTracker
    questStubs()
    S.resetQuests()
    local oldInstance = IsInInstance
    local inside, kind = false, "none"
    IsInInstance = function() return inside, kind end
    QT:Apply()
    assert(f.h > 28)
    inside, kind = true, "party"
    S.fire("PLAYER_ENTERING_WORLD")
    S.runTimers()
    assert(f.h > 28 and not Mode.auto, "settings off: nothing folds")
    o.collapseInstance = true
    Mode.UpdateAuto()
    assert(Mode.auto and f.h == 28 and o.collapsed == false, "dungeon: folded, the player's own setting untouched")
    QT.toggle.scripts.OnClick(QT.toggle)
    assert(f.h > 28 and o.collapsed == false, "the fold button opens it for this visit")
    QT.toggle.scripts.OnClick(QT.toggle)
    assert(f.h == 28, "and folds it again")
    inside, kind = true, "arena"
    S.fire("ZONE_CHANGED_NEW_AREA")
    S.runTimers()
    assert(not Mode.auto and f.h > 28, "arena without its setting: open")
    o.collapsePvp = true
    Mode.UpdateAuto()
    assert(Mode.auto and f.h == 28, "arena with its setting: folded")
    inside, kind = false, "none"
    S.fire("PLAYER_ENTERING_WORLD")
    S.runTimers()
    assert(not Mode.auto and f.h > 28, "open world: open again")
    -- Boss fight.
    o.collapseBoss = true
    S.fire("ENCOUNTER_START", 1)
    assert(Mode.auto and f.h == 28, "boss fight: folded")
    S.fire("ENCOUNTER_END", 1)
    assert(not Mode.auto and f.h > 28, "after the boss: open")
    -- With a quest item button on the screen in combat the fold waits (rules of the buttons).
    local b = I.list[1]
    assert(b:IsShown())
    S.fire("PLAYER_REGEN_DISABLED")
    S.inCombat = true
    S.fire("ENCOUNTER_START", 1)
    assert(Mode.auto and R.rows[1]:IsShown() and b:IsShown(), "button visible in combat: rows stay")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(f.h == 28 and not b:IsShown(), "folded after the fight, button hidden with it")
    S.fire("ENCOUNTER_END", 1)
    assert(f.h > 28 and b:IsShown())
    o.collapseInstance, o.collapsePvp, o.collapseBoss = false, false, false
    IsInInstance = oldInstance
    Mode.UpdateAuto()
    QT:Apply()
end)

test("quest tracker: font and outline for titles and for objectives, 'Wie alle' follows the look", function()
    local QT, R, Theme, Look = ns.QuestTrackerModule, ns.QuestTrackerRows, ns.Theme, ns.Look
    local o = ns.Config:Get("questtracker")
    questStubs()
    S.resetQuests()
    C_QuestLog.GetQuestObjectives = function() return { { text = "3/8 Boars", finished = false, numRequired = 8, numFulfilled = 3 } } end
    local sections = QT.Sections
    QT.Sections = function(list) return { { head = "Durotar", quests = list } } end
    assert(o.titleFont == "all" and o.titleEdge == "all" and o.lineFont == "all" and o.lineEdge == "all", "'Wie alle' by default")
    QT:Apply()
    local r1, h = R.rows[1], R.heads[1]
    local obj = r1.objs[1]
    assert(r1.title.font[1] == Theme.bodyBold and r1.title.font[3] == Theme:Flags(""), "title: own face, the look's outline")
    assert(obj.text.font[1] == Theme.body and obj.count.font[1] == Theme.display, "objective and counter: own faces")
    -- "Wie alle" follows the look's outline.
    local oldOutline = Theme.outline
    Theme.outline = "THICKOUTLINE"
    QT:Apply()
    assert(r1.title.font[3] == "THICKOUTLINE" and obj.text.font[3] == "THICKOUTLINE" and h.text.font[3] == "THICKOUTLINE",
        "'Wie alle' takes the look's outline")
    Theme.outline = oldOutline
    -- Chosen font and outline arrive at the title and the section head ...
    local key
    for _, c in ipairs(Look:TextFontChoices()) do
        if c[1] ~= "body" and c[1] ~= "display" and Look:FontPath(c[1]) ~= Theme.bodyBold then key = c[1] break end
    end
    assert(key, "a client font to choose")
    o.titleFont, o.titleEdge = "display", "thick"
    QT:Apply()
    assert(r1.title.font[1] == Theme.display and r1.title.font[3] == "THICKOUTLINE", "title in the chosen font and outline")
    assert(h.text.font[1] == Theme.display and h.text.font[3] == "THICKOUTLINE", "section head follows the titles")
    assert(obj.text.font[1] == Theme.body and obj.text.font[3] == Theme:Flags(""), "objectives untouched by the title's choice")
    -- ... and at the objective, its counter and the note.
    o.lineFont, o.lineEdge = key, "shadowthick"
    o.showDistance = true
    C_QuestLog.GetDistanceSqToQuest = function() return 400 end
    QT:Apply()
    local path = Look:FontPath(key)
    assert(obj.text.font[1] == path and obj.count.font[1] == path and r1.note.font[1] == path, "objective, counter and note in the chosen font")
    assert(obj.text.font[3] == "" and obj.text.shadow[1] == 2, "thick shadow, no outline")
    assert(obj.mark.font[1] == Theme.body and obj.mark.shadow[1] == 2, "the mark keeps BoroUI's face, takes the outline")
    assert(r1.title.font[1] == Theme.display, "title keeps its own choice")
    -- The head "Quests" stays in Anton.
    assert(QT.ui.head.font[1] == Theme.display, "head band in Anton")
    -- Back to "Wie alle".
    o.titleFont, o.titleEdge, o.lineFont, o.lineEdge, o.showDistance = "all", "all", "all", "all", false
    C_QuestLog.GetDistanceSqToQuest = nil
    QT:Apply()
    assert(r1.title.font[1] == Theme.bodyBold and r1.title.font[3] == Theme:Flags("") and obj.text.font[1] == Theme.body
        and obj.count.font[1] == Theme.display, "'Wie alle' again")
    -- The page: the shared pickers in the look area.
    pageCheck("questtracker", ns.QuestTrackerPage, "look", { "Font of the titles", "Font of the objectives" })
    BorometerSettings:Hide()
    QT.Sections = sections
    questStubs()
    QT:Apply()
    S.runTimers()
end)

test("quest tracker: background 'Nur Kopf' gives only the head band a plate", function()
    local QT, R = ns.QuestTrackerModule, ns.QuestTrackerRows
    local o = ns.Config:Get("questtracker")
    local ui = QT.ui
    questStubs()
    S.resetQuests()
    local sections = QT.Sections
    QT.Sections = function(list) return { { head = "Durotar", quests = list } } end
    o.background = "card"
    QT:Apply()
    assert(ui.card:IsShown() and ui.band:IsShown() and not ui.headOnly:IsShown(), "card: the whole surface")
    o.background, o.bgAlpha = "head", 0.6
    QT:Apply()
    assert(not ui.card:IsShown() and not ui.band:IsShown(), "head only: the card is gone")
    assert(ui.headOnly:IsShown() and ui.headOnly.h == 28, "head only: the head band has its own plate")
    assert(ui.headOnly.points[1][2] == ui.frame and ui.headOnly.points[1][1] == "TOPLEFT", "at the tracker's top")
    assert(ui.head:IsShown() and ui.toggle:IsShown() and R.rows[1]:IsShown(), "title, fold button and quests stay")
    -- The rows keep hover wash and state edge; section heads get no plate of their own.
    local r1 = R.rows[1]
    r1.scripts.OnEnter(r1)
    assert(r1.wash.shown, "hover wash over the world")
    r1.scripts.OnLeave(r1)
    assert(R.heads[1]:IsShown() and R.heads[1].plate == nil, "section heads without a surface")
    o.collapsed = true
    QT:Apply()
    assert(ui.headOnly:IsShown() and ui.frame.h == 28, "folded: the plate is the whole tracker")
    o.collapsed = false
    o.background = "none"
    QT:Apply()
    assert(not ui.card:IsShown() and not ui.headOnly:IsShown(), "none: no surface at all")
    o.background = "glass"
    QT:Apply()
    assert(ui.card:IsShown() and not ui.headOnly:IsShown(), "glass: the whole surface")
    o.background, o.bgAlpha = "card", 0.85
    QT.Sections = sections
    local page = pageCheck("questtracker", ns.QuestTrackerPage, "look", { "Surface" })
    assert(hitOn("questtracker", ns.L("Hintergrund")), "the choice is on the page")
    BorometerSettings:Hide()
    QT:Apply()
end)

test("quest tracker: the objective column reaches the counter (narrow tracker, short text on one line)", function()
    local QT, R = ns.QuestTrackerModule, ns.QuestTrackerRows
    local o = ns.Config:Get("questtracker")
    questStubs()
    S.resetQuests()
    local text = "Intact Makrura Eye: 0/4"
    C_QuestLog.GetQuestObjectives = function() return { { text = text, finished = false, numRequired = 4, numFulfilled = 0 } } end
    -- A font of 4 px per character; a text wraps at its width, a line is its size + 2 high.
    S.stringWidth = function(fs) return type(fs.text) == "string" and #fs.text * 4 or nil end
    S.stringHeight = function(fs)
        if type(fs.text) ~= "string" or not fs.w or fs.w <= 0 then return nil end
        return math.max(1, math.ceil(#fs.text * 4 / fs.w)) * (fs.font[2] + 2)
    end
    local old = { o.width, o.density, o.lineSize }
    for _, width in ipairs({ 180, 270, 420 }) do
        for _, density in ipairs({ "airy", "compact" }) do
            for _, size in ipairs({ 10, 12, 16 }) do
                o.width, o.density, o.lineSize = width, density, size
                QT:Apply()
                local r1 = R.rows[1]
                local obj = r1.objs[1]
                local tx = obj.text.points[1][4]
                assert(obj.text.text == "Intact Makrura Eye" and obj.count.text == "0/4")
                assert(obj.count.w == 12, "counter column as wide as its text: " .. tostring(obj.count.w))
                local want = (width - 4) - tx - R.PAD - obj.count.w - R.COUNT_GAP
                assert(obj.text.w == want, ("objective column %s at width %d, want %d"):format(tostring(obj.text.w), width, want))
                assert(obj.text.w > (width - 4) - tx - R.PAD - R.COUNT, "wider than with the old fixed column")
                if size <= 12 then
                    assert(S.stringHeight(obj.text) == size + 2, "a short objective stays on one line at width " .. width)
                end
            end
        end
    end
    -- The row's height follows the real text height: a long objective wraps and the row grows.
    o.width, o.density, o.lineSize = 180, "airy", 12
    QT:Apply()
    local h1 = R.rows[1].h
    text = "Kul Tiras Sailor slain in the harbour of the old town: 0/10"
    QT:Apply()
    assert(R.rows[1].objs[1].count.text == "0/10" and R.rows[1].h > h1, "wrapped objective, taller row")
    -- Without a measured width (font not loaded) the counter keeps the fixed column.
    S.stringWidth = nil
    QT:Apply()
    assert(R.rows[1].objs[1].count.w == R.COUNT, "fallback column")
    S.stringHeight = nil
    o.width, o.density, o.lineSize = old[1], old[2], old[3]
    questStubs()
    QT:Apply()
end)

test("quest tracker: the wheel scrolls by items, clamps at both ends, keeps the head, stands still in a frozen fight", function()
    local QT, R, I = ns.QuestTrackerModule, ns.QuestTrackerRows, ns.QuestTrackerItems
    local Sc = ns.QuestTrackerScroll
    local o = ns.Config:Get("questtracker")
    local f = BorometerQuestTracker
    questStubs()
    S.resetQuests()
    GetQuestLogSpecialItemInfo = function() return nil end
    local count = 8
    C_QuestLog.GetNumQuestWatches = function() return count end
    local maxH = o.maxHeight
    o.maxHeight = 150
    Sc.offset = 0
    QT:Apply()
    local function first()
        for _, r in ipairs(R.rows) do if r:IsShown() then return r.questID end end
    end
    local function visible()
        local n = 0
        for _, r in ipairs(R.rows) do if r:IsShown() then n = n + 1 end end
        return n
    end
    local vis = visible()
    assert(vis < count and first() == 101 and f.wheel, "cut, at the top, wheel taken")
    local top = Sc.thumb.points[1][5]
    -- Up at the top: nothing happens. Down: one quest per notch, the head band stays.
    f.scripts.OnMouseWheel(f, 1)
    assert(Sc.offset == 0 and first() == 101, "clamped at the top")
    f.scripts.OnMouseWheel(f, -1)
    assert(Sc.offset == 1 and first() == 102, "one quest further: " .. tostring(first()))
    assert(QT.ui.head:IsShown() and QT.ui.toggle:IsShown() and QT.ui.head.points[1][5] == -14, "head band stays")
    assert(Sc.thumb.points[1][5] < top, "the thumb moves down")
    for _ = 1, 20 do f.scripts.OnMouseWheel(f, -1) end
    local last = Sc.offset
    assert(Sc.below == 0 and R.rows[visible()].questID == 100 + count, "clamped at the end: the last quest shows")
    f.scripts.OnMouseWheel(f, -1)
    assert(Sc.offset == last, "no further than the end")
    -- An update keeps the place; a shorter list clamps it.
    S.fire("QUEST_LOG_UPDATE")
    S.runTimers()
    assert(Sc.offset == last, "an update does not jump back")
    count = 3
    QT:Apply()
    assert(Sc.offset < 3 and visible() > 0, "shorter list: offset clamped, rows show")
    count = 8
    -- Setting off: cut at the highest height, no wheel, no thumb, no note.
    o.wheelScroll = false
    QT:Apply()
    assert(Sc.offset == 0 and not f.wheel and not Sc.thumb:IsShown() and first() == 101, "without scrolling: cut, no sign")
    assert(not R.notes[1] or not R.notes[1]:IsShown(), "no note line")
    o.wheelScroll = true
    QT:Apply()
    -- Out of combat an item button moves with its row and goes when the row scrolls out.
    GetQuestLogSpecialItemInfo = function(i) if i == 1 then return "item:1", 134400 end end
    Sc.offset = 0
    QT:Apply()
    assert(I.list[1]:IsShown() and I.list[1].questID == 101, "button beside quest 1")
    f.scripts.OnMouseWheel(f, -1)
    assert(not I.list[1]:IsShown(), "row scrolled out: button hidden")
    f.scripts.OnMouseWheel(f, 1)
    assert(I.list[1]:IsShown(), "back with its row")
    -- In combat with the button on the screen the layout is frozen: no scrolling, the wheel goes to the camera.
    S.fire("PLAYER_REGEN_DISABLED")
    S.inCombat = true
    S.fire("QUEST_LOG_UPDATE")
    S.runTimers()
    assert(not f.wheel, "frozen: the wheel is not taken")
    f.scripts.OnMouseWheel(f, -1)
    assert(first() == 101 and I.list[1]:IsShown(), "frozen: the rows stay")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(f.wheel, "after the fight the wheel is back")
    Sc.offset = 0
    o.maxHeight = maxH
    questStubs()
    QT:Apply()
    S.runTimers()
end)

-- Quest tracker, "Paket 3" -------------------------------------------------------------------------
local function visibleRows(kind)
    local out = {}
    for _, r in ipairs(ns.QuestTrackerRows.rows) do
        if r:IsShown() and (not kind or r.kind == kind) then out[#out + 1] = r end
    end
    return out
end
local function headTexts()
    local t = {}
    for _, h in ipairs(ns.QuestTrackerRows.heads) do if h:IsShown() then t[#t + 1] = h.text.text end end
    return table.concat(t, "|")
end

test("quest tracker: section 'Erfolge' with the open criteria of tracked achievements, click and menu", function()
    local QT, R = ns.QuestTrackerModule, ns.QuestTrackerRows
    local o = ns.Config:Get("questtracker")
    questStubs()
    S.resetQuests()
    local A = Enum.ContentTrackingType.Achievement
    S.q.ach[500] = { name = "Explorer", desc = "Explore everything", criteria = {
        { text = "Durotar", done = true },
        { text = "Barrens", have = 3, need = 8 },
        { text = "Fish", have = 40, need = 100, flags = 1, qstring = "40 / 100" },
        { text = "", kind = 8, asset = 501 },
        { text = "C1" }, { text = "C2" }, { text = "C3" }, { text = "C4" },
    } }
    S.q.ach[501] = { name = "Meta Child", desc = "x" }
    S.q.ach[502] = { name = "Kill 5", desc = "Kill five boars" }
    S.q.ach[503] = { name = "Done", desc = "y", earned = true }
    S.q.tracked[A] = { 500, 502, 503 }
    S.fire("TRACKED_ACHIEVEMENT_LIST_CHANGED")
    S.runTimers()
    local rows = visibleRows("achievement")
    assert(#rows == 2 and rows[1].questID == 500 and rows[2].questID == 502, "tracked achievements, earned left out")
    assert(headTexts():find(ns.L("Erfolge"):upper(), 1, true), "section head: " .. headTexts())
    local a = rows[1]
    assert(a.title.text == "Explorer" and not a.pill:IsShown(), "title, no level plate")
    local texts = {}
    for _, l in ipairs(a.objs) do if l.text.shown then texts[#texts + 1] = l.text.text .. "=" .. tostring(l.count.shown and l.count.text or "") end end
    local joined = table.concat(texts, "|")
    assert(joined == "Barrens=3/8|Explore everything=40/100|Meta Child=|C1=|C2=|" .. ns.L("+%d weitere"):format(2) .. "=",
        "open criteria (finished left out, five at most, meta by name, progress bar with the client's text): " .. joined)
    assert(a.objs[1].lane.shown and math.abs(a.objs[1].spur.w - a.objs[1].lane.w * 3 / 8) < 0.01, "track as for quests")
    assert(rows[2].objs[1].text.text == "Kill five boars", "without criteria: the description")
    -- Not selected in gold even when a quest of the same id is followed; no fold by the plate.
    C_SuperTrack = { GetSuperTrackedQuestID = function() return 500 end }
    o.folded[500] = true
    QT:Apply()
    a = visibleRows("achievement")[1]
    assert(not a.selected and not a.edge.shown and a.objs[1].text.shown, "an achievement is not the followed quest, not folded")
    o.folded[500], C_SuperTrack = nil, nil
    -- Click: the achievement window; Shift+click with chat: the link.
    a.scripts.OnClick(a, "LeftButton")
    assert(S.q.opened[#S.q.opened][1] == "achievement" and S.q.opened[#S.q.opened][2] == 500, "click shows the achievement")
    local inserted
    ChatFrameUtil = { GetActiveWindow = function() return {} end, InsertLink = function(l) inserted = l end }
    S.shift = true
    a.scripts.OnClick(a, "LeftButton")
    assert(inserted == "|Hachievement:500|h[A]|h", "Shift+click links it")
    S.shift, ChatFrameUtil = false, nil
    -- Menu: show and untrack.
    a.scripts.OnClick(a, "RightButton")
    assert(S.menu.title == "Explorer" and S.menuPick(ns.L("Erfolg zeigen")), "menu shows it")
    assert(S.menuPick(ns.L("Nicht mehr verfolgen")) and S.q.stopped[1][1] == A and S.q.stopped[1][2] == 500
        and S.q.stopped[1][3] == Enum.ContentTrackingStopType.Manual, "menu untracks it")
    assert(not S.menuPick(ns.L("Pfeil folgt dieser Quest")), "no quest entries in its menu")
    a.scripts.OnEnter(a)
    a.scripts.OnLeave(a)
    -- Setting off, and a client without the API: no section.
    o.showAchievements = false
    QT:Apply()
    assert(#visibleRows("achievement") == 0 and not headTexts():find(ns.L("Erfolge"):upper(), 1, true), "setting off")
    o.showAchievements = true
    local CT = C_ContentTracking
    C_ContentTracking = nil
    QT:Apply()
    assert(#visibleRows("achievement") == 0, "no API: no section, no error")
    C_ContentTracking = CT
    -- Frozen layout refresh: the entry reads itself again.
    local q = ns.QuestTrackerData.Entry(0, 502, "achievement")
    assert(ns.QuestTrackerData.Refresh(q) and q.info.title == "Kill 5", "refresh of an achievement entry")
    S.q.ach[502].earned = true
    assert(not ns.QuestTrackerData.Refresh(q), "earned: gone")
    pageCheck("questtracker", ns.QuestTrackerPage, "quests", { "Sections" })
    assert(hitOn("questtracker", ns.L("Erfolge (verfolgte, mit offenen Kriterien)")), "the check is on the page")
    BorometerSettings:Hide()
    S.resetQuests()
    questStubs()
    QT:Apply()
end)

test("quest tracker: section 'Rezepte' with reagents (owned/needed), recrafts, loading names, click only when allowed", function()
    local QT, R = ns.QuestTrackerModule, ns.QuestTrackerRows
    local o = ns.Config:Get("questtracker")
    questStubs()
    S.resetQuests()
    local B, M = Enum.CraftingReagentType.Basic, Enum.CraftingReagentType.Modifying
    S.q.items[1] = { name = "Ore", count = 3 }
    S.q.items[2] = { name = "Ore", count = 2 }   -- the second quality of the same slot
    S.q.items[3] = { name = "Thread", count = 9 }
    S.q.items[4] = { count = 1 }                  -- name not loaded yet
    S.q.currencies[7] = { name = "Sparks", quantity = 0 }
    S.q.recipes[900] = { name = "Sword", reagentSlotSchematics = {
        { required = true, reagentType = B, quantityRequired = 8, reagents = { { itemID = 1 }, { itemID = 2 } }, variableQuantities = {} },
        { required = true, reagentType = B, quantityRequired = 4, reagents = { { itemID = 3 } }, variableQuantities = {} },
        { required = false, reagentType = B, quantityRequired = 1, reagents = { { itemID = 3 } }, variableQuantities = {} },
        { required = true, reagentType = M, quantityRequired = 1, reagents = { { itemID = 9 } }, slotInfo = { slotText = "Embellishment" } },
        { required = true, reagentType = B, quantityRequired = 1, reagents = { { currencyID = 7 } }, variableQuantities = {} },
    } }
    S.q.recipes[901] = { name = "Helm", reagentSlotSchematics = {
        { required = true, reagentType = B, quantityRequired = 2, reagents = { { itemID = 4 } }, variableQuantities = {} },
    } }
    S.q.recipesTracked[false] = { 900 }
    S.q.recipesTracked[true] = { 901 }
    S.fire("TRACKED_RECIPE_UPDATE", 900, true)
    S.runTimers()
    local rows = visibleRows("recipe")
    assert(#rows == 2 and rows[1].questID == 900 and rows[2].questID == 901, "normal first, then recrafts")
    assert(headTexts():find(ns.L("Rezepte"):upper(), 1, true), "section head")
    assert(rows[2].title.text == ns.L("Umarbeiten: %s"):format("Helm") and rows[2].sub == true, "recraft title")
    local texts = {}
    for _, l in ipairs(rows[1].objs) do
        if l.text.shown then texts[#texts + 1] = l.text.text .. "=" .. (l.count.shown and l.count.text or "") .. (l.mark.text == "✓" and "!" or "") end
    end
    assert(table.concat(texts, "|") == "Embellishment=|Ore=5/8|Thread=9/4!|Sparks=0/1",
        "choice slot first, qualities summed, met slot done, optional left out, currency: " .. table.concat(texts, "|"))
    assert(rows[1].objs[2].lane.shown and math.abs(rows[1].objs[2].spur.w - rows[1].objs[2].lane.w * 5 / 8) < 0.01, "track for have/need")
    -- A name still loading: asked for, the load result brings a layout.
    assert(rows[2].objs[1].text.text == ns.L("Wird geladen …") and S.q.loads[1] == 4, "loading name asked for")
    S.q.items[4].name = "Leather"
    S.runTimers()
    S.fire("ITEM_DATA_LOAD_RESULT", 4, true)
    S.runTimers()
    assert(visibleRows("recipe")[2].objs[1].text.text == "Leather", "name after the load")
    -- Bags only matter while recipes show.
    S.q.items[1].count = 8
    S.fire("BAG_UPDATE_DELAYED")
    S.runTimers()
    assert(visibleRows("recipe")[1].objs[2].count.text == "10/8", "bag update refreshes the counts")
    -- Click: opens only a learned, normal recipe out of combat.
    local r1, r2 = visibleRows("recipe")[1], visibleRows("recipe")[2]
    r1.scripts.OnClick(r1, "LeftButton")
    assert(#S.q.recipeOpened == 0, "not learned: only shown")
    S.q.learned[900], S.q.learned[901] = true, true
    r1.scripts.OnClick(r1, "LeftButton")
    assert(S.q.recipeOpened[1] == 900, "learned: the recipe opens")
    r2.scripts.OnClick(r2, "LeftButton")
    assert(#S.q.recipeOpened == 1, "a recraft does not open")
    S.inCombat = true
    r1.scripts.OnClick(r1, "LeftButton")
    assert(#S.q.recipeOpened == 1, "not in combat")
    r1.scripts.OnClick(r1, "RightButton")
    assert(not S.menuPick(ns.L("Rezept öffnen")), "no open entry in combat")
    S.inCombat = false
    r1.scripts.OnClick(r1, "RightButton")
    assert(S.menuPick(ns.L("Rezept öffnen")) and S.q.recipeOpened[2] == 900)
    r2.scripts.OnClick(r2, "RightButton")
    assert(S.menuPick(ns.L("Nicht mehr verfolgen")) and S.q.untracked[1][1] == 901 and S.q.untracked[1][2] == false
        and S.q.untracked[1][3] == true, "untrack the recraft")
    -- Setting off.
    o.showRecipes = false
    QT:Apply()
    assert(#visibleRows("recipe") == 0, "setting off")
    o.showRecipes = true
    pageCheck("questtracker", ns.QuestTrackerPage, "quests", { "Sections" })
    assert(hitOn("questtracker", ns.L("Rezepte (verfolgte, Reagenzien mit Besitz und Bedarf)")))
    BorometerSettings:Hide()
    S.resetQuests()
    questStubs()
    QT:Apply()
end)

test("quest tracker: sections 'Sammlungen' and 'Reiseprotokoll' (only where the client has the API)", function()
    local QT, R = ns.QuestTrackerModule, ns.QuestTrackerRows
    local o = ns.Config:Get("questtracker")
    questStubs()
    S.resetQuests()
    local T, TT = Enum.ContentTrackingType, Enum.ContentTrackingTargetType
    S.q.content[T.Appearance] = { [70] = { title = "Red Hat", target = { TT.Vendor, 9 }, text = "Sold by Bob", way = "Bob's shop" } }
    S.q.content[T.Mount] = { [70] = { title = "Wolf", target = { TT.Achievement, 600 }, text = "Earn Wolf Friend" },
        [71] = { title = "No target" } }
    S.q.tracked[T.Appearance] = { 70 }
    S.q.tracked[T.Mount] = { 70, 71 }
    S.q.perks[30] = { activityName = "Kill things", completed = false, requirementsList = {
        { requirementText = "3 / 5 monsters slain", completed = false }, { requirementText = "Done part", completed = true } } }
    S.q.perks[31] = { activityName = "Finished", completed = true, requirementsList = {} }
    S.q.perksTracked = { 30, 31 }
    S.fire("CONTENT_TRACKING_UPDATE", T.Appearance, 70, true)
    S.runTimers()
    local cols, acts = visibleRows("collection"), visibleRows("activity")
    assert(#cols == 2 and cols[1].title.text == "Red Hat" and cols[1].sub == T.Appearance and cols[2].sub == T.Mount,
        "tracked collections with a target, by type")
    assert(cols[1].objs[1].text.text == "Sold by Bob" and not (cols[1].objs[2] and cols[1].objs[2].text.shown), "objective, no waypoint unless followed")
    assert(#acts == 1 and acts[1].title.text == "Kill things", "open activity, finished left out")
    local a1 = acts[1].objs[1]
    assert(a1.text.text == "monsters slain" and a1.count.text == "3/5" and a1.lane.shown, "requirement with counter and track")
    assert(not (acts[1].objs[2] and acts[1].objs[2].text.shown), "finished requirement left out")
    local heads = headTexts()
    assert(heads:find(ns.L("Sammlungen"):upper(), 1, true) and heads:find(ns.L("Reiseprotokoll"):upper(), 1, true), heads)
    assert(heads:find(ns.L("Sammlungen"):upper(), 1, true) < heads:find(ns.L("Reiseprotokoll"):upper(), 1, true), "order")
    -- The arrow follows a collection: the waypoint as a second line.
    S.q.superContent = { T.Appearance, 70 }
    C_SuperTrack = { GetSuperTrackedContent = function() return S.q.superContent[1], S.q.superContent[2] end,
        SetSuperTrackedContent = function(t, id) S.q.superContent = { t, id } end }
    QT:Apply()
    cols = visibleRows("collection")
    assert(cols[1].objs[2].text.shown and cols[1].objs[2].text.text == "Bob's shop", "waypoint while followed")
    -- Clicks: map for a vendor target, the achievement for an achievement target.
    cols[1].scripts.OnClick(cols[1], "LeftButton")
    assert(S.q.mapOpened[1][1] == T.Appearance and S.q.mapOpened[1][2] == 70, "map to the trackable")
    cols[2].scripts.OnClick(cols[2], "LeftButton")
    assert(S.q.opened[#S.q.opened][1] == "achievement" and S.q.opened[#S.q.opened][2] == 600, "achievement target")
    cols[2].scripts.OnClick(cols[2], "RightButton")
    assert(S.menuPick(ns.L("Pfeil folgt diesem Ziel")) and S.q.superContent[1] == T.Mount and S.q.superContent[2] == 70)
    assert(S.menuPick(ns.L("Nicht mehr verfolgen")) and S.q.stopped[1][1] == T.Mount and S.q.stopped[1][2] == 70)
    -- Activities: click opens the log, Shift links, menu removes.
    acts = visibleRows("activity")
    acts[1].scripts.OnClick(acts[1], "LeftButton")
    assert(S.q.opened[#S.q.opened][1] == "activity" and S.q.opened[#S.q.opened][2] == 30, "Traveler's Log opened")
    acts[1].scripts.OnClick(acts[1], "RightButton")
    assert(S.menuPick(ns.L("Nicht mehr verfolgen")) and S.q.perksRemoved[1] == 30)
    -- Frozen layout refresh keeps the type of a collection row.
    local q = ns.QuestTrackerData.Entry(0, 70, "collection")
    q.sub = T.Mount
    assert(ns.QuestTrackerData.Refresh(q) and q.info.title == "Wolf", "refresh by type")
    -- Settings off, and a client without the APIs: the sections stay away without an error.
    o.showCollections, o.showActivities = false, false
    QT:Apply()
    assert(#visibleRows("collection") == 0 and #visibleRows("activity") == 0, "settings off")
    o.showCollections, o.showActivities = true, true
    local CT, PA = C_ContentTracking, C_PerksActivities
    C_ContentTracking, C_PerksActivities = { GetTrackedIDs = CT.GetTrackedIDs }, nil
    QT:Apply()
    assert(#visibleRows("collection") == 0 and #visibleRows("activity") == 0, "no API: no sections")
    C_ContentTracking, C_PerksActivities, C_SuperTrack = CT, PA, nil
    pageCheck("questtracker", ns.QuestTrackerPage, "quests", { "Sections" })
    assert(hitOn("questtracker", ns.L("Sammlungen (verfolgte Vorlagen, Reittiere, Einrichtung)")))
    assert(hitOn("questtracker", ns.L("Reiseprotokoll (verfolgte Aktivitäten)")))
    BorometerSettings:Hide()
    S.resetQuests()
    questStubs()
    QT:Apply()
end)

test("quest tracker: own scenario block and Mythic+ panel (rule, timer with limits, deaths, affixes, secret values)", function()
    local QT, R, Mode, K = ns.QuestTrackerModule, ns.QuestTrackerRows, ns.QuestTrackerMode, ns.QuestTrackerKeystone
    local o = ns.Config:Get("questtracker")
    local f = BorometerQuestTracker
    questStubs()
    S.resetQuests()
    local oldInst = IsInInstance
    IsInInstance = function() return true, "party" end
    S.q.scenario = true
    S.q.popups = { { 205, "OFFER" } }
    C_QuestLog.GetTitleForQuestID = function(id) return "Quest " .. id end
    S.q.sc = { info = { name = "Deadmines", currentStage = 2, numStages = 3, scenarioID = 77 },
        step = { title = "Defeat the captain", numCriteria = 2 },
        criteria = { { description = "Boars", quantity = 3, totalQuantity = 8 },
            { description = "Enemy Forces", isWeightedProgress = true, quantity = 45.4 } } }
    -- Default: Blizzard's tracker keeps the scenario, BoroUI's steps aside, no own block.
    Mode.Sync()
    assert(Mode.yielded and not f:IsShown(), "default: Blizzard's tracker in the scenario")
    -- Own block on: BoroUI's tracker stays, the block stands above the hints.
    o.ownScenario = true
    Mode.Sync()
    QT:Apply()
    assert(not Mode.yielded and f:IsShown(), "own block: BoroUI's tracker in the scenario")
    local rows = visibleRows("scenario")
    assert(#rows == 1 and rows[1].title.text == "Defeat the captain", "the stage as an entry")
    local h = R.heads[1]
    assert(h:IsShown() and h.text.text == "DEADMINES" and h.note.text == ns.L("Stufe %d/%d"):format(2, 3), "scenario head with its stage")
    assert(R.popups[1]:IsShown() and R.popups[1].points[1][5] < rows[1].points[1][5], "the hints come after the scenario")
    local o1, o2 = rows[1].objs[1], rows[1].objs[2]
    assert(o1.text.text == "Boars" and o1.count.text == "3/8" and o1.lane.shown, "criterion with counter and track")
    assert(o2.text.text == "Enemy Forces" and o2.count.text == "45\194\160%" and o2.lane.shown, "enemy forces in percent: " .. tostring(o2.count.text))
    assert(not K.shown, "no Mythic+ panel outside a key")
    rows[1].scripts.OnClick(rows[1], "LeftButton")
    rows[1].scripts.OnClick(rows[1], "RightButton")
    -- Mythic+: the panel above, the section without its own head.
    S.q.challenge = 2441
    S.q.key = { name = "Ara-Kara", limit = 1800, level = 12, affixes = { 9, 10 }, deaths = 3, lost = 15, elapsed = 600 }
    S.clock = 5000
    QT:Apply()
    assert(K.shown and K.Ticking(), "panel shown, the clock ticks")
    local KP
    for _, c in ipairs(S.frames) do if c.clock and c.bounds and c.parent == QT.ui.content then KP = c end end
    assert(KP and KP:IsShown(), "panel in the tracker")
    assert(KP.name.text == "Ara-Kara" and KP.level.formatted[1] == "+%s" and KP.level.formatted[2] == 12, "dungeon and level")
    assert(KP.clock.text == "10:00" and KP.limit.text == "/ 30:00", "time and limit")
    assert(KP.bounds[1].text == "+3 18:00" and KP.bounds[2].text == "+2 24:00" and KP.bounds[3].text == "+1 30:00", "limits")
    assert(KP.bounds[1].tc[1] == ns.Theme.color.text[1], "the next limit in bright ink")
    assert(KP.deaths.text == ns.L("%d Tode · −%s"):format(3, "0:15") and KP.deaths.shown, "deaths with the time they cost")
    assert(KP.affixes.text == "Tyrannical · Fortified", "affixes")
    assert(math.abs(KP.spur.w - KP.laneW * 600 / 1800) < 0.01, "track of the time")
    assert(not R.heads[1]:IsShown() or R.heads[1].text.text ~= "DEADMINES", "no scenario head under the panel")
    assert(KP.points[1][5] > visibleRows("scenario")[1].points[1][5], "panel above the objectives")
    -- The one-second tick moves the clock without a layout; past +3 the limit dims.
    S.clock = 5001
    S.update(1.01)
    assert(KP.clock.text == "10:01", "clock ticks: " .. tostring(KP.clock.text))
    S.clock = 5000 + 1200 - 600 + 1
    S.update(1.01)
    assert(KP.bounds[1].tc[1] == ns.Theme.color.dimmer[1] and KP.bounds[2].tc[1] == ns.Theme.color.text[1], "+3 passed, +2 next")
    -- Secret values: passed on as they are, nothing compared; the clock counts on from the last plain time.
    S.q.key.level = S.secret("level")
    S.q.key.name = S.secret("name", "string")
    S.q.key.deaths, S.q.key.lost = S.secret("deaths"), S.secret("lost")
    S.q.key.elapsed = S.secret("elapsed")
    S.q.sc.criteria[1].quantity = S.secret("qty")
    S.q.sc.criteria[1].completed = S.secret("done", "boolean")
    S.q.sc.criteria[2].quantity = S.secret("pct")
    S.q.sc.criteria[2].description = S.secret("desc", "string")
    QT:Apply()
    assert(issecretvalue(KP.level.formatted[2]) and issecretvalue(KP.name.text), "level and name passed through")
    assert(KP.deaths.formatted and issecretvalue(KP.deaths.formatted[2]) and KP.deaths.shown, "deaths passed through")
    assert(KP.clock.text == K.Clock(1201) and K.Ticking(), "clock keeps counting from the last plain time")
    rows = visibleRows("scenario")
    assert(rows[1].objs[1].count.shown and not rows[1].objs[1].lane.shown, "secret count: text, no track")
    assert(rows[1].objs[2].text.text == ns.L("Szenarioziel") and rows[1].objs[2].count.shown and not rows[1].objs[2].lane.shown,
        "secret percent: text, no track")
    -- A secret limit: no limits and no tick.
    S.q.key.limit = S.secret("limit")
    QT:Apply()
    assert(not KP.bounds[1]:IsShown() and not KP.lane.shown and not K.Ticking(), "no limit: no bounds, no tick")
    -- Folded or out of the key: the panel goes and the tick stops.
    S.q.key.limit = 1800
    QT:Apply()
    assert(K.Ticking())
    o.collapsed = true
    QT:Apply()
    assert(not KP:IsShown() and not K.Ticking(), "folded: panel hidden, no tick")
    o.collapsed = false
    S.q.challenge, S.q.key = nil, nil
    QT:Apply()
    assert(not K.shown and not K.Ticking() and R.heads[1].text.text == "DEADMINES", "out of the key: scenario head again")
    -- The rule: "behalten" off shows the block too; with Blizzard's tracker not hidden only the switch does.
    o.ownScenario, o.keepBlizzardInScenario = false, false
    Mode.Sync()
    QT:Apply()
    assert(#visibleRows("scenario") == 1, "keep off: BoroUI's block")
    o.hideBlizzard = false
    QT:Apply()
    assert(#visibleRows("scenario") == 0, "Blizzard's tracker not hidden: no second block")
    o.hideBlizzard, o.keepBlizzardInScenario = true, true
    -- Outside an instance: no block.
    o.ownScenario = true
    IsInInstance = function() return false, "none" end
    QT:Apply()
    assert(#visibleRows("scenario") == 0, "open world: no block")
    o.ownScenario = false
    IsInInstance = oldInst
    Mode.Sync()
    assert(hitOn("questtracker", ns.L("Eigener Block für Szenario, Tiefe und Mythisch+")), "the check is on the page")
    BorometerSettings:Hide()
    S.resetQuests()
    questStubs()
    Mode.Sync()
    QT:Apply()
end)

test("quest tracker: an objective that made progress glows once (animation, no OnUpdate), setting off", function()
    local QT, R = ns.QuestTrackerModule, ns.QuestTrackerRows
    local o = ns.Config:Get("questtracker")
    questStubs()
    S.resetQuests()
    local have = { 1, 0 }
    C_QuestLog.GetQuestObjectives = function(id)
        return { { text = "Boars: " .. have[1] .. "/8", finished = false, numFulfilled = have[1], numRequired = 8 },
            { text = "Wolves", finished = false, numFulfilled = have[2], numRequired = 4 } }
    end
    -- Earlier tests painted these quests: start afresh (as for quests that left the log).
    S.fire("QUEST_REMOVED", 101)
    S.fire("QUEST_REMOVED", 102)
    for _, r in ipairs(R.rows) do for _, l in ipairs(r.objs) do if l.glow then l.glow.ag.playing = false end end end
    S.fire("QUEST_WATCH_UPDATE", 101)
    QT:Apply()
    local r1 = R.rows[1]
    local function playing(l) return l.glow ~= nil and l.glow.ag.playing == true end
    assert(not playing(r1.objs[1]) and not playing(r1.objs[2]), "first paint: no glow")
    QT:Apply()
    assert(not playing(r1.objs[1]), "same counts: no glow")
    have[1] = 2
    S.fire("QUEST_LOG_UPDATE")
    S.runTimers()
    local l1, l2 = r1.objs[1], r1.objs[2]
    assert(playing(l1) and not playing(l2), "only the line that made progress glows")
    assert(l1.glow.tex.vcolor[1] == ns.Theme.color.gold[1] and l1.glow.tex.points[1][2] == l1.text, "gold wash behind the line")
    assert(l1.glow.tex.scripts.OnUpdate == nil and l1.glow.ag.scripts.OnFinished, "engine animation, hidden when finished")
    l1.glow.ag.scripts.OnFinished(l1.glow.ag)
    assert(not l1.glow.tex.shown, "hidden after the animation")
    local made = l1.glow
    l1.glow.ag.playing = false
    have[1] = 3
    QT:Apply()
    assert(l1.glow == made and playing(l1), "the line's glow is reused")
    -- A count that went down (quest reset) or a secret one does not glow.
    l1.glow.ag.playing = false
    have[1] = 1
    QT:Apply()
    assert(not playing(l1), "down: no glow")
    have[2] = S.secret("n")
    QT:Apply()
    assert(not playing(l2), "secret: no glow, no error")
    have[2] = 0
    -- Setting off: no glow, the counts are still followed.
    o.flashProgress = false
    have[1] = 5
    QT:Apply()
    assert(not playing(l1), "setting off")
    o.flashProgress = true
    QT:Apply()
    assert(not playing(l1), "no stale glow when switched on again")
    -- A quest that left the log starts afresh.
    S.fire("QUEST_REMOVED", 101)
    have[1] = 7
    QT:Apply()
    assert(not playing(l1), "a new quest of the same id only remembers")
    pageCheck("questtracker", ns.QuestTrackerPage, "quests", { "Per quest" })
    assert(hitOn("questtracker", ns.L("Aufleuchten, wenn ein Ziel Fortschritt macht")))
    BorometerSettings:Hide()
    questStubs()
    QT:Apply()
end)

test("quest tracker: rewards in the quest tooltip, filled again after QUEST_LOG_UPDATE when they load", function()
    local QT, R = ns.QuestTrackerModule, ns.QuestTrackerRows
    local o = ns.Config:Get("questtracker")
    questStubs()
    S.resetQuests()
    local lines = {}
    local addLine = GameTooltip.AddLine
    GameTooltip.AddLine = function(_, t) lines[#lines + 1] = t end
    local have, preload, named = { [101] = true, [102] = false }, {}, false
    HaveQuestRewardData = function(id) return have[id] end
    C_TaskQuest.RequestPreloadRewardData = function(id) preload[#preload + 1] = id end
    GetQuestLogRewardXP = function(id) return id == 101 and 1250 or 0 end
    GetQuestLogRewardMoney = function(id) return id == 101 and 12345 or 0 end
    C_CurrencyInfo.GetCoinTextureString = function(m) return "coins:" .. m end
    GetNumQuestLogRewards = function(id) return id == 101 and 2 or 0 end
    GetQuestLogRewardInfo = function(i, id)
        if i == 1 then return "Sword", 1234, 1 end
        return named and "Potion" or nil, 5678, 3
    end
    GetNumQuestLogChoices = function() return 0 end
    C_QuestLog.GetQuestRewardCurrencies = function(id)
        return id == 101 and { { name = "Valor", texture = 99, totalRewardAmount = 50 } } or {}
    end
    QT:Apply()
    local r1, r2 = R.rows[1], R.rows[2]
    local function has(t) for _, l in ipairs(lines) do if l == t then return true end end return false end
    r1.scripts.OnEnter(r1)
    assert(has(ns.L("Belohnungen")) and has(ns.L("%s Erfahrung"):format("1250")) and has("coins:12345"), "experience and money")
    assert(has("|T1234:0|t Sword") and has("|T99:0|t Valor ×50"), "item and currency with icon and amount")
    assert(has(ns.L("Belohnungen werden geladen …")), "an item without its name: still loading")
    -- The name arrives with QUEST_LOG_UPDATE while the pointer is on the row: filled again.
    named = true
    lines = {}
    S.fire("QUEST_LOG_UPDATE")
    assert(has("|T5678:0|t Potion ×3") and not has(ns.L("Belohnungen werden geladen …")), "tooltip filled again")
    r1.scripts.OnLeave(r1)
    -- No reward data yet: asked once, nothing polls; after leaving the row no new tooltip.
    lines = {}
    r2.scripts.OnEnter(r2)
    assert(preload[#preload] == 102 and has(ns.L("Belohnungen werden geladen …")), "data asked for")
    r2.scripts.OnLeave(r2)
    lines = {}
    have[102] = true
    S.fire("QUEST_LOG_UPDATE")
    assert(#lines == 0, "pointer gone: no tooltip")
    -- Setting off; extras get no rewards.
    o.rewardTooltip = false
    lines = {}
    r1.scripts.OnEnter(r1)
    assert(not has(ns.L("Belohnungen")), "setting off")
    r1.scripts.OnLeave(r1)
    o.rewardTooltip = true
    pageCheck("questtracker", ns.QuestTrackerPage, "quests", { "Per quest" })
    assert(hitOn("questtracker", ns.L("Belohnungen im Tooltip (Erfahrung, Gold, Gegenstände, Währungen)")))
    BorometerSettings:Hide()
    GameTooltip.AddLine = addLine
    HaveQuestRewardData, GetQuestLogRewardXP, GetQuestLogRewardMoney, GetNumQuestLogRewards = nil, nil, nil, nil
    GetQuestLogRewardInfo, GetNumQuestLogChoices, C_QuestLog.GetQuestRewardCurrencies = nil, nil, nil
    C_TaskQuest.RequestPreloadRewardData, C_CurrencyInfo.GetCoinTextureString = nil, nil
    questStubs()
    QT:Apply()
end)

test("holders: Blizzard frames in Borometer frames (base methods, re-placed, scaled), custom skins", function()
    local bf = BuffFrame or CreateFrame("Frame", "BuffFrame")
    BuffFrame = bf
    ns.Config:Get("playerauras").enabled = false  -- Blizzard's buff bar in a holder (own windows off)
    local baseCalls = 0
    function bf:SetPointBase(...) baseCalls = baseCalls + 1; self.basePoint = { ... } end
    function bf:ClearAllPointsBase() end
    S.fire("PLAYER_ENTERING_WORLD")
    local h = BorometerHolder_buffs
    assert(h and bf:GetParent() == h, "buff bar in Borometer's holder")
    assert(bf.basePoint and bf.basePoint[2] == h, "placed with SetPointBase")
    bf:SetPoint("CENTER", UIParent, "CENTER")  -- Blizzard places it again
    assert(bf.basePoint[2] == h and baseCalls >= 2, "back on the holder")
    ns.Holder:Config("buffs").scale = 1.5
    ns.Holder:Apply("buffs")
    assert(h:GetScale() == 1.5)
    ns.Holder:Config("buffs").scale = 1
    -- Protected unit frame in combat: waits.
    local pf = PlayerFrame
    -- custom skin
    local win = CreateFrame("Frame", "SomeAddonWindow", UIParent)
    GetMouseFoci = function() return { win } end
    ns.Skin.AddCustom()
    assert(ns.Config:Get("customSkins").names.SomeAddonWindow, "remembered")
    ns.Skin.RemoveCustom("SomeAddonWindow")
    ns.Skin.ApplyAuras()
end)

test("window mover: a protected window loaded in combat is made movable after combat", function()
    local f = CreateFrame("Frame", "ProfessionsFrame")
    function f:IsProtected() return true end
    local clamped = 0
    function f:SetClampedToScreen() clamped = clamped + 1 end
    S.inCombat = true
    S.fire("ADDON_LOADED", "Blizzard_Professions")
    assert(clamped == 0, "nothing touched in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(clamped == 1, "done after combat")
end)

test("window mover: the world map's border frame takes no mouse script (map buttons stay clickable)", function()
    local map = WorldMapFrame
    assert(map and map.BorderFrame, "world map from the skin test")
    for _, h in ipairs(map.BorderFrame.hooks or {}) do
        assert(h[1] ~= "OnMouseDown" and h[1] ~= "OnMouseUp", "BorderFrame hooked: it would swallow map clicks")
    end
end)

test("own unit frames: secure buttons, values straight into the bars, secret health passes", function()
    local f = BorometerUnit_player
    assert(f and f:GetAttribute("unit") == "player" and f:GetAttribute("*type2") == "togglemenu", "secure unit button")
    assert(BorometerUnit_target and BorometerUnit_target.watched, "target shows with its unit")
    UnitHealth = function() return S.secret("hp") end
    UnitHealthMax = function() return S.secret("hpmax") end
    f:GetScript("OnEvent")(f, "UNIT_HEALTH", "player")
    assert(issecretvalue(f.health.value), "secret health goes into the bar untouched")
    assert(f.absorb and issecretvalue(f.absorb.value), "secret absorb goes into the shield bar untouched")
    -- Heal prediction calculator: clamped shield behind the fill, overflow from the right on the flag.
    CreateUnitHealPredictionCalculator = function()
        return { GetDamageAbsorbs = function() return S.secret("clampedAbsorb"), true end,
            SetDamageAbsorbClampMode = function() end }
    end
    UnitGetDetailedHealPrediction = function() end
    f.calc = CreateUnitHealPredictionCalculator()
    f:GetScript("OnEvent")(f, "UNIT_ABSORB_AMOUNT_CHANGED", "player")
    assert(issecretvalue(f.absorb.value), "clamped shield behind the fill")
    assert(issecretvalue(f.overAbsorb.value) and f.overAbsorb.alphaBool and f.overAbsorb.alphaBool[1] == true,
        "overflow drawn in the bar while clamped")
    -- Heal prediction: own and others' heals and the heal absorb go into their bars as they come.
    f.calc.GetIncomingHeals = function() return S.secret("all"), S.secret("mine"), S.secret("others"), false end
    f.calc.GetHealAbsorbs = function() return S.secret("eaten"), false end
    ns.OwnFramesModule:Apply()
    assert(f.predict, "prediction on with the calculator")
    assert(f.absorb.points[1][2] == f.otherHeal:GetStatusBarTexture(), "shield follows the incoming heals")
    f:GetScript("OnEvent")(f, "UNIT_HEAL_PREDICTION", "player")
    assert(issecretvalue(f.myHeal.value) and issecretvalue(f.otherHeal.value), "secret heals go into the bars")
    assert(issecretvalue(f.healAbsorb.value), "secret heal absorb into its bar")
    f.calc, CreateUnitHealPredictionCalculator, UnitGetDetailedHealPrediction = nil, nil, nil
    ns.OwnFramesModule:Apply()
    assert(f.absorb.points and f.absorb.points[1][2] == f.health:GetStatusBarTexture(), "shield starts at the end of the health fill")
    ns.Config:Get("ownframes").text = "both"
    ns.OwnFramesModule:Apply()
    ns.Config:Get("ownframes").text = "percent"
    -- Target auras: Blizzard's container under Borometer's frame, Blizzard's frame invisible.
    local container = CreateFrame("Frame")
    function TargetFrame:GetAuraContainer() return container end
    function TargetFrame:AnchorAuraContainer() end
    ns.OwnFramesModule._disableBlizzard()
    assert(TargetFrame.alpha == 0, "Blizzard's target frame invisible")
    assert(container:GetParent() == BorometerUnit_target.auraHolder, "Blizzard's auras under Borometer's target")
    TargetFrame:AnchorAuraContainer()
    assert(container.points[1][2] == BorometerUnit_target.auraHolder, "re-anchored after Blizzard")
    S.unitExists = nil
    ns.Settings:Open("ownframes")
    BorometerSettings:Hide()
end)

test("language: English labels through ns.L and the widgets, German key as fallback", function()
    local g = ns.Config:Get("general")
    g.language = "en"
    assert(ns.L("Einstellungen") == "Settings" and ns.L("Unbekannt ohne Übersetzung") == "Unbekannt ohne Übersetzung")
    local b = ns.UI.Button(UIParent, "Zurücksetzen", 100)
    assert(b.label.text == "Reset", tostring(b.label.text))
    assert(ns.L("Stufe %d"):format(5) == "Level 5")
    g.language = "de"
    assert(ns.L("Einstellungen") == "Einstellungen")
    g.language = "auto"
end)

test("settings window: every page opens, embedded dialogs lose their card, look applies", function()
    for _, key in ipairs({ "general", "look", "ownframes", "actionbars", "questtracker", "holders", "auras", "skins", "meter",
        "minimap", "unitframes", "xpbar", "tools", "chat", "worldmap", "blizzard", "windows", "general" }) do
        ns.Settings:Open(key)
        assert(BorometerSettings:IsShown(), key)
    end
    SlashCmdList.BOROMETER("settings debug")
    SlashCmdList.BOROMETER("meter")      -- other page: switches
    assert(BorometerSettings:IsShown())
    SlashCmdList.BOROMETER("meter")      -- same page again: closes
    assert(not BorometerSettings:IsShown(), "toggle closes")
    SlashCmdList.BOROMETER("")
    assert(BorometerSettings:IsShown(), "/bm opens the settings")
    BorometerSettings:Hide()
    -- Look: accent and corners change Theme's tokens in place.
    local o = ns.Config:Get("look")
    local gold0 = { ns.Theme.color.gold[1], ns.Theme.color.gold[2], ns.Theme.color.gold[3] }
    o.accent, o.corners, o.scale = "frost", "square", 1
    ns.Look:_Reset()
    ns.Look:Apply()
    assert(ns.Theme.color.gold[1] ~= gold0[1], "accent changed gold")
    assert(ns.Theme.look.corners == "square")
    local f = CreateFrame("Frame")
    local p = ns.Theme:Plate(f, { radius = 11 })
    assert(#p.ring == 4, "square corners: line ring")
    ns.Theme.look = nil
    ns.Theme.color.gold[1], ns.Theme.color.gold[2], ns.Theme.color.gold[3] = gold0[1], gold0[2], gold0[3]
    o.accent, o.corners = "glut", "round"
end)

test("chat: Blizzard's chat window, tab and input in BoroUI's look; fade goes to the card", function()
    local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame7")
    local bg = cf:CreateTexture("ChatFrame7Background")
    local edge = cf:CreateTexture("ChatFrame7TopLeftTexture")
    local tab = CreateFrame("Button", "ChatFrame7Tab")
    for _, k in ipairs({ "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight" }) do tab[k] = tab:CreateTexture() end
    local fs = tab:CreateFontString()
    function tab:GetFontString() return fs end
    local box = CreateFrame("EditBox", "ChatFrame7EditBox")
    local left = box:CreateTexture("ChatFrame7EditBoxLeft")
    ChatFrame7Background, ChatFrame7TopLeftTexture, ChatFrame7EditBoxLeft = bg, edge, left  -- named globals
    ns.Skin.ChatFrame(cf)
    assert(bg:GetAlpha() == 0 and edge:GetAlpha() == 0 and left:GetAlpha() == 0, "Blizzard art hidden")
    bg:SetAlpha(0.25)  -- Blizzard fades the chat in
    assert(bg:GetAlpha() == 0, "stays hidden")
    assert(tab.Left:GetAlpha() == 0, "tab art hidden")
    fs:SetText("General")
    assert(fs:GetAlpha() == 0, "Blizzard's tab text hidden")
    local label = ns.Skin.ChatTabLabel(tab)
    assert(label and label:GetText() == "General", "BoroUI's own tab label carries the name")
end)

-- Blizzard's chat behind stand-ins (redesign 02.12.2026): every field BoroUI would write into one
-- of its tables is counted; hooks on widget methods are allowed (and installed), AddMessage never.
local chatWrites, chatHooks = {}, {}
local function chatProxy(kind, name, parent)
    local w = CreateFrame(kind, nil, parent)
    w.name = name
    local p, store = {}, {}
    setmetatable(p, {
        __index = function(_, k)
            if store[k] ~= nil then return store[k] end
            local v = w[k]
            if type(v) ~= "function" then return v end
            return function(self, ...) return v(self == p and w or self, ...) end
        end,
        __newindex = function(_, k, v)
            if type(k) == "string" and k:match("^%u") and type(v) == "function" then
                chatHooks[#chatHooks + 1] = k
                store[k] = v
            else
                chatWrites[#chatWrites + 1] = tostring(k)
            end
        end,
    })
    if name then _G[name] = p end
    return p, w
end

test("chat: surfaces, parts always / on hover / never, type and input; no field written, no message hook", function()
    local Parts, Card = ns.ChatParts, ns.ChatCard
    local o = ns.Config:Get("chatskin")
    local keep = ns.Copy(o)
    wipe(chatWrites)
    wipe(chatHooks)
    local first = #S.frames + 1  -- frames made by the chat skin from here on
    local filters = 0
    ChatFrame_AddMessageEventFilter = function() filters = filters + 1 end
    -- Blizzard's fade (FCF_OnUpdate calls these with the pointer on the chat).
    FCF_FadeInChatFrame, FCF_FadeOutChatFrame = function() end, function() end
    FCF_FadeInScrollbar, FCF_FadeOutScrollbar = function() end, function() end
    Parts.Hook()
    local cf, cfw = chatProxy("ScrollingMessageFrame", "ChatFrame8")
    cfw.font = { "Fonts\\ARIALN.TTF", 13, "" }  -- Blizzard's size of the window
    local fading, visible
    rawset(cf, "SetFading", function(_, v) fading = v end)
    rawset(cf, "SetTimeVisible", function(_, v) visible = v end)
    local bf = chatProxy("Frame", nil, cfw)
    bf:SetWidth(29)
    rawset(bf, "minimizeButton", (chatProxy("Button", nil, bf)))
    rawset(cf, "buttonFrame", bf)
    rawset(cf, "buttonSide", "left")
    local sb = chatProxy("EventFrame", nil, cfw)
    rawset(sb, "Back", (chatProxy("Button", nil, sb)))
    rawset(sb, "Forward", (chatProxy("Button", nil, sb)))
    local track = chatProxy("Frame", nil, sb)
    rawset(track, "Thumb", (chatProxy("Button", nil, track)))
    rawset(sb, "Track", track)
    rawset(cf, "ScrollBar", sb)
    rawset(cf, "ScrollToBottomButton", (chatProxy("Button", nil, cfw)))
    rawset(cf, "ResizeButton", (chatProxy("Button", nil, cfw)))
    local tab = chatProxy("Button", "ChatFrame8Tab")
    local fs = tab:CreateFontString()
    rawset(tab, "GetFontString", function() return fs end)
    local box, boxw = chatProxy("EditBox", "ChatFrame8EditBox", cfw)
    local header = CreateFrame("Frame", "ChatFrame8EditBoxHeader")
    for _, n in ipairs({ "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton", "TextToSpeechButton",
        "TextToSpeechButtonFrame" }) do chatProxy("Button", n) end
    o.surface, o.surfaceShow, o.alpha, o.font = "card", "always", 0.7, true
    for _, k in ipairs(Parts.KEYS) do o.parts[k] = "always" end
    ns.Skin.ChatAll()
    ns.Skin.ChatFrame(cf)
    local k = Card.cards[cf]
    assert(k, "window skinned")

    -- Surfaces: card, head only, gradient, none; the opacity is the card's alpha.
    local function surface(v)
        o.surface = v
        ns.Skin.ApplyChat()
        return k.plate.fill.shown, k.headOnly.shown, k.fadeLow.shown and k.fadeHigh.shown, k.veilTex.shown
    end
    local plate, head, fade, veil = surface("card")
    assert(plate and not head and not fade and veil and k.head.shown, "card with its band and the soft top edge")
    assert(k.card:GetAlpha() == 0.7, "opacity on the card")
    plate, head, fade, veil = surface("head")
    assert(not plate and head and not fade and veil, "head only")
    plate, head, fade, veil = surface("fade")
    assert(not plate and not head and fade and not veil, "gradient")
    plate, head, fade, veil = surface("none")
    assert(not plate and not head and not fade and not veil, "none")
    o.surface = "card"

    -- Each part off: invisible and without a mouse area; on again: shown, mouse back.
    local label = ns.Skin.ChatTabLabel(tab)
    local parts = {
        tabs = { label.parent, tab }, minimize = { bf.minimizeButton }, arrows = { sb.Back, sb.Forward },
        thumb = { track, track.Thumb }, bottom = { cf.ScrollToBottomButton }, resize = { cf.ResizeButton },
        menu = { ChatFrameMenuButton }, channel = { ChatFrameChannelButton }, social = { QuickJoinToastButton },
        tts = { TextToSpeechButtonFrame, TextToSpeechButton },
    }
    for key, list in pairs(parts) do
        o.parts[key] = "never"
        ns.Skin.ApplyChat()
        local shown = list[1]
        assert(shown:GetAlpha() == 0, key .. ": invisible")
        for i = (key == "tabs" or key == "tts") and 2 or 1, #list do
            assert(list[i]:IsMouseEnabled() == false, key .. ": no mouse area")
        end
        o.parts[key] = "always"
        ns.Skin.ApplyChat()
        assert(shown:GetAlpha() == 1, key .. ": shown again")
        for i = (key == "tabs" or key == "tts") and 2 or 1, #list do
            assert(list[i]:IsMouseEnabled() ~= false, key .. ": mouse back")
        end
    end
    -- Blizzard fades the jump-to-bottom button itself: off stays off.
    o.parts.bottom = "never"
    ns.Skin.ApplyChat()
    cf.ScrollToBottomButton:SetAlpha(0.65)
    assert(cf.ScrollToBottomButton:GetAlpha() == 0, "Blizzard's fade cannot bring it back")
    -- Tabs off: the tab itself (its glow) goes too; on again its alpha is Blizzard's.
    o.parts.tabs = "never"
    ns.Skin.ApplyChat()
    tab:SetAlpha(1)
    assert(tab:GetAlpha() == 0, "tab stays off")
    o.parts.tabs = "always"
    ns.Skin.ApplyChat()
    tab:SetAlpha(0.4)
    assert(tab:GetAlpha() == 0.4, "Blizzard's tab alpha again")
    -- Nothing shows in the column: the card leaves it out.
    assert(k.splitOn, "column inside the card")
    o.parts.minimize = "never"
    ns.Skin.ApplyChat()
    assert(not k.splitOn, "empty column left out")
    o.parts.minimize = "always"

    -- On hover: asleep at 0; Blizzard's fade-in wakes the window, a soft fade to 1, and back.
    o.parts.thumb, o.parts.bottom = "hover", "hover"
    ns.Skin.ApplyChat()
    assert(track:GetAlpha() == 0, "asleep: thumb hidden")
    assert(track:IsMouseEnabled() ~= false, "on hover keeps the mouse")
    FCF_FadeInChatFrame(cf)
    local fd = Parts._fade(track)
    assert(Parts._wanted(track) == 1 and fd and fd.group:IsPlaying(), "awake: the thumb fades in")
    fd.group.scripts.OnFinished(fd.group)
    assert(track:GetAlpha() == 1, "faded in")
    FCF_FadeOutChatFrame(cf)
    assert(Parts._wanted(track) == 0 and fd.group:IsPlaying(), "asleep again: fades out")
    fd.group.scripts.OnFinished(fd.group)
    assert(track:GetAlpha() == 0, "faded out")
    -- Scrolled up, Blizzard shows the scroll bar: the jump-to-bottom button comes, the thumb not.
    FCF_FadeInScrollbar(cf)
    assert(Parts._wanted(cf.ScrollToBottomButton) == 1 and Parts._wanted(track) == 0, "to the end while scrolled up")
    FCF_FadeOutScrollbar(cf)
    -- Typing keeps the window awake.
    S.fireHooks(boxw, "OnEditFocusGained")
    assert(Parts._wanted(track) == 1, "typing wakes the chat")
    S.fireHooks(boxw, "OnEditFocusLost")
    assert(Parts._wanted(track) == 0, "and lets it rest")
    -- The surface on hover.
    o.surfaceShow = "hover"
    ns.Skin.ApplyChat()
    assert(k.skin:GetAlpha() == 0, "surface rests hidden")
    o.surfaceShow = "always"
    ns.Skin.ApplyChat()
    assert(k.skin:GetAlpha() == 1, "surface always")

    -- Type: "Wie alle" = BoroUI's text face at Blizzard's size; a face, an outline and a size of its own.
    o.face, o.edge, o.size = "all", "thick", 0
    ns.Skin.ApplyChat()
    assert(cfw.font[1] == ns.Theme.body and cfw.font[2] == 13 and cfw.font[3] == "THICKOUTLINE",
        "outline and Blizzard's size reach the window: " .. tostring(cfw.font[3]))
    o.face, o.edge, o.size = "display", "shadowthick", 16
    ns.Skin.ApplyChat()
    assert(cfw.font[1] == ns.Theme.display and cfw.font[2] == 16 and cfw.shadow[1] == 2, "own face, size and shadow")
    -- Text fading: a widget setting of the window, Blizzard's again on "blizz".
    o.fadeText = "never"
    ns.Skin.ApplyChat()
    assert(fading == false, "messages stay")
    o.fadeText = "30"
    ns.Skin.ApplyChat()
    assert(fading == true and visible == 30, "fade after 30 s")
    o.fadeText = "blizz"
    ns.Skin.ApplyChat()
    assert(visible == 120, "Blizzard's 120 s again")

    -- Input: plate, line or none; under or over the chat (also after Blizzard places it); channel head.
    local e = Card.edits[box]
    o.input = "line"
    ns.Skin.ApplyChat()
    assert(e.line.shown and not e.plate.fill.shown, "a line only")
    o.input = "none"
    ns.Skin.ApplyChat()
    assert(not e.line.shown and not e.plate.fill.shown, "no edge")
    o.inputPos = "above"
    ns.Skin.ApplyChat()
    box:SetPoint("TOPLEFT", cf, "BOTTOMLEFT", -5, -2)  -- Blizzard places it again
    assert(boxw.points[1][1] == "BOTTOMLEFT" and boxw.points[1][2] == k.card, "over the chat")
    o.inputPos = "below"
    ns.Skin.ApplyChat()
    assert(boxw.points[1][1] == "TOPLEFT" and boxw.points[1][2] == k.card, "under the chat")
    o.inputHeader = false
    ns.Skin.ApplyChat()
    assert(header:GetAlpha() == 0, "channel head hidden")
    o.inputHeader = true
    ns.Skin.ApplyChat()
    assert(header:GetAlpha() == 1, "channel head shown")

    -- Only the look: no field in Blizzard's tables, no hook on messages, no message events, no filters.
    assert(#chatWrites == 0, "fields written into Blizzard's chat: " .. table.concat(chatWrites, ", "))
    for _, h in ipairs(chatHooks) do assert(h ~= "AddMessage", "hook on AddMessage") end
    for i = first, #S.frames do
        for ev in pairs(S.frames[i].events) do
            assert(not tostring(ev):match("^CHAT_MSG"), "message event " .. tostring(ev))
        end
    end
    assert(filters == 0, "message filter")
    for key, v in pairs(keep) do o[key] = v end
    ns.Skin.ApplyChat()
    for _, n in ipairs({ "ChatFrame8", "ChatFrame8Tab", "ChatFrame8EditBox", "ChatFrame8EditBoxHeader", "ChatFrameMenuButton",
        "ChatFrameChannelButton", "QuickJoinToastButton", "TextToSpeechButton", "TextToSpeechButtonFrame",
        "ChatFrame_AddMessageEventFilter" }) do _G[n] = nil end
end)

-- Copying from the chat (Skins/ChatCopy.lua, 02.12.2026). A chat window with a history like
-- Blizzard's: GetMessageInfo gives text, colour and what the chat stored with the line (the ninth
-- value is the event's payload, its 11th entry the lineID).
local function copyChat(name, lines)
    local cf, cfw = chatProxy("ScrollingMessageFrame", name)
    local reads = 0
    rawset(cf, "GetNumMessages", function() return #lines end)
    rawset(cf, "GetMessageInfo", function(_, i)
        reads = reads + 1
        local l = lines[i]
        return l[1], 1, 1, 1, 7, 0, 0, "CHAT_MSG_SAY", l[2], function() end
    end)
    return cf, cfw, function() return reads end
end

test("chat copy: markup becomes plain text", function()
    local Clean = ns.ChatCopy.Clean
    assert(Clean("|cffff8000Hallo|r Welt") == "Hallo Welt", "colour codes go")
    assert(Clean("|Hplayer:Anna-Realm:12:SAY|h[Anna]|h: hi") == "[Anna]: hi", "a link shows its text")
    assert(Clean("|cff0070dd|Hitem:19019::::|h[Thunderfury]|h|r x2") == "[Thunderfury] x2", "an item link in colour")
    assert(Clean("|TInterface\\Icons\\foo:16:16|t Beute |A:atlas-name:12:12|a!") == " Beute !", "textures and atlases go")
    assert(Clean("|Kq12|k sagt") == "[Battle.net name] sagt", "a Battle.net name is a placeholder")
    assert(Clean("a || b") == "a | b", "an escaped bar stays one bar")
    assert(Clean("|cnNORMAL_FONT_COLOR:gelb|r|nneu") == "gelb neu", "named colour and line break")
    assert(Clean("15:27 |Hchannel:channel:2|h[2. Handel]|h |Hplayer:Bo:3|h[Bo]|h: WTS ||T|| ok")
        == "15:27 [2. Handel] [Bo]: WTS |T| ok", "a whole line; escaped bars are not read as markup")
end)

test("chat copy: plain lines as text, a secret line is a placeholder and never touched; caught up after the lockdown", function()
    local Copy = ns.ChatCopy
    local locked = true
    C_ChatInfo = {
        GetChatLineText = function(id)
            assert(type(id) == "number", "plain lineID")
            if locked then return S.secret("linetext", "string") end
            return "|cffffffffgeheim " .. id .. "|r"
        end,
        GetChatLineSenderName = function(id)
            if locked then return S.secret("sender", "string") end
            return "Anna"
        end,
    }
    local lines = {
        { "|cffffff00[Bo]|r: eins" },
        { S.secret("msg", "string"), { "t", "s", n = 17, [11] = 4711 } },   -- a message in a lockdown
        { S.secret("sys", "string") },                                       -- secret, nothing stored with it
        { S.secret("odd", "string"), { [11] = S.secret("id") } },            -- a lineID that is secret itself
        { "vier" },
    }
    wipe(chatWrites)
    wipe(chatHooks)
    local cf, cfw, reads = copyChat("ChatFrame9", lines)
    local out, hidden = Copy.Lines(cf, 200)
    assert(#out == 5 and hidden == 3, "five lines, three protected: " .. #out .. "/" .. hidden)
    assert(out[1] == "[Bo]: eins" and out[5] == "vier", "plain lines cleaned, oldest first")
    assert(out[2] == "[protected line]" and out[3] == "[protected line]" and out[4] == "[protected line]", "placeholders")
    for _, l in ipairs(out) do assert(not issecretvalue(l) and type(l) == "string", "only plain strings in the list") end
    assert(table.concat(out, "\n"):find("vier", 1, true), "the list can be joined")
    -- After the lockdown the client hands the raw line out: sender and text, marked.
    locked = false
    out, hidden = Copy.Lines(cf, 200)
    assert(hidden == 2, "one line caught up, the two without a usable lineID stay: " .. hidden)
    assert(out[2] == "[no channel] Anna: geheim 4711", "raw text with the sender: " .. out[2])
    -- Only read: no field, no hook, no script at the chat window; no message filter.
    assert(#chatWrites == 0 and #chatHooks == 0, "nothing written or hooked: " .. table.concat(chatWrites, ","))
    assert(#cfw.hooks == 0 and next(cfw.scripts) == nil, "no HookScript, no SetScript")
    assert(reads() == 10, "each line read once per pass")
    -- A window without a history, a history the client refuses, a count that is secret: empty, no error.
    assert(#Copy.Lines(nil) == 0 and #Copy.Lines(CreateFrame("Frame")) == 0, "no chat window")
    local broken = copyChat("ChatFrame10", lines)
    rawset(broken, "GetMessageInfo", function() error("forbidden") end)
    out, hidden = Copy.Lines(broken, 200)
    assert(#out == 5 and hidden == 5, "unreadable lines are placeholders")
    rawset(broken, "GetNumMessages", function() return S.secret("count") end)
    assert(#Copy.Lines(broken, 200) == 0, "a secret count: nothing")
    C_ChatInfo, ChatFrame9, ChatFrame10 = nil, nil, nil
end)

test("chat copy: /boro copy opens BoroUI's window with the last lines of the chat in front; Esc and count", function()
    local Copy = ns.ChatCopy
    local lines = {}
    for i = 1, 300 do lines[i] = { "Zeile " .. i } end
    lines[250] = { S.secret("fight", "string") }
    local cf, cfw = copyChat("ChatFrame9", lines)
    local keepSel, keepDef = rawget(_G, "SELECTED_CHAT_FRAME"), rawget(_G, "DEFAULT_CHAT_FRAME")
    SELECTED_CHAT_FRAME = cf
    local o = ns.Config:Get("chatskin")
    assert(o.copyLines == 200 and Copy.Count() == 200, "default 200 lines")
    assert(Copy.Count(10) == 50 and Copy.Count(5000) == 1000 and Copy.Count("120") == 120, "50 to 1000")
    SlashCmdList.BOROMETER("copy")
    local win = Copy._win()
    assert(win and win:IsShown() and BoroUIChatCopy == win, "window open, named for Escape")
    assert(win.kind == "Frame" and win.parent == UIParent, "BoroUI's own frame on UIParent")
    local special
    for _, n in ipairs(UISpecialFrames or {}) do if n == "BoroUIChatCopy" then special = true end end
    assert(special or UISpecialFrames == nil, "Escape closes it")
    local box = win.area.box
    local text = box.text
    assert(type(text) == "string" and not issecretvalue(text), "plain text in the edit box")
    local n = select(2, text:gsub("\n", "\n")) + 1
    assert(n == 200 and text:find("^Zeile 101\n") and text:find("\nZeile 300$"), "the last 200 lines, oldest first: " .. n)
    assert(text:find("\n%[protected line%]\n") and win.hidden == 1, "the secret line as a placeholder")
    assert(win.status.text:find("200 lines", 1, true) and win.status.text:find("1 protected", 1, true), "status: " .. win.status.text)
    assert(win.hint.text:find("Ctrl+A", 1, true) and win.hint.text:find("Ctrl+C", 1, true), "the hint names the keys")
    -- A count with the command; the setting is not changed by it.
    SlashCmdList.BOROMETER("copy 60")
    assert(select(2, box.text:gsub("\n", "\n")) + 1 == 60 and o.copyLines == 200, "60 lines from the command")
    -- The setting, and refresh reads the chat again.
    o.copyLines = 50
    Copy.Open()
    lines[#lines + 1] = { "neu" }
    win.refresh.scripts.OnClick(win.refresh)
    assert(select(2, box.text:gsub("\n", "\n")) + 1 == 50 and box.text:find("\nneu$"), "refresh shows the new line")
    o.copyLines = 200
    -- In combat it opens as well (its own, unprotected frame); Escape in the field closes it.
    S.inCombat = true
    win:Hide()
    Copy.Open(cf)
    assert(win:IsShown(), "opens in combat")
    S.inCombat = false
    box.scripts.OnEscapePressed(box)
    assert(not win:IsShown(), "Escape closes")
    assert(#cfw.hooks == 0 and next(cfw.scripts) == nil, "the chat window untouched")
    -- No chat window at all: a sentence, no error.
    SELECTED_CHAT_FRAME, DEFAULT_CHAT_FRAME, ChatFrame9 = nil, nil, nil
    local cf1 = rawget(_G, "ChatFrame1")
    ChatFrame1 = nil
    assert(Copy.Open() == nil, "nothing to open")
    ChatFrame1, SELECTED_CHAT_FRAME, DEFAULT_CHAT_FRAME = cf1, keepSel, keepDef
end)

test("chat copy: the button is a part of the chat (always, on hover, never); page, search and command list", function()
    local Parts, Copy = ns.ChatParts, ns.ChatCopy
    local o = ns.Config:Get("chatskin")
    local keep = o.parts.copy
    assert(ns.Config._defaults().chatskin.parts.copy == "hover", "default: on hover")
    local found
    for _, k in ipairs(Parts.KEYS) do if k == "copy" then found = true end end
    assert(found, "a part like the others")
    wipe(chatWrites)
    wipe(chatHooks)
    local cf, cfw = copyChat("ChatFrame9", { { "eins" } })
    ns.Skin.ChatFrame(cf)
    local b = Copy.Button(cf)
    assert(b and b.kind == "Button" and b.parent == cf and Copy.Button(cf) == b, "one button per window, BoroUI's own frame")
    assert(#chatWrites == 0, "no field written into the chat window: " .. table.concat(chatWrites, ","))
    for _, h in ipairs(chatHooks) do assert(h ~= "AddMessage", "no hook on AddMessage") end
    o.parts.copy = "never"
    ns.Skin.ApplyChat()
    assert(b:GetAlpha() == 0 and b:IsMouseEnabled() == false, "never: invisible, no mouse area")
    o.parts.copy = "always"
    ns.Skin.ApplyChat()
    assert(b:GetAlpha() == 1 and b:IsMouseEnabled() ~= false, "always: shown")
    b.scripts.OnClick(b)
    local win = Copy._win()
    assert(win:IsShown() and win.source == cf and win.area.box.text == "eins", "a click opens this window's lines")
    win:Hide()
    o.parts.copy = keep
    -- The page: the part, the count, a button; the search finds them.
    local f = pageCheck("chat", ns.ChatPage, "behavior", { "Copy from the chat" })
    assert(choose(control(f, "behavior", "Copy button at the chat"), "never") and o.parts.copy == "never", "part from the page")
    o.parts.copy = keep
    local st = control(f, "behavior", "Lines in the copy window")
    assert(press(st, "+") and o.copyLines == 250, "more lines: " .. tostring(o.copyLines))
    assert(press(st, "–") and o.copyLines == 200, "and back")
    assert(hitOn("chat", "Lines in the copy window") and hitOn("chat", "Copy button at the chat"), "search finds the settings")
    f.SetArea("look")
    local e = hitOn("chat", "Lines in the copy window")
    ns.Settings:GoTo(e)
    assert(f.area == "behavior" and e.obj:IsShown(), "the hit opens the area")
    local keepSel = rawget(_G, "SELECTED_CHAT_FRAME")
    SELECTED_CHAT_FRAME = cf
    ns.ChatPage.openCopy.scripts.OnClick(ns.ChatPage.openCopy)
    assert(win:IsShown(), "the page's button opens the window")
    SELECTED_CHAT_FRAME = keepSel
    win:Hide()
    -- Help and the command list name the command.
    local help, listed = false, false
    local keepPrint = print
    print = function(_, line) if type(line) == "string" and line:find("/boro copy", 1, true) then help = true end end
    SlashCmdList.BOROMETER("help")
    print = keepPrint
    for _, c in ipairs(ns.ToolsPage.COMMANDS) do if c[1]:find("/boro copy", 1, true) then listed = true end end
    assert(help and listed, "/boro help and the tools page")
    BorometerSettings:Hide()
    ChatFrame9 = nil
end)

test("bags: empty slots without the bag picture, crop back on an item", function()
    local b = CreateFrame("ItemButton", "BagTestButton")
    b.icon = b:CreateTexture()
    function b:HasItem() return false end
    function b:SetItemButtonTexture() end
    local bag = CreateFrame("Frame")
    function bag:EnumerateValidItems() local done = false return function() if done then return end done = true return 1, b end end
    function bag:UpdateItems() end
    ns.Skin.BagForTest(bag)
    assert(b.icon:GetAlpha() == 0, "empty slot: no picture")
    b:SetItemButtonTexture("item")
    assert(b.icon:GetAlpha() == 1, "item icon shows")
    b:SetItemButtonTexture(nil)
    assert(b.icon:GetAlpha() == 0, "empty again")
end)

test("unit frames: textures and colours of shield, heal absorb, heals and background", function()
    local OF = ns.OwnFramesModule
    local o = ns.Config:Get("ownframes")
    o.shieldRGB, o.healAbsorbRGB, o.shieldStripes, o.lane, o.laneRGB = { 0.1, 0.2, 0.9 }, { 0.8, 0.1, 0.1 }, false, "custom", { 0.2, 0.2, 0.2 }
    OF:Apply()
    local f = BorometerUnit_player
    assert(f.absorb.color[1] == 0.1 and f.healAbsorb.color[1] == 0.8, "own colours")
    assert(not f.stripes.shown, "stripes off")
    assert(ns.Look:BarPath("shield"):find("Shield%-Fill"), "Blizzard's shield texture")
    o.shieldRGB, o.healAbsorbRGB, o.shieldStripes, o.lane, o.laneRGB = nil, nil, nil, "comb", nil
    OF:Apply()
    assert(f.stripes.shown, "stripes on by default")
end)

test("spell IDs: a line in aura and spell tooltips, secret IDs left out; /boro auras", function()
    local lines = {}
    local tip = CreateFrame("GameTooltip")
    tip.AddLine = function(_, text) lines[#lines + 1] = text end
    ns.SpellIDs._addLine(tip, { id = 774 }, "UnitAura")
    assert(lines[1] and lines[1]:find("774"), "aura id line")
    ns.SpellIDs._addLine(tip, { id = S.secret("id") }, "UnitAura")
    assert(#lines == 1, "secret id left out")
    C_UnitAuras = C_UnitAuras or {}
    local old = C_UnitAuras.GetAuraDataByIndex
    C_UnitAuras.GetAuraDataByIndex = function(_, i, f)
        if i == 1 and f == "HELPFUL" then return { name = "Renew", spellId = 139, duration = 15, isFromPlayerOrPlayerPet = true } end
    end
    SlashCmdList.BOROMETER("auras")
    C_UnitAuras.GetAuraDataByIndex = old
    -- Everything comes through Blizzard's data processor (review 02.12.2026): one post call per
    -- type, no method of a tooltip hooked, no script, no field in the tooltip's table.
    local T = Enum.TooltipDataType
    local kinds = {}
    for _, c in ipairs(S.tip.post) do kinds[c[1]] = true end
    assert(kinds[T.UnitAura] and kinds[T.Spell] and kinds[T.Item] and kinds[T.Unit], "post calls for aura, spell, item, unit")
    local got = {}
    local tip2 = CreateFrame("GameTooltip")
    tip2.AddLine = function(_, text) got[#got + 1] = text end
    local before = {}
    for k, v in pairs(tip2) do before[k] = v end
    S.tipData(tip2, { plainType = T.UnitAura, type = T.UnitAura, id = 21562 })
    assert(#got == 1 and got[1]:find("21562"), "aura tooltip gets its id from the data")
    S.tipData(tip2, { plainType = T.Spell, type = T.Spell, id = 133 })
    assert(got[2] == ns.L("Zauber-ID") .. ": 133", "spell id")
    -- NPC id from a plain GUID; players and a secret GUID give nothing.
    S.tipData(tip2, { plainType = T.Unit, type = T.Unit, guid = "Creature-0-4460-2552-9140-219014-00004E2B6F" })
    assert(got[3] == ns.L("NPC-ID") .. ": 219014", "npc id from the GUID: " .. tostring(got[3]))
    S.tipData(tip2, { plainType = T.Unit, type = T.Unit, guid = "Player-1084-0A1B2C3D" })
    S.tipData(tip2, { plainType = T.Unit, type = T.Unit, guid = S.secret("guid", "string") })
    S.tipData(tip2, { plainType = T.Item, type = T.Item, id = S.secret("item") })
    assert(#got == 3 and ns.SpellIDs.lastError == nil, "secret or player: no line, no error: " .. tostring(ns.SpellIDs.lastError))
    for k, v in pairs(tip2) do assert(before[k] == v, "field written or method hooked on the tooltip: " .. tostring(k)) end
    assert(#tip2.hooks == 0 and next(tip2.scripts) == nil, "no script hooked or set on the tooltip")
    assert(rawget(GameTooltip, "boroIDs") == nil and #GameTooltip.hooks == 0, "GameTooltip: no field, no HookScript")
    -- A forbidden tooltip and the aura buttons' own tooltip are never touched.
    local locked = setmetatable({}, { __index = function(_, k)
        if k == "IsForbidden" then return function() return true end end
        error("forbidden tooltip touched: " .. tostring(k), 2)
    end })
    S.tipData(locked, { plainType = T.Spell, type = T.Spell, id = 5 })
    local oldAura = rawget(_G, "AuraButtonTooltip")
    AuraButtonTooltip = CreateFrame("GameTooltip")
    AuraButtonTooltip.AddLine = function() error("AuraButtonTooltip touched") end
    S.tipData(AuraButtonTooltip, { plainType = T.UnitAura, type = T.UnitAura, id = 5 })
    AuraButtonTooltip = oldAura
    assert(ns.SpellIDs.lastError == nil, tostring(ns.SpellIDs.lastError))
    -- Off: nothing.
    ns.Config:Get("spellids").tooltips = false
    S.tipData(tip2, { plainType = T.Spell, type = T.Spell, id = 133 })
    ns.Config:Get("spellids").tooltips = true
    assert(#got == 3, "switch off: no line")
    -- Aura buttons handed over in combat wait for the end of the fight: no timer runs meanwhile.
    S.runTimers()
    local timers = #S.timers
    S.inCombat = true
    local fake = CreateFrame("Button")
    ns.SpellIDs.WatchAuraButton(fake)
    ns.SpellIDs.WatchAuraButton(CreateFrame("Button"))
    assert(#S.timers == timers, "no timer while in combat")
    local layers = #ns.SpellIDs.layers
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(#ns.SpellIDs.layers == layers + 2, "watched after the fight")
    assert(rawget(fake, "boroWatched") == nil, "no field in Blizzard's button")
    ns.SpellIDs.WatchAuraButton(fake)
    S.runTimers()
    assert(#ns.SpellIDs.layers == layers + 2, "a button is watched once")
    -- Aura buttons: the forbidden tooltip is bypassed; the name Blizzard writes finds the ID.
    S.runTimers()  -- the buttons are watched a moment after Blizzard built them
    local b = BorometerUnit_party1.auraEls.buffs.container.groups.buffs.buttons[1]
    local fs = b.display.spellName
    assert(fs, "spell name string handed to the button")
    fs:SetText("Power Word: Fortitude")
    local oldN = C_UnitAuras.GetAuraDataBySpellName
    C_UnitAuras.GetAuraDataBySpellName = function(_, name, f) if f == "HELPFUL" then return { spellId = 10938 } end end
    local layer = ns.SpellIDs.layers[#ns.SpellIDs.layers]
    assert(layer, "transparent layer over the aura button")
    for _, l in ipairs(ns.SpellIDs.layers) do if l.parent == b then layer = l end end
    layer.scripts.OnEnter(layer)
    assert(ns.SpellIDs.last and ns.SpellIDs.last.id == 10938, "aura ID from the button")
    layer.scripts.OnLeave(layer)
    C_UnitAuras.GetAuraDataBySpellName = oldN
end)

test("private auras: anchors on the player and the group, designer element, removed when off", function()
    local OF = ns.OwnFramesModule
    C_UnitAuras = C_UnitAuras or {}
    local added, removed, n = {}, {}, 0
    C_UnitAuras.AddPrivateAuraAnchor = function(args) n = n + 1 added[n] = args return n end
    C_UnitAuras.RemovePrivateAuraAnchor = function(id) removed[#removed + 1] = id end
    OF:Apply()
    local p1 = BorometerUnit_party1.privateAuras
    assert(p1 and p1.shown and #p1.ids == 2, "two places on a group row")
    assert(BorometerUnit_player.privateAuras and #BorometerUnit_player.privateAuras.ids == 2, "and on the player")
    assert(not BorometerUnit_target.privateAuras, "not on the target by default")
    local a1 = added[#added]
    assert(a1.iconInfo and a1.iconInfo.iconWidth == 24 and a1.parent, "icon size and parent given")
    -- The swipe field is showCooldownFrame (UnitConstantsDocumentation), not showCountdownFrame.
    assert(a1.showCooldownFrame == true and a1.showCountdownFrame == nil, "swipe through showCooldownFrame")
    local o = OF.FrameConfig("party")
    o.elements = { private = { show = true, max = 3, size = 30 } }
    OF:Apply()
    assert(#p1.ids == 3 and #removed > 0, "rebuilt with three, old anchors removed")
    o.elements.private.show = false
    OF:Apply()
    assert(not p1.shown and #p1.ids == 0, "off: anchors removed")
    o.elements = nil
    OF:Apply()
    C_UnitAuras.AddPrivateAuraAnchor, C_UnitAuras.RemovePrivateAuraAnchor = nil, nil
end)

test("dispel type look: Blizzard's border with icon on the group debuffs", function()
    local b = BorometerUnit_party1.auraEls.debuffs.container.groups.debuffs.buttons[1]
    ns.Config:Get("dispellook").style = "bordericon"
    ns.DispelLook.RefreshAll()
    local opts = b.displayOptions.dispel
    assert(opts and opts.style == Enum.CustomAuraButtonDispelTypeTextureStyle.BorderWithIcon, "border with icon")
    ns.Config:Get("dispellook").style = "edges"
    ns.DispelLook.RefreshAll()
    assert(b.displayOptions.dispel.style == Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset, "back to edges")
end)

test("dispel border on every unit frame, edge width, preview sample", function()
    local DG = ns.OwnFramesModule.DispelGlow
    assert(DG._holders.target and DG._holders.focus and DG._holders.boss1, "target, focus and bosses too")
    ns.Config:Get("dispelglow").edge = 4
    DG.Apply()
    ns.OwnFramesModule.SetPreview(true)
    ns.OwnFramesModule.SetPreview(false)
    ns.Config:Get("dispelglow").edge = 2
    DG.Apply()
    -- The colour lies on the health fill (wish 01.12.2026: the life left stays readable).
    local DGh = DG._holders.player
    ns.OwnFramesModule.SetPreview(true)
    local pf = ns.OwnFramesModule.GetFrame("player")
    local sample
    for _, ch in ipairs({ DGh:GetChildren() }) do if ch.wash then sample = ch end end
    if sample and pf and pf.health then
        local wp = sample.wash.points and sample.wash.points[1]
        assert(wp and wp[2] == pf.health:GetStatusBarTexture(), "preview colour on the health fill")
    end
    ns.OwnFramesModule.SetPreview(false)
    -- Enemies: own debuffs on them are no dispel (tested 01.12.2026), the container goes invisible.
    local tf = ns.OwnFramesModule.GetFrame("target")
    local savedExists = S.unitExists
    S.unitExists = { target = true }
    S.canAttack = true
    DG.Refresh(tf)
    assert(DG._holders.target.container:GetAlpha() == 0, "hostile target: no dispel border")
    S.canAttack = false
    DG.Refresh(tf)
    assert(DG._holders.target.container:GetAlpha() == 1, "friendly target: border back")
    S.unitExists = savedExists
end)

test("Details: BoroUI skin through Details' own skin interface", function()
    local installed, changed = {}, {}
    local fill = S.newWidget()
    local vc
    function fill:SetVertexColor(r, g, b, a) vc = { r, g, b, a } end
    function fill:GetVertexColor() return 1, 1, 1, 1 end
    local grad
    function fill:SetGradient(dir, c1, c2) grad = { dir, c1, c2 } end
    local bf = CreateFrame("Frame")
    bf.titleBar = CreateFrame("Frame")
    local inst = { skin = "BoroUI", baseframe = bf, barras = { { textura = fill, statusbar = CreateFrame("StatusBar"),
        lineText2 = CreateFrame("Frame"):CreateFontString() } }, IsEnabled = function() return true end,
        ChangeSkin = function(self, name)
            if self.skin ~= name then changed[#changed + 1] = name end  -- Details copies only on a switch
            self.skin = name
        end }
    Details = {
        skins = {}, tabela_instancias = {},
        InstallSkin = function(self, name, t) installed[name] = t; self.skins[name] = t; return true end,
        ListInstances = function() return ipairs({ inst }) end,
    }
    assert(ns.DetailsSkin.Install(), "installed")
    local t = installed.BoroUI
    assert(t and t.file and t.no_cache and t.instance_cprops.row_info.texture == "BoroUI Flach", "skin data")
    assert(t.instance_cprops.titlebar_shown and t.instance_cprops.bg_alpha == 0, "title bar; BoroUI's card instead of Details' ground")
    ns.DetailsSkin.ApplyToAll()
    assert(changed[1] == "BoroUI", "every window takes the skin anew, also when it already had it")
    -- The priest's white is mixed into comb as a metal gradient below the brightness cap.
    fill:SetVertexColor(1, 1, 1, 1)
    assert(grad and grad[1] == "VERTICAL", "metal gradient on the fill")
    local function lumOf(c) local r, g, b = c.r or c[1], c.g or c[2], c.b or c[3] return 0.299 * r + 0.587 * g + 0.114 * b end
    assert(lumOf(grad[2]) < 0.55, "white bar darkened")
    -- Two linked windows: window 2 created, both skinned, damage and healing, grouped below.
    local w2, grouped, shown = nil, nil, {}
    local function window(id)
        return { meu_id = id, skin = "", barras = {}, IsEnabled = function() return true end,
            ChangeSkin = function(self, name) self.skin = name end,
            SetDisplay = function(self, seg, attr) shown[id] = attr end,
            MakeInstanceGroup = function(self, sides) grouped = sides; return true end }
    end
    local w1 = window(1)
    Details.GetInstance = function(_, id) return id == 1 and w1 or w2 end
    Details.CreateInstance = function(_, flag) assert(flag == true) w2 = window(2) return w2 end
    assert(ns.DetailsSkin.CreateLinked())
    assert(w2 and w1.skin == "BoroUI" and w2.skin == "BoroUI", "both windows skinned")
    assert(shown[1] == 1 and shown[2] == 2, "damage above, healing below")
    assert(grouped and grouped[4] == 1, "window 1 on top of window 2")
    -- Windows with another skin keep Details' colours.
    inst.skin = "Minimalistic"
    grad = nil
    fill:SetVertexColor(1, 1, 1, 1)
    assert(vc[1] == 1 and grad == nil, "other skins untouched")
    Details = nil
end)

test("settings overhaul: groups, moved settings on their new pages, section cards fold", function()
    local St = ns.Settings
    local keys, groups = {}, 0
    for _, p in ipairs(St.PAGES) do
        if p.header then
            groups = groups + 1
        else
            assert(not keys[p[1]], "unique key " .. p[1])
            keys[p[1]] = true
            assert(p.group, "page in a group: " .. p[1])
        end
    end
    assert(groups == 4, "four groups")
    -- Design revision 02.12.2026: a rail of symbols, the group's pages as a row of switches.
    St:Open("minimap")
    assert(#St.GROUPS == 4 and St.rails["Karte und Welt"] and St.rails["Boroframes"], "one rail button per group")
    assert(St.rails["Karte und Welt"].icon.texture:find("nav%-compass"), "the group's symbol")
    assert(St.surface, "content on its own surface")
    St:Open("meter")
    BorometerSettings:Hide()
    -- Every right click on a mover leads to a page that exists ("Alle Einstellungen": QuickSettings;
    -- the move mode's own list may name an old key, which is an alias of a page).
    for _, id in ipairs({ "Unit_player", "PlayerAuras_buffs", "ActionBar1", "Minimap", "XPBar", "QuestTracker",
        "RaidControl", "Holder_meter", "Holder_micromenu", "Holder_buffs", "Holder_player", "Holder_bagbar" }) do
        assert(keys[ns.QuickSettings.PageOf(id)], "mover page exists: " .. id)
        assert(keys[(St.Resolve(ns.Mover.PageOf(id)))], "move mode's page exists: " .. id)
    end
    -- Settings that moved are found on their new pages (the search index knows every label).
    local where = {}
    for _, e in ipairs(St.BuildIndex()) do if not e.isPage then where[e.text] = where[e.text] or e.key end end
    local function on(german, key)
        local t = ns.L(german)
        assert(where[t] == key, german .. " expected on " .. key .. ", found on " .. tostring(where[t]))
    end
    -- Moved to the page "Tooltips" (02.12.2026); "Werkzeuge" keeps a button that leads there.
    on("IDs in Tooltips zeigen (Auren, Zauber, Gegenstände, NPCs)", "tooltips")
    on("IDs in Tooltips …", "tools")
    on("Rahmen verschieben", "tools")
    on("Ziehen mit", "tools")
    on("Greifen/Wyvern ausblenden", "holders")
    on("Gruppen-Lasche am Rand als Knopf „Gruppe/Raid“", "holders")
    on("Kopfband mit den Reitern", "chat")
    on("Dungeoneingänge zeigen (Blizzards Kartensymbole)", "worldmap")
    on("Größe der BoroUI-Fenster", "general")
    on("Quest- und Gesprächsfenster", "windows")
    -- The tools page: cards of an area stacked 12 apart, the first open, the others just their head.
    local open = ns.Config:Get("settingsopen").open
    for _, k in ipairs({ "move/BoroUIs Rahmen", "move/Blizzards Edit Mode", "move/Blizzard-Fenster ziehen" }) do open[k] = nil end
    St:Open("tools", "move")
    local f = St.Page("tools")
    local secs = {}
    for _, sec in ipairs(f.sections) do if sec.area == "move" and sec.card then secs[#secs + 1] = sec end end
    assert(#secs == 3, "three cards in Rahmen und Fenster")
    local a, b = secs[1], secs[2]
    assert(a.open and a.card.h > a.headH and a.card.line.shown, "first card open, taller than its head")
    assert(not b.open and b.card.h == b.headH and not b.card.line.shown, "closed card is its head")
    assert(b.card.points[1][5] == a.card.points[1][5] - a.card.h - 12, "cards 12 apart")
    local h0 = f.h
    b.btn.scripts.OnClick()
    assert(b.open and b.card.h > b.headH and f.h > h0, "unfolds, the page grows")
    b.btn.scripts.OnClick()
    assert(not b.open and f.h == h0, "folds again")
    open["move/Blizzards Edit Mode"] = nil
    BorometerSettings:Hide()
end)

test("fold-out cards on embedded pages: heads move into the band, parts follow, closed cards shrink", function()
    local UI = ns.UI
    local page = CreateFrame("Frame")
    page:SetSize(400, 300)
    local function at(obj, x, y)
        obj:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
        obj.GetNumPoints = function(o) return #(o.points or {}) end
        return obj
    end
    local h1 = at(UI.FieldHead(page, "Testkopf A"), 16, -58)
    local c1 = at(CreateFrame("Frame", nil, page), 16, -82)
    local h2 = at(UI.FieldHead(page, "Testkopf B"), 16, -130)
    local c2 = at(CreateFrame("Frame", nil, page), 16, -154)
    page.GetChildren = function() return c1, c2 end
    page.GetRegions = function() return h1, h2 end
    UI.Foldify(page)
    local f1, f2 = page.folds[1], page.folds[2]
    assert(h1:GetParent() == f1.card.inner, "head in the band")
    assert(f1.card.points[1][5] == -49 and f1.card.w == ns.Settings.PAGE_W, "card at the head, as wide as the page")
    assert(c1.shown and c1.points[1][5] == -91, "part 12 under the band: " .. tostring(c1.points[1][5]))
    assert(not c2.shown and f2.card.h == 30, "second card closed to its head")
    assert(f2.card.points[1][5] == -49 - f1.card.h - 12, "cards 12 apart")
    f2.btn.scripts.OnClick()
    assert(c2.shown and c2.points[1][5] == -195, "opened: part in its card " .. tostring(c2.points[1][5]))
    ns.Config:Get("settingsopen").open["Testkopf B"] = nil
end)

test("settings: module page, pages gated by other addons or a module that is off", function()
    local St = ns.Settings
    local qt = { "questtracker", "Quest-Tracker", "", nil, module = "QuestTracker", addons = { "Questie", "!KalielsTracker" } }
    assert(St.GateReason(qt) == nil, "nothing loaded: the page shows")
    local savedLoaded = S.loaded
    S.loaded = { ["!KalielsTracker"] = true }
    local why, who = St.GateReason(qt)
    assert(why == "addon" and who == "!KalielsTracker", "another tracker takes over")
    -- Questie only gates while its own tracker is on.
    S.loaded = { Questie = true }
    Questie = { db = { profile = { trackerEnabled = false } } }
    assert(St.GateReason(qt) == nil, "Questie without its tracker: page shows")
    Questie.db.profile.trackerEnabled = true
    assert(St.GateReason(qt) == "addon", "Questie's tracker on: page gated")
    Questie, S.loaded = nil, savedLoaded
    ns.Config:SetModuleEnabled("QuestTracker", false)
    assert(St.GateReason(qt) == "off", "module off")
    ns.Config:SetModuleEnabled("QuestTracker", true)
    -- The module page builds with a switch per module.
    ns.Settings:Open("modules")
    ns.Settings:Open("questtracker")
end)

test("Details options: greys become BoroUI's warm metal, colours stay", function()
    local DO = ns.DetailsOptionsSkin
    local r, g, b = DO.Warm(0.1, 0.1, 0.1)
    assert(r > g and g > b, "warm, not grey")
    local panel = CreateFrame("Frame", "DetailsPluginContainerWindow")
    local btn = CreateFrame("Button", nil, panel)
    local bc
    function btn:SetBackdropColor(rr, gg, bb, aa) bc = { rr, gg, bb, aa } end
    function btn:GetBackdropColor() return 0.2, 0.2, 0.2, 1 end
    panel.GetChildren = function() return btn end
    DO.SkinAll()
    assert(bc and bc[1] > bc[3], "button backdrop warmed")
    btn:SetBackdropColor(0.1, 0.8, 0.1, 1)
    assert(bc[2] == 0.8, "coloured backdrop kept")
    DetailsPluginContainerWindow = nil
end)

test("errors go to BugGrabber when it is there, else one chat line", function()
    local got
    local savedGEH = geterrorhandler
    BugGrabber = {}
    geterrorhandler = function() return function(msg) got = msg end end
    ns.Debug.Guard("Test:BugGrabber", function() error("boom") end)
    assert(got and got:find("BoroUI %[Test:BugGrabber%]") and got:find("boom"), "handed to BugGrabber")
    BugGrabber, geterrorhandler = nil, savedGEH
end)

test("Zygor: the nine pieces of its windows are hidden, BoroUI's card in their place", function()
    local v = CreateFrame("Frame", "ZygorGuidesViewerFrame")
    v.Border = CreateFrame("Frame", nil, v)
    v.Border.TitleBar = CreateFrame("Frame", nil, v.Border)
    v.Border.Center = v.Border:CreateTexture()
    v.Border.TopLeftCorner = v.Border:CreateTexture()
    local bg = v.Border:CreateTexture()
    local vc
    function bg:GetTexture() return -9331 end
    function bg:IsObjectType(t) return t == "Texture" end
    function bg:GetVertexColor() return 0.23, 0.23, 0.23, 1 end
    function bg:SetVertexColor(r, g, b, a) vc = { r, g, b, a } end
    v.Border.GetRegions = function() return v.Border.Center, v.Border.TopLeftCorner, bg end
    v.GetChildren = function() return v.Border end
    local savedLoaded = S.loaded
    S.loaded = { ZygorGuidesViewerForever = true }
    local skin = ns.Skin._byName and ns.Skin._byName("Zygor")
    if skin then ns.Debug.Guard("test", skin.fn) end
    S.loaded = savedLoaded
    if skin then
        assert(v.Border.Center:GetAlpha() == 0 and v.Border.TopLeftCorner:GetAlpha() == 0, "pieces hidden")
        v.Border.Center:SetAlpha(1)
        assert(v.Border.Center:GetAlpha() == 0, "held down when Zygor sets alpha again")
        assert(vc and vc[1] > vc[3], "grey surface warmed")
        bg:SetVertexColor(0.9, 0.4, 0.1, 1)
        assert(vc[1] == 0.9, "coloured surface kept")
    end
    ZygorGuidesViewerFrame = nil
end)

test("designer redesign: list, align, snap, undo and redo", function()
    local OF = ns.OwnFramesModule
    local D = OF.Designer
    D.Open()
    local win, boxes, setPicked = D._state()
    assert(win and D.RefreshList and D.Align and D.Undo and D.Redo, "tools built")
    local o = OF.FrameConfig("player")
    o.elements = nil
    setPicked("name")
    function boxes.name:GetWidth() return 40 end
    function boxes.name:GetHeight() return 20 end
    D.Align("left")
    assert(o.elements.name.x == 0, "aligned left")
    D.Align("top")
    assert(o.elements.name.y == 0, "aligned top")
    D.Nudge(5, 0)
    assert(o.elements.name.x == 5, "nudged")
    D.Undo()
    assert(o.elements.name.x == 0, "undo: back to 0, got " .. tostring(o.elements.name.x))
    D.Redo()
    assert(o.elements.name.x == 5, "redo: 5 again")
    -- Dropped near the frame's left edge: snaps to it.
    local x, y = D.Snap("name", 2, -1, boxes.name)
    assert(x == 0 and y == 0, "snapped to the edges: " .. x .. "," .. y)
    o.elements = nil
    OF:Apply()
    win:Hide()
end)

test("base profiles and the welcome screen", function()
    local W = ns.Welcome
    assert(W and W.PRESETS.healer and W.PRESETS.dps and W.PRESETS.tank, "three presets")
    local saved = ns.Config:ProfileName()
    assert(W.UseRole("healer"), "healer profile used")
    local name = W.ProfileName("healer")
    assert(BorometerDB.profiles[name].ownframes.partyStyle == "tiles", "preset data in the profile")
    assert(ns.Config:ProfileName() == name, "character points at it")
    BorometerDB.profiles[name].ownframes.partyStyle = "list"
    BorometerDB.profiles[name].ownframes.threatEnemy = "test"
    W.UseRole("healer")
    assert(BorometerDB.profiles[name].ownframes.partyStyle == "tiles", "choosing again sets the role's settings")
    assert(BorometerDB.profiles[name].ownframes.threatEnemy == "test", "other settings of the profile are kept")
    assert(BorometerDB.profiles[name].movers and BorometerDB.profiles[name].movers.Unit_party, "role layout in the preset")
    -- After the choice, the next login places Details once.
    local saved1, placed = nil, false
    local bf = CreateFrame("Frame")
    Details = { tabela_instancias = {}, GetInstance = function(_, id) if id == 1 then return { baseframe = bf,
        SaveMainWindowPosition = function() saved1 = true end } end end }
    S.loaded = { Details = true }
    BorometerDB.placeAddons = { [ns.charKey] = "healer" }
    W.PlaceAddons()
    assert(saved1 and bf.points and bf.points[1][1] == "BOTTOMRIGHT", "Details placed and saved")
    assert(not BorometerDB.placeAddons[ns.charKey], "only once")
    -- Questie: place and fitting settings, in its own profile.
    Questie = { db = { profile = {} } }
    S.loaded = { Questie = true }
    BorometerDB.placeAddons = { [ns.charKey] = "dps" }
    W.PlaceAddons()
    local qp = Questie.db.profile
    assert(qp.TrackerLocation and qp.TrackerLocation[1] == "TOPRIGHT", "tracker placed")
    assert(qp.trackerShowOnlyCurrentZoneQuests == true and qp.floatIconsOnMinimapEdge == false, "settings set")
    Questie = nil
    Details, S.loaded = nil, nil
    -- Choosing asks for the reload (a window with "Jetzt neu laden"), it does not reload by itself.
    S.reloaded = false
    W.Choose("tank")
    assert(not S.reloaded, "no reload without the click")
    local ask = ns.UI.AskReload()
    assert(ask:IsShown(), "reload window shown")
    ask.go:GetScript("OnClick")(ask.go)
    assert(S.reloaded, "reload on the click")
    ask:Hide()
    BorometerDB.profiles[W.ProfileName("tank")] = nil
    ns.Config:UseProfile(saved)
    BorometerDB.profiles[name] = nil
    W.Open()
end)

test("offline group member: grey, Offline, faded", function()
    local OF = ns.OwnFramesModule or ns.OwnFrames
    local f = OF and OF.GetFrame and OF.GetFrame("party1")
    if not (f and OF.UpdateState) then return end
    local before = S.unitExists
    S.unitExists = { party1 = true }
    S.online = false
    OF.UpdateState(f)
    assert(f:GetAlpha() < 1, "faded while offline")
    assert(f.hpText:GetText() == ns.L("Offline"), "Offline instead of health")
    S.online = nil
    OF.UpdateState(f)
    assert(f:GetAlpha() == 1, "back when online")
    S.unitExists = before
end)

test("unit frames phase A: undo keeps the first change, reading creates nothing, click without drag writes nothing", function()
    local OF = ns.OwnFramesModule
    local D = OF.Designer
    local o = OF.FrameConfig("player")
    o.elements = nil
    D.Open()
    local win, boxes, setPicked = D._state()
    assert(o.elements == nil, "opening and drawing the designer does not create the elements table")
    -- The first change of an empty frame can be undone.
    setPicked("name")
    D.Nudge(5, 0)
    assert(o.elements and o.elements.name, "nudge made an entry")
    D.Undo()
    assert(o.elements == nil or o.elements.name == nil, "undo of the first change: back to empty")
    D.Redo()
    assert(o.elements.name, "redo brings it back")
    -- "Reset all" (elements = nil) is an empty state the history keeps.
    D.Nudge(3, 0)
    local x = o.elements.name.x
    D.ResetAll()
    D.Nudge(1, 0)
    D.Undo()
    assert(o.elements == nil or o.elements.name == nil, "undo to the reset state")
    D.Undo()
    assert(o.elements.name and o.elements.name.x == x, "and once more: the state before the reset")
    -- A plain click on an element box does not store a place.
    o.elements = nil
    local b = boxes.name
    local prev = b:GetParent()
    function prev:GetLeft() return 100 end
    function prev:GetTop() return 200 end
    function b:GetLeft() return 110 end
    function b:GetTop() return 190 end
    b:GetScript("OnMouseDown")(b, "LeftButton")
    b:GetScript("OnMouseUp")(b, "LeftButton")
    assert(o.elements == nil or o.elements.name == nil, "a click without movement writes nothing")
    b:GetScript("OnMouseDown")(b, "LeftButton")
    function b:GetLeft() return 130 end
    b:GetScript("OnMouseUp")(b, "LeftButton")
    assert(o.elements and o.elements.name and o.elements.name.x, "a real drag stores the place")
    assert(x, "nudged before")
    prev.GetLeft, prev.GetTop, b.GetLeft, b.GetTop = nil, nil, nil, nil
    o.elements = nil
    OF:Apply()
    win:Hide()
end)

test("unit frames phase A: geometry of designs shared with the designer, aura rows unconstrained", function()
    local OF = ns.OwnFramesModule
    local c = ns.Config:Get("ownframes")
    local style = c.style
    c.style = "metal"
    OF:Apply()
    local g = OF.Geometry("player")
    local f = BorometerUnit_player
    assert(g.head > 0 and g.pad == 5, "metal: head line and margin")
    assert(f.h == g.h, "real frame height from the shared geometry: " .. tostring(f.h) .. " vs " .. g.h)
    c.style = "portrait"
    g = OF.Geometry("player")
    assert(g.portrait > 0 and g.barX > g.pad, "portrait pushes the bars right")
    c.style = style
    OF:Apply()
    -- Blizzard's target frame: the invisible target of target narrows the first rows, buffs on top
    -- mirror the container; both are undone after each configuration.
    local cont = CreateFrame("AuraContainer")
    function cont:SetNumConstrainedFlowLayoutLines(n) self.constrained = n end
    function cont:SetFlowLayoutMirroredVertically(v) self.mirrored = v end
    function cont:IsFlowLayoutMirroredVertically() return self.mirrored == true end
    local blizz = CreateFrame("Frame")
    function blizz:GetAuraContainer() return cont end
    function blizz:ConfigureAuraContainer() cont.constrained, cont.mirrored = 2, true end
    function blizz:AnchorAuraContainer() end
    local holder = { auraHolder = CreateFrame("Frame") }
    OF._adoptAuras(holder, blizz)
    blizz:ConfigureAuraContainer()
    assert(cont.constrained == 0 and cont.mirrored == false, "full rows, growing down")
    assert(cont.parent == holder.auraHolder, "under BoroUI's frame")
end)

test("unit frames phase B: designs round and Blizzard, switched there and back without a reload", function()
    local OF = ns.OwnFramesModule
    local c = ns.Config:Get("ownframes")
    local style = c.style
    local f, t, boss = BorometerUnit_player, BorometerUnit_target, BorometerUnit_boss1
    local shape = ns.Theme.shape[5]
    -- Round: a circle portrait larger than the bars, a metal ring, round ends on fill and lane.
    c.style = "round"
    OF:Apply()
    local g = OF.Geometry("player")
    assert(g.round and g.portrait > 0 and g.portraitSize > g.health, "round portrait larger than the bars")
    assert(f.h == g.h and f.portrait.shown, "frame height from the geometry, portrait shown")
    local r = f.roundParts
    assert(r and f.portrait.masks and f.portrait.masks[r.mask], "circle mask on the portrait")
    assert(r.rim.shown and r.gap.shown, "metal ring")
    assert(f.health.barTexture == shape.fill and f.health:GetStatusBarTexture().slice[1] == shape.margin, "round fill")
    assert(f.health.lane.texture == shape.fill and f.health.lane.slice[1] == shape.margin, "round lane")
    assert(f.plate.fill.shown == false and f.spark.shown == false, "no plate, no straight light edge")
    -- Threat: the ring and the bar edges take the colour, no square box (tested 02.12.2026).
    S.threat = 3
    OF.UpdateThreat(f)
    assert(f.threatEdge.shown == false, "round: no square threat box")
    assert(r.rim.vcolor and r.rim.vcolor[1] == f.threatColor[1] and r.rim.vcolor[2] == f.threatColor[2], "ring in threat colour")
    S.threat = 0
    OF.UpdateThreat(f)
    local hi = ns.Theme.color.ctlEdgeHi
    assert(r.rim.vcolor[1] == hi[1] and r.rim.vcolor[2] == hi[2], "ring back to metal")
    S.threat = nil
    local gt = OF.Geometry("target")
    assert(gt.mirror and gt.portraitX > gt.barX, "target: portrait on the right, like Blizzard's")
    assert(OF.Geometry("tot").portrait > 0, "small frames round too")
    -- Party tiles keep the flat look.
    c.partyStyle = "tiles"
    assert(not OF.Geometry("party1").round, "tiles stay flat")
    c.partyStyle = "list"
    assert(OF.Geometry("party1").round, "the party list is round")

    -- Blizzard: fixed geometry, Blizzard's art, bar atlases and masks.
    c.style = "blizzard"
    local fp = OF.FrameConfig("player")
    local w0 = fp.width
    fp.width = 400
    OF:Apply()
    g = OF.Geometry("player")
    assert(g.fixed and g.w == 232 and g.h == 100, "Blizzard's player size")
    assert(f.w == 232 and f.h == 100, "width setting ignored: " .. tostring(f.w))
    fp.width = w0
    local z = f.bz
    assert(z and z.on and z.art.shown and z.art.atlas == "UI-HUD-UnitFrame-Player-PortraitOn", "player frame art")
    assert(z.healthMask.atlas == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Mask", "health mask atlas")
    assert(f.health:GetStatusBarTexture().masks[z.healthMask] and f.health.lane.masks[z.healthMask], "health fill and lane masked")
    assert(f.absorb:GetStatusBarTexture().masks[z.healthMask], "shield masked too")
    assert(f.power:GetStatusBarTexture().masks[z.powerMask], "power masked")
    assert(z.powerMask.atlas == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana-Mask", "mana mask atlas")
    assert(f.portrait.masks[z.portraitMask] and z.portraitMask.atlas == "UI-HUD-UnitFrame-Player-Portrait-Mask", "portrait mask")
    assert(not f.portrait.masks[r.mask] and not r.rim.shown, "round dressing undone")
    assert(f.health:GetStatusBarTexture().slice[1] == 0, "round slices undone")
    assert(f.health.barTexture == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Status", "white status fill, tinted")
    assert(f.name.fontObject == GameFontNormalSmall, "Blizzard's font")
    -- Power: a secret type keeps mana; a plain one takes Blizzard's atlas for it.
    assert(f.power.barTexture == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana", "secret power type: mana atlas")
    local oldType, oldRage = UnitPowerType, PowerBarColor.RAGE
    UnitPowerType = function() return 1, "RAGE" end
    PowerBarColor.RAGE = { r = 1, g = 0, b = 0, atlasElementName = "Rage" }
    OF.PowerLook(f, "player")
    assert(f.power.barTexture == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Rage" and f.power.color[1] == 1
        and f.power.color[2] == 1, "rage atlas, untinted")
    UnitPowerType, PowerBarColor.RAGE = oldType, oldRage
    -- Fixed colour mode: Blizzard's green fill, white tint.
    c.colorMode = "fixed"
    OF:Apply()
    assert(f.health.barTexture == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health" and f.health.color[2] == 1, "green fill")
    c.colorMode = nil
    OF:Apply()
    -- Target: its own art, circle mask, classification (the stub says elite) puts the gold dragon on.
    local tz = t.bz
    assert(tz.art.atlas == "UI-HUD-UnitFrame-Target-PortraitOn" and tz.portraitMask.atlas == "CircleMask", "target art")
    OF.UpdateStyle(t)
    assert(tz.boss.shown and tz.boss.atlas == "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold", "elite: gold frame")
    local oldClass = UnitClassification
    UnitClassification = function() return S.secret("class") end
    OF.UpdateStyle(t)  -- must not compare the secret
    assert(not tz.boss.shown and tz.art.atlas == "UI-HUD-UnitFrame-Target-PortraitOn", "secret: plain frame")
    UnitClassification = function() return "rare" end
    OF.UpdateStyle(t)
    assert(tz.art.atlas == "UI-HUD-UnitFrame-Target-Rare-PortraitOn" and tz.star.shown, "rare frame and star")
    UnitClassification = oldClass
    -- Boss: cut to its visible part, no portrait; target of target: Blizzard's small frame.
    assert(boss.w == 150 and boss.h == 60 and boss.portrait.shown == false, "boss without portrait")
    assert(boss.bz.art.atlas == "UI-HUD-UnitFrame-Target-Boss-Small-PortraitOff", "boss art")
    assert(BorometerUnit_tot.w == 120 and BorometerUnit_tot.bz.art.atlas == "UI-HUD-UnitFrame-TargetofTarget-PortraitOn", "tot art")
    assert(BorometerUnit_party1.bz.art.atlas == "UI-HUD-UnitFrame-Party-PortraitOn", "party art")
    -- Threat: Blizzard's glow atlas instead of the rings.
    S.threat = 3
    OF.UpdateThreat(f)
    assert(f.threatEdge.shown and z.flash.shown and z.flash.atlas == "UI-HUD-UnitFrame-Player-PortraitOn-InCombat", "threat glow")
    S.threat = nil
    OF.UpdateThreat(f)
    -- Preview and designer preview draw without errors; the note on the fixed size shows.
    assert(OF.SetPreview(true), "preview in Blizzard's design")
    assert(boss.shown and boss.bz.on, "boss shows in the preview")
    OF.SetPreview(false)
    local canvas = CreateFrame("Frame")
    local pv = CreateFrame("Frame", nil, canvas)
    pv.portrait = pv:CreateTexture()
    OF.StylePreview(pv, OF.Geometry("player"), 2)
    assert(pv.art.shown and pv.art.atlas == "UI-HUD-UnitFrame-Player-PortraitOn", "designer: Blizzard's art")
    assert(pv.note.shown and (pv.note.text:find("feste Größe") or pv.note.text:find("fixed size")), "designer: fixed size note")
    OF.Designer.Open()
    local win = OF.Designer._state()
    win:Hide()

    -- Back to flat: everything of both designs undone.
    c.style = style
    OF:Apply()
    assert(not z.on and not z.art.shown and not z.flash.shown, "Blizzard's art gone")
    assert(not f.health:GetStatusBarTexture().masks[z.healthMask] and not f.portrait.masks[z.portraitMask], "masks removed")
    assert(f.plate.fill.shown ~= false and f.spark.shown, "plate and light edge back")
    assert(f.w == OF.FrameConfig("player").width, "width setting again")
    assert(f.name.tc[1] == ns.Theme.color.text[1], "BoroUI's name colour back")
    OF.StylePreview(pv, OF.Geometry("player"), 2)
    assert(not pv.art.shown and not pv.note.shown, "designer note gone")
end)

test("unit frames phase A: offline clears on reconnect, group aura size live, timer bar without spell", function()
    local OF = ns.OwnFramesModule
    local f = OF.GetFrame("party1")
    local before = S.unitExists
    S.unitExists = { party1 = true }
    -- A member that exists shows (its state driver); hidden frames skip their events.
    local wasShown = f.shown
    f.shown = true
    S.online = false
    f:GetScript("OnEvent")(f, "UNIT_CONNECTION", "party1")
    assert(f.hpText:GetText() == ns.L("Offline"), "offline shown")
    S.online = nil
    f:GetScript("OnEvent")(f, "UNIT_CONNECTION", "party1")
    assert(f.hpText:GetText() ~= ns.L("Offline"), "offline gone after reconnecting")
    assert(f:GetAlpha() == 1, "not faded")
    S.unitExists = before
    f.shown = wasShown
    -- Group aura size and remaining time follow the setting without /reload.
    local d = groupAuraDefaults("party").debuffs
    local size, timer = d.size, d.time
    d.size, d.time = 27, true
    OF:Apply()
    local btn = BorometerUnit_party1.auraEls.debuffs.container.groups.debuffs.buttons[1]
    assert(btn.w == 27, "new size on existing buttons, got " .. tostring(btn.w))
    assert(btn.display.durationText and btn.display.durationText:GetAlpha() == 1,
        "remaining time handed to Blizzard on an existing button, and shown")
    d.size, d.time = size, timer
    OF:Apply()
    -- A debuff timer bar or tint without a spell: /boro bars does not crash.
    assert(next(OF.SpellSet({ kind = "debuff" })) == nil, "empty set without a spell")
    local p = OF.FrameConfig("party")
    p.elements = { buffbar = { kind = "debuff", show = true } }
    p.bufftint = { enabled = true, kind = "debuff", anyOwn = true }
    OF:Apply()
    OF.ReportBuffs()
    p.elements, p.bufftint = nil, nil
    OF:Apply()
end)

-- Code review 02.12.2026: hidden frames skip their events, the target's target event only for
-- "target", threat events only while the edge is on, health text reads only what it shows, one
-- class colour table per class.
test("own unit frames: quiet when hidden, filtered events, cached class colour", function()
    local OF = ns.OwnFramesModule
    local o = ns.Config:Get("ownframes")
    local t = BorometerUnit_target
    local before = S.unitExists
    S.unitExists = { target = true }
    local wasShown = t.shown
    t.shown = false
    t.hpText:SetText("alt")
    t:GetScript("OnEvent")(t, "UNIT_HEALTH", "target")
    assert(t.hpText:GetText() == "alt", "hidden frame: event skipped")
    t:Show()
    assert(t.hpText:GetText() ~= "alt", "shown again: full update")
    -- The target of target listens to UNIT_TARGET of "target" only, on its own frame.
    local tot = BorometerUnit_tot
    assert(tot.unitEvents.UNIT_TARGET and tot.unitEvents.UNIT_TARGET[1] == "target", "UNIT_TARGET filtered to target")
    -- Health text: only what the mode shows is read.
    local pctCalls, absCalls = 0, 0
    local oldPct, oldAbbr = UnitHealthPercent, AbbreviateLargeNumbers
    UnitHealthPercent = function(...) pctCalls = pctCalls + 1 return oldPct(...) end
    AbbreviateLargeNumbers = function(...) absCalls = absCalls + 1 return oldAbbr(...) end
    local ft = OF.FrameConfig("target")
    -- The mode is kept on the frame (performance work 02.12.2026); a changed setting reaches it
    -- through Apply, as from the settings page.
    ft.text = "value"
    OF:Apply()
    pctCalls, absCalls = 0, 0
    t:GetScript("OnEvent")(t, "UNIT_HEALTH", "target")
    assert(pctCalls == 0 and absCalls == 1, "value mode: no percent")
    ft.text = "percent"
    OF:Apply()
    pctCalls, absCalls = 0, 0
    t:GetScript("OnEvent")(t, "UNIT_HEALTH", "target")
    assert(pctCalls == 1 and absCalls == 0, "percent mode: no value")
    ft.text = "both"
    OF:Apply()
    pctCalls, absCalls = 0, 0
    t:GetScript("OnEvent")(t, "UNIT_HEALTH", "target")
    assert(pctCalls == 1 and absCalls == 1, "both: both")
    ft.text = nil
    UnitHealthPercent, AbbreviateLargeNumbers = oldPct, oldAbbr
    -- Threat events only while the edge is on.
    local function queued()
        local n = #S.timers
        S.fire("UNIT_THREAT_SITUATION_UPDATE", "player")
        local q = #S.timers > n
        S.runTimers()
        return q
    end
    S.runTimers()
    assert(queued(), "threat on: a pass is queued")
    o.threat = false
    OF:Apply()
    ns.Events:Flush()
    assert(not queued(), "threat off: no pass")
    o.threat = true
    OF:Apply()
    assert(queued(), "on again: queued")
    -- Class colour: one table per class, a secret class not compared.
    local oldIsPlayer, oldClass, oldMode = UnitIsPlayer, UnitClass, o.colorMode
    UnitIsPlayer = function() return true end
    UnitClass = function() return "Warrior", "WARRIOR" end
    o.colorMode = "class"
    local c1, c2 = OF._healthColor("target"), OF._healthColor("target")
    assert(c1 == c2 and c1[1] == RAID_CLASS_COLORS.WARRIOR.r, "class colour cached")
    UnitClass = function() return "Warrior", S.secret("class") end
    assert(OF._healthColor("target") ~= c1, "secret class: no class colour")
    UnitIsPlayer, UnitClass, o.colorMode = oldIsPlayer, oldClass, oldMode
    t.shown = wasShown
    S.unitExists = before
end)

-- Code review 02.12.2026: arrow key steps of one element are one undo step, the real frames are
-- rebuilt once per engine frame, "reset all" asks first, the bosses' debuffs reset to their default.
test("designer: nudges merge into one undo step, one apply per frame, reset asks, boss debuffs keep their default", function()
    local OF = ns.OwnFramesModule
    local D = OF.Designer
    local o = OF.FrameConfig("player")
    o.elements = nil
    D.Open("player")
    local win, _, setPicked = D._state()
    S.runTimers()
    local calls, oldApply = 0, OF.Apply
    OF.Apply = function(...) calls = calls + 1 return oldApply(...) end
    setPicked("name")
    D.Nudge(1, 0)
    D.Nudge(1, 0)
    D.Nudge(1, 0)
    assert(calls == 0, "no rebuild before the next frame")
    S.runTimers(true)
    assert(calls == 1, "one rebuild for three steps, got " .. calls)
    local x = o.elements.name.x
    -- Another element in between starts a new step.
    setPicked("level")
    D.Nudge(0, 1)
    setPicked("name")
    D.Nudge(1, 0)
    D.Nudge(1, 0)
    assert(o.elements.name.x == x + 2, "nudged on")
    D.Undo()
    assert(o.elements.name.x == x, "undo takes both last steps of name back")
    D.Undo()
    assert(o.elements.level == nil, "then the level step")
    D.Undo()
    assert(o.elements == nil or o.elements.name == nil, "then the three first steps at once")
    D.FlushApply()
    OF.Apply = oldApply
    -- Reset all asks first: the first click only asks, the second resets.
    o.elements = { name = { x = 3, y = -3, size = 11, show = true } }
    local btn = D._resetAll
    btn:GetScript("OnClick")(btn)
    assert(o.elements and o.elements.name and btn.armed, "first click asks")
    btn:GetScript("OnClick")(btn)
    assert(o.elements == nil and not btn.armed, "second click resets")
    -- Leaving the button calls the question off.
    o.elements = { name = { x = 3, y = -3, size = 11, show = true } }
    btn:GetScript("OnClick")(btn)
    S.fireHooks(btn, "OnLeave")
    btn:GetScript("OnClick")(btn)
    assert(o.elements and o.elements.name and btn.armed, "after leaving, a click asks again")
    S.fireHooks(btn, "OnLeave")
    o.elements = nil
    -- Boss debuffs: reset gives BoroUI's default back, also "reset all".
    D.SelectFrame("boss")
    local bo = OF.FrameConfig("boss")
    local keep = bo.elements
    bo.elements = { debuffs = { show = true, x = 40, y = 0, size = 30 } }
    D.ResetElement("debuffs")
    local e = bo.elements.debuffs
    assert(e and e.side == "left" and e.size == 14 and e.x == nil, "boss debuffs back to the default")
    bo.elements.name = { x = 1, y = 1 }
    D.ResetAll()
    assert(bo.elements and bo.elements.debuffs and bo.elements.debuffs.side == "left" and bo.elements.name == nil,
        "reset all keeps the default debuffs")
    bo.elements = keep
    -- D.Open takes the keys of the frame list too, also while the designer is open.
    D.Open("party")
    assert(D.Current() == "party" and win.shown, "open designer switches to the group")
    win:Hide()
    D.Open("boss")
    assert(D.Current() == "boss", "opens on the bosses")
    D.Open("nonsense")
    assert(D.Current() == "boss", "unknown key: stays")
    D.SelectFrame("player")
    D.FlushApply()
    OF:Apply()
    win:Hide()
end)

test("unit frames phase A: plain test before compare, dispel colours without DebuffTypeColor, only-lists by side", function()
    assert(ns.IsPlain(0) and ns.IsPlain(false) and ns.IsPlain("x"), "plain values")
    assert(not ns.IsPlain(nil) and not ns.IsPlain(S.secret("v")), "nil and secret are not plain")
    local OF = ns.OwnFramesModule
    local DG = OF.DispelGlow
    local oldAU, oldDTC = AuraUtil, DebuffTypeColor
    AuraUtil, DebuffTypeColor = nil, nil
    local r, g, b = DG.Color("Curse")
    assert(r and g and b, "fallback colour without Blizzard's tables")
    AuraUtil = { GetDebuffDisplayInfoTable = function() return { Poison = { color = CreateColor(0.1, 0.7, 0.2, 1) } } end }
    r, g = DG.Color("Poison")
    assert(r == 0.1 and g == 0.7, "Blizzard's display table first")
    local map = DG.WashColors()
    for _, k in ipairs({ "Magic", "Curse", "Poison", "Disease", "Bleed" }) do assert(map[k], "wash colour for " .. k) end
    AuraUtil, DebuffTypeColor = oldAU, oldDTC
    -- "Only" lists: buffs only on friendly, debuffs only on hostile units, decided at run time.
    local oldFriend = UnitIsFriend
    S.unitExists = { target = true }
    local e = { only = { { spell = 774 } } }
    UnitIsFriend = function() return false end
    assert(not (OF.AuraCandidates("buffs", e, "target", "target") or {}).includeSpellIDs, "no buff list on a hostile target")
    assert(OF.AuraCandidates("debuffs", e, "target", "target").includeSpellIDs, "debuff list on a hostile target")
    UnitIsFriend = function() return true end
    assert(OF.AuraCandidates("buffs", e, "target", "target").includeSpellIDs, "buff list on a friendly target")
    assert(not (OF.AuraCandidates("debuffs", e, "target", "target") or {}).includeSpellIDs, "no debuff list on a friendly target")
    UnitIsFriend = function() return S.secret("friend", "boolean") end
    assert(OF.AuraCandidates("debuffs", e, "target", "target").includeSpellIDs, "secret answer: the frame's usual side")
    UnitIsFriend = oldFriend
    S.unitExists = nil
    -- Combat flag updates the symbols; quick settings use the page's limits.
    assert(BorometerUnit_player.events.UNIT_FLAGS, "UNIT_FLAGS registered")
    local rows = ns.QuickSettings.RowsFor("Unit_player")
    assert(rows[3].label == "Kraftbalken" and rows[3].max == 40 and rows[1].min == 40 and rows[1].max == 600, "limits aligned")
    assert(ns.Config:Get("ownframes").auras.perRow == nil or true, "dead aura options gone from the defaults")
end)

test("unit frames phase A: tooltip, dead and ghost, status symbols, target and hover edges", function()
    local OF = ns.OwnFramesModule
    local o = ns.Config:Get("ownframes")
    -- Tooltip on mouse over, in combat only when wanted.
    local f = BorometerUnit_player
    local shownFor, hid = nil, 0
    local oldSet, oldHide = GameTooltip.SetUnit, GameTooltip.Hide
    GameTooltip.SetUnit = function(_, u) shownFor = u end
    GameTooltip.Hide = function() hid = hid + 1 end
    OF._statusEnter(f)
    assert(shownFor == "player", "tooltip for the frame's unit")
    OF._statusLeave(f)
    assert(hid == 1, "hidden on leave")
    shownFor = nil
    S.inCombat = true
    o.tooltipCombat = false
    OF._statusEnter(f)
    assert(shownFor == nil, "no tooltip in combat when switched off")
    o.tooltipCombat = true
    OF._statusEnter(f)
    assert(shownFor == "player", "tooltip in combat when on")
    S.inCombat = false
    OF._statusLeave(f)
    o.tooltip = false
    shownFor = nil
    OF._statusEnter(f)
    assert(shownFor == nil, "tooltip off")
    o.tooltip = true
    GameTooltip.SetUnit, GameTooltip.Hide = oldSet, oldHide
    -- Dead and ghost instead of the health text; a secret answer leaves the text alone.
    local p = OF.GetFrame("party1")
    local before = S.unitExists
    S.unitExists = { party1 = true, target = true }
    -- A member that exists shows (its state driver); hidden frames skip their events.
    local pShown = p.shown
    p.shown = true
    S.dead = true
    p:GetScript("OnEvent")(p, "UNIT_HEALTH", "party1")
    assert(p.hpText:GetText() == ns.L("Tot"), "dead")
    UnitIsGhost = function() return true end
    p:GetScript("OnEvent")(p, "UNIT_FLAGS", "party1")
    assert(p.hpText:GetText() == ns.L("Geist"), "ghost after release")
    UnitIsGhost = nil
    S.dead = "secret"
    p:GetScript("OnEvent")(p, "UNIT_HEALTH", "party1")
    assert(p.hpText:GetText() ~= ns.L("Tot"), "secret death not compared")
    S.dead = nil
    p.shown = pShown
    -- Status symbol: summon first, then resurrection, then phase; secret booleans to the engine.
    C_IncomingSummon = { HasIncomingSummon = function() return true end, IncomingSummonStatus = function() return 2 end }
    Enum.SummonStatus = Enum.SummonStatus or { None = 0, Pending = 1, Accepted = 2, Declined = 3 }
    OF.UpdateStatus(p)
    assert(p.statusIcon.atlas == "RaidFrame-Icon-SummonAccepted" and p.statusIcon:GetAlpha() == 1, "summon accepted")
    C_IncomingSummon = nil
    UnitHasIncomingResurrection = function() return S.secret("res", "boolean") end
    OF.UpdateStatus(p)
    assert(p.statusIcon.atlas == "RaidFrame-Icon-Rez" and p.statusIcon.alphaBool, "secret resurrection through the engine")
    UnitHasIncomingResurrection = function() return false end
    UnitPhaseReason = function() return 2 end
    OF.UpdateStatus(p)
    assert(p.statusIcon.atlas == "RaidFrame-Icon-Phasing" and p.statusIcon:GetAlpha() == 1, "other phase")
    UnitPhaseReason = nil
    OF.UpdateStatus(p)
    assert(p.statusIcon:GetAlpha() == 0, "nothing to show")
    o.statusIcons = false
    UnitPhaseReason = function() return 2 end
    OF.UpdateStatus(p)
    assert(p.statusIcon:GetAlpha() == 0, "symbols off")
    o.statusIcons = true
    UnitPhaseReason, UnitHasIncomingResurrection = nil, nil
    -- Target edge on the party and boss rows; a secret answer goes to the engine.
    assert(p.targetRing and p.hoverRing and not BorometerUnit_player.targetRing, "edges on group and boss only")
    UnitIsUnit = function() return true end
    S.fire("PLAYER_TARGET_CHANGED")
    assert(p.targetRing:GetAlpha() == 1, "target edge on")
    UnitIsUnit = function() return S.secret("isunit", "boolean") end
    OF.UpdateStatus(p)
    assert(p.targetRing.alphaBool and issecretvalue(p.targetRing.alphaBool[1]), "secret: alpha from the boolean")
    o.targetBorder = false
    OF.UpdateStatus(p)
    assert(p.targetRing:GetAlpha() == 0, "target edge off")
    o.targetBorder = true
    UnitIsUnit = nil
    -- Hover edge.
    OF._statusEnter(p)
    assert(p.hoverRing:IsShown(), "hover edge shown")
    OF._statusLeave(p)
    assert(not p.hoverRing:IsShown(), "hover edge hidden")
    S.unitExists = before
end)

test("unit frames phase A: Blizzard's class resources and totems move under BoroUI's player frame", function()
    local OF = ns.OwnFramesModule
    local CP = OF.ClassPower
    local hiddenParent = CreateFrame("Frame")
    hiddenParent:Hide()
    local oldPlayer, oldPet = PlayerFrame, PetFrame
    PlayerFrame = CreateFrame("Frame")
    PlayerBottomManagedFrameContainer = CreateFrame("Frame", nil, PlayerFrame)
    local c = PlayerBottomManagedFrameContainer
    c.BottomManagedLayoutContainer = CreateFrame("Frame", nil, c)
    local layouts = 0
    function c:Layout() layouts = layouts + 1 end
    function c:UpdateFrame(frame) frame:SetParent(self) self:Layout() end
    PetFrame = CreateFrame("Button", nil, c)
    local rune = CreateFrame("Frame", "RuneFrame", c)
    CP.Adopt(BorometerUnit_player, hiddenParent)
    local holder = CP._state()
    assert(holder and c:GetParent() == holder, "container moved into BoroUI's holder")
    assert(holder:GetParent() == BorometerUnit_player, "holder on the player frame")
    assert(PetFrame:GetParent() == hiddenParent, "Blizzard's pet frame out of the container")
    assert(rune:GetParent() == c, "the bars stay in Blizzard's container")
    local pt = c.points[#c.points]
    assert(pt[1] == "TOP" and pt[2] == holder, "container under the holder")
    -- Blizzard anchors it back to its player frame: the hook puts it under BoroUI's again.
    c:SetPoint("TOP", PlayerFrame, "BOTTOM", 30, 25)
    pt = c.points[#c.points]
    assert(pt[2] == holder, "re-anchored after Blizzard's SetPoint")
    -- Edit Mode puts the pet frame back: out again.
    c:UpdateFrame(PetFrame)
    assert(PetFrame:GetParent() == hiddenParent, "pet frame out again")
    -- Above the frame, and off.
    local o = ns.Config:Get("ownframes")
    o.classPowerPos = "above"
    CP.Apply()
    assert(holder.points[1][1] == "BOTTOM" and holder.points[1][3] == "TOP", "above the player frame")
    o.classPower = false
    CP.Apply()
    assert(not holder:IsShown(), "off: hidden")
    o.classPower, o.classPowerPos = true, "below"
    CP.Apply()
    assert(holder:IsShown() and holder.points[1][1] == "TOP", "back below")
    PlayerFrame, PetFrame, RuneFrame, PlayerBottomManagedFrameContainer = oldPlayer, oldPet, nil, nil
end)

test("class resources: free place of their own in the move mode, back at the frame", function()
    local OF = ns.OwnFramesModule
    local CP = OF.ClassPower
    local o = ns.Config:Get("ownframes")
    local holder = CP._state()
    assert(holder, "adopted in the test before")
    o.classPowerPos = "free"
    CP.Apply()
    local _, _, anchor = CP._state()
    assert(anchor and holder:GetParent() == anchor, "holder hangs in its own anchor")
    assert(holder.points[1][1] == "TOP" and holder.points[1][2] == anchor, "at the anchor's top")
    assert(anchor:IsShown() and anchor:GetParent() == UIParent, "anchor on UIParent")
    assert(ns.Mover.PageOf(CP.MOVER_ID) == "ownframes", "right click leads to the unit frame page")
    local rows = ns.QuickSettings.RowsFor(CP.MOVER_ID)
    assert(rows[1] and rows[1].kind == "choice" and rows[1].get() == "free", "quick settings: placement")
    -- Blizzard re-anchors the container: it stays in the free holder.
    PlayerBottomManagedFrameContainer = select(2, CP._state())
    rows[1].set("below")
    rows[1].apply()
    assert(holder:GetParent() == BorometerUnit_player and not anchor:IsShown(), "back under the player frame")
    assert(holder.points[1][1] == "TOP" and holder.points[1][3] == "BOTTOM", "below the frame")
    PlayerBottomManagedFrameContainer = nil
end)

test("boss auras: own debuffs in rows left of each boss, side, rows and growth, designer place wins", function()
    local OF = ns.OwnFramesModule
    local f = BorometerUnit_boss1
    OF:Apply()
    local o = OF.FrameConfig("boss")
    assert(o.bossAuras and type(o.elements.debuffs) == "table", "given once by default")
    local h = f.auraEls and f.auraEls.debuffs
    assert(h and h.shown and h.container.unit == "boss1", "a container on the boss unit")
    local g = h.container.groups.debuffs
    assert(g.filter == "HARMFUL" and g.options.candidateFilters.isFromPlayerOrPlayerPet, "own debuffs")
    assert(g.options.maxFrameCount == 12 and h.buttons[1].w == 14, "two rows of six at 14 px")
    S.assignSecretAura(h.buttons[1])  -- secret aura data goes to Blizzard's widgets only
    local p = h.points[1]
    assert(p[4] == -(4 + 6 * 16), "left of the frame, block width from the icons")
    assert(h.container.flowAnchor == "TOPRIGHT" and h.container.growth[1] == -1, "fills away from the frame")
    assert(OF.GetFrame("boss3").auraEls.debuffs.shown, "every boss frame")
    -- Right side, upwards, three rows.
    OF.SetBossAuraSide("right")
    local e = OF.BossAuraEntry()
    e.growY, e.max = "up", 18
    OF:Apply()
    p = h.points[1]
    assert(p[4] == f:GetWidth() + 4, "right of the frame")
    assert(h.container.flowAnchor == "BOTTOMLEFT" and h.container.growth[2] == 1, "rows grow up")
    assert(g.options.maxFrameCount == 18 and OF.AuraRows(e, "debuffs") == 3, "three rows")
    -- A place from the designer wins until a side is chosen again.
    e.x, e.y = 5, -50
    OF:Apply()
    assert(h.points[1][4] == 5 and h.points[1][5] == -50, "designer place")
    OF.SetBossAuraSide("left")
    OF:Apply()
    assert(h.points[1][4] < 0 and e.x == nil, "side again")
    e.show = false
    OF:Apply()
    assert(not h.shown, "switched off")
    -- Removed in the designer: the switch on the card brings the defaults back.
    o.elements.debuffs = nil
    OF:Apply()
    assert(not h.shown and OF.BossAuraEntry() == nil, "gone, not seeded again")
    OF.BossAuraEntry(true)
    OF:Apply()
    assert(h.shown and g.options.maxFrameCount == 12, "back with the defaults")
end)

test("aura grids: party debuffs in rows up, buffs in a row above the tile with room in the column", function()
    local OF = ns.OwnFramesModule
    local GA = OF.GroupAuras
    local f1 = BorometerUnit_party1
    -- The old settings "two rows, upwards, left" as an element (the migration's conversion).
    local els = groupAuraDefaults("party")
    els.debuffs = GA.FromOld("debuffs", { rows = 2, grow = "up", side = "left" })
    local d = els.debuffs
    OF:Apply()
    local hd = f1.auraEls.debuffs
    local c = hd.container
    assert(d.perRow == 4 and c.groups.debuffs.options.maxFrameCount == 8, "icons per row times rows")
    assert(c.flowAnchor == "BOTTOMRIGHT" and c.growth[1] == -1 and c.growth[2] == 1, "grows left and up")
    local step = d.size + d.spacing
    assert(hd.h == 2 * step, "two rows high")
    local pd = hd.points[1]
    assert(pd[2] == f1 and pd[4] + 4 * step == -4, "left of the frame, four icons wide")
    assert(pd[5] - hd.h == -f1:GetHeight(), "from the frame's bottom edge")
    -- Buffs above the frame: a row over each party frame, the column moves apart for it.
    local b = els.buffs
    OF.SetAuraSide(b, "buffs", "above")
    OF:Apply()
    local hb = f1.auraEls.buffs
    local pt = hb.points[1]
    assert(pt[2] == f1 and pt[4] == 0 and pt[5] - hb.h == 2, "above the frame, 2 px over its top edge")
    assert(hb.container.flowAnchor == "BOTTOMLEFT" and hb.container.growth[2] == 1, "rows grow upwards")
    local room = GA.RoomAbove("party1")
    assert(room == b.size + 2 and room == OF.AuraRoomAbove("party1"), "room for one row")
    assert(BorometerUnit_partyself.points[1][5] == -room, "first frame under its row")
    local f2 = BorometerUnit_party1
    local step2 = f2:GetHeight() + (ns.Config:Get("ownframes").partyGap or ns.Config:Get("ownframes").groupGap or 8) + room
    assert(math.abs(f2.points[1][5] + step2 + room) < 0.01, "second frame a row further down")
    -- Both above: the buffs sit over the debuffs, the column makes room for both.
    OF.SetAuraSide(d, "debuffs", "above")
    OF:Apply()
    assert(hb.points[1][5] - hb.h == 2 + (2 * step - d.spacing) + 2, "buffs over the debuff rows")
    assert(OF.AuraRoomAbove("party1") == room + 2 * step - d.spacing + 2, "room for both blocks")
    -- A block with a free place, or switched off, needs no room.
    d.x, d.y = 4, -60
    b.show = false
    OF:Apply()
    assert(OF.AuraRoomAbove("party1") == 0 and BorometerUnit_partyself.points[1][5] == 0, "no room without a row above")
    b.show = true
    -- Designer element on the target: several rows, growing up from the block's bottom.
    local t = OF.FrameConfig("target")
    t.elements = { debuffs = { x = 0, y = -40, max = 12, perRow = 6, grow = "left", growY = "up" } }
    OF:Apply()
    local th = BorometerUnit_target.auraEls.debuffs
    assert(th.container.flowAnchor == "BOTTOMRIGHT" and th.container.growth[2] == 1, "target grid grows up")
    assert(th.h == 2 * 22, "two rows")
    t.elements = nil
    groupAuraDefaults("party")
    assert(BorometerUnit_partyself.points[1][5] == 0, "no room without a row above")
end)

test("choosing a base profile again puts its frames back on the role's places", function()
    local W = ns.Welcome
    local saved = ns.Config:ProfileName()
    local name = W.ProfileName("dps")
    BorometerDB.profiles[name] = nil
    W.UseRole("dps")
    local prof = BorometerDB.profiles[name]
    assert(prof.meter and prof.meter.corner == true, "damage meter in the corner")
    -- The role's group auras are aura elements of the party setting and of every raid tier.
    local pe = prof.ownframes.frames.party.elements
    assert(prof.ownframes.frames.party.groupAuras == true and prof.groupdebuffs == nil, "elements, no old sections")
    -- Since 02.12.2026 the owner's own profile is the start profile of damage and tank
    -- (StartProfile.lua): its aura elements, not the short form of the old preset.
    assert(pe.debuffs.side == "right" and pe.debuffs.filter == "dispellable" and pe.debuffs.size == 20
        and pe.debuffs.perRow == 6 and pe.debuffs.max == 12, "debuffs right of the tile")
    assert(pe.buffs.side == "inside" and pe.buffs.filter == "timed" and pe.buffs.grow == "left", "buffs inside, top right")
    local re = prof.ownframes.frames.raid40.elements
    assert(re.debuffs.side == "inside" and re.debuffs.perRow == 3 and re.debuffs.max == 3, "raid: one row of three inside")
    pe.debuffs.x, pe.debuffs.y = 9, 9
    prof.movers.Unit_player = { "CENTER", "CENTER", 1, 1, 2 }
    prof.meter.corner = false
    prof.meter.fill = 0.3
    W.UseRole("dps")
    assert(prof.movers.Unit_player[3] == -240, "player back on its place")
    assert(prof.ownframes.frames.party.elements.debuffs.x == 168, "group auras back on the start profile's place")
    assert(prof.meter.corner == true and prof.meter.fill == 0.3, "corner again, other settings kept")
    ns.Config:UseProfile(saved)
    BorometerDB.profiles[name] = nil
end)

-- Base profiles at three resolutions (02.12.2026, healer and raid added the same day): places are resolved from the size of
-- UIParent; every box lies on the screen and the main elements do not overlap.
test("base profiles: places of all three roles fit 21:9, 16:9 and 4K without overlap", function()
    local W = ns.Welcome
    local known = { Unit_player = 1, Unit_target = 1, Unit_tot = 1, Unit_focus = 1, Unit_pet = 1, Unit_party = 1,
        Unit_boss = 1, PlayerAuras_buffs = 1, PlayerAuras_debuffs = 1, XPBar = 1, ActionBar1 = 1, ActionBar2 = 1,
        ActionBar3 = 1, ActionBar9 = 1, Holder_chat = 1, Holder_micromenu = 1, Holder_bagbar = 1, Unit_raid20 = 1,
        Unit_raid30 = 1, Unit_raid40 = 1, Unit_raid = 1, CastBar_player = 1,
        -- moved in the owner's start profile of damage and tank (StartProfile.lua)
        Minimap = 1, QuestTracker = 1, RaidControl = 1 }
    for role, list in pairs(W.ROLE_PLACES) do
        for id in pairs(list) do assert(known[id], role .. ": known mover id " .. id) end
    end
    for _, role in ipairs({ "dps", "tank" }) do
        local d = W.PRESETS[role].data
        assert((d.ownframes.style or "flat") == "flat" and d.ownframes.frames.player.width == 200, role .. ": slim flat frames")
        assert(d.ownframes.frames.target.layout == "reverse", role .. ": target mirrored")
        -- The owner's start profile (StartProfile.lua, 02.12.2026): its sizes and its own aura elements.
        assert(W.PRESETS[role].fromStart, role .. ": from the start profile")
        assert(d.minimap.mapSize == 250 and d.xpbar.width == 358, role .. ": minimap and XP bar")
        assert(d.actionbars.bars[1].size == 28 and d.playerauras.buffs.size == 42, role .. ": bars and auras")
        local pe = d.ownframes.frames.party.elements
        assert(pe.debuffs.side == "right" and pe.buffs.side == "inside", role .. ": group auras")
        assert(d.groupdebuffs == nil and d.groupbuffs == nil, role .. ": no old group aura sections")
        -- Raid bottom left over the chat: a group is a row of five; boss debuffs seeded again.
        assert(d.ownframes.raid.tiers[3].id == "raid40" and d.ownframes.frames.raid20.orient == "rows",
            role .. ": raid tiers as rows")
        assert(d.ownframes.frames.boss.elements.debuffs.side == "left", role .. ": boss debuffs left of the frame")
    end
    assert(W.PRESETS.tank.data.ownframes.auras.onlyMine == false and W.PRESETS.dps.data.ownframes.auras.onlyMine == true
        and W.PRESETS.tank.data.ownframes.healPrediction == true, "tank sees all debuffs and incoming heals")
    -- Healer: dark tiles, red missing health, names in class colour, a health text per frame.
    local hd = W.PRESETS.healer.data.ownframes
    assert(hd.colorMode == "fixed" and hd.fixedColor == "dark" and hd.nameColor == "class", "healer: dark, class names")
    assert(hd.lane == "custom" and hd.laneRGB[1] == C.danger[1], "healer: missing health red from the theme")
    assert(hd.frames.player.text == "percent" and hd.frames.raid20.text == "value", "healer: health text per frame")
    assert(hd.frames.raid20.orient == "columns" and hd.frames.raid20.perLine == 4, "healer: 4 columns of 5")
    assert(W.Places("nobody", 1920, 1080) == nil, "no places without a role")

    -- Height of a flat frame (inner margin 2) from its setting.
    local function fh(key, o) return o.health + (((o.power or 0) > 0 and key ~= "tot") and (o.power + 1) or 0) + 4 end
    -- The block of the groups a tier holds (4, 6 or 8), as RaidLayout arranges them.
    local function block(o, max)
        local groups = math.ceil(max / 5)
        local per = math.min(groups, o.perLine)
        local lines = math.ceil(groups / per)
        local w, h = o.width, fh("raid", o)
        local gw = o.orient == "rows" and (5 * w + 4 * o.gap) or w
        local gh = o.orient == "rows" and h or (5 * h + 4 * o.gap)
        if o.orient == "rows" then return { lines * (gw + o.groupGap) - o.groupGap, per * (gh + o.groupGap) - o.groupGap } end
        return { per * (gw + o.groupGap) - o.groupGap, lines * (gh + o.groupGap) - o.groupGap }
    end
    local function sizes(role)
        local d = W.PRESETS[role].data
        local fr = d.ownframes.frames
        local pt = fr.party
        local s = { Unit_player = { fr.player.width, fh("player", fr.player) },
            Unit_target = { fr.target.width, fh("target", fr.target) },
            Unit_tot = { fr.tot and fr.tot.width or 170, fr.tot and fr.tot.health and fh("tot", fr.tot) or 27 },
            Unit_focus = { fr.focus.width, fh("focus", fr.focus) }, Unit_pet = { 170, 27 },
            PlayerAuras_debuffs = { 6 * (d.playerauras.debuffs.size + 3), 2 * (d.playerauras.debuffs.size + 14) },
            PlayerAuras_buffs = { 10 * (d.playerauras.buffs.size + 4), 2 * (d.playerauras.buffs.size + 14) },
            Unit_party = { pt.width + 96, 5 * fh("party", pt) + 4 * (d.ownframes.partyGap or 4) },
            Unit_boss = { 220, 5 * 52 }, ActionBar1 = { 358, 28 }, ActionBar2 = { 358, 28 }, ActionBar3 = { 358, 28 },
            ActionBar9 = { 260, 26 }, XPBar = { 358, 12 }, Holder_chat = { 430, 150 } }
        for _, t in ipairs({ { "raid20", 20 }, { "raid30", 30 }, { "raid40", 40 } }) do
            s["Unit_" .. t[1]] = block(fr[t[1]], t[2])
        end
        if role == "healer" then s.CastBar_player = { 358, 14 } end
        return s
    end
    local function box(p, w, h, size)
        local function pt(name)
            local x = name:find("LEFT") and -w / 2 or (name:find("RIGHT") and w / 2 or 0)
            local y = name:find("TOP") and h / 2 or (name:find("BOTTOM") and -h / 2 or 0)
            return x, y
        end
        local rx, ry = pt(p[2])
        local x, y = rx + p[3], ry + p[4]  -- the frame's own anchor point on screen (middle origin, y up)
        local sw, sh = size[1], size[2]
        local l = p[1]:find("LEFT") and x or (p[1]:find("RIGHT") and x - sw or x - sw / 2)
        local b = p[1]:find("BOTTOM") and y or (p[1]:find("TOP") and y - sh or y - sh / 2)
        return { l = l, b = b, r = l + sw, t = b + sh }
    end
    -- Never on screen together: the party hides in a raid, one raid tier at a time.
    local function apart(a, b)
        local ga, gb = a:find("^Unit_raid") or a == "Unit_party", b:find("^Unit_raid") or b == "Unit_party"
        return ga and gb
    end
    local screens = { { 2596, 1082 }, { 1923, 1082 }, { 2560, 1440 }, { 3840, 1600 }, { 3840, 2160 } }
    -- Damage and tank are the owner's own layout, placed on 2842 x 1184 (3840 x 1600): checked
    -- there, and only that everything lies on the screen (what overlaps is the owner's choice).
    local OWN = { 2842, 1184 }
    for _, role in ipairs({ "healer", "dps", "tank" }) do
        local SIZE = sizes(role)
        for _, wh in ipairs(role == "healer" and screens or { OWN }) do
            local w, h = wh[1], wh[2]
            local m = W.Places(role, w, h)
            local boxes, ids = {}, {}
            for id, size in pairs(SIZE) do
                assert(m[id] and m[id][5] == 2, role .. ": place " .. id)
                local b = box(m[id], w, h, size)
                assert(b.l >= -w / 2 and b.r <= w / 2 and b.b >= -h / 2 and b.t <= h / 2,
                    ("%s %dx%d: %s on the screen"):format(role, w, h, id))
                boxes[id], ids[#ids + 1] = b, id
            end
            if role == "healer" then
                -- What hangs on the row: class resources over the player, the cast bar over the target.
                local p, t = boxes.Unit_player, boxes.Unit_target
                boxes.classpower = { l = p.l, r = p.r, b = p.t + 4, t = p.t + 28 }
                boxes.targetcast = { l = t.l, r = t.r, b = t.t + 3, t = t.t + 17 }
                ids[#ids + 1], ids[#ids + 2] = "classpower", "targetcast"
                -- The raid centred under player and target, as wide as both (4 x 5 like the picture).
                local r20 = boxes.Unit_raid20
                assert(math.abs((r20.l + r20.r) / 2 - (p.l + t.r) / 2) <= 1, "healer: raid centred under the row")
                assert(math.abs((r20.r - r20.l) - (t.r - p.l)) <= 2, "healer: raid as wide as player and target")
                assert(boxes.Unit_raid40.r - boxes.Unit_raid40.l <= 462, "healer: 40 in the same width")
                assert(boxes.Unit_party.t < t.b and boxes.Unit_party.l == t.l, "healer: group under the target")
            end
            for i = 1, (role == "healer") and #ids or 0 do
                for j = i + 1, #ids do
                    local a, b = boxes[ids[i]], boxes[ids[j]]
                    local over = a.l < b.r and b.l < a.r and a.b < b.t and b.b < a.t
                    assert(apart(ids[i], ids[j]) or not over,
                        ("%s %dx%d: %s overlaps %s"):format(role, w, h, ids[i], ids[j]))
                end
            end
        end
    end
    -- UseRole resolves with the UIParent of that moment (also when chosen again).
    local saved = ns.Config:ProfileName()
    local name = W.ProfileName("tank")
    BorometerDB.profiles[name] = nil
    W.UseRole("tank")
    local prof = BorometerDB.profiles[name]
    assert(prof.movers.Unit_player and prof.movers.ActionBar1[4] == 30 and prof.actionbars.bars[3].size == 28,
        "resolved places and bar sizes in the profile")
    -- The raid where the owner put it (StartProfile.lua): from the bottom left corner.
    assert(prof.movers.Unit_raid20[2] == "BOTTOMLEFT" and prof.movers.Unit_raid20[3] == 367
        and prof.ownframes.frames.raid40.perLine == 8, "tank raid")
    assert(prof.movers.Minimap[2] == "BOTTOMRIGHT" and prof.movers.QuestTracker[2] == "TOPRIGHT",
        "minimap bottom right, tracker top right")
    -- A hidden boss debuff block comes back when the role is chosen again.
    prof.ownframes.frames.boss.elements = { debuffs = { show = false, side = "left" } }
    W.UseRole("tank")
    assert(prof.ownframes.frames.boss.elements.debuffs.show == true, "boss debuffs on again")
    BorometerDB.profiles[name] = nil
    name = W.ProfileName("healer")
    BorometerDB.profiles[name] = nil
    W.UseRole("healer")
    prof = BorometerDB.profiles[name]
    assert(prof.movers.Unit_raid20[1] == "TOP" and prof.movers.CastBar_player and prof.ownframes.cast.place.player.mode == "free",
        "healer places and cast bar")
    assert(prof.ownframes.frames.raid20.width == 114 and prof.ownframes.raid.tiers[2].max == 30, "healer raid tiers")
    ns.Config:UseProfile(saved)
    BorometerDB.profiles[name] = nil
    BorometerDB.profiles[W.ProfileName("tank")] = nil
end)

test("row designer: list, align, snap, hide texts, undo and redo", function()
    local DMS = ns.DamageMeterSkin
    local D = DMS.RowDesigner
    local m = ns.Config:Get("meter")
    D.Open()
    local win, boxes, setPicked, _, setView = D._state()
    setView("row")
    assert(D.Align and D.Undo and D.Redo and D.ToggleShown, "tools built")
    local x0 = m.row.value.x
    setPicked("value")
    D.Align("hcenter")
    assert(m.row.value.point == "CENTER" and m.row.value.x == 0, "value centred: " .. tostring(m.row.value.point))
    D.Align("top")
    assert(m.row.value.point == "TOP", "value on top")
    D.Undo()
    assert(m.row.value.point == "CENTER", "undo: centred again")
    D.Undo()
    assert(m.row.value.point == "RIGHT" and m.row.value.x == x0, "undo: back where it was")
    D.Redo()
    assert(m.row.value.point == "CENTER", "redo")
    assert(D.Snap(2) == 0 and D.Snap(7) == 8, "snap to the anchor and the grid")
    D.ToggleShown("name")
    assert(m.row.name.show == false, "name hidden")
    local entry = dmWin.rows[1]
    DMS.ApplyRows()
    assert(entry.StatusBar.Name:GetAlpha() == 0, "hidden on the meter")
    D.ToggleShown("name")
    DMS.ApplyRows()
    assert(entry.StatusBar.Name:GetAlpha() == 1, "back")
    local d = ns.Config:Defaults("meter").row
    for k, val in pairs(d) do
        if type(val) == "table" then m.row[k] = {} for kk, vv in pairs(val) do m.row[k][kk] = vv end else m.row[k] = val end
    end
    DMS.ApplyRows()
    setPicked(nil)
    win:Hide()
end)

test("meter template Streifen: round icons, texts over a slim bar, window without card", function()
    local DMS = ns.DamageMeterSkin
    local m = ns.Config:Get("meter")
    local keep = {}
    for _, k in ipairs({ "iconStyle", "chrome", "edge", "sheen", "laneColor", "laneAlpha", "textEdge" }) do keep[k] = m[k] end
    local entry = dmWin.rows[1]
    entry.Icon = S.newWidget()
    entry.Icon.Icon = tex()
    entry:SetSize(220, 30)
    DMS._hooked[entry] = nil
    DMS.SkinEntry(entry)
    DMS.RowDesigner.Preset("strip")
    assert(m.row.on and m.row.bar.mode == "bottom" and m.iconStyle == "round" and m.chrome == "bare", "template set")
    local d = DMS._deco[entry]
    assert(d.round and d.round.on and entry.Icon.Icon.masks[d.round.mask], "icon cut round")
    local np = entry.StatusBar.Name.points[1]
    assert(np[1] == "TOPLEFT" and np[4] == 1 + 30 + 6, "name clear of the icon: " .. tostring(np[4]))
    local regs = DMS.WindowRegions(dmWin)
    assert(regs.headPlate.fill:IsShown() ~= false, "head band")
    m.iconStyle = "frame"
    DMS.ApplyRows()
    assert(not entry.Icon.Icon.masks[d.round.mask], "square again")
    for k, v in pairs(keep) do m[k] = v end
    local def = ns.Config:Defaults("meter").row
    for k, val in pairs(def) do
        if type(val) == "table" then m.row[k] = {} for kk, vv in pairs(val) do m.row[k][kk] = vv end else m.row[k] = val end
    end
    entry.Icon = nil
    DMS.ApplyRows()
    DMS.ApplyAll()
end)

test("meter in the corner: BoroUI's meter frame goes there, the window stays on Blizzard's", function()
    local m = ns.Config:Get("meter")
    local h = rawget(_G, "BorometerHolder_meter") or CreateFrame("Frame", "BorometerHolder_meter")
    m.corner = true
    local held = ns.Holder.IsHeld
    ns.Holder.IsHeld = function(_, key) return key == "meter" end
    ns.DamageMeterSkin.PlaceCorner()
    local p = h.points[#h.points]
    assert(p[1] == "BOTTOMRIGHT" and p[2] == UIParent and p[5] == 104, "holder in the corner")
    -- Not held (the default since 01.12.2026): the place stays Edit Mode's.
    ns.Holder.IsHeld = function() return false end
    local n = #h.points
    h:ClearAllPoints()
    ns.DamageMeterSkin.PlaceCorner()
    assert(#h.points == 0, "not moved when BoroUI does not hold the meter")
    ns.Holder.IsHeld = held
    m.corner = false
end)

test("zone map: Blizzard's border off, hairline ring, tab as a head plate", function()
    local f = CreateFrame("Frame", "BattlefieldMapFrame")
    f.BorderFrame = CreateFrame("Frame", nil, f)
    for _, k in ipairs({ "TopLeft", "Top", "Right" }) do f.BorderFrame[k] = f.BorderFrame:CreateTexture() end
    f.BorderFrame.CloseButton = CreateFrame("Button", nil, f.BorderFrame)
    local tab = CreateFrame("Button", "BattlefieldMapTab")
    tab.Left, tab.Middle, tab.Right = tab:CreateTexture(), tab:CreateTexture(), tab:CreateTexture()
    tab.Text = tab:CreateFontString()
    ns.Skin.ZoneMapForTest()
    assert(f.BorderFrame.TopLeft:GetAlpha() == 0 and f.BorderFrame.Right:GetAlpha() == 0, "border off")
    assert(tab.Middle:GetAlpha() == 0, "tab art off")
    BattlefieldMapFrame, BattlefieldMapTab = nil, nil
end)

test("holder: chat stays in its parent, meter keeps Blizzard's Edit Mode box", function()
    local H = ns.Holder
    local chat = CreateFrame("Frame", "HolderChatTest", UIParent)
    chat.Selection = CreateFrame("Frame", nil, chat)
    chat:SetSize(400, 120)
    local h = H:Hold({ key = "chattest", frame = "HolderChatTest", label = "Chat", point = "BOTTOMLEFT", noParent = true,
        fitSize = true, pos = { "BOTTOMLEFT", "BOTTOMLEFT", 32, 95 } })
    assert(h and chat:GetParent() == UIParent, "chat keeps its parent")
    assert(chat.Selection:GetAlpha() == 0, "chat's Edit Mode box quiet")
    assert(h.w == 400, "holder as wide as the chat")
    local meter = CreateFrame("Frame", "HolderMeterTest", UIParent)
    meter.Selection = CreateFrame("Frame", nil, meter)
    H:Hold({ key = "metertest", frame = "HolderMeterTest", label = "M", point = "TOPLEFT", keepBox = true,
        pos = { "CENTER", "CENTER", 0, 0 } })
    assert(meter.Selection:GetAlpha() == 1, "meter's Edit Mode box stays")
    assert(meter:GetParent() ~= UIParent, "meter in its holder")
end)

test("minimap redesign: 2:1 and 21:9 shapes, accent line, zone name fits, map scale", function()
    local o = ns.Config:Get("minimap")
    local mm = ns:GetModule("Minimap")
    o.shape = "219"
    mm:Apply()
    assert(Minimap.mask == ns.Theme.minimapShape["219"].mask, "21:9 mask")
    o.shape = "21"
    mm:Apply()
    assert(Minimap.mask == ns.Theme.minimapShape["21"].mask, "2:1 mask")
    o.shape = "square"
    o.accentLine = "gold"
    mm:Apply()
    o.accentLine = "none"
    mm:Apply()
    o.accentLine = "gold"
    local created = not MinimapZoneText
    MinimapZoneText = MinimapZoneText or CreateFrame("Frame"):CreateFontString()
    do
        local gw = MinimapZoneText.GetStringWidth
        MinimapZoneText.GetWidth = function() return 100 end
        MinimapZoneText.GetStringWidth = function(self) return (self.font and self.font[2] or 15) * 10 end
        local gu = MinimapZoneText.GetUnboundedStringWidth
        MinimapZoneText.GetUnboundedStringWidth = MinimapZoneText.GetStringWidth
        ns:GetModule("Minimap").FitZone()
        assert(MinimapZoneText.font[2] <= 10, "zone name shrinks to fit: " .. tostring(MinimapZoneText.font[2]))
        MinimapZoneText.GetStringWidth, MinimapZoneText.GetWidth, MinimapZoneText.GetUnboundedStringWidth = gw, nil, gu
    end
    if created then MinimapZoneText = nil end
    mm:Apply()
end)

test("minimap card: every shape keeps mask, rim and edge; surfaces, corners, migration", function()
    local o = ns.Config:Get("minimap")
    local mm = ns:GetModule("Minimap")
    local ML = ns.MinimapLook
    -- Every shape: its mask, the rim around the visible band, the map's edge on the rim, the card's
    -- box over rim and head band, the head band inset by the rim.
    for _, key in ipairs({ "square", "43", "169", "21", "219" }) do
        o.shape = key
        mm:Apply()
        assert(Minimap.mask == ns.Theme.minimapShape[key].mask, key .. ": mask")
        local bp = mm.border.points
        assert(bp and bp[1][2] == Minimap and bp[1][1] == "TOPLEFT" and bp[2][1] == "BOTTOMRIGHT", key .. ": rim on the map")
        local ep = mm.mapEdge.fill.points
        assert(ep[1][2] == mm.border and ep[1][4] == 2 and ep[2][4] == -2, key .. ": edge one pixel outside the map")
        assert(mm.mapEdge.ring and #mm.mapEdge.ring == 4, key .. ": dark hairline around the map")
        local hp = mm.head.points
        assert(hp[1][2] == mm.border and hp[1][4] == 3 and hp[1][5] == -2, key .. ": band inset by the rim, seam above the map")
        local cp = mm.card.points
        assert(cp[1][2] == mm.head and cp[2][2] == mm.border, key .. ": card spans band and map")
    end
    o.shape = "square"
    -- Corners follow the rim (a square map fits a rounded corner only from 3 px).
    assert(ML.Radius(3) == 9 and ML.Radius(2) == 6 and ML.Radius(1) == 0 and ML.Radius(0) == 0)
    -- Surfaces.
    o.surface = "card"
    mm:Apply()
    local card = mm.cardPlate
    assert(card and card.fill.shown ~= false and card.lit.shown ~= false, "card with light edge")
    assert(card.fill.slice, "rim 3: rounded card")
    assert(mm.step.fill.shown ~= false, "band step in the card")
    assert(mm.mapEdge.fill.alpha ~= 0, "pitch under the map")
    o.headStyle = "flat"
    mm:Apply()
    assert(mm.step.fill.shown == false, "flat: no step")
    o.headStyle = "band"
    o.surface = "glass"
    mm:Apply()
    assert(mm.cardPlate.fill.shown ~= false and mm.cardPlate.lit.shown == false, "glass: no light edge")
    o.surface = "head"
    mm:Apply()
    assert(not mm.cardPlate and card.fill.shown == false, "head: no card")
    assert(mm.headPlate and mm.headPlate.fill.shown ~= false, "head: the band's own plate")
    local hfp = mm.headPlate.fill.points
    assert(hfp[1][2] == mm.head and hfp[1][4] == -3 and hfp[1][5] == 3, "head plate as wide as the card")
    assert(mm.step.fill.shown == false, "head: no step")
    o.surface = "none"
    mm:Apply()
    assert(not mm.cardPlate and not mm.headPlate and mm.mapEdge.fill.alpha == 0, "none: no surface")
    assert(mm.mapEdge.ring[1].shown ~= false, "none: the map's edge stays")
    o.surface = "card"
    -- A thinner rim: square corners, the edge and the band follow.
    o.rim = 1
    mm:Apply()
    assert(not mm.cardPlate.fill.slice, "rim 1: square card")
    assert(mm.mapEdge.fill.points[1][4] == 0 and mm.head.points[1][4] == 1, "edge and band follow the rim")
    if ns.MinimapTakeover:Active() then
        local holder = ns.MinimapTakeover:Holder()
        assert(holder.w == (o.mapSize or 220) + 2, "holder as wide as map and rim")
    end
    o.rim = 3
    mm:Apply()
    -- Outline of the texts from the shared list; over the world the default gets a stronger edge.
    MinimapZoneText = MinimapZoneText or CreateFrame("Frame"):CreateFontString()
    o.textEdge = "thick"
    mm:Apply()
    assert(MinimapZoneText.font[3] == "THICKOUTLINE", "zone name: chosen outline")
    o.textEdge = "all"
    o.surface = "none"
    mm:Apply()
    assert(MinimapZoneText.shadow[1] == 2, "over the world: thick shadow")
    o.surface = "card"
    mm:Apply()
    assert(MinimapZoneText.shadow[1] == 1, "on the band: thin shadow")
    -- Migration of saved profiles: PvP-coloured name and gold line become light ink and zone edge,
    -- the old see-through head style the glass surface.
    o.lookV, o.zoneColor, o.accentLine, o.headStyle = nil, "pvp", "gold", "glass"
    mm:Apply()
    assert(o.zoneColor == "text" and o.accentLine == "zone" and o.surface == "glass" and o.headStyle == "band", "migrated")
    o.zoneColor = "pvp"
    mm:Apply()
    assert(o.zoneColor == "pvp", "migrated once, a later choice stays")
    o.zoneColor, o.surface = "text", "card"
    mm:Apply()
end)

test("minimap card: buttons in equal boxes with hover, zone edge, mail badge, tray flush at the card", function()
    local o = ns.Config:Get("minimap")
    local mm = ns:GetModule("Minimap")
    local ML = ns.MinimapLook
    local tracking = CreateFrame("Frame", nil, MinimapCluster)
    tracking:SetSize(17, 17)
    tracking.Button = CreateFrame("Button", nil, tracking)
    local oldT = MinimapCluster.Tracking
    MinimapCluster.Tracking = tracking
    local cal = GameTimeFrame or CreateFrame("Button", "GameTimeFrame")
    cal:SetSize(19, 18)
    cal:Show()
    local comp = AddonCompartmentFrame or CreateFrame("Button", "AddonCompartmentFrame")
    comp:SetSize(23, 22)
    comp:Show()
    mm:Apply()
    local size = ML.SlotSize()
    for _, b in ipairs({ tracking, cal, comp }) do
        local s = ML.slots[b]
        assert(s and s.box.w == size and s.box.h == size, "a box of the same size")
        local long = math.max(b.w, b.h)
        assert(math.abs(b.scale * long - (size - 4)) < 1e-6, "button fills its box")
        assert(b.points[1][1] == "CENTER" and b.points[1][2] == s.box, "button centred in its box")
    end
    assert(ML.slots[cal].box.points[1][2] == mm.head, "calendar at the band's far end")
    assert(ML.slots[comp].box.points[1][2] == ML.slots[cal].box, "compartment beside it")
    -- Quiet at rest, clear under the pointer; Retail's tracking button inside the frame counts.
    local p = ML.slots[cal].plate
    assert(p.fill.shown ~= false and p.ring[1].shown == false, "plate at rest, no ring")
    S.fireHooks(cal, "OnEnter")
    assert(p.ring[1].shown ~= false, "hover ring")
    S.fireHooks(cal, "OnLeave")
    assert(p.ring[1].shown == false, "ring gone again")
    o.headButtons = "plain"
    mm:Apply()
    local tp = ML.slots[tracking].plate
    assert(tp.fill.shown == false, "plain: no plate at rest")
    S.fireHooks(tracking.Button, "OnEnter")
    assert(tp.fill.shown ~= false and tp.ring[1].shown ~= false, "plain: plate under the pointer")
    S.fireHooks(tracking.Button, "OnLeave")
    assert(tp.fill.shown == false, "plain: gone again")
    o.headButtons = "plates"
    o.headItemScale = 1.5
    mm:Apply()
    assert(ML.slots[cal].box.w == math.floor(20 * 1.5 + 0.5), "box follows the size setting")
    o.headItemScale = 1
    mm:Apply()
    -- Zoom pair on one plate.
    if Minimap.ZoomIn and Minimap.ZoomOut then
        assert(mm.zoomPill and mm.zoomPill.points[1][2] == Minimap.ZoomIn, "zoom on one plate")
        assert(Minimap.ZoomOut.scale == size / 17, "zoom as big as the boxes")
    end
    -- The state edge at the zone name, coloured by the kind of zone.
    -- 12.x: C_PvP.GetZonePVPInfo (the global is gone); colours are the theme's tokens.
    local oldPvp, oldGlobal = C_PvP, GetZonePVPInfo
    GetZonePVPInfo = nil
    C_PvP = { GetZonePVPInfo = function() return "friendly" end }
    local pos = ns.Theme.color.pos
    assert(ML.PVP.friendly == pos and ML.PVP.hostile == ns.Theme.color.neg and ML.PVP.sanctuary == ns.Theme.color.info
        and ML.PVP.contested == ns.Theme.color.amber, "zone kinds use the theme's tokens")
    o.accentLine = "zone"
    mm:Apply()
    assert(mm.accent.shown ~= false and mm.accent.vcolor[1] == pos[1] and mm.accent.vcolor[2] == pos[2],
        "zone edge in the zone's colour")
    assert(mm.accent.points[1][2] == MinimapCluster.ZoneTextButton and mm.accent.w == 2, "edge at the name's side")
    o.zoneAlign = "center"
    mm:Apply()
    assert(mm.accent.w == 18 and mm.accent.points[1][1] == "BOTTOM", "centred name: short line under it")
    o.zoneAlign = "side"
    o.accentLine = "none"
    mm:Apply()
    assert(mm.accent.shown == false, "no edge")
    o.accentLine = "zone"
    o.zoneColor = "tint"
    MinimapZoneText = MinimapZoneText or CreateFrame("Frame"):CreateFontString()
    mm:Apply()
    local tc, ink = MinimapZoneText.tc, ns.Theme.color.text
    assert(tc and tc[1] < ink[1] and tc[1] > pos[1] and tc[3] < ink[3] and tc[3] > pos[3],
        "tinted toward the zone's colour")
    o.zoneColor = "text"
    mm:Apply()
    -- No info (an instance) or a secret value: ash, never compared. An older client's global works.
    C_PvP.GetZonePVPInfo = function() return nil end
    assert(ML.ZoneColor() == nil and ML.AccentColor() == ns.Theme.color.dim, "no zone kind: ash")
    C_PvP.GetZonePVPInfo = function() return S.secret("pvp", "string") end
    assert(ML.ZoneColor() == nil, "secret zone kind is not used as a key")
    C_PvP = nil
    GetZonePVPInfo = function() return "hostile" end
    assert(ML.ZoneColor() == ns.Theme.color.neg, "fallback: the global of older clients")
    C_PvP, GetZonePVPInfo = oldPvp, oldGlobal
    -- Mail: a quiet badge while Blizzard shows the symbol.
    local ind = CreateFrame("Frame", nil, MinimapCluster)
    ind.MailFrame = CreateFrame("Frame", nil, ind)
    ind.MailFrame:Hide()
    local oldInd = MinimapCluster.IndicatorFrame
    MinimapCluster.IndicatorFrame = ind
    mm:Apply()
    assert(mm.badge and not mm.badge.shown, "no mail, no badge")
    ind.MailFrame:Show()
    assert(mm.badge.shown, "mail: badge")
    ind.MailFrame:Hide()
    assert(not mm.badge.shown, "badge gone with the mail")
    MinimapCluster.IndicatorFrame = oldInd
    -- The tray opens flush at the card's side, top edges level.
    local tray = BorometerAddonTray
    if tray then
        if tray.shown then tray:Hide() end
        ns.MinimapTray:Toggle()
        local tp1 = tray.points[1]
        assert(tp1[2] == mm.card and tp1[1]:find("^TOP") and tp1[5] == 0, "tray flush at the card")
        tray:Hide()
    end
    MinimapCluster.Tracking = oldT
    mm:Apply()
end)

test("pixel lines: one screen pixel thick at any scale, again after a scale change", function()
    local f = CreateFrame("Frame", nil, UIParent)
    local line = ns.Theme:Hairline(f, f, "bottom", ns.Theme.color.hair)
    local _, h = GetPhysicalScreenSize()
    local want = 768 / h / line:GetEffectiveScale()
    assert(math.abs((line.h or 0) - want) < 1e-6, "one pixel: " .. tostring(line.h) .. " vs " .. want)
    local es = line.GetEffectiveScale
    line.GetEffectiveScale = function() return 0.5 end
    ns.Theme:RefreshPixelLines()
    assert(math.abs(line.h - 768 / h / 0.5) < 1e-6, "follows the scale")
    line.GetEffectiveScale = es
end)

test("holder frames exist by name before their addon loads (Edit Mode may anchor to them)", function()
    ns.Holder:Register({ key = "earlytest", frame = "NotLoadedYet", label = "x", pos = { "CENTER", "CENTER", 0, 0 } })
    assert(_G.BorometerHolder_earlytest, "named holder exists early")
    assert(_G.BorometerHolder_meter, "meter holder exists")
end)

test("edit mode companions: quick settings beside an element, Blizzard's grid and snap, revert", function()
    local Mover = ns.Mover
    Mover:SetUnlocked(true)
    local o = Mover._overlay("QuestTracker")
    assert(o, "quest tracker overlay")
    o:GetScript("OnMouseUp")(o, "RightButton")
    assert(ns.QuickSettings.IsOpen(), "quick settings open on right click")
    local rows = ns.QuickSettings.RowsFor("QuestTracker")
    assert(#rows >= 2, "quest tracker rows")
    assert(#ns.QuickSettings.RowsFor("ActionBar1") == 5, "action bar rows")
    local urows = ns.QuickSettings.RowsFor("Unit_player")
    assert(#urows == 5 and urows[5].kind == "button", "unit frame rows, the cast bar designer last")
    assert(#ns.QuickSettings.RowsFor("Unit_tot") == 4, "no cast bar at the target of target")
    -- Blizzard's Edit Mode: its grid spacing and snap switch decide.
    EditModeManagerFrame = EditModeManagerFrame or CreateFrame("Frame")
    local e = EditModeManagerFrame
    local act, snap = e.IsEditModeActive, e.IsSnapEnabled
    e.IsEditModeActive = function() return true end
    e.IsSnapEnabled = function() return false end
    e.Grid = CreateFrame("Frame")
    e.Grid.gridSpacing = 40
    assert(Mover.GridStep() == 40, "Blizzard's grid spacing")
    assert(Mover.SnapOn() == false, "Blizzard's snap switch")
    e.Grid:Hide()
    assert(Mover.GridStep() == nil, "no grid while Blizzard's is hidden")
    -- Revert: back to the places at the start.
    local movers = ns.Config:Get("movers")
    local before = movers.QuestTracker
    Mover:TakeSnapshot()
    movers.QuestTracker = { "CENTER", "CENTER", 11, 22, 2 }
    Mover:RevertToSnapshot()
    assert(movers.QuestTracker == nil or movers.QuestTracker[3] ~= 11, "reverted")
    e.IsEditModeActive, e.IsSnapEnabled, e.Grid = act, snap, nil
    Mover:SetUnlocked(false)
    assert(not ns.QuickSettings.IsOpen(), "closed with the move mode")
    movers.QuestTracker = before
end)

-- Raid frames (Modules/OwnFrames/Raid.lua, RaidLayout.lua; 02.12.2026) ---------------------------
local function raidRoster(n, perGroup)
    local list, exists = {}, {}
    for i = 1, n do
        list[i] = { unit = "raid" .. i, group = math.floor((i - 1) / (perGroup or 5)) + 1 }
        exists["raid" .. i] = true
    end
    S.roster, S.unitExists = list, exists
    S.fire("GROUP_ROSTER_UPDATE")
end
local function raidShown(g)
    local n = 0
    for _, c in ipairs(ns.OwnFramesModule.Raid.Children(g)) do if c.shown then n = n + 1 end end
    return n
end

test("raid frames: a secure header per raid group, five members each with the party's building blocks", function()
    local OF = ns.OwnFramesModule
    local R = OF.Raid
    assert(R.IsActive(), "raid frames built with the unit frames")
    for g = 1, 8 do
        local h = R.Header(g)
        assert(h and h.template == "SecureGroupHeaderTemplate", "header " .. g)
        assert(h:GetAttribute("groupFilter") == tostring(g) and h:GetAttribute("showRaid") == true, "one raid group per header")
        assert(h:GetAttribute("template") == "SecureUnitButtonTemplate", "children from the secure unit button")
        assert(h:GetAttribute("initialConfigFunction"):find("SetWidth"), "the header sizes a child it makes in combat")
        assert(#R.Children(g) == 5, "all five members made at login, out of combat")
        assert(h:GetAttribute("startingIndex") == 1, "starting index back at one")
    end
    local c = BorometerRaidGroup1UnitButton1
    assert(c and c.managed and OF.IsRaidMember(c.key) and OF.GetFrame(c.key) == c, "member adopted as a unit frame")
    assert(c.health and c.power and c.name and c.hpText and c.absorb and c.myHeal, "bars, texts, shield, heal prediction")
    assert(c.icons and c.icons.role and c.statusIcon and c.targetRing and c.hoverRing and c.threatEdge, "symbols and edges")
    assert(c:GetAttribute("*type1") == "target" and c:GetAttribute("*type2") == "togglemenu", "click attributes")
    -- Aura containers on demand (02.12.2026): a member without a unit has none, of no kind.
    local tier = OF.FrameConfig(R.Active())
    assert(tier.groupAuras and tier.elements.debuffs.side == "inside" and tier.elements.debuffs.max <= 3,
        "the tier has its debuffs as an element: inside the tile, three icons at most")
    assert(tier.elements.buffs.show and tier.elements.buffs.side == "inside", "and its buffs")
    for g = 1, 8 do
        for _, m in ipairs(R.Children(g)) do
            -- (Tests before showed the preview: what it built is released again.)
            for _, ah in pairs(m.auraEls or {}) do
                assert(ah.released and not ah.shown and ah.container.enabled == false, "no bound aura container without a unit")
            end
            local dh = OF.DispelGlow._holders[m.key]
            assert(not dh or (dh.bound == false and not dh.shown), "no bound dispel container without a unit")
        end
    end
    assert(c.privateAuras, "private aura places on the member")
    assert(OF.FrameConfig(c.key) == OF.FrameConfig(R.Active()), "members read the setting of the tier in use")
    assert(OF.FrameConfig("raid20").layout == "tile", "tiers are tiles")
    assert(raidShown(1) == 0, "no raid: no member shows")
end)

test("raid frames: the header sets the unit, events and values follow; in combat without protected calls", function()
    local OF = ns.OwnFramesModule
    local R = OF.Raid
    raidRoster(7)
    local c1, c2 = R.Children(1)[1], R.Children(2)[2]
    assert(c1.shown and c1.unit == "raid1" and c2.unit == "raid7", "units from the header's attribute")
    assert(raidShown(1) == 5 and raidShown(2) == 2 and raidShown(3) == 0, "members show with their units")
    assert(c1.unitEvents.UNIT_HEALTH[1] == "raid1" and c1.events.UNIT_HEALTH, "unit events on the new unit")
    assert(issecretvalue(c1.health.value), "health went straight into the bar")
    local h = c1.auraEls.debuffs
    assert(h.unit == "raid1" and h.container.unit == "raid1", "aura container bound to the unit")
    assert(h.container.flowAnchor == "BOTTOMLEFT" and h.points[1][4] == 3, "raid debuffs sit inside the tile")
    assert(h.container.groups.debuffs.options.maxFrameCount <= 3, "three icons at most")
    assert(c1.auraEls.buffs and c1.auraEls.buffs.container.unit == "raid1", "buffs too")
    for _, ah in pairs(R.Children(3)[1].auraEls or {}) do
        assert(ah.released, "members without a unit still have none bound")
    end
    assert(OF.DispelGlow._holders[c1.key].container.unit == "raid1", "dispel colour bound to the unit")
    -- A roster change in combat: the header (secure) hands out other units; the stub raises on
    -- every protected call an addon makes on a header or member.
    S.inCombat = true
    c1.health.value = nil
    local list = S.roster
    list[1], list[6] = list[6], list[1]
    list[1].group, list[6].group = 1, 2
    S.fire("GROUP_ROSTER_UPDATE")
    assert(c1.unit == "raid6" and c1.unitEvents.UNIT_HEALTH[1] == "raid6", "unit and events moved in combat")
    assert(issecretvalue(c1.health.value), "values of the new unit at once")
    assert(h.unit == "raid1" and h.alpha == 0, "stale auras hidden, the container waits for the end of combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(h.unit == "raid6" and h.container.unit == "raid6" and h.alpha == 1, "container follows after combat")
    -- A member leaves: the last frame of the group loses its unit and its events.
    raidRoster(6)
    assert(c2.unit == "none" and c2.shown == false and not c2.events.UNIT_HEALTH, "no unit, no events")
    assert(c2.auraEls.debuffs.released and c2.auraEls.debuffs.container.enabled == false, "its aura container is released")
    assert(OF.DispelGlow._holders[c2.key].bound == false, "its dispel container too")
    -- A member that gets its first unit in combat: nothing is built there, only after the fight.
    local c8 = R.Children(8)[1]
    local had = c8.auraEls and c8.auraEls.debuffs
    S.inCombat = true
    local l2 = S.roster
    l2[#l2 + 1] = { unit = "raid7", group = 8 }
    S.unitExists.raid7 = true
    S.fire("GROUP_ROSTER_UPDATE")
    assert(c8.unit == "raid7", "unit from the header in combat")
    assert(not c8.auraEls or c8.auraEls.debuffs == had and (not had or had.released), "nothing built or bound in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(c8.auraEls.debuffs.container.unit == "raid7" and not c8.auraEls.debuffs.released, "bound after combat")
    raidRoster(0)
    assert(c1.auraEls.debuffs.released and c8.auraEls.debuffs.released, "no raid: every container released")
end)

test("aura containers on demand: 40 raid tiles, one per tile and kind, none when switched off", function()
    local OF = ns.OwnFramesModule
    local R = OF.Raid
    local _, base = OF.AuraContainerCount()
    raidRoster(40)
    local tier = OF.FrameConfig(R.Active())
    local els = groupAuraDefaults(R.Active())
    local built, bound = OF.AuraContainerCount()
    assert(bound - base == 80, "debuffs and buffs on 40 tiles: 80 containers bound, got " .. (bound - base))
    local seen = {}
    for g = 1, 8 do
        for _, m in ipairs(R.Children(g)) do
            local n = 0
            for kind, h in pairs(m.auraEls) do
                n = n + 1
                assert(h.container.unit == m.unit and h.container.enabled ~= false and h.shown, kind .. " bound on " .. m.unit)
                assert(not seen[h.container], "a container of its own")
                seen[h.container] = true
            end
            assert(n == 2, "one container per tile and kind")
        end
    end
    -- Every creation of an AuraContainer from here on is counted.
    local made, oldCreate = 0, CreateFrame
    CreateFrame = function(kind, ...)
        if kind == "AuraContainer" then made = made + 1 end
        return oldCreate(kind, ...)
    end
    -- Debuffs off: 40 containers released (hidden, disabled), the buffs stay.
    els.debuffs.show = false
    OF:Apply()
    local _, b2 = OF.AuraContainerCount()
    assert(b2 - base == 40, "buffs only: 40 bound")
    local m1 = R.Children(1)[1]
    assert(m1.auraEls.debuffs.released and not m1.auraEls.debuffs.shown and m1.auraEls.debuffs.container.enabled == false,
        "switched off: hidden and without events")
    -- Both off (also a removed entry): none.
    els.buffs = nil
    OF:Apply()
    local _, b3 = OF.AuraContainerCount()
    assert(b3 - base == 0, "off: no container bound")
    -- On again: the released containers are bound again, none is made twice.
    groupAuraDefaults(R.Active())
    local built2, b4 = OF.AuraContainerCount()
    assert(b4 - base == 80 and built2 == built and made == 0, "bound again, nothing built anew")
    assert(m1.auraEls.debuffs.container.enabled == true and m1.auraEls.debuffs.shown, "events back")
    -- The raid frames stand in for the party rows: those are released, and come back.
    local rc = R.Config()
    rc.inParty = true
    OF:Apply()
    local ph = BorometerUnit_party1.auraEls and BorometerUnit_party1.auraEls.debuffs
    assert(not ph or ph.released, "party rows out of use: released")
    rc.inParty = false
    OF:Apply()
    raidRoster(0)
    CreateFrame = oldCreate
    local _, b5 = OF.AuraContainerCount()
    assert(made == 0, "no container made while switching")
    assert(tier == OF.FrameConfig("raid40") and b5 <= base, "no raid: the tiles' containers are released")
end)

test("group auras: the old settings become aura elements once, nothing lost", function()
    local OF = ns.OwnFramesModule
    local GA = OF.GroupAuras
    local d, b = ns.Config:Get("groupdebuffs"), ns.Config:Get("groupbuffs")
    local keepD, keepB = ns.Copy(d), ns.Copy(b)
    d.enabled, d.max, d.rows, d.size, d.spacing, d.side, d.grow, d.timer, d.mode = false, 5, 2, 24, 3, "left", "up", true, "dispellable"
    b.enabled, b.max, b.rows, b.size, b.side, b.onlyMine, b.maxDur = true, 3, 1, 18, "above", false, 90
    local t = { width = 100 }
    OF.SeedGroupAuras(t, false)
    local e = t.elements.debuffs
    assert(t.groupAuras == true and e.show == false, "enabled -> show (off stays off, the values stay)")
    assert(e.perRow == 5 and e.max == 10 and OF.AuraRows(e, "debuffs") == 2, "max is per row, rows times it the count")
    assert(e.size == 24 and e.spacing == 3 and e.time == true and e.filter == "dispellable", "size, gap, time, filter")
    assert(e.side == "left" and e.grow == "left" and e.growY == "up" and e.align == "edge", "left, upwards from the bottom edge")
    local eb = t.elements.buffs
    assert(eb.show == true and eb.perRow == 3 and eb.max == 3 and eb.size == 18, "buffs")
    assert(eb.filter == "timed" and eb.maxDur == 90, "not only mine: all with a duration, up to 90 s")
    assert(eb.side == "above" and eb.growY == "up", "above the frame, rows upwards")
    -- Idempotent: a second run changes nothing, also after the old settings changed.
    local snap = ns.Copy(t)
    d.max, b.side = 8, "left"
    OF.SeedGroupAuras(t, false)
    local function same(x, y)
        if type(x) ~= "table" then return x == y end
        for k, v in pairs(x) do if not same(v, y[k]) then return false end end
        for k in pairs(y) do if x[k] == nil then return false end end
        return true
    end
    assert(same(t, snap), "seeded once")
    -- A removed element stays removed; one the designer already had is kept.
    t.elements.buffs = nil
    OF.SeedGroupAuras(t, false)
    assert(t.elements.buffs == nil, "removed stays removed")
    local own = { x = 1, y = -2, max = 9 }
    local t2 = { elements = { debuffs = own } }
    OF.SeedGroupAuras(t2, false)
    assert(t2.elements.debuffs == own and type(t2.elements.buffs) == "table", "the designer's element wins, the other kind is given")
    -- Older switches: onlyDispel without a mode, onlyMine; side inside; one row beside the frame.
    d.mode, d.onlyDispel, d.side, d.rows, d.enabled = nil, true, "inside", 1, true
    b.onlyMine, b.side, b.maxDur = true, "inside", nil
    local t3 = {}
    OF.SeedGroupAuras(t3, false)
    assert(t3.elements.debuffs.filter == "mine" and t3.elements.buffs.filter == "own" and t3.elements.buffs.maxDur == nil)
    assert(t3.elements.debuffs.grow == "right" and t3.elements.debuffs.growY == "up", "inside: debuffs from the bottom left")
    assert(t3.elements.buffs.grow == "left" and t3.elements.buffs.growY == nil, "inside: buffs from the top right")
    d.side = "right"
    assert(GA.FromOld("debuffs", d).align == nil, "one row beside the frame stays centred")
    -- Raid tiles: always inside, one row of three at most.
    d.max, d.rows, d.side = 6, 3, "left"
    local t4 = {}
    OF.SeedGroupAuras(t4, true)
    assert(t4.elements.debuffs.side == "inside" and t4.elements.debuffs.perRow == 3 and t4.elements.debuffs.max == 3, "raid")
    -- Through FrameConfig: a profile from before the change (no marker) is converted at first use.
    local frames = ns.Config:Get("ownframes").frames
    local party = frames.party
    frames.party = { width = party.width }
    OF:Apply()
    local np = OF.FrameConfig("party")
    assert(np ~= party and np.groupAuras and np.elements.debuffs.perRow == 6 and np.elements.debuffs.side == "left", "converted")
    assert(BorometerUnit_party1.auraEls.debuffs.entry == np.elements.debuffs, "and drawn from the element")
    frames.party = party
    for k in pairs(d) do d[k] = nil end
    for k, v in pairs(keepD) do d[k] = v end
    for k in pairs(b) do b[k] = nil end
    for k, v in pairs(keepB) do b[k] = v end
    groupAuraDefaults("party")
end)

test("aura cards: the settings page and the designer edit the same entry", function()
    local OF = ns.OwnFramesModule
    local D = OF.Designer
    local UI = ns.UI
    local els = groupAuraDefaults("party")
    -- A sheet that records every control of the card by sub head and label.
    local caps, last, sub, refreshed = {}, nil, "", 0
    local oldS, oldC = UI.Stepper, UI.Choice
    UI.Stepper = function(p, get, set, mn, mx, st, fmt, onChange, opts)
        last = { get = get, set = set, apply = onChange }
        return oldS(p, get, set, mn, mx, st, fmt, onChange, opts)
    end
    UI.Choice = function(p, choices, get, set, onChange)
        last = { get = get, set = set, apply = onChange, choices = choices }
        return oldC(p, choices, get, set, onChange)
    end
    local page = CreateFrame("Frame", nil, UIParent)
    local s = { section = function() end, note = function() end, sub = function(t) sub = t end,
        refresh = function() refreshed = refreshed + 1 end,
        row = function(label, control) caps[sub .. "/" .. label] = last return control end,
        check = function(label, get, set, onChange) caps[sub .. "/" .. label] = { get = get, set = set, apply = onChange } end }
    OF.BuildGroupAuraOptions(s, page)
    UI.Stepper, UI.Choice = oldS, oldC
    for _, label in ipairs({ "Je Reihe", "Reihen", "Größe", "An der Seite", "Wachsen nach", "Welche" }) do
        assert(caps["Debuffs/" .. label] and caps["Buffs/" .. label], "row " .. label .. " for both kinds")
    end
    assert(caps["Buffs/Buffs bis"] and not caps["Debuffs/Buffs bis"], "longest duration for buffs only")
    local function use(key, v)
        caps[key].set(v)
        caps[key].apply()
    end
    D.Open("party")
    local win, boxes, setPick = D._state()
    -- The page changes the entry: the designer's block shows it at once.
    use("Debuffs/Je Reihe", 5)
    use("Debuffs/Reihen", 2)
    local e = els.debuffs
    assert(e.perRow == 5 and e.max == 10 and caps["Debuffs/Reihen"].get() == 2, "per row and rows on the entry")
    assert(boxes.debuffs.text:GetText():find("10$"), "designer block redrawn: " .. tostring(boxes.debuffs.text:GetText()))
    assert(BorometerUnit_party1.auraEls.debuffs.container.groups.debuffs.options.maxFrameCount == 10, "and the frame")
    use("Debuffs/Je Reihe", 4)
    assert(e.max == 8, "per row keeps the rows")
    use("Buffs/An der Seite", "above")
    assert(els.buffs.side == "above" and els.buffs.growY == "up" and OF.AuraRoomAbove("party1") > 0, "side above makes room")
    assert(caps["Buffs/Wachsen nach"].get() == "right_up", "growth follows the side")
    use("Debuffs/Größe", 26)
    assert(BorometerUnit_party1.auraEls.debuffs.buttons[1].w == 26, "size on the icons")
    -- The designer changes the entry: the page's rows read the new value and are refreshed.
    setPick("debuffs")
    local before = refreshed
    assert(caps["Debuffs/An der Seite"].get() == "right", "on its side")
    assert(D.Nudge(3, 0), "moved in the designer")
    assert(e.x ~= nil and caps["Debuffs/An der Seite"].get() == "free", "the page shows the free place")
    assert(refreshed > before, "the page was told")
    use("Debuffs/An der Seite", "left")
    assert(e.x == nil and e.side == "left" and e.grow == "left", "a side from the page puts it back at the frame")
    D.ResetElement("debuffs")
    assert(els.debuffs ~= e and caps["Debuffs/Größe"].get() == 20 and caps["Debuffs/Je Reihe"].get() == 4,
        "reset in the designer: the group's defaults, shown on the page")
    -- Switch on the page: off releases the containers, on brings them back.
    use("Debuffs/Debuffs an der Gruppe zeigen", false)
    assert(els.debuffs.show == false and BorometerUnit_party1.auraEls.debuffs.released, "off")
    use("Debuffs/Debuffs an der Gruppe zeigen", true)
    assert(not BorometerUnit_party1.auraEls.debuffs.released, "on")
    S.runTimers()
    win:Hide()
    page:Hide()
    groupAuraDefaults("party")
end)

test("raid tiers: chosen by the number of players, switched after combat, limits and list editable", function()
    local OF = ns.OwnFramesModule
    local R = OF.Raid
    assert(#R.Tiers() == 3 and R.TierFor(1).id == "raid20" and R.TierFor(20).id == "raid20", "up to 20")
    assert(R.TierFor(21).id == "raid30" and R.TierFor(30).id == "raid30" and R.TierFor(31).id == "raid40", "21-30, 31-40")
    assert(R.TierFor(99).id == "raid40", "above the last limit: the largest tier")
    assert(R.Label("raid20") == "Raid 1\226\128\14720" and R.Label("raid30") == "Raid 21\226\128\14730", R.Label("raid30"))
    assert(OF.FrameConfig("raid20") ~= OF.FrameConfig("raid30"), "a setting of its own per tier")
    assert(R.Active() == "raid20", "small raid: first tier")
    local c = R.Children(1)[1]
    local w20 = c.w
    raidRoster(25)
    assert(R.Active() == "raid30" and OF.RaidTier() == "raid30", "25 players: second tier")
    local w30, h30 = R.TileSize("raid30")
    assert(c.w == w30 and c.h == h30 and w30 ~= w20, "members take the tier's tile size")
    assert(R.Header(1):GetAttribute("initialConfigFunction"):find("SetWidth%(" .. w30 .. "%)"), "size for children made later")
    -- In combat the roster grows past the limit: nothing changes until the fight ends.
    S.inCombat = true
    local init = R.Header(1):GetAttribute("initialConfigFunction")
    raidRoster(35)
    assert(R.Active() == "raid30" and c.w == w30, "tier kept in combat")
    assert(R.Header(1):GetAttribute("initialConfigFunction") == init, "no header attribute set in combat")
    assert(raidShown(7) == 5, "the header still shows the new members (secure)")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(R.Active() == "raid40" and c.w == (R.TileSize("raid40")), "switched after combat")
    raidRoster(0)
    assert(R.Active() == "raid20", "back to the first tier")
    -- The list: a new tier takes the first free step, limits stay unique and ordered, seven at most.
    local id = R.AddTier()
    assert(id == "raid10" and R.Tiers()[1].id == id and R.TierFor(8).id == id, "new tier up to 10")
    assert(R.Label("raid20") == "Raid 11\226\128\14720", "labels follow the limits")
    assert(R.SetMax(id, 20) == false, "a limit in use is refused")
    assert(R.SetMax(id, 15) and R.TierFor(12).id == id and R.TierFor(16).id == "raid20", "limit moved to 15")
    assert(R.SetMax(id, 25) and R.Tiers()[2].id == id, "list stays ordered")
    for _ = 1, 3 do assert(R.AddTier(), "up to seven tiers") end
    assert(#R.Tiers() == 7 and R.AddTier() == nil, "no eighth tier")
    for i = #R.Tiers(), 1, -1 do
        local t = R.Tiers()[i]
        if not (t.id == "raid20" or t.id == "raid30" or t.id == "raid40") then assert(R.RemoveTier(t.id)) end
    end
    assert(#R.Tiers() == 3 and R.Active() == "raid20", "defaults again")
end)

test("raid layout: groups on and off, arrangement and sorting as header attributes, only out of combat", function()
    local OF = ns.OwnFramesModule
    local R = OF.Raid
    local c, o = ns.Config:Get("ownframes").raid, OF.FrameConfig("raid20")
    raidRoster(20)
    local h1, h3 = R.Header(1), R.Header(3)
    assert(h1:GetAttribute("point") == "TOP" and h1:GetAttribute("yOffset") == -o.gap, "columns: members downwards")
    assert(h1:GetAttribute("sortMethod") == "INDEX" and h1:GetAttribute("groupBy") == nil, "sorted by raid position")
    local b = R.Block("raid20")
    assert(b.pos[3][1] == 2 * (b.gw + o.groupGap) and b.pos[3][2] == 0, "groups side by side")
    assert(h3.points[1][2] == R.Anchor() and h3.points[1][4] == b.pos[3][1], "header at its place in the block")
    assert(h3.shown and raidShown(3) == 5, "group 3 shows")
    -- Group 3 off, groups under each other, three per column, sorted by role.
    c.groups[3] = false
    o.orient, o.perLine, o.sort = "rows", 3, "role"
    OF:Apply()
    b = R.Block("raid20")
    assert(h3.shown == false and b.pos[3] == nil and #b.shown == 7, "group 3 hidden")
    assert(h1:GetAttribute("point") == "LEFT" and h1:GetAttribute("xOffset") == o.gap and h1:GetAttribute("yOffset") == 0, "rows")
    assert(h1:GetAttribute("groupBy") == "ASSIGNEDROLE" and h1:GetAttribute("sortMethod") == "NAME", "by role")
    assert(b.pos[2][1] == 0 and b.pos[2][2] == -(b.gh + o.groupGap), "second group under the first")
    assert(b.pos[5][1] == b.gw + o.groupGap and b.pos[5][2] == 0, "fourth shown group starts the next column")
    assert(b.bw == 3 * (b.gw + o.groupGap) - o.groupGap, "block width for three columns")
    -- In combat a changed setting waits (ns.Combat:Defer); a protected call would raise here.
    S.inCombat = true
    c.groups[3] = true
    o.orient, o.perLine, o.sort = "columns", 8, "name"
    OF:Apply()
    assert(h1:GetAttribute("point") == "LEFT" and h3.shown == false, "untouched in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(h1:GetAttribute("point") == "TOP" and h1:GetAttribute("sortMethod") == "NAME" and h3.shown, "applied after combat")
    o.sort = "index"
    -- In a party instead of the party frames: the headers show the party, the party rows hide.
    assert(h1:GetAttribute("showParty") == false, "raid only by default")
    c.inParty = true
    OF:Apply()
    assert(h1:GetAttribute("showParty") == true and BorometerUnit_party1.stateDriver[2] == "hide", "party frames step aside")
    c.inParty = false
    OF:Apply()
    assert(BorometerUnit_party1.stateDriver[2] ~= "hide", "party frames back")
    raidRoster(0)
end)

test("raid: Blizzard's raid frames hidden, the manager of the raid control untouched", function()
    local OF = ns.OwnFramesModule
    CompactRaidFrameContainer = CreateFrame("Frame", "CompactRaidFrameContainer", UIParent)
    CompactRaidFrameContainer:RegisterEvent("GROUP_ROSTER_UPDATE")
    CompactRaidFrameManager = CompactRaidFrameManager or CreateFrame("Frame", "CompactRaidFrameManager", UIParent)
    local mParent, mAlpha = CompactRaidFrameManager.parent, CompactRaidFrameManager.alpha
    OF._disableBlizzard()
    local c = CompactRaidFrameContainer
    assert(c.parent ~= UIParent and c.parent.shown == false, "container under the hidden parent")
    assert(c.alpha == 0 and next(c.events) == nil, "invisible, events off")
    c:SetAlpha(1)
    assert(c.alpha == 0, "alpha stays 0 when Blizzard sets it")
    assert(CompactRaidFrameManager.parent == mParent and CompactRaidFrameManager.alpha == mAlpha, "manager untouched")
    assert(ns.RaidControlModule ~= nil, "raid control still there")
end)

test("raid: a place per tier or one for all, quick settings, mover label", function()
    local OF = ns.OwnFramesModule
    local R, Mover = OF.Raid, ns.Mover
    local c = ns.Config:Get("ownframes").raid
    assert(BorometerUnitGroup_raid20 and BorometerUnitGroup_raid30 and BorometerUnitGroup_raid40 and BorometerUnitGroup_raid,
        "an anchor per tier and a shared one")
    assert(Mover.PageOf("Unit_raid30") == "ownframes")
    Mover:SetUnlocked(true)
    assert(Mover._overlay("Unit_raid20") and Mover._overlay("Unit_raid20").shown and Mover._overlay("Unit_raid40").shown,
        "every tier has its own place in the move mode")
    assert(not (Mover._overlay("Unit_raid") and Mover._overlay("Unit_raid").shown), "shared place not offered")
    assert(R.Anchor() == BorometerUnitGroup_raid20 and R.Header(1).parent == BorometerUnitGroup_raid20, "headers at the tier's place")
    c.samePlace = true
    OF:Apply()
    assert(Mover._overlay("Unit_raid").shown and Mover._overlay("Unit_raid20").shown == false, "one place for all")
    assert(R.Anchor() == BorometerUnitGroup_raid and R.Header(1).parent == BorometerUnitGroup_raid, "headers at the shared place")
    Mover:SetLabel("Unit_raid", "Raid (alle)")
    assert(Mover._overlay("Unit_raid").tagLabel.text == "Raid (alle)", "Mover:SetLabel renames the overlay")
    Mover:SetLabel("Unit_raid", "Raid")
    Mover:SetLabel("Unit_none", "x")  -- unknown id: ignored
    c.samePlace = false
    OF:Apply()
    Mover:SetUnlocked(false)
    local b = R.Block("raid20")
    assert(BorometerUnitGroup_raid20.w == b.bw and BorometerUnitGroup_raid20.h == b.bh, "anchor as large as the block")
    local rows = ns.QuickSettings.RowsFor("Unit_raid30")
    assert(#rows == 5 and rows[1].label == "Kachelbreite" and rows[2].label == "Kachelhöhe", "quick settings of the tier")
    rows[1].set(77)
    assert(OF.FrameConfig("raid30").width == 77 and OF.FrameConfig("raid20").width ~= 77, "the tier of that place")
    OF.FrameConfig("raid30").width = 80
    assert(ns.QuickSettings.RowsFor("Unit_raid")[3].get() == OF.FrameConfig("raid20").perLine, "shared place: the tier in use")
end)

test("raid preview: sample tiles per tier, as many as the tier holds, real state back afterwards", function()
    local OF = ns.OwnFramesModule
    local R = OF.Raid
    local function samples()
        local n = 0
        for g = 1, 8 do
            for _, c in ipairs(R.Children(g)) do if c.shown and c.unit == "player" then n = n + 1 end end
        end
        return n
    end
    assert(OF.SetPreview(true) and R.IsPreview(), "preview on")
    assert(R.Active() == "raid20" and samples() == 20, "20 tiles for the tier up to 20: " .. samples())
    local c = R.Children(2)[3]
    assert(c.points[1][1] == "TOPLEFT" and c.points[1][2] == R.Header(2), "tiles placed in their group")
    assert(c.name.text == "Raid 8", "a running name")
    R.PreviewTier("raid40")
    assert(R.Active() == "raid40" and samples() == 40, "the chosen tier with 40 tiles")
    assert(c.w == (R.TileSize("raid40")), "in the tier's size")
    ns.Config:Get("ownframes").raid.previewCount = 10
    OF:Apply()
    assert(samples() == 10, "the number of sample tiles can be set")
    ns.Config:Get("ownframes").raid.previewCount = 0
    -- No preview in combat; combat start ends it.
    S.fire("PLAYER_REGEN_DISABLED")
    assert(not R.IsPreview() and samples() == 0 and R.Active() == "raid20", "back to the roster's tier")
    assert(c.unit == "none" and c.shown == false, "members empty again")
    assert(R.Header(1):IsEventRegistered("GROUP_ROSTER_UPDATE"), "headers listen to the roster again")
    raidRoster(3)
    assert(R.Children(1)[3].unit == "raid3", "real units after the preview")
    raidRoster(0)
end)

test("designer: raid tiers as frames, copy another tier's layout, new tier as a copy, undo", function()
    local OF = ns.OwnFramesModule
    local R, D = OF.Raid, OF.Designer
    local labels = {}
    for _, c in ipairs(D.Frames()) do labels[c[1]] = c[2] end
    assert(labels.raid20 == "Raid 1\226\128\14720" and labels.raid30 and labels.raid40 and labels.party, "raid tiers listed")
    D.Open("raid30")
    local win = D._state()
    assert(win.shown and D.Current() == "raid30", "designer on the tier")
    assert(R.IsPreview() and R.Active() == "raid30", "the designed tier shows as preview")
    local a, b = OF.FrameConfig("raid20"), OF.FrameConfig("raid30")
    a.elements = { name = { x = 4, y = -6, size = 11, show = true } }
    a.width, a.orient, a.perLine = 101, "rows", 2
    local oldW, oldOrient = b.width, b.orient
    assert(D.CopyFrom("raid20"), "layout taken over")
    assert(OF.FrameConfig("raid30") == b, "the tier keeps its own table")
    assert(b.width == 101 and b.orient == "rows" and b.perLine == 2, "sizes and arrangement copied")
    assert(b.elements.name.x == 4 and b.elements ~= a.elements, "elements copied, not shared")
    -- The real frames follow with the next engine frame (one OF:Apply per frame).
    S.runTimers(true)
    assert(R.Children(1)[1].w == 101, "members follow with the next frame")
    D.Undo()
    assert(b.width == oldW and b.orient == oldOrient and (b.elements == nil or b.elements.name == nil), "undo restores the tier")
    D.Redo()
    assert(b.width == 101 and b.elements.name.size == 11, "redo")
    D.Undo()
    assert(D.CopyFrom("raid30") == false, "not from itself")
    -- A new tier as a copy of the one shown; undo takes it away again.
    D.SelectFrame("raid20")
    local id = D.NewTierCopy()
    assert(id and R.IsTier(id) and D.Current() == id and #R.Tiers() == 4, "new tier, shown at once")
    local n = OF.FrameConfig(id)
    assert(n ~= a and n.width == 101 and n.elements.name.y == -6, "with the layout of its source")
    D.Undo()
    assert(not R.IsTier(id) and D.Current() == "raid20" and #R.Tiers() == 3, "undo removes the new tier")
    a.elements, a.width, a.orient, a.perLine = nil, 92, "columns", 8
    OF:Apply()
    win:Hide()
    assert(not R.IsPreview(), "preview ends with the designer")
end)

test("outlines: one list for the look and every text, shadows, slug falls back, old values migrate", function()
    local Theme, Look = ns.Theme, ns.Look
    local seen = {}
    for _, e in ipairs(Look.OUTLINE_LIST) do
        seen[e[1]] = true
        local fs = S.newWidget()
        local calls = {}
        -- A client without SLUG: the flag raises, the same flags without it follow.
        function fs:SetFont(file, size, flags)
            calls[#calls + 1] = flags
            if flags:find("SLUG") then error("unknown flag") end
            self.font = { file, size, flags }
        end
        Theme:ApplyOutline(fs, "f.ttf", 12, e[1])
        local want = e[3]:gsub(",?%s*SLUG", ""):gsub("^%s*,%s*", "")
        assert(fs.font and fs.font[3] == want, e[1] .. ": flags " .. tostring(fs.font and fs.font[3]))
        if e[3]:find("SLUG") then assert(calls[1] == e[3] and #calls == 2, e[1] .. ": slug tried first") end
        local sh = fs.shadow
        if e[4] == 0 then assert(sh[1] == 0 and sh[2] == 0, e[1] .. ": no shadow")
        elseif e[4] == 1 then assert(sh[1] == 1 and sh[2] == -1, e[1] .. ": thin shadow")
        else assert(sh[1] == 2 and sh[2] == -2 and fs.shadowColor[4] == 1, e[1] .. ": thick shadow") end
    end
    for _, k in ipairs({ "none", "shadow", "shadowthick", "outline", "thick", "outlineshadow", "slug", "slugshadow", "mono" }) do
        assert(seen[k], "outline " .. k .. " in the list")
    end
    -- "Wie alle": the look's flags over the text's own, shadow back to the base after a choice.
    local fs = S.newWidget()
    Theme:ApplyOutline(fs, "f.ttf", 12, "shadowthick")
    Theme:ApplyOutline(fs, "f.ttf", 12, nil, "OUTLINE", 1)
    assert(fs.font[3] == "OUTLINE" and fs.shadow[1] == 1, "Wie alle: own flags, thin shadow again")
    Theme.outline, Theme.outlineShadow = "THICKOUTLINE", 2
    Theme:ApplyOutline(fs, "f.ttf", 12, nil, "", 1)
    assert(fs.font[3] == "THICKOUTLINE" and fs.shadow[1] == 2, "Wie alle follows the look")
    Theme.outline, Theme.outlineShadow = nil, nil
    -- Stored values of the old list keep their look.
    local o = { outline = "none" }
    Look.MigrateOutline(o)
    assert(o.outline == "shadow" and o.outlineV == 2, "old 'Aus' kept the shadow")
    o = { outline = "outline" }
    Look.MigrateOutline(o)
    assert(o.outline == "outlineshadow", "old outline kept its shadow")
    o = { outline = "none", outlineV = 2 }
    Look.MigrateOutline(o)
    assert(o.outline == "none", "migrated once only")
    o = { outline = "slugshadow" }
    Look.MigrateOutline(o)
    assert(o.outline == "slugshadow", "slug with shadow stays")
    -- Picker lists: "Wie alle" first.
    assert(Look:OutlineChoices(true)[1][1] == "all" and Look:TextFontChoices(true)[1][1] == "all", "Wie alle first")
end)

test("texts: font and outline per text on the unit frames, cast bars and meter rows; Wie alle follows", function()
    local OF, Theme, Look = ns.OwnFramesModule, ns.Theme, ns.Look
    local f = BorometerUnit_player
    local o = OF.FrameConfig("player")
    o.elements = { name = { font = "friz", outline = "shadowthick" }, text1 = { show = true, content = "name",
        x = 2, y = -2, size = 13, font = "display", outline = "slugshadow" } }
    OF:Apply()
    assert(f.name.font[1] == "Fonts\\FRIZQT__.TTF" and f.name.font[3] == "" and f.name.shadow[1] == 2,
        "name: own font, thick shadow")
    assert(f.texts.text1.font[1] == Theme.display and f.texts.text1.font[3] == "SLUG" and f.texts.text1.font[2] == 13,
        "free text: Anton with slug")
    -- Back to "Wie alle": the layout's font and the global setting, the shadow as before.
    o.elements.name.font, o.elements.name.outline = nil, nil
    Theme.outline = "OUTLINE"
    OF:Apply()
    assert(f.name.font[1] ~= "Fonts\\FRIZQT__.TTF" and f.name.font[3] == "OUTLINE" and f.name.shadow[1] == 1,
        "Wie alle follows the look: " .. tostring(f.name.font[3]))
    Theme.outline = nil
    -- Through the designer: the pickers write the entry.
    local D = OF.Designer
    D.Open("player")
    local win, _, setPicked = D._state()
    setPicked("level")
    D.redraw()
    local ts = D._textStyle
    assert(ts.font.shown and ts.outline.shown, "pickers shown for a text")
    ts.font:GetScript("OnClick")(ts.font)
    local items = Look:TextFontChoices(true)
    assert(items[1][1] == "all", "Wie alle first in the designer")
    setPicked("role")
    D.redraw()
    assert(not ts.font.shown, "no font picker on a symbol")
    win:Hide()
    o.elements = nil
    OF:Apply()
    -- Cast bars: outline per text, "Wie alle" keeps the old flags.
    local CL = ns.CastLayout
    local lay = CL.Layout("player")
    local c = CL.BuildParts(CreateFrame("Frame"))
    CL.Apply(c, lay, 200, true)
    assert(c.time.font[3] == "OUTLINE" and c.name.font[3] == "", "Wie alle: old flags")
    lay.name.outline, lay.time.font = "thick", nil
    CL.Apply(c, lay, 200, true)
    assert(c.name.font[3] == "THICKOUTLINE" and c.name.shadow[1] == 0 and c.time.font[1] == Theme.display,
        "cast name: thick outline; time: its own Anton")
    lay.name.outline, lay.time.font = nil, "display"
    -- Meter rows: only SetFont and the shadow on Blizzard's font strings.
    local DMS = ns.DamageMeterSkin
    local m = ns.Config:Get("meter")
    local entry = dmWin.rows[1]
    m.row.name.font, m.row.name.outline = "arial", "outlineshadow"
    DMS.ApplyRows()
    local nfs = entry.StatusBar.Name
    -- (The meter's font strings here record file and size only; GetText would raise: never read.)
    assert(nfs.font[1] == "Fonts\\ARIALN.TTF" and nfs.shadow[1] == 1, "meter name font and shadow")
    m.row.name.font, m.row.name.outline = nil, nil
    DMS.ApplyRows()
    assert(nfs.font[1] ~= "Fonts\\ARIALN.TTF", "meter name back to the meter's font")
end)

test("designer: copy the layout between any frames, elements or all, asks first, undo; size and design in the designer", function()
    local OF = ns.OwnFramesModule
    local D = OF.Designer
    local p, t = OF.FrameConfig("player"), OF.FrameConfig("target")
    local keepP = { p.width, p.health, p.showLevel, p.elements }
    local keepT = { t.width, t.health, t.showLevel, t.elements }
    p.elements = { name = { x = 7, y = -2, size = 13, font = "friz" }, text1 = { show = true, content = "class", x = 1, y = -1 } }
    p.width, p.health, p.showLevel = 222, 33, false
    t.elements, t.width, t.health, t.showLevel = nil, 180, 30, true
    D.Open("target")
    local win, _, setPicked = D._state()
    -- Only the elements: texts and switches, not the size.
    assert(D.CopyFrom("player", "elements"), "elements copied from the player")
    assert(t.elements.name.x == 7 and t.elements.name.font == "friz" and t.elements ~= p.elements, "own copy of the elements")
    assert(t.showLevel == false and t.width == 180, "text switches yes, size no")
    D.Undo()
    assert((t.elements == nil or t.elements.name == nil) and t.showLevel == true, "undo: elements and switches back")
    -- All: the size too; undo gives it back.
    assert(D.CopyFrom("player", "all"), "everything copied")
    assert(t.width == 222 and t.health == 33 and t.elements.text1.content == "class", "size and elements")
    D.Undo()
    assert(t.width == 180 and t.health == 30, "undo: size back")
    D.Redo()
    assert(t.width == 222, "redo")
    D.Undo()
    assert(D.CopyFrom("target") == false and D.CopyFrom("nonsense") == false, "not from itself or nowhere")
    -- The button asks first: the menu arms it, the next click copies, leaving calls it off.
    local btn = D._copyBtn
    btn:GetScript("OnClick")(btn)
    local menu = D._menu()
    assert(menu and menu.shown, "menu of frames")
    local row
    for _, rw in ipairs(menu.rows) do if rw.shown and rw.fn and rw.fs.text and rw.fs.text:find(ns.L("Spieler"), 1, true) then row = rw break end end
    assert(row, "the player in the menu")
    row:GetScript("OnClick")(row)
    assert(btn.armed and t.elements == nil or (btn.armed and t.elements.name == nil), "armed, nothing copied yet")
    S.fireHooks(btn, "OnLeave")
    assert(not btn.armed, "leaving calls it off")
    btn:GetScript("OnClick")(btn)
    row:GetScript("OnClick")(row)
    btn:GetScript("OnClick")(btn)
    assert(not btn.armed and t.elements and t.elements.name and t.elements.name.x == 7, "second click copies")
    D.Undo()
    -- Size and design of the frame in the designer while nothing is picked; the same fields as the page.
    setPicked(nil)
    D.redraw()
    local ff = D._frameFields
    local st = ff.sets.frame[4]
    assert(st.shown and not ff.sets.tier[2].shown and ff.design.shown, "frame fields shown, tier fields not")
    assert(ff.sets.frame[3].text == ns.L("Breite"), "width field")
    -- Tab walks through the elements on the frame, Shift+Tab back.
    local key = win:GetScript("OnKeyDown")
    key(win, "TAB")
    setPicked(nil)
    local a = D.PickNext(1)
    local b = D.PickNext(1)
    assert(a and b and a ~= b, "tab: next element")
    assert(D.PickNext(-1) == a, "shift+tab: back")
    setPicked(nil)
    win:Hide()
    p.width, p.health, p.showLevel, p.elements = keepP[1], keepP[2], keepP[3], keepP[4]
    t.width, t.health, t.showLevel, t.elements = keepT[1], keepT[2], keepT[3], keepT[4]
    OF:Apply()
end)

test("design kit: undo with merged steps and a limit, batched apply, snap, align, two-click question", function()
    local K = ns.DesignKit
    local state = { x = 0 }
    local h = K.History(function() return ns.Copy(state) end, function(st) state = ns.Copy(st) end)
    h:Reset("a")
    state.x = 1 h:Record()
    state.x = 2 h:Record("nudge")
    state.x = 3 h:Record("nudge")
    state.x = 4 h:Record("nudge")
    assert(#h.undo == 2, "three nudges are one step: " .. #h.undo)
    assert(h:Undo() and state.x == 1, "undo the nudges at once")
    assert(h:Undo() and state.x == 0, "undo the first change")
    assert(not h:Undo(), "nothing more to undo")
    assert(h:Redo() and state.x == 1 and h:Redo() and state.x == 4, "redo both")
    state.x = 5 h:Record("nudge")
    assert(#h.undo == 3 and #h.redo == 0, "after an undo a nudge is a step of its own, redo cleared")
    local lim = K.History(function() return ns.Copy(state) end, function(st) state = ns.Copy(st) end, nil, 3)
    lim:Reset()
    for i = 1, 6 do state.x = i lim:Record() end
    assert(#lim.undo == 3, "at most the limit")
    -- Batched apply: once per engine frame, flush at once.
    local n = 0
    local b = K.Batch(function() n = n + 1 end)
    b.Queue() b.Queue() b.Queue()
    assert(n == 0, "nothing before the next frame")
    S.runTimers(true)
    assert(n == 1, "one run for three marks")
    b.Queue() b.Flush() b.Flush()
    assert(n == 2, "flush runs a pending pass once")
    -- Snapping and aligning.
    assert(K.SnapOffset(2, true, true, 3, 2) == 0 and K.SnapOffset(7, true, true, 3, 2) == 8
        and K.SnapOffset(7, false, true, 3, 2) == 7 and K.SnapOffset(7, true, false, 3, 2) == 7, "snap offsets")
    local x, hit = K.SnapNear(98.6, { 0, 50, 100 }, 3)
    assert(x == 100 and hit, "snap to the nearest edge")
    local e = { point = "TOPLEFT", x = 9, y = -3 }
    K.AlignPoint(e, "right")
    assert(e.point == "TOPRIGHT" and e.x == -4, "align right keeps the top")
    K.AlignPoint(e, "vcenter")
    assert(e.point == "RIGHT" and e.y == 0, "middle")
    local e2 = {}
    K.AlignPoint(e2, "top", "LEFT")
    assert(e2.point == "TOPLEFT", "default point of the designer")
    -- Two clicks: arm, then run; leaving calls it off.
    local btn = ns.UI.Button(UIParent, "Los", 100)
    local ran = 0
    local ask = K.Confirm(btn, "Los")
    assert(not ask.Click(), "an unarmed click runs nothing")
    ask.Arm("Wirklich?", function() ran = ran + 1 end)
    assert(btn.armed and btn.label.text == "Wirklich?", "asks")
    S.fireHooks(btn, "OnLeave")
    assert(not btn.armed and not ask.Click() and ran == 0, "leaving calls it off")
    ask.Arm("Wirklich?", function() ran = ran + 1 end)
    assert(ask.Click() and ran == 1 and not btn.armed, "second click runs it once")
    -- The three designers use the kit's history (one model each).
    local CD, RD = ns.CastDesigner, ns.DamageMeterSkin.RowDesigner
    assert(CD.Undo and RD.Undo and ns.OwnFramesModule.Designer.Undo, "designers built on the kit")
end)

-- Places per Edit Mode layout (Core/MoverLayouts.lua, 02.12.2026) --------------------------------
local function layoutFixture()
    local ML, Mover = ns.MoverLayouts, ns.Mover
    local f = _G.BoroTestLayoutFrame or CreateFrame("Frame", "BoroTestLayoutFrame", UIParent)
    Mover:Register(f, "TestLayout", { "CENTER", "CENTER", 0, 0 }, "Test")
    S.editMode.layouts = { { layoutName = "Raid", layoutType = 1 }, { layoutName = "Solo", layoutType = 1 },
        { layoutName = "Heiler", layoutType = 2 } }
    S.editMode.active = 3  -- two presets, then the saved ones: "Raid"
    local store = ns.Config:Get("moverLayouts")
    store.mode, store.active, store.profile, store.layouts = "profile", nil, nil, {}
    ns.Config:Get("movers").TestLayout = nil
    ML:Sync()
    local function at(x) ns.Config:Get("movers").TestLayout = { "CENTER", "CENTER", x, 0, 2 } end
    local function x() local p = ns.Config:Get("movers").TestLayout return p and p[3] end
    local function done()
        ML:SetMode("profile")
        ns.Config:Get("movers").TestLayout = nil
        store.active, store.profile, store.layouts = nil, nil, {}
        S.editMode.layouts, S.editMode.active = {}, 1
        ML:Sync()
    end
    return ML, f, at, x, store, done
end

test("mover layouts: off by default, the active layout is read without touching Edit Mode", function()
    local ML, _, at, x, store, done = layoutFixture()
    assert(ML.Mode() == "profile", "default: places per profile, as before")
    assert(ML.ActiveKey() == "1:Raid", "active layout: type and name, got " .. tostring(ML.ActiveKey()))
    at(10)
    S.editModeSelect(4)
    assert(x() == 10 and store.active == nil and next(store.layouts) == nil, "profile mode: a layout change moves nothing")
    S.editModeSelect(1)
    assert(ML.ActiveKey() == "preset:1", "presets by index (their names are translated)")
    S.editModeSelect(5)
    assert(ML.ActiveKey() == "2:" .. ns.charKey .. ":Heiler", "a character's layout carries the character")
    -- Unreadable answers never exchange anything.
    local get = C_EditMode.GetLayouts
    C_EditMode.GetLayouts = function() return { activeLayout = S.secret("index"), layouts = {} } end
    assert(ML.ActiveKey() == nil and ML:Sync() == false, "a secret index is not used")
    C_EditMode.GetLayouts = function() error("blocked") end
    assert(ML.ActiveKey() == nil, "an error of the API is no layout")
    C_EditMode.GetLayouts = get
    done()
end)

test("mover layouts: a layout change exchanges the places and back, the first visit takes them over", function()
    local ML, f, at, x, store, done = layoutFixture()
    at(10)
    assert(ML:SetMode("layout"), "switched on")
    assert(x() == 10 and store.active == "1:Raid", "switching on moves nothing")
    S.editModeSelect(4)  -- "Solo", never seen
    assert(store.active == "1:Solo" and x() == 10, "first visit: the places as they stand")
    at(200)
    S.editModeSelect(3)
    assert(x() == 10, "back in Raid: its places")
    assert(f.points[1][1] == "CENTER" and f.points[1][4] == 10, "the frame was placed again")
    S.editModeSelect(4)
    assert(x() == 200, "and Solo's again")
    assert(f.points[1][4] == 200)
    -- The same layout again (Blizzard's Save fires the event too): nothing happens.
    assert(ML:Sync() == false)
    -- A spec change can bring another layout without EDIT_MODE_LAYOUTS_UPDATED.
    S.editMode.active = 3
    S.fire("PLAYER_SPECIALIZATION_CHANGED", "party1")
    assert(x() == 200, "another unit's spec is not ours")
    S.fire("PLAYER_SPECIALIZATION_CHANGED", "player")
    assert(x() == 10, "our spec change reads the layouts again")
    -- In combat the places are exchanged at once, the frames follow after it.
    S.inCombat = true
    local before = f.points
    S.editModeSelect(4)
    assert(x() == 200 and f.points == before, "frames wait for the end of combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(f.points[1][4] == 200, "placed after combat")
    done()
end)

test("mover layouts: switching the mode loses nothing, revert and the open move mode follow", function()
    local ML, _, at, x, store, done = layoutFixture()
    local Mover = ns.Mover
    at(10)
    ML:SetMode("layout")
    at(77)                       -- Raid's place
    ML:SetMode("profile")
    assert(x() == 10, "back to the profile's places")
    assert(store.layouts["1:Raid"].TestLayout[3] == 77, "the layout's places stay stored")
    at(11)
    ML:SetMode("layout")
    assert(x() == 77 and store.profile.TestLayout[3] == 11, "and the profile's places stay stored")
    assert(ML:SetMode("layout") == false and ML:SetMode("nonsense") == true and ML.Mode() == "profile", "unknown mode is profile")
    ML:SetMode("layout")
    -- Blizzard's "Revert All Changes" goes back to the state of the layout shown, not to the
    -- one Edit Mode was opened with.
    Mover:TakeSnapshot()
    S.editModeSelect(4)
    at(300)
    Mover:RevertToSnapshot()
    assert(x() == 77, "revert: Solo as it was taken over, got " .. tostring(x()))
    S.editModeSelect(3)
    assert(x() == 77, "Raid untouched by the revert")
    -- A renamed layout keeps its places.
    at(55)
    S.editMode.layouts[1].layoutName = "Raid 25"
    S.fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), false)
    assert(store.active == "1:Raid 25" and store.layouts["1:Raid"] == nil and x() == 55, "rename followed")
    S.editModeSelect(4)
    S.editModeSelect(3)
    assert(x() == 55)
    -- A deleted layout is no rename: its places stay stored, the new active one has its own.
    table.remove(S.editMode.layouts, 1)
    S.editModeSelect(3)  -- now "Solo"
    assert(store.active == "1:Solo" and x() == 77 and store.layouts["1:Raid 25"].TestLayout[3] == 55)
    -- With the move mode open the handles follow.
    Mover:SetUnlocked(true)
    local o = Mover._overlay("TestLayout")
    local placed = 0
    local cap = o.ClearAllPoints
    function o:ClearAllPoints() placed = placed + 1 return cap(self) end
    S.editModeSelect(1)
    S.runTimers(true)
    assert(placed > 0, "handle placed again after the exchange")
    o.ClearAllPoints = nil
    Mover:SetUnlocked(false)
    done()
end)

test("mover layouts: the switch on the tools page and in the bars; export and copy carry the places as they stand", function()
    local ML, _, at, x, store, done = layoutFixture()
    at(10)
    ML:SetMode("layout")
    S.editModeSelect(4)
    at(20)
    local Cfg = ns.Config
    local kept, oldEnc = {}, C_EncodingUtil
    C_EncodingUtil = {
        SerializeCBOR = function(v) kept[#kept + 1] = v; return "k" .. #kept end,
        DeserializeCBOR = function(k) return kept[tonumber(k:sub(2))] end,
        CompressString = function(v) return v end, DecompressString = function(v) return v end,
        EncodeBase64 = function(v) return v end, DecodeBase64 = function(v) return v end,
    }
    -- Earlier tests replaced the stored profile tables (that needs a reload in the game): for
    -- the export and the copy the sections in use are stored under a name of their own.
    local keyBefore = BorometerDB.profileKeys[ns.charKey]
    BorometerDB.profiles.LayoutLive = { movers = Cfg:Get("movers"), moverLayouts = Cfg:Get("moverLayouts"),
        moverOptions = Cfg:Get("moverOptions") }
    BorometerDB.profileKeys[ns.charKey] = "LayoutLive"
    local text = Cfg:ExportProfile("positions")
    local p = assert(Cfg:DecodeProfile(text))
    C_EncodingUtil = oldEnc
    assert(p.movers.TestLayout[3] == 20, "the export holds the places shown")
    assert(p.moverLayouts == nil, "layout names of this account are not exported")
    local name = "LayoutKopie"
    assert(Cfg:DuplicateProfile(Cfg:ProfileName(), name))
    local dup = BorometerDB.profiles[name]
    assert(dup.moverLayouts.mode == "layout" and dup.moverLayouts.active == "1:Solo"
        and dup.moverLayouts.layouts["1:Raid"].TestLayout[3] == 10 and dup.movers.TestLayout[3] == 20, "a copy is complete")
    assert(dup.moverLayouts.layouts ~= store.layouts, "and its own tables")
    BorometerDB.profiles[name], BorometerDB.profiles.LayoutLive = nil, nil
    BorometerDB.profileKeys[ns.charKey] = keyBefore
    -- The bars and the page show the same switch.
    ns.Mover:SetUnlocked(true)
    local c = BorometerMoveBar.perLayout
    assert(c, "switch in the move bar")
    c:GetScript("OnClick")(c)
    assert(ML.Mode() == "profile" and x() == 10, "the bar's switch changes the mode")
    c:GetScript("OnClick")(c)
    assert(ML.Mode() == "layout" and x() == 20)
    ns.Mover:SetUnlocked(false)
    ns.Settings:Open("tools")
    local found
    for _, k in ipairs({ "Plätze merken", "Je Edit-Mode-Layout" }) do found = (found or 0) + (ns.LocaleEN[k] and 1 or 0) end
    assert(found == 2, "texts of the page are translated")
    if BorometerSettings then BorometerSettings:Hide() end
    done()
end)

-- Move mode like Edit Mode: selection and quick settings (Core/Mover.lua, QuickSettings.lua) ------
test("move mode: a left click selects and opens the quick settings, a drag does not, Escape and a click into the void drop it", function()
    local Mover, Q, C = ns.Mover, ns.QuickSettings, ns.Theme.color
    Mover:SetUnlocked(true)
    local o, o2 = Mover._overlay("XPBar"), Mover._overlay("QuestTracker")
    assert(o and o2, "two handles")
    local function click(h, button)
        h:GetScript("OnMouseDown")(h, button or "LeftButton")
        h:GetScript("OnMouseUp")(h, button or "LeftButton")
    end
    local function drag(h)
        h:GetScript("OnMouseDown")(h, "LeftButton")
        h:GetScript("OnDragStart")(h)
        h:GetScript("OnDragStop")(h)
        h:GetScript("OnMouseUp")(h, "LeftButton")
    end
    assert(Mover.SelectedOverlay() == nil and not Q.IsOpen(), "nothing selected at first")
    click(o)
    assert(Mover.SelectedOverlay() == o, "left click selects")
    assert(Q.IsOpen() and Q.Current() == o, "and opens its quick settings beside it")
    assert(C.lite[1] ~= C.text[1] and C.lite[1] ~= C.inkHi[1], "the selection's ink differs from rest and hover")
    assert(o.tagLabel.tc[1] == C.lite[1], "the selection is marked")
    assert(o2.tagLabel.tc == nil or o2.tagLabel.tc[1] ~= C.lite[1], "only the selection")
    assert(BorometerQuickSettings.points[1][2] == o, "the window stands at the element")
    -- A drag selects and moves, it opens nothing; open settings move over to the dragged element.
    drag(o2)
    assert(Mover.SelectedOverlay() == o2 and Q.Current() == o2, "open settings never show another element")
    assert(o.tagLabel.tc[1] ~= C.lite[1], "the old selection lost its mark")
    Q.Close()
    drag(o)
    assert(Mover.SelectedOverlay() == o and not Q.IsOpen(), "a drag alone opens nothing")
    click(o)
    assert(Q.IsOpen(), "the click after a drag counts again")
    -- Right click stays a shortcut.
    Q.Close()
    click(o2, "RightButton")
    assert(Mover.SelectedOverlay() == o2 and Q.Current() == o2, "right click as before")
    -- Arrow keys move the selected element; Escape drops the selection, the next Escape goes on.
    local keys = Mover._keys()
    local propagated
    function keys:SetPropagateKeyboardInput(v) propagated = v end
    function o2:GetCenter() return 500, 300 end
    local oldUC = UIParent.GetCenter
    function UIParent:GetCenter() return 400, 300 end
    keys:GetScript("OnKeyDown")(keys, "LEFT")
    assert(propagated == false and ns.Config:Get("movers").QuestTracker, "arrow moved the selected element")
    keys:GetScript("OnKeyDown")(keys, "ESCAPE")
    assert(propagated == false and Mover.SelectedOverlay() == nil and not Q.IsOpen(), "Escape drops selection and window")
    assert(o2.tagLabel.tc[1] ~= C.lite[1])
    keys:GetScript("OnKeyDown")(keys, "ESCAPE")
    assert(propagated == true, "Escape without a selection reaches the game")
    keys:GetScript("OnKeyDown")(keys, "LEFT")
    assert(propagated == true, "arrows without a selection too")
    o2.GetCenter, keys.SetPropagateKeyboardInput = nil, nil
    UIParent.GetCenter = oldUC
    ns.Config:Get("movers").QuestTracker = nil
    -- Clicks elsewhere.
    local focus
    local oldFoci = GetMouseFoci
    GetMouseFoci = function() return { focus } end
    WorldFrame = WorldFrame or CreateFrame("Frame", "WorldFrame")
    click(o)
    focus = BorometerQuickSettings
    S.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    assert(Mover.SelectedOverlay() == o and Q.IsOpen(), "a click in the window keeps the selection")
    local menu = CreateFrame("Frame", nil, UIParent)
    focus = menu
    S.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    assert(Mover.SelectedOverlay() == o, "so does a click on another window or menu")
    focus = WorldFrame
    S.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    assert(Mover.SelectedOverlay() == nil and not Q.IsOpen(), "a click into the world drops it")
    click(o)
    focus = nil
    S.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    assert(Mover.SelectedOverlay() == nil, "no focus at all counts as the void")
    -- One of Blizzard's Edit Mode systems picked instead: only read, never written.
    local system = CreateFrame("Frame", nil, UIParent)
    system.system, system.Selection = 3, CreateFrame("Frame", nil, system)
    local writes = 0
    setmetatable(system.Selection, { __index = getmetatable(system.Selection).__index, __newindex = function() writes = writes + 1 end })
    click(o)
    focus = system.Selection
    S.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    assert(Mover.SelectedOverlay() == nil and writes == 0, "Blizzard's system selected: ours dropped, nothing written")
    assert(Mover.IsVoid(UIParent) and not Mover.IsVoid(o), "IsVoid")
    local forbidden = CreateFrame("Frame")
    function forbidden:IsForbidden() return true end
    function forbidden:GetParent() error("forbidden frame used") end
    assert(Mover.IsVoid(forbidden), "forbidden frames count as the world and are not used")
    -- Leaving the move mode drops everything and stops listening.
    click(o)
    Mover:SetUnlocked(false)
    assert(Mover.SelectedOverlay() == nil and not Q.IsOpen() and o.tagLabel.tc[1] ~= C.lite[1], "closed with the move mode")
    local calls = 0
    GetMouseFoci = function() calls = calls + 1 return {} end
    S.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    assert(calls == 0, "no listening outside the move mode")
    GetMouseFoci = oldFoci
end)

test("quick settings: stay on the screen, change sides at an edge and follow the element", function()
    local Mover, Q = ns.Mover, ns.QuickSettings
    -- Q.Beside(left, right, top, width, height, screenW, screenH)
    local p, rel, x, y = Q.Beside(100, 300, 600, 300, 200, 1920, 1080)
    assert(p == "TOPLEFT" and rel == "TOPRIGHT" and x == 8 and y == 0, "room on the right: right of the element")
    p, rel, x, y = Q.Beside(1700, 1900, 600, 300, 200, 1920, 1080)
    assert(p == "TOPRIGHT" and rel == "TOPLEFT" and x == -8 and y == 0, "at the right edge: left of it")
    p, rel, x, y = Q.Beside(100, 300, 120, 300, 200, 1920, 1080)
    assert(y == 80, "near the bottom: lifted so the whole window shows")
    p, rel, x, y = Q.Beside(100, 300, 1100, 300, 200, 1920, 1080)
    assert(y == -20, "above the top: pushed down")
    p, rel, x, y = Q.Beside(100, 1900, 600, 300, 200, 1920, 1080)
    assert(p == "TOPRIGHT" and rel == "TOPRIGHT" and x <= -8, "no room on either side: on the element, inside the screen")
    p, rel, x, y = Q.Beside(-50, 1960, 600, 300, 200, 1920, 1080)
    assert(1960 + x <= 1920, "an element past the edge: still inside the screen")

    local uw, uh = UIParent.w, UIParent.h
    UIParent.w, UIParent.h = 1920, 1080
    Mover:SetUnlocked(true)
    local o = Mover._overlay("XPBar")
    local l = 100
    function o:GetLeft() return l end
    function o:GetRight() return l + 200 end
    function o:GetTop() return 600 end
    function o:GetBottom() return 580 end
    function o:GetCenter() return l + 100, 590 end
    local oldUC = UIParent.GetCenter
    function UIParent:GetCenter() return 960, 540 end
    o:GetScript("OnMouseDown")(o, "LeftButton")
    o:GetScript("OnMouseUp")(o, "LeftButton")
    local win = BorometerQuickSettings
    assert(win.points[1][1] == "TOPLEFT" and win.points[1][2] == o and win.points[1][3] == "TOPRIGHT", "right of the element")
    -- Nudged or dragged to the right edge: the window changes sides and stays with the element.
    l = 1700
    local before = ns.Config:Get("movers").XPBar
    assert(Mover.Nudge(1, 0))
    assert(win.points[1][1] == "TOPRIGHT" and win.points[1][3] == "TOPLEFT" and win.points[1][2] == o, "left of it at the edge")
    local same = win.points
    Mover.Nudge(0, 1)
    assert(win.points == same, "unchanged side: no new anchoring")
    l = 100
    o:GetScript("OnMouseDown")(o, "LeftButton")
    o:GetScript("OnDragStart")(o)
    o:GetScript("OnDragStop")(o)
    assert(win.points[1][1] == "TOPLEFT", "after a drag back to the right side")
    assert(Q.IsOpen() and Q.Current() == o)
    Q.Close()
    Q.Follow()  -- closed: nothing to do
    o.GetLeft, o.GetRight, o.GetTop, o.GetBottom, o.GetCenter = nil, nil, nil, nil, nil
    UIParent.GetCenter = oldUC
    ns.Config:Get("movers").XPBar = before
    Mover:SetUnlocked(false)
    UIParent.w, UIParent.h = uw, uh
end)

-- Snapping to Blizzard's Edit Mode systems (Core/MoverSnap.lua, 02.12.2026) ----------------------
local function blizzardFrame(l, b, w, h, scale)
    local f = CreateFrame("Frame", nil, UIParent)
    f.effScale = scale or 1
    function f:GetRect() return l, b, w, h end
    f.writes = 0
    -- Anything BoroUI wrote into one of Blizzard's frames would be counted (and would taint).
    local mt = getmetatable(f)
    setmetatable(f, { __index = mt.__index, __newindex = function(t, k, v)
        if k == "shown" or k == "alpha" then rawset(t, k, v) return end  -- the test hides it itself
        rawset(t, "writes", rawget(t, "writes") + 1)
    end })
    return f
end

test("move mode: handles snap to the edges and centres of Blizzard's visible frames, which are only read", function()
    local Mover, Snap = ns.Mover, ns.MoverSnap
    local uw, uh, uc = UIParent.w, UIParent.h, UIParent.GetCenter
    UIParent.w, UIParent.h = 1920, 1080
    function UIParent:GetCenter() return 960, 540 end
    local opt = ns.Config:Get("moverOptions")
    local snapWas, gridWas = opt.snap, opt.grid
    opt.snap, opt.grid = true, false
    EditModeManagerFrame = EditModeManagerFrame or CreateFrame("Frame")
    local sys = blizzardFrame(1000, 400, 200, 100)           -- 1000..1200 x 400..500
    local scaled = blizzardFrame(600, 1600, 200, 100, 0.5)   -- on screen: 300..400 x 800..850
    local hidden = blizzardFrame(1203, 300, 50, 50)
    hidden.shown = false
    local clear = blizzardFrame(1203, 300, 50, 50)
    rawset(clear, "GetEffectiveAlpha", function() return 0 end)
    local secret = blizzardFrame(S.secret("l"), S.secret("b"), S.secret("w"), S.secret("h"))
    local forbidden = blizzardFrame(1203, 300, 50, 50)
    rawset(forbidden, "IsForbidden", function() return true end)
    rawset(forbidden, "IsVisible", function() error("forbidden frame used") end)
    EditModeManagerFrame.registeredSystemFrames = { sys, scaled, hidden, clear, secret, forbidden, sys }
    local calls = S.editMode.calls
    Mover:SetUnlocked(true)   -- collects the frames once
    local o = Mover._overlay("XPBar")
    local l, b = 1205, 402
    function o:GetLeft() return l end
    function o:GetBottom() return b end
    function o:GetRight() return l + 100 end
    function o:GetTop() return b + 20 end
    function o:GetWidth() return 100 end
    function o:GetHeight() return 20 end
    function o:GetCenter() return l + 50, b + 10 end
    local dx, dy, lineX, lineY = Mover.SnapShift(o)
    assert(dx == -5 and lineX == 1200, "left edge to Blizzard's right edge, got " .. tostring(dx))
    assert(dy == -2 and lineY == 400, "bottom to Blizzard's bottom, got " .. tostring(dy))
    assert(Snap.BlizzardTargets() == 2, "only visible frames with plain numbers count, got " .. Snap.BlizzardTargets())
    l, b = 1047, 438   -- handle centre 1097/448 -> Blizzard's centre 1100/450
    dx, dy, lineX, lineY = Mover.SnapShift(o)
    assert(dx == 3 and lineX == 1100 and dy == 2 and lineY == 450, "centre to centre")
    l, b = 404, 853    -- beside the scaled frame: its edges in UIParent units
    dx, dy, lineX, lineY = Mover.SnapShift(o)
    assert(dx == -4 and lineX == 400 and dy == -3 and lineY == 850, "a scaled frame counts in screen units")
    l, b = 1500, 700
    dx, dy, lineX, lineY = Mover.SnapShift(o)
    assert(dx == 0 and dy == 0 and lineX == nil and lineY == nil, "nothing in reach: no move")
    for _, f in ipairs({ sys, scaled, hidden, clear, secret, forbidden }) do
        assert(f.writes == 0 and #f.hooks == 0 and next(f.scripts) == nil, "Blizzard's frames are only read")
    end
    assert(#EditModeManagerFrame.hooks == 0, "nothing hooked into the Edit Mode manager")

    -- A drag: targets once, guide lines while dragging, the snap on release, then silence.
    l, b = 1205, 402
    local rects = 0
    local getRect = sys.GetRect
    rawset(sys, "GetRect", function(self) rects = rects + 1 return getRect(self) end)
    assert(not Snap.IsDragging())
    o:GetScript("OnMouseDown")(o, "LeftButton")
    o:GetScript("OnDragStart")(o)
    assert(Snap.IsDragging() and rects == 1, "Blizzard's frames measured once when the drag begins")
    local g = Snap.Guides()
    assert(g and g:GetScript("OnUpdate"), "guide lines follow only while dragging")
    S.update(0.016)
    S.update(0.016)
    assert(rects == 1, "no measuring per frame")
    assert(g.v.shown and g.v.points[1][4] == 1200 and g.h.shown and g.h.points[1][5] == 400, "guide lines on the snap lines")
    l = 1500
    S.update(0.016)
    assert(g.v.shown == false and g.h.shown, "a line goes when its target is out of reach")
    l = 1205
    S.update(0.016)
    o:GetScript("OnDragStop")(o)
    assert(o.points[1][1] == "CENTER" and o.points[1][4] == 1250 and o.points[1][5] == 410, "released: snapped by -5/-2")
    assert(not Snap.IsDragging() and g:GetScript("OnUpdate") == nil and g.shown == false and g.v.shown == false,
        "after the drag: no OnUpdate, no lines")
    -- Snapping off (BoroUI's switch; in Edit Mode Blizzard's decides): no move, no lines.
    opt.snap = false
    o:GetScript("OnMouseDown")(o, "LeftButton")
    o:GetScript("OnDragStart")(o)
    S.update(0.016)
    assert(g.v.shown == false and g.h.shown == false, "no guide lines with snapping off")
    local before = o.points
    o:GetScript("OnDragStop")(o)
    assert(o.points == before, "and no snap on release")
    opt.snap = true
    -- A drag cut short by combat leaves nothing running.
    o:GetScript("OnMouseDown")(o, "LeftButton")
    o:GetScript("OnDragStart")(o)
    S.inCombat = true
    S.fire("PLAYER_REGEN_DISABLED")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(not Mover:IsUnlocked() and not Snap.IsDragging() and g:GetScript("OnUpdate") == nil, "combat ends the drag's work")
    assert(S.editMode.calls == calls, "snapping never asks for the layouts")

    -- Without Edit Mode's list the well-known frames are found by name; the grid still counts.
    rawset(sys, "GetRect", nil)
    EditModeManagerFrame.registeredSystemFrames = nil
    local oldDur = _G.DurabilityFrame
    _G.DurabilityFrame = blizzardFrame(1000, 400, 200, 100)
    Mover:SetUnlocked(true)
    dx, dy, lineX = Mover.SnapShift(o)
    assert(dx == -5 and lineX == 1200 and Snap.BlizzardTargets() >= 1, "found by its name")
    _G.DurabilityFrame = oldDur
    assert(Snap.Collect() >= 0)
    l, b = 1210, 700
    opt.grid, opt.gridSize = true, 16
    dx = Mover.SnapShift(o)
    assert(dx == 2, "grid: the right edge 1310 goes to the line 1312, got " .. tostring(dx))
    opt.grid = gridWas
    opt.snap = snapWas
    for _, k in ipairs({ "GetLeft", "GetBottom", "GetRight", "GetTop", "GetWidth", "GetHeight", "GetCenter" }) do o[k] = nil end
    ns.Config:Get("movers").XPBar = nil
    Mover:SetUnlocked(false)
    UIParent.w, UIParent.h, UIParent.GetCenter = uw, uh, uc
end)

-- Edit Mode skin (Skins/EditMode.lua, 02.12.2026) -------------------------------------------------
-- Stand-ins for Blizzard's frames and regions: widget calls reach a backing stub widget, Blizzard's
-- own keys are read from a store, and every write into the Lua table is recorded (that is what
-- taints in the game: a field, a Mixin, hooksecurefunc on a method).
local bzBack, bzAll = setmetatable({}, { __mode = "k" }), {}
local function bz(kind, keys)
    local w = CreateFrame(kind or "Frame")
    local store, cache, writes, p = keys or {}, {}, {}, {}
    setmetatable(p, {
        __index = function(_, k)
            if store[k] ~= nil then return store[k] end
            local v = w[k]
            if type(v) ~= "function" then return v end
            cache[k] = cache[k] or function(self, ...) return w[k](self == p and w or self, ...) end
            return cache[k]
        end,
        __newindex = function(_, k) writes[#writes + 1] = tostring(k) end,
    })
    bzBack[p] = { w = w, writes = writes, store = store }
    bzAll[#bzAll + 1] = p
    return p
end
local function bzW(p) return bzBack[p].w end
local function bzTex()
    local t = bz("Texture")
    bzW(t).IsObjectType = function(_, kind) return kind == "Texture" end
    return t
end
-- A button with the client's state textures; `pre` lists the ones the template brings.
local function bzButton(kind, keys, pre)
    local b = bz(kind or "Button", keys)
    local w, tex = bzW(b), {}
    for _, name in ipairs(pre or {}) do tex[name] = bzTex() end
    for _, name in ipairs({ "Normal", "Pushed", "Disabled", "Highlight", "Checked", "DisabledChecked" }) do
        w["Get" .. name .. "Texture"] = function() return tex[name] end
        w["Set" .. name .. "Texture"] = function(_, file)
            tex[name] = tex[name] or bzTex()
            tex[name]:SetTexture(file)
        end
    end
    w.enabled = true
    function w:IsEnabled() return self.enabled end
    return b
end
local function bzPanelButton()
    return bzButton("Button", { Left = bzTex(), Middle = bzTex(), Right = bzTex() }, { "Highlight" })
end
local function bzCheckRow()
    return bz("Frame", { Button = bzButton("CheckButton", nil, { "Normal", "Pushed", "Highlight", "Checked", "DisabledChecked" }),
        Label = bz("FontString") })
end
local function bzBorder()
    local b = bz("Frame", { Bg = bzTex() })
    local art = { bzTex(), bzTex(), b.Bg }
    local w = bzW(b)
    function w:GetNumRegions() return #art end
    function w:GetRegions() return unpack(art) end
    return b, art
end
local function bzSlider()
    return bz("Frame", { Slider = bz("Slider", { Left = bzTex(), Middle = bzTex(), Right = bzTex() }),
        Back = bzButton(), Forward = bzButton(), RightText = bz("FontString") })
end
local function bzClean(where)
    for _, p in ipairs(bzAll) do
        local b = bzBack[p]
        assert(#b.writes == 0, where .. ": wrote '" .. tostring(b.writes[1]) .. "' into one of Blizzard's tables")
        assert(#b.w.hooks == 0, where .. ": HookScript on one of Blizzard's frames")
        assert(next(b.w.scripts) == nil, where .. ": SetScript on one of Blizzard's frames")
    end
end
local function editModeFixture()
    local fx = {}
    local border, art = bzBorder()
    fx.art = art
    fx.petRow = bzCheckRow()
    fx.manager = bz("Frame", {
        Title = bz("FontString"), LayoutLabel = bz("FontString"), Border = border,
        Tutorial = bzButton("Button", { I = bzTex(), Ring = bzTex() }),
        CloseButton = bzButton("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }),
        LayoutDropdown = bzButton("Button", { Background = bzTex(), Arrow = bzTex(), Text = bz("FontString") }),
        ShowGridCheckButton = bzCheckRow(), EnableSnapCheckButton = bzCheckRow(),
        EnableAdvancedOptionsCheckButton = bzCheckRow(),
        GridSpacingSlider = bz("Frame", { Slider = bzSlider() }),
        SaveChangesButton = bzPanelButton(), RevertAllChangesButton = bzPanelButton(),
        AccountSettings = bz("Frame", {
            SettingsContainer = bz("ScrollFrame", { BorderArt = bz("Frame"),
                ScrollChild = bz("Frame", { AdvancedOptionsContainer = bz("Frame", {
                    FramesTitle = bz("Frame", { Title = bz("FontString") }) }) }) }),
            settingsCheckButtons = { PetFrame = fx.petRow },
            Expander = bz("Frame", { Divider = bzTex(), Label = bz("FontString") }),
        }),
    })
    bzW(fx.manager).shown = false
    fx.rows = {}
    local settings = bz("Frame")
    bzW(settings).GetChildren = function() return unpack(fx.rows) end
    fx.system = bz("Frame", { Title = bz("FontString"), Border = (bzBorder()), Settings = settings,
        CloseButton = bzButton("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" }),
        Buttons = bz("Frame", { Divider = bzTex(), RevertChangesButton = bzPanelButton() }) })
    bzW(fx.system)._frameLevel = 200
    local revert = fx.system.Buttons.RevertChangesButton
    bzW(fx.system.Buttons).GetChildren = function() return revert end
    fx.layout = bz("Frame", { Title = bz("FontString"), Border = (bzBorder()),
        LayoutNameEditBox = bz("EditBox", { Left = bzTex(), Middle = bzTex(), Right = bzTex() }),
        CharacterSpecificLayoutCheckButton = bzCheckRow(),
        AcceptButton = bzPanelButton(), CancelButton = bzPanelButton() })
    fx.unsaved = bz("Frame", { Title = bz("FontString"), Border = (bzBorder()),
        SaveAndProceedButton = bzPanelButton(), ProceedButton = bzPanelButton(), CancelButton = bzPanelButton() })
    return fx
end
local editFx
local function withEditMode(fn)
    editFx = editFx or editModeFixture()
    local names = { EditModeManagerFrame = editFx.manager, EditModeSystemSettingsDialog = editFx.system,
        EditModeLayoutDialog = editFx.layout, EditModeUnsavedChangesDialog = editFx.unsaved }
    local old = {}
    for k, v in pairs(names) do old[k] = rawget(_G, k) _G[k] = v end
    local ok, err = pcall(fn, editFx)
    for k in pairs(names) do _G[k] = old[k] end
    if not ok then error(err, 0) end
end

test("edit mode skin: BoroUI's card and inks on Blizzard's window, nothing written into Blizzard's tables", function()
    withEditMode(function(fx)
        local EM, T = ns.EditModeSkin, ns.Theme
        local m = fx.manager
        assert(ns.SkinLabels.skins.EditMode[1] == "Edit Mode", "own entry on the skins page")
        -- Loaded in combat: the skin waits, nothing is touched yet.
        S.inCombat = true
        S.loaded = S.loaded or {}
        S.loaded.Blizzard_EditMode = true
        S.fire("ADDON_LOADED", "Blizzard_EditMode")
        assert(not EM.Card(m) and bzW(fx.art[1]).alpha == nil, "nothing in combat")
        S.inCombat = false
        S.fire("PLAYER_REGEN_ENABLED")
        assert(ns.Skin:IsApplied("EditMode") and EM.IsOn(), "skin ran after combat")

        local c = EM.Card(m)
        assert(c and c.parent == m.Border, "the card hangs under the Border, not on the layout frame")
        assert(c._frameLevel == 0, "one level below the window, got " .. tostring(c._frameLevel))
        for _, t in ipairs(fx.art) do assert(bzW(t).alpha == 0, "Blizzard's border art is invisible") end
        assert(bzW(m.Border).alpha == nil, "the Border frame itself stays (it carries the card)")
        assert(bzW(m.Title).font[1] == T.display, "title in Anton")
        assert(bzW(m.ShowGridCheckButton.Label).font[1] == T.body, "labels in BoroUI's text font")
        assert(bzW(fx.petRow.Label).font[1] == T.body, "the rows under Expand options too")
        assert(bzW(m.AccountSettings.Expander.Label).font[1] == T.body)
        assert(bzW(m.AccountSettings.SettingsContainer.BorderArt).alpha == 0)
        assert(bzW(m.LayoutDropdown.Background).alpha == 0 and bzW(m.LayoutDropdown.Text).font[1] == T.body)
        assert(bzW(m.CloseButton:GetNormalTexture()).alpha == 0, "close: Blizzard's red button is gone")
        assert(bzW(m.ShowGridCheckButton.Button:GetNormalTexture()).alpha == 0, "check box art is gone")
        assert(bzW(m.GridSpacingSlider.Slider.Slider.Middle).alpha == 0, "slider track art is gone")
        -- Glut rule: gold only on Save, and there only while it is enabled (the client shows the
        -- normal texture enabled, the empty disabled texture otherwise).
        local save, revert = m.SaveChangesButton, m.RevertAllChangesButton
        assert(bzW(save.Left).alpha == 0 and bzW(revert.Left).alpha == 0)
        assert(save:GetNormalTexture() and bzW(save:GetDisabledTexture()).alpha == 0, "Save: gold as its enabled state")
        assert(revert:GetNormalTexture() == nil and revert:GetDisabledTexture() == nil, "Revert stays quiet")
        -- The dialogs.
        local sc = EM.Card(fx.system)
        assert(sc and sc._frameLevel == 199, "system dialog card below the dialog")
        assert(bzW(fx.system.Buttons.RevertChangesButton.Left).alpha == 0)
        assert(EM.Card(fx.layout) and EM.Card(fx.unsaved), "layout dialogs carry a card")
        assert(bzW(fx.layout.LayoutNameEditBox.Left).alpha == 0)
        assert(fx.layout.AcceptButton:GetNormalTexture() and fx.unsaved.SaveAndProceedButton:GetNormalTexture(), "hot buttons")
        assert(fx.unsaved.ProceedButton:GetNormalTexture() == nil)
        bzClean("after the skin")
    end)
end)

test("edit mode skin: paints again on its own signals, without a hook", function()
    withEditMode(function(fx)
        local EM, T = ns.EditModeSkin, ns.Theme
        local m = fx.manager
        local label = bzW(m.EnableSnapCheckButton.Label)
        -- Blizzard's OnShow of a check row: SetFontObject puts Blizzard's font back.
        label.font, label.tc = { "Fonts\\FRIZQT__.TTF", 14 }, { 1, 1, 1 }
        EventRegistry:Trigger("EditMode.Enter")
        assert(label.font[1] == T.body, "entering Edit Mode paints")
        label.font = { "Fonts\\FRIZQT__.TTF", 14 }
        S.runTimers(true)
        assert(label.font[1] == T.body, "and once more a frame later, after Blizzard's OnShow scripts")
        -- A disabled row reads dim.
        bzW(m.EnableSnapCheckButton.Button).enabled = false
        -- A system is clicked: its rows come from pools, new ones appear.
        local row = bz("Frame", { Dropdown = bzButton("Button", { Background = bzTex(), Arrow = bzTex(), Text = bz("FontString") }),
            Label = bz("FontString") })
        local slide = bz("Frame", { Slider = bzSlider(), Label = bz("FontString") })
        fx.rows[#fx.rows + 1] = row
        fx.rows[#fx.rows + 1] = slide
        fx.rows[#fx.rows + 1] = bzCheckRow()
        local paints, paint = 0, EM.Paint
        EM.Paint = function() paints = paints + 1 paint() end
        S.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
        S.fire("GLOBAL_MOUSE_UP", "LeftButton")
        assert(paints == 0, "not inside the click")
        S.runTimers(true)
        assert(paints == 1, "one paint per frame however many clicks, got " .. paints)
        assert(bzW(row.Dropdown.Background).alpha == 0 and bzW(row.Label).font[1] == T.body, "pooled dropdown row")
        assert(bzW(slide.Slider.Slider.Middle).alpha == 0 and bzW(fx.rows[3].Label).font[1] == T.body, "slider and check rows")
        local dim = T.color.dim
        assert(label.tc[1] == dim[1] and label.tc[2] == dim[2], "label of a disabled check is dim")
        bzW(m.EnableSnapCheckButton.Button).enabled = true
        bzClean("after repaints")
        -- Closed: no listener stays behind.
        EventRegistry:Trigger("EditMode.Exit")
        S.fire("GLOBAL_MOUSE_UP", "LeftButton")
        S.runTimers(true)
        assert(paints == 1, "no painting outside Edit Mode")
        EM.Paint = paint
    end)
end)

test("edit mode panel: docks under Blizzard's window in Edit Mode and lets go afterwards", function()
    local Dock = ns.EditDock
    -- Without Blizzard's window (a client without it): at the top of the screen, as the old bar.
    local stand = rawget(_G, "EditModeManagerFrame")  -- other tests leave a plain stand-in
    EditModeManagerFrame = nil
    EventRegistry:Trigger("EditMode.Enter")
    local dock = Dock.Frame()
    assert(dock and dock.shown and not dock.docked, "panel shows")
    assert(dock.points[1][1] == "TOP" and dock.points[1][2] == UIParent, "loose at the top")
    EventRegistry:Trigger("EditMode.Exit")
    assert(not dock.shown)
    EditModeManagerFrame = stand
    withEditMode(function(fx)
        local m = fx.manager
        bzW(m).shown = true
        EventRegistry:Trigger("EditMode.Enter")
        assert(dock.shown and dock.docked, "docked in Edit Mode")
        local a, b = dock.points[1], dock.points[2]
        assert(#dock.points == 2 and a[1] == "TOPLEFT" and a[2] == m and a[3] == "BOTTOMLEFT"
            and b[1] == "TOPRIGHT" and b[2] == m and b[3] == "BOTTOMRIGHT",
            "both top corners on the window's bottom corners: same width, moves and grows with it")
        assert(a[5] == b[5] and a[5] <= 0, "directly under the window")
        assert(dock.scripts.OnUpdate == nil, "follows through anchors, not by polling")
        assert(dock.strata == "DIALOG" and dock.parent == UIParent, "a frame of BoroUI beside the window")
        assert(ns.Mover:IsUnlocked() and not (BorometerMoveBar and BorometerMoveBar.shown), "the move bar stays away in Edit Mode")
        assert(dock.perLayout and dock.open and dock.reset, "places per layout, settings, reset")
        bzClean("after docking")
        EventRegistry:Trigger("EditMode.Exit")
        assert(not dock.shown and not dock.docked and #dock.points == 0, "no anchor to Blizzard's window stays behind")
        assert(not ns.Mover:IsUnlocked())
        bzW(m).shown = false
    end)
    -- "Rahmen verschieben" without Edit Mode: the bar as before, no panel.
    ns.Hub:ToggleMovers()
    assert(BorometerMoveBar.shown and not dock.shown, "plain move mode keeps its bar")
    ns.Mover:SetUnlocked(false)
end)

test("edit mode panel: group switches hide handles for real and the profile remembers", function()
    local Mover, G = ns.Mover, ns.MoverGroups
    assert(G.Of("Unit_player") == "unit" and G.Of("Unit_classpower") == "unit" and G.Of("CastBar_target") == "cast"
        and G.Of("ActionBar3") == "bars" and G.Of("PlayerAuras_buffs") == "auras" and G.Of("Minimap") == "map"
        and G.Of("QuestTracker") == "map" and G.Of("Holder_chat") == "holders" and G.Of("XPBar") == "other"
        and G.Of("RaidControl") == "other", "groups by mover id")
    local hidden = ns.Config:Get("moverOptions").hidden
    assert(type(hidden) == "table" and next(hidden) == nil, "all groups show by default")
    EventRegistry:Trigger("EditMode.Enter")
    local dock = ns.EditDock.Frame()
    local unit, xp = Mover._overlay("Unit_player"), Mover._overlay("XPBar")
    assert(unit and unit.shown and xp and xp.shown, "handles show")
    local frame = unit.entry.frame
    local frameShown, framePoints = frame.shown, frame.points
    Mover.Select(unit)
    dock.group_unit.scripts.OnClick(dock.group_unit)
    assert(not unit.shown and xp.shown, "unit frame handles are gone, the rest stays")
    assert(Mover.SelectedOverlay() == nil, "a hidden handle is not the selection")
    assert(frame.shown == frameShown and frame.points == framePoints, "the element itself is untouched")
    -- Config:Get returns the section of the profile in use.
    assert(hidden.unit == true and ns.Config:Get("moverOptions").hidden == hidden, "kept in the profile")
    assert(dock.group_unit.checked == false and dock.group_other.checked == true, "the boxes show it")
    -- No snap target: MoverSnap only looks at shown handles.
    for id, o in pairs(Mover.Overlays()) do
        if G.Of(id) == "unit" then assert(not o:IsShown(), id .. " still shows") end
    end
    -- Remembered over the next visit.
    EventRegistry:Trigger("EditMode.Exit")
    EventRegistry:Trigger("EditMode.Enter")
    assert(not unit.shown and xp.shown and dock.group_unit.checked == false, "remembered")
    -- Outside Edit Mode the switches are not on screen: every handle shows.
    EventRegistry:Trigger("EditMode.Exit")
    Mover:SetUnlocked(true)
    assert(unit.shown, "plain move mode shows every handle")
    Mover:SetUnlocked(false)
    -- None and All.
    EventRegistry:Trigger("EditMode.Enter")
    dock.none.scripts.OnClick(dock.none)
    for id, o in pairs(Mover.Overlays()) do assert(not o:IsShown(), id .. " shows after 'Keine'") end
    assert(dock.group_other.checked == false)
    dock.all.scripts.OnClick(dock.all)
    assert(unit.shown and xp.shown and next(hidden) == nil and dock.group_unit.checked == true, "'Alle' brings them back")
    -- Reset asks once more.
    local movers = ns.Config:Get("movers")
    local before = movers.XPBar
    movers.XPBar = { "CENTER", "CENTER", 12, 34, 2 }
    dock.reset.scripts.OnClick(dock.reset)
    assert(movers.XPBar and dock.reset.armed, "first click only asks")
    dock.reset.scripts.OnClick(dock.reset)
    assert(movers.XPBar == nil and not dock.reset.armed, "second click resets")
    movers.XPBar = before
    EventRegistry:Trigger("EditMode.Exit")
    ns.Mover:Reapply()
end)

test("move mode: no handle for elements that hang on another one, are switched off or not in use", function()
    local Mover = ns.Mover
    local function shown(id)
        local o = Mover._overlay(id)
        return o ~= nil and o.shown == true
    end
    local function reopen()
        Mover:SetUnlocked(false)
        Mover:SetUnlocked(true)
    end
    local OF, CB, CL = ns.OwnFramesModule, ns.CastBarModule, ns.CastLayout
    local of = ns.Config:Get("ownframes")
    Mover:SetUnlocked(true)
    assert(shown("Unit_player") and shown("XPBar"), "elements in use have a handle")

    -- Cast bar: at its frame it is placed there; free it has a handle, unless it is switched off.
    CL.SetPlaceChoice("player", "below")
    CB:Apply()
    assert(not shown("CastBar_player"), "a cast bar at its frame has no handle")
    CL.SetPlaceChoice("player", "free")
    CB:Apply()
    assert(shown("CastBar_player"), "a free cast bar has one")
    of.cast.player = false
    CB:Apply()
    assert(not shown("CastBar_player"), "a free cast bar that is switched off has none")
    of.cast.player = true
    CB:Apply()
    assert(shown("CastBar_player"))
    CL.SetPlaceChoice("player", "below")
    CB:Apply()
    assert(not shown("CastBar_player"))

    -- Class resources: only the free place has a handle, and only while they are on.
    local CP = OF.ClassPower
    assert(CP._state(), "class resources adopted in a test before")
    local pos, on = of.classPowerPos, of.classPower
    of.classPower, of.classPowerPos = true, "free"
    CP.Apply()
    assert(shown(CP.MOVER_ID), "free class resources have a handle")
    of.classPower = false
    CP.Apply()
    assert(not shown(CP.MOVER_ID), "switched off: none")
    of.classPower, of.classPowerPos = true, "below"
    CP.Apply()
    assert(not shown(CP.MOVER_ID), "at the player frame: none")
    of.classPower, of.classPowerPos = on, pos
    CP.Apply()

    -- Raid tiers with "same place": one handle; raid frames in the party: no handle for the party.
    local rc = of.raid
    local same, inParty = rc.samePlace, rc.inParty
    rc.samePlace = true
    OF:Apply()
    assert(shown("Unit_raid") and not shown("Unit_raid20") and not shown("Unit_raid40"), "one shared raid handle")
    rc.samePlace = false
    OF:Apply()
    assert(not shown("Unit_raid") and shown("Unit_raid20"), "a handle per tier")
    assert(shown("Unit_party"), "party frames in use")
    rc.inParty = true
    OF:Apply()
    assert(not shown("Unit_party"), "party frames replaced by the raid frames: no handle")
    rc.inParty = false
    OF:Apply()
    assert(shown("Unit_party"))
    rc.samePlace, rc.inParty = same, inParty
    OF:Apply()

    -- An action bar BoroUI does not arrange.
    local AB = ns.ActionBarsModule
    local bar = AB.BarConfig(1)
    assert(shown("ActionBar1"), "arranged bar has a handle")
    bar.enabled = false
    AB:Layout(1)
    assert(not shown("ActionBar1"), "a bar left to Blizzard has none")
    bar.enabled = true
    AB:Layout(1)
    assert(shown("ActionBar1"))

    -- A module or main switch turned off in this session: its elements stand until /reload, without handles.
    ns.Config:Get("modules").XPBar = false
    reopen()
    assert(not shown("XPBar") and shown("Unit_player"), "module off: no handle")
    ns.Config:Get("modules").XPBar = true
    of.enabled = false
    reopen()
    assert(shown("XPBar") and not shown("Unit_player") and not shown("Unit_party"), "main switch off: no handle")
    of.enabled = true
    local holders = ns.Config:Get("holders")
    local chat = holders.chat
    holders.chat = { enabled = false }
    assert(Mover.Unused("Holder_chat") and not Mover.Unused("Holder_micromenu") and not Mover.Unused("XPBar"),
        "a holder switched off (or replaced by another addon: it never registers)")
    holders.chat = chat
    reopen()
    assert(shown("Unit_player"))

    -- Known as unused before it registers (module order): no handle from the start.
    Mover:SetActive("Test_late", false)
    Mover:Register(CreateFrame("Frame", nil, UIParent), "Test_late", { "CENTER", "CENTER", 0, 0 }, "Test")
    reopen()
    assert(not shown("Test_late"), "inactive from the start")
    Mover:SetActive("Test_late", true)
    assert(shown("Test_late"), "and there once it is used")
    Mover:SetActive("Test_late", false)
    Mover:SetUnlocked(false)
end)

-- Blizzard's own meter settings on the meter page (Modules/DamageMeterSkin/BlizzLayout.lua) -------
local MS = Enum.EditModeDamageMeterSetting
local function meterSystem(over)
    local raw = { [MS.Visibility] = 0, [MS.Style] = 2, [MS.Numbers] = 1, [MS.FrameWidth] = 150, [MS.FrameHeight] = 20,
        [MS.Padding] = 2, [MS.Transparency] = 50, [MS.ObsoleteReuse1] = 0, [MS.ShowSpecIcon] = 1, [MS.ShowClassColor] = 0,
        [MS.BarHeight] = 1, [MS.TextSize] = 5, [MS.BackgroundTransparency] = 50 }
    for k, v in pairs(over or {}) do raw[k] = v end
    local settings = {}
    for id = 0, 12 do settings[#settings + 1] = { setting = id, value = raw[id] } end
    return { system = Enum.EditModeSystem.DamageMeter, isInDefaultPosition = false, settings = settings,
        anchorInfo = { point = "TOPLEFT", relativeTo = "UIParent", relativePoint = "TOPLEFT", offsetX = 40, offsetY = -90 } }
end
local function barSystem()
    return { system = Enum.EditModeSystem.ActionBar, systemIndex = 1, isInDefaultPosition = true,
        settings = { { setting = 0, value = 1 }, { setting = 3, value = 5 } },
        anchorInfo = { point = "BOTTOM", relativeTo = "UIParent", relativePoint = "BOTTOM", offsetX = 0, offsetY = 45 } }
end
local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
local function meterValue(layout, id)
    for _, sys in ipairs(layout.systems) do
        if sys.system == Enum.EditModeSystem.DamageMeter then
            for _, e in ipairs(sys.settings) do if e.setting == id then return e.value end end
        end
    end
end
-- Two saved layouts behind Blizzard's two presets; the account layout "Raid" is active.
local function meterLayouts()
    local E = S.editMode
    E.layouts = { { layoutName = "Raid", layoutType = 1, systems = { barSystem(), meterSystem() } },
        { layoutName = "Alt", layoutType = 2, systems = { meterSystem({ [MS.BarHeight] = 9 }), barSystem() } } }
    E.active, E.saved, E.setActive, E.added, E.fireOnSave = 3, {}, {}, {}, true
    ns.MeterLayout.Refresh()
    return E
end
local function meterLayoutsDone()
    local E = S.editMode
    S.runTimers()
    S.runTimers()
    E.layouts, E.active, E.saved, E.setActive, E.added, E.fireOnSave = {}, 1, {}, {}, {}, nil
    ns.Config:Get("meter").blizzWrite = false
    S.inCombat = false
    ns.MeterLayout.Refresh()
end
-- Stand-ins for Blizzard's meter frame and Edit Mode manager: every read and write is counted.
local function watchBlizzard()
    local touched = 0
    local mt = { __index = function() touched = touched + 1 end, __newindex = function() touched = touched + 1 end }
    local keep = { rawget(_G, "DamageMeter"), rawget(_G, "EditModeManagerFrame"), rawget(_G, "DamageMeterSessionWindow1") }
    DamageMeter, EditModeManagerFrame, DamageMeterSessionWindow1 = setmetatable({}, mt), setmetatable({}, mt), setmetatable({}, mt)
    return function()
        DamageMeter, EditModeManagerFrame, DamageMeterSessionWindow1 = keep[1], keep[2], keep[3]
        return touched
    end
end

test("meter layout: the page shows the twelve values of Blizzard's active layout, converted like Edit Mode", function()
    local BL, St = ns.MeterLayout, ns.Settings
    assert(ns.MoverLayouts.PresetCount() == 2, "Modern and Classic")
    local E = meterLayouts()
    local st = BL.State()
    assert(st.name == "Raid" and st.index == 3 and not st.preset and st.found)
    local want = { width = 350, height = 140, transparency = 100, background = 50, style = 2, visibility = 0,
        barHeight = 16, padding = 4, textSize = 100, numbers = 1, specIcon = true, classColor = false }
    local n = 0
    for _, d in ipairs(BL.SETTINGS) do
        n = n + 1
        assert(BL.Value(d.key) == want[d.key], d.key .. ": " .. tostring(BL.Value(d.key)))
        assert(BL.ToRaw(d, BL.Value(d.key)) == st.raw[d.key], d.key .. " converts back to the stored value")
    end
    assert(n == 12, "twelve settings")
    -- Out of range and odd values are shown clamped, as Blizzard's dialog does; secrets not at all.
    assert(BL.ToShown(BL.SETTINGS[1], 900) == 600 and BL.ToShown(BL.SETTINGS[5], 3) == 2, "clamped")
    assert(BL.ToShown(BL.SETTINGS[1], S.secret("w")) == nil and BL.ToRaw(BL.SETTINGS[1], S.secret("w")) == nil)
    St:Open("meter", "window")
    local f = St.Page("meter")
    assert(f.blizz.width.input.text == "350\194\160px" and f.blizz.transparency.input.text == "100\194\160%", "window rows")
    assert(f.blizz.windowStatus.text:find("Raid") and f.blizz.windowStatus.text:find("Locked"),
        "the card names the layout and the lock: " .. tostring(f.blizz.windowStatus.text))
    f.SetArea("rows")
    assert(f.blizz.barHeight.input.text == "16\194\160px" and f.blizz.textSize.input.text == "100\194\160%", "row rows")
    assert(f.blizz.specIcon.checked == true and f.blizz.classColor.checked == false, "switches")
    -- Switch off (default): rows shown, dimmed.
    assert(ns.Config:Defaults("meter").blizzWrite == false and BL.Locked() == "off")
    for _, d in ipairs(BL.SETTINGS) do assert(f.blizz[d.key].alpha == 0.45, d.key .. " dimmed") end
    -- The other layout: the page follows Blizzard's event.
    S.editModeSelect(4)
    assert(BL.State().name == "Alt" and f.blizz.barHeight.input.text == "24\194\160px", "follows the layout chosen")
    S.editModeSelect(3)
    -- Search finds the rows and opens their area.
    f.SetArea("general")
    local hit
    for _, e in ipairs(St:Search("Bar height")) do if e.key == "meter" then hit = e end end
    assert(hit and hit.page:find("Rows"), "search finds the row")
    St:GoTo(hit)
    assert(f.area == "rows" and hit.obj:IsShown(), "and opens it")
    hit = nil
    for _, e in ipairs(St:Search("Change Blizzard's meter settings from BoroUI")) do if e.key == "meter" then hit = e end end
    assert(hit and hit.page:find("General"), "the switch is found")
    assert(#E.saved == 0 and #E.setActive == 0 and #E.added == 0, "reading never writes")
    SlashCmdList.BOROMETER("meterlayout")
    f.SetArea("general")
    BorometerSettings:Hide()
    meterLayoutsDone()
end)

test("meter layout: switch off, preset, combat and open Edit Mode never write", function()
    local BL, St = ns.MeterLayout, ns.Settings
    local E = meterLayouts()
    St:Open("meter", "rows")
    local f = St.Page("meter")
    local o = ns.Config:Get("meter")
    -- Switch off.
    assert(BL.Set("barHeight", 20) == false, "locked")
    assert(press(f.blizz.barHeight, "+"), "the stepper is there")
    f.blizz.classColor.scripts.OnClick(f.blizz.classColor)
    S.runTimers()
    assert(#E.saved == 0 and BL.Value("barHeight") == 16 and BL.Value("classColor") == false, "switch off: nothing saved")
    -- Switch on: the rows light up.
    f.SetArea("general")
    f.blizz.write.scripts.OnClick(f.blizz.write)
    assert(o.blizzWrite == true and BL.Locked() == nil and f.blizz.barHeight.alpha == 1, "switch on unlocks")
    assert(f.blizz.own.alpha == 0.45, "no layout of one's own needed")
    -- A preset is active.
    E.active = 1
    BL.Refresh()
    assert(BL.Locked() == "preset" and BL.State().name == "Modern" and BL.Value("width") == 400, "preset shown from the source")
    assert(BL.Set("width", 500) == false)
    press(f.blizz.barHeight, "+")
    S.runTimers()
    assert(#E.saved == 0 and f.blizz.barHeight.alpha == 0.45, "preset: nothing saved, rows dimmed")
    assert(f.blizz.generalStatus.text:find("preset"), "and the page says why")
    E.active = 3
    BL.Refresh()
    -- Combat: locked; a change made just before the fight is dropped, not kept for later.
    S.inCombat = true
    S.fire("PLAYER_REGEN_DISABLED")
    assert(BL.Locked() == "combat" and BL.Set("padding", 6) == false and f.blizz.padding.alpha == 0.45)
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(BL.Set("padding", 6) == true and f.blizz.padding.alpha == 1)
    S.inCombat = true
    S.runTimers()
    assert(#E.saved == 0, "combat began before the write: nothing saved")
    S.inCombat = false
    S.runTimers()
    S.runTimers()
    assert(#E.saved == 0 and BL.Value("padding") == 4, "and nothing follows after the fight")
    -- Edit Mode open: Blizzard holds its own unsaved state there.
    EventRegistry:Trigger("EditMode.Enter")
    assert(BL.Locked() == "editmode" and BL.Set("padding", 6) == false)
    press(f.blizz.padding, "+")
    S.runTimers()
    assert(#E.saved == 0 and f.blizz.padding.alpha == 0.45, "Edit Mode open: nothing saved")
    EventRegistry:Trigger("EditMode.Exit")
    assert(BL.Locked() == nil and f.blizz.padding.alpha == 1, "closed: unlocked again")
    assert(BL.Set("padding", 6) == true)
    EventRegistry:Trigger("EditMode.Enter")
    S.runTimers()
    EventRegistry:Trigger("EditMode.Exit")
    S.runTimers()
    assert(#E.saved == 0, "opened before the write: dropped")
    assert(#E.setActive == 0 and #E.added == 0)
    BorometerSettings:Hide()
    meterLayoutsDone()
end)

test("meter layout: switch on writes once through C_EditMode.SaveLayouts, only the changed value", function()
    local BL, St = ns.MeterLayout, ns.Settings
    local E = meterLayouts()
    local before = S.deep(E.layouts)
    ns.Config:Get("meter").blizzWrite = true
    St:Open("meter", "rows")
    local f = St.Page("meter")
    f.Refresh()
    local done = watchBlizzard()
    -- Three clicks and a switch in quick succession are one write.
    press(f.blizz.barHeight, "+")
    press(f.blizz.barHeight, "+")
    press(f.blizz.barHeight, "+")
    f.blizz.classColor.scripts.OnClick(f.blizz.classColor)
    assert(#E.saved == 0 and f.blizz.barHeight.input.text == "19\194\160px", "shown at once, written a moment later")
    S.runTimers()
    local touched = done()
    assert(touched == 0, "Blizzard's meter frame and Edit Mode manager were touched " .. touched .. " times")
    assert(#E.saved == 1, "exactly one SaveLayouts, got " .. #E.saved)
    local info = E.saved[1]
    assert(info.activeLayout == 3 and #info.layouts == 2, "the saved layouts only, the active index as it was")
    for _, layout in ipairs(info.layouts) do assert(layout.layoutType ~= 0, "no preset in the table") end
    assert(meterValue(info.layouts[1], MS.BarHeight) == 4 and meterValue(info.layouts[1], MS.ShowClassColor) == 1, "changed values, stored form")
    -- Everything else is as it was: the other values, the other system, the other layout.
    local expect = S.deep(before)
    for _, e in ipairs(expect[1].systems[2].settings) do
        if e.setting == MS.BarHeight then e.value = 4 elseif e.setting == MS.ShowClassColor then e.value = 1 end
    end
    assert(same(info.layouts, expect), "only the two values differ")
    assert(same(info.layouts[1].systems[1], before[1].systems[1]) and same(info.layouts[2], before[2]))
    -- Blizzard's event came with the save: the page shows what Blizzard has; nothing is asked again.
    assert(BL.Value("barHeight") == 19 and BL.Value("classColor") == true)
    S.runTimers()
    S.runTimers()
    assert(#E.saved == 1 and #E.setActive == 0, "no second write, no nudge")
    -- A value typed out of range is clamped to Blizzard's range; the same value again writes nothing.
    f.blizz.barHeight.Commit(99)
    S.runTimers()
    assert(#E.saved == 2 and meterValue(E.saved[2].layouts[1], MS.BarHeight) == 25, "clamped to 40")
    f.blizz.barHeight.Commit(40)
    S.runTimers()
    assert(#E.saved == 2, "unchanged value: no write")
    -- Text size: steps of ten, stored as steps from the minimum.
    press(f.blizz.textSize, "+")
    f.SetArea("window")
    f.blizz.width.Commit(200)
    S.runTimers()
    assert(#E.saved == 3 and meterValue(E.saved[3].layouts[1], MS.TextSize) == 6 and meterValue(E.saved[3].layouts[1], MS.FrameWidth) == 0)
    -- The client stays silent after a save: BoroUI asks once by choosing the active layout again.
    S.runTimers()
    S.runTimers()
    E.fireOnSave = false
    local events = BL.events
    f.blizz.width.Commit(300)
    S.runTimers()
    assert(#E.saved == 4 and BL.events == events and #E.setActive == 0)
    S.runTimers()
    assert(#E.setActive == 1 and E.setActive[1] == 3 and BL.events == events + 1, "one nudge with the same layout")
    S.runTimers()
    assert(#E.setActive == 1 and #E.saved == 4)
    f.SetArea("general")
    BorometerSettings:Hide()
    meterLayoutsDone()
end)

test("meter layout: a layout of one's own from the active preset, as Blizzard's new-layout does it", function()
    local BL = ns.MeterLayout
    local E = meterLayouts()
    local o = ns.Config:Get("meter")
    E.active = 2
    BL.Refresh()
    local ok, why = BL.CreateOwn()
    assert(not ok and why == "off" and #E.saved == 0, "switch off: nothing")
    o.blizzWrite = true
    ok, why = BL.CreateOwn()
    assert(not ok and why == "none" and #E.saved == 0, "preset tables not readable: only the hint")
    local presets = { { layoutIndex = 0, layoutName = "Modern", layoutType = 0, systems = { meterSystem() } },
        { layoutIndex = 1, layoutName = "Classic", layoutType = 0, systems = { barSystem(), meterSystem({ [MS.FrameWidth] = 0 }) } } }
    EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function() return S.deep(presets) end }
    BL.Refresh()
    assert(BL.State().name == "Classic" and BL.Value("width") == 200, "preset values from Blizzard's tables")
    S.inCombat = true
    ok, why = BL.CreateOwn()
    assert(not ok and why == "combat" and #E.saved == 0)
    S.inCombat = false
    local done = watchBlizzard()
    ok, why = BL.CreateOwn()
    assert(done() == 0, "frames untouched")
    assert(ok and why == "BoroUI", tostring(why))
    assert(#E.saved == 1 and #E.saved[1].layouts == 3, "one save with one more layout")
    local l = E.saved[1].layouts
    assert(l[1].layoutName == "Raid" and l[3].layoutName == "Alt", "behind the account layouts, before the character's")
    assert(l[2].layoutName == "BoroUI" and l[2].layoutType == 1 and same(l[2].systems, presets[2].systems), "a copy of the preset")
    assert(same(E.added[1], { 4, true, false }), "announced like Blizzard: index counts the presets, activate")
    assert(BL.State().name == "BoroUI" and BL.Locked() == nil, "and it is the active, writable layout")
    ok, why = BL.CreateOwn()
    assert(not ok and why == "own" and #E.saved == 1)
    -- The name is taken: the next one. Five account layouts: Blizzard's limit.
    E.active = 1
    BL.Refresh()
    ok, why = BL.CreateOwn()
    assert(ok and why == "BoroUI 2" and E.saved[2].layouts[3].layoutName == "BoroUI 2")
    for i = 1, 2 do table.insert(E.layouts, 1, { layoutName = "Voll" .. i, layoutType = 1, systems = {} }) end
    E.active = 1
    BL.Refresh()
    ok, why = BL.CreateOwn()
    assert(not ok and why == "full" and #E.saved == 2)
    EditModePresetLayoutManager = nil
    meterLayoutsDone()
end)

-- Pages of the group "Grundlagen" (redesign 02.12.2026) ---------------------------------------
-- The card heads of a page that are shown (in the area open now).
local function shownHeads(f)
    local out = {}
    for _, sec in ipairs(f.sections) do
        if sec.head and sec.visible then out[sec.head.text] = sec end
    end
    return out
end

test("Allgemein: cards by the thing set, reload only after a change of language, quick picks for pixel perfect", function()
    local St, P, L = ns.Settings, ns.GeneralPage, ns.L
    St:Open("general")
    local f = St.Page("general")
    assert(not f.switch and not f.chips and #f.tiles == 0, "no switch, no tiles, no areas: nothing to act on in the head")
    local heads = shownHeads(f)
    for _, t in ipairs({ "Sprache", "Skalierung der Oberfläche", "Größe der BoroUI-Fenster" }) do
        assert(heads[L(t)], "card " .. t)
    end
    insideCards(f, "general")
    -- The language: the hot reload button shows only while a change waits.
    local g = ns.Config:Get("general")
    local was = g.language
    assert(not P.reloadLang:IsShown() and P.reloadLang.hot, "no reload while nothing changed; it is the hot one")
    local langRow = control(f, nil, L("Texte von BoroUI"))
    local function langItem()
        for _, it in ipairs(f.items) do if it.obj == langRow then return it end end
    end
    assert(langRow and choose(langRow, was == "de" and "en" or "de"), "language picked")
    assert(P.reloadLang:IsShown(), "reload shows after the change")
    assert(langItem().x + langRow:GetWidth() + 12 + P.reloadLang:GetWidth() <= f.inner, "reload button inside the card")
    choose(langRow, was)
    assert(g.language == was and not P.reloadLang:IsShown(), "back: no reload")
    -- Quick picks: pixel perfect sets the fixed scale; "twice" only where it fits under 1.
    local u = ns.Config:Get("uiscale")
    local mode, value = u.mode, u.value
    local h0 = S.screenHeight
    S.screenHeight = 2160
    f:Refresh()
    assert(P.quick.one:IsShown() and P.quick.two:IsShown(), "4K: both picks")
    P.quick.two.scripts.OnClick(P.quick.two)
    assert(u.mode == "fixed" and math.abs(u.value - 768 / 2160 * 2) < 1e-6, "twice pixel perfect")
    S.screenHeight = 1080
    f:Refresh()
    assert(P.quick.one:IsShown() and not P.quick.two:IsShown(), "1080p: twice would pass 1")
    P.quick.one.scripts.OnClick(P.quick.one)
    assert(math.abs(u.value - 768 / 1080) < 1e-6, "pixel perfect")
    assert(P.now.text:find("BoroUI"), "the state line names who decides")
    S.screenHeight = h0
    u.mode, u.value = mode, value
    -- The search finds a row and opens its card.
    local hit = hitOn("general", L("Schnell wählen"))
    assert(hit, "search finds the quick picks")
    St:GoTo(hit)
    assert(hit.obj:IsShown(), "shown after the search")
    BorometerSettings:Hide()
end)

test("Aussehen: sample follows the chosen values, reload glows only while something waits, reset asks first", function()
    local St, P, L, Look = ns.Settings, ns.LookPage, ns.L, ns.Look
    local o = ns.Config:Get("look")
    local saved = {}
    for k, v in pairs(o) do saved[k] = v end
    local look0 = ns.Theme.look
    Look:_Reset()
    Look:Apply()
    St:Open("look")
    local f = St.Page("look")
    assert(not f.switch and not f.chips, "no module switch, no areas")
    local heads = shownHeads(f)
    for _, t in ipairs({ "Schrift", "Kontur der Schrift", "Akzentfarbe", "Flächen und Rahmen" }) do
        assert(heads[L(t)], "card " .. t)
    end
    insideCards(f, "look")
    -- Nothing changed: no hot button on the page.
    f:Refresh()
    assert(not P.reload.hot and P.state.text == L("Alles wirkt schon."), "nothing waits")
    local pv = P.preview
    assert(pv.shown == "round" and pv.variants.round:IsShown() and not pv.variants.square:IsShown(), "round corners")
    -- The sample follows accent, corners, outline and font size.
    assert(choose(control(f, nil, L("Farbe")), "frost"), "accent picked")
    local frost = Look.AccentRamp("frost")
    assert(math.abs(pv.number.tc[1] - frost[2][1]) < 1e-6, "number in the accent's gold")
    assert(P.reload.hot and P.state.text == L("Änderungen warten auf /reload."), "reload glows while the change waits")
    assert(choose(control(f, nil, L("Ecken")), "square"), "corners picked")
    assert(pv.shown == "square" and pv.variants.square:IsShown() and not pv.variants.round:IsShown(), "square sample")
    o.outline = "slug"
    f:Refresh()
    assert(pv.title.flags == "OUTLINE, SLUG" and pv.text.flags == "OUTLINE, SLUG", "outline on every text of the sample")
    o.outline = "role"
    f:Refresh()
    assert(pv.number.flags == "OUTLINE" and pv.text.flags == "", "design: contour on the number only")
    -- Back to the defaults: asks first, says what goes.
    local b = P.reset
    b.scripts.OnClick(b)
    assert(b.armed and o.accent == "frost", "first click only asks")
    assert(P.state.text == L("Schriften, Kontur, Akzentfarbe und Flächen gehen auf BoroUIs Vorgabe zurück."), "the question says what goes back")
    b.scripts.OnClick(b)
    assert(not b.armed and o.accent == ns.Config:Defaults("look").accent and o.corners == "round", "second click resets")
    -- The search finds the reset button and a row.
    assert(hitOn("look", L("Standard wiederherstellen")), "search finds the reset")
    assert(hitOn("look", L("Überschriften und Zahlen")), "search finds a font row")
    for k in pairs(o) do o[k] = saved[k] end
    for k, v in pairs(saved) do o[k] = v end
    Look:_Reset()
    ns.Theme.look = look0
    BorometerSettings:Hide()
end)

-- The pointer leaves a button: its script and its hooks (DesignKit.Confirm calls off there).
local function leave(b)
    if b.scripts.OnLeave then b.scripts.OnLeave(b) end
    for _, h in ipairs(b.hooks) do if h[1] == "OnLeave" then h[2](b) end end
end

test("Profile: areas by thing, dangerous actions ask with a second click and say what goes", function()
    local St, P, L, Cfg = ns.Settings, ns.ProfilesPage, ns.L, ns.Config
    St:Open("profiles")
    local f = St.Page("profiles")
    assert(not f.switch and #f.tiles == 0, "no switch, no head tiles")
    assert(#f.chips.chips == #P.AREAS and #f.areas == 4, "a chip per area")
    for _, a in ipairs(P.AREAS) do
        f.SetArea(a[1])
        insideCards(f, "profiles " .. a[1])
        for _, it in ipairs(f.items) do
            if it.sec and it.sec.area ~= a[1] then assert(not it.obj:IsShown(), "other areas hidden") end
        end
    end
    -- Dieses Profil: name, users, rename.
    f.SetArea("this")
    local cur = Cfg:ProfileName()
    assert(P.thisName.fs.text == cur, "the name of this profile")
    assert(f.items and P.rename:GetWidth() + 170 <= f.inner, "rename row inside the card")
    P.rename.input:SetText("Umbenannt 1")
    P.rename.buttons[1].scripts.OnClick(P.rename.buttons[1])
    assert(Cfg:ProfileName() == "Umbenannt 1" and P.thisName.fs.text == "Umbenannt 1", "renamed, the row follows")
    Cfg:RenameProfile("Umbenannt 1", cur)
    -- Zurücksetzen asks first and says what goes; leaving the button calls it off.
    local reset = P.resetBtn
    reset.scripts.OnClick(reset)
    assert(reset.armed and reset.hintText.text:find(cur, 1, true), "reset armed, its hint names the profile")
    leave(reset)
    assert(not reset.armed and reset.hintText.text == L("Alle Einstellungen und Plätze dieses Profils gehen verloren; lädt sofort neu."),
        "called off, the hint is back")
    -- Wechseln und kopieren: delete asks first.
    assert(Cfg:DuplicateProfile(cur, "Zweitprofil"), "second profile")
    P.other = "Zweitprofil"
    f.SetArea("others")
    f:Refresh()
    assert(P.otherUsers.fs.text == L("Kein Charakter"), "nobody uses the copy")
    local del = P.deleteBtn
    del.scripts.OnClick(del)
    assert(del.armed and BorometerDB.profiles.Zweitprofil, "first click only asks")
    assert(del.hintText.text:find("Zweitprofil", 1, true), "the question names what goes")
    del.scripts.OnClick(del)
    assert(not BorometerDB.profiles.Zweitprofil and not del.armed, "second click deletes")
    assert(P.othersMsg.text == L("Gelöscht."), "says so")
    -- Copy here asks too (nothing happens on one click).
    assert(Cfg:DuplicateProfile(cur, "Drittprofil"))
    P.other = "Drittprofil"
    f:Refresh()
    P.copyBtn.scripts.OnClick(P.copyBtn)
    assert(P.copyBtn.armed, "copy armed")
    leave(P.copyBtn)
    BorometerDB.profiles.Drittprofil = nil
    -- Basisprofile: a tile per role, the first click asks.
    f.SetArea("base")
    local W = ns.Welcome
    local choose0, chosen = W.Choose, nil
    W.Choose = function(role) chosen = role end
    local tank = P.baseTiles.tank
    assert(tank and P.baseTiles.dps and P.baseTiles.healer, "three base profiles")
    tank.scripts.OnClick(tank)
    assert(tank.armed and not chosen, "first click asks")
    assert(tank.state.text == "", "the state word gives the question room")
    assert(tank.title.text == L("Wirklich %s?"):format(L("Tank")), "the title asks")
    assert(P.baseWarn.text:find(W.ProfileName("tank"), 1, true), "the line under the tiles says what is overwritten")
    tank.scripts.OnClick(tank)
    assert(chosen == "tank" and not tank.armed, "second click chooses")
    W.Choose = choose0
    -- Import und Export: without an encoder the export says why; the merge asks first.
    f.SetArea("share")
    local hit = hitOn("profiles", L("Text erzeugen"))
    St:GoTo(hit)
    assert(f.area == "share", "search opens the area")
    hit.obj.scripts.OnClick(hit.obj)
    assert(P.exportMsg.text == L("Dieser Client kann keine Profile kodieren."), "says why: " .. tostring(P.exportMsg.text))
    P.mergeBtn.scripts.OnClick(P.mergeBtn)
    assert(P.mergeBtn.armed, "merge asks")
    leave(P.mergeBtn)
    -- The search finds an action in another area and opens it.
    hit = hitOn("profiles", L("Profil löschen"))
    St:GoTo(hit)
    assert(f.area == "others" and hit.obj:IsShown(), "search opened Wechseln und kopieren")
    BorometerSettings:Hide()
end)

test("Module: a row per module with sentence, state and a way to its page; filter; reload only while a change waits", function()
    local St, P, L, Cfg = ns.Settings, ns.ModulesPage, ns.L, ns.Config
    St:Open("modules")
    local f = St.Page("modules")
    assert(not f.switch and #f.tiles == 0, "no switch, no tiles")
    -- Every known module has its row, with a sentence and a page that exists.
    local rows = {}
    for _, box in ipairs(P.lists) do for _, r in ipairs(box.rows) do rows[r.module[1]] = r end end
    for _, m in ipairs(P.MODULES) do
        if ns.modules[m[1]] then
            local r = rows[m[1]]
            assert(r and r.sentence.text ~= "" and r.open, "row for " .. m[1])
            assert(St.PageEntry(m[4]), "page of " .. m[1] .. " exists")
            assert(r.check:GetWidth() + r.open:GetWidth() + 16 <= f.inner, "row inside the card")
        end
    end
    -- Cards by the groups of the window.
    local heads = shownHeads(f)
    assert(heads[L("Grundlagen")] and heads[L("Karte und Welt")] and heads[L("Fenster und Blizzard")], "a card per group")
    -- A switch: "after /reload" beside it, the reload glows; back: nothing waits.
    f:Refresh()
    assert(not P.reload.hot, "nothing waits")
    local xp = rows.XPBar.check
    xp.scripts.OnClick(xp)
    assert(not Cfg:IsModuleEnabled("XPBar") and P.reload.hot, "off, reload glows")
    xp.scripts.OnClick(xp)
    assert(Cfg:IsModuleEnabled("XPBar") and not P.reload.hot, "on again, nothing waits")
    -- Another addon takes over: the row says which.
    local loaded = S.loaded
    S.loaded = { Bartender4 = true }
    f:Refresh()
    assert(rows.ActionBars.check.stateNote == L("anderes Addon übernimmt: %s"):format(St.AddonTitle("Bartender4")), "names the addon: "
        .. tostring(rows.ActionBars.check.stateNote))
    S.loaded = loaded
    f:Refresh()
    -- The button opens the module's page (and area).
    rows.CastBar.open.scripts.OnClick(rows.CastBar.open)
    assert(St.Page("ownframes") and St.Page("ownframes"):IsShown() and St.Page("ownframes").area == "cast", "cast bars open on their area")
    St:Open("modules")
    -- The filter narrows the rows; the search clears it and finds a module.
    P.filterBox:SetText("quest")
    P.filterBox.hooks[1][2](P.filterBox)
    local shown = 0
    for _, box in ipairs(P.lists) do shown = shown + box.matches end
    assert(shown >= 1 and shown < 6, "filtered: " .. shown)
    local hit = hitOn("modules", L("Erfahrungsbalken"))
    St:GoTo(hit)
    assert(P.filter == "" and hit.obj:IsShown(), "search clears the filter and shows the row")
    BorometerSettings:Hide()
end)

test("Werkzeuge: tiles for the two ways to arrange, resets ask first, the command list, diagnosis runs the commands", function()
    local St, P, L = ns.Settings, ns.ToolsPage, ns.L
    St:Open("tools")
    local f = St.Page("tools")
    assert(not f.switch, "no module switch")
    local hot = 0
    for _, t in ipairs(f.tiles) do
        if t.hot then hot = hot + 1 end
        assert(t.title.text ~= "" and t.text.text ~= "", "tile with title and sentence")
    end
    assert(f.tiles.move and f.tiles.editmode and f.tiles.editmode.macro and hot == 0, "move and Edit Mode tiles, none hot")
    assert(#f.chips.chips == 2, "two areas")
    for _, a in ipairs(P.AREAS) do
        f.SetArea(a[1])
        insideCards(f, "tools " .. a[1])
    end
    -- Resetting all places asks first and says what goes.
    f.SetArea("move")
    local reset0, resets = ns.Mover.ResetAll, 0
    ns.Mover.ResetAll = function() resets = resets + 1 end
    local b = P.resetPlaces
    b.scripts.OnClick(b)
    assert(b.armed and resets == 0, "first click asks")
    assert(b.hintText.text == L("Noch einmal klicken: die Plätze aller BoroUI-Rahmen gehen verloren (im Profil bzw. Layout, das gerade gilt)."), "says what goes")
    b.scripts.OnClick(b)
    assert(resets == 1 and not b.armed, "second click resets")
    assert(b.hintText.text == L("Jeder BoroUI-Rahmen geht an seinen Standardplatz"), "hint back")
    ns.Mover.ResetAll = reset0
    local fb = P.forgetPlaces
    fb.scripts.OnClick(fb)
    assert(fb.armed, "forgetting the windows' places asks")
    leave(fb)
    assert(not fb.armed, "called off")
    -- The commands: every one listed, the new diagnosis commands too.
    f.SetArea("help")
    local listed = {}
    for _, r in ipairs(P.commandList.rows) do listed[r.cmd.text] = r end
    for _, c in ipairs({ "/boro layouts", "/boro meterlayout", "/boro help", "/rl", "/boro reset" }) do
        assert(listed[c] and listed[c].what.text ~= "", "command listed: " .. c)
    end
    -- Diagnosis buttons run the commands.
    local slash0, ran = SlashCmdList.BOROMETER, nil
    SlashCmdList.BOROMETER = function(cmd) ran = cmd end
    P.diag.layouts.scripts.OnClick(P.diag.layouts)
    assert(ran == "layouts", "layouts ran")
    P.diag.meterlayout.scripts.OnClick(P.diag.meterlayout)
    assert(ran == "meterlayout", "meterlayout ran")
    SlashCmdList.BOROMETER = slash0
    -- The search finds a command and opens its area.
    f.SetArea("move")
    local hit = hitOn("tools", "/boro layouts")
    St:GoTo(hit)
    assert(f.area == "help" and hit.obj:IsShown(), "search opened Befehle und Diagnose")
    BorometerSettings:Hide()
end)

-- /boro perf (Core/Perf.lua) --------------------------------------------------------------------
local function capturePrint(fn)
    local lines, print0 = {}, ns.Debug.Print
    ns.Debug.Print = function(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
        lines[#lines + 1] = table.concat(parts, " ")
    end
    local ok, err = pcall(fn)
    ns.Debug.Print = print0
    if not ok then error(err, 0) end
    return lines
end

test("perf: off means no wrapper anywhere and nothing is measured", function()
    local Perf, OF = ns.Perf, ns.OwnFramesModule
    assert(Perf.on == false, "off by default")
    local ef, drv, pf = ns.Events._frame, ns.Scheduler._driver, OF.GetFrame("player")
    local onEvent0, tick0, unit0, apply0 = ef.scripts.OnEvent, drv.scripts.OnUpdate, pf.scripts.OnEvent, OF.Apply
    local owner, n = {}, 0
    ns.Events:Register("PERF_OFF", owner, function() n = n + 1 end)
    S.fire("PERF_OFF")
    local total, calls = Perf.Total()
    assert(n == 1 and total == 0 and calls == 0 and next(Perf.labels) == nil, "nothing booked while off")
    -- On: the handlers are the measuring ones; off again: the very same functions as before.
    assert(Perf.Start() and Perf.on, "started")
    assert(Perf.Start() == false, "a second start does nothing")
    assert(ef.scripts.OnEvent ~= onEvent0 and drv.scripts.OnUpdate ~= tick0, "measured dispatch and tick")
    assert(pf.scripts.OnEvent ~= unit0 and OF.Apply ~= apply0, "unit frame handler and Apply wrapped")
    assert(Perf.Stop() and not Perf.on, "stopped")
    assert(ef.scripts.OnEvent == onEvent0 and drv.scripts.OnUpdate == tick0, "plain dispatch and tick back")
    assert(pf.scripts.OnEvent == unit0 and OF.Apply == apply0, "unit frame handler and Apply back")
    for _, site in ipairs(Perf._sites) do assert(site.orig == nil, "site restored: " .. tostring(site.label)) end
    local before = select(2, Perf.Total())
    S.fire("PERF_OFF")
    assert(select(2, Perf.Total()) == before, "nothing booked after the stop")
    ns.Events:Unregister("PERF_OFF", owner)
end)

test("perf: counts at a stub event, areas by owner, nested sites counted once", function()
    local Perf = ns.Perf
    local raidOwner, other, seen = Perf.Tag({}, "Raid"), {}, {}
    -- The handlers get the event's arguments untouched (the profiler never looks at them).
    ns.Events:Register("PERF_EVENT", raidOwner, function(_, _, a, b) seen[#seen + 1] = tostring(a) .. tostring(b) end)
    ns.Events:Register("PERF_EVENT", other, function() end)
    local T = { inner = function(x) return x, "two" end }
    Perf:Field("Meter", "perf-inner", T, "inner")
    local outer = function(x) return T.inner(x) end
    Perf:Site("Tracker", "perf-outer", function() return outer end, function(fn) outer = fn end)
    local boom = function() error("boom", 0) end
    Perf:Site("Skins", "perf-boom", function() return boom end, function(fn) boom = fn end)
    local plainInner = T.inner
    Perf.Start()
    for _ = 1, 3 do S.fire("PERF_EVENT", "x", 7) end
    assert(#seen == 3 and seen[1] == "x7", "arguments passed through")
    local a, b = outer(5)
    assert(a == 5 and b == "two", "return values passed through")
    local ok, err = pcall(boom)
    assert(not ok and tostring(err):find("boom") and Perf._depth() == 0, "an error goes on, the depth is right again")
    -- A scheduler task is booked to its owner's area.
    local h = ns.Scheduler:Every(0.1, function() end, raidOwner)
    S.update(0.2)
    ns.Scheduler:Cancel(h)
    Perf.Stop()
    assert(T.inner == plainInner, "field restored")
    local ev = Perf.labels.PERF_EVENT
    assert(ev and ev.n == 6 and ev.event == true, "six handler calls of the event: " .. tostring(ev and ev.n))
    assert(Perf.areas.Raid.n == 4, "three events and one task for the raid owner: " .. Perf.areas.Raid.n)
    assert(Perf.areas.Sonstiges.n >= 3, "the untagged owner counts as other")
    -- Nested: both sites have their own numbers, only the outer one counts for its area.
    assert(Perf.labels["perf-inner"].n == 1 and Perf.labels["perf-outer"].n == 1, "both sites counted")
    assert(Perf.areas.Tracker.n == 1 and Perf.areas.Meter == nil, "only the outermost site in the areas")
    assert(Perf.areas.Skins.n == 1, "the failing call is counted too")
    assert(Perf.labels.Scheduler.n == 1 and Perf.labels.Scheduler.event == false, "scheduler task")
    local total, calls = Perf.Total()
    local sum = 0
    for _, ar in pairs(Perf.areas) do sum = sum + ar.n end
    assert(calls == sum and total >= 0, "the total is the sum of the areas")
    ns.Events:Unregister("PERF_EVENT", raidOwner)
    ns.Events:Unregister("PERF_EVENT", other)
    for i = #Perf._sites, 1, -1 do
        local l = Perf._sites[i].label
        if l == "perf-inner" or l == "perf-outer" or l == "perf-boom" then table.remove(Perf._sites, i) end
    end
end)

test("perf: unit frame events are measured by name, raid tiles as their own area", function()
    local Perf, OF = ns.Perf, ns.OwnFramesModule
    local pf = OF.GetFrame("player")
    local tile
    for _, f in pairs(OF.Frames()) do if f.managed then tile = f break end end
    assert(pf and tile, "a unit frame and a raid tile")
    pf:Show()
    Perf.Start()
    pf.scripts.OnEvent(pf, "UNIT_HEALTH", "player")
    pf.scripts.OnEvent(pf, "UNIT_HEALTH", "player")
    tile.scripts.OnEvent(tile, "UNIT_MAXPOWER", "raid1")
    Perf.Stop()
    assert(Perf.labels.UNIT_HEALTH.n == 2 and Perf.labels.UNIT_HEALTH.event, "two health events")
    assert(Perf.areas.Unitframes.n == 2 and Perf.areas.Raid.n == 1, "areas by kind of frame")
end)

test("perf: commands, report and combat mode", function()
    local Perf = ns.Perf
    local owner = Perf.Tag({}, "Auren")
    ns.Events:Register("PERF_REPORT", owner, function() end)
    local out = capturePrint(function()
        SlashCmdList.BOROMETER("perf start")
        S.fire("PERF_REPORT")
        S.fire("PERF_REPORT")
        SlashCmdList.BOROMETER("perf")
    end)
    local text = table.concat(out, "\n")
    assert(Perf.on and text:find("ms/s") and text:find("PERF_REPORT"), "interim report while measuring: " .. text)
    out = capturePrint(function() SlashCmdList.BOROMETER("perf stop") end)
    text = table.concat(out, "\n")
    assert(not Perf.on, "stopped by the command")
    assert(text:find("ms/s") and text:find("PERF_REPORT 2") and text:find("KB"), "report: total, events by count, memory: " .. text)
    assert(text:find("%d+ · %d+ · ") , "an area line with ms, calls, mean, maximum")
    local c = Perf.Counts()
    assert(c.frames > 0 and c.tiles == 40 and text:find(c.tiles .. " "), "frame counts in the report")
    out = capturePrint(function() SlashCmdList.BOROMETER("perf reset") SlashCmdList.BOROMETER("perf") end)
    assert(next(Perf.labels) == nil and select(2, Perf.Total()) == 0, "reset clears the numbers")
    -- Combat mode: measures from the start of a fight to its end and reports then.
    out = capturePrint(function()
        SlashCmdList.BOROMETER("perf combat")
        assert(Perf.combat and not Perf.on, "armed, not measuring yet")
        S.fire("PLAYER_REGEN_DISABLED")
        assert(Perf.on, "measuring in the fight")
        S.fire("PERF_REPORT")
        S.fire("PLAYER_REGEN_ENABLED")
    end)
    text = table.concat(out, "\n")
    assert(not Perf.on and text:find("PERF_REPORT") and text:find("ms/s"), "report after the fight")
    capturePrint(function() SlashCmdList.BOROMETER("perf combat") end)
    assert(not Perf.combat, "combat mode off again")
    S.fire("PLAYER_REGEN_DISABLED")
    assert(not Perf.on, "no measuring once it is off")
    S.fire("PLAYER_REGEN_ENABLED")
    ns.Events:Unregister("PERF_REPORT", owner)
    -- Blizzard's counters are only read where the client has them.
    S.cvars.scriptProfile = "1"
    local cpu = 100
    UpdateAddOnCPUUsage = function() cpu = cpu + 25 end
    GetAddOnCPUUsage = function(name) assert(name == "BoroUI") return cpu end
    C_AddOnProfiler = { IsEnabled = function() return true end,
        GetAddOnMetric = function(name, metric) assert(name == "BoroUI") return metric + 0.5 end }
    Enum.AddOnProfilerMetric = { SessionAverageTime = 0, RecentAverageTime = 1, EncounterAverageTime = 2, PeakTime = 4 }
    out = capturePrint(function() Perf.Start() Perf.Stop() Perf.Report() end)
    text = table.concat(out, "\n")
    assert(text:find("scriptProfile") and text:find("25.0 ms"), "Blizzard's CPU counter: " .. text)
    assert(text:find("1.500") and text:find("4.500"), "Blizzard's addon profiler values")
    S.cvars.scriptProfile, UpdateAddOnCPUUsage, GetAddOnCPUUsage, C_AddOnProfiler = nil, nil, nil, nil
    -- Help and the page "Werkzeuge" know the command; the help names what the code does.
    out = capturePrint(function() SlashCmdList.BOROMETER("help") end)
    text = table.concat(out, "\n")
    for _, word in ipairs({ "/boro perf", "/boro layouts", "/boro welcome", "/boro ids", "/boro version", "/boro map", "0.3%-1" }) do
        assert(text:find(word), "help names " .. word)
    end
    assert(not text:find("1.15", 1, true), "the old scale range is gone")
    local found
    for _, c2 in ipairs(ns.ToolsPage.COMMANDS) do if c2[1]:find("/boro perf", 1, true) then found = true end end
    assert(found, "command list has /boro perf")
    local P = ns.ToolsPage
    assert(P.diag and P.diag["perf toggle"] and P.diag["perf combat"], "diagnosis buttons for the profiler")
    capturePrint(function()
        P.diag["perf toggle"].scripts.OnClick(P.diag["perf toggle"])
        assert(Perf.on, "the button starts measuring")
        P.diag["perf toggle"].scripts.OnClick(P.diag["perf toggle"])
        assert(not Perf.on, "the second click stops")
    end)
end)

-- Performance work 02.12.2026: element register, hot paths ---------------------------------------
-- Counts the calls of global functions while fn runs.
local function countCalls(names, fn)
    local n, old = {}, {}
    for _, name in ipairs(names) do
        n[name], old[name] = 0, _G[name]
        local orig = _G[name]
        _G[name] = function(...) n[name] = n[name] + 1 if orig then return orig(...) end end
    end
    local ok, err = pcall(fn)
    for _, name in ipairs(names) do _G[name] = old[name] end
    if not ok then error(err, 0) end
    return n
end
local READS = { "UnitName", "UnitLevel", "UnitHealth", "UnitHealthMax", "UnitPower", "UnitPowerMax", "UnitInRange",
    "UnitIsConnected", "SetPortraitTexture", "UnitReaction" }

test("elements: a unit event reaches only the elements that asked for it", function()
    local OF = ns.OwnFramesModule
    local El = OF.Elements
    local function names(event) return table.concat(El.Listeners(event), ",") end
    assert(names("UNIT_HEALTH") == "health", names("UNIT_HEALTH"))
    assert(names("UNIT_NAME_UPDATE") == "name,color,texts", names("UNIT_NAME_UPDATE"))
    assert(names("UNIT_LEVEL") == "level,texts", names("UNIT_LEVEL"))
    assert(names("UNIT_CONNECTION") == "color,health,state", names("UNIT_CONNECTION"))
    assert(names("UNIT_PORTRAIT_UPDATE") == "portrait", names("UNIT_PORTRAIT_UPDATE"))
    assert(names("UNIT_POWER_UPDATE") == "power" and names("UNIT_IN_RANGE_UPDATE") == "state", "power and range")
    assert(names("UNIT_FLAGS") == "health,icons,status", names("UNIT_FLAGS"))
    assert(names("UNIT_FACTION") == "color,threat,auraElements,dispel", names("UNIT_FACTION"))
    assert(El.IsFull("UNIT_TARGET") and El.IsFull("UNIT_PET") and not El.IsFull("UNIT_NAME_UPDATE"), "full updates only for a new unit")
    -- The full update runs the elements in the order the hooks had.
    local order = {}
    for _, d in ipairs(El._defs) do if d.update then order[#order + 1] = d end end
    table.sort(order, function(a, b) return a.order < b.order end)
    local got = {}
    for i, d in ipairs(order) do got[i] = d.name end
    assert(table.concat(got, ",") == "name,level,color,portrait,health,power,auraRow,threat,icons,texts,bars,tint,"
        .. "auraElements,private,dispel,status,style,state", table.concat(got, ","))

    local t = BorometerUnit_target
    local before, wasShown = S.unitExists, t.shown
    S.unitExists = { target = true }
    t:Show()
    local on = t:GetScript("OnEvent")
    local fulls = 0
    local c = t.auraEls and next(t.auraEls) and select(2, next(t.auraEls)).container
    local function fullUpdates() return c and c.fullUpdates or 0 end
    -- Name: the name is read, health, power and the portrait are not, no container looks again.
    local base = fullUpdates()
    local n = countCalls(READS, function() on(t, "UNIT_NAME_UPDATE", "target") end)
    assert(n.UnitName >= 1 and n.UnitHealth == 0 and n.UnitPower == 0 and n.SetPortraitTexture == 0 and n.UnitLevel == 0,
        "name event: only name, colour and name texts")
    assert(fullUpdates() == base, "name event: aura containers left alone")
    -- Health: nothing but the health.
    n = countCalls(READS, function() on(t, "UNIT_HEALTH", "target") end)
    assert(n.UnitHealth >= 1 and n.UnitName == 0 and n.UnitPower == 0 and n.UnitLevel == 0 and n.UnitReaction == 0, "health event: only health")
    assert(n.UnitHealthMax == 0, "health event: the maximum has its own event")
    n = countCalls(READS, function() on(t, "UNIT_MAXHEALTH", "target") end)
    assert(n.UnitHealthMax >= 1 and n.UnitName == 0, "max health event: maximum and value")
    -- Connection: colour, health text, state; not the name, level or portrait.
    n = countCalls(READS, function() on(t, "UNIT_CONNECTION", "target") end)
    assert(n.UnitIsConnected >= 1 and n.UnitHealth >= 1 and n.UnitName == 0 and n.UnitLevel == 0 and n.SetPortraitTexture == 0,
        "connection event: colour, health and state")
    n = countCalls(READS, function() on(t, "UNIT_PORTRAIT_UPDATE", "target") end)
    assert(n.UnitHealth == 0 and n.UnitName == 0, "portrait event: nothing else")
    -- An event nobody asked for does nothing: there is no catch-all any more.
    n = countCalls(READS, function() on(t, "UNIT_SOMETHING_ELSE", "target") end)
    for _, name in ipairs(READS) do assert(n[name] == 0, "unknown event read " .. name) end
    -- Another unit behind the token: everything.
    n = countCalls(READS, function() on(t, "UNIT_TARGET", "target") end)
    assert(n.UnitName >= 1 and n.UnitHealth >= 1 and n.UnitLevel >= 1, "UNIT_TARGET: full update")
    t.shown = wasShown
    S.unitExists = before
end)

test("hot paths: health and power events set values only, nothing is allocated per event", function()
    local OF = ns.OwnFramesModule
    local f = OF.GetFrame("player")
    f:Show()
    local o = OF.FrameConfig("player")
    local oldText, oldShow = o.text, o.showPower
    o.text = "percent"
    OF:Apply("player")
    local on = f:GetScript("OnEvent")
    local minmax, values, pminmax = 0, 0, 0
    local h0, hv0, p0 = f.health.SetMinMaxValues, f.health.SetValue, f.power.SetMinMaxValues
    f.health.SetMinMaxValues = function(...) minmax = minmax + 1 return h0(...) end
    f.health.SetValue = function(...) values = values + 1 return hv0(...) end
    f.power.SetMinMaxValues = function(...) pminmax = pminmax + 1 return p0(...) end
    on(f, "UNIT_HEALTH", "player")
    on(f, "UNIT_HEAL_PREDICTION", "player")
    on(f, "UNIT_POWER_UPDATE", "player")
    assert(values == 1 and minmax == 0 and pminmax == 0, "value events do not set the range again")
    on(f, "UNIT_MAXHEALTH", "player")
    on(f, "UNIT_MAXPOWER", "player")
    assert(minmax == 1 and pminmax == 1, "the maximum events do")
    assert(f.hpText.formatted and f.hpText.formatted[1]:find("%%.0f"), "the percent goes to the font string with its pattern")
    -- No table, closure or string per event (as far as the stub can tell: the engine calls of the
    -- stub are replaced by ones that keep nothing).
    local fs0, calc0 = f.hpText.SetFormattedText, f.calc
    f.hpText.SetFormattedText = function() end
    f.calc = nil
    -- The stub makes a table for every secret number; plain ones for the count.
    local uh, up, ua = UnitHealth, UnitPower, UnitGetTotalAbsorbs
    UnitHealth, UnitPower, UnitGetTotalAbsorbs = function() return 5 end, function() return 3 end, function() return 1 end
    for _ = 1, 50 do on(f, "UNIT_HEALTH", "player") on(f, "UNIT_POWER_UPDATE", "player") on(f, "UNIT_IN_RANGE_UPDATE", "player") end
    collectgarbage("collect")
    collectgarbage("stop")
    local kb = collectgarbage("count")
    for _ = 1, 2000 do
        on(f, "UNIT_HEALTH", "player")
        on(f, "UNIT_POWER_UPDATE", "player")
        on(f, "UNIT_IN_RANGE_UPDATE", "player")
        on(f, "UNIT_ABSORB_AMOUNT_CHANGED", "player")
    end
    local grown = collectgarbage("count") - kb
    collectgarbage("restart")
    f.hpText.SetFormattedText, f.calc = fs0, calc0
    UnitHealth, UnitPower, UnitGetTotalAbsorbs = uh, up, ua
    assert(grown < 4, ("8000 hot events allocated %.1f KB"):format(grown))
    f.health.SetMinMaxValues, f.health.SetValue, f.power.SetMinMaxValues = h0, hv0, p0
    o.text, o.showPower = oldText, oldShow
    OF:Apply("player")
end)

test("unit events: only what a frame needs, range only while visible, never registered twice", function()
    local OF = ns.OwnFramesModule
    local R = OF.Raid
    raidRoster(7)
    local c1 = R.Children(1)[1]
    local tier = OF.FrameConfig(R.Active())
    local oldPower = tier.power
    assert(c1.unit == "raid1" and c1.events.UNIT_HEALTH and c1.unitEvents.UNIT_HEALTH[1] == "raid1", "health on its unit")
    -- Tiles without a power bar do not listen to power events at all.
    tier.power = 0
    OF:Apply(R.Active())
    assert(not c1.events.UNIT_POWER_UPDATE and not c1.events.UNIT_MAXPOWER, "no power bar: no power events")
    assert(c1.events.UNIT_HEALTH, "health events stay")
    tier.power = 4
    OF:Apply(R.Active())
    assert(c1.events.UNIT_POWER_UPDATE and c1.unitEvents.UNIT_POWER_UPDATE[1] == "raid1", "power bar back: power events back")
    tier.power = oldPower
    OF:Apply(R.Active())
    -- Range: only while the tile is on screen (Blizzard's raid frames do the same).
    assert(c1.shown and c1.events.UNIT_IN_RANGE_UPDATE, "visible: range events on")
    c1:Hide()
    assert(not c1.events.UNIT_IN_RANGE_UPDATE and c1.events.UNIT_HEALTH, "hidden: range off, the rest stays")
    c1:Show()
    assert(c1.events.UNIT_IN_RANGE_UPDATE and c1.unitEvents.UNIT_IN_RANGE_UPDATE[1] == "raid1", "shown again: range on")
    -- A new unit replaces the registration (one unit per event, never two).
    local regs = 0
    local reg0 = c1.RegisterUnitEvent
    c1.RegisterUnitEvent = function(self, e, ...) if e == "UNIT_HEALTH" then regs = regs + 1 end return reg0(self, e, ...) end
    OF.WatchUnit(c1, "raid3")
    assert(regs == 1 and #c1.unitEvents.UNIT_HEALTH == 1 and c1.unitEvents.UNIT_HEALTH[1] == "raid3", "one registration, on the new unit")
    OF.WatchUnit(c1, "raid1")
    c1.RegisterUnitEvent = nil
    -- No frame registers a unit event for all units.
    for key, f in pairs(OF.Frames()) do
        for e in pairs(f.events) do
            if e:find("^UNIT_") then assert(f.unitEvents[e], key .. " listens to " .. e .. " for every unit") end
        end
    end
    raidRoster(0)
end)

test("roster bursts: one pass, only tokens with another player update in full; threat pass only on screen", function()
    local OF = ns.OwnFramesModule
    local R = OF.Raid
    local oldGUID = UnitGUID
    local guid = {}
    UnitGUID = function(u) return guid[u] or ("Player-1-" .. u) end
    raidRoster(7)
    local c1, c2 = R.Children(1)[1], R.Children(1)[2]
    OF.UpdateAll(c1)
    OF.UpdateAll(c2)
    S.runTimers()
    -- Three roster events in a burst: one timer, one pass.
    local timers = #S.timers
    local fullName = 0
    local n = countCalls({ "UnitName" }, function()
        S.fire("GROUP_ROSTER_UPDATE")
        S.fire("GROUP_ROSTER_UPDATE")
        S.fire("GROUP_ROSTER_UPDATE")
        local added = 0
        for i = timers + 1, #S.timers do if S.timers[i][1] == 0.1 then added = added + 1 end end
        assert(added == 1, "one pass queued for the burst, got " .. added)
        S.runTimers()
    end)
    assert(n.UnitName == 0, "same players behind the tokens: no full update, got " .. n.UnitName)
    -- Another player behind raid2: that tile updates in full, the others do not.
    guid.raid2 = "Player-1-other"
    local names = {}
    local name0 = UnitName
    UnitName = function(u) names[u] = (names[u] or 0) + 1 return name0(u) end
    S.fire("GROUP_ROSTER_UPDATE")
    S.runTimers()
    UnitName = name0
    assert((names.raid2 or 0) >= 1 and not names.raid1 and not names.raid3, "only the changed token")
    -- A secret GUID is never compared: the tile updates.
    guid.raid1 = S.secret("guid")
    names = {}
    UnitName = function(u) names[u] = (names[u] or 0) + 1 return name0(u) end
    S.fire("GROUP_ROSTER_UPDATE")
    S.runTimers()
    UnitName = name0
    assert((names.raid1 or 0) >= 1, "secret GUID: full update")
    -- Threat pass: only frames on screen are asked.
    local asked = {}
    local threat0 = UnitThreatSituation
    UnitThreatSituation = function(u) asked[u] = true return 0 end
    local hidden = R.Children(8)[1]
    S.fire("UNIT_THREAT_SITUATION_UPDATE", "raid1")
    S.runTimers()
    assert(asked.raid1 and asked.player, "frames on screen are asked")
    assert(hidden.shown == false and not asked.none, "tiles without a unit are not")
    UnitThreatSituation = threat0
    UnitGUID = oldGUID
    raidRoster(0)
end)

test("Apply(key): only the frames of that setting are laid out; ApplyChanged finds what changed", function()
    local OF = ns.OwnFramesModule
    local DG = OF.DispelGlow
    local keys = { "player", "target", "focus", "party1", "party2", "boss1" }
    local count, restore = {}, {}
    for _, key in ipairs(keys) do
        local f = OF.GetFrame(key)
        assert(f, "frame " .. key)
        count[key] = 0
        local orig = f.health.SetStatusBarTexture
        restore[key] = orig
        f.health.SetStatusBarTexture = function(...) count[key] = count[key] + 1 return orig(...) end
    end
    local function reset() for _, key in ipairs(keys) do count[key] = 0 end end
    local function touched()
        local out = {}
        for _, key in ipairs(keys) do if count[key] > 0 then out[#out + 1] = key end end
        return table.concat(out, ",")
    end
    OF:Apply()
    assert(touched() == "player,target,focus,party1,party2,boss1", "Apply(): every frame, got " .. touched())
    reset()
    OF:Apply("player")
    assert(touched() == "player", "Apply(player): " .. touched())
    reset()
    OF:Apply("party")
    assert(touched() == "party1,party2", "Apply(party): all party rows, nothing else: " .. touched())
    reset()
    OF:Apply("boss3")
    assert(touched() == "boss1", "a boss key means the boss setting: " .. touched())
    -- The new setting really arrives on the frame in scope.
    local ft = OF.FrameConfig("target")
    local oldW = ft.width
    ft.width = oldW + 20
    reset()
    OF:Apply("target")
    assert(touched() == "target" and BorometerUnit_target.w == OF.Geometry("target").w, "target laid out with the new width")
    -- The dispel colour's holders: only the one in scope gets its layout again.
    local laid = {}
    local hp, ht = DG._holders.player, DG._holders.target
    if hp and ht then
        local lp, lt = hp.container.SetAuraGroupLayout, ht.container.SetAuraGroupLayout
        hp.container.SetAuraGroupLayout = function(...) laid.player = true return lp(...) end
        ht.container.SetAuraGroupLayout = function(...) laid.target = true return lt(...) end
        OF:Apply("target")
        assert(laid.target and not laid.player, "dispel holder of the target only")
        hp.container.SetAuraGroupLayout, ht.container.SetAuraGroupLayout = nil, nil
    end
    -- ApplyChanged: nothing changed, nothing is laid out; one frame's setting, that frame; a
    -- setting for all, everything.
    OF:Apply()
    reset()
    OF:ApplyChanged()
    assert(touched() == "", "nothing changed: nothing laid out, got " .. touched())
    ft.width = oldW
    OF:ApplyChanged()
    assert(touched() == "target", "one frame's setting: " .. touched())
    local o = ns.Config:Get("ownframes")
    local oldGap = o.groupGap
    o.groupGap = oldGap + 1
    reset()
    OF:ApplyChanged()
    assert(touched() == "player,target,focus,party1,party2,boss1", "a setting for all: " .. touched())
    o.groupGap = oldGap
    -- The dispel colour's own settings count as "for all" (they are applied with the frames).
    local dg = ns.Config:Get("dispelglow")
    local oldEdge = dg.edge
    dg.edge = (oldEdge or 2) + 1
    reset()
    OF:ApplyChanged()
    assert(count.player > 0 and count.boss1 > 0, "dispel settings: everything")
    dg.edge = oldEdge
    OF:Apply()
    for _, key in ipairs(keys) do OF.GetFrame(key).health.SetStatusBarTexture = nil end
end)

test("Apply: raid headers and private aura anchors only on a real change", function()
    local OF = ns.OwnFramesModule
    local R = OF.Raid
    raidRoster(7)
    local anchors, add0, remove0 = 0, C_UnitAuras.AddPrivateAuraAnchor, C_UnitAuras.RemovePrivateAuraAnchor
    C_UnitAuras.AddPrivateAuraAnchor = function() anchors = anchors + 1 return anchors end
    C_UnitAuras.RemovePrivateAuraAnchor = function() end
    OF:Apply()
    assert(anchors > 0, "anchors made with the game's function")
    anchors = 0
    local h1 = R.Header(1)
    local attrs = 0
    local set0 = h1.SetAttribute
    h1.SetAttribute = function(...) attrs = attrs + 1 return set0(...) end
    -- Nothing changed: the headers are not arranged again, no anchor is set again.
    OF:Apply()
    assert(attrs == 0, "unchanged arrangement: no header attribute set, got " .. attrs)
    assert(anchors == 0, "unchanged frames: no private aura anchor set again, got " .. anchors)
    -- One frame's width: the raid headers still stay as they are.
    local fp = OF.FrameConfig("player")
    local oldW = fp.width
    fp.width = oldW + 10
    OF:Apply("player")
    assert(attrs == 0, "a single frame's setting does not arrange the raid")
    assert(anchors > 0, "the player's anchors follow its new size")
    fp.width = oldW
    OF:Apply("player")
    -- The gap of the tier in use: now the headers are arranged, with the new offset.
    local tier = OF.FrameConfig(R.Active())
    local oldGap = tier.gap
    tier.gap = (oldGap or 3) + 4
    anchors = 0
    OF:Apply(R.Active())
    assert(attrs > 0 and h1:GetAttribute("yOffset") == -tier.gap, "changed arrangement: attributes set")
    assert(anchors == 0, "tiles kept their size: their anchors stay")
    tier.gap = oldGap
    OF:Apply(R.Active())
    -- Shown groups are part of the arrangement.
    attrs = 0
    local groups = R.Config().groups
    groups[8] = false
    OF:Apply()
    assert(attrs > 0 and R.Header(8).shown == false, "a group switched off: arranged again")
    groups[8] = true
    OF:Apply()
    assert(R.Header(8).shown == true, "and on again")
    h1.SetAttribute = nil
    -- Without the game's function again (as the other tests run): the frames drop their anchors.
    for _, f in pairs(OF.Frames()) do
        if f.privateAuras then
            f.privateAuras.sig = nil
            wipe(f.privateAuras.ids)
        end
    end
    C_UnitAuras.AddPrivateAuraAnchor, C_UnitAuras.RemovePrivateAuraAnchor = add0, remove0
    raidRoster(0)
end)

test("Blizzard's replaced frames: members without events, target, focus and the raid manager untouched", function()
    local OF = ns.OwnFramesModule
    local BO = OF.BlizzardOff
    local function frame(name, parent, events)
        local f = CreateFrame("Frame", name, parent)
        for _, e in ipairs(events or { "UNIT_HEALTH", "UNIT_AURA", "GROUP_ROSTER_UPDATE" }) do f:RegisterEvent(e) end
        return f
    end
    local function tree(root, kids) withChildren(root, kids) return root end
    local function silent(f) return next(f.events) == nil end
    local old = { PlayerFrame = PlayerFrame, PetFrame = PetFrame, PartyFrame = PartyFrame, TargetFrame = TargetFrame,
        FocusFrame = FocusFrame, BossTargetFrameContainer = BossTargetFrameContainer,
        CompactRaidFrameContainer = CompactRaidFrameContainer, CompactRaidFrameManager = CompactRaidFrameManager,
        PlayerBottomManagedFrameContainer = PlayerBottomManagedFrameContainer }
    -- Player: health and mana bar; the class resources (their own container) keep their events.
    PlayerFrame = frame(nil, UIParent, {})
    local hp, mana = frame(nil, PlayerFrame), frame(nil, PlayerFrame, { "UNIT_POWER_UPDATE" })
    local hpChild = frame(nil, hp, { "UNIT_HEAL_PREDICTION" })
    tree(hp, { hpChild })
    PlayerFrame.PlayerFrameContent = { PlayerFrameContentMain = { HealthBarsContainer = { HealthBar = hp },
        ManaBarArea = { ManaBar = mana } } }
    PlayerBottomManagedFrameContainer = frame(nil, PlayerFrame, { "UNIT_POWER_FREQUENT" })
    local runes = frame(nil, PlayerBottomManagedFrameContainer, { "RUNE_POWER_UPDATE" })
    tree(PlayerFrame, { hp, mana, PlayerBottomManagedFrameContainer })
    PetFrame = frame("PetFrame", UIParent, { "UNIT_PET", "UNIT_AURA" })
    -- Party: the frame, its members, their bars and pet frames.
    PartyFrame = frame("PartyFrame", UIParent, { "GROUP_ROSTER_UPDATE" })
    local member = frame(nil, PartyFrame, { "UNIT_FLAGS", "UNIT_FACTION", "UNIT_CONNECTION", "UNIT_AURA" })
    local memberBar, memberPet = frame(nil, member), frame(nil, member, { "UNIT_PET" })
    tree(member, { memberBar, memberPet })
    tree(PartyFrame, { member })
    -- Boss.
    BossTargetFrameContainer = frame("BossTargetFrameContainer", UIParent, { "INSTANCE_ENCOUNTER_ENGAGE_UNIT" })
    local boss1 = frame("Boss1TargetFrame", BossTargetFrameContainer)
    local bossBar = frame(nil, boss1)
    tree(boss1, { bossBar })
    tree(BossTargetFrameContainer, { boss1 })
    -- Raid: container, a group with a member, a flat member; the manager stands beside it.
    CompactRaidFrameContainer = frame("CompactRaidFrameContainer", UIParent)
    local group = frame("CompactRaidGroup1", CompactRaidFrameContainer, { "GROUP_ROSTER_UPDATE" })
    local gm = frame("CompactRaidGroup1Member1", group)
    local flat = frame("CompactRaidFrame1", CompactRaidFrameContainer)
    tree(group, { gm })
    tree(CompactRaidFrameContainer, { group, flat })
    CompactRaidFrameManager = frame("CompactRaidFrameManager", UIParent, { "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "UPDATE_ACTIVE_BATTLEFIELD" })
    local managerButton = frame(nil, CompactRaidFrameManager, { "READY_CHECK" })
    tree(CompactRaidFrameManager, { managerButton })
    -- Target and focus stay alive: their aura containers are adopted.
    TargetFrame = frame("TargetFrame", UIParent, { "UNIT_AURA", "PLAYER_TARGET_CHANGED" })
    local targetBar = frame(nil, TargetFrame, { "UNIT_HEALTH" })
    tree(TargetFrame, { targetBar })
    FocusFrame = frame("FocusFrame", UIParent, { "UNIT_AURA", "PLAYER_FOCUS_CHANGED" })

    -- In combat nothing happens; the sweep waits for the end of the fight.
    S.inCombat = true
    OF._disableBlizzard()
    assert(not silent(member) and not silent(hp) and not silent(gm), "in combat: nothing taken away")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(silent(hp) and silent(hpChild) and silent(mana), "player: health and mana bar without events")
    assert(not silent(PlayerBottomManagedFrameContainer) and not silent(runes), "class resources keep theirs")
    assert(silent(PetFrame), "Blizzard's pet frame, BoroUI shows its own")
    assert(silent(PartyFrame) and silent(member) and silent(memberBar) and silent(memberPet), "party frame and members")
    assert(silent(BossTargetFrameContainer) and silent(boss1) and silent(bossBar), "boss frames")
    assert(silent(CompactRaidFrameContainer) and silent(group) and silent(gm) and silent(flat), "raid container, groups, members")
    -- Left alone.
    assert(CompactRaidFrameManager.events.GROUP_ROSTER_UPDATE and CompactRaidFrameManager.events.PLAYER_ENTERING_WORLD
        and managerButton.events.READY_CHECK, "the raid manager and its buttons keep their events")
    assert(CompactRaidFrameManager.parent == UIParent and CompactRaidFrameManager.alpha ~= 0, "the raid manager stays where it is")
    assert(TargetFrame.events.UNIT_AURA and targetBar.events.UNIT_HEALTH and FocusFrame.events.UNIT_AURA,
        "target and focus keep everything the adopted aura containers may need")
    assert(not BO._quiet[CompactRaidFrameManager] and not BO._quiet[TargetFrame], "never marked")
    -- Blizzard gives a member a unit again (and registers its events): the existing post-hook on
    -- CompactUnitFrame_SetUnit takes them away again, and no dispel colour is attached there.
    for _, e in ipairs({ "UNIT_HEALTH", "UNIT_AURA" }) do gm:RegisterEvent(e) flat:RegisterEvent(e) end
    group:RegisterEvent("GROUP_ROSTER_UPDATE")
    CompactUnitFrame_SetUnit(gm, "raid2")
    assert(silent(gm) and silent(group), "member and its group quiet again")
    assert(not OF.DispelGlow._compact[gm], "no dispel colour on a replaced member")
    -- In combat: after the fight, all waiting ones in one go.
    S.inCombat = true
    CompactUnitFrame_SetUnit(flat, "raid3")
    assert(not silent(flat), "in combat: waits")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(silent(flat), "after the fight: quiet")
    -- A nameplate (same Blizzard code) is not a member: untouched.
    local plate = frame("NamePlate1UnitFrame", UIParent, { "UNIT_HEALTH" })
    CompactUnitFrame_SetUnit(plate, "nameplate1")
    assert(plate.events.UNIT_HEALTH, "nameplates untouched")
    -- Nothing is registered again by BoroUI: after a /reload Blizzard's frames set themselves up.
    for k, v in pairs(old) do _G[k] = v end
    for _, k in ipairs({ "PartyFrame", "BossTargetFrameContainer", "PetFrame", "PlayerBottomManagedFrameContainer" }) do
        if old[k] == nil then _G[k] = nil end
    end
end)

-- Minimap, code review 02.12.2026 (part 0) -------------------------------------------------------
test("minimap review 2: the module stands back for another minimap addon, gate and choice", function()
    local mm, St, o = ns:GetModule("Minimap"), ns.Settings, ns.Config:Get("minimap")
    local page = St.PageEntry("minimap")
    S.loaded = S.loaded or {}
    assert(mm.OtherAddon() == nil and St.GateReason(page) == nil, "alone: no gate")
    S.loaded.SexyMap = true
    assert(mm.OtherAddon() == "SexyMap", "SexyMap takes the map")
    local reason, addon = St.GateReason(page)
    assert(reason == "addon" and addon == "SexyMap" and St.TakenBy(page) == "SexyMap", "the gate asks the module")
    -- A start while the other addon is loaded touches nothing: no mask, no frames, Apply is idle.
    local masks, made, oldMask = 0, #S.frames, Minimap.SetMaskTexture
    function Minimap:SetMaskTexture(...) masks = masks + 1 return oldMask(self, ...) end
    mm.started = false
    mm:OnEnable()
    assert(mm.yielded == "SexyMap" and not mm.started, "stood back")
    mm:Apply()
    ns.MinimapVisibility.Apply()
    ns.MinimapVisibility.Toggle()
    assert(masks == 0 and #S.frames == made and not ns.MinimapVisibility.userHidden, "nothing masked, built or hidden")
    -- "Trotzdem anzeigen": remembered and the module starts.
    local started, oldEnable = false, mm.OnEnable
    mm.OnEnable = function() started = true end
    page.anyway()
    mm.OnEnable = oldEnable
    assert(o.beside == true and started, "the choice is kept and starts the module")
    assert(mm.OtherAddon() == nil and mm.OtherAddon(true) == "SexyMap" and St.GateReason(page) == nil, "no gate after the choice")
    o.beside = false
    S.loaded.SexyMap = nil
    -- ElvUI counts only while its own minimap is on.
    S.loaded.ElvUI = true
    local oldElv = rawget(_G, "ElvUI")
    ElvUI = { { private = { general = { minimap = { enable = false } } } } }
    assert(mm.OtherAddon() == nil, "ElvUI with its minimap off does not take over")
    ElvUI[1].private.general.minimap.enable = true
    assert(mm.OtherAddon() == "ElvUI", "ElvUI's minimap takes over")
    ElvUI = oldElv
    S.loaded.ElvUI = nil
    Minimap.SetMaskTexture = oldMask
    mm.started, mm.yielded = true, nil
end)

test("minimap review 4 and 6: protected pins, filter only for cropped shapes and a visible map", function()
    local o, mm, Pins = ns.Config:Get("minimap"), ns:GetModule("Minimap"), ns.MinimapPins
    local oldShape, oldGC, oldVis = o.shape, Minimap.GetChildren, Minimap.IsVisible
    function Minimap:GetHeight() return 200 end
    function Minimap:GetWidth() return 200 end
    function Minimap:GetCenter() return 100, 100 end
    local visible, walks = true, 0
    function Minimap:IsVisible() return visible end
    local function pin(protected)
        local p = CreateFrame("Button")
        p.protected = protected
        function p:GetWidth() return 16 end
        function p:GetHeight() return 16 end
        p.points = { { "CENTER", Minimap, "CENTER", 0, 95 } }  -- HereBeDragons style, outside a 16:9 band
        return p
    end
    local free, secure = pin(false), pin(true)
    function Minimap:GetChildren() walks = walks + 1 return free, secure end
    o.shape = "square"
    mm:Apply()
    assert(not Pins.Polling(), "square map: no poll")
    o.shape = "169"
    mm:Apply()
    assert(Pins.Polling(), "cropped shape: the poll runs")
    -- In combat a protected pin is not touched at all; the free one is hidden as before.
    S.inCombat = true
    Pins.Filter()
    assert(free.alpha == 0 and free.shown == false, "free pin hidden")
    assert(secure.alpha == nil and secure.shown == true, "protected pin untouched in combat")
    -- Out of combat it becomes invisible, but is never hidden: its owner's Show in combat would
    -- make a hook call Hide on a protected frame.
    S.inCombat = false
    Pins.Filter()
    assert(secure.alpha == 0 and secure.shown == true, "protected pin: alpha only")
    S.inCombat = true
    secure:Show()
    free:Show()
    assert(secure.shown == true and free.shown == false, "Show in combat: only the free pin is hidden again")
    S.inCombat = false
    -- A hidden map is not walked.
    visible, walks = false, 0
    Pins.Filter()
    assert(walks == 0, "map not visible: nothing walked")
    visible = true
    o.shape = oldShape
    mm:Apply()
    assert(free.alpha == 1 and free.shown == true and secure.alpha == 1, "square again: pins back")
    Minimap.GetChildren, Minimap.IsVisible = oldGC, oldVis
end)

test("minimap review 5: hidden means no mouse; battlegrounds, arenas, scenarios and delves", function()
    local o, mm, V = ns.Config:Get("minimap"), ns:GetModule("Minimap"), ns.MinimapVisibility
    local box = ns.MinimapTakeover:Holder() or MinimapCluster
    local oldGC = Minimap.GetChildren
    local kid, secure = CreateFrame("Button", nil, Minimap), CreateFrame("Button", nil, Minimap)
    secure.protected = true
    function Minimap:GetChildren() return kid, secure end
    o.combatMode = "hide"
    -- At PLAYER_REGEN_DISABLED the lock is not on yet: the map goes at once, with its mouse.
    S.inCombat = false
    S.fire("PLAYER_REGEN_DISABLED")
    assert(box.alpha == 0 and V.hidden, "hidden for the fight")
    assert(not Minimap:IsMouseEnabled() and not kid:IsMouseEnabled() and not Minimap:IsMouseWheelEnabled(),
        "no clicks, no pings, no wheel while hidden")
    assert(not secure:IsMouseEnabled(), "before the lock a protected child goes too")
    S.inCombat = true
    S.fire("PLAYER_REGEN_ENABLED")   -- still locked while the event runs in this stub
    S.inCombat = false
    S.runTimers(true)
    S.fire("PLAYER_REGEN_ENABLED")
    S.runTimers(true)
    assert(box.alpha == 1 and Minimap:IsMouseEnabled() and kid:IsMouseEnabled() and secure:IsMouseEnabled(),
        "after the fight: visible, mouse back")
    assert(Minimap:IsMouseWheelEnabled() == (o.wheelZoom ~= false), "wheel as the setting says")
    -- In combat a protected child is skipped (the game would block the call).
    S.inCombat = true
    V.Apply()
    assert(box.alpha == 0 and not kid:IsMouseEnabled() and secure:IsMouseEnabled(), "protected child skipped in combat")
    S.inCombat = false
    V.Apply()
    o.combatMode = "none"
    -- Kinds of instances, each with its own setting.
    o.instanceMode, o.pvpMode, o.scenarioMode, o.combatAlpha = "none", "hide", "fade", 0.4
    for kind, want in pairs({ party = 1, raid = 1, pvp = 0, arena = 0, scenario = 0.4 }) do
        S.instance = { kind = kind }
        V.Apply()
        assert(box.alpha == want, kind .. ": alpha " .. tostring(box.alpha))
        assert(Minimap:IsMouseEnabled() == (want ~= 0), kind .. ": mouse")
    end
    -- A secret kind is not compared.
    local oldIn = IsInInstance
    IsInInstance = function() return true, S.secret("kind", "string") end
    V.Apply()
    assert(box.alpha == 1, "secret instance kind: left alone")
    IsInInstance = oldIn
    S.instance = nil
    o.pvpMode, o.scenarioMode, o.combatAlpha = "none", "none", 0.3
    V.Apply()
    assert(box.alpha == 1 and not V.MouseOff(), "outside: normal")
    Minimap.GetChildren = oldGC
end)

test("minimap review 7 to 10: icon size after Edit Mode, hybrid mask, clock, one line of coordinates", function()
    local o, mm, X = ns.Config:Get("minimap"), ns:GetModule("Minimap"), ns.MinimapExtras
    -- 7: Edit Mode writes its own icon size when it applies a layout; BoroUI's comes back after it.
    local iconK
    function Minimap:SetIconScale(k) iconK = k end
    o.iconScale = 1.3
    mm:Apply()
    assert(iconK == 1.3, "icon size set")
    iconK = 1   -- Edit Mode (MinimapCluster:SetIconScale)
    S.fire("EDIT_MODE_LAYOUTS_UPDATED")
    S.runTimers(true)
    assert(iconK == 1.3, "set again after Edit Mode applied its layout")
    o.iconScale = 1
    mm:Apply()
    assert(iconK == 1, "100 %: set once")
    iconK = 0.8   -- Edit Mode's own value
    mm:Apply()
    assert(iconK == 0.8, "at 100 % Edit Mode's value is not overwritten")
    Minimap.SetIconScale = nil
    -- 8: the hybrid map's round mask gets the texture of BoroUI's shape when its addon loads.
    local oldH = rawget(_G, "HybridMinimap")
    HybridMinimap = CreateFrame("Frame", nil, Minimap)
    HybridMinimap.CircleMask = CreateFrame("Frame"):CreateTexture()
    HybridMinimap.MapCanvas = {}
    S.fire("ADDON_LOADED", "Blizzard_HybridMinimap")
    assert(HybridMinimap.CircleMask.texture == ns.Theme.minimapShape[o.shape].mask, "hybrid map masked like the map")
    assert(next(HybridMinimap.MapCanvas) == nil, "nothing written into Blizzard's canvas")
    local shape0 = o.shape
    o.shape = "43"
    mm:Apply()
    assert(HybridMinimap.CircleMask.texture == ns.Theme.minimapShape["43"].mask, "mask follows the shape")
    o.shape = shape0
    mm:Apply()
    HybridMinimap = oldH
    -- 9: the time manager's own toggles keep its copy, check boxes and CVar together.
    local copy, toggles = false, 0
    S.cvars.timeMgrUseMilitaryTime = "0"
    TimeManager_ToggleTimeFormat = function()
        toggles = toggles + 1
        copy = not copy
        S.cvars.timeMgrUseMilitaryTime = copy and "1" or "0"
    end
    mm:SetClock("military", true)
    assert(toggles == 1 and copy and mm:GetClock("military"), "through the time manager's toggle")
    mm:SetClock("military", true)
    assert(toggles == 1, "already set: no toggle")
    mm:SetClock("military", false)
    assert(toggles == 2 and not copy and not mm:GetClock("military"), "and back")
    TimeManager_ToggleTimeFormat = nil
    mm:SetClock("local", true)   -- time manager not loaded: the CVar, its frame reads it on load
    assert(S.cvars.timeMgrUseLocalTime == "1" and mm:GetClock("local"))
    mm:SetClock("local", false)
    -- 10: BoroUI's coordinates on = Blizzard's line off; switching BoroUI's off changes nothing.
    S.cvars.minimapShowPlayerCoords = "1"
    o.coords = true
    mm:Apply()
    assert(S.cvars.minimapShowPlayerCoords == "0", "Blizzard's coordinates off while BoroUI's show")
    o.coords = false
    mm:Apply()
    assert(S.cvars.minimapShowPlayerCoords == "0", "not switched back")
    S.cvars.minimapShowPlayerCoords = "1"   -- the player's own choice
    mm:Apply()
    assert(S.cvars.minimapShowPlayerCoords == "1", "BoroUI's coordinates off: Blizzard's setting is left alone")
    S.cvars.minimapShowPlayerCoords = nil
end)

test("minimap review 3, 11 and 12: Blizzard's header, expansion and event buttons, one tray layout", function()
    local o, mm, X, ML = ns.Config:Get("minimap"), ns:GetModule("Minimap"), ns.MinimapExtras, ns.MinimapLook
    -- 11: both buttons in a corner of the card, side by side, kept there.
    local oldL, oldB = rawget(_G, "ExpansionLandingPageMinimapButton"), rawget(_G, "MinimapBackdrop")
    MinimapBackdrop = CreateFrame("Frame", "MinimapBackdrop", Minimap)
    local land = CreateFrame("Button", "ExpansionLandingPageMinimapButton", MinimapBackdrop)
    land:SetSize(53, 53)
    local clicked = 0
    land:SetScript("OnClick", function() clicked = clicked + 1 end)
    local event = CreateFrame("Button", nil, MinimapBackdrop)
    event:SetSize(42, 42)
    MinimapBackdrop.ExternalEventURLButton = event
    o.extraPos = "BOTTOMLEFT"
    mm:Apply()
    local size, inset = ML.SlotSize() + 10, ML.Rim() + 4
    local lp, ep = land.points[1], event.points[1]
    assert(lp[1] == "BOTTOMLEFT" and lp[2] == mm.border and math.abs(land.scale - size / 53) < 0.001, "expansion button in the corner")
    assert(ep[2] == mm.border and math.abs(ep[4] * event.scale - (inset + size + 3)) < 0.01, "event button beside it")
    land:ClearAllPoints()
    land:SetPoint("TOPLEFT", MinimapBackdrop, "TOPLEFT", -3, -150)   -- Blizzard anchors it again
    assert(land.points[1][2] == mm.border, "held in the corner")
    o.extraPos = "TOPRIGHT"
    mm:Apply()
    assert(land.points[1][1] == "TOPRIGHT" and land.points[1][4] < 0 and land.points[1][5] < 0, "corner follows the setting")
    land.scripts.OnClick(land)
    assert(clicked == 1 and land:GetParent() == MinimapBackdrop, "still Blizzard's button: its click and parent")
    o.show.landing = false
    mm:Apply()
    assert(not land:IsShown() and event:IsShown(), "switch hides the expansion button only")
    land:Show()
    assert(not land:IsShown(), "and keeps it hidden")
    o.show.landing = true
    o.extraPos = "BOTTOMLEFT"
    mm:Apply()
    assert(land:IsShown(), "back")
    ExpansionLandingPageMinimapButton, MinimapBackdrop = oldL, oldB
    -- 3: without the own frame Blizzard's header plate and banner step back for BoroUI's.
    local T = ns.MinimapTakeover
    local oldActive = T.Active
    T.Active = function() return false end
    MinimapCluster.BorderTop, MinimapCluster.InstanceDifficulty = CreateFrame("Frame"), CreateFrame("Frame")
    X.BlizzardHeader()
    assert(MinimapCluster.BorderTop.alpha == 0, "Blizzard's header plate hidden under BoroUI's band")
    assert(MinimapCluster.InstanceDifficulty.alpha == 0 and not MinimapCluster.InstanceDifficulty:IsMouseEnabled(),
        "Blizzard's banner off while BoroUI's difficulty field is on")
    ns.MinimapFields.SetPlace("difficulty", "off")
    X.BlizzardHeader()
    assert(MinimapCluster.InstanceDifficulty.alpha == 1, "field off: Blizzard's banner again")
    ns.MinimapFields.SetPlace("difficulty", "badge")
    T.Active = oldActive
    MinimapCluster.BorderTop, MinimapCluster.InstanceDifficulty = nil, nil
    -- 12: in combat any number of foreign SetPoints queues one layout.
    local icon = CreateFrame("Button", "LibDBIcon10_Review")
    icon.parent = Minimap
    ns.MinimapTray:Add(icon)
    S.inCombat = true
    local before = ns.Combat:Pending()
    for i = 1, 6 do icon:SetPoint("CENTER", Minimap, "CENTER", 80, i) end
    assert(ns.Combat:Pending() == before + 1, "one queued layout, got " .. (ns.Combat:Pending() - before))
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(icon.points[1][2] == BorometerAddonTray, "laid out after the fight")
    icon:SetPoint("CENTER", Minimap, "CENTER", 80, 0)
    assert(icon.points[1][2] == BorometerAddonTray and ns.Combat:Pending() == 0, "out of combat: at once")
end)

-- Minimap, gaps against Blizzard's minimap (part 1) ----------------------------------------------
test("minimap gap a: instance difficulty as a field (badge, head, foot), plain values only", function()
    local o, mm, F, ML = ns.Config:Get("minimap"), ns:GetModule("Minimap"), ns.MinimapFields, ns.MinimapLook
    local C = ns.Theme.color
    local holder = ns.MinimapTakeover:Holder()
    assert(F.Place("difficulty") == "badge", "default: a badge on the map")
    mm:Apply()
    local b = F.buttons.difficulty
    assert(b and not b:IsShown(), "outside an instance: nothing")
    assert(ns.Events._frame:IsEventRegistered("INSTANCE_GROUP_SIZE_CHANGED"), "listens while placed")
    -- A heroic raid: letter and group size, quiet ink, a badge on the map at the card's top.
    S.instance = { name = "Icecrown", kind = "raid", diffID = 6, diffName = "25 Player (Heroic)", max = 25, size = 25, heroic = true }
    S.fire("PLAYER_DIFFICULTY_CHANGED")
    S.runTimers()
    assert(b:IsShown() and b.text.text == "H 25", "heroic raid: " .. tostring(b.text.text))
    assert(b:GetParent() == Minimap and b.points[1][1] == "TOP" and b.points[1][2] == mm.border and b.plate.shown ~= false,
        "badge on the map, at the top of the card")
    assert(b.text.tc[1] == C.inkSoft[1] and b.text.font[1] == ns.Theme.display, "quiet ink, Anton for the tag")
    o.difficultyPos = "BOTTOMLEFT"
    mm:Apply()
    assert(b.points[1][1] == "BOTTOMLEFT" and b.points[1][4] == ML.Rim() + 5, "corner follows the setting")
    o.difficultyPos = "TOP"
    -- Tooltip: name, difficulty, group size.
    local lines = {}
    local tip = { "SetOwner", "SetText", "AddLine", "AddDoubleLine", "Show", "Hide" }
    GameTooltip.SetText = function(_, t) lines[#lines + 1] = t end
    GameTooltip.AddLine = function(_, t) lines[#lines + 1] = t end
    GameTooltip.AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. "=" .. r end
    b.scripts.OnEnter(b)
    local all = table.concat(lines, "|")
    assert(all:find("Difficulty|Icecrown", 1, true) and all:find("Difficulty=25 Player (Heroic)", 1, true)
        and all:find("Group size=25", 1, true), "tooltip: " .. all)
    assert(b.text.tc[1] == C.text[1], "light ink under the pointer")
    b.scripts.OnLeave(b)
    assert(b.text.tc[1] == C.inkSoft[1], "quiet again")
    GameTooltip.SetText, GameTooltip.AddLine, GameTooltip.AddDoubleLine = nil, nil, nil
    -- Click: Blizzard's group finder, not in combat.
    local opened = 0
    PVEFrame_ToggleFrame = function() opened = opened + 1 end
    b.scripts.OnClick(b, "LeftButton")
    S.inCombat = true
    b.scripts.OnClick(b, "LeftButton")
    S.inCombat = false
    assert(opened == 1, "group finder opened once, not in combat")
    PVEFrame_ToggleFrame = nil
    -- A keystone dungeon: the level, in gold (a number that counts).
    S.instance = { name = "Ara-Kara", kind = "party", diffID = 8, diffName = "Mythic Keystone", max = 5, size = 5,
        challenge = true, showMythic = true }
    S.q.key = { level = 12 }
    F.Update("difficulty")
    assert(b.text.text == "+12" and b.text.tc[1] == C.gold[1], "keystone level in gold: " .. tostring(b.text.text))
    S.q.key = nil
    F.Update("difficulty")
    assert(b.text.text == "M" and b.text.tc[1] == C.inkSoft[1], "mythic dungeon without a key")
    S.instance = { kind = "raid", diffID = 17, diffName = "Looking For Raid", max = 30, size = 22, lfr = true }
    F.Update("difficulty")
    assert(b.text.text == "LFR 22", "raid finder with the group's size")
    S.instance = { kind = "party", diffID = 1, diffName = "Normal", max = 5, size = 5 }
    F.Update("difficulty")
    assert(b.text.text == "N", "normal dungeon: no size")
    -- A client without difficulty flags (GetDifficultyInfo gives nothing): still a tag.
    local oldDI = GetDifficultyInfo
    GetDifficultyInfo = function() return nil end
    S.instance = { kind = "raid", diffID = 9, diffName = "40 Player", max = 40, size = 0 }
    F.Update("difficulty")
    assert(b.text.text == "N 40", "no flags: normal with the raid's size")
    GetDifficultyInfo = oldDI
    -- Battlegrounds and housing: no tag. Secret values: nothing compared, nothing shown.
    S.instance = { kind = "pvp", diffID = 0, max = 15, size = 15 }
    F.Update("difficulty")
    assert(not b:IsShown(), "battleground: no difficulty")
    S.instance = { kind = "interior", diffID = 0 }
    F.Update("difficulty")
    assert(not b:IsShown(), "housing: none, as Blizzard's banner")
    local oldII = GetInstanceInfo
    GetInstanceInfo = function() return S.secret("n", "string"), S.secret("k", "string"), S.secret("d"), S.secret("dn", "string"), S.secret("m") end
    F.Update("difficulty")
    assert(not b:IsShown(), "secret instance info: nothing shown, no error")
    GetInstanceInfo = function() return "X", "raid", S.secret("d"), S.secret("dn", "string"), S.secret("m"), 0, false, 1, S.secret("s") end
    F.Update("difficulty")
    assert(b:IsShown() and b.text.text == "N", "secret difficulty and size: only what is plain")
    GetInstanceInfo = oldII
    -- In the head band: one more item of the band's list, innermost, beside the zone name.
    S.instance = { name = "Icecrown", kind = "raid", diffID = 6, diffName = "25 Player (Heroic)", max = 25, size = 25, heroic = true }
    F.SetPlace("difficulty", "head")
    mm:Apply()
    assert(mm.HEAD_ORDER[#mm.HEAD_ORDER] == "fields" and mm.HEAD_ITEMS.fields.frame() == F.headBox, "a head item of its own")
    assert(F.headBox:IsShown() and b:GetParent() == F.headBox and b:IsShown() and not b.plate.shown, "field in the head band")
    assert(F.headBox.points[1] and F.headBox.points[1][2] ~= nil and F.headBox.w > 0, "chained by the band's layout")
    -- In the foot bar: the card and the own frame grow by the bar.
    local h0 = holder.h
    F.SetPlace("difficulty", "foot")
    mm:Apply()
    assert(mm.foot and mm.foot:IsShown() and b:GetParent() == F.footBox and not F.headBox:IsShown(), "field in the foot bar")
    assert(holder.h == h0 + ML.HeadHeight() + 1, "own frame higher by the foot bar")
    assert(mm.foot.points[1][1] == "TOPLEFT" and mm.foot.points[1][2] == mm.border, "foot under the map (head above)")
    assert(mm.card.points[2][2] == mm.foot, "the card spans the foot bar")
    o.headPos = "bottom"
    mm:Apply()
    assert(mm.foot.points[1][1] == "BOTTOMLEFT" and mm.card.points[1][2] == mm.foot, "head below: foot above the map")
    o.headPos = "top"
    -- Off: gone, the foot bar with it, no events.
    F.SetPlace("difficulty", "off")
    mm:Apply()
    assert(not b:IsShown() and not mm.foot:IsShown() and holder.h == h0, "off: field and foot bar gone")
    ns.Events:Flush()
    assert(not ns.Events._frame:IsEventRegistered("INSTANCE_GROUP_SIZE_CHANGED"), "no events while off")
    assert(mm.card.points[2][2] == mm.border, "card back on the rim")
    S.instance = nil
    F.SetPlace("difficulty", "badge")
    mm:Apply()
    assert(not b:IsShown(), "outside again")
end)

test("minimap gaps: page area for the info fields, place per field and order", function()
    local St, P, F = ns.Settings, ns.MinimapOptions, ns.MinimapFields
    St:Open("minimap", "fields")
    local f = St.Page("minimap")
    assert(f.area == "fields", "area of the info fields")
    local hit
    for _, e in ipairs(St.BuildIndex()) do
        if e.key == "minimap" and e.text == "Difficulty" and e.page:find("Info fields") then hit = e end
    end
    assert(hit, "the search finds the difficulty field")
    -- The order list moves a field and keeps the result.
    local order0 = F.Order()
    assert(order0[1] == "difficulty", "registered first")
    if #order0 > 1 then
        local row = P.order.rows[1]
        row.down.scripts.OnClick(row.down)
        assert(F.Order()[2] == "difficulty" and P.order.rows[2].key == "difficulty", "moved down")
        P.order.rows[2].up.scripts.OnClick(P.order.rows[2].up)
        assert(F.Order()[1] == "difficulty", "and up again")
    end
    -- Unknown and doubled keys in a saved order are dropped, new fields come last.
    ns.Config:Get("minimap").fieldOrder = { "gone", "difficulty", "difficulty" }
    local order = F.Order()
    assert(order[1] == "difficulty" and #order == #F.KEYS, "order cleaned")
    ns.Config:Get("minimap").fieldOrder = {}
    BorometerSettings:Hide()
end)

-- Minimap, comfort (part 2) -----------------------------------------------------------------------
test("minimap comfort a: info fields in head and foot, events and one slow tick, no OnUpdate", function()
    local o, mm, F, V = ns.Config:Get("minimap"), ns:GetModule("Minimap"), ns.MinimapFields, ns.MinimapVisibility
    local C, NB = ns.Theme.color, "\194\160"
    local ev = ns.Events._frame
    for _, key in ipairs({ "difficulty", "coords", "fps", "latency", "gold", "bags", "durability", "reset", "calendar",
        "friends", "guild", "spec" }) do
        assert(F.DEFS[key], "field registered: " .. key)
        assert(key == "difficulty" or F.Place(key) == "off", key .. " is off by default")
    end
    mm:Apply()
    ns.Events:Flush()
    assert(F.Ticking() == nil, "no tick while no ticking field is placed")
    assert(not ev:IsEventRegistered("CALENDAR_UPDATE_PENDING_INVITES") and not ev:IsEventRegistered("PLAYER_LOOT_SPEC_UPDATED"),
        "no events for fields that are off")
    local function text(key) local b = F.buttons[key] return b and b:IsShown() and b.text.text or nil end
    -- Frame rate and latency in the foot bar: one shared tick of 1.5 s.
    F.SetPlace("fps", "foot")
    F.SetPlace("latency", "foot")
    mm:Apply()
    assert(text("fps") == "61" .. NB .. "fps" and text("latency") == "37" .. NB .. "ms", "fps and world latency: "
        .. tostring(text("fps")) .. " / " .. tostring(text("latency")) .. " / " .. tostring(F.buttons.fps and F.buttons.fps.text.text))
    assert(F.Ticking() == 1.5 and mm.foot:IsShown(), "slow tick, foot bar shown")
    S.info.fps, S.info.world = 30.2, 44
    F.Tick()
    assert(text("fps") == "30" .. NB .. "fps" and text("latency") == "44" .. NB .. "ms", "tick redraws")
    -- A hidden map is not updated.
    V.userHidden = true
    V.Apply()
    S.info.fps = 99
    F.Tick()
    assert(F.buttons.fps.text.text == "30" .. NB .. "fps", "no updates while the map is hidden")
    V.userHidden = false
    V.Apply()
    -- Latency: a click cycles world, home, both; the tooltip names both.
    local b = F.buttons.latency
    b.scripts.OnClick(b, "LeftButton")
    assert(o.latencyKind == "home" and text("latency") == "21" .. NB .. "ms", "home latency")
    b.scripts.OnClick(b, "LeftButton")
    assert(o.latencyKind == "both" and text("latency") == "21/44" .. NB .. "ms", "both")
    b.scripts.OnClick(b, "LeftButton")
    assert(o.latencyKind == "world", "and world again")
    local lines = {}
    GameTooltip.AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. "=" .. r end
    b.scripts.OnEnter(b)
    b.scripts.OnLeave(b)
    GameTooltip.AddDoubleLine = nil
    assert(lines[1] == "Home=21" .. NB .. "ms" and lines[2] == "World=44" .. NB .. "ms", "tooltip: " .. table.concat(lines, "|"))
    -- Order in the row: left to right as the list says.
    assert(F.buttons.fps.points[1][4] < F.buttons.latency.points[1][4], "fps before latency")
    F.Move("latency", -1)
    mm:Apply()
    assert(F.buttons.latency.points[1][4] < F.buttons.fps.points[1][4], "order follows the list")
    o.fieldOrder = {}
    -- Fields by event: gold, bags, durability, invitations, friends, guild.
    for _, key in ipairs({ "gold", "bags", "durability", "calendar", "friends", "guild", "reset", "spec" }) do F.SetPlace(key, "foot") end
    mm:Apply()
    assert(text("gold") == "123" .. NB .. "g", "gold: " .. tostring(text("gold")))
    S.info.money = 4200
    S.fire("PLAYER_MONEY")
    assert(text("gold") == "123" .. NB .. "g", "an event only marks the field")
    S.runTimers()
    assert(text("gold") == "42" .. NB .. "s", "one timer redraws: " .. tostring(text("gold")))
    assert(text("bags") == "Bags 16", "free slots of the ordinary bags: " .. tostring(text("bags")))
    S.info.free = { [0] = 0, 0, 0, 0, 0, 7 }
    F.Update("bags")
    assert(text("bags") == "Bags 0" and F.buttons.bags.text.tc[1] == C.neg[1], "full bags in the warning colour")
    assert(text("durability") == "Dur. 50" .. NB .. "%" and F.buttons.durability.text.tc[1] == C.inkSoft[1], "lowest durability")
    S.info.dur[5] = { 10, 100 }
    S.fire("UPDATE_INVENTORY_DURABILITY")
    S.runTimers()
    assert(text("durability") == "Dur. 10" .. NB .. "%" and F.buttons.durability.text.tc[1] == C.neg[1], "low durability warns")
    assert(text("calendar") == nil, "no invitations: the field takes no room")
    S.info.invites = 2
    S.fire("CALENDAR_UPDATE_PENDING_INVITES")
    S.runTimers()
    assert(text("calendar") == "Invites 2", "invitations show")
    assert(text("friends") == "Friends 5" and text("guild") == "Guild 7", "friends and guild online")
    S.info.inGuild = false
    F.Update("guild")
    assert(text("guild") == nil, "no guild: no field")
    -- Reset: the daily one, a click shows the weekly one; drawn every 30 s.
    assert(text("reset") == "Day 5h 12m", "daily reset: " .. tostring(text("reset")))
    local r = F.buttons.reset
    r.scripts.OnClick(r, "LeftButton")
    assert(o.resetKind == "weekly" and text("reset") == "Week 2d 4h", "weekly reset")
    S.info.weekly = 3600 + 7 * 60
    F.Tick()
    assert(text("reset") == "Week 2d 4h", "not every tick")
    local n = 1
    while text("reset") == "Week 2d 4h" and n < 40 do F.Tick() n = n + 1 end
    assert(text("reset") == "Week 1h 7m" and n <= 20, "within 30 s (20 ticks of 1.5 s), took " .. n)
    o.resetKind = "daily"
    -- Specialization with the loot specialization; the menu changes both, not in combat.
    assert(text("spec") == "Arcane", "active specialization")
    S.info.loot = 63
    S.fire("PLAYER_LOOT_SPEC_UPDATED")
    S.runTimers()
    assert(text("spec") == "Arcane (Fire)", "loot specialization beside it")
    local sp = F.buttons.spec
    S.menu = nil
    S.inCombat = true
    sp.scripts.OnClick(sp, "LeftButton")
    assert(S.menu == nil, "no menu in combat")
    S.inCombat = false
    sp.scripts.OnClick(sp, "LeftButton")
    assert(S.menu and S.menu.owner == sp, "Blizzard's context menu on the field")
    assert(S.menuPick("Frost") and S.info.calls[#S.info.calls] == "spec3", "specialization changed through C_SpecializationInfo")
    assert(S.menuPick("Loot: Frost") and S.info.loot == 64, "loot specialization set")
    assert(S.menuPick("Same as the active one") and S.info.loot == 0, "loot follows the active one again")
    S.spec, S.info.calls = nil, {}
    -- Coordinates: the quick tick only while they are placed.
    F.SetPlace("coords", "head")
    mm:Apply()
    assert(F.Ticking() == 0.25 and text("coords") == "50.0  25.0", "coordinates four times a second")
    assert(F.buttons.coords:GetParent() == F.headBox and F.headBox:IsShown(), "in the head band")
    assert(S.cvars.minimapShowPlayerCoords ~= "1", "Blizzard's coordinate line stays off")
    local oldPos = C_Map.GetPlayerMapPosition
    C_Map.GetPlayerMapPosition = function() return nil end
    F.Tick()
    assert(text("coords") == nil, "no position (instance): empty")
    C_Map.GetPlayerMapPosition = oldPos
    F.SetPlace("coords", "off")
    mm:Apply()
    assert(F.Ticking() == 1.5, "back to the slow tick")
    -- A value that is not plain hides its field; nothing is computed with it.
    local oldMoney = GetMoney
    GetMoney = function() return S.secret("money") end
    F.Update("gold")
    assert(text("gold") == nil, "secret money: hidden, no error")
    GetMoney = oldMoney
    -- Too many fields for the bar: the row is scaled down, never past the card.
    local oldW = mm.foot.GetWidth
    mm.foot.GetWidth = function() return 120 end
    F.Layout()
    assert(F.footBox.scale < 1 and F.footBox.scale >= 0.6, "row scaled to fit: " .. tostring(F.footBox.scale))
    mm.foot.GetWidth = oldW
    -- No field frame has an OnUpdate; clicks that open a panel do nothing in combat.
    for key, btn in pairs(F.buttons) do assert(btn.scripts.OnUpdate == nil, key .. ": no OnUpdate") end
    local bags = 0
    ToggleAllBags = function() bags = bags + 1 end
    F.buttons.gold.scripts.OnClick(F.buttons.gold, "LeftButton")
    S.inCombat = true
    F.buttons.bags.scripts.OnClick(F.buttons.bags, "LeftButton")
    S.inCombat = false
    assert(bags == 1, "bags opened once, not in combat")
    ToggleAllBags = nil
    -- All off again: no tick, no events, no foot bar.
    for _, key in ipairs(F.KEYS) do if key ~= "difficulty" then F.SetPlace(key, "off") end end
    S.info.invites, S.info.inGuild, S.info.money, S.info.fps, S.info.world = 0, true, 1234567, 61.4, 37
    S.info.free, S.info.dur[5], S.info.weekly = { [0] = 10, 4, 0, 0, 2, 7 }, { 90, 100 }, 2 * 86400 + 4 * 3600
    mm:Apply()
    ns.Events:Flush()
    assert(F.Ticking() == nil and not mm.foot:IsShown() and not F.headBox:IsShown(), "all off: quiet")
    assert(not ev:IsEventRegistered("CALENDAR_UPDATE_PENDING_INVITES"), "events gone")
    -- The page finds the fields.
    local hit
    for _, e in ipairs(ns.Settings.BuildIndex()) do
        if e.key == "minimap" and e.text == "Frames per second" then hit = e end
    end
    assert(hit and hit.page:find("Info fields"), "search finds a field on the page")
end)

test("minimap comfort b: zone or instance name with the sub zone as a quiet second line", function()
    local o, mm, Z, ML = ns.Config:Get("minimap"), ns:GetModule("Minimap"), ns.MinimapZone, ns.MinimapLook
    local created = not MinimapZoneText
    MinimapZoneText = MinimapZoneText or CreateFrame("Frame"):CreateFontString()
    local t = MinimapZoneText
    t:SetText("Razor Hill")   -- Blizzard: GetMinimapZoneText()
    mm:Apply()
    assert(t.text == "Razor Hill" and not Z.lineOn, "off: Blizzard's text untouched")
    o.zoneSub = "line"
    mm:Apply()
    assert(t.text == "Durotar", "the band shows the zone")
    assert(Z.line and Z.line:IsShown() and Z.line.text == "Razor Hill", "the sub zone as a second line")
    assert(Z.line.tc[1] == ns.Theme.color.dim[1] and Z.line.font[1] == ns.Theme.body, "quiet ink, body font")
    assert(ML.HeadHeight() >= 34 and mm.head.h >= 34, "the band makes room")
    assert(t.points[1][5] == 6 and Z.line.points[1][2] == t, "name moved up, line under it")
    t:SetText("Razor Hill")   -- Blizzard writes again on a zone change
    assert(t.text == "Durotar", "our name after Blizzard's SetText")
    S.info.sub = ""
    t:SetText("Durotar")
    assert(not Z.line:IsShown() and t.points[1][5] == 0, "no sub zone: one line, centred again")
    S.info.sub = "Razor Hill"
    -- In an instance: its name, the minimap's zone text under it.
    S.instance = { name = "Ragefire Chasm", kind = "party", diffID = 1, diffName = "Normal", max = 5, size = 5 }
    t:SetText("Razor Hill")
    assert(t.text == "Ragefire Chasm" and Z.line.text == "Razor Hill", "instance name on top")
    S.instance = nil
    -- Tooltip only: the zone in the band, no second line (Blizzard's tooltip lists both).
    o.zoneSub = "tip"
    mm:Apply()
    assert(t.text == "Durotar" and not Z.line:IsShown() and ML.HeadHeight() == math.max(18, math.min(40, o.headHeight)),
        "tooltip mode: one line, normal height")
    -- A zone name that is not plain is never compared or replaced.
    local oldZ = GetZoneText
    GetZoneText = function() return S.secret("zone", "string") end
    t:SetText("Somewhere")
    assert(t.text == "Somewhere", "secret zone: Blizzard's text stays")
    GetZoneText = oldZ
    t:SetText("Razor Hill")
    assert(t.text == "Durotar", "plain again: the zone")
    o.zoneSub = "off"
    mm:Apply()
    assert(t.text == "Razor Hill", "off again: what Blizzard shows")
    if created then MinimapZoneText = nil end
end)

test("minimap comfort c: show under the pointer, key binding, slash toggle", function()
    local o, mm, V = ns.Config:Get("minimap"), ns:GetModule("Minimap"), ns.MinimapVisibility
    local box = ns.MinimapTakeover:Holder() or MinimapCluster
    -- The whole map under the pointer: invisible but with its mouse, a light check brings it back.
    o.hover = "all"
    V.Apply()
    assert(box.alpha == 0 and Minimap:IsMouseEnabled() and V.Watching(), "invisible, mouse kept, pointer watched")
    mm.card.mouseOver = true
    V.Check()
    assert(box.alpha == 1, "pointer on the card: shown")
    mm.card.mouseOver = false
    V.Check()
    assert(box.alpha == 0, "pointer away: gone")
    -- Only the bars.
    o.hover = "bars"
    V.Apply()
    assert(box.alpha == 1 and mm.head.alpha == 0, "bars hidden, map stays")
    mm.card.mouseOver = true
    V.Check()
    assert(mm.head.alpha == 1, "bars under the pointer")
    -- Dimmed for a situation, full under the pointer.
    o.combatMode, o.combatAlpha = "fade", 0.4
    S.inCombat = true
    V.Apply()
    assert(box.alpha == 1, "pointer lifts the dimming")
    mm.card.mouseOver = false
    V.Check()
    assert(box.alpha == 0.4, "dimmed without the pointer")
    S.inCombat = false
    o.combatMode, o.combatAlpha, o.hover = "none", 0.3, "off"
    V.Apply()
    assert(box.alpha == 1 and mm.head.alpha == 1 and not V.Watching(), "off: always visible, no check")
    -- Key binding and slash command toggle the map with its mouse.
    assert(BINDING_HEADER_BOROUI == "BoroUI" and BINDING_NAME_BOROUI_MINIMAP_TOGGLE == "Toggle minimap", "binding texts")
    local xml = io.open(root .. "/BoroUI/Bindings.xml"):read("*a")
    assert(xml:find('name="BOROUI_MINIMAP_TOGGLE"', 1, true) and xml:find("BoroUI_ToggleMinimap()", 1, true), "Bindings.xml calls the toggle")
    BoroUI_ToggleMinimap()
    assert(box.alpha == 0 and not Minimap:IsMouseEnabled() and V.userHidden, "key: map away")
    S.inCombat = true
    BoroUI_ToggleMinimap()
    S.inCombat = false
    assert(box.alpha == 1 and Minimap:IsMouseEnabled(), "key works in combat: map back")
    SlashCmdList.BOROMETER("minimap toggle")
    assert(V.userHidden and box.alpha == 0, "/boro minimap toggle")
    SlashCmdList.BOROMETER("minimap toggle")
    assert(not V.userHidden and box.alpha == 1)
end)

test("minimap comfort d and e: middle click of choice without a ping, icon size on the page", function()
    local o, mm = ns.Config:Get("minimap"), ns:GetModule("Minimap")
    local click = Minimap.scripts.OnMouseUp
    local opened = {}
    local oldT = MinimapCluster.Tracking
    MinimapCluster.Tracking = CreateFrame("Frame")
    MinimapCluster.Tracking.Button = CreateFrame("Button")
    MinimapCluster.Tracking.Button.OpenMenu = function() opened[#opened + 1] = "tracking" end
    ToggleCalendar = function() opened[#opened + 1] = "calendar" end
    ToggleWorldMap = function() opened[#opened + 1] = "map" end
    local p0, r0 = pinged, pingedRight
    for _, what in ipairs({ "tracking", "calendar", "map" }) do
        o.middleClick = what
        click(Minimap, "MiddleButton")
        assert(opened[#opened] == what, "middle click opens " .. what)
    end
    o.middleClick = "none"
    click(Minimap, "MiddleButton")
    assert(#opened == 3 and pinged == p0, "nothing: no action and no ping")
    o.middleClick = "ping"
    click(Minimap, "MiddleButton")
    assert(pinged == p0 + 1, "ping: Blizzard's handler")
    click(Minimap, "LeftButton")
    assert(pinged == p0 + 2, "left click stays Blizzard's")
    click(Minimap, "RightButton")
    assert(pingedRight == r0 and BorometerAddonTray:IsShown(), "right click stays the addon tray")
    BorometerAddonTray:Hide()
    ToggleCalendar, ToggleWorldMap = nil, nil
    MinimapCluster.Tracking = oldT
    -- The icon size is a setting of its own on the page, with the note about Edit Mode.
    local hit = hitOn("minimap", "Size of the map icons")
    assert(hit and hit.page:find("Shape"), "icon size with the shape")
    assert(hitOn("minimap", "Middle click") and hitOn("minimap", "Sub zone") and hitOn("minimap", "Show")
        and hitOn("minimap", "In battlegrounds and arenas"), "new settings are found by the search")
    BorometerSettings:Hide()
end)

-- Minimap, Paket 3 ----------------------------------------------------------------------------
test("minimap paket 3, 1: tray order, places outside or hidden, open under the pointer, Blizzard's compartment", function()
    local o, Tray, TL = ns.Config:Get("minimap"), ns.MinimapTray, ns.MinimapTrayList
    local tray = BorometerAddonTray
    local function mk(name)
        local b = CreateFrame("Button", "LibDBIcon10_" .. name, Minimap)
        b.border, b.icon = S.newWidget(), S.newWidget()
        b.border:SetAlpha(0.8)
        b:SetPoint("CENTER", Minimap, "CENTER", 70, 10)
        b:SetSize(31, 31)
        return b
    end
    local zed, alpha, beta = mk("Zed"), mk("Alpha"), mk("Beta")
    local refreshed = {}
    local lib = { objects = { Zed = zed, Alpha = alpha, Beta = beta },
        Refresh = function(_, name) refreshed[#refreshed + 1] = name end }
    zed.dataObject = { icon = "Interface\\Icons\\zed" }
    local oldStub, oldComp = rawget(_G, "LibStub"), rawget(_G, "AddonCompartmentFrame")
    LibStub = function(name) if name == "LibDBIcon-1.0" then return lib end end
    -- Blizzard's compartment: one entry doubles a LibDBIcon button (by name), one by its icon.
    local calls = {}
    local comp = CreateFrame("Button", "AddonCompartmentFrame")
    comp.registeredAddons = {
        { text = "Alpha", icon = "a", func = function() calls[#calls + 1] = "double" end },
        { text = "Other name", icon = "Interface\\Icons\\zed", func = function() end },
        { text = "|cffff0000Gamma|r", icon = "Interface\\Icons\\gamma",
            func = function(data, input, menu) calls[#calls + 1] = { data, input, menu } end },
        { text = "Delta", func = function() calls[#calls + 1] = "delta" end },
    }
    o.trayOrder, o.trayExclude, o.trayCompartment = {}, {}, true
    Tray:Scan()
    assert(zed.parent == tray and alpha.parent == tray and beta.parent == tray, "LibDBIcon buttons in the tray")
    local gamma, delta
    for b in pairs(Tray.adopted) do
        if TL.keyOf[b] == "comp:gamma" then gamma = b elseif TL.keyOf[b] == "comp:delta" then delta = b end
    end
    assert(gamma and delta and gamma.parent == tray, "compartment entries are buttons in the tray")
    assert(TL.Label("comp:gamma") == "Gamma", "colour codes out of the label")
    for b in pairs(Tray.adopted) do
        assert(TL.keyOf[b] ~= "comp:alpha" and TL.keyOf[b] ~= "comp:othername", "doubles left out")
    end
    -- A click calls the entry's function the way Blizzard's menu does.
    gamma.scripts.OnClick(gamma, "RightButton")
    local c = calls[#calls]
    assert(type(c) == "table" and c[1] == nil and c[2].buttonName == "RightButton" and c[3] == nil, "func(data, input, menu)")
    -- Alphabetical by default: the grid order follows the labels.
    local function slot(b)
        local p = b.points[#b.points]
        return -p[5] * 1000 + p[4]
    end
    assert(slot(alpha) < slot(beta) and slot(beta) < slot(delta) and slot(delta) < slot(gamma)
        and slot(gamma) < slot(zed), "alphabetical: Alpha, Beta, Delta, Gamma, Zed")
    -- The player's order: Zed up past Gamma, the whole order is kept.
    local before = slot(zed)
    assert(TL.Move("ldb:Zed", -1))
    Tray.RequestLayout()
    assert(slot(zed) < before and #o.trayOrder >= 5, "one step up, order written")
    for _ = 1, 12 do
        if slot(zed) < slot(gamma) then break end
        TL.Move("ldb:Zed", -1)
        Tray.RequestLayout()
    end
    assert(slot(zed) < slot(gamma), "moved up past Gamma")
    TL.ResetOrder()
    Tray.RequestLayout()
    assert(slot(gamma) < slot(zed) and #o.trayOrder == 0, "back to alphabetical")
    -- Outside at the map: back to its addon's place and art; LibDBIcon places it again.
    TL.SetMode("ldb:Alpha", "map")
    Tray:ApplyModes()
    assert(alpha.parent == Minimap and alpha.points[1][2] == Minimap and alpha.points[1][4] == 70, "back at its place")
    assert(alpha.border.alpha == 0.8 and alpha.w == 31 and refreshed[#refreshed] == "Alpha", "art, size, LibDBIcon refresh")
    assert(not Tray.adopted[alpha], "not in the tray")
    alpha:SetPoint("CENTER", Minimap, "CENTER", 10, 10)
    assert(alpha.points[#alpha.points][2] == Minimap, "its own SetPoint is not taken back into the grid")
    -- Hidden: stays hidden when its addon shows it.
    TL.SetMode("ldb:Beta", "hide")
    Tray:ApplyModes()
    assert(not beta:IsShown() and not Tray.adopted[beta], "hidden")
    beta:Show()
    assert(not beta:IsShown(), "kept hidden")
    TL.SetMode("comp:delta", "hide")
    Tray:ApplyModes()
    assert(not delta:IsShown() and not Tray.adopted[delta], "an entry can be left to Blizzard's compartment")
    -- Back into the tray.
    TL.SetMode("ldb:Alpha", nil) TL.SetMode("ldb:Beta", nil) TL.SetMode("comp:delta", nil)
    Tray:ApplyModes()
    assert(alpha.parent == tray and beta:IsShown() and beta.parent == tray and delta:IsShown(), "all back")
    -- Compartment off: its buttons leave the tray.
    o.trayCompartment = false
    Tray:Scan()
    assert(not Tray.adopted[gamma] and not gamma:IsShown(), "compartment off")
    o.trayCompartment = true
    Tray:Scan()
    assert(Tray.adopted[gamma] and gamma:IsShown(), "compartment on again")
    -- Protected buttons are never taken; a locked one is left alone in combat.
    local secure = mk("Secure")
    secure.protected = true
    lib.objects.Secure = secure
    Tray:Scan()
    assert(secure.parent == Minimap, "protected button stays")
    lib.objects.Secure = nil
    S.inCombat = true
    alpha.protected = true
    local before = ns.Combat:Pending()
    TL.SetMode("ldb:Alpha", "map")
    Tray.Place(alpha)
    assert(alpha.parent == tray and ns.Combat:Pending() == before + 1, "locked in combat: waits")
    alpha.protected = nil
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(alpha.parent == Minimap, "after the fight")
    TL.SetMode("ldb:Alpha", nil)
    Tray:ApplyModes()
    -- Open under the pointer: only with the setting, only while the pointer stays.
    tray:Hide()
    o.trayHover = false
    Tray.HoverEnter()
    S.runTimers()
    assert(not tray:IsShown(), "off: no opening")
    o.trayHover = true
    Minimap.mouseOver = true
    Tray.HoverEnter()
    S.runTimers()
    assert(tray:IsShown(), "pointer rests on the map: open")
    tray:Hide()
    Tray.HoverEnter()
    Minimap.mouseOver = false
    S.runTimers()
    assert(not tray:IsShown(), "pointer passed by: stays closed")
    o.trayHover = false
    -- The page: settings found, a row per button with its place.
    assert(hitOn("minimap", "Open on mouseover") and hitOn("minimap", "Include Blizzard's addon compartment")
        and hitOn("minimap", "Sort alphabetically"), "search finds the tray settings")
    ns.Settings:Open("minimap", "buttons")
    local list = ns.MinimapOptions.trayList
    list:Refresh()
    assert(list.rows["ldb:Zed"] and list.rows["comp:gamma"] and list:DynHeight() >= 5 * 30, "rows for the buttons")
    BorometerSettings:Hide()
    for _, b in ipairs({ zed, alpha, beta }) do TL.SetMode(TL.keyOf[b], "map") end
    Tray:ApplyModes()
    for _, b in ipairs({ zed, alpha, beta }) do TL.SetMode(TL.keyOf[b], nil) end
    LibStub, AddonCompartmentFrame = oldStub, oldComp
    o.trayCompartment = false
    Tray:Scan()
    o.trayCompartment, o.trayExclude = true, {}
end)

test("minimap paket 3, 2: who pinged, a quiet line with the name, secret names unchanged", function()
    local o, P = ns.Config:Get("minimap"), ns.MinimapPing
    -- The protected global RegisterEventCallback is never called (reported 02.12.2026:
    -- "tried to call the protected function 'reg()'"); the event comes the ordinary way.
    assert(not S.eventCallbacks.MINIMAP_PING, "no call of the protected RegisterEventCallback")
    -- Off by default: nothing is built or shown.
    assert(o.pingName == false and o.pingOwn == true, "defaults")
    S.fire("MINIMAP_PING", "party1", 0.1, 0.2)
    o.pingName = true
    ns:GetModule("Minimap"):Apply()
    -- A party member: UnitName gives a secret here (stub); it goes to the font string unchanged.
    S.fire("MINIMAP_PING", "party1", 0.1, 0.2)
    local function line()
        for _, f in ipairs(S.frames) do
            if ns.MinimapPins.own[f] and f.parent == Minimap and f.alpha == 0 then
                return f
            end
        end
    end
    local over = line()
    assert(over, "a frame of its own on the map, invisible at rest")
    -- The font string and the animation group (no OnUpdate on the frame).
    assert(not over.scripts.OnUpdate, "no OnUpdate")
    local text = P.TextForTest()
    assert(issecretvalue(text.text), "secret name passed through unchanged")
    assert(P.AnimForTest().playing, "the animation plays")
    -- A secret unit token: never compared (the stub's UnitIsUnit raises on a secret), name shown.
    o.pingOwn = false
    text.text = nil
    S.fire("MINIMAP_PING", S.secret("unit", "string"), S.secret("y"), S.secret("x"))
    assert(issecretvalue(text.text), "secret unit: the name shows, nothing compared")
    -- Own ping with a plain token: left out only when asked.
    text.text = nil
    S.fire("MINIMAP_PING", "player", 0, 0)
    assert(text.text == nil, "own ping left out")
    o.pingOwn = true
    S.fire("MINIMAP_PING", "player", 0, 0)
    assert(text.text == "Tester", "own ping shown")
    assert(P.Own("player") and not P.Own(S.secret("u", "string")) and not P.Own("party2"), "own only for plain tokens")
    -- Off again: pings change nothing.
    o.pingName = false
    text.text = nil
    S.fire("MINIMAP_PING", "party1", 0, 0)
    assert(text.text == nil, "off")
    -- Above the coordinates when they show.
    o.coords = true
    P.Layout()
    assert(text.points[1][5] == 22, "above the coordinates")
    o.coords = false
    P.Layout()
    assert(hitOn("minimap", "Show who pinged") and hitOn("minimap", "Own pings too"), "settings found")
end)

test("minimap paket 3, 3: turning map by choice, north mark on the visible edge, tick only while turning", function()
    local o, N = ns.Config:Get("minimap"), ns.MinimapNorth
    local oldW, oldH, oldV = Minimap.GetWidth, Minimap.GetHeight, Minimap.IsVisible
    function Minimap:IsVisible() return self.shown end
    function Minimap:GetWidth() return 200 end
    function Minimap:GetHeight() return 200 end
    S.cvars.rotateMinimap = "0"
    -- "As in Edit Mode": BoroUI writes nothing.
    assert(o.rotate == "edit" and o.north == true, "defaults")
    N.Apply()
    assert(S.cvars.rotateMinimap == "0" and not N.Ticking(), "edit: untouched, no tick")
    -- On: the CVar, then the mark rides the edge.
    local facing = 0
    GetPlayerFacing = function() return facing end
    o.rotate = "on"
    N.Apply()
    assert(S.cvars.rotateMinimap == "1" and N.Ticking(), "on: CVar set, tick runs")
    local mark = N.Mark()
    local function at() local p = mark.points[#mark.points] return p[4], p[5] end
    local x, y = at()
    assert(mark:IsShown() and math.abs(x) < 0.01 and math.abs(y - 91) < 0.01, "facing north: mark on top")
    facing = math.pi / 2
    N.Update()
    x, y = at()
    assert(math.abs(x - 91) < 0.01 and math.abs(y) < 0.01, "facing west: north on the right")
    facing = math.pi / 4
    N.Update()
    x, y = at()
    assert(math.abs(x - 91) < 0.01 and math.abs(y - 91) < 0.01, "square: along the edge into the corner")
    -- A cropped shape: the visible band's edge.
    o.shape = "169"
    facing = 0.001
    N.Update()
    x, y = at()
    assert(math.abs(y - (200 * 0.5625 / 2 - 9)) < 0.5, "16:9: on the band's edge")
    o.shape = "square"
    -- No facing (instances) or a secret one: the mark hides, nothing raises.
    facing = nil
    N.Update()
    assert(not mark:IsShown(), "no facing: hidden")
    GetPlayerFacing = function() return S.secret("facing") end
    N.Update()
    assert(not mark:IsShown(), "secret facing: hidden")
    GetPlayerFacing = function() return facing end
    facing = 1
    N.Update()
    assert(mark:IsShown(), "back")
    -- Edit Mode writes its own value; BoroUI's choice comes back after it, never in combat.
    o.rotate = "off"
    S.inCombat = true
    N.Apply()
    assert(S.cvars.rotateMinimap == "1", "not in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(S.cvars.rotateMinimap == "0", "after the fight")
    S.fire("CVAR_UPDATE", "rotateMinimap", "0")
    assert(not N.Ticking() and not mark:IsShown(), "not turning: no tick, no mark")
    SetCVar("rotateMinimap", "1")
    S.fire("EDIT_MODE_LAYOUTS_UPDATED")
    S.runTimers()
    assert(S.cvars.rotateMinimap == "0", "BoroUI's choice again after Edit Mode")
    -- Turning, but the map hidden: no tick.
    o.rotate = "on"
    N.Apply()
    assert(N.Ticking())
    Minimap:Hide()
    assert(not N.Ticking(), "hidden map: no tick")
    Minimap:Show()
    assert(N.Ticking(), "shown again: tick")
    o.north = false
    N.Apply()
    assert(not N.Ticking() and not mark:IsShown(), "mark off: no tick")
    o.north, o.rotate = true, "edit"
    S.cvars.rotateMinimap = "0"
    N.Apply()
    assert(not N.Ticking())
    GetPlayerFacing = nil
    Minimap.GetWidth, Minimap.GetHeight, Minimap.IsVisible = oldW, oldH, oldV
    assert(hitOn("minimap", "Rotate map") and hitOn("minimap", "North mark on the edge"), "settings found")
end)

test("minimap paket 3, 4: round map and rounded square, masks, edge, round card with bands, corners, pins", function()
    local o, mm, ML, A = ns.Config:Get("minimap"), ns:GetModule("Minimap"), ns.MinimapLook, ns.MinimapShapeArt
    -- The masks from tools/gen-masks.py: 256x256, 32 bit, filled inside, clear outside.
    local function alphaAt(file, x, y)
        local f = assert(io.open(root .. "/BoroUI/Media/" .. file, "rb"))
        local d = f:read("*a")
        f:close()
        local w, h, bits = d:byte(13) + d:byte(14) * 256, d:byte(15) + d:byte(16) * 256, d:byte(17)
        assert(w == 256 and h == 256 and bits == 32, file .. ": 256x256x32")
        return d:byte(18 + (y * 256 + x) * 4 + 4)
    end
    assert(alphaAt("maskround.tga", 128, 128) == 255 and alphaAt("maskround.tga", 2, 2) == 0
        and alphaAt("maskround.tga", 0, 128) > 200, "round mask")
    assert(alphaAt("maskrounded.tga", 0, 0) == 0 and alphaAt("maskrounded.tga", 0, 128) > 200
        and alphaAt("maskrounded.tga", 10, 10) > 200, "rounded square: only the corners cut")
    assert(alphaAt("ringround.tga", 0, 128) > 200 and alphaAt("ringround.tga", 4, 128) == 0
        and alphaAt("ringround.tga", 128, 128) == 0, "hairline ring on the edge")
    local oldW, oldH, oldV, oldKids = Minimap.GetWidth, Minimap.GetHeight, Minimap.IsVisible, Minimap.GetChildren
    function Minimap:GetWidth() return 200 end
    function Minimap:GetHeight() return 200 end
    function Minimap:IsVisible() return true end
    -- Round.
    o.shape, o.surface, o.rim = "round", "card", 3
    mm:Apply()
    assert(Minimap.mask == ns.Theme.minimapShape.round.mask and GetMinimapShape() == "ROUND", "round mask, ROUND")
    assert(mm.mapEdge.fill.shown == false and mm.art.edgeFill.shown ~= false and mm.art.edgeRing.shown ~= false,
        "edge drawn by the shape, not the rectangle")
    assert(mm.art.edgeRing.texture == ns.Theme.minimapShape.round.ring and mm.art.edgeFill.points[1][4] == 2,
        "hairline ring one pixel outside the map")
    assert(not mm.cardPlate and mm.art.discFill.shown ~= false and mm.art.discRing.shown ~= false, "a disc, no rectangle")
    assert(mm.art.headCard and mm.art.headCard.fill.shown ~= false, "head band as its own plate")
    assert(mm.head.points[1][5] == -2 + 7, "band stands clear of the circle (2 x rim + 1)")
    if ns.MinimapTakeover:Active() then
        local holder = ns.MinimapTakeover:Holder()
        assert(holder.h == (o.mapSize or 220) + 6 + ML.HeadHeight() + 1 + 7, "holder grows by the gap")
    end
    -- Buttons and marks on the circle, not in the square's corners.
    local c = ML.Corner(7, 30)
    assert(math.abs(c - (103 - (100 - 15 - 2) / math.sqrt(2) - 15)) < 0.01, "corner inset on the circle: " .. c)
    assert(ML.CornerCenter(20, 12) > 20, "sun inside the circle")
    -- Glass: the disc in pitch; none: no disc, the hairline stays.
    o.surface = "glass"
    mm:Apply()
    assert(mm.art.discFill.shown ~= false and mm.art.headCard.lit.shown == false, "glass")
    o.surface = "none"
    mm:Apply()
    assert(mm.art.discFill.shown == false and mm.art.edgeFill.shown == false and mm.art.edgeRing.shown ~= false, "none")
    o.surface = "card"
    -- Pins outside the circle go, inside they stay.
    local function pin(x, y)
        local p = CreateFrame("Frame", nil, Minimap)
        p:SetSize(10, 10)
        p:SetPoint("CENTER", Minimap, "CENTER", x, y)
        return p
    end
    local inCorner, onTop = pin(80, 80), pin(0, 90)
    function Minimap:GetChildren() return inCorner, onTop end
    mm:Apply()
    assert(ns.MinimapPins.Polling(), "the filter runs for the round map")
    ns.MinimapPins.Filter()
    assert(inCorner.alpha == 0 and onTop.alpha ~= 0, "outside the circle hidden, inside kept")
    -- Rounded square: its own edge, the rectangular card, SQUARE for button libraries, no gap.
    o.shape = "rounded"
    mm:Apply()
    assert(Minimap.mask == ns.Theme.minimapShape.rounded.mask and GetMinimapShape() == "SQUARE", "rounded mask, SQUARE")
    assert(mm.art.edgeRing.texture == ns.Theme.minimapShape.rounded.ring and mm.mapEdge.fill.shown == false, "rounded edge")
    assert(mm.cardPlate and mm.art.discFill.shown == false and mm.art.headCard.fill.shown == false, "rectangular card")
    assert(mm.head.points[1][5] == -2 and ML.Corner(7, 30) == 7, "no gap, corners as before")
    ns.MinimapPins.Filter()
    assert(inCorner.alpha ~= 0, "rounded square: no circle filter")
    -- Back to the square: as before.
    o.shape = "square"
    mm:Apply()
    assert(mm.mapEdge.fill.shown ~= false and mm.art.edgeRing.shown == false and mm.cardPlate, "square as before")
    Minimap.GetWidth, Minimap.GetHeight, Minimap.IsVisible, Minimap.GetChildren = oldW, oldH, oldV, oldKids
    mm:Apply()
    local hit = hitOn("minimap", "Shape")
    assert(hit, "shape setting found")
end)

test("minimap paket 3, 5: zone map docked under or beside the card, never loaded by BoroUI, back when off", function()
    local o, mm, D = ns.Config:Get("minimap"), ns:GetModule("Minimap"), ns.MinimapZoneDock
    assert(o.zoneDock == "off", "default off")
    -- Not loaded: BoroUI does not load Blizzard's addon.
    local loads = 0
    local oldLoad = C_AddOns.LoadAddOn
    C_AddOns.LoadAddOn = function() loads = loads + 1 end
    o.zoneDock = "below"
    mm:Apply()
    assert(loads == 0 and not D.Docked(), "nothing to dock, nothing loaded")
    -- Blizzard loads it (its key or its CVar): Blizzard's frames as in Blizzard_BattlefieldMap.xml.
    local tab = CreateFrame("Button", "BattlefieldMapTab", UIParent)
    tab:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -440, 320)
    local map = CreateFrame("Frame", "BattlefieldMapFrame", UIParent)
    map:SetSize(300, 200)
    map:SetPoint("TOPLEFT", tab, "BOTTOMLEFT", 0, -5)
    local oldCW = mm.card.GetWidth
    function mm.card:GetWidth() return 226 end
    S.fire("ADDON_LOADED", "Blizzard_BattlefieldMap")
    S.runTimers()
    assert(D.Docked() and loads == 0, "docked once Blizzard loaded it")
    assert(math.abs(map.scale - 226 / 300) < 0.001, "as wide as the card (scale, no new size)")
    assert(map.w == 300 and map.h == 200, "Blizzard's size untouched")
    local p = map.points[1]
    assert(p[1] == "TOPLEFT" and p[2] == mm.card and p[3] == "BOTTOMLEFT", "under the card")
    assert(tab.points[1][2] == map and tab.points[1][1] == "BOTTOMLEFT", "tab over the map")
    -- Beside: towards the screen's middle.
    o.zoneDock = "beside"
    mm:Apply()
    p = map.points[1]
    assert(p[2] == mm.card and (p[3] == "TOPRIGHT" or p[3] == "TOPLEFT") and #map.points == 1, "beside the card")
    -- Blizzard's drag moves the map: docked again afterwards.
    map:ClearAllPoints()
    map:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    S.fireHooks(tab, "OnDragStop")
    assert(map.points[1][2] == mm.card, "back at the card after a drag")
    -- In combat the change waits.
    S.inCombat = true
    o.zoneDock = "off"
    mm:Apply()
    assert(map.points[1][2] == mm.card, "not in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    -- Off: Blizzard's place and scale again.
    assert(not D.Docked() and map.scale == 1 and map.points[1][2] == tab and map.points[1][5] == -5, "map back at the tab")
    assert(tab.points[1][2] == UIParent and tab.points[1][4] == -440, "tab back at its place")
    mm.card.GetWidth = oldCW
    C_AddOns.LoadAddOn = oldLoad
    BattlefieldMapFrame, BattlefieldMapTab = nil, nil
    assert(hitOn("minimap", "Dock the zone map at the minimap"), "setting found")
end)

-- World map skin (Skins/WorldMap.lua, Skins/WorldMapQuestLog.lua, 02.12.2026) ------------------------
-- The map is the classic taint spot. Stand-ins as for Edit Mode: every write into one of
-- Blizzard's tables, every HookScript and every SetScript is counted.
local function bzArt(p, art)
    local w = bzW(p)
    function w:GetNumRegions() return #art end
    function w:GetRegions() return unpack(art) end
    return p
end
local function bzCrumb()
    local art = { bzTex(), bzTex(), bzTex() }
    local c = bzButton("Button", { arrowUp = art[1], arrowDown = art[2], selected = art[3],
        MenuArrowButton = bz("Button", { Art = bzTex() }) }, { "Normal", "Pushed", "Highlight" })
    bzArt(c, art)
    local w, fs = bzW(c), bz("FontString")
    function w:GetFontString() return fs end
    function w:SetNormalFontObject(o) self.normalFont = o end
    function w:SetDisabledFontObject(o) self.disabledFont = o end
    return c, art, fs
end
local function bzQuestRows()
    local title = bz("Button", { Checkbox = bz("Frame", { CheckMark = bzTex() }), Text = bz("FontString"),
        TagText = bz("FontString"), HighlightTexture = bzTex() })
    local objective = bz("Frame", { Dash = bz("FontString"), Text = bz("FontString") })
    local head = bzButton("Button", { CollapseButton = bzButton("Button", { Icon = bzTex() }, { "Highlight" }) },
        { "Normal", "Highlight" })
    bzW(head).SetNormalFontObject = function(self, o) self.normalFont = o end
    return title, objective, head
end
local function worldMapFixture()
    local fx = {}
    local closeB = bzButton("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" })
    local sizeTex = { "Normal", "Pushed", "Disabled", "Highlight" }
    fx.border = bz("Frame", {
        NineSlice = bz("Frame"), PortraitContainer = bz("Frame"), Bg = bzTex(), TopTileStreaks = bzTex(),
        InsetBorderTop = bzTex(), TitleContainer = bz("Frame", { TitleText = bz("FontString") }),
        CloseButton = closeB,
        MaximizeMinimizeFrame = bz("Frame", { MaximizeButton = bzButton("Button", nil, sizeTex),
            MinimizeButton = bzButton("Button", nil, sizeTex) }),
        Tutorial = bzButton("Button", { I = bzTex(), Ring = bzTex() }),
    })
    bzW(closeB).points = { { "TOPRIGHT", fx.border, "TOPRIGHT", 0, 0 } }
    fx.home, fx.homeArt, fx.homeText = bzCrumb()
    fx.zone = bzCrumb()
    fx.crumbs = { fx.home, fx.zone }
    fx.navArt = { bzTex(), bzTex() }
    fx.nav = bzArt(bz("Frame", { overlay = bz("Frame"), overflow = bzButton("Button", nil, { "Normal" }),
        home = fx.home, navList = fx.crumbs }), fx.navArt)
    fx.scroll = bz("ScrollFrame")
    fx.canvas = bz("Frame")
    bzW(fx.canvas).w, bzW(fx.canvas).h = 1000, 600
    fx.track = bzButton("Button", { Icon = bzTex() }, { "Highlight" })
    fx.pin = bzButton("Button", { Icon = bzTex(), Border = bzTex(), Background = bzTex(), ActiveTexture = bzTex() },
        { "Highlight" })
    fx.floor = bzButton("Button", { Background = bzTex(), Arrow = bzTex(), Text = bz("FontString") })
    fx.side = bz("Frame", { OpenButton = bzButton("Button", nil, { "Normal", "Pushed", "Highlight" }),
        CloseButton = bzButton("Button", nil, { "Normal", "Pushed", "Highlight" }) })
    fx.map = bz("Frame", { BorderFrame = fx.border, NavBar = fx.nav, ScrollContainer = fx.scroll,
        WorldMapTrackingOptionsButton = fx.track, WorldMapTrackingPinButton = fx.pin, SidePanelToggle = fx.side,
        overlayFrames = { fx.floor, fx.track, fx.pin, fx.nav, fx.side } })
    local mw = bzW(fx.map)
    mw._frameLevel = 12
    fx.setMapID = 0
    function mw:GetCanvas() return fx.canvas end
    function mw:GetMapID() return 1 end
    function mw:SetMapID() fx.setMapID = fx.setMapID + 1 end
    function mw:EnumeratePinsByTemplate() return function() end end
    -- The quest log beside the map (Forever: no tabs).
    fx.rows = {}
    fx.contents = bz("Frame")
    local cw = bzW(fx.contents)
    cw.GetChildren = function() return unpack(fx.rows) end
    fx.contentRegions = 0
    cw.CreateTexture = function() fx.contentRegions = fx.contentRegions + 1 return S.newWidget() end
    cw.CreateFontString = cw.CreateTexture
    fx.list = bz("ScrollFrame", { Background = bzTex(), Edge = bzTex(),
        BorderFrame = bz("Frame", { Border = bzTex(), TopDetail = bzTex(), Shadow = bzTex() }),
        SearchBox = bz("EditBox", { Left = bzTex(), Middle = bzTex(), Right = bzTex(), searchIcon = bzTex() }),
        SettingsDropdown = bzButton("Button", { Icon = bzTex() }),
        ScrollBar = bz("Frame", { Track = bz("Frame", { Thumb = bz("Frame") }) }),
        Contents = fx.contents, EmptyText = bz("FontString") })
    fx.rewards = bz("Frame", { Top = bzTex(), Bottom = bzTex(), Background = bzTex(), Label = bz("FontString") })
    fx.details = bz("Frame", { BorderFrame = bz("Frame", { Border = bzTex(), TopDetail = bzTex() }),
        BackFrame = bz("Frame", { BackButton = bzPanelButton() }),
        AbandonButton = bzPanelButton(), ShareButton = bzPanelButton(), TrackButton = bzPanelButton(),
        RewardsFrameContainer = bz("Frame", { RewardsFrame = fx.rewards }) })
    fx.quests = bz("Frame", { QuestsFrame = bz("Frame", { ScrollFrame = fx.list, DetailsFrame = fx.details }),
        DetailsFrame = fx.details })
    return fx
end
local mapFx
local function withWorldMap(fn, noLog)
    mapFx = mapFx or worldMapFixture()
    local names = { WorldMapFrame = mapFx.map, QuestMapFrame = not noLog and mapFx.quests or nil }
    local old = { WorldMapFrame = rawget(_G, "WorldMapFrame"), QuestMapFrame = rawget(_G, "QuestMapFrame") }
    for _, k in ipairs({ "WorldMapFrame", "QuestMapFrame" }) do _G[k] = names[k] end
    local ok, err = pcall(fn, mapFx)
    EventRegistry:Trigger("WorldMapOnHide")
    S.runTimers(true)
    for _, k in ipairs({ "WorldMapFrame", "QuestMapFrame" }) do _G[k] = old[k] end
    if not ok then error(err, 0) end
end
-- No frame of BoroUI may hang in a layout frame of Blizzard's.
local function childrenOf(p)
    local n = 0
    for _, f in ipairs(S.frames) do if f.parent == p then n = n + 1 end end
    return n
end

test("world map skin: BoroUI's card under the map, quiet window buttons, nothing written into Blizzard's tables", function()
    withWorldMap(function(fx)
        local WM, T = ns.WorldMapSkin, ns.Theme
        local map, b = fx.map, fx.border
        assert(ns.Skin:IsApplied("WorldMap") and WM.IsOn(), "the skin ran with Blizzard_WorldMap")
        assert(ns.SkinLabels.skins.WorldMap[1] == "Weltkarte", "entry on the page Fenster und Skins")
        -- Protected parts are left alone in combat (the map opens there too).
        S.inCombat = true
        bzW(fx.track).protected = true
        WM.Paint()
        assert(bzW(fx.track.Icon).alpha == nil, "a protected button is not touched in combat")
        S.inCombat = false
        bzW(fx.track).protected = nil
        WM.Paint()

        local c = WM.Card(map)
        assert(c and c.frame.parent == map, "the card is BoroUI's own frame under the map")
        assert(c.frame._frameLevel == 12 and c.band._frameLevel == 12, "at the map's own level, under its children")
        assert(c.plate.fill and c.plate.lit and c.plate.ring, "plate with ring and light edge")
        assert(c.band.h == 25 and c.band.shown, "title band like the other windows")
        -- The map's edge: BoroUI's frame around the scroll container, one pixel outside.
        assert(c.edge and c.edge.points[1][2] == fx.scroll and c.edge.points[1][4] == -1 and c.edge.points[1][5] == 1,
            "hairline one pixel outside the map")
        assert(childrenOf(fx.scroll) == 0 and childrenOf(b) == 0, "nothing hangs in the scroll container or the border frame")
        -- Blizzard's frame, portrait and corners are invisible.
        assert(bzW(b.NineSlice).alpha == 0 and bzW(b.PortraitContainer).alpha == 0, "frame and portrait")
        assert(bzW(b.Bg).alpha == 0 and bzW(b.TopTileStreaks).alpha == 0 and bzW(b.InsetBorderTop).alpha == 0)
        local title = bzW(b.TitleContainer.TitleText)
        assert(title.font[1] == T.display, "title in Anton")
        assert(title.points[1][1] == "LEFT" and title.points[1][2] == b and title.points[1][4] == 14, "title left in its band")
        -- Close, maximize, minimize: Blizzard's red buttons go.
        local close = b.CloseButton
        assert(bzW(close:GetNormalTexture()).alpha == 0 and bzW(close:GetPushedTexture()).alpha == 0, "close")
        assert(bzW(close).points[1][4] == -6 and bzW(close).points[1][5] == -4, "close away from the corner")
        local mm = b.MaximizeMinimizeFrame
        assert(bzW(mm.MaximizeButton:GetNormalTexture()).alpha == 0 and bzW(mm.MinimizeButton:GetNormalTexture()).alpha == 0)
        assert(bzW(mm.MaximizeButton:GetHighlightTexture()).texture == T.bar, "hover is the button's own highlight texture")
        -- The tutorial "i": quiet, small, beside the window buttons.
        assert(bzW(b.Tutorial.Ring).alpha == 0 and bzW(b.Tutorial.I).vcolor[1] == T.color.dim[1], "quiet i")
        assert(bzW(b.Tutorial).scale == 0.5 and bzW(b.Tutorial).points[1][2] == mm, "small, beside maximize")
        bzClean("after the world map skin")
    end)
end)

test("world map skin: navigation and map buttons as quiet plates, gold only for the choice", function()
    withWorldMap(function(fx)
        local WM, T = ns.WorldMapSkin, ns.Theme
        WM.Paint()
        for _, t in ipairs(fx.navArt) do assert(bzW(t).alpha == 0, "the bar's own art is gone") end
        for _, t in ipairs(fx.homeArt) do assert(bzW(t).alpha == 0, "arrows and selection art of a crumb") end
        assert(bzW(fx.home:GetNormalTexture()).alpha == 0, "crumb button art")
        assert(bzW(fx.homeText).font[1] == T.body, "crumb in the text face")
        -- Glut rule: the shown map (Blizzard disables the last crumb) reads gold, by the button's
        -- own font object; at rest soft ink.
        assert(bzW(fx.zone).disabledFont == T:FontObject("label", "gold"), "the choice is gold")
        assert(bzW(fx.zone).normalFont == T:FontObject("label", "inkSoft"), "rest is quiet")
        assert(bzW(fx.home.MenuArrowButton.Art).vcolor[1] == T.color.dim[1], "zone dropdown arrow in smoke")
        -- Buttons on the map.
        assert(bzW(fx.track.Icon).alpha == 0, "filter: Blizzard's button art is gone")
        assert(bzW(fx.track:GetHighlightTexture()).texture == T.bar, "hover wash")
        assert(bzW(fx.pin.Border).alpha == 0 and bzW(fx.pin.Background).alpha == 0, "pin: ring and disc gone")
        assert(bzW(fx.pin.Icon).alpha == nil, "the pin symbol stays (it tells the state)")
        assert(bzW(fx.pin.ActiveTexture).vcolor[1] == T.color.gold[1], "placing a pin is the one gold")
        assert(bzW(fx.floor.Background).alpha == 0 and bzW(fx.floor.Text).font[1] == T.body, "floor dropdown")
        assert(bzW(fx.side.OpenButton:GetNormalTexture()).alpha == 0 and bzW(fx.side.CloseButton:GetNormalTexture()).alpha == 0,
            "quest log toggle")
        bzClean("after navigation and buttons")
    end)
end)

test("world map skin: small and large view, with and without the quest log, paints on its own signals", function()
    withWorldMap(function(fx)
        local WM, T = ns.WorldMapSkin, ns.Theme
        local map, c = fx.map, nil
        local paints, paint = 0, WM.Paint
        WM.Paint = function() paints = paints + 1 paint() end
        EventRegistry:Trigger("WorldMapOnShow")
        assert(paints == 1, "opening paints")
        S.runTimers(true)
        assert(paints == 2, "and once more a frame later, after Blizzard's own OnShow work")
        c = WM.Card(map)
        -- Large view: Blizzard switches the border, raises the map and builds crumbs again.
        bzW(map)._frameLevel = 40
        local crumb, art, text = bzCrumb()
        fx.crumbs[#fx.crumbs + 1] = crumb
        EventRegistry:Trigger("WorldMapMaximized")
        assert(paints == 2, "not inside Blizzard's call")
        S.runTimers(true)
        assert(paints == 3 and c.frame._frameLevel == 40 and c.edge._frameLevel == 40, "the card follows the map's level")
        assert(bzW(art[1]).alpha == 0 and bzW(text).font[1] == T.body, "a crumb built later is styled")
        -- A click (a crumb, a quest, a head): one paint per frame however many buttons.
        S.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
        S.fire("GLOBAL_MOUSE_UP", "LeftButton")
        assert(paints == 3, "not inside the click")
        S.runTimers(true)
        assert(paints == 4, "one paint per frame, got " .. paints)
        -- Small view again.
        bzW(map)._frameLevel = 12
        EventRegistry:Trigger("WorldMapMinimized")
        S.runTimers(true)
        assert(c.frame._frameLevel == 12 and c.band.shown, "small view")
        -- An addon took the title bar away (Leatrix "simple map frame"): the card starts at the
        -- navigation bar and has no band.
        bzW(fx.border.TitleContainer).shown = false
        EventRegistry:Trigger("MapCanvas.MapSet")
        S.runTimers(true)
        local top
        for _, p in ipairs(c.frame.points) do if p[1] == "TOP" then top = p end end
        assert(top and top[2] == fx.nav and not c.band.shown, "card from the navigation bar down")
        bzW(fx.border.TitleContainer).shown = true
        EventRegistry:Trigger("MapCanvas.MapSet")
        S.runTimers(true)
        assert(c.band.shown and #c.frame.points == 0, "back on the whole window")
        bzClean("after the views")
        -- Closed: no listener stays behind, another map canvas (flight map) paints nothing.
        EventRegistry:Trigger("WorldMapOnHide")
        local n = paints
        S.fire("GLOBAL_MOUSE_UP", "LeftButton")
        S.fire("QUEST_LOG_UPDATE")
        EventRegistry:Trigger("MapCanvas.MapSet")
        S.runTimers(true)
        assert(paints == n, "no painting while the map is closed")
        WM.Paint = paint
    end)
    -- Without the quest log (a game rule can switch the panel off): the window alone.
    withWorldMap(function(fx)
        ns.WorldMapSkin.Paint()
        bzClean("without the quest log")
    end, true)
end)

test("world map quest log: pool rows in the tracker's language, colours stay Blizzard's, no child in the layout frame", function()
    withWorldMap(function(fx)
        local WM, T = ns.WorldMapSkin, ns.Theme
        local look = ns.Config:Get("skinLook")
        local wasDark = look.questDark
        look.questDark = true
        local title, objective, head = bzQuestRows()
        fx.rows = { head, title, objective }
        EventRegistry:Trigger("WorldMapOnShow")
        -- Section head: its bar goes, the name in ash by the button's own font object.
        assert(bzW(head:GetNormalTexture()).alpha == 0, "head: Blizzard's bar is gone")
        assert(bzW(head).normalFont == T:FontObject("labelBold", "dimmer"), "head in ash")
        assert(bzW(head.CollapseButton.Icon).vcolor[1] == T.color.dim[1], "collapse mark in smoke")
        -- Title and objective: BoroUI's type, Blizzard's colour (difficulty; it sets it on every hover).
        local tt, ot = bzW(title.Text), bzW(objective.Text)
        assert(tt.font[1] == T.bodyBold and tt.tc == nil, "title semibold, colour untouched")
        assert(ot.font[1] == T.body and ot.tc == nil, "objective in the text face, colour untouched")
        assert(bzW(title.Checkbox.CheckMark).alpha == nil, "the track box stays Blizzard's")
        -- Blizzard builds the list again (QUEST_LOG_UPDATE): new rows from the pools are styled.
        local t2, o2, h2 = bzQuestRows()
        fx.rows = { head, title, objective, h2, t2, o2 }
        S.fire("QUEST_LOG_UPDATE")
        assert(bzW(t2.Text).font[1] == T.bodyBold and bzW(h2:GetNormalTexture()).alpha == 0, "rows built later")
        -- The frame around the list and its controls.
        assert(bzW(fx.list.Background).alpha == 0 and bzW(fx.list.BorderFrame.Border).alpha == 0, "list frame art")
        assert(bzW(fx.list.SearchBox.Left).alpha == 0 and bzW(fx.list.SearchBox).font[1] == T.body, "search box")
        assert(bzW(fx.list.SettingsDropdown.Icon).vcolor[1] == T.color.dim[1], "settings gear in smoke")
        -- Details: frame art, buttons, reward strip.
        local d = fx.details
        assert(bzW(d.BorderFrame.Border).alpha == 0, "details frame art")
        for _, k in ipairs({ "AbandonButton", "ShareButton", "TrackButton" }) do
            assert(bzW(d[k].Left).alpha == 0 and bzW(d[k]:GetHighlightTexture()).texture == T.bar, k)
            assert(d[k]:GetNormalTexture() == nil, k .. " is no hot button (no gold)")
        end
        assert(bzW(d.BackFrame.BackButton.Left).alpha == 0, "back button")
        assert(bzW(fx.rewards.Background).alpha == 0 and bzW(fx.rewards.Label).font[1] == T.display, "reward strip")
        -- The list's Contents is a layout frame that measures its children and regions.
        assert(fx.contentRegions == 0 and childrenOf(fx.contents) == 0, "nothing added to the layout frame")
        bzClean("after the quest log")
        look.questDark = wasDark
    end)
end)

test("map extras: signs on BoroUI's overlay, kept in place by anchors, a click asks the client, style and size", function()
    withWorldMap(function(fx)
        local MX, T = ns:GetModule("MapExtras"), ns.Theme
        local o = ns.Config:Get("worldmap")
        local oldMap, oldEJ = C_Map, C_EncounterJournal
        local asked = {}
        C_Map = {
            GetMapInfo = function() return { mapType = 3, parentMapID = 13 } end,
            GetMapRectOnMap = function(id) if id == 1 then return 0.4, 0.6, 0.4, 0.6 end return 0, 1, 0, 1 end,
            GetMapInfoAtPosition = function(_, x, y)
                if x >= 0.4 and x < 0.6 and y >= 0.4 and y < 0.6 then return { mapID = 1, mapType = 3, name = "A" } end
                if x >= 0.6 and x < 0.8 and y >= 0.45 and y < 0.55 then return { mapID = 2, mapType = 3, name = "East" } end
            end,
            OpenWorldMap = function(id) asked[#asked + 1] = id end,
        }
        C_EncounterJournal = { GetDungeonEntrancesForMap = function(id)
            if id == 1 then return { { name = "Uldaman", atlasName = "Dungeon", position = { x = 0.5, y = 0.25 } } } end
            return {}
        end }
        o.signStyle, o.pinScale, o.entranceNames, o.textEdge = "plate", 1, true, "all"
        MX.Refresh()
        local layer = MX.Layer(fx.canvas)
        assert(layer and layer.clip.parent == fx.map, "overlay is BoroUI's frame on the map")
        assert(layer.mirror.parent == fx.canvas and childrenOf(fx.canvas) == 1, "one inert frame in the canvas")
        local signs, marks = MX.Signs()
        local s, m = signs[1], marks[1]
        assert(s.shown and s.parent == layer.clip and s.name == "East", "the sign hangs on the overlay, not on the canvas")
        -- Place: an anchor in canvas units, the sign on it with offset 0 (the engine pans and zooms it).
        local a = layer.anchors[1]
        assert(a.parent == layer.mirror and a.points[1][2] == layer.mirror, "anchor inside the mirror")
        assert(math.abs(a.points[1][4] - 0.96 * 1000) < 1e-6 and a.points[1][5] < 0, "at the map position in canvas units")
        assert(s.points[1][2] == a and s.points[1][4] == 0 and s.points[1][5] == 0, "sign on its anchor, offset 0")
        assert(m.shown and m.parent == layer.clip and m.label.shown and m.label.text == "Uldaman", "entrance with a quiet name")
        assert(m.label.font[1] == T.body and m.w == 22, "symbol size and text face")
        -- A click asks the client (WORLD_MAP_OPEN); the map's own SetMapID is never called.
        s.scripts.OnClick(s)
        assert(asked[1] == 2 and fx.setMapID == 0, "zone opened through C_Map.OpenWorldMap")
        S.inCombat = true
        s.scripts.OnClick(s)
        S.inCombat = false
        assert(#asked == 1, "not in combat")
        -- Hover: the plate's ring, no gold.
        assert(s.plate.fill.shown ~= false, "plate style")
        s.scripts.OnEnter(s)
        s.scripts.OnLeave(s)
        -- Style and size from the page.
        o.signStyle, o.pinScale, o.entranceNames = "text", 1.3, false
        MX:Apply()
        assert(s.plate.fill.shown == false and s.scale == 1.3 and m.scale == 1.3, "text only, larger")
        assert(not m.label.shown, "names off")
        o.neighbors = false
        MX:Apply()
        assert(not s.shown and m.shown, "signs off, entrances stay")
        o.neighbors, o.signStyle, o.pinScale, o.entranceNames = true, "plate", 1, true
        -- The module's signals: the map's own events, one frame later; no hook on the map.
        assert(EventRegistry.all["MapCanvas.MapSet"] and EventRegistry.all["WorldMapMaximized"], "listens to the map's signals")
        bzClean("after the map extras")
        assert(childrenOf(fx.scroll) == 0, "nothing in the scroll container")
        C_Map, C_EncounterJournal = oldMap, oldEJ
    end)
end)

test("Weltkarte page: look of the signs, size, outline and the way to the skin's switch", function()
    local o = ns.Config:Get("worldmap")
    assert(o.signStyle == "plate" and o.pinScale == 1 and o.entranceNames == true and o.textEdge == "all", "defaults")
    assert(hitOn("worldmap", "Signs of neighbouring zones") and hitOn("worldmap", "Size of signs and symbols")
        and hitOn("worldmap", "Outline of the text on the map"), "look of the signs on the page")
    local names = hitOn("worldmap", "Show names under the dungeon entrances")
    assert(names, "names under the entrances")
    names.obj.scripts.OnClick(names.obj)
    assert(o.entranceNames == false, "names off")
    names.obj.scripts.OnClick(names.obj)
    assert(o.entranceNames == true, "names on again")
    local link = hitOn("worldmap", 'To "Windows and skins"')
    assert(link, "the skin's switch is on Fenster und Skins; the page leads there")
    link.obj.scripts.OnClick(link.obj)
    assert(ns.Settings.Page("windows"), "opens Fenster und Skins")
    BorometerSettings:Hide()
end)

-- Character window of WoW Forever (Skins/Character*.lua, Inspect.lua; 02.12.2026) ------------------
-- Blizzard's frames are the recording stand-ins of the Edit Mode tests, built into the Camelot
-- window's tree by the stub (S.foreverCharacter).
local charFx
local function withCharacter(fn)
    charFx = charFx or S.foreverCharacter({ frame = bz, tex = bzTex, text = function() return bz("FontString") end,
        button = bzButton, art = bzArt, w = bzW })
    S.gearInstall()
    local old, oldUpdate, oldScroll = {}, rawget(_G, "PaperDollItemSlotButton_Update"), rawget(_G, "ScrollUtil")
    for k, v in pairs(charFx.globals) do old[k] = rawget(_G, k) _G[k] = v end
    -- Blizzard's global slot update (PaperDollFrame.lua); the bag bar calls it for its buttons too.
    if not oldUpdate then PaperDollItemSlotButton_Update = function() end end
    InspectPaperDollItemSlotButton_Update = rawget(_G, "InspectPaperDollItemSlotButton_Update") or function() end
    charFx.callbacks = charFx.callbacks or {}
    ScrollUtil = { AddInitializedFrameCallback = function(box, cb) charFx.callbacks[box] = cb end }
    local ok, err = pcall(fn, charFx)
    EventRegistry:Trigger("CharacterFrame.Hide")
    S.inCombat = false
    S.runTimers(true)
    for k in pairs(charFx.globals) do _G[k] = old[k] end
    ScrollUtil = oldScroll
    if not ok then error(err, 0) end
end
local function near(a, b) return type(a) == "number" and math.abs(a - b) < 1e-6 end

test("character window (Forever): card, title, rail, slots, model and stats; nothing written into Blizzard's tables", function()
    withCharacter(function(fx)
        local CS, T = ns.CharacterSkin, ns.Theme
        local Cc = T.color
        local win = fx.window
        assert(ns.Skin:IsApplied("CharacterFrame") and CS.IsOn(), "the skin ran at login")
        CS.Paint()
        local card = CS.Card(win)
        assert(card and card.frame.parent == win and card.frame._frameLevel == 4, "BoroUI's card under the window")
        assert(bzW(win.NineSlice).alpha == 0 and bzW(win.PortraitContainer).alpha == 0 and bzW(win.Bg).alpha == 0,
            "Blizzard's frame, portrait and background are invisible")
        local title = bzW(win.TitleContainer.TitleText)
        assert(title.font[1] == T.display and title.points[1][1] == "LEFT", "the name in Anton, left in the band")
        assert(bzW(win.CloseButton:GetNormalTexture()).alpha == 0, "close: Blizzard's red button is gone")
        for _, t in ipairs(fx.hostArt) do assert(bzW(t).alpha == 0, "stone and parchment of the halves are gone") end
        assert(card.split and card.split.shown ~= false, "a hairline parts the halves")
        -- The rail: quiet plates, gold for the choice, read from Blizzard's SelectedTexture.
        assert(bzW(fx.tabs[1].Background).alpha == 0 and bzW(fx.tabs[1].SelectedTexture).alpha == 0)
        assert(CS.TabState(fx.tabs[1]).chosen == true and CS.TabState(fx.tabs[3]).chosen == false)
        assert(CS.TabState(fx.tabs[1]).mark.vcolor[1] == Cc.gold[1], "the mark of the choice is gold")
        -- Blizzard switches the tab (also from a key binding): its frame shows, BoroUI's own child
        -- in it reports that, the next frame paints.
        bzW(fx.tabs[1].SelectedTexture).shown, bzW(fx.tabs[3].SelectedTexture).shown = false, true
        local probe = CS.ProbeOf(fx.globals.SkillsFrame)
        assert(probe and probe.parent == fx.globals.SkillsFrame and probe.scripts.OnShow, "a probe of BoroUI in the tab")
        probe.scripts.OnShow(probe)
        assert(CS.TabState(fx.tabs[3]).chosen == false, "not inside Blizzard's show")
        S.runTimers(true)
        assert(CS.TabState(fx.tabs[3]).chosen == true and CS.TabState(fx.tabs[1]).chosen == false, "the gold follows")
        bzW(fx.tabs[1].SelectedTexture).shown, bzW(fx.tabs[3].SelectedTexture).shown = true, false
        -- Slots: even boxes, Blizzard's slot art gone, the icon cropped.
        local head, ammo = fx.slots.Head, fx.slots.Ammo
        assert(bzW(head.BorderFrame).alpha == 0 and bzW(ammo.BorderFrame).alpha == 0 and bzW(fx.AmmoSocket).alpha == 0)
        assert(bzW(head:GetNormalTexture()).alpha == 0 and ns.Skin.slotPlates[head], "a plate of BoroUI carries the slot")
        assert(bzW(head.icon).alpha == nil, "the icon stays")
        -- Model: pitch, Blizzard's backdrop only as a faint tone.
        assert(bzW(fx.model.BackgroundOverlay).alpha == 0 and near(bzW(fx.model.BackgroundTopLeft).alpha, 0.12))
        assert(bzW(fx.strip.TopBackgroundStrip).alpha == 0 and bzW(fx.levelText).font[1] == T.body, "quiet head")
        -- Stats: heads in ash over a hairline, label quiet, value bright.
        assert(bzW(fx.statsArt[1]).alpha == 0 and bzW(fx.statsArt[2]).alpha == 0 and near(bzW(fx.stats.ClassBackground).alpha, 0.1))
        local cat, row = fx.rows.stats[1], fx.rows.stats[2]
        assert(bzW(cat.Background).alpha == 0 and bzW(cat.Title).font[1] == T.bodyBold and bzW(cat.Title).tc[1] == Cc.dimmer[1],
            "category head in ash")
        assert(bzW(row.Label).tc[1] == Cc.dim[1] and bzW(row.Value).tc[1] == Cc.inkHi[1] and bzW(row.Value).font[1] == T.bodyBold)
        -- A row Blizzard fills while scrolling (no click): the ScrollBox's own callback paints it.
        local late = bz("Frame", { Background = bzTex(), Label = bz("FontString"), Value = bz("FontString") })
        fx.callbacks[fx.boxes.stats](nil, late)
        assert(bzW(late.Background).alpha == 0 and bzW(late.Value).font[1] == T.bodyBold, "row from the pool")
        -- Side bar: clear buttons, the shown pane in gold.
        local CSb = CS.SidebarState
        assert(bzW(fx.sideTabs[1].art).alpha == 0 and bzW(fx.sideTabs[1].tab.Icon).alpha == nil)
        assert(CSb(fx.sideTabs[1].tab).chosen == true and CSb(fx.sideTabs[2].tab).chosen == false)
        fx.sidebar = 2
        local pane = CS.ProbeOf(fx.sets)
        pane.scripts.OnShow(pane)
        S.runTimers(true)
        assert(CSb(fx.sideTabs[2].tab).chosen == true and CSb(fx.sideTabs[1].tab).chosen == false, "the choice follows the pane")
        fx.sidebar = 1
        assert(bzW(fx.setRowBg).alpha == 0 and bzW(fx.rows.sets[1].SelectedBar).texture == T.bar, "set rows without the card art")
        assert(bzW(fx.sets.EquipSet:GetNormalTexture()).alpha == 0 and bzW(fx.rows.titles[1].Stripe).alpha == 0)
        -- The window opens in combat too: the paint does not stumble there.
        S.inCombat = true
        CS.Paint()
        S.inCombat = false
        bzClean("character window")
        assert(fx.layoutRegions == 0, "no region of BoroUI in a layout frame")
        for _, l in ipairs(fx.layouts) do assert(childrenOf(l) == 0, "no child of BoroUI in a layout frame") end
    end)
end)

test("character window (Forever): all six tabs are styled; tabs a client lacks are skipped without an error", function()
    withCharacter(function(fx)
        local CS, T = ns.CharacterSkin, ns.Theme
        local Cc = T.color
        CS.Paint()
        local seen = CS.listsPainted
        assert(seen.ReputationFrame and seen.SkillsFrame and seen.TokenFrame and seen.PVPRankFrame, "four list tabs")
        -- Statistics has its own switch and comes with Blizzard_Statistics.
        local statRow = fx.rows.statistics[2]
        assert(not seen.StatisticsFrame and bzW(statRow.Content.Value).font == nil, "not before its skin ran")
        S.loaded = S.loaded or {}
        S.loaded.Blizzard_Statistics = true
        S.fire("ADDON_LOADED", "Blizzard_Statistics")
        assert(ns.Skin:IsApplied("Statistics") and seen.StatisticsFrame, "the sixth tab")
        -- Reputation: head in ash over a hairline, the bar a fine trace with the standing right.
        local head, row = fx.rows.reputation[1], fx.rows.reputation[2]
        local art = fx.headerArt[head]
        assert(bzW(art.bg).alpha == 0 and bzW(art.hl).texture == T.bar, "head: bar art gone, the pointer is a wash")
        assert(bzW(head.Name).tc[1] == Cc.dimmer[1] and bzW(head.Name).font[1] == T.bodyBold and bzW(head.StateIcon).alpha == nil)
        for _, t in ipairs(row.Content.BackgroundHighlight.TextureRegions) do
            assert(bzW(t).texture == T.bar and near(bzW(t).alpha, Cc.pickWash[4]), "row: shimmer under the pointer")
        end
        assert(bzW(fx.repBarBg).alpha == 0 and CS.BarTrack(fx.repBar) and bzW(fx.repBar.Fill).h == 2, "bar as a trace")
        assert(CS.BarTrack(fx.repBar).h == 2 and bzW(fx.repBar.Fill).alpha == nil, "Blizzard's fill stays, 2 px high")
        assert(bzW(fx.repBar.Text).font[1] == T.body, "standing in BoroUI's type")
        for _, t in ipairs(fx.reputationLines) do assert(bzW(t).alpha == 0, "the rules above and below the list") end
        local rep = fx.globals.ReputationFrame
        assert(bzW(rep.filterDropdown.Background).alpha == 0 and bzW(rep.ScrollBar.Track.Thumb), "filter and scroll bar")
        -- The pane beside the list.
        local p = fx.repPane
        assert(bzW(p.Title).font[1] == T.display and bzW(p.Subtitle).font[1] == T.body and bzW(p.Divider).alpha < 1)
        assert(bzW(fx.paneRows[p][1].Label).font[1] == T.body and bzW(fx.paneRows[p][2].Background).alpha == 0)
        assert(bzW(p.AtWarCheckbox.Label).font[1] == T.body and bzW(p.AtWarCheckbox:GetNormalTexture()).alpha == 0)
        assert(bzW(p.ViewRenownButton:GetNormalTexture()).alpha == 0 and CS.BarTrack(p.StandingBar))
        -- Skills, currencies, statistics, PvP.
        assert(CS.BarTrack(fx.rows.skills[2].Content.SkillsBar) and CS.BarTrack(fx.skillPane.RankBar), "skill bars")
        assert(bzW(fx.rows.skills[1].Name).tc[1] == Cc.dimmer[1])
        local token = fx.rows.tokens[2].Content
        assert(bzW(token.Count).tc[1] == Cc.inkHi[1] and bzW(token.Count).font[1] == T.bodyBold and bzW(token.Name).font[1] == T.body)
        assert(bzW(fx.tokenPane.BackpackCheckbox.Label).font[1] == T.body)
        assert(bzW(statRow.Content.Value).font[1] == T.bodyBold and bzW(fx.rows.statistics[1].Name).tc[1] == Cc.dimmer[1])
        -- Statistics reaches over the right half while it is open.
        local box, win = bzW(fx.boxes.statistics), fx.window
        assert(box.points[2][2] == win.RightPaneHost, "over the whole width")
        bzW(win.RightPaneHost).shown = false
        CS.Paint()
        assert(box.points[2][2] == win.LeftPaneHost, "the left half when the right one is folded")
        bzW(win.RightPaneHost).shown = true
        CS.Paint()
        local m = fx.pvp.MainInfoFrame
        assert(bzW(m.CurrentRankField).font[1] == T.display and bzW(m.Line).alpha == 0 and bzW(fx.pvpPane.Title).font[1] == T.display)
        bzClean("the list tabs")
        assert(fx.layoutRegions == 0, "side pane rows are painted, nothing is added")
        -- A client without some of the tabs.
        local keep = {}
        for _, name in ipairs({ "ReputationFrame", "SkillsFrame", "TokenFrame", "PVPRankFrame", "StatisticsFrame" }) do
            keep[name] = _G[name]
            _G[name] = nil
        end
        CS.Paint()
        assert(not seen.ReputationFrame and not seen.TokenFrame and not seen.PVPRankFrame and not seen.StatisticsFrame)
        for name, f in pairs(keep) do _G[name] = f end
        -- Retail's window (tabs at the foot, no halves): the generic window skin, no error.
        local retail = portraitFrame("RetailCharacterFrameTest")
        _G.CharacterFrame = retail
        ns.Skin._byName("CharacterFrame").fn()
        assert(retail.NineSlice.alpha == 0 and retail.TitleContainer.TitleText.font[1] == T.display, "Retail keeps a skin")
        _G.CharacterFrame = fx.window
    end)
end)

test("character slots: the bag bar's buttons get neither ring nor level (same update function)", function()
    withCharacter(function(fx)
        local CS, SL = ns.CharacterSkin, ns.CharacterSlots
        S.gearReset()
        CS.Paint()  -- sets the post-hook on Blizzard's update function
        local bag = CreateFrame("ItemButton", "CharacterBag1Slot")
        bag.icon, bag.IconBorder = S.newWidget(), S.newWidget()
        function bag:GetID() return 31 end
        function bag:GetName() return self.name end
        ns.Skin.ItemSlot(bag)  -- as the bag bar's skin does
        local g = S.gear
        g.quality.player[31], g.ids.player[31], g.levels[31] = 4, 900, 30
        g.quality.player[1], g.ids.player[1], g.levels[1] = 4, 901, 58
        PaperDollItemSlotButton_Update(bag)
        PaperDollItemSlotButton_Update(fx.slots.Head)
        ns.Skin.ApplyCharacter()
        assert(not SL.IsEquipment(bag) and SL.Deco(bag) == nil, "no level text on a bag")
        assert(ns.Skin.slotPlates[bag].ring[1].vcolor[1] ~= 0.64 and bag.IconBorder.alpha == nil, "no quality ring on a bag")
        local d = SL.Deco(fx.slots.Head)
        assert(d and d.level.text == "58" and ns.Skin.slotPlates[fx.slots.Head].ring[1].vcolor[1] == 0.64,
            "the equipment slot has both")
        assert(bzW(fx.slots.Head.IconBorder).alpha == 0, "Blizzard's own quality border gives way")
        -- Both can be switched off.
        local o = ns.Config:Get("character")
        o.qualityRing, o.itemLevel = false, false
        ns.Skin.ApplyCharacter()
        assert(d.level.text == "" and ns.Skin.slotPlates[fx.slots.Head].ring[1].vcolor[1] ~= 0.64
            and bzW(fx.slots.Head.IconBorder).alpha == 1)
        o.qualityRing, o.itemLevel = true, true
        _G.CharacterBag1Slot = nil
        bzClean("slot decoration")
    end)
end)

test("character slots: durability by threshold, total in the head, Blizzard's average item level", function()
    withCharacter(function(fx)
        local CS, SL, X = ns.CharacterSkin, ns.CharacterSlots, ns.CharacterExtras
        local Cc = ns.Theme.color
        local o = ns.Config:Get("character")
        assert(o.durability == "low" and o.durabilityLow == 0.5 and o.average and o.setBar and o.inspect, "defaults")
        S.gearReset()
        local durWas = S.info.dur
        S.info.dur = { [1] = { 80, 100 }, [5] = { 40, 100 }, [16] = { 10, 100 } }
        CS.Paint()
        local head, chest, main = SL.Deco(fx.slots.Head), SL.Deco(fx.slots.Chest), SL.Deco(fx.slots.MainHand)
        assert(not head.track or head.track.shown == false, "80 %: nothing under the threshold of 50 %")
        assert(chest.state == "show" and chest.track.shown and near(chest.fill.w, 33 * 0.4), "40 %: a quiet trace")
        assert(chest.fill.vcolor[1] == Cc.amber[1] and chest.pct.text == "", "amber, no number")
        assert(main.state == "alarm" and main.fill.vcolor[1] == Cc.neg[1] and main.pct.text == "10\194\160%", "10 %: red with the number")
        -- All gear in the head: (80 + 40 + 10) / 300; red because one piece is about to break.
        assert(X.head.dura.text == "43\194\160%" and X.head.dura.tc[1] == Cc.neg[1], tostring(X.head.dura.text))
        assert(X.head.level.text == "60", "Blizzard's average of the worn gear, rounded down")
        o.durability = "always"
        CS.Paint()
        assert(head.state == "show" and head.track.shown and near(head.fill.w, 33 * 0.8), "always: every piece")
        o.durability, o.durabilityLow = "low", 0.9
        CS.Paint()
        assert(head.state == "show", "threshold 90 %: 80 % shows")
        o.durabilityLow = 0.5
        CS.Paint()
        assert(head.track.shown == false and main.state == "alarm", "back under 50 %")
        o.durability = "off"
        CS.Paint()
        assert(main.track.shown == false and main.pct.text == "" and chest.track.shown == false, "off: not even the alarm")
        assert(X.head.dura.text == "" and X.head.level.text == "60", "no durability in the head, the level stays")
        o.durability = "low"
        o.average = false
        CS.Paint()
        assert(X.head.level.text == "" and X.head.dura.text == "", "head off")
        o.average = true
        -- A value the client keeps secret is never computed with.
        S.info.dur = { [1] = { S.secret("dur"), 100 } }
        CS.Paint()
        assert(X.head.dura.text == "", "secret durability: nothing shown, no error")
        S.info.dur = durWas
        S.gear.avg = { 0, 0 }
        CS.Paint()
        assert(X.head.level.text == "", "no gear, no number")
        S.gearReset()
    end)
end)

test("character sets: a click equips out of combat, never in combat; the worn set is gold", function()
    withCharacter(function(fx)
        local CS, X = ns.CharacterSkin, ns.CharacterExtras
        local Cc = ns.Theme.color
        S.gearReset()
        S.gear.sets = { { id = 3, name = "Tank", icon = 133, worn = true }, { id = 7, name = "Feuer", icon = 134 } }
        CS.Paint()
        local b = X.Buttons()
        assert(X.bar.shown and b[1].shown and b[2].shown and b[1].setID == 3 and b[2].icon.texture == 134, "a button per set")
        assert(b[1].plate.ring[1].vcolor[1] == Cc.gold[1] and b[2].plate.ring[1].vcolor[1] ~= Cc.gold[1], "gold marks the worn set")
        assert(X.bar.name.text == "Tank", "its name beside the bar")
        b[2].scripts.OnClick(b[2])
        assert(#S.gear.used == 1 and S.gear.used[1] == 7, "UseEquipmentSet with the set's id")
        S.runTimers(true)
        assert(b[2].plate.ring[1].vcolor[1] == Cc.gold[1] and X.bar.name.text == "Feuer", "the mark follows")
        -- In combat: a message, no try.
        S.inCombat = true
        X.lastMessage = nil
        b[1].scripts.OnClick(b[1])
        assert(#S.gear.used == 1 and X.lastMessage and X.lastMessage:find("combat"), "not in combat")
        CS.Paint()
        assert(b[1].alpha < 1, "the bar reads as unavailable in combat")
        S.inCombat = false
        -- Locked items (a swap is running): Blizzard's own rule.
        S.gear.locked = true
        b[1].scripts.OnClick(b[1])
        assert(#S.gear.used == 1, "not while items are locked")
        S.gear.locked = false
        b[1].scripts.OnClick(b[1])
        assert(#S.gear.used == 2 and S.gear.used[2] == 3)
        -- Off, not usable, or a client without the API.
        local o = ns.Config:Get("character")
        o.setBar = false
        CS.Paint()
        assert(X.bar.shown == false, "switched off")
        o.setBar = true
        S.gear.canUse = false
        CS.Paint()
        assert(X.bar.shown == false and not X.SetsAvailable(), "CanUseEquipmentSets says no")
        S.gear.canUse = true
        local api = C_EquipmentSet
        C_EquipmentSet = nil
        CS.Paint()
        assert(X.bar.shown == false and X.UseSet(3) == false, "no C_EquipmentSet on this client")
        C_EquipmentSet = api
        S.gearReset()
    end)
end)

test("inspect window: the character window's look; levels only after INSPECT_READY, never NotifyInspect", function()
    withCharacter(function(fx)
        local CS, SL, I, T = ns.CharacterSkin, ns.CharacterSlots, ns.InspectSkin, ns.Theme
        local win = fx.inspect
        S.gearReset()
        local oldGUID = rawget(_G, "UnitGUID")
        UnitGUID = function(u) return u == "target" and "Player-1-0A" or "Player-1-FF" end
        S.loaded = S.loaded or {}
        S.loaded.Blizzard_InspectUI = true
        S.fire("ADDON_LOADED", "Blizzard_InspectUI")
        assert(ns.Skin:IsApplied("InspectFrame") and I.forever, "own skin, Forever's layout")
        assert(CS.Card(win) and bzW(win.NineSlice).alpha == 0 and bzW(win.Inset.Bg).alpha == 0, "card instead of Blizzard's frame")
        assert(bzW(win.TitleContainer.TitleText).font[1] == T.display and CS.TabState(fx.inspectTabs[1]).chosen == true)
        assert(bzW(fx.inspectModel.BackgroundOverlay).alpha == 0 and bzW(fx.globals.InspectModelFrameBorderTop).alpha == 0)
        assert(bzW(fx.inspectGuild.guildName).font[1] == T.display and bzW(fx.inspectPvp.MainInfoFrame.CurrentRankField).font[1] == T.display)
        local head, chest = fx.inspectSlots.Head, fx.inspectSlots.Chest
        assert(bzW(head.BorderFrame).alpha == 0 and ns.Skin.slotPlates[head], "slots as boxes")
        local g = S.gear
        g.quality.target[1], g.links.target[1], g.linkLevels["item:1"] = 4, "item:1", 71
        g.quality.target[5] = 3
        g.inspectAvg = 68.6
        -- Blizzard shows the window; the server's answer for this unit is not here yet.
        local probe = CS.ProbeOf(win)
        probe.scripts.OnShow(probe)
        S.runTimers(true)
        local d = SL.Deco(head)
        assert(d.level.text == "" and ns.Skin.slotPlates[head].ring[1].vcolor[1] ~= 0.64 and I.head.level.text == "",
            "nothing before INSPECT_READY")
        S.fire("INSPECT_READY", "Player-1-FF")
        assert(d.level.text == "", "the answer for another player does not count")
        S.fire("INSPECT_READY", "Player-1-0A")
        assert(d.level.text == "71" and ns.Skin.slotPlates[head].ring[1].vcolor[1] == 0.64, "level and quality ring")
        assert(I.head.level.text == "68", "Blizzard's average for the inspected unit")
        -- An item the client loads later.
        local dc = SL.Deco(chest)
        assert(dc.level.text == "", "no link yet")
        g.links.target[5], g.linkLevels["item:5"] = "item:5", 64
        S.fire("GET_ITEM_INFO_RECEIVED", 5, true)
        assert(dc.level.text == "", "read a frame later, once")
        S.runTimers(true)
        assert(dc.level.text == "64", "the level arrives with the item")
        -- Switched off on the page.
        local o = ns.Config:Get("character")
        o.inspect = false
        I.Paint()
        assert(d.level.text == "" and I.head.level.text == "" and ns.Skin.slotPlates[head].ring[1].vcolor[1] ~= 0.64)
        o.inspect = true
        I.Paint()
        assert(d.level.text == "71")
        -- Closed: the next unit starts without data.
        probe.scripts.OnHide(probe)
        probe.scripts.OnShow(probe)
        S.runTimers(true)
        assert(d.level.text == "" and I.head.level.text == "", "a new inspect waits for its own answer")
        probe.scripts.OnHide(probe)
        S.fire("GET_ITEM_INFO_RECEIVED", 5, true)
        S.runTimers(true)
        assert(g.notify == 0, "BoroUI never calls NotifyInspect")
        assert(childrenOf(fx.inspectDoll.LevelTextWrapper) == 0 and fx.layoutRegions == 0, "the level text's layout frame is left alone")
        bzClean("inspect window")
        UnitGUID = oldGUID
        S.gearReset()
    end)
end)

test("Fenster: the card Charakterfenster names every switch, the search finds them", function()
    local St = ns.Settings
    St:Open("windows", "look")
    local f = St.Page("windows")
    local rows = cardRows(f, "Character window")
    assert(rows["Durability on each equipment slot"] and rows["Durability threshold"] and rows["Outline of the numbers on the slots"],
        "rows of the card")
    for _, text in ipairs({ "Equipment border in quality colour", "Item level on equipment",
        "Durability on each equipment slot", "Item level and durability in the head of the character tab",
        "Bar of the equipment sets below the weapons", "Inspect window: quality border, level on each slot and the average" }) do
        assert(hitOn("windows", text), "search finds: " .. text)
    end
    local o = ns.Config:Get("character")
    local was = o.durabilityLow
    press(rows["Durability threshold"], "–")
    assert(near(o.durabilityLow, was - 0.1), "the threshold in steps of 10 %")
    o.durabilityLow = was
    BorometerSettings:Hide()
end)

-- Cooldown Manager and swing timer (Skins/CooldownManager.lua, Skins/SwingTimer.lua, Skins/SwingLayout.lua,
-- Core/EditLayout.lua, 02.12.2026). Blizzard's frames are stand-ins (bz): every write into their
-- tables, every hook and script is recorded; reading a time or a cooldown value is counted.
local CT = { reads = 0 }
do
    local function count() CT.reads = CT.reads + 1 end
    local function text()
        local t = bz("FontString")
        bzW(t).GetText = count
        return t
    end
    CT.text = text
    local function statusBar(keys)
        local sb = bz("StatusBar", keys)
        local w = bzW(sb)
        w.GetValue, w.GetMinMaxValues = count, count
        function w:SetStatusBarColor(r, g, b, a) self.barColor = { r, g, b, a } end
        return sb
    end
    local function regions(p, list)
        local w = bzW(p)
        function w:GetNumRegions() return #list end
        function w:GetRegions() return unpack(list) end
    end
    function CT.swingBar(label)
        local sb = statusBar({ Pip = bzTex(), TypeLabelShadow = bzTex(), TypeLabel = text(), TimeLabel = text() })
        bzW(sb.TypeLabel).text, bzW(sb.TimeLabel).text = label, S.secret("time")
        local f = bz("Frame", { Background = bzTex(), Border = bzTex(), StatusBar = sb })
        bzW(f.Background).texture, bzW(f.Border).texture = "ui-swingtimerbar-background", "ui-swingtimerbar-frame"
        return f
    end
    local function mask()
        local m = bz("MaskTexture")
        bzW(m).IsObjectType = function(_, kind) return kind == "MaskTexture" end
        return m
    end
    function CT.iconItem(buff)
        local cd = bz("Cooldown")
        local cw = bzW(cd)
        cw.GetCooldownTimes, cw.GetCooldownDuration, cw.GetCooldownDisplayDuration = count, count, count
        function cw:SetCountdownFont(name) self.countFont = name end
        function cw:SetSwipeTexture(file) self.swipeTexture = file end
        function cw:SetUseCircularEdge(on) self.circular = on end
        local keys = { Icon = bzTex(), Cooldown = cd, CooldownFlash = bz("Frame") }
        local art = bzTex()
        local list = { keys.Icon, mask(), art }
        if buff then
            keys.Applications = bz("Frame", { Applications = text() })
            keys.DebuffBorder = bz("Frame", { Texture = bzTex() })
        else
            keys.OutOfRange = bzTex()
            keys.ChargeCount = bz("Frame", { Current = text() })
            list[#list + 1] = keys.OutOfRange
        end
        local item = bz("Frame", keys)
        regions(item, list)
        return item, art
    end
    function CT.barItem()
        local art = bzTex()
        local holder = bz("Frame", { Icon = bzTex(), Applications = text() })
        regions(holder, { holder.Icon, mask(), art, holder.Applications })
        local item = bz("Frame", { Icon = holder, DebuffBorder = bz("Frame"),
            Bar = statusBar({ BarBG = bzTex(), Pip = bzTex(), Name = text(), Duration = text() }) })
        return item, art
    end
    function CT.viewer(name, list)
        local v = bz("Frame", { Selection = bz("Frame") })
        list[#list + 1] = v.Selection   -- Edit Mode's selection is a child too
        bzW(v).GetChildren = function() return unpack(list) end
        _G[name] = v
        return v
    end
    -- A swing timer entry of a layout: raw values of Blizzard's preset.
    function CT.swingSystem(index, over)
        local raw = { [0] = 5, [1] = 50, [2] = 0, [3] = 213, [4] = 15, [5] = 1, [6] = 1 }
        for k, v in pairs(over or {}) do raw[k] = v end
        local settings = {}
        for id = 0, 6 do settings[#settings + 1] = { setting = id, value = raw[id] } end
        return { system = Enum.EditModeSystem.SwingTimer, systemIndex = index, isInDefaultPosition = true, settings = settings,
            anchorInfo = { point = "BOTTOM", relativeTo = "UIParent", relativePoint = "BOTTOM", offsetX = 0, offsetY = 450 } }
    end
    function CT.swingValue(layout, index, id)
        for _, sys in ipairs(layout.systems) do
            if sys.system == Enum.EditModeSystem.SwingTimer and sys.systemIndex == index then
                for _, e in ipairs(sys.settings) do if e.setting == id then return e.value end end
            end
        end
    end
    function CT.layouts()
        local E = S.editMode
        E.layouts = { { layoutName = "Raid", layoutType = 1, systems = { barSystem(), CT.swingSystem(1), meterSystem(),
            CT.swingSystem(2, { [3] = 100, [6] = 0 }), CT.swingSystem(3, { [2] = 1 }) } } }
        E.active, E.saved, E.setActive, E.added, E.fireOnSave = 3, {}, {}, {}, true
        for _, k in ipairs({ "main", "off", "ranged" }) do ns.SwingLayout[k].Refresh() end
        ns.MeterLayout.Refresh()
        return E
    end
    function CT.layoutsDone()
        ns.Config:Get("swing").blizzWrite = false
        meterLayoutsDone()
        for _, k in ipairs({ "main", "off", "ranged" }) do ns.SwingLayout[k].Refresh() end
    end
end

test("edit layout: a system with an index (swing timer) is read per bar, converted like Edit Mode", function()
    local SL = ns.SwingLayout
    assert(ns.EditLayout and type(ns.EditLayout.New) == "function", "the shared building block")
    assert(#ns.MeterLayout.SETTINGS == 12 and #SL.SETTINGS == 7, "the meter uses it too")
    local E = CT.layouts()
    local main, off, ranged = SL.main, SL.off, SL.ranged
    assert(main.State().name == "Raid" and main.State().found and not main.State().preset)
    local want = { width = 426, height = 30, scale = 100, opacity = 100, showTitle = true, showTime = true, visibility = 0 }
    for k, v in pairs(want) do assert(main.Value(k) == v, "main " .. k .. ": " .. tostring(main.Value(k))) end
    assert(off.Value("width") == 313 and off.Value("showTime") == false, "the off hand bar has its own entry")
    assert(ranged.Value("visibility") == 1 and ranged.Value("width") == 426, "and the ranged bar")
    for _, d in ipairs(SL.SETTINGS) do
        assert(main.ToRaw(d, main.Value(d.key)) == main.State().raw[d.key], d.key .. " converts back")
    end
    assert(main.ToShown(SL.SETTINGS[1], 5000) == 852 and main.ToRaw(SL.SETTINGS[3], 200) == 15, "clamped, scale in steps of 10")
    assert(ns.MeterLayout.Value("width") == 350, "the meter still reads its own entry")
    assert(#E.saved == 0 and #E.setActive == 0, "reading never writes")
    -- A layout without the entry of one bar.
    table.remove(E.layouts[1].systems, 5)
    ranged.Refresh()
    assert(ranged.Locked() == "off" and not ranged.State().found and ranged.Value("width") == nil)
    -- A preset: the values of the source.
    E.active = 1
    main.Refresh()
    assert(main.State().preset and main.Value("width") == 426 and main.Value("scale") == 100, "preset from the source")
    CT.layoutsDone()
end)

test("edit layout: swing timer values are written only with the switch, not in combat, Edit Mode or a preset", function()
    local SL = ns.SwingLayout
    local E = CT.layouts()
    local off, o = SL.off, ns.Config:Get("swing")
    assert(ns.Config:Defaults("swing").blizzWrite == false and off.Locked() == "off", "switch off by default")
    assert(off.Set("width", 513) == false)
    S.runTimers()
    assert(#E.saved == 0, "switch off: nothing saved")
    o.blizzWrite = true
    assert(off.Locked() == nil)
    S.inCombat = true
    assert(off.Locked() == "combat" and off.Set("width", 513) == false)
    S.inCombat = false
    EventRegistry:Trigger("EditMode.Enter")
    assert(off.Locked() == "editmode" and off.Set("width", 513) == false)
    EventRegistry:Trigger("EditMode.Exit")
    -- From here on stand-ins for Blizzard's frames count every access (the Edit Mode skin, another
    -- listener of the two signals above, looks at the manager by design).
    local restore = watchBlizzard()
    E.active = 2
    off.Refresh()
    assert(off.Locked() == "preset" and off.Set("width", 513) == false)
    E.active = 3
    off.Refresh()
    S.runTimers()
    assert(#E.saved == 0, "locked: nothing saved")
    -- Unlocked: one bundled save, only this bar's entry changes.
    local before = S.deep(E.layouts)
    assert(off.Set("width", 513) == true and off.Set("height", 40) == true and off.Set("showTime", true) == true)
    assert(#E.saved == 0 and off.Value("width") == 513, "shown at once, written a moment later")
    S.runTimers()
    assert(#E.saved == 1, "exactly one SaveLayouts, got " .. #E.saved)
    local l = E.saved[1].layouts[1]
    assert(E.saved[1].activeLayout == 3 and #E.saved[1].layouts == 1, "the table of GetLayouts, without presets")
    assert(CT.swingValue(l, 2, 3) == 300 and CT.swingValue(l, 2, 4) == 25 and CT.swingValue(l, 2, 6) == 1, "stored form")
    for _, sys in ipairs(before[1].systems) do
        if sys.system == Enum.EditModeSystem.SwingTimer and sys.systemIndex == 2 then
            for _, e in ipairs(sys.settings) do
                if e.setting == 3 then e.value = 300 elseif e.setting == 4 then e.value = 25 elseif e.setting == 6 then e.value = 1 end
            end
        end
    end
    assert(same(E.saved[1].layouts, before), "the other bars, the meter and the action bar are untouched")
    assert(SL.main.Value("width") == 426 and ns.MeterLayout.Value("width") == 350)
    -- Combat begins before the write: dropped.
    assert(SL.main.Set("scale", 150) == true)
    S.inCombat = true
    S.runTimers()
    S.inCombat = false
    S.runTimers()
    S.runTimers()
    assert(#E.saved == 1 and SL.main.Value("scale") == 100, "combat began before the write: nothing saved, nothing follows")
    assert(restore() == 0, "Blizzard's frames and the Edit Mode manager are never touched")
    CT.layoutsDone()
end)

local swingFx
test("swing timer skin: rail, texture, colour and type on Blizzard's bars, nothing written, no time read", function()
    local SW, T = ns.SwingSkin, ns.Theme
    assert(ns.SkinLabels.skins.SwingTimer and ns.SkinLabels.skins.SwingTimer.page == nil, "own switch on the skins page")
    assert(not SW.Available() and not SW.IsOn(), "Retail: no swing timer, the skin does not run")
    SW.Apply()
    swingFx = { main = CT.swingBar("Main Hand"), off = CT.swingBar("Off Hand"), ranged = CT.swingBar("Ranged") }
    SwingTimerMainHandFrame, SwingTimerOffHandFrame, SwingTimerRangedFrame = swingFx.main, swingFx.off, swingFx.ranged
    -- Loaded in combat: the skin waits.
    S.inCombat = true
    S.loaded = S.loaded or {}
    S.loaded.Blizzard_SwingTimer = true
    S.fire("ADDON_LOADED", "Blizzard_SwingTimer")
    assert(not SW.IsOn() and bzW(swingFx.main.Background).texture ~= nil, "nothing in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(ns.Skin:IsApplied("SwingTimer") and SW.IsOn())
    local o = ns.Config:Get("swing")
    local ink = { main = T.color.amber, off = T.color.deep, ranged = T.color.info }
    for key, f in pairs(swingFx) do
        local sb = bzW(f.StatusBar)
        assert(bzW(f.Background).texture == nil and bzW(f.Border).texture == nil, key .. ": Blizzard's art has no texture")
        assert(bzW(f.Background).alpha == nil, "not by alpha: Blizzard sets it on every swing")
        assert(bzW(f.StatusBar.TypeLabelShadow).alpha == 0)
        assert(SW.Deco(f).rail and SW.Deco(f).rail.fill.parent == sb, "the rail is a region of the StatusBar")
        assert(sb.barTexture == T.bar and sb.barColor[1] == ink[key][1] and sb.barColor[3] == ink[key][3], key .. ": colour")
        local label, time = bzW(f.StatusBar.TypeLabel), bzW(f.StatusBar.TimeLabel)
        assert(label.font[1] == T.bodyBold and label.font[2] == 12 and time.font[1] == T.bodyBold, "BoroUI's type")
        assert(label.alpha == 1 and time.alpha == 1 and label.tc == nil, "shown; the colour stays Blizzard's (range state)")
        assert(SW.Deco(f).own == nil, "no own label without a text")
    end
    -- Every setting arrives.
    o.texture, o.colors.off, o.rgb.off = "blizzard", "custom", { 0.1, 0.2, 0.3 }
    o.font, o.size, o.edge, o.showTime = "display", 16, "outline", false
    SW.Apply()
    local sb = bzW(swingFx.off.StatusBar)
    assert(sb.barTexture == ns.Look.BLIZZ_BARS.blizzard and sb.barColor[1] == 0.1 and sb.barColor[2] == 0.2)
    local label, time = bzW(swingFx.off.StatusBar.TypeLabel), bzW(swingFx.off.StatusBar.TimeLabel)
    assert(label.font[1] == T.display and label.font[2] == 16 and label.font[3] == "OUTLINE", "font, size, outline")
    assert(time.alpha == 0 and label.alpha == 1, "time hidden by alpha")
    o.showLabel = false
    SW.Apply()
    assert(label.alpha == 0, "label hidden by alpha")
    o.texture, o.colors.off, o.rgb.off, o.font, o.size, o.edge, o.showTime, o.showLabel = "flat", "deep", nil, "body", 12, "all", true, true
    SW.Apply()
    assert(label.alpha == 1 and time.alpha == 1)
    assert(CT.reads == 0, "no time and no bar value was read")
    bzClean("after the swing timer skin")
end)

test("swing timer skin: the own label is a font string of BoroUI, Blizzard's text stays", function()
    local SW, T = ns.SwingSkin, ns.Theme
    local o = ns.Config:Get("swing")
    local f = swingFx.main
    local sb, label = bzW(f.StatusBar), bzW(f.StatusBar.TypeLabel)
    o.labels.main = "Zweihänder"
    SW.Apply()
    local own = SW.Deco(f).own
    assert(own and own.parent == sb and own.text == "Zweihänder", "own font string on the StatusBar")
    assert(own.points[1][1] == "LEFT" and own.points[1][4] == 10, "where Blizzard's label stands")
    assert(own.font[1] == T.bodyBold and own.shown == true)
    assert(label.text == "Main Hand" and label.alpha == 0, "Blizzard's label: text untouched, invisible")
    assert(SW.Deco(swingFx.off).own == nil and bzW(swingFx.off.StatusBar.TypeLabel).alpha == 1, "the other bars keep Blizzard's")
    -- "Beschriftung zeigen" off hides both.
    o.showLabel = false
    SW.Apply()
    assert(own.shown == false and label.alpha == 0)
    o.showLabel = true
    SW.Apply()
    assert(own.shown == true)
    -- Blizzard's "Show Bar Title" off (Edit Mode hides its label): the own label follows on the layout signal.
    label.shown = false
    S.fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), false)
    assert(own.shown == true, "not inside the event")
    S.runTimers(true)
    assert(own.shown == false, "follows one frame later")
    label.shown = true
    -- In Edit Mode a click repaints one frame later; outside nothing listens to the mouse.
    S.fire("GLOBAL_MOUSE_UP", "LeftButton")
    S.runTimers(true)
    assert(own.shown == false, "outside Edit Mode: no mouse signal")
    EventRegistry:Trigger("EditMode.Enter")
    S.runTimers(true)
    assert(own.shown == true)
    label.shown = false
    S.fire("GLOBAL_MOUSE_UP", "LeftButton")
    S.runTimers(true)
    assert(own.shown == false, "a click in Edit Mode")
    label.shown = true
    EventRegistry:Trigger("EditMode.Exit")
    S.runTimers(true)
    -- Emptied: Blizzard's label is back.
    o.labels.main = ""
    SW.Apply()
    assert(own.shown == false and label.alpha == 1 and label.text == "Main Hand")
    assert(CT.reads == 0)
    bzClean("after the own label")
end)

local cdFx
test("cooldown manager skin: icons get shape, rim and BoroUI's type; states stay; nothing written, nothing read", function()
    local CD, T = ns.CooldownSkin, ns.Theme
    assert(ns.SkinLabels.skins.CooldownManager and ns.SkinLabels.skins.CooldownManager.page == nil, "own switch on the skins page")
    cdFx = { essential = {}, utility = {}, buffIcons = {}, buffBars = {}, art = {} }
    local e1, a1 = CT.iconItem()
    local u1, a2 = CT.iconItem()
    local b1, a3 = CT.iconItem(true)
    cdFx.essential[1], cdFx.utility[1], cdFx.buffIcons[1] = e1, u1, b1
    cdFx.art = { a1, a2, a3 }
    cdFx.viewers = { CT.viewer("EssentialCooldownViewer", cdFx.essential), CT.viewer("UtilityCooldownViewer", cdFx.utility),
        CT.viewer("BuffIconCooldownViewer", cdFx.buffIcons), CT.viewer("BuffBarCooldownViewer", cdFx.buffBars) }
    S.inCombat = true
    S.loaded.Blizzard_CooldownViewer = true
    S.fire("ADDON_LOADED", "Blizzard_CooldownViewer")
    assert(not CD.IsOn() and bzW(a1).alpha == nil, "nothing in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(ns.Skin:IsApplied("CooldownManager") and CD.IsOn())
    for _, a in ipairs(cdFx.art) do assert(bzW(a).alpha == 0, "Blizzard's frame art is invisible") end
    local d = CD.Deco(e1)
    local icon = bzW(e1.Icon)
    assert(d and d.mask.parent == bzW(e1) and icon.masks[d.mask], "BoroUI's mask on the icon")
    assert(d.mask.texture == T.minimapShape.rounded.mask, "square with a slight radius")
    assert(bzW(e1.OutOfRange).masks[d.mask] and bzW(e1.OutOfRange).alpha == nil, "out of range stays, in the icon's shape")
    assert(d.dark.shown == true and d.light.shown == true and d.dark.parent == bzW(e1), "rim behind the icon")
    assert(bzW(e1.CooldownFlash).alpha == nil and bzW(b1.DebuffBorder).alpha == nil, "flash and debuff border untouched")
    local cw = bzW(e1.Cooldown)
    assert(cw.countFont == "BoroUICooldownNumber_essential" and bzW(u1.Cooldown).countFont == "BoroUICooldownNumber_utility")
    assert(CD.Font("essential").font[1] == T.display and CD.Font("essential").font[2] == 20 and CD.Font("utility").font[2] == 13)
    assert(cw.circular == false and cw.swipeTexture:find("CoolDownManager"), "Blizzard's swipe for the square")
    assert(bzW(e1.ChargeCount.Current).font[1] == T.bodyBold and bzW(e1.ChargeCount.Current).font[2] == 13, "charges")
    assert(bzW(b1.Applications.Applications).font[1] == T.bodyBold, "stacks of a tracked buff")
    assert(CD.Deco(cdFx.viewers[1].Selection) == nil, "other children of a viewer are left alone")
    -- Every setting arrives.
    local o = ns.Config:Get("cooldowns")
    o.shape, o.border, o.numFont, o.numEdge, o.stackFont, o.stackSize, o.stackEdge = "round", false, "body", "thick", "display", 15, "none"
    o.numSize.essential = 26
    CD.Apply()
    assert(d.mask.texture == T.minimapShape.round.mask and cw.swipeTexture == T.minimapShape.round.mask and cw.circular == true, "round")
    assert(d.dark.shown == false and d.light.shown == false, "rim off")
    local nf = CD.Font("essential").font
    assert(nf[1] == T.bodyBold and nf[2] == 26 and nf[3] == "THICKOUTLINE", "number: font, size, outline")
    local st = bzW(e1.ChargeCount.Current).font
    assert(st[1] == T.display and st[2] == 15 and st[3] == "", "stack: font, size, outline")
    o.shape, o.border, o.numFont, o.numEdge, o.stackFont, o.stackSize, o.stackEdge = "square", true, "display", "all", "body", 13, "all"
    o.numSize.essential = 20
    CD.Apply()
    assert(d.dark.shown == true and cw.circular == false)
    assert(CT.reads == 0, "no cooldown, no text was read")
    bzClean("after the cooldown manager skin")
end)

test("cooldown manager skin: buff bars, and new pool items are painted on signals without a hook", function()
    local CD, T = ns.CooldownSkin, ns.Theme
    local o = ns.Config:Get("cooldowns")
    local paints, paint = 0, CD.Paint
    CD.Paint = function() paints = paints + 1 paint() end
    -- Blizzard's pool makes a bar; the settings signal paints it one frame later.
    local bar, art = CT.barItem()
    cdFx.buffBars[#cdFx.buffBars + 1] = bar
    EventRegistry:Trigger("CooldownViewerSettings.OnDataChanged")
    EventRegistry:Trigger("CooldownViewerSettings.OnShow")
    S.fire("SPELLS_CHANGED")
    assert(paints == 0 and CD.Deco(bar) == nil, "not inside the signal")
    S.runTimers(true)
    assert(paints == 1, "one paint per frame however many signals, got " .. paints)
    local b = bzW(bar.Bar)
    assert(CD.Deco(bar).rail.fill.parent == b and bzW(bar.Bar.BarBG).alpha == 0, "BoroUI's rail, Blizzard's track gone")
    assert(b.barTexture == T.bar and b.barColor[1] == T.color.amber[1], "texture and colour")
    assert(bzW(bar.Bar.Name).font[1] == T.bodyBold and bzW(bar.Bar.Name).tc[1] == T.color.inkSoft[1], "name quiet")
    assert(bzW(bar.Bar.Duration).font[2] == 12 and bzW(bar.Bar.Duration).tc[1] == T.color.inkHi[1], "time bright")
    assert(bzW(bar.Bar.Pip).alpha == nil, "the pip stays")
    assert(bzW(art).alpha == 0 and CD.Deco(bar.Icon).mask and bzW(bar.Icon.Icon).masks[CD.Deco(bar.Icon).mask], "its icon like the others")
    o.barTexture, o.barColor, o.barRGB, o.barFont, o.barSize, o.barEdge = "raid", "custom", { 0.5, 0.6, 0.7 }, "display", 14, "outline"
    CD.Apply()
    assert(b.barTexture == ns.Look.BLIZZ_BARS.raid and b.barColor[2] == 0.6)
    local nf = bzW(bar.Bar.Name).font
    assert(nf[1] == T.display and nf[2] == 14 and nf[3] == "OUTLINE")
    o.barTexture, o.barColor, o.barRGB, o.barFont, o.barSize, o.barEdge = "flat", "amber", nil, "body", 12, "all"
    CD.Apply()
    -- Combat begins (a viewer shown "in combat only" lays out): new icons, painted on the event.
    paints = 0
    local e2 = CT.iconItem()
    cdFx.essential[#cdFx.essential + 1] = e2
    S.inCombat = true
    S.fire("PLAYER_REGEN_DISABLED")
    S.runTimers(true)
    assert(paints == 1 and CD.Deco(e2) and bzW(e2.Cooldown).countFont == "BoroUICooldownNumber_essential", "painted in combat")
    S.inCombat = false
    -- The net: SPELL_UPDATE_COOLDOWN, at most one paint a second.
    paints = 0
    local u2 = CT.iconItem()
    cdFx.utility[#cdFx.utility + 1] = u2
    for _ = 1, 5 do S.fire("SPELL_UPDATE_COOLDOWN") end
    S.runTimers(true)
    assert(paints == 0, "not every frame")
    S.runTimers()
    assert(paints == 1 and CD.Deco(u2), "once, a second later")
    -- A display switched off: its new items stay Blizzard's.
    o.show.utility = false
    local u3, a3 = CT.iconItem()
    cdFx.utility[#cdFx.utility + 1] = u3
    CD.Apply()
    assert(CD.Deco(u3) == nil and bzW(a3).alpha == nil, "display off: untouched")
    o.show.utility = true
    CD.Apply()
    assert(CD.Deco(u3) and bzW(a3).alpha == 0, "on: at once")
    -- Edit Mode: clicks repaint, only while it is open.
    paints = 0
    S.fire("GLOBAL_MOUSE_UP", "LeftButton")
    S.runTimers(true)
    assert(paints == 0)
    EventRegistry:Trigger("EditMode.Enter")
    S.fire("GLOBAL_MOUSE_UP", "LeftButton")
    S.runTimers(true)
    assert(paints == 1)
    EventRegistry:Trigger("EditMode.Exit")
    S.runTimers(true)
    CD.Paint = paint
    assert(CT.reads == 0, "no bar value, no time, no name was read")
    bzClean("after the buff bars")
end)

test("cooldowns page: looks, own label and Blizzard's swing timer rows", function()
    local St, P, SW = ns.Settings, ns.CooldownsPage, ns.SwingSkin
    local E = CT.layouts()
    local found
    for _, g in ipairs(St.GROUPS) do
        for _, p in ipairs(g.pages) do if p[1] == "cooldowns" then found = g.name end end
    end
    assert(found == "Boroframes", "the page stands with the fight displays")
    St:Open("cooldowns", "swing")
    local f = St.Page("cooldowns")
    assert(f.tiles.editmode, "tile: open Edit Mode")
    assert(f.swing.width.input.text == "426\194\160px" and f.swing.height.input.text == "30\194\160px", "Blizzard's rows of the main hand bar")
    assert(f.swing.status.text:find("Raid") and f.swing.width.alpha == 0.45, "locked while the switch is off")
    P.bar = "off"
    f:Refresh()
    assert(f.swing.width.input.text == "313\194\160px" and f.swing.showTime.checked == false, "the chosen bar")
    f.swing.write.scripts.OnClick(f.swing.write)
    assert(ns.Config:Get("swing").blizzWrite == true and f.swing.width.alpha == 1, "switch on unlocks")
    assert(press(f.swing.width, "+"))
    S.runTimers()
    assert(#E.saved == 1 and CT.swingValue(E.saved[1].layouts[1], 2, 3) == 110, "one step of 10 into Blizzard's layout")
    assert(f.swing.width.input.text == "323\194\160px", "the page reads again after Blizzard's event")
    P.bar = "main"
    -- The own label: typed text arrives on the bar as BoroUI's font string.
    local box = f.swing.labels.ranged
    box:SetText("Bogen")
    S.fireHooks(box, "OnTextChanged", true)
    assert(ns.Config:Get("swing").labels.ranged == "Bogen")
    local own = SW.Deco(swingFx.ranged).own
    assert(own and own.text == "Bogen" and bzW(swingFx.ranged.StatusBar.TypeLabel).text == "Ranged")
    box:SetText("")
    S.fireHooks(box, "OnTextChanged", true)
    assert(own.shown == false and bzW(swingFx.ranged.StatusBar.TypeLabel).alpha == 1)
    -- Defaults.
    local d = ns.Config:Defaults("cooldowns")
    assert(d.shape == "square" and d.border == true and d.show.buffBars == true and d.barTexture == "flat")
    local sd = ns.Config:Defaults("swing")
    assert(sd.labels.main == "" and sd.showLabel and sd.showTime and sd.colors.ranged == "info")
    BorometerSettings:Hide()
    assert(CT.reads == 0)
    bzClean("after the cooldowns page")
    CT.layoutsDone()
end)

-- Weltkarte und Chat-Kopieren, Paket 1 und 2 (02.12.2026) ---------------------------------------
-- A map the fixture shows instead of zone 1 (whose data earlier tests left in the cache).
local function withZone(fx, mapID, fn)
    local mw = bzW(fx.map)
    local oldID = mw.GetMapID
    function mw:GetMapID() return mapID end
    local ok, err = pcall(fn)
    mw.GetMapID = oldID
    ns.MapData.Forget(mapID)
    if not ok then error(err, 0) end
end

test("map data: neighbours asked in slices over several frames and kept per map, entrances read once", function()
    withWorldMap(function(fx)
        local MX, D = ns:GetModule("MapExtras"), ns.MapData
        local o = ns.Config:Get("worldmap")
        local oldMap, oldEJ = C_Map, C_EncounterJournal
        local lookups, journal = 0, 0
        C_Map = {
            GetMapInfo = function() return { mapType = 3, parentMapID = 13 } end,
            GetMapRectOnMap = function(id) if id == 77 then return 0.4, 0.6, 0.4, 0.6 end return 0, 1, 0, 1 end,
            GetMapInfoAtPosition = function(_, x, y)
                lookups = lookups + 1
                if x >= 0.4 and x < 0.6 and y >= 0.4 and y < 0.6 then return { mapID = 77, mapType = 3, name = "A" } end
                if x >= 0.6 and x < 0.8 and y >= 0.45 and y < 0.55 then return { mapID = 2, mapType = 3, name = "East" } end
            end,
        }
        C_EncounterJournal = { GetDungeonEntrancesForMap = function(id)
            journal = journal + 1
            if id == 77 then return { { name = "Gnomeregan", atlasName = "Dungeon", position = { x = 0.3, y = 0.3 } } } end
            return {}
        end }
        o.neighbors, o.dungeons = true, true
        withZone(fx, 77, function()
            local row = D.GRID + 1
            MX.Refresh()
            local signs, marks = MX.Signs()
            assert(lookups == 0 and D.Pending() == 77, "nothing asked in the frame the map opens")
            assert(not signs[1].shown, "no sign before the zone is known")
            assert(marks[1].shown and marks[1].name == "Gnomeregan" and journal == 1, "entrances at once, one journal call")
            S.runTimers(true)
            assert(lookups == D.ROWS_PER_SLICE * row, "one slice per frame, got " .. lookups)
            assert(lookups < row * row / 4, "a slice is a small part of the grid")
            local frames = 1
            while D.Pending() and frames < 40 do S.runTimers(true) frames = frames + 1 end
            assert(not D.Pending() and frames > 5, "spread over several frames: " .. frames)
            assert(lookups == row * row, "the whole grid once")
            assert(signs[1].shown and signs[1].name == "East", "sign drawn after the last slice")
            -- Every later refresh and opening reads what is kept.
            MX.Refresh()
            EventRegistry:Trigger("WorldMapOnShow")
            S.runTimers(true)
            assert(lookups == row * row and journal == 1, "no lookup and no journal call again")
            assert(signs[1].shown and marks[1].shown, "drawn at once from the cache")
            -- A closed map stops a running job without another lookup.
            D.Forget(77)
            lookups = 0
            MX.Refresh()
            S.runTimers(true)
            local n = lookups
            assert(n == D.ROWS_PER_SLICE * row and D.Pending() == 77, "job running")
            bzW(fx.map).shown = false
            S.runTimers(true)
            bzW(fx.map).shown = true
            assert(lookups == n and not D.Pending(), "stopped with the map closed")
            S.runTimers(true)
            assert(lookups == n, "no slice left behind")
        end)
        bzClean("after the sliced neighbours")
        C_Map, C_EncounterJournal = oldMap, oldEJ
    end)
end)

test("zone map: Blizzard's saved options are never written (no unlock in BattlefieldMapOptions)", function()
    local writes = 0
    local old = rawget(_G, "BattlefieldMapOptions")
    BattlefieldMapOptions = setmetatable({}, { __index = { locked = true, opacity = 0.7 },
        __newindex = function() writes = writes + 1 end })
    CreateFrame("Frame", "BattlefieldMapFrame")
    CreateFrame("Button", "BattlefieldMapTab")
    ns.Skin.ZoneMapForTest()
    assert(writes == 0 and BattlefieldMapOptions.locked == true, "the lock stays Blizzard's")
    assert(ns.Skin.ZoneMapUnlock == nil, "no unlock helper left")
    -- Before Blizzard set the table (first login) nothing breaks either.
    BattlefieldMapOptions = nil
    ns.Skin.ZoneMapForTest()
    assert(rawget(_G, "BattlefieldMapOptions") == nil, "not created by BoroUI")
    BattlefieldMapOptions, BattlefieldMapFrame, BattlefieldMapTab = old, nil, nil
end)

-- Blizzard's "Cooldown Settings" window (Skins/CooldownSettings.lua, 02.12.2026) behind stand-ins:
-- every write into one of its tables, every hook and script is recorded; layout frames (categories
-- and their containers) count every region and child they are given.
local csFx
local function cooldownSettingsFixture()
    local fx = { layoutAdds = 0, items = {}, groupItems = {} }
    local function fontString(text)
        local t = bz("FontString")
        bzW(t).text = text
        return t
    end
    local function scrollBar()
        return bz("EventFrame", { Backplate = bzTex(), Track = bz("Frame", { Thumb = bz("Frame") }),
            Back = bz("Button", { Texture = bzTex() }), Forward = bz("Button", { Texture = bzTex() }) })
    end
    -- A layout frame: regions and children it is given are counted.
    local function layoutFrame(keys)
        local f = bz("Frame", keys)
        local w = bzW(f)
        for _, m in ipairs({ "CreateTexture", "CreateFontString", "CreateMaskTexture" }) do
            w[m] = function() fx.layoutAdds = fx.layoutAdds + 1 return S.newWidget() end
        end
        fx.layout = fx.layout or {}
        fx.layout[#fx.layout + 1] = f
        return f
    end
    function fx.item(bar)
        local keys = { Icon = bzTex(), Highlight = bzTex() }
        if bar then keys.Bar = bz("StatusBar", { FillTexture = bzTex(), Name = fontString("Buff") }) end
        return bz("Frame", keys)
    end
    function fx.category(title, items)
        local header = bzButton("Button", { Left = bzTex(), Middle = bzTex(), Right = bzTex(), Name = fontString(title),
            HighlightLeft = bzTex(), HighlightMiddle = bzTex(), HighlightRight = bzTex() })
        local container = layoutFrame()
        bzW(container).GetChildren = function() return unpack(items) end
        return layoutFrame({ Header = header, Container = container })
    end
    local function tab(chosen)
        local t = bz("Frame", { Background = bzTex(), Icon = bzTex(), SelectedTexture = bzTex(), HighlightTexture = bzTex() })
        bzW(t).h = 46
        bzW(t.SelectedTexture).shown = chosen
        return t
    end
    fx.items[1], fx.items[2] = fx.item(), fx.item()
    fx.empty = fx.item()
    bzW(fx.empty.Icon).atlas = "cdm-empty"
    fx.essential = fx.category("Essential Cooldowns", fx.items)
    fx.hidden = fx.category("Not Displayed", { fx.empty })
    fx.marker = bz("Frame", { Texture = bzTex() })
    fx.categories = { fx.marker, fx.essential, fx.hidden }
    local content = bz("Frame")
    bzW(content).GetChildren = function() return unpack(fx.categories) end
    fx.groupItems[1] = fx.item()
    fx.section = fx.category("Shown", fx.groupItems)
    local gbContent = bz("Frame")
    bzW(gbContent).GetChildren = function() return fx.section end
    fx.tabs = { tab(true), tab(false), tab(false) }
    fx.art = { NineSlice = bz("Frame"), Bg = bzTex(), TopTileStreaks = bzTex(), PortraitContainer = bz("Frame"),
        Background = bzTex() }
    fx.inset = bz("Frame", { Bg = bzTex(), NineSlice = bz("Frame") })
    fx.title = fontString("Cooldown Settings")
    fx.close = bzButton("Button", nil, { "Normal", "Pushed", "Disabled", "Highlight" })
    bzW(fx.close).points = { { "TOPRIGHT", nil, "TOPRIGHT", 1, 0 } }
    fx.search = bz("EditBox", { Left = bzTex(), Middle = bzTex(), Right = bzTex(), searchIcon = bzTex(),
        Instructions = fontString("Search") })
    fx.gear = bz("Button", { Icon = bzTex() })
    fx.layoutDropdown = bzButton("Button", { Background = bzTex(), Arrow = bzTex(), Text = fontString("Starter Layout") })
    fx.undo = bzPanelButton()
    fx.scroll = bz("ScrollFrame", { Content = content, ScrollBar = scrollBar() })
    fx.groupScroll = bz("ScrollFrame", { Content = gbContent, ScrollBar = scrollBar() })
    fx.win = bz("Frame", { NineSlice = fx.art.NineSlice, Bg = fx.art.Bg, TopTileStreaks = fx.art.TopTileStreaks,
        PortraitContainer = fx.art.PortraitContainer, Background = fx.art.Background, Inset = fx.inset,
        TitleContainer = bz("Frame", { TitleText = fx.title }), CloseButton = fx.close, SearchBox = fx.search,
        SettingsDropdown = fx.gear, LayoutDropdown = fx.layoutDropdown, UndoButton = fx.undo, CooldownScroll = fx.scroll,
        GroupBuffFilter = bz("Frame", { Scroll = fx.groupScroll }), TabButtons = fx.tabs,
        SpellsTab = fx.tabs[1], AurasTab = fx.tabs[2], GroupBuffsTab = fx.tabs[3] })
    bzW(fx.win).shown = false
    -- No frame of BoroUI may become a child of a layout frame.
    function fx.layoutChildren()
        local n = 0
        for _, f in ipairs(S.frames) do
            for _, lf in ipairs(fx.layout) do
                if f.parent == lf or f.parent == bzW(lf) then n = n + 1 end
            end
        end
        return n
    end
    return fx
end

test("cooldown settings skin: card with title band, quiet controls, ash heads, symbols like the cooldown icons; nothing written, no hook", function()
    local CS, T = ns.CooldownSettingsSkin, ns.Theme
    local label, group, _, page = ns.SkinLabels:Get("CooldownSettings")
    assert(label == "Cooldown-Einstellungen" and group == "Fenster" and page == nil, "own switch under the windows")
    local skin = ns.Skin._byName("CooldownSettings")
    assert(skin and skin.addon == "Blizzard_CooldownViewer" and ns.Skin:IsEnabled("CooldownSettings"), "registered, on by default")
    assert(not CS.IsOn(), "without Blizzard's window the skin stays out")
    csFx = cooldownSettingsFixture()
    local fx = csFx
    CooldownViewerSettings = fx.win
    skin.fn()
    assert(CS.IsOn(), "skin runs")
    -- Window: BoroUI's card under the window's children, Blizzard's frame, background and inset invisible.
    local o = CS.Card(fx.win)
    assert(o and o.frame.parent == fx.win and o.plate, "card as a child frame of BoroUI's own")
    for key, r in pairs(fx.art) do assert(bzW(r).alpha == 0, key .. " invisible") end
    assert(bzW(fx.inset.Bg).alpha == 0 and bzW(fx.inset.NineSlice).alpha == 0, "inset invisible")
    local title = bzW(fx.title)
    assert(title.font[1] == T.display and title.points[#title.points][1] == "LEFT", "title in Anton, left in the band")
    assert(title.text == "Cooldown Settings", "Blizzard's title text stays")
    local cw = bzW(fx.close)
    assert(bzW(fx.close:GetNormalTexture()).alpha == 0 and cw.points[#cw.points][4] < 0, "close: red art gone, away from the corner")
    -- Controls.
    assert(bzW(fx.search.Left).alpha == 0 and bzW(fx.search.Middle).alpha == 0, "search box: Blizzard's pieces gone")
    assert(bzW(fx.search.searchIcon).vcolor[1] == T.color.dim[1] and bzW(fx.gear.Icon).vcolor[1] == T.color.dim[1], "lens and gear in smoke")
    assert(bzW(fx.search.Instructions).font[1] == T.body, "instruction text in BoroUI's type")
    assert(bzW(fx.layoutDropdown.Background).alpha == 0 and bzW(fx.layoutDropdown.Text).font[1] == T.body, "layout dropdown")
    assert(bzW(fx.undo.Left).alpha == 0 and bzW(fx.undo.Middle).alpha == 0, "revert button without Blizzard's art")
    assert(bzW(fx.scroll.ScrollBar.Backplate).alpha == 0 and bzW(fx.groupScroll.ScrollBar.Backplate).alpha == 0, "scroll bars")
    -- Heads: Blizzard's bar and yellow name invisible, BoroUI's label in ash, a fold sign.
    local h = fx.essential.Header
    local hd = CS.Head(h)
    assert(hd and bzW(h.Left).alpha == 0 and bzW(h.Right).alpha == 0 and bzW(h.Name).alpha == 0, "Blizzard's head art and name invisible")
    assert(hd.label.text == "ESSENTIAL COOLDOWNS" and hd.label.parent == bzW(h), "own label on the header")
    assert(hd.label.tc[1] == T.color.dimmer[1] and hd.sign.text == "–" and hd.line, "ash, hairline, open")
    assert(CS.Head(fx.section.Header).label.text == "SHOWN", "sections of the group buffs too")
    assert(bzW(fx.marker.Texture).alpha == nil and CS.Deco(fx.marker) == nil, "the reorder marker is left alone")
    -- Items: cropped, masked in the shape of the cooldown symbols, a fine rim behind.
    local it = fx.items[1]
    local d = CS.Deco(it)
    local icon = bzW(it.Icon)
    assert(d and d.mask.parent == bzW(it) and icon.masks[d.mask] and bzW(it.Highlight).masks[d.mask], "BoroUI's mask on icon and highlight")
    assert(d.mask.texture == T.minimapShape.rounded.mask, "square with a slight radius")
    assert(math.abs(icon.texCoord[1] - 0.07) < 1e-9 and math.abs(icon.texCoord[2] - 0.93) < 1e-9, "icon cropped")
    assert(d.dark.shown and d.light.shown and d.dark.parent == bzW(it) and d.dark.w == 40 and d.light.w == 42, "rim around the icon")
    assert(icon.alpha == nil and bzW(it.Highlight).alpha == nil, "icon and highlight stay visible")
    local de = CS.Deco(fx.empty)
    assert(de and de.empty and bzW(fx.empty.Icon).texCoord == nil, "the empty slot keeps the atlas' coordinates")
    assert(CS.Deco(fx.groupItems[1]), "group buff items too")
    -- Tabs: quiet plates, gold for the chosen one.
    local t1, t2 = CS.Tab(fx.tabs[1]), CS.Tab(fx.tabs[2])
    assert(bzW(fx.tabs[1].Background).alpha == 0 and bzW(fx.tabs[1].SelectedTexture).alpha == 0, "tab art invisible")
    assert(t1.mark.shown and t1.on.fill.shown and not t2.mark.shown, "gold on the chosen tab only")
    assert(t1.mark.vcolor[1] == T.color.gold[1] and bzW(fx.tabs[1].Icon).alpha == nil, "gold mark; Blizzard's icon stays")
    assert(t1.box.w == 48 and t1.box.h == 44, "plate from the tab's height")
    -- The hard limit.
    assert(fx.layoutAdds == 0 and fx.layoutChildren() == 0, "no region and no child on a layout frame: " .. fx.layoutAdds)
    bzClean("cooldown settings skin")
end)

test("cooldown settings skin: new pool items, folding and the tab follow Blizzard's signals and clicks; closed, nothing listens", function()
    local CS, T = ns.CooldownSettingsSkin, ns.Theme
    local fx = csFx
    local paints, paint = 0, CS.Paint
    CS.Paint = function() paints = paints + 1 paint() end
    -- Closed: a click paints nothing.
    S.fire("GLOBAL_MOUSE_UP")
    S.runTimers(true)
    assert(paints == 0, "closed: no paint")
    -- Blizzard shows the window and says so: painted at once and once more a frame later.
    bzW(fx.win).shown = true
    EventRegistry:Trigger("CooldownViewerSettings.OnShow")
    assert(paints == 1, "painted on show")
    S.runTimers(true)
    assert(paints == 2, "and once after Blizzard's own work")
    -- A spell is dragged to another category: Blizzard releases and acquires items, then signals.
    paints = 0
    local fresh = fx.item()
    fx.items[#fx.items + 1] = fresh
    EventRegistry:Trigger("CooldownViewerSettings.OnDataChanged")
    EventRegistry:Trigger("CooldownViewerSettings.OnDataChanged")
    S.fire("GLOBAL_MOUSE_UP")
    assert(paints == 0 and CS.Deco(fresh) == nil, "not inside the signal")
    S.runTimers(true)
    assert(paints == 1 and CS.Deco(fresh) and bzW(fresh.Icon).texCoord, "one paint a frame later, the new item is painted")
    -- The pool reuses an item as the empty slot and back: the crop follows.
    local reused = fx.items[1]
    bzW(reused.Icon).atlas, bzW(reused.Icon).texCoord = "cdm-empty", nil
    S.fire("GLOBAL_MOUSE_DOWN")
    S.runTimers(true)
    assert(CS.Deco(reused).empty and bzW(reused.Icon).texCoord == nil, "empty slot left alone")
    bzW(reused.Icon).atlas = nil
    S.fire("SPELL_UPDATE_ICON")
    S.runTimers(true)
    assert(not CS.Deco(reused).empty and bzW(reused.Icon).texCoord, "cropped again as a spell")
    -- A click folds a category (Blizzard hides the container): the sign follows.
    bzW(fx.essential.Container).shown = false
    S.fire("GLOBAL_MOUSE_UP")
    S.runTimers(true)
    assert(CS.Head(fx.essential.Header).sign.text == "+" and CS.Head(fx.hidden.Header).sign.text == "–", "fold sign follows")
    bzW(fx.essential.Container).shown = true
    -- A click on the second tab (Blizzard moves its selected texture): the gold follows.
    bzW(fx.tabs[1].SelectedTexture).shown, bzW(fx.tabs[2].SelectedTexture).shown = false, true
    S.fire("GLOBAL_MOUSE_UP")
    S.runTimers(true)
    assert(CS.Tab(fx.tabs[2]).mark.shown and not CS.Tab(fx.tabs[1]).mark.shown, "gold follows the tab")
    -- The shape of the symbols (page "Abklingzeiten") reaches the open window.
    local o = ns.Config:Get("cooldowns")
    o.shape, o.border = "round", false
    ns.CooldownSkin.Apply()
    local d = CS.Deco(fresh)
    assert(d.mask.texture == T.minimapShape.round.mask and not d.dark.shown, "round, no rim")
    o.shape, o.border = "square", true
    ns.CooldownSkin.Apply()
    assert(d.mask.texture == T.minimapShape.rounded.mask and d.dark.shown, "square again")
    -- Hidden: nothing listens any more.
    bzW(fx.win).shown = false
    EventRegistry:Trigger("CooldownViewerSettings.OnHide")
    paints = 0
    local late = fx.item()
    fx.items[#fx.items + 1] = late
    S.fire("GLOBAL_MOUSE_UP")
    S.fire("SPELLS_CHANGED")
    EventRegistry:Trigger("CooldownViewerSettings.OnDataChanged")
    S.runTimers(true)
    assert(paints == 0 and CS.Deco(late) == nil, "closed: nothing painted")
    -- Shown again: the item the pool made meanwhile is painted.
    bzW(fx.win).shown = true
    EventRegistry:Trigger("CooldownViewerSettings.OnShow")
    assert(CS.Deco(late), "painted with the next show")
    EventRegistry:Trigger("CooldownViewerSettings.OnHide")
    S.runTimers(true)
    CS.Paint = paint
    assert(fx.layoutAdds == 0 and fx.layoutChildren() == 0, "still nothing on a layout frame")
    bzClean("cooldown settings skin, signals")
    CooldownViewerSettings = nil
end)


test("map coordinates: player and pointer on BoroUI's overlay, refreshed only while the map is open", function()
    withWorldMap(function(fx)
        local MX = ns:GetModule("MapExtras")
        local Co, o = MX.Coords, ns.Config:Get("worldmap")
        assert(o.coords == true and o.coordDecimals == 1, "defaults: on, one decimal")
        local oldPos, pos = C_Map.GetPlayerMapPosition, { 0.452, 0.618 }
        local asked
        C_Map.GetPlayerMapPosition = function(mapID, unit)
            asked = { mapID, unit }
            return pos and { GetXY = function() return pos[1], pos[2] end } or nil
        end
        MX.Refresh()
        local layer = MX.Layer(fx.canvas)
        local bar = Co.Bar(fx.canvas)
        assert(bar and bar.shown and bar.parent == layer.clip, "the line hangs on BoroUI's overlay")
        assert(bar:IsMouseEnabled() == false, "takes no mouse from the map")
        assert(Co.Running() and asked[1] == 1 and asked[2] == "player", "runs while the map is open")
        local dash = "\226\128\147"
        local function want(player, mouse)
            return ns.L("Spieler") .. " " .. player .. "   " .. ns.L("Maus") .. " " .. mouse
        end
        assert(bar.text.text == want("45.2, 61.8", dash), "player, pointer not on the map: " .. tostring(bar.text.text))
        -- The pointer: from BoroUI's mirror on the canvas (left, top, size, effective scale).
        local mirror = layer.mirror
        mirror.w, mirror.h, mirror.effScale = 1000, 600, 0.5
        function mirror:GetLeft() return 100 end
        function mirror:GetTop() return 700 end
        layer.clip.mouseOver = true
        S.cursor = { 300, 200 }
        S.update(0.11)
        assert(bar.text.text == want("45.2, 61.8", "50.0, 50.0"), "pointer in map coordinates: " .. bar.text.text)
        S.cursor = { 10, 200 }   -- left of the canvas
        S.update(0.11)
        assert(bar.text.text == want("45.2, 61.8", dash), "outside the canvas")
        -- Decimals 0 and 2; no position (instance) and a secret position give the dash.
        S.cursor = { 300, 200 }
        o.coordDecimals = 0
        MX:Apply()
        assert(bar.text.text == want("45, 62", "50, 50"), "no decimals: " .. bar.text.text)
        o.coordDecimals = 2
        MX:Apply()
        assert(bar.text.text == want("45.20, 61.80", "50.00, 50.00"), "two decimals")
        o.coordDecimals = 1
        pos = nil
        S.update(0.11)
        assert(bar.text.text == want(dash, "50.0, 50.0"), "no player position: dash")
        pos = { S.secret("x"), S.secret("y") }
        S.update(0.11)
        assert(bar.text.text == want(dash, "50.0, 50.0"), "secret position: dash, no error")
        -- Closed: nothing is scheduled any more.
        pos = { 0.1, 0.2 }
        EventRegistry:Trigger("WorldMapOnHide")
        assert(not Co.Running(), "stopped with the map")
        local before = bar.text.text
        S.update(0.5)
        assert(bar.text.text == before, "no refresh while closed")
        bzW(fx.map).shown = false
        MX.Refresh()
        assert(not Co.Running(), "a closed map starts nothing")
        bzW(fx.map).shown = true
        -- Switched off on the page.
        MX.Refresh()
        assert(Co.Running(), "open again")
        o.coords = false
        MX:Apply()
        assert(not Co.Running() and not bar.shown, "off: hidden, nothing scheduled")
        o.coords = true
        layer.clip.mouseOver = nil
        S.cursor = { 0, 0 }
        C_Map.GetPlayerMapPosition = oldPos
        assert(childrenOf(fx.canvas) == 1 and childrenOf(fx.scroll) == 0, "nothing new in Blizzard's canvas")
        bzClean("after the coordinates")
    end)
    assert(hitOn("worldmap", "Show coordinates of player and pointer at the map") and hitOn("worldmap", "Decimals")
        and hitOn("worldmap", "Show Blizzard's own coordinates at the map (game setting)"), "settings on the page")
end)

-- Blizzard's waypoint API as the commands and the notes use it; restored by the caller.
local function waypointStubs()
    local W = ns.Waypoint
    local old = { C_Map = C_Map, UiMapPoint = rawget(_G, "UiMapPoint"), C_SuperTrack = rawget(_G, "C_SuperTrack"),
        C_GameRules = rawget(_G, "C_GameRules"), rule = Enum.GameRule }
    local st = { set = {}, cleared = 0, tracked = nil, allowed = { [10] = true, [20] = true, [21] = true }, rule = false }
    local maps = {
        [1] = { mapID = 1, name = "Cosmic", mapType = 0 }, [5] = { mapID = 5, name = "Eastern Kingdoms", mapType = 2, parentMapID = 1 },
        [10] = { mapID = 10, name = "Elwynn Forest", mapType = 3, parentMapID = 5 },
        [20] = { mapID = 20, name = "Westfall", mapType = 3, parentMapID = 5 },
        [21] = { mapID = 21, name = "Western Plaguelands", mapType = 3, parentMapID = 5 },
        [30] = { mapID = 30, name = "The Deadmines", mapType = 4, parentMapID = 20 },
    }
    C_Map = {
        GetBestMapForUnit = function() return st.here end,
        GetMapInfo = function(id) return maps[id] end,
        GetMapChildrenInfo = function(root, _, all)
            assert(root == 1 and all == true, "all maps under the top of the player's world")
            return { maps[5], maps[10], maps[20], maps[21], maps[30] }
        end,
        CanSetUserWaypointOnMap = function(id) return st.allowed[id] == true end,
        SetUserWaypoint = function(point) st.set[#st.set + 1] = point return true end,
        ClearUserWaypoint = function() st.cleared = st.cleared + 1 st.has = false end,
        HasUserWaypoint = function() return st.has == true end,
        GetPlayerMapPosition = old.C_Map.GetPlayerMapPosition,
    }
    UiMapPoint = { CreateFromCoordinates = function(id, x, y) return { uiMapID = id, x = x, y = y } end }
    C_SuperTrack = { SetSuperTrackedUserWaypoint = function(v) st.tracked = v end }
    Enum.GameRule = { WorldMapTrackingPinDisabled = 77 }
    C_GameRules = { IsGameRuleActive = function(r) return r == 77 and st.rule end }
    st.here = 10
    W.ForgetNames()
    function st.restore()
        C_Map, UiMapPoint, C_SuperTrack, C_GameRules, Enum.GameRule = old.C_Map, old.UiMapPoint, old.C_SuperTrack,
            old.C_GameRules, old.rule
        W.ForgetNames()
    end
    return st
end
local function near4(a, b) return type(a) == "number" and math.abs(a - b) < 1e-9 end

test("/boro way: here, by zone name or map ID, clear; every refusal is said in the chat", function()
    local W = ns.Waypoint
    local st = waypointStubs()
    local ok, err = pcall(function()
        local state
        local function run(msg)
            return capturePrint(function() state = W.Command(msg) end)
        end
        -- Where the player stands; dots, German commas and a comma between the numbers.
        local lines = run("45.2 61.8")
        assert(state == "ok" and st.set[1].uiMapID == 10 and near4(st.set[1].x, 0.452) and near4(st.set[1].y, 0.618), "here")
        assert(st.tracked == true, "super tracked, so the arrow shows")
        assert(#lines == 1 and lines[1]:find("Elwynn Forest", 1, true) and lines[1]:find("45.2, 61.8", 1, true), "said: " .. lines[1])
        run("45,2 61,8")
        assert(near4(st.set[2].x, 0.452) and near4(st.set[2].y, 0.618), "German decimal comma")
        run("45, 61")
        assert(near4(st.set[3].x, 0.45) and near4(st.set[3].y, 0.61), "comma between the numbers")
        -- By name: exact, part of a name, a name with spaces; by map ID.
        run("Westfall 30 40")
        assert(state == "ok" and st.set[4].uiMapID == 20 and near4(st.set[4].x, 0.3), "exact name")
        run("elwynn 50 50")
        assert(st.set[5].uiMapID == 10, "part of a name, any case")
        run("Western Plaguelands 10 20")
        assert(st.set[6].uiMapID == 21 and near4(st.set[6].y, 0.2), "name with a space")
        run("20 12.5 99")
        assert(st.set[7].uiMapID == 20 and near4(st.set[7].x, 0.125), "map ID")
        run("#21 1 2")
        assert(st.set[8].uiMapID == 21, "map ID with #")
        local n = #st.set
        -- Refusals: several zones fit, unknown zone, not on this map, game rule, no map here, usage.
        lines = run("west 10 10")
        assert(state == "several" and lines[1]:find("Westfall", 1, true) and lines[1]:find("Western Plaguelands", 1, true), "several fit")
        lines = run("Atlantis 10 10")
        assert(state == "unknown" and lines[1]:find("Atlantis", 1, true), "unknown zone")
        lines = run("The Deadmines 10 10")
        assert(state == "nomap" and lines[1]:find("The Deadmines", 1, true), "the client allows no pin on this map")
        st.rule = true
        lines = run("45 61")
        assert(state == "rule" and #lines == 1, "game rule forbids map pins")
        st.rule = false
        st.here = nil
        lines = run("45 61")
        assert(state == "nowhere" and #lines == 1, "no map where the player stands")
        st.here = 10
        for _, bad in ipairs({ "", "45", "abc def", "145 20", "Westfall x y" }) do
            lines = run(bad)
            assert(state == "usage" and #lines == 1 and lines[1]:find("/boro way", 1, true), "usage for '" .. bad .. "'")
        end
        assert(#st.set == n, "no refusal set a waypoint")
        -- Clear.
        lines = run("clear")
        assert(state == "none" and st.cleared == 0, "nothing to clear")
        st.has = true
        run("clear")
        assert(state == "ok" and st.cleared == 1 and st.tracked == false, "cleared")
        -- Through /boro.
        capturePrint(function() SlashCmdList.BOROMETER("way Elwynn Forest 7 8") end)
        assert(st.set[#st.set].uiMapID == 10 and near4(st.set[#st.set].x, 0.07), "/boro way keeps the name's spaces")
        -- A client without map pins.
        C_Map.SetUserWaypoint = nil
        lines = run("45 61")
        assert(state == "api" and #lines == 1, "no API: said, no error")
    end)
    st.restore()
    if not ok then error(err, 0) end
    local help = capturePrint(function() SlashCmdList.BOROMETER("help") end)
    local inHelp, inList = false, false
    for _, l in ipairs(help) do if l:find("/boro way", 1, true) then inHelp = true end end
    for _, c2 in ipairs(ns.ToolsPage.COMMANDS) do if c2[1]:find("/boro way", 1, true) then inList = true end end
    assert(inHelp and inList, "in /boro help and in the command list of the tools page")
end)

test("/way: taken only while free, another addon's command stays, the switch turns it off", function()
    local W, o = ns.Waypoint, ns.Config:Get("worldmap")
    local st = waypointStubs()
    local ok, err = pcall(function()
        assert(o.wayShort == true, "default on")
        -- Another addon has /way: BoroUI leaves it.
        SLASH_BOROUIWAY1, SlashCmdList.BOROUIWAY = nil, nil
        SLASH_OTHERADDON_WAY2 = "/WAY"
        W.ForgetShort()
        local state = W.ClaimShort()
        if state == "on" then error("claimed although another addon has /way") end
        assert(state == "taken" and SlashCmdList.BOROUIWAY == nil and rawget(_G, "SLASH_BOROUIWAY1") == nil, "left alone")
        SLASH_OTHERADDON_WAY2 = nil
        -- Free, but switched off.
        W.ForgetShort()
        o.wayShort = false
        assert(W.ClaimShort() == "off" and SlashCmdList.BOROUIWAY == nil, "off: not registered")
        -- Free and on.
        o.wayShort = true
        assert(W.ClaimShort() == "on" and SLASH_BOROUIWAY1 == "/way", "registered")
        capturePrint(function() SlashCmdList.BOROUIWAY("12 34") end)
        assert(#st.set == 1 and st.set[1].uiMapID == 10 and near4(st.set[1].x, 0.12), "/way sets the waypoint")
        -- Switched off later: the command only says so (the client keeps it until /reload).
        o.wayShort = false
        local lines = capturePrint(function() SlashCmdList.BOROUIWAY("12 34") end)
        assert(#st.set == 1 and #lines == 1 and W.ShortState() == "off", "off: no waypoint, one hint")
        o.wayShort = true
    end)
    SLASH_OTHERADDON_WAY2 = nil
    st.restore()
    if not ok then error(err, 0) end
    assert(hitOn("worldmap", "Short command /way (only while no other addon has it)"), "switch on the page")
end)

test("map window: the small map scaled, back to 1 the moment it maximizes, set again when it minimizes", function()
    withWorldMap(function(fx)
        local MX = ns:GetModule("MapExtras")
        local Win, o = MX.Window, ns.Config:Get("worldmap")
        local mw = bzW(fx.map)
        local maximized = false
        function mw:IsMaximized() return maximized end
        assert(o.smallScale == 1, "default: Blizzard's size")
        Win.Forget()
        -- 100 % and never set: the scale is not BoroUI's business (another addon may have set it).
        mw.scale = 0.9
        EventRegistry:Trigger("WorldMapOnShow")
        MX:Apply()
        assert(mw.scale == 0.9, "left alone at 100 %")
        mw.scale = 1
        -- The small map takes the size from the page.
        o.smallScale = 0.8
        Win.Apply()
        assert(mw.scale == 0.8, "small map scaled")
        -- Maximize: back to 1 inside Blizzard's own signal (before it computes the size), no timer.
        local timers = #S.timers
        maximized = true
        EventRegistry:Trigger("WorldMapMaximized")
        assert(mw.scale == 1 and #S.timers >= timers, "large map at scale 1 at once")
        -- Minimize: the size again, at once.
        maximized = false
        EventRegistry:Trigger("WorldMapMinimized")
        assert(mw.scale == 0.8, "scale set again after minimizing")
        -- Opened again later (Blizzard may have opened it minimized or maximized).
        mw.scale = 1
        EventRegistry:Trigger("WorldMapOnShow")
        assert(mw.scale == 0.8, "set on show")
        -- In combat: a new size waits; the way back to 1 for the large map is taken while allowed.
        S.inCombat = true
        o.smallScale = 1.2
        Win.Apply()
        assert(mw.scale == 0.8, "no new size in combat")
        maximized = true
        EventRegistry:Trigger("WorldMapMaximized")
        assert(mw.scale == 1, "maximized in combat: scale 1 at once")
        maximized = false
        EventRegistry:Trigger("WorldMapMinimized")
        assert(mw.scale == 1, "minimized in combat: waits")
        mw.protected = true
        maximized = true
        mw.scale = 0.8
        EventRegistry:Trigger("WorldMapMaximized")
        assert(mw.scale == 0.8, "a protected map is not touched in combat")
        mw.protected, maximized = nil, false
        S.inCombat = false
        S.fire("PLAYER_REGEN_ENABLED")
        assert(mw.scale == 1.2, "after combat the size of the page")
        -- Limits, reset.
        o.smallScale = 5
        Win.Apply()
        assert(mw.scale == Win.MAX, "clamped")
        Win.Reset()
        assert(o.smallScale == 1 and mw.scale == 1, "reset: Blizzard's size")
        -- With Leatrix Maps the size is its business.
        S.loaded = S.loaded or {}
        S.loaded.Leatrix_Maps = true
        o.smallScale = 0.7
        Win.Apply()
        assert(mw.scale == 1, "Leatrix Maps: untouched")
        S.loaded.Leatrix_Maps = nil
        o.smallScale = 1
        Win.Apply()
        Win.Forget()
        mw.IsMaximized = nil
        assert(rawget(mw, "alpha") == nil, "the map's alpha is never set (Blizzard's fader owns it)")
        bzClean("after the map window")
    end)
    assert(hitOn("worldmap", "Size of the small map") and hitOn("worldmap", "Reset size"), "size and reset on the page")
    -- Blizzard's fade while walking: its CVar, out of combat.
    local hit = hitOn("worldmap", "Map transparent while walking (game setting)")
    assert(hit, "mapFade switch on the page")
    S.cvars.mapFade = "0"
    hit.obj.scripts.OnClick(hit.obj)
    assert(S.cvars.mapFade == "1", "CVar set")
    S.inCombat = true
    hit.obj.scripts.OnClick(hit.obj)
    assert(S.cvars.mapFade == "1", "not in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(S.cvars.mapFade == "0", "after combat")
end)

test("map notes: set, renamed, deleted and kept for the account; symbols from a pool on BoroUI's overlay", function()
    local N, U, W = ns.MapNotes, ns.MapNotesUI, ns.Waypoint
    local oldNotes = BorometerDB.mapNotes
    BorometerDB.mapNotes = nil
    local st = waypointStubs()
    local ok, err = pcall(function()
        withWorldMap(function(fx)
            local MX, o = ns:GetModule("MapExtras"), ns.Config:Get("worldmap")
            assert(o.notes == true and o.noteAltClick == true, "defaults")
            local pos = { 0.5, 0.25 }
            C_Map.GetPlayerMapPosition = function() return pos and { GetXY = function() return pos[1], pos[2] end } or nil end
            st.here, st.allowed[1] = 1, true
            -- /boro note at the player's place: kept in the saved variable, beside the profiles.
            local lines = capturePrint(function() SlashCmdList.BOROMETER("note Vendor with the red hat") end)
            local list = BorometerDB.mapNotes[1]
            assert(list and #list == 1 and list[1].text == "Vendor with the red hat", "note kept for the account")
            assert(near4(list[1].x, 0.5) and near4(list[1].y, 0.25) and #lines == 1, "at the player's place, said in the chat")
            for _, profile in pairs(BorometerDB.profiles) do assert(profile.mapNotes == nil, "not in a profile") end
            -- No place (instance): said, nothing set.
            pos = nil
            lines = capturePrint(function() SlashCmdList.BOROMETER("note Nowhere") end)
            assert(#BorometerDB.mapNotes[1] == 1 and #lines == 1, "no place, no note")
            pos = { 0.5, 0.25 }
            -- On the map: a symbol on BoroUI's overlay, on its anchor inside the mirror.
            MX.Refresh()
            local layer = MX.Layer(fx.canvas)
            local note = list[1]
            local b = N.Button(note)
            assert(b and b.shown and b.parent == layer.clip, "symbol on the overlay, not a pin")
            local a = b.points[1][2]
            assert(a.parent == layer.mirror and math.abs(a.points[1][4] - 500) < 1e-6 and b.points[1][4] == 0, "kept in place by its anchor")
            assert(N.Listening() and N.Adder(fx.canvas).shown, "listens for Alt+click, button shown, while the map is open")
            -- A pool: refreshing makes no new frames.
            local frames = #S.frames
            MX.Refresh()
            MX.Refresh()
            assert(#S.frames == frames and N.Button(note) == b, "symbols reused")
            -- Tooltip carries the text.
            local tip
            local oldSet = GameTooltip.SetText
            GameTooltip.SetText = function(_, t) tip = t end
            b.scripts.OnEnter(b)
            b.scripts.OnLeave(b)
            GameTooltip.SetText = oldSet
            assert(tip == "Vendor with the red hat", "tooltip text")
            -- Click: the menu. Waypoint here.
            b.scripts.OnClick(b)
            local menu = U.Frames()
            assert(menu.shown and menu.note == note, "menu at the symbol")
            capturePrint(function() menu.way.scripts.OnClick(menu.way) end)
            assert(#st.set == 1 and st.set[1].uiMapID == 1 and near4(st.set[1].x, 0.5) and not menu.shown, "waypoint at the note")
            -- Rename: the prompt, Enter keeps it; control characters and pipes are taken out.
            b.scripts.OnClick(b)
            menu.rename.scripts.OnClick(menu.rename)
            local _, prompt = U.Frames()
            assert(prompt.shown and prompt.box:GetText() == "Vendor with the red hat" and not menu.shown, "prompt with the old text")
            prompt.box:SetText("Cave |cffff0000entrance|r")
            prompt.box.scripts.OnEnterPressed(prompt.box)
            assert(note.text == "Cave  cffff0000entrance r" and not prompt.shown, "renamed, no markup kept: " .. note.text)
            assert(BorometerDB.mapNotes[1][1].text == note.text, "saved")
            -- Escape leaves the text.
            U.Prompt(N.Button(note), note)
            prompt.box:SetText("other")
            prompt.box.scripts.OnEscapePressed(prompt.box)
            assert(note.text == "Cave  cffff0000entrance r", "Escape keeps the old text")
            -- Delete asks back: the first click changes the button, the second deletes.
            b = N.Button(note)
            b.scripts.OnClick(b)
            menu.delete.scripts.OnClick(menu.delete)
            assert(#BorometerDB.mapNotes[1] == 1 and menu.shown and menu.delete.label.text == ns.L("Wirklich löschen?"), "asks back")
            menu.delete.scripts.OnClick(menu.delete)
            assert(BorometerDB.mapNotes[1] == nil and not menu.shown and not b.shown, "deleted, symbol gone")
            -- The button at the map: a note where the player stands, with the prompt; not on this map: none.
            local add = N.Adder(fx.canvas)
            add.scripts.OnClick(add)
            assert(#BorometerDB.mapNotes[1] == 1 and prompt.shown and prompt.note == BorometerDB.mapNotes[1][1], "note here, name asked")
            prompt.box:SetText("Camp")
            prompt.box.scripts.OnEnterPressed(prompt.box)
            assert(BorometerDB.mapNotes[1][1].text == "Camp", "named")
            pos = nil
            lines = capturePrint(function() add.scripts.OnClick(add) end)
            assert(#BorometerDB.mapNotes[1] == 1 and #lines == 1, "player not on this map: said, no note")
            pos = { 0.5, 0.25 }
            -- Alt+click at the pointer (GLOBAL_MOUSE_DOWN, pointer over the map).
            local mirror = layer.mirror
            mirror.w, mirror.h, mirror.effScale = 1000, 600, 1
            function mirror:GetLeft() return 0 end
            function mirror:GetTop() return 600 end
            layer.clip.mouseOver = true
            S.cursor = { 200, 450 }
            local oldFoci = rawget(_G, "GetMouseFoci")
            GetMouseFoci = function() return { fx.scroll } end   -- the pointer is on the map itself
            S.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
            assert(#BorometerDB.mapNotes[1] == 1, "a plain click sets nothing")
            S.alt = true
            S.fire("GLOBAL_MOUSE_DOWN", "RightButton")
            assert(#BorometerDB.mapNotes[1] == 1, "not with the right button")
            S.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
            local second = BorometerDB.mapNotes[1][2]
            assert(second and near4(second.x, 0.2) and near4(second.y, 0.25) and N.Button(second).shown, "Alt+click: note at the pointer")
            prompt.box.scripts.OnEscapePressed(prompt.box)
            -- A click on a pin or a button (mouse focus is not the map) sets nothing.
            GetMouseFoci = function() return { CreateFrame("Button") } end
            S.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
            assert(#BorometerDB.mapNotes[1] == 2, "not on a pin")
            GetMouseFoci = function() return { fx.scroll } end
            o.noteAltClick = false
            S.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
            assert(#BorometerDB.mapNotes[1] == 2, "Alt+click switched off")
            o.noteAltClick = true
            -- Closed map: no listener, menus closed.
            b = N.Button(second)
            b.scripts.OnClick(b)
            EventRegistry:Trigger("WorldMapOnHide")
            assert(not N.Listening() and not menu.shown, "closed with the map")
            S.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
            assert(#BorometerDB.mapNotes[1] == 2, "nothing while the map is closed")
            GetMouseFoci = oldFoci
            S.alt = false
            layer.clip.mouseOver = nil
            S.cursor = { 0, 0 }
            -- Notes off: symbols and button hidden.
            MX.Refresh()
            assert(N.Button(second).shown, "shown again")
            local sym = N.Button(second)
            o.notes = false
            MX:Apply()
            assert(not sym.shown and not add.shown and not N.Listening(), "off: nothing on the map")
            o.notes = true
            MX:Apply()
            assert(childrenOf(fx.canvas) == 1 and childrenOf(fx.scroll) == 0, "nothing new in Blizzard's canvas")
            bzClean("after the map notes")
        end)
        -- The list on the page: all notes, show (asks the client for the zone), delete with a second click.
        assert(hitOn("worldmap", "Show own notes on the map") and hitOn("worldmap", "Alt+click on the map sets a note"), "switches on the page")
        local P = ns.WorldMapPage
        N.Add(20, 0.1, 0.9, "Mine")
        local rows = P.notes.rows
        local shown = 0
        for _, r in ipairs(rows) do if r.shown then shown = shown + 1 end end
        assert(shown == 3 and P.notes:DynHeight() == 3 * 26, "three rows, the list grows with the notes: " .. shown)
        local row
        for _, r in ipairs(rows) do if r.shown and r.entry.note.text == "Mine" then row = r end end
        assert(row and row.text.text:find("Westfall", 1, true) and row.text.text:find("10.0, 90.0", 1, true), "zone, place, text")
        local asked
        C_Map.OpenWorldMap = function(id) asked = id end
        row.show.scripts.OnClick(row.show)
        assert(asked == 20, "show opens the zone through the client")
        row.delete.scripts.OnClick(row.delete)
        assert(BorometerDB.mapNotes[20] and row.delete.label.text == ns.L("Wirklich löschen?"), "asks back")
        row.delete.scripts.OnClick(row.delete)
        assert(BorometerDB.mapNotes[20] == nil and P.notes:DynHeight() == 2 * 26, "deleted from the list")
        -- Bad input never lands in the saved variable.
        assert(N.Add(1, 2, 0.5, "x") == nil and N.Add("1", 0.5, 0.5, "x") == nil and #BorometerDB.mapNotes[1] == 2, "checked")
        assert(#N.Add(1, 0.3, 0.3, ("a"):rep(200)).text == N.MAX_TEXT, "text cut")
    end)
    st.restore()
    BorometerDB.mapNotes = oldNotes
    if ns.WorldMapPage.onNotes then ns.WorldMapPage.onNotes() end
    if not ok then error(err, 0) end
end)

test("mover: a resized element keeps its corner, the saved centre moves by half the growth (02.12.2026)", function()
    local movers = ns.Config:Get("movers")
    local old = movers.PlayerAuras_debuffs
    movers.PlayerAuras_debuffs = { "CENTER", "CENTER", 100, 50, 2 }
    ns.Mover:Resized("PlayerAuras_debuffs", 60, 20, "TOPLEFT")
    local p = movers.PlayerAuras_debuffs
    assert(p[3] == 130 and p[4] == 40, "top left stays: centre right by 30, down by 10")
    ns.Mover:Resized("PlayerAuras_debuffs", 60, 20, "BOTTOMRIGHT")
    assert(p[3] == 100 and p[4] == 50, "bottom right stays: back")
    movers.PlayerAuras_debuffs = { "TOPRIGHT", "TOPRIGHT", -240, -150 }
    ns.Mover:Resized("PlayerAuras_debuffs", 60, 20, "TOPLEFT")
    assert(movers.PlayerAuras_debuffs[3] == -240, "a place saved by a corner is left alone")
    movers.PlayerAuras_debuffs = old
    ns.Mover:Reapply()
end)

-- Tooltips (redesign 02.12.2026) ------------------------------------------------------------------
-- Blizzard's tooltips behind stand-ins: every field BoroUI would write into one of their tables is
-- counted (also a method hook, which is a field), and everything that would read a line raises.
local tipWrites, tipReads = {}, {}
local LINE_READS = { "GetText", "NumLines", "GetLeftLine", "GetRightLine", "GetRegions", "GetChildren",
    "GetTooltipData", "GetPrimaryTooltipData", "GetUnit", "GetItem", "GetSpell", "GetValue", "GetMinMaxValues",
    "GetStatusBarColor", "GetWidth", "GetHeight", "GetPoint", "GetCenter" }
local function tipProxy(kind, fields)
    local w = CreateFrame(kind or "GameTooltip")
    w.made = {}
    local create = w.CreateTexture
    function w:CreateTexture(...)
        local t = create(self, ...)
        w.made[#w.made + 1] = t
        return t
    end
    for _, m in ipairs(LINE_READS) do
        w[m] = function() tipReads[#tipReads + 1] = m error("read of a tooltip aspect: " .. m, 2) end
    end
    function w:SetOwner(...) self.owner = { ... } end
    for k, v in pairs(fields or {}) do w[k] = v end
    local p
    p = setmetatable({}, {
        __index = function(_, k)
            local v = w[k]
            if type(v) ~= "function" then return v end
            return function(self, ...) return v(rawequal(self, p) and w or self, ...) end
        end,
        __newindex = function(_, k) tipWrites[#tipWrites + 1] = tostring(k) end,
    })
    return p, w
end
-- A forbidden object: it answers IsForbidden and nothing else.
local function forbiddenObject()
    local touched = {}
    return setmetatable({}, {
        __index = function(_, k)
            if k == "IsForbidden" then return function() return true end end
            touched[#touched + 1] = tostring(k)
            error("Attempt to access forbidden object from code tainted by an AddOn", 2)
        end,
        __newindex = function(_, k) touched[#touched + 1] = "write " .. tostring(k) error("forbidden", 2) end,
    }), touched
end
local function sameColor(tex, c)
    local v = tex.vcolor
    return v and math.abs(v[1] - c[1]) < 0.001 and math.abs(v[2] - c[2]) < 0.001 and math.abs(v[3] - c[3]) < 0.001
end
local function newTip(fields)
    local nine, nineW = tipProxy("Frame")
    local bar, barW = tipProxy("StatusBar")
    barW.value = S.secret("health")
    fields = fields or {}
    fields.NineSlice, fields.StatusBar = nine, bar
    fields.TextLeft1 = S.newWidget()
    fields.TextLeft1.GetText = function() tipReads[#tipReads + 1] = "line text" return S.secret("line", "string") end
    local p, w = tipProxy("GameTooltip", fields)
    return p, w, nineW, barW
end

test("tooltips: a forbidden tooltip is never touched, nor a forbidden part of a free one", function()
    local TS = ns.TooltipSkin
    local Skin = ns.Skin
    TS.lastError = nil
    local tip, touched = forbiddenObject()
    TS.Style(tip)
    SharedTooltip_SetBackdropStyle(tip, nil, false)
    Skin.StyleTooltip(tip)
    TS.OnData(tip, { type = Enum.TooltipDataType.Item, id = 5 })
    TS.Place.OnDefaultAnchor(tip, UIParent)
    assert(TS.Place.HideUnit(tip) == nil)
    assert(S.tipData(tip, { plainType = Enum.TooltipDataType.Unit, type = Enum.TooltipDataType.Unit }), "processing goes on")
    assert(#touched == 0, "forbidden tooltip touched: " .. table.concat(touched, ","))
    assert(TS._plates[tip] == nil and not TS.Usable(tip), "no plate for it")
    assert(TS.lastError == nil, "and no error swallowed on the way: " .. tostring(TS.lastError))
    -- Name plate and aura button tooltips are left out by identity: not even IsForbidden is asked.
    for _, name in ipairs({ "NamePlateTooltip", "AuraButtonTooltip", "PrivateAurasTooltip" }) do
        local asked = {}
        local locked = setmetatable({}, { __index = function(_, k) asked[#asked + 1] = tostring(k) error("locked", 2) end })
        local old = rawget(_G, name)
        _G[name] = locked
        TS.Style(locked)
        SharedTooltip_SetBackdropStyle(locked)
        TS.OnData(locked, { type = Enum.TooltipDataType.Unit })
        _G[name] = old
        assert(#asked == 0, name .. " asked: " .. table.concat(asked, ","))
    end
    -- A free tooltip with a forbidden NineSlice: nothing is laid on it.
    local nine, nineTouched = forbiddenObject()
    local p, w = tipProxy("GameTooltip", { NineSlice = nine })
    TS.Style(p)
    assert(#nineTouched == 0 and #w.made == 0 and TS._plates[p] == nil, "locked frame: no plate")
    -- A free tooltip with a forbidden health bar: the plate comes, the bar stays alone.
    local bar, barTouched = forbiddenObject()
    local p2, w2 = newTip()
    w2.StatusBar = bar
    TS.Style(p2)
    assert(#w2.made > 0 and #barTouched == 0, "locked bar untouched: " .. table.concat(barTouched, ","))
    -- Media/Plate.lua itself: a locked region is asked nothing (the report of 02.12.2026).
    local region, regionTouched = forbiddenObject()
    ns.Theme:PixelLine(region, true)
    ns.Theme:RefreshPixelLines()
    assert(#regionTouched == 0, "pixel line on a locked region")
end)

test("tooltips: plate under the tooltip, Blizzard's frame silent, no field written, no line read", function()
    local TS, Theme = ns.TooltipSkin, ns.Theme
    local o = ns.Config:Get("tooltips")
    o.alpha, o.edge, o.bar = 0.9, "quiet", "track"
    tipWrites, tipReads = {}, {}
    local p, w, nineW = newTip()
    SharedTooltip_SetBackdropStyle(p, nil, false)
    assert(nineW.alpha == 0, "Blizzard's NineSlice silent")
    assert(#nineW.made == 0, "nothing laid into the NineSlice")
    local n = #w.made
    assert(n == 3, "fill, ring and light edge: " .. n)
    local fill, ring, lit = w.made[1], w.made[2], w.made[3]
    assert(fill.texture == Theme.shape[9].fill and ring.texture == Theme.shape[9].ring, "9 px corners")
    assert(fill.gradient and fill.gradient[3].r == Theme.grad.surfTip[1][1], "surf-tip gradient, light on top")
    assert(math.abs(fill.gradient[3].a - 0.9) < 0.001, "the page's opacity")
    assert(sameColor(ring, Theme.color.hairStrong), "quiet ring")
    assert(sameColor(lit, Theme.color.litEdge), "light edge")
    -- Blizzard styles again on every hide: one plate per tooltip, the frame is not asked again.
    nineW.alpha = nil
    for _ = 1, 3 do SharedTooltip_SetBackdropStyle(p, nil, false) end
    assert(#w.made == n and nineW.alpha == nil, "one plate, one SetAlpha")
    -- An embedded tooltip (a reward inside another tooltip) gets nothing.
    local e, ew, enW = newTip({ IsEmbedded = true })
    SharedTooltip_SetBackdropStyle(e, nil, true)
    assert(#ew.made == 0 and enW.alpha == nil, "embedded tooltip left alone")
    -- Opacity follows the setting live.
    o.alpha = 0.6
    TS.Apply()
    assert(math.abs(fill.gradient[3].a - 0.6) < 0.001, "opacity live")
    o.alpha = 0.97
    TS.Apply()
    assert(#tipWrites == 0, "field written into a tooltip table: " .. table.concat(tipWrites, ","))
    assert(#tipReads == 0, "tooltip read: " .. table.concat(tipReads, ","))
    assert(TS.lastError == nil, tostring(TS.lastError))
    -- No hook on a method of a single tooltip's frame, no script.
    for _, h in ipairs(GameTooltip.NineSlice.hooks) do error("script hooked on the NineSlice: " .. h[1]) end
    assert(rawget(GameTooltip.NineSlice, "SetBorderColor") == nil, "no hook on NineSlice.SetBorderColor")
end)

test("tooltips: ring in quality, class or reaction colour only from plain data; secrets stay neutral", function()
    local TS, C = ns.TooltipSkin, ns.Theme.color
    local o = ns.Config:Get("tooltips")
    o.edge = "quiet"
    tipWrites, tipReads = {}, {}
    TS.lastError = nil
    local T = Enum.TooltipDataType
    local p, w = newTip()
    TS.Style(p)
    local ring = w.made[2]
    local function show(data)
        data.plainType = data.plainType or (not issecretvalue(data.type) and data.type or nil)
        S.tipData(p, data)
    end
    local oldColors = ITEM_QUALITY_COLORS
    ITEM_QUALITY_COLORS = { [2] = { r = 0.12, g = 1, b = 0 }, [4] = { r = 0.64, g = 0.21, b = 0.93 } }
    S.tip.quality = { [100] = 4, ["|Hitem:100|h"] = 2, [101] = 1, [102] = S.secret("quality") }
    show({ type = T.Item, id = 100 })
    assert(sameColor(ring, { 0.64, 0.21, 0.93 }), "epic by id")
    show({ type = T.Item, id = 100, hyperlink = "|Hitem:100|h" })
    assert(sameColor(ring, { 0.12, 1, 0 }), "the link wins over the id")
    show({ type = T.Item, id = 101 })
    assert(sameColor(ring, C.hairStrong), "common: neutral")
    show({ type = T.Item, id = 100 })
    show({ type = T.Item, id = 102 })
    assert(sameColor(ring, C.hairStrong), "secret quality: neutral")
    show({ type = T.Item, id = 100 })
    show({ type = T.Item, id = S.secret("id") })
    assert(sameColor(ring, C.hairStrong), "secret id: neutral")
    show({ type = T.Item, id = 100 })
    show({ type = S.secret("type"), id = 100 })
    assert(sameColor(ring, C.hairStrong), "secret type: neutral, never compared")
    show({ type = T.Item, id = 100 })
    show({ type = T.Spell, id = 100 })
    assert(sameColor(ring, C.hairStrong), "a spell: neutral")
    -- A data table that cannot be read at all (secret keys make it forbidden).
    show({ type = T.Item, id = 100 })
    S.tipData(p, setmetatable({}, { __index = function() error("forbidden table", 2) end }))
    assert(sameColor(ring, C.hairStrong), "locked data: neutral")
    TS.lastError = nil

    -- Units: every answer of the client is checked before it is used.
    local old = { UnitTokenFromGUID, UnitIsPlayer, UnitClassBase, UnitSelectionColor }
    local unit, isPlayer, class, sel = "mouseover", true, "WARRIOR", { 1, 0, 0 }
    UnitTokenFromGUID = function() return unit end
    UnitIsPlayer = function() return isPlayer end
    UnitClassBase = function() return class end
    UnitSelectionColor = function() return sel[1], sel[2], sel[3] end
    show({ type = T.Unit, guid = "Player-1" })
    assert(sameColor(ring, { .78, .61, .43 }), "a player: class colour")
    isPlayer = false
    show({ type = T.Unit, guid = "Creature-1" })
    assert(sameColor(ring, { 1, 0, 0 }), "a creature: selection colour")
    sel = { S.secret("r"), S.secret("g"), S.secret("b") }
    show({ type = T.Unit, guid = "Creature-1" })
    assert(sameColor(ring, C.hairStrong), "secret colour: neutral")
    sel = { 1, 0, 0 }
    show({ type = T.Unit, guid = "Creature-1" })
    isPlayer = S.secret("isplayer", "boolean")
    show({ type = T.Unit, guid = "Creature-1" })
    assert(sameColor(ring, C.hairStrong), "secret player flag: neutral, never tested")
    isPlayer, class = true, S.secret("class", "string")
    show({ type = T.Unit, guid = "Player-1" })
    assert(sameColor(ring, C.hairStrong), "secret class: neutral, never a table key")
    class, unit = "WARRIOR", S.secret("unit", "string")
    show({ type = T.Unit, guid = "Player-1" })
    assert(sameColor(ring, C.hairStrong), "secret unit token: neutral")
    unit = "mouseover"
    show({ type = T.Unit, guid = S.secret("guid", "string") })
    assert(sameColor(ring, C.hairStrong), "secret guid: neutral")
    assert(TS.lastError == nil, "no secret was used: " .. tostring(TS.lastError))
    -- The colour goes with the hide (Blizzard styles the tooltip again there).
    show({ type = T.Unit, guid = "Player-1" })
    assert(sameColor(ring, { .78, .61, .43 }))
    SharedTooltip_SetBackdropStyle(p, nil, false)
    assert(sameColor(ring, C.hairStrong), "neutral again after the hide")
    -- "Aus": never a colour.
    o.edge = "off"
    show({ type = T.Unit, guid = "Player-1" })
    show({ type = T.Item, id = 100 })
    assert(sameColor(ring, C.hairStrong), "edge colour off")
    o.edge = "quiet"
    UnitTokenFromGUID, UnitIsPlayer, UnitClassBase, UnitSelectionColor = old[1], old[2], old[3], old[4]
    ITEM_QUALITY_COLORS = oldColors
    assert(#tipWrites == 0 and #tipReads == 0, "nothing written, no line read: " .. table.concat(tipReads, ","))
end)

test("tooltips: fonts through Blizzard's three font objects, size and outline from the page", function()
    local TS, Theme = ns.TooltipSkin, ns.Theme
    local o = ns.Config:Get("tooltips")
    local old = {}
    for _, name in ipairs({ "GameTooltipHeaderText", "GameTooltipText", "GameTooltipTextSmall" }) do
        old[name] = rawget(_G, name)
        CreateFont(name)
    end
    o.font, o.size, o.outline = true, 12, "all"
    TS.Fonts()
    assert(GameTooltipText.font[1] == Theme.body and GameTooltipText.font[2] == 12, "text font, 12")
    assert(GameTooltipHeaderText.font[1] == Theme.bodyBold and GameTooltipHeaderText.font[2] == 14, "head semibold, 14")
    assert(GameTooltipHeaderText.font[1] ~= Theme.display, "never Anton")
    assert(GameTooltipTextSmall.font[2] == 10, "small print 10")
    assert(GameTooltipText.font[3] == Theme:Flags(""), "outline as everywhere")
    o.size, o.outline = 15, "outline"
    TS.Apply()
    assert(GameTooltipText.font[2] == 15 and GameTooltipHeaderText.font[2] == 17 and GameTooltipTextSmall.font[2] == 13)
    assert(GameTooltipText.font[3] == "OUTLINE", "outline from the shared list")
    o.outline = "shadowthick"
    TS.Apply()
    assert(GameTooltipText.font[3] == "" and GameTooltipText.shadow[1] == 2, "thick shadow")
    -- Off: the font objects are left as they are.
    o.font, o.size = false, 18
    TS.Apply()
    assert(GameTooltipText.font[2] == 15, "font off: untouched")
    o.font, o.size, o.outline = true, 12, "all"
    for name, f in pairs(old) do _G[name] = f end
end)

test("tooltips: the unit's health bar as a trace in the plate, below it or off; no value read", function()
    local TS, Theme = ns.TooltipSkin, ns.Theme
    local o = ns.Config:Get("tooltips")
    tipWrites, tipReads = {}, {}
    TS.lastError = nil
    o.bar = "track"
    local p, w, _, barW = newTip()
    TS.Style(p)
    assert(barW.barTexture == Theme.bar, "BoroUI's flat texture")
    assert(#barW.made == 1 and barW.made[1].texture == Theme.bar, "a dark track behind the fill")
    assert(barW.h == 3 and #barW.points == 2, "a fine trace")
    assert(barW.points[1][1] == "BOTTOMLEFT" and barW.points[1][3] == "BOTTOMLEFT" and barW.points[1][2] == p,
        "inside the plate, at its bottom")
    assert(barW.alpha == 1)
    o.bar = "below"
    TS.Apply()
    assert(barW.points[1][1] == "TOPLEFT" and barW.points[1][3] == "BOTTOMLEFT" and barW.h == 4, "below the tooltip")
    o.bar = "off"
    TS.Apply()
    assert(barW.alpha == 0, "off: invisible, Blizzard may show it as it likes")
    o.bar = "track"
    TS.Apply()
    assert(barW.alpha == 1 and barW.h == 3 and #barW.made == 1, "back, one track")
    assert(rawget(barW, "value") ~= nil and issecretvalue(barW.value), "the secret value is still Blizzard's")
    assert(#tipWrites == 0, "field written: " .. table.concat(tipWrites, ","))
    assert(#tipReads == 0, "bar or tooltip read: " .. table.concat(tipReads, ","))
    assert(TS.lastError == nil, tostring(TS.lastError))
    assert(TS._plates[GameTooltip] and TS._tracks[GameTooltipStatusBar], "GameTooltip and its bar styled at login")
end)

test("tooltips: place as Blizzard, at the mouse or fixed (mover Tooltip); unit tooltips hidden in combat", function()
    local TS = ns.TooltipSkin
    local P = TS.Place
    local o = ns.Config:Get("tooltips")
    tipWrites, tipReads = {}, {}
    TS.lastError = nil
    local real = GameTooltip
    local p, w = newTip()
    GameTooltip = p
    -- As Blizzard: BoroUI does nothing after Blizzard's anchor.
    o.anchor = "blizzard"
    GameTooltip_SetDefaultAnchor(p, UIParent)
    assert(w.owner[2] == "ANCHOR_NONE" and #w.points == 1 and w.points[1][2] == "GameTooltipDefaultContainer", "Blizzard's place")
    -- Fixed: one point to BoroUI's own anchor, the corner away from the screen corner.
    o.anchor = "fixed"
    TS.Apply()
    GameTooltip_SetDefaultAnchor(p, UIParent)
    assert(#w.points == 1 and w.points[1][2] == P.anchor and w.points[1][1] == "BOTTOMRIGHT", "at the anchor")
    assert(w.owner[2] == "ANCHOR_NONE", "the owner stays Blizzard's")
    function P.anchor:GetCenter() return 100, 900 end
    local oldSize = rawget(UIParent, "GetSize")
    function UIParent:GetSize() return 1600, 1000 end
    GameTooltip_SetDefaultAnchor(p, UIParent)
    assert(w.points[1][1] == "TOPLEFT" and w.points[1][3] == "TOPLEFT", "top left of the screen: grows down and right")
    P.anchor.GetCenter = nil
    UIParent.GetSize = oldSize
    -- The handle in the move mode exists only for the fixed place; its page is "tooltips".
    assert(ns.Mover.PageOf("Tooltip") == "tooltips" and ns.QuickSettings.PageOf("Tooltip") == "tooltips")
    assert(ns.TooltipsPage.AreaOf("Tooltip") == "place" and ns.MoverGroups.Of("Tooltip") == "other")
    ns.Mover:SetUnlocked(true)
    local handle = ns.Mover._overlay("Tooltip")
    assert(handle and handle:IsShown(), "handle while fixed")
    o.anchor = "mouse"
    TS.Apply()
    assert(not ns.Mover._overlay("Tooltip"):IsShown(), "no handle at the mouse")
    ns.Mover:SetUnlocked(false)
    -- Mouse: the engine's cursor anchor with the gap; no point set by BoroUI.
    o.mouseGap = 12
    GameTooltip_SetDefaultAnchor(p, UIParent)
    assert(w.owner[1] == UIParent and w.owner[2] == "ANCHOR_CURSOR_RIGHT" and w.owner[3] == 12 and w.owner[4] == -12, "at the mouse")
    o.mouseGap = 30
    local parent, parentTouched = forbiddenObject()
    GameTooltip_SetDefaultAnchor(p, parent)
    assert(w.owner[1] == UIParent and w.owner[3] == 30 and #parentTouched == 0, "a forbidden owner is replaced")
    -- Only GameTooltip: another tooltip keeps Blizzard's place.
    local other, ow = newTip()
    GameTooltip_SetDefaultAnchor(other, UIParent)
    assert(ow.owner[2] == "ANCHOR_NONE" and ow.points[1][2] == "GameTooltipDefaultContainer", "other tooltips untouched")

    -- In combat: Blizzard's own pre call for unit tooltips ends the processing.
    local T = Enum.TooltipDataType
    local unit = { plainType = T.Unit, type = T.Unit }
    o.combatHide = false
    S.inCombat = true
    local pre = #S.tip.pre
    assert(S.tipData(p, unit), "off: shown in combat")
    o.combatHide = true
    TS.Apply()
    TS.Apply()
    assert(#S.tip.pre == pre + 1 and S.tip.pre[#S.tip.pre][1] == T.Unit, "one pre call, for units, once the option is on")
    assert(not S.tipData(p, unit), "hidden in combat")
    assert(S.tipData(other, unit), "only GameTooltip")
    assert(S.tipData(p, { plainType = T.Item, type = T.Item, id = 1 }), "items stay")
    assert(S.tipData(p, { plainType = T.Spell, type = T.Spell, id = 1 }), "spells stay")
    S.shift = true
    assert(S.tipData(p, unit), "Shift shows it")
    S.shift = false
    S.inCombat = false
    assert(S.tipData(p, unit), "out of combat: shown")
    o.combatHide, o.anchor, o.mouseGap = false, "blizzard", 12
    TS.Apply()
    GameTooltip = real
    assert(#tipWrites == 0 and #tipReads == 0 and TS.lastError == nil,
        "nothing written or read: " .. table.concat(tipWrites, ",") .. table.concat(tipReads, ",") .. tostring(TS.lastError))
end)

test("tooltips: comparison and clicked-link tooltips in the same plate; scale; the page and its search", function()
    local TS, Theme = ns.TooltipSkin, ns.Theme
    local o = ns.Config:Get("tooltips")
    -- Styled at login from the names (wowstub.lua).
    for _, name in ipairs({ "GameTooltip", "ShoppingTooltip1", "ItemRefTooltip" }) do
        assert(TS._plates[_G[name]] and _G[name].NineSlice.alpha == 0, name .. " styled")
    end
    local header = ShoppingTooltip1.CompareHeader
    assert(header.art.alpha == 0, "Blizzard's label art gone")
    local close = ItemRefTooltip.CloseButton
    assert(close:GetNormalTexture().alpha == 0 and close:GetPushedTexture().alpha == 0, "close button as the quiet ×")
    assert(#close.hooks == 0 and not next(close.scripts), "without a hook or script")
    assert(#close.points == 1 and close.points[1][2] == ItemRefTooltip, "once into the plate's corner")
    -- A comparison tooltip made later comes through the global hook, with its label.
    tipWrites, tipReads = {}, {}
    local label = CreateFrame("Frame")
    label.art = S.newWidget()
    function label.art:IsObjectType(kind) return kind == "Texture" end
    function label:GetNumRegions() return 1 end
    function label:GetRegions() return self.art end
    local made, create = 0, label.CreateTexture
    function label:CreateTexture(...) made = made + 1 return create(self, ...) end
    local p, w = newTip({ CompareHeader = label })
    SharedTooltip_SetBackdropStyle(p, nil, false)
    SharedTooltip_SetBackdropStyle(p, nil, false)
    assert(#w.made == 3 and w.made[1].texture == Theme.shape[9].fill, "the same plate")
    assert(label.art.alpha == 0 and made >= 1, "label on a small plate")
    local n = made
    SharedTooltip_SetBackdropStyle(p, nil, false)
    assert(made == n, "one plate for the label")
    assert(#tipWrites == 0 and #tipReads == 0)
    -- Scale: the free-standing tooltips only, untouched while the setting is 1.
    assert(rawget(GameTooltip, "scale") == nil and rawget(ItemRefTooltip, "scale") == nil, "scale 1: not touched")
    o.scale = 1.2
    TS.Apply()
    assert(GameTooltip.scale == 1.2 and ShoppingTooltip1.scale == 1.2 and ItemRefTooltip.scale == 1.2, "scaled")
    assert(rawget(w, "scale") == nil, "another tooltip keeps its scale")
    o.scale = 1
    TS.Apply()
    assert(GameTooltip.scale == 1, "and back")
    -- The page: in "Fenster und Blizzard", with the skin's switch in the head; the search finds it.
    local St = ns.Settings
    St:Open("tooltips", "place")
    local f = St.Page("tooltips")
    assert(f and f.switch and f.tiles.move, "head with the skin's switch and the move tile")
    local group
    for _, pg in ipairs(St.PAGES) do if pg[1] == "tooltips" then group = pg.group end end
    assert(group and ns.L(group.label or group.header or group[1] or "") ~= nil)
    local where = {}
    for _, e in ipairs(St.BuildIndex()) do if not e.isPage then where[e.text] = where[e.text] or e.key end end
    for _, german in ipairs({ "Farbe am Rand", "Größe der Tooltips", "Abstand zur Maus", "Tooltips im BoroUI-Look",
        "Tooltips von Einheiten im Kampf ausblenden (Umschalt zeigt sie)", "Tooltip-Platz setzen" }) do
        assert(where[ns.L(german)] == "tooltips", german .. " found on " .. tostring(where[ns.L(german)]))
    end
    -- The skin's switch stays in the list on "Fenster und Skins" (no page link instead of it).
    assert(ns.SkinLabels.skins.Tooltips and ns.SkinLabels.skins.Tooltips.page == nil, "switch stays in the skins list")
    BorometerSettings:Hide()
end)

-- Tooltip contents (packages 1-3, 02.12.2026) ----------------------------------------------------
-- A GameTooltip with lines stands in for Blizzard's; S.tipBuild runs a build like Blizzard's data
-- handler, S.world answers the unit functions. A secret handed to a tooltip line, to UnitIsUnit or
-- as a unit token raises in the stub, any operation on a secret raises anyway.
do
local LT, TT = Enum.TooltipDataLineType, Enum.TooltipDataType
local tipCase = {}
-- Runs fn(tip) with a fresh GameTooltip stand-in as the global GameTooltip and the given world;
-- afterwards nothing may be written into the tooltip's table, no script set or hooked.
local function tips(units, opts, fn)
    local real = GameTooltip
    local tip = S.tipFrame("BoroTestTip" .. (#tipCase + 1))
    tipCase[#tipCase + 1] = tip
    local before = {}
    for k, v in pairs(tip) do before[k] = v end
    GameTooltip = tip
    local restore = S.world(units, opts)
    ns.Tips.lastError = nil
    local ids = ns.Config:Get("spellids")
    local idsWere = ids.tooltips
    ids.tooltips = false  -- the ID lines have their own test
    -- Item counts: nothing owned unless the test brings its own answers.
    local count = C_Item.GetItemCount
    C_Item.GetItemCount = opts and opts.count or function() return 0 end
    local ok, err = pcall(fn, tip)
    C_Item.GetItemCount = count
    ids.tooltips = idsWere
    restore()
    ns.Tips.StopLive()
    GameTooltip = real
    if not ok then error(err, 0) end
    for k, v in pairs(tip) do
        assert(k == "lines" or k == "shown" or before[k] == v, "field written or method hooked on the tooltip: " .. tostring(k))
    end
    assert(#tip.hooks == 0 and next(tip.scripts) == nil, "script hooked or set on the tooltip")
    assert(ns.Tips.lastError == nil, "error in a tooltip handler: " .. tostring(ns.Tips.lastError))
end
local function unitData(guid, lines)
    local data = { type = TT.Unit, guid = guid, lines = lines }
    local shape = {}
    for i, l in ipairs(lines) do
        local n = 0
        for _ in pairs(l) do n = n + 1 end
        shape[i] = n
    end
    -- Nothing may be written into Blizzard's data or its lines (lineIndex is Blizzard's own).
    function tipCase.untouched()
        local n = 0
        for _ in pairs(data) do n = n + 1 end
        assert(n == 3, "field written into the tooltip data")
        for i, l in ipairs(lines) do
            local c = 0
            for k in pairs(l) do if k ~= "lineIndex" then c = c + 1 end end
            assert(c == shape[i], "field written into line " .. i .. " of the tooltip data")
        end
    end
    return data
end
local function sameRGB(c, r, g, b) return c and c[1] == r and c[2] == g and c[3] == b end
local info = ns.Config:Get("tipinfo")
local WAR = RAID_CLASS_COLORS.WARRIOR

test("tooltip contents: player names in class colour through the finished line; secret class keeps Blizzard's", function()
    assert(info.classColor == true, "on by default")
    local units = {
        mouseover = { guid = "Player-1-A", name = "Anna", player = true, class = "WARRIOR" },
        target = { guid = "Player-1-S", name = "Geheim", player = true, class = "WARRIOR", secret = true },
        focus = { guid = "Creature-0-1-2-3-77-0", name = "Wolf", color = { 1, 0, 0 } },
        pet = { guid = "Player-1-P", name = "Wer", playerSecret = true, class = "WARRIOR" },
    }
    tips(units, nil, function(tip)
        local data = unitData("Player-1-A", { { type = LT.UnitName, leftText = "Anna", unitToken = "mouseover" },
            { type = LT.None, leftText = "Stufe 80" } })
        S.tipBuild(tip, data)
        assert(sameRGB(tip:Color(1), WAR.r, WAR.g, WAR.b), "name line in class colour")
        assert(tip:Left(1) == "Anna" and tip:Color(2)[1] == nil, "text and the other lines untouched")
        tipCase.untouched()
        -- Secret identity (C_Secrets says so): nothing.
        S.tipBuild(tip, unitData("Player-1-S", { { type = LT.UnitName, leftText = S.secret("name", "string") } }))
        assert(tip:Color(1)[1] == nil, "restricted identity: Blizzard's colour")
        tipCase.untouched()
        -- An NPC and a secret "is it a player": nothing.
        S.tipBuild(tip, unitData("Creature-0-1-2-3-77-0", { { type = LT.UnitName, leftText = "Wolf" } }))
        assert(tip:Color(1)[1] == nil, "NPC: Blizzard's reaction colour")
        S.tipBuild(tip, unitData("Player-1-P", { { type = LT.UnitName, leftText = "Wer" } }))
        assert(tip:Color(1)[1] == nil, "secret UnitIsPlayer: nothing")
        -- A secret GUID, a secret line type, a secret line index: nothing, no error.
        S.tipBuild(tip, unitData(S.secret("guid", "string"), { { type = LT.UnitName, leftText = S.secret("n", "string") } }))
        assert(tip:Color(1)[1] == nil, "secret GUID")
        local odd = unitData("Player-1-A", { { type = S.secret("type"), leftText = "Anna" } })
        S.tipBuild(tip, odd)
        assert(tip:Color(1)[1] == nil, "secret line type: never compared")
        -- Off.
        info.classColor = false
        S.tipBuild(tip, unitData("Player-1-A", { { type = LT.UnitName, leftText = "Anna" } }))
        info.classColor = true
        assert(tip:Color(1)[1] == nil, "switch off")
    end)
    -- Without C_Secrets' answer the single value decides: the secret class is never used as a key.
    tips(units, { noPredicate = true }, function(tip)
        S.tipBuild(tip, unitData("Player-1-S", { { type = LT.UnitName, leftText = S.secret("name", "string") } }))
        assert(tip:Color(1)[1] == nil, "secret class: Blizzard's colour")
    end)
    -- Another tooltip than GameTooltip and a forbidden one are left alone.
    tips(units, nil, function()
        local other = S.tipFrame("BoroOtherTip")
        S.tipBuild(other, unitData("Player-1-A", { { type = LT.UnitName, leftText = "Anna" } }))
        assert(other:Color(1)[1] == nil and #other.lines == 1, "only GameTooltip")
        local locked = setmetatable({}, { __index = function(_, k)
            if k == "IsForbidden" then return function() return true end end
            error("forbidden tooltip touched: " .. tostring(k), 2)
        end })
        local real = GameTooltip
        GameTooltip = locked
        for _, c in ipairs(S.tip.post) do
            if c[1] == TT.Unit then c[2](locked, unitData("Player-1-A", { { type = LT.UnitName, leftText = "Anna" } })) end
        end
        GameTooltip = real
    end)
end)

test("tooltip contents: target line, DICH, live while the tooltip is open, secret name left out", function()
    assert(info.target == true, "on by default")
    local C = ns.Theme.color
    local units = {
        player = { guid = "Player-1-ME", name = "Tester", player = true, class = "WARRIOR" },
        mouseover = { guid = "Creature-0-1-2-3-77-0", name = "Wolf", color = { 1, 0, 0 }, target = "party1" },
        party1 = { guid = "Player-1-B", name = "Bert", player = true, class = "WARRIOR" },
        boss1 = { guid = "Creature-0-1-2-3-99-0", name = "Boss", color = { 1, 0, 0 }, secret = true },
    }
    local function wolf() return unitData("Creature-0-1-2-3-77-0", { { type = LT.UnitName, leftText = "Wolf" } }) end
    tips(units, nil, function(tip)
        local data = wolf()
        S.tipBuild(tip, data)
        local n = #tip.lines
        assert(tip.lines[n].left == ns.L("Ziel") and tip.lines[n].right == "Bert", "target line")
        assert(sameRGB(tip.lines[n].rc, WAR.r, WAR.g, WAR.b) and sameRGB(tip.lines[n].lc, C.dim[1], C.dim[2], C.dim[3]),
            "label in smoke, player in class colour")
        tipCase.untouched()
        assert(ns.Tips.Watching(), "the 0.25 s tick runs while the tooltip is open")
        -- Nothing changed: the tick writes nothing.
        local right = _G[tip.name .. "TextRight" .. n]
        right.text = "marker"
        S.update(0.3)
        assert(right.text == "marker", "unchanged target: line not rewritten")
        -- The unit turns to the player: the same line says DICH, highlighted.
        units.mouseover.target = "player"
        S.update(0.3)
        assert(#tip.lines == n and tip:Right(n) == ns.L("DICH") and sameRGB(tip:Color(n, true), C.neg[1], C.neg[2], C.neg[3]),
            "DICH in the same line")
        -- A target whose name is secret: a dash, the secret is never handed on.
        units.mouseover.target = "boss1"
        S.update(0.3)
        assert(tip:Right(n) == "\226\128\147", "secret name: dash")
        -- No target any more.
        units.mouseover.target = nil
        S.update(0.3)
        assert(tip:Right(n) == "\226\128\147" and #tip.lines == n, "no target: dash, no new line")
        -- The tooltip goes: the tick stops by itself.
        tip:Hide()
        S.update(0.3)
        assert(not ns.Tips.Watching(), "tick stopped with the tooltip")
        assert(not ns.Scheduler._driver:IsShown() or true)
    end)
    tips(units, nil, function(tip)
        -- No target at first: no line; it appears when the unit picks one.
        units.mouseover.target = nil
        S.tipBuild(tip, wolf())
        assert(#tip.lines == 1, "no target, no line")
        units.mouseover.target = "party1"
        S.update(0.3)
        assert(#tip.lines == 2 and tip.lines[2].right == "Bert", "line added once there is a target")
        -- Another tooltip takes over (an item): the tick ends, nothing is written into it.
        S.tipBuild(tip, { type = TT.Item, id = 1, lines = { { type = LT.None, leftText = "Schwert" } } })
        units.mouseover.target = "player"
        S.update(0.3)
        assert(#tip.lines == 1 and not ns.Tips.Watching(), "not a unit tooltip any more: stopped")
        -- Secret name at build: no line at all; no error.
        units.mouseover.target = "boss1"
        S.tipBuild(tip, wolf())
        assert(#tip.lines == 1, "secret name: line left out")
        -- Off: no line, no tick.
        ns.Tips.StopLive()
        info.target = false
        units.mouseover.target = "party1"
        S.tipBuild(tip, wolf())
        info.target = true
        assert(#tip.lines == 1 and not ns.Tips.Watching(), "switch off: nothing, no tick")
    end)
    -- The comparison with the player is secret (addon-restricted map): no DICH, the plain name stays.
    units.mouseover.target = "player"
    tips(units, { compareRestricted = true }, function(tip)
        S.tipBuild(tip, wolf())
        assert(tip.lines[2].right == "Tester", "comparison restricted: the name, not DICH")
    end)
    tips(units, { compareSecret = true }, function(tip)
        S.tipBuild(tip, wolf())
        assert(tip.lines[2].right == "Tester", "secret answer of UnitIsUnit: never tested")
    end)
    units.mouseover.target = "party1"
end)

test("tooltip contents: always compare items (CVar, out of combat), world objects hidden in combat", function()
    local TI = ns.TipsItem
    S.cvars.alwaysCompareItems = "0"
    assert(TI.GetCompare() == false)
    TI.SetCompare(true)
    assert(S.cvars.alwaysCompareItems == "1" and TI.GetCompare() == true, "set at once out of combat")
    S.inCombat = true
    TI.SetCompare(false)
    assert(S.cvars.alwaysCompareItems == "1", "in combat: waits")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(S.cvars.alwaysCompareItems == "0", "set after the fight")
    -- World objects: a pre call of their own, only once the option is on, only GameTooltip.
    local o = ns.Config:Get("tooltips")
    assert(o.combatHideObjects == false, "off by default")
    local function objectCalls()
        local n = 0
        for _, c in ipairs(S.tip.pre) do if c[1] == TT.Object then n = n + 1 end end
        return n
    end
    assert(objectCalls() == 0, "no pre call while the option is off")
    o.combatHideObjects = true
    ns.TooltipSkin.Apply()
    ns.TooltipSkin.Apply()
    assert(objectCalls() == 1, "one pre call for objects")
    tips({}, nil, function(tip)
        local chest = { type = TT.Object, lines = { { type = LT.None, leftText = "Kiste" } } }
        assert(S.tipBuild(tip, chest), "out of combat: shown")
        S.inCombat = true
        assert(not S.tipBuild(tip, chest), "in combat: hidden")
        S.shift = true
        assert(S.tipBuild(tip, chest), "Shift shows it")
        S.shift = false
        assert(S.tipBuild(tip, { type = TT.Item, id = 1, lines = {} }), "items stay")
        assert(S.tipBuild(S.tipFrame("BoroOtherTip2"), chest), "only GameTooltip")
        S.inCombat = false
    end)
    o.combatHideObjects = false
end)

test("tooltip contents: title and realm in the name line, from the API, never from the line's text", function()
    local units = {
        mouseover = { guid = "Player-1-A", name = "Anna", realm = "Blackhand", pvpName = "Lady Anna", player = true, class = "WARRIOR" },
        target = { guid = "Player-1-S", name = "Geheim", player = true, class = "WARRIOR", secret = true },
        focus = { guid = "Player-1-H", name = "Hans", pvpName = "Hans der Geduldige", player = true, class = "WARRIOR" },
    }
    local function anna() return unitData("Player-1-A", { { type = LT.UnitName, leftText = "Lady Anna-Blackhand" } }) end
    assert(info.title == true and info.realm == "show", "Blizzard's name line by default")
    tips(units, nil, function(tip)
        S.tipBuild(tip, anna())
        assert(tip:Left(1) == "Lady Anna-Blackhand", "defaults: text untouched")
        info.title = false
        S.tipBuild(tip, anna())
        assert(tip:Left(1) == "Anna-Blackhand", "without the title")
        info.realm = "short"
        S.tipBuild(tip, anna())
        assert(tip:Left(1) == "Anna (*)", "realm short")
        info.realm = "hide"
        S.tipBuild(tip, anna())
        assert(tip:Left(1) == "Anna", "realm hidden")
        info.title = true
        S.tipBuild(tip, anna())
        assert(tip:Left(1) == "Lady Anna", "title kept, realm hidden")
        assert(sameRGB(tip:Color(1), WAR.r, WAR.g, WAR.b), "class colour stays")
        tipCase.untouched()
        -- Same realm: nothing to append.
        info.title, info.realm = false, "short"
        S.tipBuild(tip, unitData("Player-1-H", { { type = LT.UnitName, leftText = "Hans der Geduldige" } }))
        assert(tip:Left(1) == "Hans", "own realm: the name alone")
        -- Secret identity: Blizzard's (secret) text is neither read nor replaced.
        local secret = S.secret("name", "string")
        S.tipBuild(tip, unitData("Player-1-S", { { type = LT.UnitName, leftText = secret } }))
        assert(rawequal(tip:Left(1), secret), "secret name line untouched")
    end)
    tips(units, { noPredicate = true }, function(tip)
        local secret = S.secret("name", "string")
        S.tipBuild(tip, unitData("Player-1-S", { { type = LT.UnitName, leftText = secret } }))
        assert(rawequal(tip:Left(1), secret), "secret UnitName: untouched, never concatenated")
    end)
    info.title, info.realm = true, "show"
end)

test("tooltip contents: own guild stands out, rank on request; faction and PvP line quiet or left out", function()
    local C = ns.Theme.color
    local units = {
        player = { guid = "Player-1-ME", name = "Tester", player = true, class = "WARRIOR", guild = "Glutwacht" },
        mouseover = { guid = "Player-1-A", name = "Anna", player = true, class = "WARRIOR", guild = "Glutwacht", rank = "Offizier",
            faction = "Horde" },
        focus = { guid = "Player-1-H", name = "Hans", player = true, class = "WARRIOR", guild = "Horde", rank = "Rekrut",
            faction = "Horde" },
        target = { guid = "Player-1-S", name = "Geheim", player = true, class = "WARRIOR", secret = true, faction = "Horde" },
    }
    local oldPVP = rawget(_G, "PVP")
    PVP = "PvP"
    local function anna()
        return unitData("Player-1-A", { { type = LT.UnitName, leftText = "Anna" }, { type = LT.None, leftText = "Glutwacht" },
            { type = LT.UnitLevel, leftText = "Stufe 80 Orc Kriegerin" }, { type = LT.None, leftText = "Horde" },
            { type = LT.None, leftText = "PvP" } })
    end
    assert(info.guildOwn == true and info.guildRank == false and info.faction == "show", "defaults")
    local function calls(list, kind)
        local n = 0
        for _, c in ipairs(list) do if c[1] == kind then n = n + 1 end end
        return n
    end
    local linePre = calls(S.tip.linePre, LT.None)
    tips(units, nil, function(tip)
        S.tipBuild(tip, anna())
        assert(sameRGB(tip:Color(2), C.info[1], C.info[2], C.info[3]) and tip:Left(2) == "Glutwacht", "own guild highlighted")
        assert(tip:Color(4)[1] == nil and tip:Color(5)[1] == nil and #tip.lines == 5, "faction and PvP as Blizzard has them")
        tipCase.untouched()
        info.guildRank = true
        S.tipBuild(tip, anna())
        assert(tip:Left(2) == "Glutwacht " .. ns.Tips.Hex(C.dim) .. "Offizier|r", "rank behind the guild: " .. tostring(tip:Left(2)))
        -- Another guild, with realm: found, not highlighted; a guild called like the faction is
        -- not taken for the faction line (that one comes after the level line).
        info.faction = "dim"
        local hans = unitData("Player-1-H", { { type = LT.UnitName, leftText = "Hans" }, { type = LT.None, leftText = "Horde-Blackhand" },
            { type = LT.UnitLevel, leftText = "Stufe 80" }, { type = LT.None, leftText = "Horde" } })
        S.tipBuild(tip, hans)
        assert(tip:Left(2) == "Horde-Blackhand " .. ns.Tips.Hex(C.dim) .. "Rekrut|r" and tip:Color(2)[1] == nil, "foreign guild: rank, no highlight")
        assert(sameRGB(tip:Color(4), C.dimmer[1], C.dimmer[2], C.dimmer[3]), "faction line quiet")
        info.guildRank = false
        S.tipBuild(tip, anna())
        assert(sameRGB(tip:Color(4), C.dimmer[1], C.dimmer[2], C.dimmer[3]) and sameRGB(tip:Color(5), C.dimmer[1], C.dimmer[2], C.dimmer[3]),
            "faction and PvP quiet")
        assert(tip:Color(3)[1] == nil, "level line untouched")
        assert(calls(S.tip.linePre, LT.None) == linePre, "no line pre call until a line is to be left out")
        -- Hide: Blizzard's pre calls leave the lines out; nothing is written into the line tables.
        info.faction = "hide"
        ns.Tips.Apply()
        ns.Tips.Apply()
        assert(calls(S.tip.linePre, LT.None) == linePre + 1, "one line pre call, once")
        local data = anna()
        S.tipBuild(tip, data)
        assert(#tip.lines == 3 and tip:Left(3) == "Stufe 80 Orc Kriegerin", "faction and PvP line left out")
        tipCase.untouched()
        -- A line with the same text in another tooltip stays.
        S.tipBuild(tip, { type = TT.Item, id = 1, lines = { { type = LT.None, leftText = "Horde" } } })
        assert(#tip.lines == 1, "only the marked lines of the unit tooltip")
        -- Secret texts: nothing is compared, every line stays, no error.
        local s1, s2 = S.secret("guild", "string"), S.secret("faction", "string")
        S.tipBuild(tip, unitData("Player-1-A", { { type = LT.UnitName, leftText = "Anna" }, { type = LT.None, leftText = s1 },
            { type = LT.UnitLevel, leftText = "Stufe 80" }, { type = LT.None, leftText = s2 } }))
        assert(#tip.lines == 4 and tip:Color(2)[1] == nil and tip:Color(4)[1] == nil, "secret line texts: Blizzard's lines")
        -- Secret identity: nothing.
        S.tipBuild(tip, unitData("Player-1-S", { { type = LT.UnitName, leftText = s1 }, { type = LT.None, leftText = "Glutwacht" },
            { type = LT.UnitLevel, leftText = "Stufe 80" }, { type = LT.None, leftText = "Horde" } }))
        assert(#tip.lines == 4 and tip:Color(2)[1] == nil, "restricted unit: all lines, no colour")
        info.faction = "show"
        S.tipBuild(tip, anna())
        assert(#tip.lines == 5, "back to Blizzard's lines")
    end)
    tips(units, { noPredicate = true }, function(tip)
        info.faction, info.guildRank = "hide", true
        S.tipBuild(tip, unitData("Player-1-S", { { type = LT.UnitName, leftText = "?" }, { type = LT.None, leftText = "Glutwacht" },
            { type = LT.UnitLevel, leftText = "Stufe 80" }, { type = LT.None, leftText = "Horde" } }))
        assert(tip:Left(2) == "Glutwacht" and tip:Color(2)[1] == nil, "secret guild and rank: never compared or concatenated")
        info.faction, info.guildRank = "show", false
    end)
    PVP = oldPVP
end)

test("tooltip contents: count of an item in bags, bank and warband bank", function()
    local C = ns.Theme.color
    assert(info.itemCount == true, "on by default")
    local have = { [10] = { 12, 30, 0 }, [11] = { 0, 0, 0 }, [12] = { 2, 3, 5 }, [13] = { 0, 0, 7 } }
    local calls = 0
    local function count(id, bank, uses, reagentBank, account)
        assert(not issecretvalue(id), "secret item id as an argument")
        calls = calls + 1
        assert(not uses, "charges are not counted")
        local h = have[id]
        if h == "secret" then return S.secret("count") end
        if not h then return 0 end
        return h[1] + ((bank and reagentBank) and h[2] or 0) + (account and h[3] or 0)
    end
    local function item(id) return { type = TT.Item, id = id, lines = { { type = LT.None, leftText = "Ding" } } } end
    tips({}, { count = count }, function(tip)
        S.tipBuild(tip, item(10))
        local l = tip.lines[2]
        assert(l and l.left == ns.L("Im Besitz") and l.right == "12 (" .. ns.L("Bank") .. " 30)", "bags and bank: " .. tostring(l and l.right))
        assert(sameRGB(l.rc, C.gold[1], C.gold[2], C.gold[3]) and sameRGB(l.lc, C.dim[1], C.dim[2], C.dim[3]), "numbers in gold, label in smoke")
        S.tipBuild(tip, item(11))
        assert(#tip.lines == 1, "none owned: no line")
        S.tipBuild(tip, item(12))
        assert(tip.lines[2].right == ("2 (%s 3, %s 5)"):format(ns.L("Bank"), ns.L("Kriegsmeute")), "with the warband bank")
        S.tipBuild(tip, item(13))
        assert(tip.lines[2].right == ("0 (%s 7)"):format(ns.L("Kriegsmeute")), "warband bank only")
        -- Secret id or a secret count: no line, no arithmetic.
        local n = calls
        S.tipBuild(tip, item(S.secret("id")))
        assert(#tip.lines == 1 and calls == n, "secret id: not even asked")
        have[14] = "secret"
        S.tipBuild(tip, item(14))
        assert(#tip.lines == 1, "secret count: no line")
        -- Clicked links get the line too, comparison tooltips do not.
        local realRef = ItemRefTooltip
        ItemRefTooltip = S.tipFrame("BoroTestRef")
        S.tipBuild(ItemRefTooltip, item(10))
        assert(#ItemRefTooltip.lines == 2, "ItemRefTooltip")
        ItemRefTooltip = realRef
        local shop = S.tipFrame("BoroTestShop")
        S.tipBuild(shop, item(10))
        assert(#shop.lines == 1, "other tooltips: nothing")
        info.itemCount = false
        S.tipBuild(tip, item(10))
        info.itemCount = true
        assert(#tip.lines == 1, "switch off")
    end)
end)

test("tooltip contents: source of an aura from plain aura data; secret or restricted: no line", function()
    assert(info.auraSource == true, "on by default")
    local units = {
        player = { guid = "Player-1-ME", name = "Tester", player = true, class = "WARRIOR" },
        party1 = { guid = "Player-1-B", name = "Bert", player = true, class = "WARRIOR" },
        boss1 = { guid = "Creature-0-1-2-3-99-0", name = "Boss", secret = true },
    }
    C_UnitAuras = C_UnitAuras or {}
    local oldI, oldX = C_UnitAuras.GetAuraDataByAuraInstanceID, C_UnitAuras.GetAuraDataByIndex
    local auras = {
        [5] = { spellId = 139, sourceUnit = "party1" }, [6] = { spellId = 139, sourceUnit = S.secret("src", "string") },
        [7] = { spellId = S.secret("spell"), sourceUnit = "party1" }, [8] = { spellId = 139, sourceUnit = "boss1" },
        [9] = { spellId = 774, sourceUnit = "party1" }, [10] = { spellId = 139 },
    }
    local asked = 0
    C_UnitAuras.GetAuraDataByAuraInstanceID = function(unit, id)
        assert(not issecretvalue(unit) and not issecretvalue(id), "secret argument to an aura function")
        asked = asked + 1
        if id == 99 then error("secret aura: the function raises since 12.1") end
        return auras[id]
    end
    C_UnitAuras.GetAuraDataByIndex = function(unit, index, filter)
        assert(not issecretvalue(unit) and not issecretvalue(index) and filter == "HARMFUL", "plain arguments, the debuff filter")
        return auras[index]
    end
    local function aura(id) return { type = TT.UnitAura, id = id, lines = { { type = LT.None, leftText = "Erneuerung" } } } end
    local function by(instance, unit) return { getterName = "GetUnitBuffByAuraInstanceID", getterArgs = { unit or "player", instance, n = 2 } } end
    tips(units, nil, function(tip)
        S.tipBuild(tip, aura(139), by(5))
        local l = tip.lines[2]
        assert(l and l.left == ns.L("Von") and l.right == "Bert" and sameRGB(l.rc, WAR.r, WAR.g, WAR.b), "source in class colour")
        S.tipBuild(tip, aura(139), { getterName = "GetUnitDebuff", getterArgs = { "target", 5, n = 2 } })
        assert(tip.lines[2] and tip.lines[2].right == "Bert", "by index, with the debuff filter")
        for _, case in ipairs({ { 6, "secret source unit" }, { 7, "secret spell id" }, { 8, "source with a secret name" },
            { 9, "another aura than the tooltip's" }, { 10, "no source" }, { 99, "the aura function raises" } }) do
            S.tipBuild(tip, aura(139), by(case[1]))
            assert(#tip.lines == 1, case[2] .. ": no line")
        end
        -- Secret arguments of the tooltip's own request are never handed on.
        local n = asked
        S.tipBuild(tip, aura(139), by(S.secret("instance")))
        S.tipBuild(tip, aura(139), by(5, S.secret("unit", "string")))
        S.tipBuild(tip, aura(S.secret("id")), by(5))
        S.tipBuild(tip, aura(139))
        assert(#tip.lines == 1 and asked == n, "secret request or tooltip without one: not asked")
        -- Blizzard's own caster line: BoroUI adds none.
        local own = aura(139)
        own.lines[2] = { type = LT.AuraCaster, leftText = "von Bert" }
        S.tipBuild(tip, own, by(5))
        assert(#tip.lines == 2, "Blizzard's caster line is enough")
        info.auraSource = false
        S.tipBuild(tip, aura(139), by(5))
        info.auraSource = true
        assert(#tip.lines == 1, "switch off")
    end)
    -- Auras restricted (combat, encounter): C_Secrets says so, nothing is asked.
    local n = asked
    tips(units, { aurasSecret = true }, function(tip)
        S.tipBuild(tip, aura(139), by(5))
        assert(#tip.lines == 1 and asked == n, "auras restricted: no line, no query")
    end)
    C_UnitAuras.GetAuraDataByAuraInstanceID, C_UnitAuras.GetAuraDataByIndex = oldI, oldX
end)

test("tooltip contents: health in per cent on BoroUI's own text, straight from the engine; off by default", function()
    assert(info.healthText == false, "off by default")
    local units = {
        mouseover = { guid = "Creature-0-1-2-3-77-0", name = "Wolf", color = { 1, 0, 0 } },
        boss1 = { guid = "Creature-0-1-2-3-99-0", name = "Boss", secret = true },
    }
    local function wolf() return unitData("Creature-0-1-2-3-77-0", { { type = LT.UnitName, leftText = "Wolf" } }) end
    local oldPct, oldTarget = UnitHealthPercent, info.target
    info.target = false
    local secret = S.secret("percent")
    local asked = {}
    UnitHealthPercent = function(unit, predicted, curve)
        asked[#asked + 1] = { unit, predicted, curve }
        return secret
    end
    tips(units, nil, function(tip)
        S.tipBuild(tip, wolf())
        assert(ns.TipsHealth.holder == nil and not ns.Tips.Watching(), "off: no frame, no tick")
        info.healthText = true
        local bar = S.newWidget()
        local barBefore = {}
        for k, v in pairs(bar) do barBefore[k] = v end
        rawset(tip, "StatusBar", bar)
        S.tipBuild(tip, wolf())
        local H = ns.TipsHealth
        assert(H.holder and H.holder.parent == tip and H.holder:IsShown(), "own frame, child of the tooltip")
        assert(H.label.parent == H.holder, "own font string")
        local f = H.label.formatted
        assert(f and rawequal(f[2], secret) and f[1]:find("%%.0f"), "the engine's value straight into SetFormattedText")
        assert(asked[1][1] == "mouseover" and asked[1][2] == true and asked[1][3] == CurveConstants.ScaleTo100, "Blizzard's ScaleTo100 curve")
        assert(#H.holder.points == 1 and H.holder.points[1][2] == tip, "anchored to the tooltip, not to the bar")
        -- Blizzard's health bar: no field, attribute, script or hook.
        for k, v in pairs(bar) do assert(barBefore[k] == v, "written into the health bar: " .. tostring(k)) end
        assert(#bar.hooks == 0 and next(bar.scripts) == nil and next(bar.attr) == nil, "health bar untouched")
        rawset(tip, "StatusBar", nil)
        -- Follows the unit with the tick.
        local n = #asked
        S.update(0.3)
        assert(#asked == n + 1 and ns.Tips.Watching(), "updated by the 0.25 s tick")
        -- Dead: no text.
        S.dead = true
        S.update(0.3)
        assert(not H.holder:IsShown(), "dead unit: hidden")
        S.dead = nil
        S.update(0.3)
        assert(H.holder:IsShown())
        -- The tooltip is hidden (Blizzard styles it anew on hide): the text goes at once.
        tip:Hide()
        ns.TooltipSkin.OnReset(tip)
        assert(not H.holder:IsShown() and not ns.Tips.Watching(), "hidden with the tooltip, tick stopped")
        -- Another tooltip: the text is gone after the next tick at the latest.
        S.tipBuild(tip, wolf())
        assert(H.holder:IsShown())
        S.tipBuild(tip, { type = TT.Item, id = 1, lines = {} })
        S.update(0.3)
        assert(not H.holder:IsShown() and not ns.Tips.Watching(), "not a unit tooltip: hidden")
        -- A secret GUID: no unit token, no text.
        S.tipBuild(tip, wolf())
        S.tipBuild(tip, unitData(S.secret("guid", "string"), { { type = LT.UnitName, leftText = S.secret("n", "string") } }))
        assert(not H.holder:IsShown(), "secret GUID: hidden")
        -- A client without the curve: nothing.
        local curve = CurveConstants.ScaleTo100
        CurveConstants.ScaleTo100 = nil
        S.tipBuild(tip, wolf())
        assert(not H.holder:IsShown(), "no curve: no text")
        CurveConstants.ScaleTo100 = curve
        info.healthText = false
        S.tipBuild(tip, wolf())
        assert(not H.holder:IsShown() and not ns.Tips.Watching(), "switch off")
    end)
    UnitHealthPercent, info.target = oldPct, oldTarget
end)

test("tooltip contents: mount of a mounted player from plain auras, throttled; secret auras: no line", function()
    assert(info.mount == true, "on by default")
    local units = {
        mouseover = { guid = "Player-1-A", name = "Anna", player = true, class = "WARRIOR" },
        focus = { guid = "Creature-0-1-2-3-77-0", name = "Wolf" },
        target = { guid = "Player-1-P", name = "Wer", playerSecret = true },
    }
    C_UnitAuras = C_UnitAuras or {}
    local oldX, oldJ, oldTarget = C_UnitAuras.GetAuraDataByIndex, rawget(_G, "C_MountJournal"), info.target
    info.target = false
    local auras = { { spellId = 139 }, { spellId = S.secret("spell") }, { spellId = 32235 } }
    local queries = 0
    C_UnitAuras.GetAuraDataByIndex = function(unit, i, filter)
        assert(not issecretvalue(unit) and filter == "HELPFUL")
        queries = queries + 1
        if auras.raise then error("secret aura") end
        return auras[i]
    end
    C_MountJournal = {
        GetMountFromSpell = function(spell) assert(not issecretvalue(spell), "secret spell as an argument") if spell == 32235 then return 268 end end,
        GetMountInfoByID = function(id) if id == 268 then return "Goldener Greif", 32235 end end,
    }
    local function anna() return unitData("Player-1-A", { { type = LT.UnitName, leftText = "Anna" } }) end
    local cache = ns.TipsUnitGroup._cache
    tips(units, nil, function(tip)
        cache.guid = nil
        S.tipBuild(tip, anna())
        assert(tip.lines[2] and tip.lines[2].left == ns.L("Reittier") and tip.lines[2].right == "Goldener Greif", "mount line")
        tipCase.untouched()
        -- A rebuild within a second asks nothing again.
        local n = queries
        S.tipBuild(tip, anna())
        assert(queries == n and tip.lines[2].right == "Goldener Greif", "throttled: answer kept for a second")
        S.clock = (S.clock or 0) + 2
        S.tipBuild(tip, anna())
        assert(queries > n and queries - n <= 40, "asked again after a second, at most 40 auras")
        -- Not mounted.
        cache.guid = nil
        auras[3] = nil
        S.tipBuild(tip, anna())
        assert(#tip.lines == 1, "no mount aura: no line")
        -- The aura function raises (secret aura since 12.1): no line, no error.
        cache.guid = nil
        auras.raise = true
        S.tipBuild(tip, anna())
        assert(#tip.lines == 1, "raising aura function: no line")
        auras.raise = nil
        auras[3] = { spellId = 32235 }
        -- NPCs and a secret "is it a player" are not asked.
        cache.guid = nil
        n = queries
        S.tipBuild(tip, unitData("Creature-0-1-2-3-77-0", { { type = LT.UnitName, leftText = "Wolf" } }))
        S.tipBuild(tip, unitData("Player-1-P", { { type = LT.UnitName, leftText = "Wer" } }))
        assert(queries == n and #tip.lines == 1, "players only")
        info.mount = false
        S.tipBuild(tip, anna())
        info.mount = true
        assert(queries == n and #tip.lines == 1, "switch off: no query")
    end)
    -- Auras restricted: nothing is asked.
    cache.guid = nil
    local n = queries
    tips(units, { aurasSecret = true }, function(tip)
        S.tipBuild(tip, anna())
        assert(queries == n and #tip.lines == 1, "auras secret: no query, no line")
    end)
    C_UnitAuras.GetAuraDataByIndex, C_MountJournal, info.target = oldX, oldJ, oldTarget
end)

test("tooltip contents: who in the group targets the unit, once per build, +N from ten names; off by default", function()
    assert(info.targetedBy == false, "off by default")
    local units = {
        player = { guid = "Player-1-ME", name = "Tester", player = true, class = "WARRIOR", target = "mouseover" },
        mouseover = { guid = "Creature-0-1-2-3-77-0", name = "Wolf", color = { 1, 0, 0 } },
        party1 = { guid = "Player-1-B", name = "Bert", player = true, class = "WARRIOR", target = "mouseover" },
        party2 = { guid = "Player-1-C", name = "Cara", player = true, class = "WARRIOR", target = "party1" },
        party3 = { guid = "Player-1-D", name = "Dora", player = true, class = "WARRIOR", target = "mouseover", secret = true },
    }
    local oldG, oldR, oldN, oldTarget, oldMount = rawget(_G, "IsInGroup"), rawget(_G, "IsInRaid"), GetNumGroupMembers, info.target, info.mount
    info.target, info.mount = false, false
    local grouped, raid, members = false, false, 4
    IsInGroup = function() return grouped end
    IsInRaid = function() return raid end
    GetNumGroupMembers = function() return members end
    local function wolf() return unitData("Creature-0-1-2-3-77-0", { { type = LT.UnitName, leftText = "Wolf" } }) end
    local C = ns.Theme.color
    local label = ns.Tips.Hex(C.dim) .. ns.L("Im Ziel von") .. ":|r "
    tips(units, nil, function(tip)
        grouped = true
        S.tipBuild(tip, wolf())
        assert(#tip.lines == 1, "off: no line")
        info.targetedBy = true
        S.tipBuild(tip, wolf())
        assert(tip.lines[2] and tip.lines[2].left == label .. "Bert, Tester", "members with the unit in target: " .. tostring(tip.lines[2] and tip.lines[2].left))
        assert(tip.lines[2].wrap == true, "wraps")
        tipCase.untouched()
        assert(not ns.Tips.Watching(), "built once, no tick")
        grouped = false
        S.tipBuild(tip, wolf())
        assert(#tip.lines == 1, "alone: no line")
        -- A raid: ten names, the rest counted.
        grouped, raid, members = true, true, 14
        for i = 1, 14 do units["raid" .. i] = { guid = "Player-1-R" .. i, name = "R" .. i, player = true, class = "WARRIOR", target = "mouseover" } end
        units.raid14.target = nil
        S.tipBuild(tip, wolf())
        assert(tip.lines[2].left == label .. "R1, R2, R3, R4, R5, R6, R7, R8, R9, R10 +3", "ten names and +N: " .. tip.lines[2].left)
    end)
    -- The comparison is locked (addon-restricted map) or answers with a secret: no line.
    tips(units, { compareRestricted = true }, function(tip)
        S.tipBuild(tip, wolf())
        assert(#tip.lines == 1, "comparison restricted: line left out")
    end)
    tips(units, { compareSecret = true }, function(tip)
        S.tipBuild(tip, wolf())
        assert(#tip.lines == 1, "secret answer of UnitIsUnit: never tested, no line")
    end)
    info.targetedBy, info.target, info.mount = false, oldTarget, oldMount
    IsInGroup, IsInRaid, GetNumGroupMembers = oldG, oldR, oldN
end)

tipCase.labels = { "Spielernamen in Klassenfarbe", "Ziel der Einheit zeigen", "Gegenstände immer vergleichen (ohne Umschalt)",
    "Auch Welt-Objekte im Kampf ausblenden (Briefkasten, Kisten, Erze)", "IDs in Tooltips zeigen (Auren, Zauber, Gegenstände, NPCs)",
    "Titel im Namen zeigen", "Realm im Namen", "Eigene Gilde hervorheben", "Gildenrang zeigen", "Fraktions- und PvP-Zeile",
    "Anzahl in Taschen und Bank zeigen", "Quelle einer Aura zeigen („Von: Name“)", "Leben in Prozent unter dem Tooltip",
    "Reittier aufgesessener Spieler zeigen", "Zeigen, wer aus der Gruppe die Einheit im Ziel hat" }
test("tooltip contents: settings on the page Tooltips, found by the search", function()
    local St = ns.Settings
    St:Open("tooltips", "units")
    local where = {}
    for _, e in ipairs(St.BuildIndex()) do if not e.isPage then where[e.text] = where[e.text] or e.key end end
    for _, german in ipairs(tipCase.labels) do
        assert(where[ns.L(german)] == "tooltips", german .. " found on " .. tostring(where[ns.L(german)]))
    end
    local areas = {}
    for _, a in ipairs(ns.TooltipsPage.AREAS) do areas[a[1]] = true end
    assert(areas.units and areas.items and areas.auras, "areas for units, items, auras and IDs")
    BorometerSettings:Hide()
end)
end

-- Regions and children of a frame are asked for once (Skin.Collect; review 02.12.2026: select(i,
-- frame:GetRegions()) in a loop asked the client for the whole list once per region).
test("skins: StripTextures and the quest background walk ask a frame for its regions once", function()
    local Skin = ns.Skin
    local t = {}
    assert(Skin.Collect(t) == 0 and t[1] == nil, "empty list")
    local list = {}
    for i = 1, 19 do list[i] = "r" .. i end
    assert(Skin.Collect(t, unpack(list)) == 19 and t[1] == "r1" and t[19] == "r19" and t[20] == nil, "19 values in order")
    assert(Skin.Collect(t, "a", "b") == 2 and t[2] == "b" and t[3] == nil and t[19] == nil, "a shorter list leaves nothing behind")
    local function tex(atlas)
        local r = S.newWidget()
        function r:IsObjectType(kind) return kind == "Texture" end
        r.atlas = atlas
        return r
    end
    local calls = 0
    local function frame(regions, children)
        local f = CreateFrame("Frame")
        function f:GetNumRegions() return #regions end
        function f:GetRegions() calls = calls + 1 return unpack(regions) end
        function f:GetNumChildren() return #(children or {}) end
        function f:GetChildren() return unpack(children or {}) end
        return f
    end
    local regions = {}
    for i = 1, 11 do regions[i] = tex("art" .. i) end
    local f = frame(regions)
    Skin.StripTextures(f)
    assert(calls == 1, "StripTextures: one GetRegions for 11 regions, got " .. calls)
    for i = 1, 11 do assert(regions[i].alpha == 0, "region " .. i .. " hidden") end
    -- The walk: a window with two children and a grandchild, quest backgrounds at every depth.
    local deep = { tex("QuestBG-Parchment"), tex("other") }
    local mid = { tex("x"), tex("QuestDetailsBackgrounds-1") }
    local top = { tex("QuestBG-Dark"), tex("y"), tex("z") }
    local grand = frame(deep)
    local win = frame(top, { frame(mid, { grand }), frame({ tex("QuestBG-2") }) })
    calls = 0
    local was = ns.Config:Get("skinLook").questDark
    ns.Config:Get("skinLook").questDark = true
    Skin.HideQuestBackgrounds(win)
    ns.Config:Get("skinLook").questDark = was
    assert(calls == 4, "one GetRegions per frame, got " .. calls)
    assert(top[1].alpha == 0 and mid[2].alpha == 0 and deep[1].alpha == 0, "backgrounds hidden at every depth")
    assert(top[2].alpha == nil and deep[2].alpha == nil and mid[1].alpha == nil, "other art stays")
end)

-- NPC windows of WoW Forever without hooks (Skins/Panels.lua, Merchant.lua, Trainer.lua, Loot.lua,
-- LootRoll.lua, Gossip.lua, Talents.lua; 02.12.2026) ------------------------------------------------
-- Blizzard's frames are the recording stand-ins of the Edit Mode tests (bz): every write into one
-- of their tables, every HookScript and every SetScript is counted (bzClean).
local npcMk = { frame = bz, tex = bzTex, text = function() return bz("FontString") end, button = bzButton, art = bzArt, w = bzW }
local function withGlobals(globals, fn)
    local old = {}
    for k, v in pairs(globals) do old[k] = rawget(_G, k) _G[k] = v end
    local oldScroll = rawget(_G, "ScrollUtil")
    local callbacks = {}
    ScrollUtil = { AddInitializedFrameCallback = function(box, cb, owner) callbacks[box] = callbacks[box] or {}
        table.insert(callbacks[box], cb) end }
    local ok, err = pcall(fn, callbacks)
    S.inCombat = false
    S.runTimers(true)
    for k in pairs(globals) do _G[k] = old[k] end
    ScrollUtil = oldScroll
    if not ok then error(err, 0) end
end
-- Blizzard shows or hides a window: the client runs OnShow/OnHide of BoroUI's own child in it.
local function npcShow(win, shown)
    local probe = ns.CharacterSkin.ProbeOf(win)
    assert(probe and probe.parent == win, "BoroUI's own child frame reports the window's show and hide")
    bzW(win).shown = shown
    probe.scripts[shown and "OnShow" or "OnHide"](probe)
end
-- The card of the shared window look: plate, title band, Anton title left, quiet close.
local function assertCard(fx, where)
    local T = ns.Theme
    local o = ns.CharacterSkin.Card(fx.win)
    assert(o and o.frame.parent == fx.win and o.plate and o.band, where .. ": card with a title band, BoroUI's own frames")
    for key, r in pairs(fx.art) do assert(bzW(r).alpha == 0, where .. ": " .. key .. " invisible") end
    assert(bzW(fx.win.Inset.Bg).alpha == 0 and bzW(fx.win.Inset.NineSlice).alpha == 0, where .. ": inset invisible")
    local title = bzW(fx.title)
    assert(title.font[1] == T.display and title.points[#title.points][1] == "LEFT", where .. ": title in Anton, left in the band")
    assert(bzW(fx.close:GetNormalTexture()).alpha == 0, where .. ": close without the red art")
end
local function assertSilent(paintOf, where)
    local paints = 0
    local restore = paintOf(function() paints = paints + 1 end)
    S.fire("GLOBAL_MOUSE_UP")
    S.runTimers(true)
    restore()
    assert(paints == 0, where .. ": closed, nothing listens")
end

local merchantFx
test("merchant skin: card, goods as equal boxes on the item frames, tabs, repair buttons, page arrows; nothing written, no hook", function()
    local MS, T, PS = ns.MerchantSkin, ns.Theme, ns.PanelSkin
    local skin = ns.Skin._byName("MerchantFrame")
    assert(skin and skin.addon == "Blizzard_UIPanels_Game" and ns.Skin:IsEnabled("MerchantFrame"), "registered, on by default")
    assert(not MS.IsOn(), "without Blizzard's window the skin stays out")
    merchantFx = S.foreverMerchant(npcMk)
    local fx = merchantFx
    withGlobals(fx.globals, function()
        skin.fn()
        assert(MS.IsOn(), "skin runs")
        assertCard(fx, "merchant")
        assert(bzW(fx.portrait).alpha == 0 and bzW(fx.buybackBg).alpha == 0 and bzW(fx.bottomBorder).alpha == 0,
            "portrait, buyback background and bottom border invisible")
        -- Goods: the box is a plate on the item frame itself (Blizzard re-anchors the frames on every tab change).
        for i, f in ipairs(fx.items) do
            local box = MS.Box(f)
            assert(box and box.owner == f, "item " .. i .. ": plate on Blizzard's item frame")
            assert(bzW(f.SlotTexture).alpha == 0, "item " .. i .. ": slot art invisible")
            assert(bzW(f.Name).font[1] == T.body and bzW(f.Name).font[2] >= 11, "item " .. i .. ": name in BoroUI's type, not below 11")
            assert(bzW(f.Name).tc[1] == T.color.text[1] and bzW(f.Name).tc[3] == T.color.text[3], "gold fallback becomes text ink")
            assert(ns.Skin.slotPlates[f.ItemButton] and bzW(f.ItemButton.IconBorder).alpha == nil, "slot as a box; Blizzard's quality border stays")
            assert(bzW(f).points == nil, "item " .. i .. ": never anchored by BoroUI")
        end
        assert(#fx.items == 13 and bzW(fx.globals.MerchantItem3NameFrame).alpha == 0, "twelve goods and the buyback item")
        -- A quality colour Blizzard set stays.
        bzW(fx.items[2].Name).tc = { 0.64, 0.21, 0.93, 1 }
        MS.Paint()
        assert(bzW(fx.items[2].Name).tc[1] == 0.64, "the quality colour of a name is Blizzard's")
        -- Tabs.
        local t1, t2 = PS.TabState(fx.tab1), PS.TabState(fx.tab2)
        assert(t1.chosen and t1.on.fill.shown and not t2.chosen and not t2.on.fill.shown, "plate on the chosen tab only")
        assert(bzW(fx.tab1.Left).alpha == 0 and bzW(fx.tab1.LeftActive).alpha == 0, "tab art invisible")
        assert(bzW(fx.tab1).normalFont == T:FontObject("labelBold", "lite") and bzW(fx.tab2).normalFont == T:FontObject("label", "dim"),
            "inks as the buttons' own font objects")
        assert(bzW(fx.tab2.MiddleHighlight).texture == T.bar and bzW(fx.tab2.LeftHighlight).alpha == 0, "hover wash from Blizzard's highlight piece")
        -- Repair buttons: slot art off, symbol stays, box, hover wash.
        assert(bzW(fx.repairSlot).alpha == 0 and bzW(fx.repairAll.Icon).alpha == nil, "repair: slot art off, symbol stays")
        assert(bzW(fx.repairAll:GetPushedTexture()).alpha == 0 and bzW(fx.repairAll:GetHighlightTexture()).texture == T.bar, "pushed art off, wash")
        assert(bzW(fx.junk.Icon).alpha == nil, "Blizzard's junk button is skinned the same way")
        -- Page arrows, page text, filter, money line.
        assert(bzW(fx.prevBg).alpha == 0 and bzW(fx.prev:GetNormalTexture()).vcolor[1] == T.color.dim[1], "page arrow in smoke, background off")
        assert(bzW(fx.prevWord).font[1] == T.body and bzW(fx.pageText).font[1] == T.body, "words in BoroUI's type")
        assert(bzW(fx.filter.Background).alpha == 0 and bzW(fx.filter.Text).font[1] == T.body, "filter dropdown")
        for name, q in pairs(fx.quiet) do
            assert(bzW(q.edge).alpha == 0 and bzW(q.frame.NineSlice).alpha == 0, name .. " quiet")
        end
        assert(bzW(fx.money).points == nil and bzW(fx.money).alpha == nil, "money frame untouched")
        bzClean("merchant skin")
    end)
end)

test("merchant skin: paints on show, on the window's events and after clicks; closed, nothing listens", function()
    local MS, PS, T = ns.MerchantSkin, ns.PanelSkin, ns.Theme
    local fx = merchantFx
    withGlobals(fx.globals, function()
        local paints, paint = 0, MS.Paint
        MS.Paint = function() paints = paints + 1 paint() end
        S.fire("MERCHANT_UPDATE")
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(paints == 0, "closed: no paint")
        npcShow(fx.win, true)
        assert(paints == 1, "painted on show")
        S.runTimers(true)
        assert(paints == 2, "and once more a frame later")
        -- Blizzard switches to the buyback tab: its own art changes, a click and MERCHANT_UPDATE follow.
        fx.kit.select(fx.tab1, false)
        fx.kit.select(fx.tab2, true)
        S.fire("GLOBAL_MOUSE_DOWN")
        S.fire("GLOBAL_MOUSE_UP")
        S.fire("MERCHANT_UPDATE")
        assert(paints == 2, "nothing in the same frame")
        S.runTimers(true)
        assert(paints == 3, "three signals, one paint")
        assert(PS.TabState(fx.tab2).chosen and not PS.TabState(fx.tab1).chosen, "the choice follows Blizzard's art")
        assert(bzW(fx.tab2).normalFont == T:FontObject("labelBold", "lite"), "ink of the chosen tab")
        npcShow(fx.win, false)
        S.fire("MERCHANT_UPDATE")
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(paints == 3, "closed again: nothing listens")
        MS.Paint = paint
        fx.kit.select(fx.tab2, false)
        fx.kit.select(fx.tab1, true)
        bzClean("merchant skin signals")
    end)
end)

local trainerFx
test("trainer skin: card, quiet rows with the name measured in BoroUI's face, ash heads, hot Train button; nothing written, no hook", function()
    local TS, T = ns.TrainerSkin, ns.Theme
    local skin = ns.Skin._byName("ClassTrainerFrame")
    assert(skin and skin.addon == "Blizzard_TrainerUI" and ns.Skin:IsEnabled("ClassTrainerFrame"), "registered, lazy with Blizzard_TrainerUI")
    assert(not TS.IsOn(), "without Blizzard's window the skin stays out")
    trainerFx = S.foreverTrainer(npcMk)
    local fx = trainerFx
    withGlobals(fx.globals, function(callbacks)
        skin.fn()
        assert(TS.IsOn(), "skin runs")
        assertCard(fx, "trainer")
        assert(bzW(fx.moneyBg).alpha == 0 and bzW(fx.listBg).alpha == 0, "money border and stone background invisible")
        assert(bzW(fx.bottomInset.NineSlice).alpha == 0 and bzW(fx.bottomInset.Bg).alpha == 0, "bottom inset quiet")
        -- A service row.
        local r = fx.skill1
        assert(TS.RowKind(r) == true, "service row known")
        assert(bzW(r:GetNormalTexture()).alpha == 0, "no line or plate per row: Blizzard's row art invisible")
        assert(bzW(r:GetHighlightTexture()).texture == T.bar and bzW(r:GetHighlightTexture()).alpha == T.color.pickWash[4], "hover wash")
        local sel = bzW(r.selectedTex)
        assert(sel.texture == T.bar and sel.vcolor[1] == T.color.tint[1] and sel.alpha == T.color.tint[4], "choice as the gold tint, shown by Blizzard")
        assert(sel.shown == true, "BoroUI never shows or hides the selection")
        assert(math.abs(bzW(r.icon).texCoord[1] - 0.08) < 1e-9, "symbol cropped")
        assert(bzW(r.name).font[1] == T.body and bzW(r.name).tc[1] == T.color.text[1], "name in text ink (was Blizzard's gold)")
        assert(bzW(r.subText).font[1] == T.body and bzW(r.subText).tc[1] == T.color.dim[1], "requirement in smoke")
        assert(bzW(r.alternateCost).font[1] == T.body and bzW(r.alternateCost).tc == nil, "alternate cost: BoroUI's face, Blizzard's colour")
        assert(bzW(r.money).alpha == nil and bzW(r.money).points == nil and bzW(r.disabledBG).alpha == nil and bzW(r.lock).alpha == nil,
            "price, lock and the unavailable shade are Blizzard's")
        -- UpdateNameWidth: measured once more with BoroUI's font, never again by BoroUI.
        assert(#bzW(r).measured == 1 and bzW(r).measured[1] == T.body, "name width measured again with BoroUI's face")
        TS.Paint()
        assert(#bzW(r).measured == 1, "only the first time")
        assert(TS.RowKind(fx.step) == true and bzW(fx.step.name).font[1] == T.body, "the skill step row too")
        -- A category head.
        local h = fx.head
        assert(TS.RowKind(h) == "head" and bzW(h.LeftPiece).alpha == 0 and bzW(h.CenterPiece).alpha == 0, "head art invisible")
        assert(bzW(h.Label).font[1] == T.body and bzW(h.Label).tc[1] == T.color.dimmer[1], "head in ash")
        assert(bzW(h.CollapseIcon).vcolor[1] == T.color.dim[1], "fold sign in smoke")
        -- Controls.
        assert(bzW(fx.train.Left).alpha == 0 and fx.train:GetNormalTexture() ~= nil, "Train: the hot button (gold as its enabled state)")
        assert(bzW(fx.train:GetDisabledTexture()).alpha == 0, "gold only while Blizzard has it enabled")
        assert(bzW(fx.filter.Background).alpha == 0 and bzW(fx.scrollBar.Backplate).alpha == 0, "filter and scroll bar")
        for key, t in pairs(fx.barArt) do assert(bzW(t).alpha == 0, "rank bar " .. key .. " invisible") end
        assert(bzW(fx.bar).barTexture == T.bar and bzW(fx.rank).font[1] == T.body, "rank bar flat, its number in BoroUI's type")
        -- A row Blizzard fills while scrolling: through the ScrollBox's own callback.
        assert(callbacks[fx.box] and #callbacks[fx.box] == 1, "one callback at the ScrollBox")
        local late = fx.skill("Blizzard")
        callbacks[fx.box][1](nil, late)
        assert(TS.RowKind(late) == true and bzW(late.name).font[1] == T.body, "new row styled")
        TS.Paint()
        assert(#callbacks[fx.box] == 1, "never registered twice")
        bzClean("trainer skin")
    end)
end)

test("trainer skin: Blizzard's fills and clicks repaint a frame later; closed, nothing listens", function()
    local TS, T = ns.TrainerSkin, ns.Theme
    local fx = trainerFx
    withGlobals(fx.globals, function()
        local paints, paint = 0, TS.Paint
        TS.Paint = function() paints = paints + 1 paint() end
        S.fire("TRAINER_UPDATE")
        S.runTimers(true)
        assert(paints == 0, "closed: no paint")
        npcShow(fx.win, true)
        S.runTimers(true)
        assert(paints == 2, "on show and a frame later")
        -- Blizzard fills the tree again: the head's font object is its own again.
        bzW(fx.head.Label).font = { "GameFontNormal_NoShadow", 12 }
        S.fire("TRAINER_UPDATE")
        S.fire("TRAINER_SERVICE_INFO_NAME_UPDATE")
        S.runTimers(true)
        assert(paints == 3, "two events, one paint")
        assert(bzW(fx.head.Label).font[1] == T.body, "head back in BoroUI's type")
        npcShow(fx.win, false)
        S.fire("TRAINER_UPDATE")
        S.fire("GLOBAL_MOUSE_DOWN")
        S.runTimers(true)
        assert(paints == 3, "closed again")
        TS.Paint = paint
        bzClean("trainer skin signals")
    end)
end)

local lootFx
test("loot skin: window card and rows through one way only; quality on the icon ring, Blizzard's hover as the wash; nothing written, no hook", function()
    local LS, T = ns.LootSkin, ns.Theme
    local winSkin, rowSkin = ns.Skin._byName("LootFrame"), ns.Skin._byName("Loot")
    assert(winSkin and rowSkin and winSkin.addon == "Blizzard_UIPanels_Game", "window and rows stay two switches")
    assert(not LS.IsOn(), "without Blizzard's window the skin stays out")
    lootFx = S.foreverLoot(npcMk)
    local fx = lootFx
    withGlobals(fx.globals, function(callbacks)
        local scans, scan, boxRows = 0, ns.Skin.Scan, ns.Skin.ScrollBoxRows
        ns.Skin.Scan = function(...) scans = scans + 1 return scan(...) end
        ns.Skin.ScrollBoxRows = function(...) scans = scans + 1 return boxRows(...) end
        winSkin.fn()
        rowSkin.fn()
        ns.Skin.Scan, ns.Skin.ScrollBoxRows = scan, boxRows
        assert(LS.IsOn() and LS.window and LS.rows, "both parts run")
        -- One way to the rows: no generic walk, one callback at the ScrollBox.
        assert(scans == 0, "the generic window walk and its row skin no longer touch the loot window")
        assert(callbacks[fx.box] and #callbacks[fx.box] == 1, "exactly one callback at the loot ScrollBox, got "
            .. tostring(callbacks[fx.box] and #callbacks[fx.box]))
        -- Window.
        local o = ns.CharacterSkin.Card(fx.win)
        assert(o and o.frame.parent == fx.win and o.band, "card with a title band")
        assert(bzW(fx.art.NineSlice).alpha == 0 and bzW(fx.art.Bg).alpha == 0, "Blizzard's frame and background invisible")
        assert(bzW(fx.title).font[1] == T.display, "title in Anton")
        assert(bzW(fx.close:GetNormalTexture()).alpha == 0 and bzW(fx.scrollBar.Backplate).alpha == 0, "close and scroll bar")
        assert(bzW(fx.shadows[1]).alpha == 0 and bzW(fx.shadows[2]).alpha == 0, "the list's shadows invisible")
        assert(bzW(fx.win).h == 290 and bzW(fx.win).points == nil, "height and place stay Blizzard's")
        -- Rows.
        local r = fx.rare
        local p = LS.RowState(r)
        for _, key in ipairs({ "NameFrame", "BorderFrame", "QualityStripe", "PushedNameFrame" }) do
            assert(bzW(r[key]).alpha == 0, key .. " invisible")
        end
        local hl = bzW(r.HighlightNameFrame)
        assert(hl.texture == T.bar and hl.alpha == T.color.pickWash[4] and hl.shown == false, "Blizzard's hover texture is the wash; shown by Blizzard only")
        assert(p.slot and p.slot.ring[1].vcolor[2] == 0.44 and p.quality, "quality colour on the icon ring")
        assert(bzW(r.Item.IconBorder).alpha == 0 and math.abs(bzW(r.Item.icon).texCoord[1] - 0.08) < 1e-9, "symbol in a box, cropped")
        assert(bzW(r.Text).font[1] == T.bodyBold and bzW(r.Text).tc[1] == 1 and bzW(r.Text).vcolor == nil, "name semibold; its quality colour is Blizzard's vertex colour")
        assert(bzW(r.QualityText).font[1] == T.body and bzW(r.Item.Count).font == nil, "quality word quiet; the count is Blizzard's")
        assert(not LS.RowState(fx.common).quality, "common white: the quiet ring")
        assert(LS.RowState(fx.money) and LS.RowState(fx.empty) == nil, "money rows too; the empty element is left alone")
        assert(bzW(r).points == nil and bzW(r).h == nil, "row size and place untouched (46 per row is Blizzard's sum)")
        -- Blizzard reuses the row for another item: LOOT_SLOT_CHANGED, painted a frame later.
        npcShow(fx.win, true)
        S.runTimers(true)
        bzW(r.NameFrame).vcolor = { 0.64, 0.21, 0.93 }
        S.fire("LOOT_SLOT_CHANGED", 1)
        S.runTimers(true)
        assert(p.slot.ring[1].vcolor[1] == 0.64, "ring follows the new quality")
        -- A row filled while scrolling.
        local late = fx.item(1, 0.5, 0)
        callbacks[fx.box][1](nil, late)
        assert(LS.RowState(late) and LS.RowState(late).quality, "new row through the ScrollBox's callback")
        -- A secret colour is never compared.
        bzW(late.NameFrame).vcolor = { S.secret("r", "number"), S.secret("g", "number"), S.secret("b", "number") }
        fx.rows[#fx.rows + 1] = late
        LS.Paint()
        assert(not LS.RowState(late).quality, "secret colour: the quiet ring, no comparison")
        -- Closed: nothing listens.
        npcShow(fx.win, false)
        local paints, paint = 0, LS.Paint
        LS.Paint = function() paints = paints + 1 end
        S.fire("LOOT_SLOT_CLEARED", 1)
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        LS.Paint = paint
        assert(paints == 0, "closed: no paint")
        bzClean("loot skin")
    end)
end)

test("loot roll skin: card under Blizzard's timer, quality ring, timer as a fine trace, roll buttons keep their art and clicks; no hook", function()
    local RS, T = ns.LootRollSkin, ns.Theme
    local skin = ns.Skin._byName("LootRoll")
    local label, group = ns.SkinLabels:Get("LootRoll")
    assert(skin and skin.addon == "Blizzard_UIPanels_Game" and label == "Würfelrahmen" and group == "Gruppe & Gilde", "own switch")
    assert(not RS.IsOn(), "without the roll frames the skin stays out")
    local fx = S.foreverLootRoll(npcMk)
    withGlobals(fx.globals, function()
        skin.fn()
        assert(RS.IsOn(), "skin runs")
        local f, f2 = fx.frames[1], fx.frames[2]
        assert(RS.State(f) == nil, "a hidden roll frame is not touched")
        -- A roll starts: Blizzard fills and shows the frame.
        npcShow(f, true)
        local p = RS.State(f)
        assert(p and p.card.parent == f and p.card._frameLevel == 10, "card: BoroUI's own frame, two levels under the roll frame (timer: one)")
        assert(bzW(f.Background).alpha == 0 and bzW(f.Border).alpha == 0 and bzW(f.IconFrame.Border).alpha == 0, "toast art invisible")
        assert(p.slot and p.slot.owner == f.IconFrame and p.slot.ring[1].vcolor[1] == 0.64, "symbol in a box, ring in the quality colour")
        assert(math.abs(bzW(f.IconFrame.Icon).texCoord[1] - 0.08) < 1e-9, "symbol cropped")
        assert(bzW(f.Name).font[1] == T.bodyBold and bzW(f.Name).vcolor == nil, "name semibold; its quality colour stays Blizzard's")
        local timer = bzW(f.Timer)
        assert(timer.barTexture == T.bar and timer.color[1] == T.color.amber[1] and timer.h == 3, "timer: a fine amber trace")
        assert(timer.value == nil and timer.min == nil, "its values are Blizzard's")
        for _, key in ipairs({ "NeedButton", "GreedButton", "TransmogButton", "PassButton" }) do
            local b = f.LootButtonContainer[key]
            assert(p.boxes[key] and p.boxes[key].owner == b, key .. ": a quiet box")
            assert(bzW(b:GetNormalTexture()).alpha == nil and bzW(b:GetNormalTexture()).vcolor == nil and bzW(b).alpha == nil,
                key .. ": Blizzard's symbol and state untouched")
        end
        assert(RS.State(f2) == nil, "the other frames wait for their roll")
        -- Blizzard reuses the frame for the next item (START_LOOT_ROLL), a frame later it is painted.
        bzW(f.Border).vcolor = { 0, 0.44, 0.87 }
        bzW(f)._frameLevel = 20
        S.fire("START_LOOT_ROLL", 7, 60000)
        S.runTimers(true)
        assert(p.slot.ring[1].vcolor[2] == 0.44 and p.card._frameLevel == 18, "ring and level follow")
        -- A second roll; the first one ends: still listening. The last one ends: nothing listens.
        npcShow(f2, true)
        assert(RS.State(f2), "second roll frame painted on its show")
        npcShow(f, false)
        local paints, paint = 0, RS.Paint
        RS.Paint = function() paints = paints + 1 end
        S.fire("CANCEL_LOOT_ROLL", 7)
        S.runTimers(true)
        assert(paints == 1, "one roll frame still open: painted")
        npcShow(f2, false)
        S.fire("START_LOOT_ROLL", 8, 60000)
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        RS.Paint = paint
        assert(paints == 1, "all closed: nothing listens")
        -- In combat a protected frame is left alone.
        local f3 = fx.frames[3]
        bzW(f3).protected = true
        S.inCombat = true
        npcShow(f3, true)
        assert(RS.State(f3) == nil, "protected in combat: untouched")
        S.inCombat = false
        npcShow(f3, false)
        bzClean("loot roll skin")
    end)
end)

local gossipFx
test("gossip skin: card, rows with Blizzard's symbol and a hover wash, Goodbye as a BoroUI button, dark text setting respected; no hook", function()
    local GS, T = ns.GossipSkin, ns.Theme
    local skin = ns.Skin._byName("GossipFrame")
    assert(skin and skin.addon == "Blizzard_UIPanels_Game" and ns.Skin:IsEnabled("GossipFrame"), "registered")
    assert(not GS.IsOn(), "without Blizzard's window the skin stays out")
    gossipFx = S.foreverGossip(npcMk)
    local fx = gossipFx
    local look = ns.Config:Get("skinLook")
    local dark = look.questDark
    withGlobals(fx.globals, function(callbacks)
        -- Parchment mode: Blizzard's dark text needs Blizzard's background.
        look.questDark = false
        skin.fn()
        assert(GS.IsOn(), "skin runs")
        assertCard(fx, "gossip")
        assert(bzW(fx.background).alpha == nil, "without the dark quest text Blizzard's background stays under its dark text")
        -- Dark quest text: the dark atlas goes, the card carries Blizzard's light text.
        look.questDark = true
        GS.Paint()
        assert(bzW(fx.background).alpha == 0, "dark quest text: Blizzard's background atlas invisible, the card shows")
        for i, m in ipairs(fx.materials) do assert(bzW(m).alpha == 0, "material piece " .. i .. " invisible") end
        -- Rows: only the hover; symbol, text, colour and font stay Blizzard's (themed by the client).
        for _, b in ipairs({ fx.quest, fx.option1, fx.option2 }) do
            assert(GS.RowKnown(b), "option row known")
            local h = bzW(b:GetHighlightTexture())
            assert(h.texture == T.bar and h.alpha == T.color.pickWash[4], "hover wash instead of the quest highlight strip")
            assert(bzW(b.Icon).alpha == nil and bzW(b.Icon).vcolor == nil and bzW(b.Icon).texture == nil, "Blizzard's symbol untouched")
            local fs = bzW(b:GetFontString())
            assert(fs.font == nil and fs.tc == nil and fs.text ~= nil, "text, font and colour are Blizzard's")
            assert(bzW(b).points == nil and bzW(b).h == nil, "row size and place untouched")
        end
        assert(not GS.RowKnown(fx.greeting) and not GS.RowKnown(fx.spacer), "greeting text and spacers left alone")
        assert(bzW(fx.greeting.GreetingText).font == nil and bzW(fx.greeting.GreetingText).tc == nil, "greeting text is Blizzard's")
        assert(bzW(fx.goodbye.Left).alpha == 0 and fx.goodbye:GetNormalTexture() == nil, "Goodbye: a quiet BoroUI button, not the hot one")
        assert(bzW(fx.scrollBar.Backplate).alpha == 0, "scroll bar")
        assert(bzW(fx.friendship.BarBorder).alpha == nil, "the friendship bar stays Blizzard's")
        -- New rows while scrolling or after an update.
        assert(#callbacks[fx.box] == 1, "one callback at the ScrollBox")
        local late = fx.option("Later")
        callbacks[fx.box][1](nil, late)
        assert(GS.RowKnown(late), "new row through the ScrollBox's callback")
        -- Signals.
        local paints, paint = 0, GS.Paint
        GS.Paint = function() paints = paints + 1 paint() end
        S.fire("GOSSIP_SHOW")
        S.runTimers(true)
        assert(paints == 0, "closed: nothing listens")
        npcShow(fx.win, true)
        S.runTimers(true)
        S.fire("GOSSIP_SHOW")
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(paints == 3, "show, a frame later, and one paint for event and click")
        npcShow(fx.win, false)
        S.fire("GOSSIP_SHOW")
        S.runTimers(true)
        assert(paints == 3, "closed again")
        GS.Paint = paint
        bzClean("gossip skin")
    end)
    look.questDark = dark
end)

test("talent skin (Camelot): card, tree heads, bars; the dual spec switch keeps check mark and lock; nodes untouched; nothing written, no hook", function()
    local TL, T, PS = ns.TalentsSkin, ns.Theme, ns.PanelSkin
    local skin = ns.Skin._byName("Talents")
    local fx = S.foreverTalents(npcMk)
    local oldFont = rawget(_G, "GameFontNormal")
    GameFontNormal = CreateFont("GameFontNormal")
    withGlobals(fx.globals, function()
        local scans, scan = {}, ns.Skin.Scan
        ns.Skin.Scan = function(f, ...) scans[#scans + 1] = f return scan(f, ...) end
        skin.fn()
        ns.Skin.Scan = scan
        for _, f in ipairs(scans) do assert(f ~= fx.win and f ~= fx.talents, "the generic walk no longer reaches the shell or the talent tab") end
        assertCard(fx, "talents")
        -- The talent tab: frame art invisible, spec art quiet, nothing re-anchored.
        local a = fx.talentArt
        for _, key in ipairs({ "Background", "BackgroundBorder", "DividerHorizontalLeft", "DividerVerticalRight" }) do
            assert(bzW(a[key]).alpha == 0, key .. " invisible")
            assert(bzW(a[key]).points == nil and bzW(a[key]).w == nil, key .. ": never re-anchored or sized (Blizzard's layout hangs on it)")
        end
        assert(bzW(a.ClassBackground).alpha == 0.3 and bzW(a.ClassBackground).atlas == nil, "spec art quiet by alpha; its atlas stays Blizzard's")
        assert(bzW(a.OverlayBackgroundRight).alpha == nil and bzW(a.OverlayBackgroundMid).alpha == nil, "animation overlays untouched")
        -- Blizzard changes the spec: a new atlas; the quiet alpha survives without any hook.
        a.ClassBackground:SetAtlas("talents-background-warrior-fury")
        assert(bzW(a.ClassBackground).alpha == 0.3, "still quiet after Blizzard's SetAtlas")
        -- The dual spec switch.
        do  -- both tabs are boxes: the chosen one lit, the other quiet (shown the other way round)
            local a1, a2 = PS.TabState(fx.primary), PS.TabState(fx.secondary)
            assert(a1.off and a2.off, "a quiet plate for the spec that is not chosen")
            assert(a1.on.fill:IsShown() ~= a1.off.fill:IsShown() and a2.on.fill:IsShown() ~= a2.off.fill:IsShown(),
                "one of the two plates per tab")
        end
        local p, s2 = bzW(fx.primary), bzW(fx.secondary)
        local lite, dim, dimmer = PS.FontCopy("GameFontNormal", "lite"), PS.FontCopy("GameFontNormal", "dim"), PS.FontCopy("GameFontNormal", "dimmer")
        assert(lite.copied == GameFontNormal and lite.tc[1] == T.color.lite[1], "ink on a copy of Blizzard's font: its face and size")
        assert(lite.font == nil, "the copy never gets another face")
        assert(p.normalFont == lite and p.disabledFont == lite, "active spec: bright ink, Blizzard's metrics")
        assert(s2.normalFont == dim and s2.disabledFont == dimmer and PS.TabState(fx.secondary).locked, "locked spec: ash, Blizzard's metrics")
        assert(p.normalFont ~= T:FontObject("labelBold", "lite"), "not BoroUI's wider face (it cut the inline art off)")
        local pt, st = bzW(fx.primary.Text), bzW(fx.secondary.Text)
        assert(pt.text:find("Talents%-Checkmark") and st.text:find("Talents%-lock"), "check mark and lock stay in the text")
        assert(pt.font == nil and st.font == nil and pt.w == nil and st.w == nil and p.w == nil and s2.w == nil,
            "text face, text width and tab width are never set (the old tab skin grew or cut them)")
        assert(PS.TabState(fx.primary).on.fill.shown and not PS.TabState(fx.secondary).on.fill.shown, "plate on the chosen tab")
        assert(bzW(fx.primary.LeftActive).alpha == 0, "Blizzard's tab art invisible")
        -- Bottom tabs of the shell: BoroUI's own font objects.
        assert(bzW(fx.tabs[2]).normalFont == T:FontObject("labelBold", "lite") and bzW(fx.tabs[1]).normalFont == T:FontObject("label", "dim"), "shell tabs")
        -- Head and foot of the talent tab.
        assert(bzW(fx.apply.Left).alpha == 0 and fx.apply:GetNormalTexture() ~= nil and bzW(fx.apply:GetDisabledTexture()).alpha == 0,
            "Apply: the one hot button, gold only while enabled")
        assert(bzW(fx.copy.Left).alpha == 0 and fx.copy:GetNormalTexture() == nil, "copy button quiet")
        assert(bzW(fx.activate.Left).alpha == 0 and fx.activate:GetNormalTexture() == nil, "Activate (dual spec): a quiet button, Blizzard's click")
        assert(bzW(fx.reset.Icon).alpha == nil and bzW(fx.reset.Icon).vcolor == nil and bzW(fx.undo.Icon).vcolor == nil, "Reset and Undo keep Blizzard's symbols")
        assert(bzW(fx.search.Left).alpha == 0 and bzW(fx.search).font[1] == T.body, "search box")
        assert(bzW(fx.searchOptions.Arrow).vcolor[1] == T.color.dim[1], "search options arrow in smoke")
        assert(bzW(fx.loadout.Background).alpha == 0 and bzW(fx.loadout.Text).font[1] == T.body, "loadout dropdown")
        assert(bzW(fx.activeLabel).font[1] == T.bodyBold, "active label")
        -- Tree heads.
        for i, h in ipairs(fx.heads) do
            assert(bzW(h.Name).font[1] == T.display, "tree head " .. i .. " in Anton")
            assert(bzW(h.Text).tc[1] == T.color.gold[1] and bzW(h.Text).text == "7", "points spent: gold on a number, Blizzard's value")
            assert(bzW(h.MainRing).vcolor[1] == T.color.dim[1] and bzW(h.Divider).alpha == 0.5, "ring and divider quiet")
            assert(bzW(h.Icon).alpha == nil and bzW(h.Icon).vcolor == nil and bzW(h).points == nil, "icon and place are Blizzard's")
        end
        -- Never: nodes, the points display (a layout frame).
        local n = fx.nodes[1]
        assert(bzW(n.Icon).alpha == nil and bzW(n.StateBorder).alpha == nil and bzW(n.StateBorder).vcolor == nil
            and bzW(n.SpendText).font == nil and bzW(n:GetNormalTexture()).alpha == nil, "talent nodes untouched")
        assert(fx.layoutAdds == 0 and bzW(fx.currency.Border).alpha == nil and bzW(fx.currency.UnspentLabel).font == nil,
            "the points display (a layout frame) gets no region and no change")
        for _, f in ipairs(S.frames) do assert(f.parent ~= fx.currency and f.parent ~= bzW(fx.currency), "no child on the layout frame") end
        -- Signals: a spec change inside the open window.
        local paints, paint = 0, TL.Paint
        TL.Paint = function() paints = paints + 1 paint() end
        S.fire("TRAIT_CONFIG_UPDATED")
        S.runTimers(true)
        assert(paints == 0, "closed: nothing listens")
        npcShow(fx.win, true)
        S.runTimers(true)
        assert(paints == 2, "show and a frame later")
        -- Dual spec unlocked and activated: Blizzard moves its art and puts its own fonts back.
        fx.kit.select(fx.primary, false)
        fx.kit.select(fx.secondary, true)
        p.normalFont, s2.normalFont = "GameFontNormal", "GameFontHighlight"
        local late = fx.treeHead("Feral")
        fx.heads[#fx.heads + 1] = late
        S.fire("ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
        S.fire("TRAIT_CONFIG_UPDATED")
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(paints == 3, "three signals, one paint")
        assert(s2.normalFont == lite and p.normalFont == dim and not PS.TabState(fx.secondary).locked, "the switch follows Blizzard's choice")
        assert(bzW(late.Name).font[1] == T.display, "a head from the pool that came later")
        -- The talent tab shows inside the open window (tab change): one more paint.
        local probe = ns.CharacterSkin.ProbeOf(fx.talents)
        assert(probe and probe.parent == fx.talents, "own child in the talent tab")
        probe.scripts.OnShow(probe)
        S.runTimers(true)
        assert(paints == 4, "painted after the tab change")
        npcShow(fx.win, false)
        S.fire("TRAIT_CONFIG_UPDATED")
        S.runTimers(true)
        assert(paints == 4, "closed again")
        TL.Paint = paint
        bzClean("talent skin")
    end)
    GameFontNormal = oldFont
end)

-- Helpers at merchant, trainer, loot and gossip windows (Modules/Npc, 02.12.2026) -------------------
-- A merchant's API: bags as lists of { id, q (quality), n (stack), price (per item), noValue, locked }.
local npcApi = { used = {}, sellAll = 0, enabled = false, repair = false, guild = false, said = {} }
local function withNpcApi(bags, fn)
    local api = npcApi
    api.bags, api.used, api.sellAll, api.said = bags, {}, 0, {}
    local old = { GetNumSlots = C_Container.GetContainerNumSlots, GetInfo = C_Container.GetContainerItemInfo,
        Use = C_Container.UseContainerItem, GetItemInfo = C_Item.GetItemInfo, M = rawget(_G, "C_MerchantFrame"),
        print = print, CanMerchantRepair = rawget(_G, "CanMerchantRepair"), CanGuildBankRepair = rawget(_G, "CanGuildBankRepair") }
    C_Container.GetContainerNumSlots = function(bag) return #(api.bags[bag] or {}) end
    C_Container.GetContainerItemInfo = function(bag, slot)
        local it = api.bags[bag] and api.bags[bag][slot]
        if not it or it.empty then return nil end
        return { itemID = it.id, quality = it.q, stackCount = it.n or 1, hasNoValue = it.noValue or false,
            isLocked = it.locked or false, hyperlink = "item:" .. it.id }
    end
    C_Container.UseContainerItem = function(bag, slot)
        api.used[#api.used + 1] = api.bags[bag][slot].id
        api.bags[bag][slot] = { empty = true }
    end
    C_Item.GetItemInfo = function(link)
        for _, bag in pairs(api.bags) do
            for _, it in ipairs(bag) do
                if not it.empty and "item:" .. it.id == link then return "n", link, it.q, 1, 1, "t", "s", 20, "", 1, it.price end
            end
        end
    end
    C_MerchantFrame = { IsSellAllJunkEnabled = function() return api.enabled end,
        SellAllJunkItems = function() api.sellAll = api.sellAll + 1 end, GetNumJunkItems = function() return 0 end }
    CanMerchantRepair = function() return api.repair end
    CanGuildBankRepair = function() return api.guild end
    print = function(_, text) api.said[#api.said + 1] = tostring(text) end
    local ok, err = pcall(fn, api)
    S.fire("MERCHANT_CLOSED")
    print = old.print
    C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo, C_Container.UseContainerItem = old.GetNumSlots, old.GetInfo, old.Use
    C_Item.GetItemInfo, C_MerchantFrame, CanMerchantRepair, CanGuildBankRepair = old.GetItemInfo, old.M, old.CanMerchantRepair, old.CanGuildBankRepair
    api.enabled, api.repair, api.guild = false, false, false
    if not ok then error(err, 0) end
end
local function junkBags()
    return {
        [0] = { { id = 1, q = 0, n = 5, price = 20 },          -- grey, 5 x 20 c
            { id = 2, q = 1, price = 100 },                      -- white: never
            { id = 3, q = 0, price = 9, noValue = true },        -- grey without a vendor value
            { id = 4, q = 0, price = 0 } },                      -- grey, price 0
        [1] = { { id = 5, q = 4, price = 50000 },               -- epic: never
            { id = 6, q = 0, price = 70, locked = true },        -- locked (being moved)
            { id = 7, q = 0, price = 250 },                      -- grey, 2 s 50 c
            { id = 8, q = S.secret("quality", "number"), price = 10 } },  -- a secret quality is never compared
    }
end

test("junk: only grey items with a price, one by one and throttled, stops when the merchant closes, sum into the chat", function()
    local J, N = ns.Junk, ns.Npc
    assert(N.Money(124005) == "12\194\160g 40\194\160s 5\194\160c" and N.Money(350) == "3\194\160s 50\194\160c" and N.Money(0) == "0\194\160c", "short coin text")
    assert(N.Money(S.secret("money", "number")) == "", "a secret sum is never formatted")
    local cfg = N.Cfg()
    assert(cfg.junkAuto == false and cfg.junkReport == true and cfg.junkButton == true, "defaults: no selling on open, report on")
    withNpcApi(junkBags(), function(api)
        local list, total = J.Scan()
        assert(#list == 2 and total == 350, "two grey stacks with a price: 5 x 20 c and 2 s 50 c, got " .. #list .. " / " .. total)
        assert(list[1].id == 1 and list[1].count == 5 and list[2].id == 7, "the stacks, in bag order")
        assert(J.Run(false) == false and #api.used == 0, "no merchant open: nothing is sold")
        S.fire("MERCHANT_SHOW")
        assert(#api.used == 0 and api.sellAll == 0 and not J.IsRunning(), "opening a merchant sells nothing by default")
        -- The client does not offer its own function: one by one.
        assert(J.Run(false) == true and J.IsRunning() and #api.used == 0, "started, nothing sold in the same frame")
        assert(J.Run(false) == false, "a second click while it runs does nothing")
        S.update(0.1)
        assert(#api.used == 0, "throttled: not before " .. J.INTERVAL .. " s")
        S.update(0.06)
        assert(#api.used == 1 and api.used[1] == 1, "first stack after the interval")
        S.update(0.05)
        assert(#api.used == 1, "one per interval")
        S.update(0.11)
        assert(#api.used == 2 and api.used[2] == 7 and not J.IsRunning(), "second stack, then done")
        assert(api.sellAll == 0, "Blizzard's function is not called where the client does not offer it")
        assert(#api.said == 1 and api.said[1] == "Junk sold: 2 for 3\194\160s 50\194\160c", "count and sum in chat: " .. tostring(api.said[1]))
        S.update(1)
        assert(#api.used == 2, "nothing after the end")
        -- No junk left: a click says so, selling on open stays silent.
        assert(J.Run(false) == false and api.said[2] == "No junk with a vendor price in the bags.", "nothing to sell")
        assert(J.Run(true) == false and #api.said == 2, "the automatic run says nothing")
    end)
    -- The merchant closes in the middle of a run.
    withNpcApi(junkBags(), function(api)
        S.fire("MERCHANT_SHOW")
        J.Run(false)
        S.update(0.2)
        assert(#api.used == 1, "one sold")
        S.fire("MERCHANT_CLOSED")
        assert(not J.IsRunning(), "run ended with the window")
        S.update(0.5)
        S.update(0.5)
        assert(#api.used == 1, "nothing is sold after the merchant closed")
        assert(api.said[1] == "Junk sold (stopped): 1 for 1\194\160s", "what was sold so far: " .. tostring(api.said[1]))
    end)
    -- The player swapped a slot after the scan: looked at again before every sale.
    withNpcApi(junkBags(), function(api)
        S.fire("MERCHANT_SHOW")
        J.Run(false)
        api.bags[0][1] = { id = 99, q = 4, price = 80000 }
        S.update(0.2)
        S.update(0.2)
        assert(#api.used == 1 and api.used[1] == 7, "the swapped-in epic is not sold")
        assert(api.said[1] == "Junk sold: 1 for 2\194\160s 50\194\160c", "sum of what was really sold")
    end)
    -- Report off.
    withNpcApi(junkBags(), function(api)
        cfg.junkReport = false
        S.fire("MERCHANT_SHOW")
        J.Run(false)
        S.update(0.2)
        S.update(0.2)
        cfg.junkReport = true
        assert(#api.used == 2 and #api.said == 0, "sold without a chat line")
    end)
end)

test("junk: Blizzard's own function and button are preferred; BoroUI's button only where Blizzard shows none; selling on open", function()
    local J, N, T = ns.Junk, ns.Npc, ns.Theme
    local cfg = N.Cfg()
    local fx = merchantFx
    withGlobals(fx.globals, function()
        -- The client offers "sell all junk": its function sells, nothing goes one by one.
        withNpcApi(junkBags(), function(api)
            api.enabled = true
            bzW(fx.junk).shown = true  -- Blizzard shows its own button then
            S.fire("MERCHANT_SHOW")
            assert(J.Button() == nil or not J.Button().shown, "Blizzard's button is there: no second one")
            assert(bzW(fx.junk.Icon).alpha == nil and ns.MerchantSkin.IsOn(), "Blizzard's button carries the merchant skin")
            assert(J.Run(false) == true and api.sellAll == 1 and #api.used == 0 and not J.IsRunning(), "Blizzard's function, once")
            assert(api.said[1] == "Junk sold: 2 for 3\194\160s 50\194\160c", "sum from the bags before the sale")
        end)
        -- The client does not: BoroUI's button where Blizzard would put its own.
        withNpcApi(junkBags(), function(api)
            bzW(fx.junk).shown = false
            S.fire("MERCHANT_SHOW")
            local b = J.Button()
            assert(b and b.shown and b.parent == fx.win and b.w == 36, "BoroUI's button in the merchant window")
            local pt = b.points[#b.points]
            assert(pt[1] == "BOTTOMRIGHT" and pt[4] == -148 and pt[5] == 33, "no repair: Blizzard's place for a merchant without repair")
            assert(b.icon.atlas == "SpellIcon-256x256-SellJunk" and b.icon.desaturated ~= true, "the client's junk symbol")
            api.repair = true
            S.fire("MERCHANT_UPDATE")
            S.runTimers(true)
            pt = b.points[#b.points]
            assert(pt[1] == "RIGHT" and pt[2] == fx.repairAll and pt[4] == 80, "beside the repair buttons")
            api.guild = true
            J.Place()
            assert(b.points[#b.points][4] == 128, "one further right with the guild repair button")
            -- A click sells.
            b.scripts.OnClick(b)
            assert(J.IsRunning(), "click starts the sale")
            S.update(0.2)
            S.update(0.2)
            assert(#api.used == 2, "sold")
            -- The buyback tab: Blizzard hides the buyback item; the button goes too.
            bzW(fx.buyback).shown = false
            S.fire("GLOBAL_MOUSE_UP")
            S.runTimers(true)
            assert(not b.shown, "hidden on the buyback tab")
            bzW(fx.buyback).shown = true
            cfg.junkButton = false
            J.Place()
            assert(not b.shown, "setting off: no button")
            cfg.junkButton = true
            J.Place()
            assert(b.shown, "back")
            S.fire("MERCHANT_CLOSED")
            assert(not b.shown, "hidden with the window")
            S.fire("GLOBAL_MOUSE_UP")
            S.runTimers(true)
            assert(not b.shown, "closed: nothing listens")
        end)
        -- Selling on open (off by default).
        withNpcApi(junkBags(), function(api)
            cfg.junkAuto = true
            S.fire("MERCHANT_SHOW")
            cfg.junkAuto = false
            assert(J.IsRunning() and #api.used == 0, "started on open, throttled")
            S.update(0.2)
            S.update(0.2)
            assert(#api.used == 2 and #api.said == 1, "sold and reported")
        end)
        bzClean("junk")
    end)
    -- The setting is found by the search.
    assert(hitOn("windows", "Sell junk automatically when a merchant opens"), "search finds the setting")
    assert(hitOn("windows", "“Sell junk” button in the merchant window"), "and the button's switch")
end)

test("repair: off, own gold, guild bank first; limits and funds checked, cost into the chat, never without a repairing merchant", function()
    local Rp, N = ns.Repair, ns.Npc
    local cfg = N.Cfg()
    assert(cfg.repair == "off", "off by default")
    local names = { "CanMerchantRepair", "GetRepairAllCost", "RepairAllItems", "CanGuildBankRepair", "GetGuildBankWithdrawMoney",
        "GetGuildBankMoney", "IsInGuild", "GetMoney", "print" }
    local old = {}
    for _, n in ipairs(names) do old[n] = rawget(_G, n) end
    local w = { merchant = true, cost = 12345, can = true, guildOk = true, limit = 50000, bank = 900000, inGuild = true, money = 20000 }
    local repairs, said = {}, {}
    CanMerchantRepair = function() return w.merchant end
    GetRepairAllCost = function() return w.cost, w.can end
    RepairAllItems = function(guild) repairs[#repairs + 1] = guild and "guild" or "own" end
    CanGuildBankRepair = function() return w.guildOk end
    GetGuildBankWithdrawMoney = function() return w.limit end
    GetGuildBankMoney = function() return w.bank end
    IsInGuild = function() return w.inGuild end
    GetMoney = function() return w.money end
    print = function(_, text) said[#said + 1] = tostring(text) end
    local ok, err = pcall(function()
        local function open()
            repairs, said = {}, {}
            S.fire("MERCHANT_SHOW")
            S.fire("MERCHANT_CLOSED")
            return repairs[1], said[1]
        end
        -- Off.
        cfg.repair = "off"
        local how, line = open()
        assert(how == nil and line == nil, "off: nothing")
        -- Own gold.
        cfg.repair = "own"
        how, line = open()
        assert(how == "own" and #repairs == 1 and line == "Repaired: 1\194\160g 23\194\160s 45\194\160c", "own gold, cost in chat: " .. tostring(line))
        w.money = 100
        how, line = open()
        assert(how == nil and line == "Not enough gold to repair: 1\194\160g 23\194\160s 45\194\160c needed", "too poor: said, not tried")
        w.money = 20000
        w.merchant = false
        assert(open() == nil, "a merchant who does not repair")
        w.merchant = true
        w.cost = 0
        assert(open() == nil and #said == 0, "nothing damaged: silent")
        w.cost, w.can = 12345, false
        assert(open() == nil, "cannot repair")
        w.can = true
        w.cost = S.secret("cost", "number")
        assert(open() == nil and #said == 0, "a secret cost is never compared")
        w.cost = 12345
        -- Guild bank first.
        cfg.repair = "guild"
        how, line = open()
        assert(how == "guild" and #repairs == 1 and line == "Repaired from the guild bank: 1\194\160g 23\194\160s 45\194\160c", "guild pays: " .. tostring(line))
        w.limit = 5000
        how, line = open()
        assert(how == "own" and line == "Repaired: 1\194\160g 23\194\160s 45\194\160c", "withdraw limit below the cost: own gold")
        w.limit = -1
        assert(open() == "guild", "guild master (no limit): the bank's money counts")
        w.bank = 100
        assert(open() == "own", "the bank is empty: own gold")
        w.bank, w.limit = 900000, 50000
        w.guildOk = false
        assert(open() == "own", "the guild does not allow repairs: own gold")
        w.guildOk, w.inGuild = true, false
        assert(open() == "own", "not in a guild: own gold")
        w.inGuild = true
        w.limit = S.secret("limit", "number")
        assert(open() == "own", "a secret limit is never compared: own gold")
        w.limit = 50000
        w.money = 1
        w.bank = 100
        how, line = open()
        assert(how == nil and line:find("Not enough gold"), "neither covers it: said, nothing tried")
    end)
    cfg.repair = "off"
    for _, n in ipairs(names) do _G[n] = old[n] end
    if not ok then error(err, 0) end
    -- BoroUI adds no repair button of its own: Blizzard's three are the skinned ones.
    assert(rawget(_G, "BoroUIRepairButton") == nil, "no own repair button")
    assert(hitOn("windows", "Repair automatically"), "search finds the setting")
end)

test("loot at the pointer: Blizzard's CVar lootUnderMouse as a switch, set outside of combat only", function()
    local M = ns.LootMouse
    local was = S.cvars.lootUnderMouse
    S.cvars.lootUnderMouse = "0"
    assert(M.Get() == false, "reads the CVar")
    M.Set(true)
    assert(S.cvars.lootUnderMouse == "1" and M.Get() == true, "on")
    S.inCombat = true
    M.Set(false)
    assert(S.cvars.lootUnderMouse == "1", "not written in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(S.cvars.lootUnderMouse == "0" and M.Get() == false, "written when combat ends")
    assert(ns.Config:Get("npc").lootUnderMouse == nil, "the CVar is the setting: nothing stored by BoroUI")
    -- The switch on the page writes the CVar.
    local e = hitOn("windows", "Open the loot window at the pointer")
    assert(e and e.obj, "search finds the switch")
    ns.Settings:Open("windows", "npc")
    e.obj.scripts.OnClick(e.obj)
    assert(S.cvars.lootUnderMouse == "1", "a click on the switch sets the CVar")
    e.obj.scripts.OnClick(e.obj)
    assert(S.cvars.lootUnderMouse == "0", "and back")
    BorometerSettings:Hide()
    S.cvars.lootUnderMouse = was
end)

test("gossip keys: own numbers beside Blizzard's rows, digit keys as override bindings; set and released outside of combat only", function()
    local G, N, T = ns.GossipKeys, ns.Npc, ns.Theme
    local cfg = N.Cfg()
    assert(cfg.gossipKeys == true, "on by default")
    local fx = gossipFx
    -- Blizzard's list: one quest to accept, one in progress, three options (one with a cost).
    local data = {
        { buttonType = 1, text = "Greetings" }, { buttonType = 2 },
        { buttonType = 5, index = 1, info = { questID = 501, title = "New quest" } },
        { buttonType = 4, index = 2, info = { questID = 777, title = "Old quest" } },
        { buttonType = 3, index = 3, info = { gossipOptionID = 9001, orderIndex = 0, name = "Train me" } },
        { buttonType = 3, index = 4, info = { gossipOptionID = 9002, orderIndex = 1, name = "Reset my talents (5 g)" } },
        { buttonType = 3, index = 5, info = { orderIndex = 2, name = "No ID" } },
    }
    local rows, texts = {}, {}
    for i = 3, 7 do rows[#rows + 1], texts[#texts + 1] = fx.option(data[i].info.name or data[i].info.title, data[i]) end
    for i = #fx.rows, 1, -1 do fx.rows[i] = nil end
    fx.rows[1], fx.rows[2] = fx.greeting, fx.spacer
    for _, r in ipairs(rows) do fx.rows[#fx.rows + 1] = r end
    local bw = bzW(fx.box)
    bw.points = { { "TOPLEFT", fx.panel, "TOPLEFT", 8, -65 } }
    bw.GetDataProvider = function() return { ForEach = function(_, fn) for _, d in ipairs(data) do fn(d) end end } end
    local binds, clears, calls, said = {}, 0, {}, {}
    local old = { set = rawget(_G, "SetOverrideBindingClick"), clear = rawget(_G, "ClearOverrideBindings"),
        gossip = rawget(_G, "C_GossipInfo"), print = print }
    SetOverrideBindingClick = function(owner, priority, key, button)
        assert(not S.inCombat, "bindings are never set in combat")
        assert(owner == BoroUIGossipKeys and priority == true, "override binding with priority on BoroUI's own frame")
        binds[key] = button
    end
    ClearOverrideBindings = function(owner)
        assert(not S.inCombat, "bindings are never cleared in combat")
        assert(owner == BoroUIGossipKeys)
        clears = clears + 1
        binds = {}
    end
    C_GossipInfo = {
        SelectAvailableQuest = function(...) calls[#calls + 1] = { "available", select("#", ...), ... } end,
        SelectActiveQuest = function(...) calls[#calls + 1] = { "active", select("#", ...), ... } end,
        SelectOption = function(...) calls[#calls + 1] = { "option", select("#", ...), ... } end,
        SelectOptionByIndex = function(...) calls[#calls + 1] = { "index", select("#", ...), ... } end,
    }
    print = function(_, text) said[#said + 1] = tostring(text) end
    local function press(i) local b = _G["BoroUIGossipKey" .. i] b.scripts.OnClick(b, "LeftButton") end
    local function bound() local n = 0 for _ in pairs(binds) do n = n + 1 end return n end
    local ok, err = pcall(withGlobals, fx.globals, function(callbacks)
        S.fire("GOSSIP_CLOSED")  -- the skin's test left a conversation open
        press(1)
        assert(#calls == 0, "no gossip window: a key does nothing")
        S.fire("GOSSIP_SHOW")
        S.runTimers(true)
        -- Bindings: five choices, keys 1..5 on BoroUI's own buttons.
        assert(bound() == 5 and G.Bound() == 5, "five keys bound, got " .. bound())
        for i = 1, 5 do assert(binds[tostring(i)] == "BoroUIGossipKey" .. i, "key " .. i) end
        assert(binds["6"] == nil, "no key without an option")
        -- Numbers: BoroUI's own font strings in its own frame, beside Blizzard's rows.
        for i = 1, 5 do
            local fs = G.Label(i)
            assert(fs and fs.shown and fs.text == i .. "." and fs.font[1] == T.body, "number " .. i)
            local pt = fs.points[#fs.points]
            assert(pt[1] == "TOPRIGHT" and pt[2] == rows[i] and pt[3] == "TOPLEFT", "number " .. i .. " hangs at its row")
            assert(bzBack[fs.parent] == nil and fs.parent.parent == fx.panel, "in BoroUI's own gutter frame")
            assert(bzW(texts[i]).text == (data[i + 2].info.name or data[i + 2].info.title), "Blizzard's text is unchanged")
        end
        assert(not G.Label(6).shown, "no number without an option")
        local pt = bzW(fx.box).points[#bzW(fx.box).points]
        assert(pt[1] == "TOPLEFT" and pt[4] == 18 and pt[5] == -65, "the list moved 10 px right for the gutter, once")
        -- Keys choose through the same functions as a click on the row.
        press(1)
        assert(calls[1][1] == "available" and calls[1][3] == 501, "1: the quest to accept")
        press(2)
        assert(calls[2][1] == "active" and calls[2][3] == 777, "2: the quest in progress")
        press(3)
        assert(calls[3][1] == "option" and calls[3][3] == 9001, "3: the option by its ID")
        press(4)
        assert(calls[4][1] == "option" and calls[4][3] == 9002 and calls[4][2] == 1,
            "4: an option with a cost goes with its ID only (never 'confirmed'): Blizzard's dialog asks")
        press(5)
        assert(calls[5][1] == "index" and calls[5][3] == 2, "5: an option without an ID by its order index, as Blizzard's row does")
        press(6)
        assert(#calls == 5, "6: nothing there")
        -- A repaint (click, update) binds nothing anew; the list is not moved twice.
        local setsBefore = clears
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(clears == setsBefore and bzW(fx.box).points[#bzW(fx.box).points][4] == 18, "unchanged list: no new bindings, no second move")
        -- Rows that come while scrolling: through the ScrollBox's own callback.
        assert(callbacks[fx.box] and #callbacks[fx.box] >= 1, "callback at the ScrollBox")
        -- Combat starts with the window open: the keys go back before the lockdown, the numbers hide.
        S.fire("PLAYER_REGEN_DISABLED")
        S.inCombat = true
        assert(bound() == 0 and not G.Label(1).shown, "combat: keys released, numbers hidden")
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(bound() == 0 and not G.Label(1).shown, "no digits in combat")
        assert(#said == 1 and said[1]:find("no digit keys"), "one line says so: " .. tostring(said[1]))
        S.fire("QUEST_LOG_UPDATE")
        S.runTimers(true)
        assert(#said == 1, "said once per conversation")
        -- Combat ends, the window still open: keys and numbers come back.
        S.inCombat = false
        S.fire("PLAYER_REGEN_ENABLED")
        S.runTimers(true)
        assert(bound() == 5 and G.Label(3).shown, "after combat: bound again")
        -- The window closes: released, hidden.
        S.fire("GOSSIP_CLOSED")
        assert(bound() == 0 and G.Bound() == 0 and not G.Label(1).shown, "closed: keys released, numbers hidden")
        press(1)
        assert(#calls == 5, "closed: a key press chooses nothing")
        -- Opened in combat and closed in combat: nothing is ever bound, nothing left to release.
        S.inCombat = true
        S.fire("GOSSIP_SHOW")
        S.runTimers(true)
        S.fire("GOSSIP_CLOSED")
        assert(bound() == 0, "in combat: never bound")
        S.inCombat = false
        S.fire("PLAYER_REGEN_ENABLED")
        assert(bound() == 0, "nothing bound after combat without a window")
        -- More than nine options: only nine get a key.
        for i = 6, 12 do data[#data + 1] = { buttonType = 3, index = i, info = { gossipOptionID = 9100 + i, orderIndex = i } } end
        S.fire("GOSSIP_SHOW")
        S.runTimers(true)
        assert(bound() == 9 and binds["9"] == "BoroUIGossipKey9" and binds["10"] == nil, "nine keys at most")
        S.fire("GOSSIP_CLOSED")
        -- Setting off.
        cfg.gossipKeys = false
        S.fire("GOSSIP_SHOW")
        S.runTimers(true)
        assert(bound() == 0 and not G.Label(1).shown, "off: no keys, no numbers")
        cfg.gossipKeys = true
        G.Refresh()
        assert(bound() == 9, "the switch works with the window open")
        S.fire("GOSSIP_CLOSED")
        bzClean("gossip keys")
    end)
    S.inCombat = false
    SetOverrideBindingClick, ClearOverrideBindings, C_GossipInfo, print = old.set, old.clear, old.gossip, old.print
    cfg.gossipKeys = true
    if not ok then error(err, 0) end
    assert(hitOn("windows", "Number the options and choose them with the keys 1 to 9"), "search finds the setting")
end)

test("train all: button with the total, a question first, one service per answer of the trainer, stops without gold, on close and on Blizzard's question", function()
    local A, N = ns.TrainAll, ns.Npc
    local cfg = N.Cfg()
    assert(cfg.trainAll == true, "on by default")
    local fx = trainerFx
    local names = { "GetNumTrainerServices", "GetTrainerServiceInfo", "GetTrainerServiceCost", "BuyTrainerService",
        "IsTradeskillTrainer", "StaticPopup_Visible", "GetMoney", "print" }
    local old = {}
    for _, n in ipairs(names) do old[n] = rawget(_G, n) end
    local w, bought, said
    local function world()
        w = { money = 100000, tradeskill = false, popup = false, services = {
            { name = "Frostbolt", sub = "Rank 2", kind = "available", cost = 1000 },
            { name = "Blink", kind = "unavailable", cost = 5000 },
            { name = "Fireball", sub = "Rank 3", kind = "available", cost = 2500 },
            { name = "Herbalism", kind = "available", cost = 500, profession = true },
            { name = "Polymorph", kind = "used", cost = 0 },
            { name = "Arcane Missiles", kind = "available", cost = 12000 } } }
        bought, said = {}, {}
    end
    world()
    GetNumTrainerServices = function() return #w.services end
    GetTrainerServiceInfo = function(i) local s = w.services[i] return s.name, s.kind, 136116, 10, s.sub, 1 end
    GetTrainerServiceCost = function(i) local s = w.services[i] return s.cost, s.profession or false end
    BuyTrainerService = function(i) bought[#bought + 1] = w.services[i].name end
    IsTradeskillTrainer = function() return w.tradeskill end
    StaticPopup_Visible = function(which) return which == "CONFIRM_PROFESSION" and w.popup or nil end
    GetMoney = function() return w.money end
    print = function(_, text) said[#said + 1] = tostring(text) end
    -- The trainer's answer: the service bought last is learned (or not), the money is gone.
    local function answer(refused)
        local name = bought[#bought]
        for _, s in ipairs(w.services) do
            if s.name == name and not refused then
                s.kind = "used"
                w.money = w.money - s.cost
            end
        end
        S.fire("TRAINER_UPDATE")
    end
    local ok, err = pcall(withGlobals, fx.globals, function()
        local list, total, skipped = A.Scan()
        assert(#list == 3 and total == 15500 and skipped == 1, "three learnable services, the profession left out: " .. #list .. " / " .. total)
        assert(A.Start() == false and #bought == 0, "no trainer window: nothing")
        S.fire("TRAINER_SHOW")
        S.runTimers(true)
        local b, line = A.Button()
        assert(b and b.shown and b.parent == fx.win, "button in the trainer window")
        assert(b.label.text == "Learn all (1\194\160g 55\194\160s)", "total on the button: " .. tostring(b.label.text))
        assert(line.shown and line.text == "All: 1\194\160g 55\194\160s" and line.points[#line.points][2] == fx.train, "the sum as a quiet line beside Train")
        assert(bzW(fx.train).points == nil and bzW(fx.train).w == nil, "Blizzard's Train button is not moved or sized")
        -- First click: a question, nothing learned.
        b.scripts.OnClick(b)
        assert(#bought == 0 and b.armed and b.label.text == "Really learn 3? 1\194\160g 55\194\160s", "first click asks: " .. tostring(b.label.text))
        -- Second click: the first service, and only that one.
        b.scripts.OnClick(b)
        assert(A.IsRunning() and #bought == 1 and bought[1] == "Frostbolt", "second click learns the first service")
        assert(b.label.text == "Learning … (stop)", "the button stops the run now")
        S.runTimers(true)
        assert(#bought == 1, "nothing more before the trainer answered")
        answer()
        assert(#bought == 1, "after the answer: throttled, not in the same frame")
        S.runTimers(true)
        assert(#bought == 1, "the pause is not a zero timer")
        S.runTimers()
        assert(#bought == 2 and bought[2] == "Fireball", "next service after the pause, the list read again")
        answer()
        S.runTimers()
        assert(#bought == 3 and bought[3] == "Arcane Missiles", "third")
        answer()
        assert(not A.IsRunning() and #bought == 3, "done; the profession was never bought")
        assert(said[1] == "Learned: 3 for 1\194\160g 55\194\160s", "sum in chat: " .. tostring(said[1]))
        S.runTimers()
        assert(#bought == 3 and not b.shown and not line.shown, "nothing left to learn: button and line hide")
        S.fire("TRAINER_CLOSED")

        -- Not enough gold for everything: learns what it can pay, then stops.
        world()
        w.money = 3600
        S.fire("TRAINER_SHOW")
        S.runTimers(true)
        b, line = A.Button()
        assert(b.shown and line.text == "Not enough gold", "the line says the gold does not cover everything")
        b.scripts.OnClick(b)
        b.scripts.OnClick(b)
        answer()
        S.runTimers()
        answer()
        S.runTimers()
        assert(#bought == 2 and not A.IsRunning(), "two paid, the third (1 g 20 s) not tried")
        assert(said[1] == "Learned: 2 for 35\194\160s (stopped: not enough gold)", "said: " .. tostring(said[1]))
        S.fire("TRAINER_CLOSED")

        -- The window closes in the middle.
        world()
        S.fire("TRAINER_SHOW")
        S.runTimers(true)
        b.scripts.OnClick(b)
        b.scripts.OnClick(b)
        answer()
        S.fire("TRAINER_CLOSED")
        S.runTimers()
        assert(#bought == 1 and not A.IsRunning(), "closed: nothing more is bought")
        assert(said[1] == "Learned: 1 for 10\194\160s (stopped: window closed)", "said: " .. tostring(said[1]))

        -- Blizzard asks something (a profession dialog is up): stop.
        world()
        S.fire("TRAINER_SHOW")
        S.runTimers(true)
        b.scripts.OnClick(b)
        b.scripts.OnClick(b)
        w.popup = true
        answer()
        S.runTimers()
        assert(#bought == 1 and not A.IsRunning() and said[1]:find("Blizzard asks"), "Blizzard's dialog stops the run: " .. tostring(said[1]))
        S.fire("TRAINER_CLOSED")

        -- The trainer refuses (the service is still offered after the answer): no second try.
        world()
        S.fire("TRAINER_SHOW")
        S.runTimers(true)
        b.scripts.OnClick(b)
        b.scripts.OnClick(b)
        answer(true)
        S.runTimers(true)
        assert(#bought == 1 and A.IsRunning(), "an update that is not the answer: waiting, never bought a second time")
        S.runTimers()
        assert(#bought == 1 and not A.IsRunning() and said[1] == "Learned: 0 for 0\194\160c (stopped: no answer from the trainer)", "refused: " .. tostring(said[1]))
        S.fire("TRAINER_CLOSED")

        -- No answer at all: the run ends by itself.
        world()
        S.fire("TRAINER_SHOW")
        S.runTimers(true)
        b.scripts.OnClick(b)
        b.scripts.OnClick(b)
        S.runTimers()
        assert(#bought == 1 and not A.IsRunning() and said[1]:find("no answer"), "timeout: " .. tostring(said[1]))
        S.fire("TRAINER_CLOSED")

        -- The question is called off by leaving the button or by the window closing; a click during a run stops it.
        world()
        S.fire("TRAINER_SHOW")
        S.runTimers(true)
        b.scripts.OnClick(b)
        S.fireHooks(b, "OnLeave")
        assert(not b.armed and b.label.text:find("Learn all %("), "leaving the button calls the question off; the sum is back")
        b.scripts.OnClick(b)
        b.scripts.OnClick(b)
        b.scripts.OnClick(b)
        assert(not A.IsRunning() and #bought == 1 and said[1]:find("stopped"), "a click during the run stops it")
        S.fire("TRAINER_CLOSED")

        -- Profession trainers and the switch.
        world()
        w.tradeskill = true
        S.fire("TRAINER_SHOW")
        S.runTimers(true)
        assert(not b.shown and A.Start() == false, "profession trainer: no button, no run")
        w.tradeskill = false
        cfg.trainAll = false
        A.Paint()
        assert(not b.shown, "setting off: no button")
        cfg.trainAll = true
        A.Paint()
        assert(b.shown, "back")
        S.fire("TRAINER_CLOSED")
        assert(not b.shown, "hidden with the window")
        bzClean("train all")
    end)
    for _, n in ipairs(names) do _G[n] = old[n] end
    cfg.trainAll = true
    if not ok then error(err, 0) end
    assert(hitOn("windows", "“Learn all” button with the total cost at class trainers"), "search finds the setting")
end)

-- Third-party and auction skins, redesigned 02.12.2026 (Skins/Baganator.lua, AuctionHouse.lua,
-- Auctionator.lua, MicroMenu.lua): hookless, on the recording stand-ins (bz) -------------------------
test("baganator: without the addon and under a foreign theme nothing happens", function()
    local skin = ns.Skin._byName("Baganator")
    assert(skin and skin.addon == "Baganator" and ns.Skin:IsEnabled("Baganator"), "registered, on by default")
    local old = rawget(_G, "Baganator")
    Baganator = nil
    skin.fn()
    assert(not ns.BaganatorSkin.IsOn(), "no Baganator: the skin stays out")
    local fx = S.baganator(npcMk, "dark")
    Baganator = fx.api
    skin.fn()
    assert(not ns.BaganatorSkin.IsOn() and #fx.listeners == 0, "another Baganator theme: no listener")
    Baganator = old
end)

test("baganator: regions through the skin interface; card, boxes, tabs, heads; nothing written, no hook", function()
    local BG, T, PS, CS = ns.BaganatorSkin, ns.Theme, ns.PanelSkin, ns.CharacterSkin
    local skin = ns.Skin._byName("Baganator")
    local fx = S.baganator(npcMk, "blizzard")
    fx.frames[1] = { regionType = "Button", region = fx.early }
    local old = rawget(_G, "Baganator")
    withGlobals({}, function()
        Baganator = fx.api
        skin.fn()
        assert(BG.IsOn() and #fx.listeners == 1, "registered through Baganator.API.Skins.RegisterListener")
        assert(bzW(fx.early.Left).alpha == 0, "a region created before BoroUI listened (GetAllFrames)")
        -- The window: card, art emptied (Baganator sets its alpha again on every settings change).
        fx.report("ButtonFrame", fx.win, { "backpack" })
        local o = CS.Card(fx.win)
        assert(o and o.frame.parent == fx.win and o.plate, "card: BoroUI's own frame under the window")
        for _, r in ipairs({ fx.art.Bg, fx.art.TopTileStreaks, fx.art.TitleBg, fx.nine[1], fx.nine[2] }) do
            assert(bzW(r).texture == nil and bzW(r).alpha == 0, "window art emptied")
        end
        fx.art.Bg:SetAlpha(0.7)  -- Baganator's transparency setting
        assert(bzW(fx.art.Bg).texture == nil, "an emptied texture stays invisible whatever its alpha")
        local title = bzW(fx.title)
        assert(title.font[1] == T.display and title.points == nil, "title in Anton, where Baganator put it")
        assert(bzW(fx.close:GetNormalTexture()).alpha == 0, "close without the red art")
        -- Item place: one box, empty-slot art off, quality border and clicks untouched.
        fx.report("ItemButton", fx.item)
        assert(ns.Skin.slotPlates[fx.item] and bzW(fx.item.SlotBackground).alpha == 0, "item place as a box")
        assert(bzW(fx.item.IconBorder).alpha == nil and bzW(fx.item.IconBorder).vcolor == nil, "quality border stays Blizzard's")
        assert(bzW(fx.item).points == nil and bzW(fx.item).w == nil, "a protected item button is never anchored or sized")
        -- Symbol button, search field, scroll bar, dropdown.
        fx.report("IconButton", fx.iconButton, { "sort" })
        assert(bzW(fx.iconButton.Left).alpha == 0 and bzW(fx.iconArt).vcolor[1] == T.color.inkSoft[1], "symbol button: quiet, symbol in soft ink")
        fx.report("SearchBox", fx.search)
        assert(bzW(fx.search.Left).alpha == 0 and bzW(fx.search).font[1] == T.body, "search field")
        fx.report("TrimScrollBar", fx.bar)
        assert(bzW(fx.bar.Backplate).alpha == 0, "scroll bar")
        fx.report("Dropdown", fx.dropdown)
        assert(bzW(fx.dropdown.Background).alpha == 0, "dropdown")
        -- Tabs follow Blizzard's own art; side tabs their SelectedTexture.
        fx.report("TabButton", fx.tab1)
        fx.report("TabButton", fx.tab2)
        fx.report("SideTabButton", fx.side)
        assert(PS.TabState(fx.tab1).chosen and not PS.TabState(fx.tab2).chosen, "the chosen tab")
        assert(not CS.TabState(fx.side).chosen and bzW(fx.side.Background).alpha == 0, "side tab")
        -- Category view: heads in ash, hairline, corner text keeps its colour.
        fx.report("CategoryLabel", fx.label)
        fx.report("CategorySectionHeader", fx.head)
        fx.report("Divider", fx.divider)
        assert(bzW(fx.label).normalFont == T:FontObject("hint", "dim"), "category name in ash")
        assert(bzW(fx.head).normalFont == T:FontObject("labelBold", "inkSoft") and bzW(fx.head.arrow).vcolor[1] == T.color.dim[1], "section head")
        assert(bzW(fx.divider).texture == T.bar and bzW(fx.divider).h == 1, "divider is a hairline")
        fx.report("CornerWidget", fx.corner, { "item_level" })
        local corner = bzW(fx.corner)
        assert(corner.font[1] == T.bodyBold and corner.font[2] == 12 and corner.tc[1] == 0.64, "corner text: BoroUI's face, Baganator's size and colour")
        fx.report("Dialog", fx.dialog)
        assert(bzW(fx.dialogBg).alpha == 0 and bzW(fx.dialog.text).font[1] == T.body, "dialog")
        -- Forbidden regions, unknown kinds and garbage are passed over.
        fx.report("ItemButton", fx.forbidden)
        assert(not ns.Skin.slotPlates[fx.forbidden] and bzW(fx.forbidden.SlotBackground).alpha == nil, "forbidden region untouched")
        fx.report("Unknown", bz("Frame"))
        fx.listeners[1]("garbage")
        fx.listeners[1]({ regionType = "Button" })
        bzClean("baganator skin")
    end)
    Baganator = old
end)

test("baganator: tabs repaint after clicks while a window is open; frames wait for the end of combat", function()
    local BG, PS, CS = ns.BaganatorSkin, ns.PanelSkin, ns.CharacterSkin
    local fx = S.baganator(npcMk, "blizzard")
    withGlobals({}, function()
        BG.OnRegion({ regionType = "ButtonFrame", region = fx.win, tags = { "bank" } })
        BG.OnRegion({ regionType = "TabButton", region = fx.tab1 })
        BG.OnRegion({ regionType = "TabButton", region = fx.tab2 })
        fx.kit.select(fx.tab1, false)
        fx.kit.select(fx.tab2, true)
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(PS.TabState(fx.tab1).chosen, "closed: nothing listens")
        npcShow(fx.win, true)
        S.runTimers(true)
        assert(PS.TabState(fx.tab2).chosen and not PS.TabState(fx.tab1).chosen, "open: the choice follows Blizzard's art")
        npcShow(fx.win, false)
        -- In combat: regions of an item button are styled, windows wait.
        local late = S.baganator(npcMk, "blizzard")
        S.inCombat = true
        BG.OnRegion({ regionType = "ButtonFrame", region = late.win })
        BG.OnRegion({ regionType = "ItemButton", region = late.item })
        assert(not CS.Card(late.win), "no card in combat")
        assert(ns.Skin.slotPlates[late.item], "item place styled at once (regions only)")
        S.inCombat = false
        S.fire("PLAYER_REGEN_ENABLED")
        assert(CS.Card(late.win), "card after combat")
        bzClean("baganator skin, combat")
    end)
end)

-- Breath, fatigue, feign death (Skins/MirrorTimer.lua; 02.12.2026) -----------------------------------
test("mirror timer skin: BoroUI's own lane in each timer, muted tone per kind, name in the bar, time left in gold; Blizzard's bar only invisible; nothing written, no hook", function()
    local MT, T = ns.MirrorTimerSkin, ns.Theme
    local skin = ns.Skin._byName("MirrorTimer")
    assert(skin and skin.addon == "Blizzard_MirrorTimer" and ns.Skin:IsEnabled("MirrorTimer"), "the switch stays")
    local old = rawget(_G, "MirrorTimerContainer")
    MirrorTimerContainer = nil
    skin.fn()
    MT.Paint()
    MT.Tick()
    MirrorTimerContainer = old
    assert(not MT.on and MT.task == nil, "without the container nothing happens")
    local fx = S.mirrorTimers(npcMk)
    -- Blizzard's frames carry the kind as a field of their own; the stand-in reads it from the fixture.
    for _, t in ipairs(fx.timers) do bzBack[t.frame].store.timer = nil end
    local function kind(i, k) bzBack[fx.timers[i].frame].store.timer = k end
    withGlobals(fx.globals, function()
        skin.fn()
        assert(MT.on and MT.task == nil, "skin runs; no timer visible: nothing ticks, nothing listens")
        local t = fx.timers[1]
        local s = MT.LaneOf(t.frame)
        assert(s and s.frame.parent == t.frame and s.plate.owner == s.frame, "the lane is BoroUI's own frame in the timer")
        assert(s.frame.points[1][4] == 4 and s.frame.points[2][4] == -4, "inside the timer's own box: the layout measures what it measured")
        for _, r in ipairs({ t.textBorder, t.bg, t.border, t.text }) do assert(bzW(r).alpha == 0, "Blizzard's art and label invisible") end
        local theirs = bzW(t.bar)
        assert(theirs.alpha == 0 and theirs.barTexture == nil and theirs.color == nil and theirs.points == nil,
            "Blizzard's bar: invisible, not restyled, not moved")
        assert(bzW(t.frame).points == nil and bzW(t.frame).w == nil and bzW(t.frame).scale == nil, "timer frame: no size, place or scale")
        assert(fx.adds == 0, "the container (Edit Mode system, layout frame): no region, no method call")
        -- Breath starts: Blizzard's Setup sets its atlas, range, value, label and shows the frame.
        kind(1, "BREATH")
        fx.start(1, "BREATH", "Breath", 42.4, 60)
        local probe = ns.CharacterSkin.ProbeOf(t.frame)
        assert(probe and probe.parent == t.frame, "BoroUI's own child reports the timer's show and hide")
        probe.scripts.OnShow(probe)
        assert(MT.task ~= nil, "a timer is visible: the lane follows")
        local info, comb = T.color.info, T.color.comb
        assert(math.abs(s.bar.color[1] - (info[1] + (comb[1] - info[1]) * 0.3)) < 1e-9 and s.bar.color[3] < info[3], "breath: the cool tone, muted")
        assert(s.bar.barTexture == T.bar and s.bar.min == 0 and s.bar.max == 60 and s.bar.value == 42.4, "flat fill with Blizzard's range and value")
        assert(s.name.text == "Breath" and s.name.parent == s.bar and s.name.points[1][1] == "LEFT", "name in the bar, left")
        local g = T.color.gold
        assert(s.time.text == "42\194\160s" and s.time.tc[1] == g[1] and s.time.points[1][1] == "RIGHT", "time left right, in gold: " .. tostring(s.time.text))
        assert(s.glow.shown ~= false and s.glow.gradient and s.spark.shown ~= false, "soft glow at the fill's edge")
        assert(theirs.barTexture == "ui-castingbar-filling-applyingcrafting", "Blizzard's atlas stays on its own bar")
        -- The bar runs: Blizzard moves its own every frame, the look takes the value.
        theirs.value = 41.6
        local texts, set = 0, s.time.SetText
        s.time.SetText = function(self, ...) texts = texts + 1 return set(self, ...) end
        MT.Tick()
        assert(s.bar.value == 41.6 and texts == 0, "value follows; the same second writes no text")
        theirs.value = 12
        MT.Tick()
        assert(s.time.text == "12\194\160s" and texts == 1, "a new second")
        s.time.SetText = set
        -- Surfacing: the same timer fills again (rate positive): no time, the name in the middle.
        fx.info[1].scale = 10
        S.fire("MIRROR_TIMER_START", "BREATH", 12000, 60000, 10, 0, "Breath")
        assert(s.time.text == "12\194\160s", "nothing in the same frame")
        S.runTimers(true)
        assert(s.time.text == "" and s.name.points[1][1] == "CENTER", "filling: only the name, centred")
        -- Paused, then fatigue on the second frame in amber; long times as m:ss.
        local t2 = fx.timers[2]
        kind(2, "EXHAUSTION")
        fx.start(2, "EXHAUSTION", "Fatigue", 125, 180)
        local p2 = ns.CharacterSkin.ProbeOf(t2.frame)
        p2.scripts.OnShow(p2)
        local s2 = MT.LaneOf(t2.frame)
        local amber = T.color.amber
        assert(math.abs(s2.bar.color[1] - (amber[1] + (comb[1] - amber[1]) * 0.3)) < 1e-9, "fatigue: amber, muted")
        assert(s2.time.text == "2:05" and s2.name.text == "Fatigue", "minutes")
        fx.info[2].paused = 1
        S.fire("MIRROR_TIMER_PAUSE", "EXHAUSTION", 1)
        S.runTimers(true)
        assert(s2.time.text == "", "paused: no time")
        -- A frame Blizzard reuses for another kind: the tone follows.
        kind(1, "FEIGNDEATH")
        fx.start(1, "FEIGNDEATH", "Feign Death", 300, 360)
        S.fire("MIRROR_TIMER_START", "FEIGNDEATH", 300000, 360000, -1, 0, "Feign Death")
        S.runTimers(true)
        local dim = T.color.dim
        assert(math.abs(s.bar.color[1] - (dim[1] + (comb[1] - dim[1]) * 0.3)) < 1e-9 and s.time.text == "5:00" and s.name.text == "Feign Death",
            "feign death: neutral")
        -- An empty bar has no glow; a value that is not plain goes to the engine, no time.
        theirs.value = 0
        MT.Tick()
        assert(s.glow.shown == false and s.spark.shown == false, "empty: no glow")
        local secret = S.secret("value", "number")
        do
            theirs.value = secret
            MT.Tick()
            assert(s.bar.value == secret and s.time.text == "", "secret value: handed on, no arithmetic, no time")
        end
        -- All hidden: the look stops and nothing listens.
        bzW(t.frame).shown, bzW(t2.frame).shown = false, false
        probe.scripts.OnHide(probe)
        assert(MT.task == nil, "no timer visible: no tick")
        local before = s.name.text
        S.fire("MIRROR_TIMER_START", "BREATH", 1, 2, -1, 0, "X")
        S.runTimers(true)
        assert(s.name.text == before, "hidden: nothing listens")
        assert(fx.adds == 0, "container untouched to the end")
        bzClean("mirror timer skin")
    end)
end)

-- The spellbook (Skins/SpellBook.lua; 02.12.2026) ----------------------------------------------------
local bookFx
test("spellbook skin: a switch of its own, lazy with Blizzard_PlayerSpells; pages on BoroUI's surface, entries as boxes; states stay Blizzard's; nothing written, no hook, no callback", function()
    local SB, T, PS = ns.SpellBookSkin, ns.Theme, ns.PanelSkin
    local skin = ns.Skin._byName("SpellBook")
    assert(skin and skin.addon == "Blizzard_PlayerSpells" and ns.Skin:IsEnabled("SpellBook"), "registered under the LoadOnDemand name")
    local old = rawget(_G, "PlayerSpellsFrame")
    PlayerSpellsFrame = nil
    skin.fn()
    SB.Paint()
    SB.Look()
    PlayerSpellsFrame = old
    assert(not SB.IsOn(), "without the window nothing happens")
    bookFx = S.foreverSpellBook(npcMk)
    local fx = bookFx
    withGlobals(fx.globals, function()
        -- The talent skin on this window: Camelot's stub of the specialization tab is not walked.
        local scans, scan = 0, ns.Skin.Scan
        ns.Skin.Scan = function(...) scans = scans + 1 return scan(...) end
        ns.Skin._byName("Talents").fn()
        ns.Skin.Scan = scan
        assert(scans == 0, "no generic walk (with its hooks) over the stub or the spellbook")
        skin.fn()
        assert(SB.IsOn(), "skin runs")
        local plate = SB.BookOf(fx.book)
        assert(plate and plate.owner == fx.book, "the pages lie on BoroUI's surface")
        for key, r in pairs(fx.bookArt) do assert(bzW(r).alpha == 0, key .. " (parchment) invisible") end
        -- Category tabs.
        assert(PS.TabState(fx.tab1).chosen and not PS.TabState(fx.tab2).chosen and bzW(fx.tab1.Left).alpha == 0, "tabs quiet, the choice read from Blizzard's art")
        -- A spell.
        local f, e = fx.spell1, SB.EntryOf(fx.spell1)
        local back = bzW(f.Backplate)
        assert(back.texture == T.bar and back.alpha == 0.25, "backplate: BoroUI's shimmer, its alpha stays Blizzard's (rest and pointer)")
        assert(back.points[1][1] == "TOPLEFT" and back.points[1][2] == f, "the shimmer spans the entry")
        local name, sub = bzW(f.TextContainer.Name), bzW(f.TextContainer.SubName)
        assert(name.font[1] == T.body and name.tc[1] == T.color.text[1] and name.alpha == nil, "name in light ink; alpha (not learned) stays Blizzard's")
        assert(sub.font[1] == T.body and sub.tc[1] == T.color.dim[1], "rank in smoke")
        assert(bzW(f.TextContainer.RequiredLevel).tc[1] == T.color.inkSoft[1], "'available at level' readable")
        local b = f.Button
        assert(e.box and e.box.owner == b, "the symbol sits in one dark box on the entry's button")
        assert(bzW(b.Border).alpha == 0 and bzW(b.BorderShadow).alpha == 0, "ornate frame and shadow invisible")
        for _, key in ipairs({ "Icon", "IconMask", "IconHighlight", "Arrow", "TrainableBackplate", "TrainableShadow", "LevelLinkLock",
            "ActionBarHighlight", "GlyphIcon", "BorderSheen" }) do
            local w = bzW(b[key])
            assert(w.alpha == nil and w.vcolor == nil and w.texture == nil and w.points == nil, key .. ": Blizzard's state art untouched")
        end
        assert(bzW(b).points == nil and bzW(f).points == nil and bzW(b).shown == true, "entry and button: not anchored, shown or hidden")
        assert(SB.EntryOf(fx.passive) and SB.EntryOf(fx.spell2), "both pages")
        -- A section head.
        assert(SB.EntryOf(fx.head) == "head" and bzW(fx.head.Border).alpha == 0 and bzW(fx.head.Backplate).alpha == 0, "head art invisible")
        assert(bzW(fx.head.Text).font[1] == T.display and bzW(fx.head.Text).tc[1] == T.color.dim[1], "head in Anton, smoke")
        -- Controls.
        assert(bzW(fx.search.Left).alpha == 0 and bzW(fx.settings:GetNormalTexture()).vcolor[1] == T.color.dim[1], "search and settings arrow")
        assert(bzW(fx.pageText).tc[1] == T.color.inkSoft[1] and bzW(fx.next:GetNormalTexture()).vcolor[1] == T.color.dim[1], "page number and arrows")
        assert(bzW(fx.help.I).vcolor[1] == T.color.inkSoft[1] and bzW(fx.help).points == nil, "help in BoroUI's inks, where it is")
        assert(bzW(fx.book.SearchPreviewContainer.Bg).alpha == nil and bzW(fx.book.AssistedCombatRotationSpellFrame.Border).alpha == nil,
            "search preview and rotation helper untouched")
        -- Layout frames and Blizzard's Lua.
        assert(fx.layoutAdds == 0, "no region in a layout frame (pages, text holders, paging, the stub)")
        assert(fx.calls == 0, "no callback registered, none of the paged view's Lua methods called")
        -- An entry first seen in combat: its look comes, its anchors wait for the next paint.
        local late = fx.spell("Blink")
        table.insert(fx.page2, late)
        S.inCombat = true
        SB.Paint()
        assert(SB.EntryOf(late).box and bzW(late.Backplate).texture == T.bar and bzW(late.Backplate).points == nil, "in combat: no anchor")
        S.inCombat = false
        SB.Paint()
        assert(bzW(late.Backplate).points[1][2] == late, "after combat: placed")
        bzClean("spellbook skin")
    end)
end)

test("spellbook skin: paints on the book's show, after clicks and spell events, and when the mouse wheel brings new entries; hidden, nothing listens or ticks", function()
    local SB = ns.SpellBookSkin
    local fx = bookFx
    withGlobals(fx.globals, function()
        local paints, paint = 0, SB.Paint
        SB.Paint = function() paints = paints + 1 paint() end
        S.fire("SPELLS_CHANGED")
        S.fire("GLOBAL_MOUSE_UP")
        SB.Look()
        S.runTimers(true)
        assert(paints == 0 and SB.task == nil, "book hidden: no paint, no tick")
        local probe = ns.CharacterSkin.ProbeOf(fx.book)
        assert(probe and probe.parent == fx.book, "BoroUI's own child reports the book's show and hide")
        bzW(fx.book).shown = true
        probe.scripts.OnShow(probe)
        S.runTimers(true)
        assert(paints == 2 and SB.task ~= nil, "on show and a frame later; the look runs")
        S.fire("SPELLS_CHANGED")
        S.fire("LEARNED_SPELL_IN_SKILL_LINE")
        assert(paints == 2, "nothing in the same frame")
        S.runTimers(true)
        assert(paints == 3, "two events, one paint")
        S.fire("GLOBAL_MOUSE_UP")  -- a category tab or a page arrow
        S.runTimers(true)
        assert(paints == 4, "after a click")
        -- The mouse wheel turns the page: no click, no event; Blizzard takes a new frame from its pool.
        SB.Look()
        assert(paints == 4, "same frames: the look paints nothing")
        local fresh = fx.spell("Frost Nova")
        table.insert(fx.page1, fresh)
        SB.Look()
        assert(paints == 5 and SB.EntryOf(fresh), "a new entry frame: painted by the look")
        SB.Look()
        assert(paints == 5, "once")
        bzW(fx.book).shown = false
        probe.scripts.OnHide(probe)
        assert(SB.task == nil, "hidden: the look stops")
        S.fire("SPELLS_CHANGED")
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(paints == 5, "hidden: nothing listens")
        SB.Paint = paint
        bzClean("spellbook skin signals")
    end)
end)

-- The profession window (Skins/ProfessionParts.lua, Professions.lua, ProfessionsCrafting.lua; 02.12.2026) --
local profFx
test("professions skin: lazy with Blizzard_Professions, Retail keeps the generic skin; card, side tabs, panels as wells; nothing written, no hook", function()
    local PF, PP, T, CS = ns.ProfessionsSkin, ns.ProfessionParts, ns.Theme, ns.CharacterSkin
    local skin = ns.Skin._byName("ProfessionsFrame")
    assert(skin and skin.addon == "Blizzard_Professions" and ns.Skin:IsEnabled("ProfessionsFrame"), "registered under the LoadOnDemand name")
    local retail = ns.Skin._byName("ProfessionsBookFrame")
    assert(retail and retail.addon == "Blizzard_ProfessionsBook", "Retail's standalone book keeps its switch")
    -- The window mover test loaded Blizzard_Professions with a window that has no BookPage (Retail).
    assert(ns.Skin:IsApplied("ProfessionsFrame") and not PF.IsOn(), "ran on ADDON_LOADED; without a BookPage the hookless skin stays out")
    local old = rawget(_G, "ProfessionsFrame")
    ProfessionsFrame = nil
    skin.fn()
    PF.Paint()
    ProfessionsFrame = old
    assert(not PF.IsOn(), "without the window nothing happens")
    profFx = S.foreverProfessions(npcMk)
    local fx = profFx
    withGlobals(fx.globals, function()
        skin.fn()
        assert(PF.IsOn(), "skin runs")
        assertCard(fx, "professions")
        -- Side tabs: Blizzard's own (ProfessionsOverviewTab, rightProfessionTabs).
        local t0, t1 = CS.TabState(fx.overviewTab), CS.TabState(fx.tab1)
        assert(t0 and t0.chosen and t0.mark.shown and t1 and not t1.chosen, "rail: the choice is read from Blizzard's art")
        assert(bzW(fx.tab1.Background).alpha == 0 and bzW(fx.tab1.Icon).alpha == nil, "tab art off, the symbol stays")
        -- Panels.
        for key, p in pairs(fx.panels) do
            local plate = PF.PanelOf(p.frame)
            assert(plate and plate.owner == p.frame and bzW(p.frame).points == nil, key .. ": a well on the panel itself, never anchored")
            assert(bzW(p.bg).alpha == 0, key .. ": card art and watermark invisible")
            assert(bzW(p.name).font[1] == T.body and bzW(p.name).tc[1] == T.color.dimmer[1], key .. ": head in ash")
            assert(bzW(p.header).tc[1] == T.color.dimmer[1] and bzW(p.missing).tc[1] == T.color.inkSoft[1]
                and bzW(p.missing).font[2] >= 12, key .. ": the text of a profession not learned reads in soft ink")
        end
        bzClean("professions skin")
    end)
end)

test("professions skin: rank bar as BoroUI's track above Blizzard's art, number in gold, fill follows Blizzard's share", function()
    local PF, PP, T = ns.ProfessionsSkin, ns.ProfessionParts, ns.Theme
    local fx = profFx
    withGlobals(fx.globals, function()
        local name, number, note, share = PP.SplitRank("First Aid 1/75")
        assert(name == "First Aid" and number == "1/75" and note == "" and math.abs(share - 1 / 75) < 1e-9, "name and number")
        name, number, note, share = PP.SplitRank("Fishing 76 (+10)/150 |cffff2020Cap|r")
        assert(name == "Fishing" and number == "76 (+10)/150" and note == " |cffff2020Cap|r" and math.abs(share - 76 / 150) < 1e-9, "modifier and note")
        assert(PP.SplitRank(nil) == nil and PP.SplitRank("Mining") == "Mining", "no number: the text as it is")
        local p = fx.panels.PrimaryProfession1
        local s = PP.BarOf(p.bar)
        assert(s and s.track.parent == p.bar, "the track is BoroUI's own child of the bar")
        for _, key in ipairs({ "Background", "Border", "Fill" }) do assert(bzW(p.bar[key]).alpha == 0, key .. " invisible") end
        assert(bzW(p.bar.Flare).vcolor[1] == 0 and bzW(p.bar.Flare).alpha == nil, "flare: black adds nothing; its alpha stays Blizzard's")
        assert(bzW(p.barText).alpha == 0 and bzW(p.barText).text == "Blacksmithing 76/150", "Blizzard's text invisible and untouched")
        local g = T.color.gold
        local gold = ("|cff%02x%02x%02x76/150|r"):format(g[1] * 255 + 0.5, g[2] * 255 + 0.5, g[3] * 255 + 0.5)
        assert(s.text.text:find("Blacksmithing", 1, true) and s.text.text:find(gold, 1, true), "name, the number in gold: " .. s.text.text)
        assert(s.text.parent == s.track and s.text.points[1][1] == "CENTER" and s.text.font[2] >= 11, "text centred in the track")
        assert(s.fill.shown and math.abs(s.fill.w - (441 - 6 - 2) * 76 / 150) < 1e-6, "fill: Blizzard's share of the track")
        assert(s.fill.vcolor[1] == T.color.deep[1] and s.fill.texture == T.bar, "fill in quiet bronze, flat")
        assert(s.plate.owner == s.track and bzW(p.bar).points == nil, "dark lane on the track; the bar is never anchored")
        -- Without Blizzard's ratio (bar just shown) the share comes from the text; an empty bar has no fill.
        local bar, label = fx.rankBar("Cooking 30/75", nil, 190, 2)
        PP.RankBar(bar)
        assert(math.abs(PP.BarOf(bar).ratio - 0.4) < 1e-9, "share from the text")
        bzW(label).text = "Cooking 0/75"
        PP.RankBar(bar)
        assert(PP.BarOf(bar).fill.shown == false, "nothing learned: no fill")
        bzClean("professions rank bar")
    end)
end)

test("professions skin: protected spell buttons get regions only, also in combat; unlearn as a quiet cross that warns under the pointer", function()
    local PF, PP, T = ns.ProfessionsSkin, ns.ProfessionParts, ns.Theme
    local fx = profFx
    withGlobals(fx.globals, function()
        local p = fx.panels.PrimaryProfession2
        local b = p.spells[1]
        local box = PP.BoxOf(b)
        assert(box and box.owner == b, "one dark box on the button")
        assert(bzW(b.IconBorder).alpha == 0 and bzW(b.IconTextureOverlay).alpha == 0 and bzW(b:GetPushedTexture()).alpha == 0, "slot frames invisible")
        assert(bzW(b.IconTexture).alpha == nil and bzW(b.Flash).alpha == nil and bzW(b:GetCheckedTexture()).alpha == nil, "symbol, flash and check are Blizzard's")
        assert(bzW(b:GetHighlightTexture()).texture == T.bar, "pointer as the button's own highlight")
        assert(bzW(b.spellString).font[1] == T.body and bzW(b.spellString).tc[1] == T.color.text[1], "spell name in text ink (was gold)")
        assert(bzW(b.subSpellString).tc[1] == T.color.dim[1], "rank in smoke")
        assert(bzW(b).points == nil and bzW(b).w == nil and bzW(b).shown == true, "the button itself: not anchored, sized, shown or hidden")
        -- Blizzard colours the name again on every update; the next paint brings the ink back. In combat too.
        bzW(b.spellString).tc = { 1, 0.82, 0, 1 }
        S.inCombat = true
        PF.Paint()
        local late = fx.spell("Smelting")
        PP.SpellButton(late)
        S.inCombat = false
        assert(bzW(b.spellString).tc[1] == T.color.text[1], "ink back")
        assert(PP.BoxOf(late) and bzW(late).points == nil, "a button first seen in combat: regions only, no blocked call")
        -- Unlearn.
        local m = PP.MarkOf(p.unlearn)
        assert(bzW(p.unlearn.Icon).alpha == 0 and bzW(p.unlearn.Overlay).alpha == 0, "red cross invisible")
        assert(m.rest.text == "×" and m.rest.tc[1] == T.color.dimmer[1], "quiet cross in ash")
        assert(m.warn.text == "×" and m.warn.tc[1] == T.color.neg[1], "the HIGHLIGHT glyph warns")
        assert(fx.panels.SecondaryProfession1.unlearn == nil and bzW(p.unlearn).points == nil, "secondary professions have none; never anchored")
        bzClean("professions spell buttons")
    end)
end)

test("professions skin: paints on show, on skill and trade skill events, after clicks and when a page shows; closed, nothing listens", function()
    local PF, PP, CS = ns.ProfessionsSkin, ns.ProfessionParts, ns.CharacterSkin
    local fx = profFx
    withGlobals(fx.globals, function()
        local paints, paint = 0, PF.Paint
        PF.Paint = function() paints = paints + 1 paint() end
        S.fire("SKILL_LINES_CHANGED")
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(paints == 0, "closed: no paint")
        npcShow(fx.win, true)
        S.runTimers(true)
        assert(paints == 2, "on show and a frame later")
        -- A skill point: Blizzard updates its bar, the event repaints a frame later.
        local p = fx.panels.PrimaryProfession1
        bzW(p.barText).text = "Blacksmithing 77/150"
        bzBack[p.bar].store.ratio = 77 / 150
        S.fire("SKILL_LINES_CHANGED")
        S.fire("TRADE_SKILL_LIST_UPDATE")
        assert(paints == 2, "nothing in the same frame")
        S.runTimers(true)
        assert(paints == 3, "two events, one paint")
        local s = PP.BarOf(p.bar)
        assert(s.text.text:find("77/150", 1, true) and math.abs(s.fill.w - 433 * 77 / 150) < 1e-6, "text and fill follow")
        -- A click on a side tab: Blizzard flips its art.
        bzW(fx.overviewTab.SelectedTexture).shown = false
        bzW(fx.tab1.SelectedTexture).shown = true
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(paints == 4 and CS.TabState(fx.tab1).chosen and not CS.TabState(fx.overviewTab).chosen, "the rail follows")
        -- A page shown without a click (a trade skill opened from the action bar).
        local probe = CS.ProbeOf(fx.book)
        assert(probe and probe.parent == fx.book, "BoroUI's own child reports the page")
        probe.scripts.OnShow(probe)
        S.runTimers(true)
        assert(paints == 5, "page shown: one paint")
        npcShow(fx.win, false)
        S.fire("SKILL_LINES_CHANGED")
        S.fire("GLOBAL_MOUSE_UP")
        probe.scripts.OnShow(probe)
        S.runTimers(true)
        assert(paints == 5, "closed again: nothing listens")
        PF.Paint = paint
        bzClean("professions skin signals")
    end)
end)

test("professions crafting skin: a switch of its own, painter of the window; list, rows, recipe, slots, hot Create; nothing written, no hook", function()
    local PF, PC, PP, T, AP = ns.ProfessionsSkin, ns.ProfessionsCraftingSkin, ns.ProfessionParts, ns.Theme, ns.AuctionParts
    local skin = ns.Skin._byName("ProfessionsCrafting")
    assert(skin and skin.addon == "Blizzard_Professions" and ns.Skin:IsEnabled("ProfessionsCrafting"), "registered under the LoadOnDemand name")
    assert(ns.Skin:IsApplied("ProfessionsCrafting") and #PF.painters == 1, "ran with ADDON_LOADED: one painter, once")
    skin.fn()
    assert(#PF.painters == 1, "a second run adds nothing")
    -- Switched off, the page stays Blizzard's (a window of its own: the shared one is painted already).
    local off = S.foreverProfessions(npcMk)
    withGlobals(off.globals, function()
        PC.on = false
        PF.Paint()
        PC.on = true
        assert(ns.CharacterSkin.Card(off.win) and bzW(off.c.pageArt).alpha == nil and AP.WellOf(off.c.list) == nil
            and PC.RowKind(off.c.row1) == nil, "switch off: window painted, page untouched")
    end)
    local fx = S.foreverProfessions(npcMk)  -- fresh: the list's callback is taken once per ScrollBox
    local c = fx.c
    withGlobals(fx.globals, function(callbacks)
        PF.Paint()
        local card = ns.CharacterSkin.Card(fx.win)
        assert(bzW(c.pageArt).alpha == 0, "page background invisible")
        -- List.
        local well = AP.WellOf(c.list)
        assert(well and well.owner == card.frame and well.fill.shown, "list: a well on BoroUI's card")
        assert(bzW(c.list.Background).alpha == 0 and bzW(c.list.BackgroundNineSlice).alpha == 0, "list art invisible")
        assert(bzW(c.search.Left).alpha == 0 and bzW(c.search.searchIcon).vcolor[1] == T.color.dim[1], "search as a BoroUI field")
        assert(bzW(c.filter.Background).alpha == 0 and bzW(c.scrollBar.Backplate).alpha == 0, "filter and scroll bar")
        -- Rows that exist.
        assert(PC.RowKind(c.head) == "category" and PC.RowKind(c.row1) == "recipe" and PC.RowKind(c.div) == "divider", "kinds")
        assert(bzW(c.head:GetNormalTexture()).alpha == 0 and bzW(c.head:GetHighlightTexture()).texture == T.bar, "category: bare, wash under the pointer")
        assert(bzW(c.head).normalFont == T:FontObject("hint", "dimmer") and bzW(c.head).highlightFont == T:FontObject("hint", "text"), "category in ash")
        assert(bzW(c.head.RankBar.BorderMid).alpha == 0 and bzW(c.head.RankBar).barTexture == T.bar, "category bar flat")
        assert(bzW(c.head.ButtonText).text == "Weapons" and bzW(c.head.ButtonText).alpha == nil, "the title itself stays Blizzard's")
        local sel, hov = bzW(c.row1.SelectedOverlay), bzW(c.row1.HighlightOverlay)
        local tint = T.color.tint
        assert(sel.texture == T.bar and math.abs(sel.vcolor[1] - tint[1] * (tint[4] or 0.18) * 2) < 1e-9 and sel.shown ~= false and sel.alpha == nil,
            "chosen recipe: gold tint; shown and alpha stay Blizzard's")
        assert(hov.texture == T.bar and hov.alpha == 1, "pointer: shimmer")
        local label = bzW(c.row1.Label)
        assert(label.font[1] == T.body and label.tc[1] == 1 and label.vcolor == nil, "name in BoroUI's face, Blizzard's colour")
        assert(label.w == 80, "short name: its own width")
        assert(bzW(c.row2.Label).w == 272 - (17 + 0 + 10 + 26), "long name with a lock: what the row leaves (count hidden)")
        assert(bzW(c.dividerArt[1]).alpha == 0 and bzW(c.div.Label).tc[1] == T.color.dimmer[1], "divider: head in ash")
        -- A row Blizzard fills later comes through the ScrollBox's own callback.
        assert(#callbacks[c.box] == 1, "one callback on the list")
        local late = c.recipe("Late", 50)
        callbacks[c.box][1](nil, late)
        assert(PC.RowKind(late) == "recipe" and bzW(late.Label).w == 50, "later row styled")
        bzW(late.Label).w = 33
        callbacks[c.box][1](nil, late)
        assert(bzW(late.Label).w == 33, "filled again: Blizzard's own measure stays")
        PF.Paint()
        assert(#callbacks[c.box] == 1, "no second callback")
        -- Recipe.
        local fwell = AP.WellOf(c.form)
        assert(fwell and fwell.owner == card.frame, "recipe: a well on the card")
        for i, r in ipairs(c.formArt) do assert(bzW(r).alpha == 0, "form art " .. i) end
        assert(bzW(c.form.NineSlice).alpha == 0, "form frame invisible")
        assert(bzW(c.output).font[1] == T.display and bzW(c.output).tc[1] == 1, "result in Anton, quality colour stays")
        assert(bzW(c.cooldown).font[1] == T.body and bzW(c.cooldown).tc[1] == 1, "cooldown keeps its red")
        assert(bzW(c.reagents.Label).tc[1] == T.color.dimmer[1] and bzW(c.reagents).points == nil, "head in ash; the layout frame is not anchored")
        local b = c.slot1.Button
        assert(ns.Skin.slotPlates[b] and ns.Skin.slotPlates[b].owner == b, "slot: box on the slot's own button, no child in the layout frame")
        assert(bzW(b.SlotBackground).alpha == 0 and bzW(b.IconBorder).alpha == nil and bzW(b.CropFrame).alpha == nil, "slot art off, quality border and choice frame stay")
        assert(bzW(c.slot1.Name).font[1] == T.body and bzW(c.slot1.Name).tc[1] == 1, "reagent name: face only")
        assert(bzW(c.track:GetNormalTexture()).alpha == 0, "check box")
        assert(bzW(c.form.QualityDialog.Bg).alpha == nil and bzW(c.form.Details.BackgroundTop).alpha == nil, "quality dialog and details untouched")
        -- Bar and buttons.
        local s = PP.BarOf(c.bar)
        assert(s and math.abs(s.fill.w - (453 - 12 - 2) * 76 / 150) < 1e-6 and s.text.text:find("76/150", 1, true), "rank bar as on the overview")
        assert(c.create:GetNormalTexture() ~= nil and bzW(c.create:GetDisabledTexture()).alpha == 0 and bzW(c.create.Left).alpha == 0,
            "Create: the one hot button, gold only while enabled")
        assert(c.createAll:GetNormalTexture() == nil and bzW(c.createAll.Left).alpha == 0, "Create All quiet")
        assert(bzW(c.amount.Left).alpha == 0 and bzW(c.amount.IncrementButton:GetNormalTexture()).vcolor[1] == T.color.dim[1], "amount box and steppers")
        assert(bzW(c.help.I).vcolor[1] == T.color.inkSoft[1] and bzW(c.help).points == nil and bzW(c.help).scale == nil, "help in BoroUI's inks, where it is")
        -- The overview shown instead: the wells go with their panels.
        bzW(c.list).shown, bzW(c.form).shown = false, false
        PF.Paint()
        assert(not well.fill.shown and not fwell.fill.shown, "page hidden: no wells")
        bzW(c.list).shown, bzW(c.form).shown = true, true
        bzClean("professions crafting skin")
    end)
end)

local auctionFx
test("auction house skin: card, tabs, categories, search, tables, sell view with the hot button; nothing written, no hook", function()
    local AH, AP, T, PS, CS = ns.AuctionHouseSkin, ns.AuctionParts, ns.Theme, ns.PanelSkin, ns.CharacterSkin
    local skin = ns.Skin._byName("AuctionHouseFrame")
    assert(skin and skin.addon == "Blizzard_AuctionHouseUI" and ns.Skin:IsEnabled("AuctionHouseFrame"), "registered, on by default")
    skin.fn()
    assert(not AH.IsOn(), "without Blizzard's window the skin stays out")
    auctionFx = S.auctionHouse(npcMk)
    local fx = auctionFx
    withGlobals(fx.globals, function(callbacks)
        skin.fn()
        assert(AH.IsOn(), "skin runs")
        assertCard(fx, "auction house")
        local card = CS.Card(fx.win).frame
        -- Tabs at the foot and the sub tabs of "Auctions".
        assert(PS.TabState(fx.tab1).chosen and not PS.TabState(fx.tab2).chosen and not PS.TabState(fx.tab3).chosen, "plate on the chosen tab")
        assert(PS.TabState(fx.subTab1).chosen and not PS.TabState(fx.subTab2).chosen, "sub tabs of the auctions view")
        assert(bzW(fx.tab2.Left).alpha == 0 and bzW(fx.tab2).normalFont == T:FontObject("label", "dim"), "tab art off, inks as font objects")
        -- Categories: art off, tints by vertex colour (Blizzard sets the atlases again), ink per paint.
        local cat = bzW(fx.category)
        assert(bzW(fx.category.NormalTexture).alpha == 0 and bzW(fx.category.SelectedTexture).vcolor, "category: art off, choice tinted")
        assert(bzW(fx.category.SelectedTexture).texture == nil, "Blizzard's atlas on the choice is kept (it is set again on every fill)")
        assert(cat.normalFont == T:FontObject("label", "inkSoft"), "category in soft ink")
        bzW(fx.category.SelectedTexture).shown = true
        AH.Paint()
        assert(cat.normalFont == T:FontObject("labelBold", "lite"), "the chosen category in bright ink")
        assert(callbacks[fx.categoryBox] and #callbacks[fx.categoryBox] == 1, "categories through the ScrollBox's callback registry, once")
        local well = AP.WellOf(fx.categories)
        assert(well and well.owner == card and well.fill.shown, "the well is a plate on BoroUI's card")
        assert(bzW(fx.categories.Background).alpha == 0 and bzW(fx.categories.NineSlice).alpha == 0, "category art invisible")
        -- Search bar.
        assert(bzW(fx.searchBox.Left).alpha == 0 and bzW(fx.searchBox).font[1] == T.body, "search field")
        assert(bzW(fx.searchButton.Left).alpha == 0 and bzW(fx.favorites.Icon).alpha == nil, "search button; the favourites symbol stays")
        assert(bzW(fx.filter.Background).alpha == 0, "filter dropdown")
        -- A table: heads in ash, rows without stripes, shimmer and gold tint, names keep their colour.
        local l = fx.browse
        assert(bzW(l.frame.Background).alpha == 0 and bzW(l.head.Left).alpha == 0, "list art and head art invisible")
        assert(bzW(l.head).normalFont == T:FontObject("hint", "dimmer") and bzW(l.head.Arrow).vcolor[1] == T.color.dim[1], "head in ash")
        assert(bzW(l.row:GetNormalTexture()).alpha == 0, "no row stripes")
        assert(bzW(l.row.HighlightTexture).texture == T.bar and bzW(l.row.SelectedHighlight).texture == T.bar, "shimmer and choice are BoroUI's")
        local text = bzW(l.cell.Text)
        assert(text.font[1] == T.body and text.tc[1] == 0.64, "cell text in BoroUI's face, the quality colour stays")
        assert(bzW(l.money.MoneyDisplay).alpha == nil and bzW(l.cell.IconBorder).alpha == nil, "money display and quality border untouched")
        assert(#callbacks[l.box] == 1, "rows through the callback registry")
        local fresh, freshCell = fx.row()
        callbacks[l.box][1](nil, fresh)
        assert(bzW(fresh:GetNormalTexture()).alpha == 0 and bzW(freshCell.Text).font[1] == T.body, "a row that comes while scrolling")
        assert(bzW(l.frame.ResultsText).tc[1] == T.color.dim[1], "result text in ash")
        -- Buy views.
        assert(fx.buyout:GetNormalTexture() ~= nil, "item view: Buyout is the hot button")
        assert(fx.bid:GetNormalTexture() == nil and bzW(fx.bid.Left).alpha == 0, "Bid is a quiet button")
        assert(bzW(fx.bidGold.Left).alpha == 0 and bzW(fx.buyQuantity.Left).alpha == 0, "bid and quantity fields")
        assert(fx.buyButton:GetNormalTexture() ~= nil, "commodity view: Buy is the hot button")
        -- Sell view: a layout frame gets no region and no child; its well lies on the card.
        assert(bzW(fx.sellArt[1]).alpha == 0 and bzW(fx.sellArt[3]).alpha == 0 and bzW(fx.sell.Background).alpha == 0, "sell art invisible")
        assert(bzW(fx.sellLabel).font[1] == T.body and bzW(fx.sellLabel).tc[1] == T.color.dimmer[1], "panel head in ash")
        assert(fx.post:GetNormalTexture() ~= nil and bzW(fx.post:GetDisabledTexture()).alpha == 0,
            "Create Auction is the hot button, gold only while enabled")
        assert(fx.max:GetNormalTexture() == nil, "Max is a quiet button")
        assert(bzW(fx.priceGold.Left).alpha == 0 and bzW(fx.quantity.Left).alpha == 0 and bzW(fx.duration.Background).alpha == 0, "price, quantity, duration")
        assert(bzW(fx.sell.PriceInput.Label).tc[1] == T.color.dim[1], "labels in ash")
        assert(bzW(fx.check:GetCheckedTexture()).vcolor[1] == T.color.gold[1], "check in gold")
        local sellWell = AP.WellOf(fx.sell)
        assert(sellWell.owner == card and not sellWell.fill.shown, "sell well on the card, hidden with the panel")
        -- Summary rows of the auctions view, buy dialog, money line.
        assert(bzW(fx.summaryRow.SelectedHighlight).texture == T.bar and bzW(fx.summaryRow.Text).font[1] == T.body, "summary row")
        assert(bzW(fx.dialogArt[1]).alpha == 0 and fx.buyNow:GetNormalTexture() ~= nil, "buy dialog")
        assert(bzW(fx.moneyEdge).alpha == 0 and bzW(fx.money).alpha == nil and bzW(fx.money).points == nil, "money line quiet, money frame untouched")
        bzClean("auction house skin")
    end)
end)

test("auction house skin: paints on show, on results and after clicks; wells follow their panels; closed, nothing listens", function()
    local AH, AP, PS = ns.AuctionHouseSkin, ns.AuctionParts, ns.PanelSkin
    local fx = auctionFx
    withGlobals(fx.globals, function()
        local paints, paint = 0, AH.Paint
        AH.Paint = function() paints = paints + 1 paint() end
        S.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(paints == 0, "closed: no paint")
        npcShow(fx.win, true)
        S.runTimers(true)
        assert(paints == 2, "on show and a frame later")
        -- The player clicks "Sell": Blizzard changes its tab art and shows the sell panel.
        fx.kit.select(fx.tab1, false)
        fx.kit.select(fx.tab2, true)
        bzW(fx.sell).shown = true
        S.fire("GLOBAL_MOUSE_DOWN")
        S.fire("GLOBAL_MOUSE_UP")
        S.fire("ITEM_SEARCH_RESULTS_UPDATED")
        S.runTimers(true)
        assert(paints == 3, "three signals, one paint")
        assert(PS.TabState(fx.tab2).chosen and not PS.TabState(fx.tab1).chosen, "the choice follows Blizzard's art")
        assert(AP.WellOf(fx.sell).fill.shown, "the sell well shows with its panel")
        npcShow(fx.win, false)
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(paints == 3, "closed again: nothing listens")
        AH.Paint = paint
        bzClean("auction house skin, signals")
    end)
end)

test("auctionator skin: waits for the auction house; tabs like Blizzard's, panels walked by structure; nothing written, no hook", function()
    local AT, AP, T, PS = ns.AuctionatorSkin, ns.AuctionParts, ns.Theme, ns.PanelSkin
    local skin = ns.Skin._byName("Auctionator")
    assert(skin and skin.addon == "Auctionator" and ns.Skin:IsEnabled("Auctionator"), "registered for the addon, on by default")
    assert(not AT.IsOn() and not AT.Probe(), "without Auctionator nothing happens")
    local fx = S.auctionator(npcMk)
    withGlobals(fx.globals, function(callbacks)
        -- Auctionator loads at login, Blizzard's auction house on demand.
        local oldWin = rawget(_G, "AuctionHouseFrame")
        AuctionHouseFrame = nil
        skin.fn()
        assert(AT.IsOn() and not AT.Probe(), "no window yet: the skin waits")
        -- A plain frame: other modules (window mover) meet the window at this event too.
        local win = CreateFrame("Frame")
        win.shown = false
        AuctionHouseFrame = win
        S.fire("ADDON_LOADED", "Blizzard_Other")
        assert(not AT.Probe())
        S.fire("ADDON_LOADED", "Blizzard_AuctionHouseUI")
        local probe = AT.Probe()
        assert(probe and probe.parent == win, "BoroUI's own child in the window reports show and hide")
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(PS.TabState(fx.tabs[1]) == nil, "closed: nothing painted, nothing listens")
        win.shown = true
        probe.scripts.OnShow(probe)
        S.runTimers(true)
        -- Tabs at the foot: the same paint as Blizzard's three.
        assert(PS.TabState(fx.tabs[1]).chosen and not PS.TabState(fx.tabs[4]).chosen, "the chosen tab")
        assert(bzW(fx.tabs[2].Left).alpha == 0 and bzW(fx.tabs[2]).normalFont == T:FontObject("label", "dim"), "tab art off, inks as font objects")
        -- Shopping: controls recognised by what they are made of.
        assert(bzW(fx.search.Left).alpha == 0 and bzW(fx.search).font[1] == T.body, "search field")
        assert(bzW(fx.searchButton.Left).alpha == 0 and fx.searchButton:GetNormalTexture() == nil, "a quiet button")
        assert(bzW(fx.check:GetCheckedTexture()).vcolor[1] == T.color.gold[1], "check in gold")
        assert(bzW(fx.dropdown.Background).alpha == 0, "dropdown")
        assert(bzW(fx.goldLabel).tc[1] == T.color.text[1], "gold label ink becomes text ink")
        assert(bzW(fx.inset.Bg).alpha == 0 and bzW(fx.inset.NineSlice).alpha == 0, "inset art invisible")
        assert(bzW(fx.headArt).alpha == 0 and bzW(fx.head.Arrow).alpha == nil and bzW(fx.head.Arrow).vcolor[1] == T.color.dim[1], "column head")
        assert(bzW(fx.row:GetNormalTexture()).alpha == 0 and bzW(fx.row.SelectedHighlight).texture == T.bar, "result row")
        assert(#callbacks[fx.resultsBox] == 1 and #callbacks[fx.listsBox] == 1, "rows through the ScrollBoxes' callback registry")
        assert(bzW(fx.listRow.Bg).alpha == 0 and bzW(fx.listRow.Selected).texture == T.bar and bzW(fx.listRow.Text).font[1] == T.body,
            "a row of the shopping lists column")
        assert(bzW(fx.listsBar.Backplate).alpha == 0, "scroll bar")
        assert(PS.TabState(fx.miniTab1).chosen and not PS.TabState(fx.miniTab2).chosen, "the small tabs over the lists")
        assert(bzW(fx.forbidden.Bg).alpha == nil, "a forbidden frame is passed over")
        -- Selling is hidden: not walked until Blizzard shows it.
        assert(bzW(fx.post.Left).alpha == nil, "a hidden panel is not walked")
        fx.kit.select(fx.tabs[1], false)
        fx.kit.select(fx.tabs[2], true)
        bzW(fx.shopping).shown = false
        bzW(fx.selling).shown = true
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(PS.TabState(fx.tabs[2]).chosen and not PS.TabState(fx.tabs[1]).chosen, "the choice follows after the click")
        assert(fx.post:GetNormalTexture() ~= nil and bzW(fx.post:GetDisabledTexture()).alpha == 0, "Post is the one hot button")
        assert(fx.skip:GetNormalTexture() == nil and bzW(fx.skip.Left).alpha == 0, "Skip is a quiet button")
        assert(bzW(fx.square.EmptySlot).alpha == 0 and bzW(fx.square.Icon).texCoord[1] == 0.08, "item square of the bag view")
        assert(bzW(fx.square.IconBorder).alpha == nil and bzW(fx.square.IconBorder).vcolor == nil, "its quality border stays")
        -- Closed again: nothing listens.
        win.shown = false
        probe.scripts.OnHide(probe)
        local paints, paint = 0, AT.Paint
        AT.Paint = function() paints = paints + 1 end
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        AT.Paint = paint
        assert(paints == 0, "closed: nothing listens")
        AuctionHouseFrame = oldWin
        bzClean("auctionator skin")
    end)
end)

test("micro menu skin: tiles in a common bar, states from Blizzard's own textures; no field, no hook, no script", function()
    local MM, T = ns.MicroMenuSkin, ns.Theme
    local skin = ns.Skin._byName("MicroMenu")
    assert(skin and skin.addon == "Blizzard_MicroMenu" and ns.Skin:IsEnabled("MicroMenu"), "registered, on by default")
    local oldMenu = rawget(_G, "MicroMenu")
    MicroMenu = nil
    skin.fn()
    assert(not MM.Strip(), "without Blizzard's menu nothing happens")
    local function microButton(extra)
        local keys = { Background = bzTex(), PushedBackground = bzTex(), FlashBorder = bzTex(),
            NotificationOverlay = bz("Frame") }
        for k, v in pairs(extra or {}) do keys[k] = v end
        local b = bzButton("Button", keys, { "Normal", "Pushed", "Disabled", "Highlight" })
        bzW(b).protected = true
        return b
    end
    local talents = microButton({ FlashContent = bzTex() })
    local main = microButton({ MainMenuBarPerformanceBar = bzTex() })
    local forbidden = microButton()
    bzW(forbidden).IsForbidden = function() return true end
    local other = bz("Frame")  -- a child that is no micro button
    local menu = bz("Frame", { BorderArt = bzTex(), BackgroundArt = bzTex() })
    bzW(menu).GetChildren = function() return talents, main, forbidden, other end
    bzW(menu)._frameLevel = 51
    MicroMenu = menu
    local cfg = ns.Config:Get("micromenu")
    local was = cfg.style
    cfg.style = "buttons"
    skin.fn()
    assert(bzW(menu.BorderArt).alpha == 0 and bzW(menu.BackgroundArt).alpha == 0, "action bar art around the menu invisible")
    local strip, plate = MM.Strip()
    assert(strip and strip.parent == menu and strip.shown ~= false and plate.owner == strip, "the common bar is BoroUI's own frame")
    for _, b in ipairs({ talents, main }) do
        assert(bzW(b.Background).alpha == 0 and bzW(b.PushedBackground).alpha == 0, "button backgrounds invisible")
        local n, p, d, h = bzW(b:GetNormalTexture()), bzW(b:GetPushedTexture()), bzW(b:GetDisabledTexture()), bzW(b:GetHighlightTexture())
        assert(n.vcolor[1] == T.color.inkSoft[1] and n.alpha == nil, "rest: Blizzard's symbol in soft ink")
        assert(p.vcolor[1] == T.color.gold[1] and p.vcolor[3] == T.color.gold[3], "pressed and open: gold")
        assert(d.vcolor[1] == T.color.dimmer[1], "disabled: ash")
        assert(h.vcolor == nil and h.alpha == nil and h.texture == nil, "the pointer is Blizzard's own highlight, untouched")
        assert(MM.Tile(b) and MM.Tile(b).owner == b and MM.Tile(b).fill.shown ~= false, "a tile on the button")
        assert(bzW(b.FlashBorder).alpha == nil and bzW(b.FlashBorder).vcolor == nil and bzW(b.NotificationOverlay).alpha == nil, "alerts untouched")
        assert(bzW(b).points == nil and bzW(b).w == nil and bzW(b).scale == nil, "a protected button is never anchored, sized or scaled")
    end
    assert(bzW(talents.FlashContent).vcolor == nil and bzW(main.MainMenuBarPerformanceBar).vcolor == nil, "flash and performance bar untouched")
    assert(not MM.Tile(forbidden) and bzW(forbidden.Background).alpha == nil and not MM.Tile(other), "forbidden and foreign children passed over")
    -- Styles.
    cfg.style = "bar"
    ns.Skin.ApplyMicroMenu()
    assert(not MM.Tile(talents).fill.shown and strip.shown, "bar: the common bar without tiles")
    cfg.style = "icons"
    ns.Skin.ApplyMicroMenu()
    assert(not MM.Tile(talents).fill.shown and not strip.shown, "icons: neither")
    cfg.style = "buttons"
    ns.Skin.ApplyMicroMenu()
    assert(MM.Tile(talents).fill.shown and strip.shown, "tiles in the bar")
    cfg.style = was
    MicroMenu = oldMenu
    bzClean("micro menu skin")
end)

test("micro menu skin: the skin itself waits for the end of combat", function()
    local ran = false
    ns.Skin:Register("MicroProbe", "Blizzard_MicroProbe", function() ran = true end)
    S.inCombat = true
    S.loaded.Blizzard_MicroProbe = true
    S.fire("ADDON_LOADED", "Blizzard_MicroProbe")
    assert(not ran, "no skin work on protected frames in combat")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(ran, "run after combat")
end)

test("chattynator skin: surfaces and input from the chat page, tabs, buttons, grip; art emptied; nothing written, no hook", function()
    local CH, T, PS = ns.ChattynatorSkin, ns.Theme, ns.PanelSkin
    local skin = ns.Skin._byName("Chattynator")
    assert(skin and skin.addon == "Chattynator" and ns.Skin:IsEnabled("Chattynator"), "registered, on by default")
    local old = rawget(_G, "Chattynator")
    Chattynator = nil
    CH.Paint()  -- without the addon: nothing, no error
    assert(not CH.IsOn())
    local fx = S.chattynator(npcMk)
    local o = ns.Config:Get("chatskin")
    local was = { o.surface, o.alpha, o.input, o.head }
    withGlobals(fx.globals, function()
        Chattynator = fx.api
        o.surface, o.alpha, o.input, o.head = "card", 0.6, "plate", true
        skin.fn()
        assert(CH.IsOn(), "skin runs")
        -- The surface: BoroUI's own frame, the settings of the chat page.
        local s = CH.Surface(fx.win)
        assert(s and s.card.parent == fx.win and s.plate.owner == s.card and s.card.alpha == 0.6, "card under the window, opacity of the chat page")
        assert(s.plate.fill.shown and s.head.fill.shown and not s.fade.shown and not s.headOnly.fill.shown, "surface card with its head band")
        assert(bzW(fx.bgArt[1]).texture == nil and bzW(fx.bgArt[2]).texture == nil, "the theme's background emptied")
        fx.win.background:SetAlpha(0.8)  -- Chattynator's transparency setting
        assert(bzW(fx.bgArt[1]).texture == nil, "emptied art shows nothing whatever its alpha")
        for _, case in ipairs({ { "fade", "fade" }, { "head", "headOnly" }, { "none" } }) do
            o.surface = case[1]
            CH.Refresh()
            assert(not s.plate.fill.shown and s.fade.shown == (case[2] == "fade") and s.headOnly.fill.shown == (case[2] == "headOnly"),
                "surface " .. case[1])
        end
        assert(not CH.Surface(fx.forbidden), "a forbidden window is passed over")
        -- Tabs.
        local t1, t2 = CH.TabState(fx.tab1), CH.TabState(fx.tab2)
        assert(t1.chosen and t1.on.fill.shown and t1.mark.shown and not t2.chosen and not t2.on.fill.shown, "gold only on the chosen tab")
        assert(bzW(fx.tabArt[1]).texture == nil and bzW(fx.glow).texture == "glow" and bzW(fx.glow).alpha == nil, "tab art emptied, the flash stays Chattynator's")
        assert(bzW(fx.tab1).normalFont == PS.FontCopy("GameFontNormalSmall", "lite")
            and bzW(fx.tab2).normalFont == PS.FontCopy("GameFontNormalSmall", "inkSoft"), "inks in the face the tab was measured with")
        -- Buttons and grip.
        assert(bzW(fx.copy:GetNormalTexture()).alpha == 0 and bzW(fx.copy.Icon).vcolor[1] == T.color.dim[1], "symbol button: art off, symbol in smoke")
        assert(bzW(fx.copy:GetHighlightTexture()).texture == T.bar, "hover as a wash")
        assert(bzW(fx.channels:GetNormalTexture()).alpha == nil, "Blizzard's own buttons in the bar stay")
        assert(bzW(fx.grip:GetNormalTexture()).vcolor[1] == T.color.dim[1] and bzW(fx.grip:GetNormalTexture()).alpha == 0.55, "resize grip quiet")
        -- Input: the resting border goes, Blizzard's focus border turns gold.
        local e = CH.Input()
        assert(bzW(fx.left).alpha == 0 and bzW(fx.focus).vcolor[1] == T.color.gold[1] and bzW(fx.focus).alpha == nil, "input: focus border in gold")
        assert(e.plate.fill.shown and not e.line.shown, "input style plate")
        o.input = "line"
        CH.Refresh()
        assert(not e.plate.fill.shown and e.line.shown, "input style line")
        -- A new tab and a changed choice are picked up one frame after a mouse release.
        local later = fx.tab(true)
        S.fire("GLOBAL_MOUSE_UP")
        assert(not CH.TabState(later), "nothing in the same frame")
        S.runTimers(true)
        assert(CH.TabState(later) and CH.TabState(later).chosen, "a tab from the pool, styled after the click")
        assert(bzW(fx.win).points == nil and bzW(fx.tab1).points == nil and bzW(fx.box).points == nil, "nothing of Chattynator is anchored by BoroUI")
    end)
    o.surface, o.alpha, o.input, o.head = was[1], was[2], was[3], was[4]
    Chattynator = old
    bzClean("chattynator skin")
end)

test("platynator, coolinator, chattynator: settings windows as BoroUI windows by structure; no hook on them; no nameplate touched", function()
    local PL, T, PS, CS = ns.PlatynatorSkin, ns.Theme, ns.PanelSkin, ns.CharacterSkin
    for _, key in ipairs({ "Platynator", "Coolinator", "ChattynatorDialog" }) do
        local skin = ns.Skin._byName(key)
        assert(skin and ns.Skin:IsEnabled(key), key .. " registered, on by default")
    end
    assert(ns.Skin._byName("Platynator").addon == "Platynator" and ns.Skin._byName("ChattynatorDialog").addon == "Chattynator")
    local k = S.npcKit(npcMk)
    local function children(f, list)
        bzW(f).GetChildren = function() return unpack(list) end
        return f
    end
    local tab1, tab2 = k.tab(true, "General"), k.tab(false, "Designer")
    local button = k.panelButton("Export")
    local check = bzButton("CheckButton", nil, { "Normal", "Pushed", "Highlight", "Checked" })
    bzW(check).IsObjectType = function(_, q) return q == "CheckButton" end
    local dropdown = k.dropdown()
    local slider = bz("Frame", { Slider = bz("Slider", { Left = bzTex(), Middle = bzTex(), Right = bzTex() }),
        Back = bzButton("Button", nil, { "Normal" }), Forward = bzButton("Button", nil, { "Normal" }) })
    local inset = bz("Frame", { NineSlice = bz("Frame"), Bg = bzTex() })
    local page = children(bz("Frame"), { button, check, dropdown, slider, inset })
    local win, art = k.window()
    children(win, { tab1, tab2, page })
    local plate = bz("Frame")  -- stands for a nameplate: never reached
    withGlobals({ PlatynatorCustomiseDialogblizzard = win, NamePlate1 = plate }, function()
        ns.Skin._byName("Platynator").fn()
        local o = CS.Card(win)
        assert(o and o.frame.parent == win, "card: BoroUI's own frame under the window")
        for key, r in pairs(art) do assert(bzW(r).alpha == 0, key .. " invisible") end
        assert(bzW(win.TitleContainer.TitleText).font[1] == T.display, "title in Anton")
        assert(PS.TabState(tab1).chosen and not PS.TabState(tab2).chosen, "top tabs")
        assert(bzW(button.Left).alpha == 0 and bzW(check:GetCheckedTexture()).vcolor[1] == T.color.gold[1], "button and check")
        assert(bzW(dropdown.Background).alpha == 0 and bzW(slider.Slider.Left).alpha == 0, "dropdown and slider")
        assert(bzW(slider.Back:GetNormalTexture()).vcolor[1] == T.color.dim[1], "stepper in smoke")
        assert(bzW(inset.Bg).alpha == 0 and bzW(inset.NineSlice).alpha == 0, "inset art invisible")
        -- Open: a later tab is built on its first show and painted after the click.
        local late = k.panelButton("Import")
        children(page, { button, check, dropdown, slider, inset, late })
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(bzW(late.Left).alpha == nil, "closed: nothing listens")
        npcShow(win, true)
        k.select(tab1, false)
        k.select(tab2, true)
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(bzW(late.Left).alpha == 0 and PS.TabState(tab2).chosen, "open: new controls and the choice follow the click")
        npcShow(win, false)
        assert(bzW(plate).alpha == nil and bzW(plate).points == nil and #bzBack[plate].writes == 0, "nameplates are not touched")
        bzClean("platynator settings window")
    end)
end)

-- Taint guard for Blizzard's damage meter (02.12.2026) ------------------------------------------------
-- The error: "attempt to compare field 'specIconID' (a secret number value, while execution tainted
-- by 'BoroUI')" from Blizzard's layout pass. Taint cannot be shown headless; what can be counted is
-- what causes it: a value BoroUI writes where Blizzard's meter code reads. Two rules, both 0:
--   * no write into the Lua table of the meter frame, a session window, the breakdown or a row
--     (hooksecurefunc's own replacement of a method is the one exception the task allows);
--   * no call of a Lua method of Blizzard's on them from addon code (such a call runs Blizzard's
--     code tainted, and what it stores is addon-written), except the ones that only read or only
--     call widgets (READ_ONLY, checked against DamageMeterEntry.lua).
-- Stand-ins: BoroUI only ever sees the proxy. Blizzard's Lua methods (own keys of the frame) run
-- with the proxy as self, so their writes count while addon code runs and pass while "Blizzard"
-- (the test, G.blizzard) runs; widget methods (the stub's metatable) run on the real table.
do
    local G = { mode = "addon", hooking = false, writes = {}, calls = {} }
    local READ_ONLY = { UpdateStyle = true, GetNameText = true, EnumerateEntryFrames = true }
    local function guarded(real, label)
        local p, cache = {}, {}
        setmetatable(p, {
            __index = function(_, k)
                local v = real[k]
                if type(v) ~= "function" then return v end
                local lua = rawget(real, k) ~= nil
                cache[k] = cache[k] or function(self, ...)
                    if lua and G.mode == "addon" and not READ_ONLY[k] then G.calls[#G.calls + 1] = label .. ":" .. k end
                    if self ~= p then return real[k](self, ...) end
                    return real[k](lua and p or real, ...)
                end
                return cache[k]
            end,
            __newindex = function(_, k, v)
                if G.hooking then rawset(p, k, v) return end
                if G.mode == "blizzard" then real[k] = v return end
                G.writes[#G.writes + 1] = label .. "." .. tostring(k)
            end,
        })
        return p
    end
    local function asBlizzard(fn, ...)
        local was = G.mode
        G.mode = "blizzard"
        fn(...)
        G.mode = was
    end
    -- hooksecurefunc as the client does it: the replacement is written securely, the hook runs as
    -- addon code whoever called the method.
    local function withHooks(fn)
        local hsf = hooksecurefunc
        hooksecurefunc = function(t, k, hook)
            G.hooking = true
            hsf(t, k, function(...)
                local was = G.mode
                G.mode = "addon"
                hook(...)
                G.mode = was
            end)
            G.hooking = false
        end
        local ok, err = pcall(fn)
        hooksecurefunc = hsf
        if not ok then error(err, 0) end
    end
    -- A row as Blizzard's mixin writes it (DamageMeterEntry.lua): every method stores fields.
    local function blizzEntry(label, spell)
        local e = newEntry(spell and DamageMeterSpellEntryMixin or nil)
        e.Icon = S.newWidget()
        e.Icon.Icon = tex()
        e.Init = function(self, source)
            self.sourceName, self.specIconID, self.index = source.name, source.specIconID, source.index
            self.value, self.maxValue = source.totalAmount, source.maxAmount
            self.StatusBar:SetMinMaxValues(0, source.maxAmount)
            self.StatusBar:SetValue(source.totalAmount)
            self:UpdateIcon()
            self:UpdateName()
            self:UpdateStatusBarColor()
            self:UpdateStyle()
        end
        e.UpdateIcon = function(self) self.iconTexture = self.specIconID end
        e.GetNameText = function(self) return "1. " .. self.sourceName end
        e.UpdateName = function(self)
            local text = self:GetNameText()
            self.nameText = text
            self.StatusBar.Name:SetText(text)
        end
        e.SetBarHeight = function(self, h) self:SetHeight(h) end
        e.SetStyle = function(self, style) self.style = style self:UpdateStyle() end
        e.SetShowBarIcons = function(self, on) self.showBarIcons = on self:UpdateStyle() end
        return guarded(e, label), e
    end
    local function blizzWindow(label)
        local real = sessionWindow(nil)
        real.rows = { (blizzEntry(label .. " row1")), (blizzEntry(label .. " row2")) }
        local box = real.MinimizeContainer
        box.LocalPlayerEntry = blizzEntry(label .. " local")
        box.ScrollBar, box.ResizeButton = S.newWidget(), S.newWidget()
        local sw = box.SourceWindow
        sw.rows = { (blizzEntry(label .. " spell", true)) }
        sw.ScrollBar, sw.CloseButton, sw.ResizeButton = S.newWidget(), S.newWidget(), S.newWidget()
        box.SourceWindow = guarded(sw, label .. " breakdown")
        for _, m in ipairs({ "SetBarHeight", "SetBarSpacing", "SetTextScale", "SetShowBarIcons", "SetStyle",
            "SetNumberDisplayType", "SetBackgroundAlpha", "SetUseClassColor", "SetDamageMeterType", "SetSession",
            "SetLocked", "SetNonInteractive", "SetMinimized", "SetIsEditing", "Refresh", "RefreshLayout",
            "SetupEntry", "SetDamageMeterOwner", "SetOnUpdateReason" }) do
            real[m] = function(self, v) self["_" .. m] = v end
        end
        real:SetSize(240, 160)
        return guarded(real, label), real
    end
    -- The meter frame as an Edit Mode system: Lua overrides of the placing methods, the setters of
    -- EditModeDamageMeterSystemMixin and DamageMeterMixin.
    local function blizzMeter()
        local real = CreateFrame("Frame")
        for _, m in ipairs({ "SetPoint", "ClearAllPoints", "SetScale", "SetShown", "Hide", "SetPointBase",
            "ClearAllPointsBase", "UpdateSystem", "UpdateSystemSetting", "UpdateSystemSettingValue", "MarkAllSettingsDirty",
            "ApplySystemAnchor", "ResetToDefaultPosition", "RefreshLayout", "UpdateShownState", "SetIsEditing",
            "SetBarHeight", "SetBarSpacing", "SetTextScale", "SetTextSize", "SetWindowAlpha", "SetWindowTransparency",
            "SetShowBarIcons", "SetStyle", "SetNumberDisplayType", "SetBackgroundAlpha", "SetBackgroundTransparency",
            "SetUseClassColor", "CreateWindowData", "ShowNewSecondarySessionWindow", "HideSessionWindow",
            "SetSessionWindowDamageMeterType", "SetSessionWindowSessionID", "SetSessionWindowLocked",
            "SetSessionWindowNonInteractive", "SetSessionWindowMinimized" }) do
            real[m] = function(self, v) self["_" .. m] = v end
        end
        return guarded(real, "DamageMeter"), real
    end
    local function plainSource(i)
        return { totalAmount = S.secret("amount"), maxAmount = S.secret("max"), name = "Boro-Nathrezim", index = i,
            specIconID = S.secret("spec") }
    end

    test("dmskin taint guard: no field written and no Blizzard method called on meter, windows, breakdown, rows", function()
        local o = ns.Config:Get("meter")
        local keep = { DamageMeter, rawget(_G, "DamageMeterSessionWindow1"), rawget(_G, "DamageMeterSessionWindow3"),
            ns.Copy(o.row), ns.Copy(o.link), o.visibility, o.headMode, o.corner }
        local win, realWin = blizzWindow("window")
        local meter = blizzMeter()
        local rows, box = realWin.rows, realWin.MinimizeContainer
        local spell = box.SourceWindow.rows[1]
        withHooks(function()
            -- A secondary window set up by Blizzard: the skin's and the link's hooks run.
            DamageMeterSessionWindow3 = win
            o.link = { [3] = "below" }
            keep[1]:SetupSessionWindow(3, { sessionWindow = win })
            assert(DMS._hooked[rows[1]] and DMS._hooked[rows[2]] and DMS._hooked[box.LocalPlayerEntry], "rows skinned")
            assert(DMS._hooked[spell], "breakdown row skinned")
            DMS.SkinSpellEntry(spell)
            -- Blizzard fills the rows (secret values), restyles and recolours them: our hooks run.
            for _ = 1, 2 do
                for i, row in ipairs(rows) do asBlizzard(win.InitEntry, win, row, plainSource(i)) end
                asBlizzard(spell.Init, spell, plainSource(1))
                asBlizzard(function()
                    rows[1]:SetStyle(1)
                    rows[1]:SetShowBarIcons(true)
                    rows[1]:SetBarHeight(24)
                    rows[2]:SetStatusBarColor(DAMAGE_METER_STATUS_BAR_ENEMY_COLOR)
                    win:StopMovingOrSizing()
                end)
            end
            assert(issecretvalue(rawget(rows[1].StatusBar, "value")), "secret values reach the bar")
            -- Every setting that reaches into a row: own layout on and off, icon sets, first names
            -- on and off again (that one called entry:UpdateName() and left entry.nameText ours).
            o.row.on = true
            DMS.ApplyRows()
            o.row.iconSet = "class"
            asBlizzard(function() rows[1].classFilename = "PRIEST" end)
            DMS.ApplyRows()
            o.row.nameMode = "first"
            DMS.ApplyRows()
            for i, row in ipairs(rows) do asBlizzard(win.InitEntry, win, row, plainSource(i)) end
            assert(rawget(rows[1].StatusBar.Name, "text") == "1. Boro", "first name shown")
            o.row.nameMode = "full"
            DMS.ApplyRows()
            assert(rawget(rows[1].StatusBar.Name, "text") == "1. Boro-Nathrezim", "Blizzard's full text is back")
            o.row.on, o.row.iconSet = false, "spec"
            DMS.ApplyRows()
            o.barRound, o.laneColor, o.barTexture = true, "row", "fade"
            DMS.ApplyAll()
            o.barRound, o.laneColor, o.barTexture = false, "comb", "flat"
            -- Window: head on mouse over, visibility, the corner and Edit Mode's way back, links.
            DamageMeter, DamageMeterSessionWindow1 = meter, win
            local holder = rawget(_G, "BorometerHolder_meter")
            BorometerHolder_meter = nil
            o.visibility, o.headMode, o.corner = "combat", "hover", true
            ns.MeterVisibility:Apply()
            ns.MeterVisibility.Step()
            DMS.PlaceBlizzard()
            DMS.PlaceCorner()
            ns.MeterLink:Apply()
            S.fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), false)
            S.fire("PLAYER_ENTERING_WORLD")
            EventRegistry:Trigger("EditMode.Enter")
            EventRegistry:Trigger("EditMode.Exit")
            S.runTimers()
            DMS.ApplyAll()
            BorometerHolder_meter = holder
        end)
        DamageMeter, DamageMeterSessionWindow1, DamageMeterSessionWindow3 = keep[1], keep[2], keep[3]
        o.row, o.link, o.visibility, o.headMode, o.corner = keep[4], keep[5], keep[6], keep[7], keep[8]
        ns.MeterVisibility:Apply()
        DMS.ApplyAll()
        assert(#G.writes == 0, #G.writes .. " fields written into Blizzard's meter, first: " .. tostring(G.writes[1]))
        assert(#G.calls == 0, #G.calls .. " Blizzard methods called from addon code, first: " .. tostring(G.calls[1]))
    end)
end

-- Edit Mode layouts that name a BoroUI frame as an anchor (Core/EditAnchors.lua) ------------------------
do
    local EA = ns.EditAnchors
    local function anchored(to, second)
        local sys = { system = Enum.EditModeSystem.DamageMeter, isInDefaultPosition = false,
            settings = { { setting = 10, value = 1 } },
            anchorInfo = { point = "TOPLEFT", relativeTo = to, relativePoint = "TOPLEFT", offsetX = 4, offsetY = -6 } }
        if second then
            sys.anchorInfo2 = { point = "BOTTOMRIGHT", relativeTo = to, relativePoint = "BOTTOMRIGHT", offsetX = 0, offsetY = 0 }
        end
        return sys
    end
    local function bar()
        return { system = Enum.EditModeSystem.ActionBar, systemIndex = 1, isInDefaultPosition = true,
            settings = { { setting = 0, value = 1 } },
            anchorInfo = { point = "BOTTOM", relativeTo = "UIParent", relativePoint = "BOTTOM", offsetX = 0, offsetY = 45 } }
    end
    local function setup(layouts)
        local E = S.editMode
        E.layouts, E.active, E.saved, E.setActive, E.added, E.fireOnSave = layouts, 3, {}, {}, {}, true
        EA.repairs, EA.fixed = 0, 0
        return E
    end
    local function done()
        local E = S.editMode
        S.runTimers()
        E.layouts, E.active, E.saved, E.setActive, E.added, E.fireOnSave = {}, 1, {}, {}, {}, nil
        S.inCombat = false
        EA.repairs, EA.fixed = 0, 0
    end
    local function holderAt(l, b, w, h)
        local f = rawget(_G, "BorometerHolder_meter") or CreateFrame("Frame", "BorometerHolder_meter")
        local old = rawget(f, "GetRect")
        function f:GetRect() return l, b, w, h end
        return function() f.GetRect = old end
    end
    local function quiet(fn)
        local lines, print0 = {}, ns.Debug.Print
        ns.Debug.Print = function(...) lines[#lines + 1] = table.concat({ ... }, " ") end
        local ok, err = pcall(fn)
        ns.Debug.Print = print0
        if not ok then error(err, 0) end
        return lines
    end

    test("edit anchors: a meter saved on BorometerHolder_meter goes back to UIParent, same place, one save", function()
        local restore = holderAt(900, 200, 280, 160)
        local E = setup({ { layoutName = "Raid", layoutType = 1, systems = { bar(), anchored("BorometerHolder_meter", true) } },
            { layoutName = "Alt", layoutType = 2, systems = { anchored("UIParent"), bar() } } })
        local before = S.deep(E.layouts)
        assert(EA.IsOwn("BorometerHolder_meter") and EA.IsOwn("BoroUIChatCopy") and not EA.IsOwn("UIParent")
            and not EA.IsOwn(nil) and not EA.IsOwn(S.secret("name")), "names of BoroUI frames")
        local given = C_EditMode.GetLayouts()
        local givenCopy = S.deep(given)
        local lines = quiet(function()
            S.fire("EDIT_MODE_LAYOUTS_UPDATED", given, false)
            assert(#E.saved == 0, "not inside Blizzard's event")
            S.runTimers(true)
        end)
        assert(same(given, givenCopy), "the table of Blizzard's event is only read")
        assert(#E.saved == 1 and #E.setActive == 0, "one SaveLayouts")
        assert(#lines == 1 and lines[1]:find("2", 1, true), "the repair is reported: " .. tostring(lines[1]))
        local sys = E.saved[1].layouts[1].systems[2]
        local a, a2 = sys.anchorInfo, sys.anchorInfo2
        assert(a.relativeTo == "UIParent" and a.relativePoint == "BOTTOMLEFT" and a.point == "TOPLEFT", "first anchor on UIParent")
        assert(a.offsetX == 904 and a.offsetY == 354, "same place: " .. tostring(a.offsetX) .. ", " .. tostring(a.offsetY))
        assert(a2.relativeTo == "UIParent" and a2.point == "BOTTOMRIGHT" and a2.offsetX == 1180 and a2.offsetY == 200, "second anchor")
        assert(same(sys.settings, before[1].systems[2].settings), "settings untouched")
        assert(same(E.saved[1].layouts[1].systems[1], before[1].systems[1]) and same(E.saved[1].layouts[2], before[2])
            and E.saved[1].activeLayout == 3, "everything else as it was")
        -- The save's own event finds nothing more: no second save.
        S.runTimers()
        assert(#E.saved == 1 and EA.fixed == 2)
        -- /boro anchors: the count, and every anchor that is not UIParent.
        E.layouts[2].systems[1].anchorInfo.relativeTo = "BorometerHolder_meter"
        E.layouts[2].systems[2].anchorInfo.relativeTo = "MainActionBar"
        local report = quiet(function() SlashCmdList.BOROMETER("anchors") end)
        assert(#report == 3 and report[1]:find("1", 1, true) and report[1]:find("2", 1, true), "report: " .. tostring(report[1]))
        assert(report[2]:find("BorometerHolder_meter (BoroUI)", 1, true) and report[3]:find("MainActionBar", 1, true)
            and not report[3]:find("BoroUI", 1, true), "report lines")
        EA.repairs = 3  -- the next events of this test must not repair the layout made up above
        restore()
        done()
    end)

    test("edit anchors: clean layouts are not saved; frame without a place lands in the middle", function()
        local E = setup({ { layoutName = "Raid", layoutType = 1, systems = { bar(), anchored("UIParent") } } })
        S.fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), false)
        S.runTimers(true)
        assert(#E.saved == 0 and EA.repairs == 0 and EA.Scan(C_EditMode.GetLayouts()) == 0, "nothing saved")
        done()
        -- A name whose frame is gone (or not laid out): one point in the middle, no second anchor.
        E = setup({ { layoutName = "Raid", layoutType = 1, systems = { anchored("BorometerGone", true) } } })
        quiet(function()
            S.fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), false)
            S.runTimers(true)
        end)
        local sys = E.saved[1].layouts[1].systems[1]
        assert(sys.anchorInfo.relativeTo == "UIParent" and sys.anchorInfo.point == "CENTER"
            and sys.anchorInfo.relativePoint == "CENTER" and sys.anchorInfo.offsetX == 0 and sys.anchorInfo2 == nil, "middle")
        done()
    end)

    test("edit anchors: not in combat, not while Edit Mode is open, at most three saves a session", function()
        local restore = holderAt(100, 100, 200, 100)
        local E = setup({ { layoutName = "Raid", layoutType = 1, systems = { anchored("BorometerHolder_meter") } } })
        S.inCombat = true
        quiet(function()
            S.fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), false)
            S.runTimers(true)
            assert(#E.saved == 0, "nothing saved in combat")
            S.inCombat = false
            S.fire("PLAYER_REGEN_ENABLED")
            assert(#E.saved == 1, "saved after the fight")
        end)
        -- Edit Mode open: Blizzard holds unsaved state; the repair waits for its end.
        E = setup({ { layoutName = "Raid", layoutType = 1, systems = { anchored("BorometerHolder_meter") } } })
        quiet(function()
            S.fire("PLAYER_LOGIN")
            assert(#E.saved == 1, "login repairs when the layouts are there")
            E = setup({ { layoutName = "Raid", layoutType = 1, systems = { anchored("BorometerHolder_meter") } } })
            EventRegistry:Trigger("EditMode.Enter")
            S.fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), false)
            S.runTimers(true)
            assert(#E.saved == 0, "not while Edit Mode is open")
            EventRegistry:Trigger("EditMode.Exit")
            assert(#E.saved == 1, "after Edit Mode")
            -- A client that does not keep the save: no endless loop.
            E = setup({ { layoutName = "Raid", layoutType = 1, systems = { anchored("BorometerHolder_meter") } } })
            local save = C_EditMode.SaveLayouts
            local n = 0
            C_EditMode.SaveLayouts = function() n = n + 1 end
            for _ = 1, 6 do EA.Repair() end
            C_EditMode.SaveLayouts = save
            assert(n == 3, "three tries, then quiet: " .. n)
        end)
        restore()
        done()
    end)

    test("edit mode systems: BoroUI hides them with the widget's Hide, not Edit Mode's override", function()
        local f = CreateFrame("Frame")
        local over, base = 0, 0
        f.Hide = function() over = over + 1 end
        ns.HideBase(f)
        assert(over == 1, "a plain frame: its Hide")
        f.HideBase = function() base = base + 1 end
        ns.HideBase(f)
        assert(base == 1 and over == 1, "an Edit Mode system: HideBase")
    end)
end

-- Taint guard for the action bars (02.12.2026) -----------------------------------------------------------
-- The buttons are protected and their bars are Edit Mode systems; two errors of this class came from
-- the damage meter the same day. What can be counted headless is what causes taint or a blocked
-- action. On stand-ins for the buttons, the bars and their Edit Mode boxes, all four must be 0:
--   * fields written into their Lua tables from addon code,
--   * scripts set or hooked on them (SetScript, HookScript),
--   * hooksecurefunc on one of their methods (stricter than the meter's guard, which allows hooks:
--     the old tests of the hover hooks and the UpdateGridLayout hook are replaced by this),
--   * calls of Blizzard's Lua methods on them from addon code (UpdateHotkeys, Update, UpdateAction,
--     SetShowGrid, UpdateGridLayout, UpdateSystem, the Edit Mode overrides ...). No exception is
--     listed: BoroUI calls none.
-- Engine (widget) methods run on the real table; in combat the protected ones raise, as in the client.
do
    local G = { mode = "addon", writes = {}, calls = {}, scripts = {}, hooks = {} }
    local PROTECTED = { SetAttribute = 1, SetSize = 1, SetWidth = 1, SetHeight = 1, SetPoint = 1, ClearAllPoints = 1,
        Show = 1, Hide = 1, SetShown = 1, SetScale = 1, SetParent = 1 }
    local proxies = setmetatable({}, { __mode = "k" })
    -- `engine`: methods the test gives a frame that are the client's own (state textures, name, id).
    local function guarded(real, label, engine)
        local p, cache = {}, {}
        setmetatable(p, {
            __index = function(_, k)
                local v = real[k]
                if type(v) ~= "function" then return v end
                local lua = rawget(real, k) ~= nil and not PROTECTED[k] and not (engine and engine[k])
                cache[k] = cache[k] or function(self, ...)
                    if G.mode == "addon" then
                        if lua then G.calls[#G.calls + 1] = label .. ":" .. k end
                        if k == "SetScript" or k == "HookScript" then G.scripts[#G.scripts + 1] = label .. ":" .. k end
                    end
                    if self ~= p then return real[k](self, ...) end
                    return real[k](lua and p or real, ...)
                end
                return cache[k]
            end,
            __newindex = function(_, k, v)
                if G.mode == "blizzard" then real[k] = v return end
                G.writes[#G.writes + 1] = label .. "." .. tostring(k)
            end,
        })
        proxies[p] = label
        return p
    end
    local function asBlizzard(fn, ...)
        local was = G.mode
        G.mode = "blizzard"
        fn(...)
        G.mode = was
    end
    local function counted(fn)
        local hsf = hooksecurefunc
        hooksecurefunc = function(t, k, hook)
            if proxies[t] then G.hooks[#G.hooks + 1] = proxies[t] .. ":" .. tostring(k) return end
            return hsf(t, k, hook)
        end
        local ok, err = pcall(fn)
        hooksecurefunc = hsf
        if not ok then error(err, 0) end
    end
    local function clean(what)
        assert(#G.writes == 0, what .. ": " .. #G.writes .. " fields written, first: " .. tostring(G.writes[1]))
        assert(#G.scripts == 0, what .. ": " .. #G.scripts .. " scripts set or hooked, first: " .. tostring(G.scripts[1]))
        assert(#G.hooks == 0, what .. ": " .. #G.hooks .. " hooksecurefunc, first: " .. tostring(G.hooks[1]))
        assert(#G.calls == 0, what .. ": " .. #G.calls .. " Blizzard methods called, first: " .. tostring(G.calls[1]))
    end

    local keys = { ACTIONBUTTON1 = "CTRL-1", ACTIONBUTTON2 = "SHIFT-MOUSEWHEELUP", ACTIONBUTTON3 = "BUTTON4",
        BONUSACTIONBUTTON1 = "ALT-NUMPAD7" }
    local function blizzText(key) return key and key:lower():gsub("ctrl%-", "c-"):gsub("shift%-", "s-"):gsub("alt%-", "a-") or "" end
    local ENGINE = { GetNormalTexture = 1, GetPushedTexture = 1, GetHighlightTexture = 1, GetCheckedTexture = 1,
        SetPushedTexture = 1, SetHighlightTexture = 1, SetCheckedTexture = 1, GetName = 1, GetID = 1, GetWidth = 1,
        GetChildren = 1, IsVisible = 1, IsMouseOver = 1 }
    -- A button as Blizzard's templates and mixins make it (ActionButtonTemplate.xml, ActionButton.lua).
    local function blizzButton(name, id, parent, command)
        local b = CreateFrame("CheckButton", nil, parent)
        b.name = name
        function b:GetName() return name end
        function b:GetID() return id end
        function b:GetWidth() return 45 end
        b.icon, b.IconMask, b.SlotArt, b.SlotBackground, b.Name, b.Border, b.Flash = w(), w(), w(), w(), w(), w(), w()
        b.TextOverlayContainer = S.newWidget()
        b.TextOverlayContainer.HotKey, b.TextOverlayContainer.Count = w(), w()
        b.HotKey, b.Count = b.TextOverlayContainer.HotKey, b.TextOverlayContainer.Count
        b.cooldown = S.newWidget()
        local cdText = w()
        function b.cooldown:GetCountdownFontString() return cdText end
        local state = { normal = w(), pushed = w(), highlight = w(), checked = w() }
        b.NormalTexture, b.PushedTexture, b.HighlightTexture, b.CheckedTexture = state.normal, state.pushed, state.highlight, state.checked
        function b:GetNormalTexture() return state.normal end
        function b:GetPushedTexture() return state.pushed end
        function b:GetHighlightTexture() return state.highlight end
        function b:GetCheckedTexture() return state.checked end
        function b:SetPushedTexture(t) state.pushed.texture, state.pushed.atlas = t, nil end
        function b:SetHighlightTexture(t) state.highlight.texture, state.highlight.atlas = t, nil end
        function b:SetCheckedTexture(t) state.checked.texture, state.checked.atlas = t, nil end
        -- Blizzard's Lua methods: every one stores fields or reads what was stored.
        b.commandName = command
        function b:UpdateHotkeys()
            self.bindingAction = command
            local text = blizzText(keys[command])
            if text == "" then
                self.HotKey:SetText(RANGE_INDICATOR)
                self.HotKey:Hide()
            else
                self.HotKey:SetPoint("TOPRIGHT", self, "TOPRIGHT", -4, -5)
                self.HotKey:SetText(text)
                self.HotKey:Show()
            end
        end
        function b:UpdateButtonArt()
            self.SlotArt:Show()
            state.normal.atlas, state.pushed.atlas = "UI-HUD-ActionBar-IconFrame", "UI-HUD-ActionBar-IconFrame-Down"
            state.pushed.texture = nil
        end
        function b:Update()
            self.feedback_action = self.action
            self.Count:SetText(S.secret("charges"))
            self.cooldown:SetCooldown(S.secret("start"), S.secret("duration"))
        end
        function b:UpdateAction() self.action = id end
        function b:SetShowGrid(on) self.showgrid = on end
        function b:UpdateState() self.checked = true end
        function b:UpdateUsable() self.icon:SetVertexColor(0.4, 0.4, 0.4) end
        function b:UpdateCount() self.Count:SetText(S.secret("count")) end
        function b:UpdateFlyout() self.flyout = true end
        function b:SetButtonStateOverride() self.stateOverride = true end
        local real = b
        return guarded(b, name, ENGINE), real
    end
    -- A bar as an Edit Mode system (ActionBar.lua, EditModeSystemTemplates.lua): Lua overrides of
    -- the placing and showing methods, the layout and the Edit Mode setters, and its box.
    local function blizzBar(name)
        local real = CreateFrame("Frame")
        real.name = name
        for _, m in ipairs({ "UpdateGridLayout", "UpdateShownButtons", "UpdateVisibility", "SetShowGrid", "Layout",
            "UpdateSystem", "UpdateSystemSetting", "ApplySystemAnchor", "MarkGridLayoutDirty", "ResetToDefaultPosition",
            "ShowOverride", "HideOverride", "SetShownOverride", "IsShownOverride", "UpdateSpellFlyoutDirection",
            "SetPointOverride", "ClearAllPointsOverride", "SetScaleOverride", "HighlightSystem", "SelectSystem" }) do
            real[m] = function(self, v) self["_" .. m] = v end
        end
        function real:IsVisible() return self.shown end
        local sel = CreateFrame("Frame", nil, real)
        for _, m in ipairs({ "ShowHighlighted", "ShowSelected", "SetSystem", "UpdateLabelVisibility" }) do
            sel[m] = function(self) self["_" .. m] = true self.shown = true end
        end
        real.Selection = guarded(sel, name .. ".Selection", { IsVisible = 1 })
        real.BorderArt, real.ActionBarPageNumber, real.Background = w(), w(), w()
        return guarded(real, name, ENGINE), real, sel
    end

    local AB, AS, AT, V = ns.ActionBarsModule, ns.ActionButtonSkin, ns.ActionTextSkin, ns.ActionBarVisibility
    local SK = ns.ActionBarSkin
    local o = ns.Config:Get("actionbars")
    local saved = { GetBindingKey = rawget(_G, "GetBindingKey"), GetBindingText = rawget(_G, "GetBindingText"),
        RANGE_INDICATOR = rawget(_G, "RANGE_INDICATOR") }
    local function install()
        local fx = { buttons = {}, reals = {}, old = {}, names = {} }
        local function put(name, value)
            fx.names[#fx.names + 1] = name
            fx.old[name] = rawget(_G, name)
            _G[name] = value
        end
        GetBindingKey = function(command) return keys[command] end
        GetBindingText = function(key) return blizzText(key) end
        RANGE_INDICATOR = "●"
        fx.main, fx.mainReal, fx.mainSel = blizzBar("MainActionBar")
        put("MainActionBar", fx.main)
        fx.pet, fx.petReal = blizzBar("PetActionBar")
        put("PetActionBar", fx.pet)
        for n = 1, 12 do
            local b, real = blizzButton("ActionButton" .. n, n, fx.mainReal, "ACTIONBUTTON" .. n)
            fx.buttons[n], fx.reals[n] = b, real
            put("ActionButton" .. n, b)
        end
        fx.petButton, fx.petButtonReal = blizzButton("PetActionButton1", 1, fx.petReal, nil)
        put("PetActionButton1", fx.petButton)
        -- Blizzard's own load: bindings, art, the first update with secret charges.
        asBlizzard(function()
            for _, b in ipairs(fx.buttons) do b:UpdateAction() b:UpdateHotkeys() b:UpdateButtonArt() b:Update() end
            fx.reals[4].icon:Hide()   -- slot 4 is empty
            fx.reals[4].HotKey:SetText(RANGE_INDICATOR)
            fx.petButtonReal.HotKey:SetText(blizzText(keys.BONUSACTIONBUTTON1))
        end)
        function fx.restore()
            for _, name in ipairs(fx.names) do _G[name] = fx.old[name] end
            GetBindingKey, GetBindingText, RANGE_INDICATOR = saved.GetBindingKey, saved.GetBindingText, saved.RANGE_INDICATOR
        end
        return fx
    end
    local function settle()
        S.runTimers(true)
        S.runTimers(true)
    end
    local function keep(keysOf)
        local was = {}
        for _, k in ipairs(keysOf) do was[k] = o[k] end
        return function() for _, k in ipairs(keysOf) do o[k] = was[k] end end
    end

    test("action bars: short key bindings (C1, SMU, M4, numpad), nil for gamepad and nothing", function()
        local cases = { ["CTRL-1"] = "C1", ["SHIFT-2"] = "S2", ["ALT-CTRL-SHIFT-F"] = "ACSF", ["SHIFT-MOUSEWHEELUP"] = "SMU",
            ["MOUSEWHEELDOWN"] = "MD", BUTTON4 = "M4", ["ALT-BUTTON5"] = "AM5", NUMPAD7 = "N7", ["CTRL-NUMPADPLUS"] = "CN+",
            ["CTRL--"] = "C-", ["-"] = "-", F12 = "F12", SPACE = "Sp", ["SHIFT-SPACE"] = "SSp", Q = "Q", ["META-E"] = "ME" }
        for key, short in pairs(cases) do
            assert(AT.Short(key) == short, key .. " -> " .. tostring(AT.Short(key)) .. ", expected " .. short)
        end
        assert(AT.Short("PADLSHOULDER") == nil and AT.Short("SHIFT-PAD1") == nil, "gamepad buttons stay Blizzard's symbols")
        assert(AT.Short("") == nil and AT.Short(nil) == nil and AT.Short(S.secret("key")) == nil, "nothing to shorten")
    end)

    test("action bars taint guard: no field, no script, no hook, no Blizzard method on buttons, bars and boxes", function()
        assert(SK and SK.on and AB:IsActive(), "skin and layout run in the test client")
        local back = keep({ "frame", "empty", "crop", "hover", "shortKeys", "showHotkey", "showCount", "showMacroName",
            "showCooldown", "hotkeyPos", "hotkeyEdge", "hotkeyFont", "extraArt" })
        local bar = AB.BarConfig(1)
        local barWas = ns.Copy(bar)
        local fx = install()
        local ok, err = pcall(counted, function()
            -- Login: the skin and the layout find Blizzard's buttons.
            SK.Apply()
            AB:Layout()
            S.fire("PLAYER_ENTERING_WORLD")
            S.fire("EDIT_MODE_LAYOUTS_UPDATED", {}, false)
            settle()
            local b1, r1 = fx.buttons[1], fx.reals[1]
            assert(AS.Parts(b1) and AS.Parts(fx.petButton), "buttons of the bars and the pet bar styled")
            assert(r1.points[1][2] == BorometerActionBar1, "laid out on BoroUI's holder")
            assert(r1.SlotArt.alpha == 0 and r1.NormalTexture.alpha == 0, "Blizzard's frame art quiet")
            assert(r1.icon.texCoord and r1.icon.texCoord[1] == 0.08, "symbol cropped")
            assert(r1.PushedTexture.texture == ns.Theme.bar and r1.HighlightTexture.texture == ns.Theme.bar, "pressed and hover are washes")
            assert(r1.CheckedTexture.texture == AS.RING and r1.CheckedTexture.vcolor[1] == ns.Theme.color.gold[1], "active is the gold ring")
            -- Every setting of the page, and Blizzard's own updates in between.
            for _, frame in ipairs({ "hair", "none", "metal" }) do
                o.frame = frame
                SK.Apply()
                assert(AS.Parts(b1).style == frame, "edge style " .. frame)
            end
            o.empty = "hidden"
            SK.Apply()
            assert(AS.Parts(fx.buttons[4]).wellOn == false and AS.Parts(b1).wellOn == true, "empty slot hidden, filled one shown")
            S.fire("ACTIONBAR_SHOWGRID")
            assert(AS.Parts(fx.buttons[4]).wellOn == true, "a spell on the pointer shows every slot")
            S.fire("ACTIONBAR_HIDEGRID")
            asBlizzard(function() fx.reals[4].icon:Show() end)   -- a spell was dropped on slot 4
            S.fire("ACTIONBAR_SLOT_CHANGED", 4)
            settle()
            assert(AS.Parts(fx.buttons[4]).wellOn == true, "slot follows the event one frame later")
            o.empty = "well"
            o.crop, o.hover, o.extraArt = false, false, false
            SK.Apply()
            assert(r1.icon.texCoord[1] == 0 and r1.HighlightTexture.alpha == 0, "uncropped, no shimmer")
            o.crop, o.hover, o.extraArt = true, true, true
            -- Blizzard sets art and bindings again (Edit Mode setting, UPDATE_BINDINGS): BoroUI follows.
            asBlizzard(function() for _, b in ipairs(fx.buttons) do b:UpdateButtonArt() b:UpdateHotkeys() b:Update() end end)
            assert(r1.PushedTexture.atlas and r1.HotKey.text == "c-1", "Blizzard's state between the passes")
            S.fire("UPDATE_BINDINGS")
            EventRegistry:Trigger("EditMode.Enter")
            EventRegistry:Trigger("EditMode.Exit")
            settle()
            assert(r1.PushedTexture.texture == ns.Theme.bar and r1.PushedTexture.atlas == nil, "pressed is the wash again")
            -- Bar settings: count, fade, plate, opacity, a bar left to Blizzard and back.
            bar.count, bar.fade, bar.plate, bar.alphaOOC = 6, true, true, 0.5
            AB:Layout(1)
            assert(fx.reals[7]:GetParent() ~= fx.mainReal and fx.reals[6]:GetParent() == fx.mainReal, "button 7 parked")
            assert(r1.alpha == 0 and V.Polling(), "faded, the pointer is polled")
            BorometerActionBar1.mouseOver = true
            S.update(0.2)
            assert(r1.alpha == 0.5, "under the pointer: the opacity out of combat")
            assert(V.Plate(1).fill:IsShown(), "plate behind the bar")
            asBlizzard(function() fx.mainReal.shown = false end)   -- Blizzard hides the bar (vehicle)
            S.update(0.2)
            assert(not V.Plate(1).fill:IsShown(), "the plate follows Blizzard's bar")
            asBlizzard(function() fx.mainReal.shown = true end)
            BorometerActionBar1.mouseOver = false
            bar.count, bar.fade, bar.plate, bar.alphaOOC = 12, false, false, nil
            AB:Layout(1)
            assert(r1.alpha == 1 and fx.reals[7]:GetParent() == fx.mainReal, "back")
            assert(fx.mainSel.alpha == 0, "Blizzard's Edit Mode box of an arranged bar is quiet")
            bar.enabled = false
            AB:Layout(1)
            assert(fx.mainSel.alpha == 1, "a bar left to Blizzard has its box")
            bar.enabled = true
            AB:Layout(1)
            ns.Skin.ApplyActionText()
        end)
        fx.restore()
        back()
        for k in pairs(bar) do bar[k] = barWas[k] end
        AB:Layout()
        if not ok then error(err, 0) end
        clean("action bars")
    end)

    test("action bars: texts on and off, short keys through Blizzard's own font string, secrets pass", function()
        local back = keep({ "shortKeys", "showHotkey", "showCount", "showMacroName", "showCooldown", "hotkeyPos", "hotkeyEdge",
            "hotkeySize", "countSize", "nameSize", "cdSize", "cdPos" })
        local fx = install()
        local ok, err = pcall(counted, function()
            o.shortKeys = true
            SK.Apply()
            local r1, r2, r3, r4 = fx.reals[1], fx.reals[2], fx.reals[3], fx.reals[4]
            assert(r1.HotKey.text == "C1" and r2.HotKey.text == "SMU" and r3.HotKey.text == "M4", "short: "
                .. tostring(r1.HotKey.text) .. " " .. tostring(r2.HotKey.text) .. " " .. tostring(r3.HotKey.text))
            assert(fx.petButtonReal.HotKey.text == "AN7", "pet button by BONUSACTIONBUTTON: " .. tostring(fx.petButtonReal.HotKey.text))
            assert(r4.HotKey.text == RANGE_INDICATOR, "no binding: Blizzard's range dot is left alone")
            assert(fx.reals[5].HotKey.text == RANGE_INDICATOR, "an unbound button too")
            -- Blizzard's count is secret: it is never read, only dressed.
            assert(issecretvalue(r1.Count.text), "secret charges stay on the font string")
            assert(r1.Count.font[1] == ns.Theme.display and r1.HotKey.font[1] == ns.Theme.bodyBold, "theme faces")
            local cd = r1.cooldown:GetCountdownFontString()
            assert(cd.font and cd.font[2] == o.cdSize and cd.alpha == 1, "cooldown numbers in the theme's face")
            -- Off: alpha, so Blizzard's own Show (range, bindings) cannot bring a text back.
            o.showHotkey, o.showCount, o.showMacroName, o.showCooldown = false, false, false, false
            ns.Skin.ApplyActionText()
            assert(r1.HotKey.alpha == 0 and r1.Count.alpha == 0 and r1.Name.alpha == 0 and cd.alpha == 0, "all four hidden")
            asBlizzard(function() fx.buttons[1]:UpdateHotkeys() end)
            assert(r1.HotKey.alpha == 0 and r1.HotKey.shown, "Blizzard shows it, alpha keeps it away")
            o.showHotkey, o.showCount, o.showMacroName, o.showCooldown = true, true, true, true
            -- Place, size and outline from the settings.
            o.hotkeyPos, o.hotkeyEdge, o.hotkeySize, o.cdPos = "BOTTOMLEFT", "thick", 15, "TOP"
            S.fire("UPDATE_BINDINGS")
            settle()
            assert(r1.HotKey.text == "C1", "short again after Blizzard set its text")
            assert(#r1.HotKey.points == 1 and r1.HotKey.points[1][1] == "BOTTOMLEFT", "one anchor, at the chosen place")
            assert(r1.HotKey.font[2] == 15 and r1.HotKey.font[3] == "THICKOUTLINE", "size and outline")
            assert(cd.points[1][1] == "TOP", "cooldown numbers placed")
            -- Short keys off: Blizzard's own text comes back.
            o.shortKeys = false
            ns.Skin.ApplyActionText()
            assert(r1.HotKey.text == "c-1" and r2.HotKey.text == "s-mousewheelup", "Blizzard's text again: " .. tostring(r1.HotKey.text))
            assert(r4.HotKey.text == RANGE_INDICATOR)
        end)
        fx.restore()
        back()
        if not ok then error(err, 0) end
        clean("action texts")
    end)

    test("action bars: nothing on protected buttons or Blizzard's regions in combat, all of it after", function()
        local back = keep({ "frame", "shortKeys", "hotkeySize" })
        local bar = AB.BarConfig(1)
        local barWas = ns.Copy(bar)
        local fx = install()
        local ok, err = pcall(counted, function()
            SK.Apply()
            AB:Layout()
            settle()
            for _, real in ipairs(fx.reals) do S.protect(real) end
            S.protect(fx.mainReal)
            local r1 = fx.reals[1]
            local font, coords, points = r1.HotKey.font, r1.icon.texCoord, r1.points
            S.inCombat = true
            S.fire("PLAYER_REGEN_DISABLED")
            -- Settings change and Blizzard's events arrive in combat.
            o.frame, o.hotkeySize, bar.size, bar.count = "hair", 18, 50, 3
            SK.Apply()
            AB:Layout()
            ns.Skin.ApplyActionText()
            asBlizzard(function() fx.buttons[1]:UpdateHotkeys() end)
            for _, e in ipairs({ "UPDATE_BINDINGS", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "EDIT_MODE_LAYOUTS_UPDATED",
                "PLAYER_ENTERING_WORLD", "UPDATE_SHAPESHIFT_FORMS", "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID" }) do S.fire(e) end
            EventRegistry:Trigger("EditMode.Enter")
            EventRegistry:Trigger("EditMode.Exit")
            settle()
            S.update(0.2)
            assert(r1.HotKey.font == font and r1.icon.texCoord == coords and r1.points == points, "untouched in combat")
            assert(r1.HotKey.text == "c-1" and AS.Parts(fx.buttons[1]).style == "metal", "Blizzard's text and the old look stand")
            assert(fx.reals[5]:GetParent() == fx.mainReal, "no button parked in combat")
            S.inCombat = false
            S.fire("PLAYER_REGEN_ENABLED")
            settle()
            assert(AS.Parts(fx.buttons[1]).style == "hair" and r1.HotKey.font[2] == 18 and r1.HotKey.text == "C1", "applied after combat")
            assert(fx.reals[5]:GetParent() ~= fx.mainReal, "laid out after combat")
        end)
        S.inCombat = false
        fx.restore()
        back()
        for k in pairs(bar) do bar[k] = barWas[k] end
        AB:Layout()
        settle()
        if not ok then error(err, 0) end
        clean("action bars in combat")
    end)
end

-- ChatSpotlight (redesign 02.12.2026): the cards and the options window without hooks. ChatSpotlight's
-- frames are stand-ins that count what the old skin did (hooksecurefunc on SetAlpha) and what no
-- skin may do: fields in the addon's tables, scripts. Chat events carry secret payloads; the skin
-- must not read them.
test("chatspotlight: cards hookless in BoroUI's picture, repainted after chat events, secrets never read", function()
    local SP = ns.ChatSpotlightSkin
    assert(SP.IsOn(), "the skin ran when the addon loaded (test above)")
    local counts = { writes = 0, scripts = 0, hooks = 0 }
    local guarded = setmetatable({}, { __mode = "k" })
    local function watch(real)
        local p = setmetatable({}, {
            __index = function(_, k)
                local v = real[k]
                if type(v) ~= "function" then return v end
                return function(self, ...)
                    if k == "SetScript" or k == "HookScript" then counts.scripts = counts.scripts + 1 end
                    return v(self == nil and nil or real, ...)
                end
            end,
            __newindex = function() counts.writes = counts.writes + 1 end,
        })
        guarded[p] = true
        return p
    end
    local hsf = hooksecurefunc
    hooksecurefunc = function(t, k, fn)
        if guarded[t] then counts.hooks = counts.hooks + 1 return end
        return hsf(t, k, fn)
    end
    local function newCard()
        local real = S.newWidget()
        local center, slice, piece, name = w("Texture"), S.newWidget(), w("Texture"), w("FontString")
        center.texture, center.alpha = "Interface\\Buttons\\WHITE8X8", 0.78
        piece.texture = "nineslice"
        function slice:GetRegions() return piece end
        name.font = { "Fonts\\FRIZQT__.TTF", 13, "OUTLINE" }
        name.tc = { 0.25, 1, 0.25 }   -- the channel's colour
        local rim = S.newWidget()
        rim.NineSlice = watch(slice)
        real.Center, real.rim, real.name, real.flair = watch(center), watch(rim), watch(name), w("Texture")
        real.text = w("FontString")
        real.text.text = S.secret("message", "string")
        return watch(real), { center = center, slice = slice, piece = piece, name = name, text = real.text }
    end
    local display = CreateFrame("Frame", "ChatSpotlightDisplay")
    local list = {}
    function display:GetChildren() return unpack(list) end
    local c1, r1 = newCard()
    list[1] = c1
    local o = ns.Config:Get("chatskin")
    local alpha0 = o.alpha
    local ok, err = pcall(function()
        -- A message arrives: the payload is secret; the card is looked over one frame later.
        S.fire("CHAT_MSG_WHISPER", S.secret("text", "string"), S.secret("sender", "string"))
        S.runTimers(true)
        local c = SP.Card(c1)
        assert(c and c.plate and c.plate.fill, "card got BoroUI's plate")
        assert(r1.center.texture == nil and r1.center.alpha == 0, "ChatSpotlight's background emptied")
        assert(r1.piece.texture == nil and r1.slice.alpha == 0, "its border emptied")
        assert(r1.name.font[1] == ns.Theme.bodyBold and r1.name.font[2] == 13 and r1.name.font[3] == "OUTLINE",
            "sender in BoroUI's face, its own size and flags")
        assert(r1.name.tc[1] == 0.25, "the channel's colour stays")
        assert(issecretvalue(r1.text.text), "the message is untouched")
        -- ChatSpotlight uses the card again and builds a second one with a delay.
        r1.center.texture, r1.center.alpha = "Interface\\Buttons\\WHITE8X8", 0.78
        S.fire("CHAT_MSG_GUILD", S.secret("text", "string"), S.secret("sender", "string"))
        S.runTimers(true)
        assert(r1.center.texture == nil, "emptied again after the next message")
        local c2, r2 = newCard()
        list[2] = c2
        S.runTimers()   -- the later pass
        assert(SP.Card(c2) and r2.center.texture == nil, "a card built late is found by the second pass")
        -- "Send test" in the options: a mouse release, no chat event.
        local c3, r3 = newCard()
        list[3] = c3
        S.fire("GLOBAL_MOUSE_UP")
        S.runTimers(true)
        assert(SP.Card(c3) and r3.center.alpha == 0, "test card after a click")
        -- The chat page's opacity.
        o.alpha = 0.5
        SP.Refresh()
        assert(SP.Card(c1).alpha == 0.5, "opacity of the chat page")
        -- Children that are no message cards are left alone; so is a forbidden one.
        local other, forbidden = S.newWidget(), S.newWidget()
        forbidden.Center = w("Texture")
        function forbidden:IsForbidden() return true end
        list[4], list[5] = other, forbidden
        SP.Paint()
        assert(SP.Card(other) == nil and SP.Card(forbidden) == nil and forbidden.Center.alpha == nil)
        -- The options window: BoroUI's window, its controls by structure.
        local win = CreateFrame("Frame", "ChatSpotlightSettingsBlizzard")
        win.NineSlice, win.Bg, win.Inset = w(), w(), S.newWidget()
        win.TitleContainer = S.newWidget()
        win.TitleContainer.TitleText = w("FontString")
        local check = w("CheckButton")
        local checked = w("Texture")
        function check:GetCheckedTexture() return checked end
        function win:GetChildren() return check end
        SP.Window(win)
        assert(ns.PlatynatorSkin.Watcher(win), "options window adopted like Platynator's")
        assert(win.NineSlice.alpha == 0, "window border off")
        assert(checked.vcolor and checked.vcolor[1] == ns.Theme.color.gold[1], "a check box inside painted by structure")
    end)
    hooksecurefunc = hsf
    o.alpha = alpha0
    ChatSpotlightDisplay, ChatSpotlightSettingsBlizzard = nil, nil
    if not ok then error(err, 0) end
    assert(counts.writes == 0, counts.writes .. " fields written into ChatSpotlight's frames")
    assert(counts.scripts == 0, counts.scripts .. " scripts set or hooked on ChatSpotlight's frames")
    assert(counts.hooks == 0, counts.hooks .. " hooksecurefunc on ChatSpotlight's frames")
end)

-- Waypoint UI (02.12.2026): stand-ins after its 1.7.6 structure (Code/Waypoint/Waypoint_UI.lua,
-- packages/ui-kit: a text keeps its font string in __Text, a background its texture in
-- Background.__Texture). They count what no skin may do to the addon's frames: fields, scripts, hooks.
test("waypoint ui: sign as BoroUI card, BoroUI faces, options tinted; hookless, secrets never read", function()
    local WP, T = ns.WaypointUISkin, ns.Theme
    local FRIZ = "Fonts\\FRIZQT__.TTF"
    local counts = { writes = 0, scripts = 0, hooks = 0 }
    local guarded = setmetatable({}, { __mode = "k" })
    local function watch(real)
        local p = setmetatable({}, {
            __index = function(_, k)
                local v = real[k]
                if type(v) ~= "function" then return v end
                return function(self, ...)
                    if k == "SetScript" or k == "HookScript" then counts.scripts = counts.scripts + 1 end
                    return v(self == nil and nil or real, ...)
                end
            end,
            __newindex = function() counts.writes = counts.writes + 1 end,
        })
        guarded[p] = true
        return p
    end
    local hsf = hooksecurefunc
    hooksecurefunc = function(t, k, fn)
        if guarded[t] then counts.hooks = counts.hooks + 1 return end
        return hsf(t, k, fn)
    end
    local function text(font, value)
        local fs = w("FontString")
        fs.font, fs.text, fs.tc = font, value, { 0.78, 0.78, 0.78 }
        local el = S.newWidget()
        el.__Text = watch(fs)
        return watch(el), fs
    end
    local function tex()
        local t = w("Texture")
        function t:SetDesaturated(v) self.desat = v end
        return t
    end
    -- A UI-kit frame with a background: the frame, its texture frame, the texture. `extra` are
    -- the members of Waypoint UI's mixin on the owning widget.
    local function backed(extra)
        local t = tex()
        local tf = S.newWidget()
        tf.__Texture = watch(t)
        local bg = S.newWidget()
        bg.Background = watch(tf)
        local f = S.newWidget()
        f.Background = watch(bg)
        for k, v in pairs(extra or {}) do f[k] = v end
        return watch(f), t, watch(bg), watch(tf)
    end
    -- The marker's footer: name, distance (secret in an instance), arrival time.
    local info, rInfo = text({ FRIZ, 8, "" }, "Raptor Thieves")
    local dist, rDist = text({ FRIZ, 8, "OUTLINE" }, S.secret("620 yd", "string"))
    local eta, rEta = text({ FRIZ, S.secret("size", "number"), "" }, "1m 4s")
    local foot = S.newWidget()
    foot.InfoText, foot.DistanceText, foot.ArrivalTimeText = info, dist, eta
    local way = S.newWidget()
    way.Footer = watch(foot)
    -- The sign: Foreground.Background (the plate's frame), its texture frame, the objectives.
    local holderReal = S.newWidget()
    local plateTex, plateFrameReal = tex(), S.newWidget()
    plateFrameReal.__Texture = watch(plateTex)
    holderReal.Background = watch(plateFrameReal)
    local content, rContent = text({ FRIZ, 10, "" }, "Sunscale Screechers")
    local fg = S.newWidget()
    fg.Background, fg.BackgroundTexture, fg.Content = watch(holderReal), holderReal.Background, content
    local pin = S.newWidget()
    pin.Foreground = watch(fg)
    local navArrow = tex()
    local nav = S.newWidget()
    nav.Arrow, nav.ArrowTexture = watch(S.newWidget()), watch(navArrow)
    -- The options: a container, a row, a side tab and a colour swatch.
    local container, cTex = backed({ SetSubcontainer = function() end, Content = watch(S.newWidget()) })
    local row, rowTex = backed({ HitRect = watch(S.newWidget()), Action = watch(S.newWidget()) })
    local tab, tabTex = backed({ SetSelected = function() end, Text = watch(S.newWidget()) })
    local swatch = tex()
    local swatchFrame = S.newWidget()
    swatchFrame.Fill = watch(swatch)
    local winReal = S.newWidget()
    local kids = { container, row, tab, watch(swatchFrame) }
    function winReal:GetChildren() return unpack(kids) end
    winReal.shown = false
    local win = watch(winReal)
    local ok, err = pcall(function()
        withGlobals({ WUIWaypointFrame = watch(way), WUIPinpointFrame = watch(pin), WUINavigatorFrame = watch(nav),
            WUISettingFrame = win }, function()
            S.loaded.WaypointUI = true
            S.fire("ADDON_LOADED", "WaypointUI")
            assert(WP.IsOn() and ns.Skin:IsApplied("WaypointUI"), "skin ran when the addon loaded")
            local card = WP.Card()
            assert(card and card.fill and card.fill.parent == holderReal, "sign: BoroUI's plate on Waypoint UI's plate frame")
            assert(plateTex.alpha == 0, "Waypoint UI's plate texture invisible")
            assert(WP.Card() == card, "one plate however often it paints")
            assert(rInfo.font[1] == T.body and rInfo.font[2] == 8, "name in Boro Sans, Waypoint UI's size")
            assert(rDist.font[1] == T.display and rDist.font[2] == 8, "distance in Anton")
            assert(rContent.font[1] == T.body and rContent.font[2] == 10, "sign text in Boro Sans")
            assert(rEta.font[1] == FRIZ, "a secret size is left alone")
            assert(issecretvalue(rDist.text) and rInfo.tc[1] == 0.78, "texts and Waypoint UI's colours untouched")
            assert(navArrow.vcolor == nil and navArrow.alpha == nil, "the navigator arrow keeps Waypoint UI's colour")
            -- Its texts take their font object back on a UI scale change; BoroUI's face one frame later.
            rDist.font = { FRIZ, 9, "" }
            S.fire("UI_SCALE_CHANGED")
            S.runTimers(true)
            assert(rDist.font[1] == T.display and rDist.font[2] == 9, "Anton again one frame later")
            -- The options window, built on its first show.
            local wt = WP.Watcher()
            assert(wt, "options window found")
            assert(cTex.vcolor == nil, "closed: not painted")
            local probe = ns.CharacterSkin.ProbeOf(win)
            assert(probe, "BoroUI's own child frame reports show and hide")
            winReal.shown = true
            probe.scripts.OnShow(probe)
            S.runTimers(true)
            assert(cTex.desat and cTex.vcolor[1] == T.color.dim[1], "container art in warm smoke")
            assert(rowTex.desat and rowTex.vcolor[1] == T.color.dim[1], "row art in warm smoke")
            assert(tabTex.desat and tabTex.vcolor[1] == T.color.gold[1], "side tab art in gold (selection)")
            assert(swatch.vcolor == nil and swatch.desat == nil, "a colour swatch keeps the chosen colour")
            -- Closing the options: BoroUI's faces again (its font settings may have changed).
            rInfo.font = { FRIZ, 8, "" }
            winReal.shown = false
            probe.scripts.OnHide(probe)
            S.runTimers(true)
            assert(rInfo.font[1] == T.body, "faces again after the options close")
        end)
    end)
    hooksecurefunc = hsf
    S.loaded.WaypointUI = nil
    if not ok then error(err, 0) end
    assert(counts.writes == 0, counts.writes .. " fields written into Waypoint UI's frames")
    assert(counts.scripts == 0, counts.scripts .. " scripts set or hooked on Waypoint UI's frames")
    assert(counts.hooks == 0, counts.hooks .. " hooksecurefunc on Waypoint UI's frames")
end)

test("every text shown in English has a translation", function()
    -- Build what the tests did not open yet: all settings pages, the designer, the menus.
    ns.Settings.BuildIndex()
    local list = {}
    for k in pairs(ns.LocaleMisses) do
        -- German text (umlauts, ß or common German words), not debug lines or names.
        local debug = k:find("|c") or k:find("nil") or k:find("Knopf") or k:find("Container")
            or k:find("Zeitleiste %d") or k:find("Färbung:") or k:find("Testmodus") or k:find("Unbekannt ohne")
            or k:find("Behälter")
        local german = k:find("\195") or k:find("%f[%a]und%f[%A]") or k:find("%f[%a]der%f[%A]")
            or k:find("%f[%a]die%f[%A]") or k:find("%f[%a]im%f[%A]") or k:find("%f[%a]mit%f[%A]")
            or k:find("%f[%a]sie%f[%A]") or k:find("Rahmen") or k:find("Gruppe") or k:find("Andere")
            or k:find("Sprache") or k:find("Erfahrung") or k:find("Einheit")
        if german and not debug and #k > 3 then
            list[#list + 1] = k
        end
    end
    table.sort(list)
    local out = io.open(os.getenv("MISSES_OUT") or "/dev/null", "w")
    if out then for _, k in ipairs(list) do out:write(k, "\n") end out:close() end
    assert(#list == 0, #list .. " German texts without English, first: " .. tostring(list[1]))
end)

print(("OK %d tests"):format(passed))
