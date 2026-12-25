-- Headless smoke test for BoroUI without BoroUI_Options: the core alone at login and in play, and
-- the loader that fetches the options on demand. Run through tools/smoke.py, once per mode:
-- "core" (a character that has seen the welcome), "welcome" (a character's first login) and "first"
-- (a first login that lands in a fight).
local root, mode = ...
dofile(root .. "/tools/wowstub.lua")
local S = STUB

local ns = {}
for line in io.lines(root .. "/BoroUI/BoroUI.toc") do
    if line:match("%.lua%s*$") then
        assert(loadfile(root .. "/BoroUI/" .. line:gsub("\\", "/"):gsub("%s+$", "")))("BoroUI", ns)
    end
end

local passed = 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if not ok then error("FAIL core/" .. mode .. " " .. name .. ": " .. tostring(err), 0) end
    passed = passed + 1
end

dofile(root .. "/tools/smoke_env.lua")

-- Everything BoroUI says in the chat, and the errors among it.
local said, errors = {}, {}
ns.Debug.Print = function(first, ...)
    local line = table.concat({ type(first) == "string" and ns.L(first) or tostring(first), ... }, " ")
    said[#said + 1] = line
    if line:find("Error") then errors[#errors + 1] = line end
end
local function saidCount(part)
    local n = 0
    for _, line in ipairs(said) do if line:find(part, 1, true) then n = n + 1 end end
    return n
end
local function noErrors(what) assert(#errors == 0, what .. ": " .. tostring(errors[1])) end

local options = { dir = root .. "/BoroUI_Options" }
S.demand.BoroUI_Options = options
local function loads() return options.loads or 0 end
-- Tables only the options define.
local function bare()
    return ns.Settings == nil and ns.Welcome == nil and ns.EditBar == nil and ns.QuickSettings == nil
        and ns.MenuUndo == nil and ns.CastDesigner == nil and ns.OwnFramesModule.Designer == nil
        and ns.Hub.Pick == nil
end
local slash = SlashCmdList.BOROMETER

if mode == "core" then BorometerDB = { welcomed = { ["Tester-Realm"] = true } } end
S.fire("ADDON_LOADED", "BoroUI")
S.fire("PLAYER_LOGIN")

test("login: no error, the namespace is the one global, no options file is loaded", function()
    noErrors("boot")
    assert(BoroUI_NS == ns, "BoroUI_NS is the core's table")
    assert(loads() == 0 and bare(), "nothing of BoroUI_Options at login")
    assert(type(ns.LoadOptions) == "function" and type(ns.WithOptions) == "function", "the loader")
    assert(ns.UI and ns.DesignKit and ns.Hub and ns.ModulesPage, "widgets, entry points and the module list stay in the core")
end)

if mode == "first" then
    test("first login into a fight: no welcome, nothing loads, nothing waits", function()
        S.fire("PLAYER_ENTERING_WORLD")
        S.inCombat = true
        S.runTimers()
        S.inCombat = false
        S.fire("PLAYER_REGEN_ENABLED")
        noErrors("first login in combat")
        assert(loads() == 0 and bare())
    end)
    print(("OK %d tests (core, %s)"):format(passed, mode))
    return
end

if mode == "welcome" then
    test("first login: the welcome loads the options once and opens", function()
        local opened
        local guard = ns.Debug.Guard
        ns.Debug.Guard = function(label, fn, ...)
            if label == "Welcome" then opened = fn == ns.Welcome.Open end
            return guard(label, fn, ...)
        end
        S.fire("PLAYER_ENTERING_WORLD")
        assert(loads() == 0 and bare(), "not before its moment")
        S.runTimers()
        ns.Debug.Guard = guard
        assert(loads() == 1 and opened, "loaded and opened")
        noErrors("welcome")
        S.fire("PLAYER_ENTERING_WORLD")
        S.runTimers()
        assert(loads() == 1, "once")
    end)
    print(("OK %d tests (core, %s)"):format(passed, mode))
    return
end

test("normal login: the world comes in, timers run, nothing loads", function()
    S.fire("PLAYER_ENTERING_WORLD")
    S.runTimers()
    S.runTimers()
    noErrors("entering world")
    assert(loads() == 0 and bare())
end)

test("play without the options: combat, group, raid, target, focus, threat; frames and skins work", function()
    local OF = ns.OwnFramesModule
    assert(OF:IsEnabled() and OF.Raid.IsActive(), "unit frames are built")
    assert(ns:GetModule("Skins"):IsEnabled() and #ns.Skin:List() > 0, "skins run")
    for round = 1, 2 do
        S.inCombat = true
        S.fire("PLAYER_REGEN_DISABLED")
        S.fire("PLAYER_TARGET_CHANGED")
        S.fire("PLAYER_FOCUS_CHANGED")
        S.fireUnit("UNIT_THREAT_SITUATION_UPDATE", "player")
        S.fireUnit("UNIT_HEALTH", "player")
        S.fireUnit("UNIT_AURA", "player")
        S.inRaid, S.inGroup = round == 1, true
        S.fire("GROUP_ROSTER_UPDATE")
        S.runTimers()
        S.inCombat = false
        S.fire("PLAYER_REGEN_ENABLED")
        S.fire("ZONE_CHANGED_NEW_AREA")
        S.fire("PLAYER_ENTERING_WORLD")
        S.runTimers()
    end
    S.inRaid, S.inGroup = false, false
    S.fire("GROUP_ROSTER_UPDATE")
    S.runTimers()
    noErrors("play")
    assert(ns.Combat:Pending() == 0, "nothing left waiting for the end of combat")
    assert(loads() == 0 and bare(), "play loads no options")
end)

test("a button of the core works before the options are loaded", function()
    local clicked = 0
    local b = ns.UI.Button(UIParent, "BoroUI", 200, function() clicked = clicked + 1 end)
    b:GetScript("OnClick")(b, "LeftButton", false)
    assert(clicked == 1, "the click ran")
    noErrors("core button")
end)

test("/boro status, perf, modules, module, version, skins list: without the options", function()
    local lines = ns.StatusReport.Lines()
    local text = table.concat(lines, "\n")
    assert(text:find("OwnFrames", 1, true) and text:find("Skins", 1, true), "the module list is the core's")
    slash("status")
    slash("perf")
    slash("modules")
    slash("version")
    slash("skins list")
    slash("module XPBar off")
    assert(not ns.Config:IsModuleEnabled("XPBar"))
    slash("module XPBar on")
    assert(ns.Config:IsModuleEnabled("XPBar"))
    noErrors("commands")
    assert(loads() == 0 and bare())
end)

test("options missing: one line in the chat, no error, the edit mode still opens", function()
    S.demand.BoroUI_Options = nil
    assert(ns.LoadOptions() == false, "not there")
    slash("")
    ns.Hub:Show()
    ns.SkinsPanel:Toggle()
    assert(ns.WithOptions(function() error("must not run") end) == false)
    assert(saidCount("BoroUI_Options") == 1 and saidCount("MISSING") == 1, "said once, with the game's reason")
    local before = #said
    slash("nosuchpage")
    assert(#said > before + 10, "an unknown word without the options: the help")
    slash("unlock")
    assert(ns.Mover:IsUnlocked(), "handles without the bar")
    EventRegistry:Trigger("EditMode.Enter")
    assert(not ns.Mover:IsUnlocked(), "Blizzard's Edit Mode ends the visit")
    EventRegistry:Trigger("EditMode.Exit")
    noErrors("missing")
    assert(saidCount("BoroUI_Options") == 1 and bare())
end)

test("options switched off: not loaded, and BoroUI does not switch them on", function()
    options.disabled = true
    S.demand.BoroUI_Options = options
    local enabled = false
    C_AddOns.EnableAddOn = function() enabled = true end
    assert(ns.LoadOptions() == false)
    slash("frames")
    C_AddOns.EnableAddOn = nil
    assert(not enabled and loads() == 0 and bare())
    noErrors("disabled")
    options.disabled = false
end)

test("first /boro in combat: waits for the end of the fight, then loads once and opens", function()
    S.inCombat = true
    S.fire("PLAYER_REGEN_DISABLED")
    assert(ns.LoadOptions() == nil, "no load in combat")
    slash("")
    slash("meter")
    assert(loads() == 0 and bare(), "nothing loads in the fight")
    assert(saidCount(ns.L("Die Einstellungen öffnen sich nach dem Kampf.")) == 2, "said each time")
    assert(ns.Combat:Pending() == 1, "one call waits")
    S.inCombat = false
    S.fire("PLAYER_REGEN_ENABLED")
    assert(loads() == 1 and ns.Settings and ns.Settings:IsShown(), "loaded and open after the fight")
    assert(ns.Settings.Current()[1] == "meter", "the last call ran: " .. tostring(ns.Settings.Current()[1]))
    noErrors("after combat")
end)

test("/boro: loads the options exactly once, then opens and closes as before", function()
    assert(ns.LoadOptions() == true and loads() == 1)
    slash("")
    assert(not ns.Settings:IsShown(), "/boro closes the open window")
    slash("")
    assert(ns.Settings:IsShown() and loads() == 1)
    -- Loaded: combat changes nothing, the window opens in a fight as it always did.
    slash("")
    S.inCombat = true
    local before = saidCount(ns.L("Die Einstellungen öffnen sich nach dem Kampf."))
    slash("")
    assert(ns.Settings:IsShown() and saidCount(ns.L("Die Einstellungen öffnen sich nach dem Kampf.")) == before)
    S.inCombat = false
    slash("")
    assert(ns.WithOptions(function() end) == true and loads() == 1)
    noErrors("loaded")
end)

test("every entry point opens through the loader", function()
    assert(ns.Hub.Pick and ns.EditBar and ns.QuickSettings and ns.Welcome and ns.OwnFramesModule.Designer, "all parts are there")
    Borometer_OnAddonCompartmentClick()
    assert(ns.Settings:IsShown(), "addon compartment")
    slash("")
    slash("xpbar")
    assert(ns.Settings:IsShown() and ns.Settings.Current()[1] == "xpbar", "/boro <page>")
    slash("frames")
    assert(ns.Settings.Current()[1] == "ownframes", "/boro frames")
    slash("skins")
    slash("unlock")
    assert(ns.Mover:IsUnlocked() and ns.EditBar.Frame() and ns.EditBar.Frame():IsShown(), "the edit mode has its bar")
    slash("unlock")
    assert(not ns.Mover:IsUnlocked())
    slash("pick")
    assert(ns.Mover.picking, "/boro pick")
    ns.Hub:EndPick()
    slash("welcome")
    slash("help")
    noErrors("entry points")
    assert(loads() == 1)
end)

test("texts of the loader have an English line", function()
    for _, key in ipairs({ "BoroUI_Options ist nicht installiert oder ausgeschaltet (%s).",
        "Die Einstellungen öffnen sich nach dem Kampf." }) do
        assert(ns.LocaleEN[key], key)
    end
end)

print(("OK %d tests (core, %s)"):format(passed, mode))
