local _, ns = ...
local L = ns.L

-- Blizzard's own settings of the damage meter (the twelve of Enum.EditModeDamageMeterSetting that
-- stand in Edit Mode's dialog) on BoroUI's meter page: read always, written only behind a switch.
--
-- HARD LIMIT (taint: "attempt to compare field 'specIconID' (a secret number value, while
-- execution tainted by 'BoroUI')"): this file never touches the meter frame, its windows or
-- EditModeManagerFrame: no call, no field, no hook. The one way to write is the C API:
--   C_EditMode.GetLayouts()  a fresh table { layouts = saved layouts only, activeLayout }
--   change the value in the active layout's entry of the system Enum.EditModeSystem.DamageMeter
--   C_EditMode.SaveLayouts(info)
-- Blizzard's manager applies a layout itself in its handler of EDIT_MODE_LAYOUTS_UPDATED, which
-- runs untainted whoever caused the event.
--
-- From Blizzard's source (wow-ui-source and the forever branch, same for both):
--   * EditModeManagerDocumentation.lua: GetLayouts, SaveLayouts, SetActiveLayout, OnLayoutAdded
--     carry no restriction (no HasRestrictions, no IsProtectedFunction, not SecureOnly).
--   * activeLayout counts Blizzard's presets first; the layouts of GetLayouts do not contain them
--     (UpdateLayoutInfo puts the presets in front). ReconcileLayoutsWithModern saves exactly the
--     form used here: the table of GetLayouts, changed, without presets.
--   * The meter is one system without systemIndex; its windows are per-character data of the
--     meter (DamageMeterPerCharacterSettings), not systems. So there is nothing to pick.
--   * Stored values are raw values; the dialog shows converted ones (EditModeSettingDisplayInfo:
--     ConvertValueDiffFromMin = raw + min, ConvertValueDefault = raw * step + min, both clamped).
--     The conversion is rebuilt here, not called.
-- Only the game shows: whether SaveLayouts alone makes the client fire EDIT_MODE_LAYOUTS_UPDATED
-- (docs/RECHERCHE.md). Without it Blizzard's manager keeps its old copy until /reload.
local BL = {}
ns.MeterLayout = BL

local SYSTEM, ACCOUNT, MAX_PER_TYPE = 23, 1, 5  -- fallbacks for the enum values
local WAIT, NUDGE = 0.3, 0.5                    -- bundle writes; wait for Blizzard's event

-- key, name in Enum.EditModeDamageMeterSetting, its value there (fallback), area of the page,
-- label: suffix of HUD_EDIT_MODE_SETTING_DAMAGE_METER_* and the German text used without it.
-- Sliders: min, max, step and conversion as in EditModeSettingDisplayInfo.lua. Choices in
-- Blizzard's order: { stored value, suffix, German }.
BL.SETTINGS = {
    { key = "width", enum = "FrameWidth", id = 3, area = "window", kind = "slider", global = "FRAME_WIDTH",
        de = "Breite", min = 200, max = 600, step = 1, conv = "diff", unit = "px" },
    { key = "height", enum = "FrameHeight", id = 4, area = "window", kind = "slider", global = "FRAME_HEIGHT",
        de = "Höhe", min = 120, max = 400, step = 1, conv = "diff", unit = "px" },
    { key = "transparency", enum = "Transparency", id = 6, area = "window", kind = "slider", global = "TRANSPARENCY",
        de = "Transparenz", min = 50, max = 100, step = 1, conv = "scale", unit = "pct" },
    { key = "background", enum = "BackgroundTransparency", id = 12, area = "window", kind = "slider",
        global = "BACKGROUND", de = "Hintergrund", min = 0, max = 100, step = 1, conv = "scale", unit = "pct" },
    { key = "style", enum = "Style", id = 1, area = "window", kind = "choice", global = "STYLE", de = "Stil",
        options = { { 0, "STYLE_DEFAULT", "Standard" }, { 2, "STYLE_BORDERED", "Mit Rahmen" }, { 1, "STYLE_THIN", "Schmal" } } },
    { key = "visibility", enum = "Visibility", id = 0, area = "window", kind = "choice", global = "VISIBILITY",
        de = "Sichtbarkeit", options = { { 0, "VISIBILITY_ALWAYS", "Immer" }, { 1, "VISIBILITY_IN_COMBAT", "Im Kampf" },
            { 2, "VISIBILITY_HIDDEN", "Versteckt" }, { 3, "VISIBILITY_IN_GROUP", "In Gruppe" } } },
    { key = "barHeight", enum = "BarHeight", id = 10, area = "rows", kind = "slider", global = "BAR_HEIGHT",
        de = "Balkenhöhe", min = 15, max = 40, step = 1, conv = "diff", unit = "px" },
    { key = "padding", enum = "Padding", id = 5, area = "rows", kind = "slider", global = "PADDING",
        de = "Abstand", min = 2, max = 10, step = 1, conv = "scale", unit = "px" },
    { key = "textSize", enum = "TextSize", id = 11, area = "rows", kind = "slider", global = "TEXT_SIZE",
        de = "Textgröße", min = 50, max = 150, step = 10, conv = "scale", unit = "pct" },
    { key = "numbers", enum = "Numbers", id = 2, area = "rows", kind = "choice", global = "NUMBERS", de = "Zahlen",
        options = { { 0, "NUMBERS_MINIMAL", "Minimal" }, { 1, "NUMBERS_COMPACT", "Kompakt" },
            { 2, "NUMBERS_COMPLETE", "Vollständig" } } },
    { key = "specIcon", enum = "ShowSpecIcon", id = 8, area = "rows", kind = "check", global = "SHOW_SPEC_ICON",
        de = "Spec-Symbol zeigen" },
    { key = "classColor", enum = "ShowClassColor", id = 9, area = "rows", kind = "check", global = "SHOW_CLASS_COLOR",
        de = "Klassenfarbe zeigen" },
}
-- Raw values of Blizzard's presets (EditModePresetLayouts.lua; Modern and Classic share the
-- entry), used only when the preset tables cannot be read.
local PRESET_RAW = { width = 200, height = 20, transparency = 50, background = 50, style = 0, visibility = 0,
    barHeight = 1, padding = 2, textSize = 5, numbers = 1, specIcon = 1, classColor = 1 }
local BY_KEY = {}
for _, d in ipairs(BL.SETTINGS) do BY_KEY[d.key] = d end

local function enum(name) return type(Enum) == "table" and type(Enum[name]) == "table" and Enum[name] or nil end
local function plainNumber(v) return ns.IsPlain(v) and type(v) == "number" end
local function systemID()
    local e = enum("EditModeSystem")
    return e and plainNumber(e.DamageMeter) and e.DamageMeter or SYSTEM
end
local function settingID(d)
    local e = enum("EditModeDamageMeterSetting")
    return e and plainNumber(e[d.enum]) and e[d.enum] or d.id
end
local function api() local a = rawget(_G, "C_EditMode") return type(a) == "table" and a or nil end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function text(suffix, de)
    local g = rawget(_G, "HUD_EDIT_MODE_SETTING_DAMAGE_METER_" .. suffix)
    return (type(g) == "string" and g ~= "") and g or L(de)
end

function BL.Label(d) return text(d.global, d.de) end
function BL.Choices(d)
    local out = {}
    for i, o in ipairs(d.options) do out[i] = { o[1], text(o[2], o[3]) } end
    return out
end

-- Stored value -> shown value, as Blizzard's dialog converts and clamps it.
function BL.ToShown(d, raw)
    if not plainNumber(raw) then return nil end
    if d.kind == "check" then return raw >= 1 end
    if d.kind == "choice" then return clamp(raw, 0, #d.options - 1) end
    return clamp(d.conv == "diff" and raw + d.min or raw * d.step + d.min, d.min, d.max)
end
function BL.ToRaw(d, shown)
    if d.kind == "check" then return shown and 1 or 0 end
    if not plainNumber(shown) then return nil end
    if d.kind == "choice" then return clamp(shown, 0, #d.options - 1) end
    shown = clamp(shown, d.min, d.max)
    if d.conv == "diff" then return shown - d.min end
    return math.floor((shown - d.min) / d.step + 0.5)
end

local function presetCount() return ns.MoverLayouts.PresetCount() end

-- Blizzard's preset layouts: a copy from a plain Lua table of Blizzard's (CopyTable, nothing is
-- written there). Not a frame and not the manager.
local function presetLayout(index)
    local m = rawget(_G, "EditModePresetLayoutManager")
    if type(m) ~= "table" or type(m.GetCopyOfPresetLayouts) ~= "function" then return nil end
    local ok, list = pcall(m.GetCopyOfPresetLayouts, m)
    return ok and type(list) == "table" and type(list[index]) == "table" and list[index] or nil
end

local function findSystem(layout)
    if type(layout) ~= "table" or type(layout.systems) ~= "table" then return nil end
    local id = systemID()
    for _, sys in ipairs(layout.systems) do
        if type(sys) == "table" and plainNumber(sys.system) and sys.system == id and type(sys.settings) == "table" then
            return sys
        end
    end
end
local function findSetting(sys, id)
    for _, entry in ipairs(sys.settings) do
        if type(entry) == "table" and plainNumber(entry.setting) and entry.setting == id then return entry end
    end
end

-- Reads Blizzard's layouts afresh. Returns the state for the page and, for writing, the layout
-- table, the active layout and the meter's system in it.
local function read()
    local a = api()
    if not (a and type(a.GetLayouts) == "function") then return nil end
    local ok, info = pcall(a.GetLayouts)
    if not ok or type(info) ~= "table" or type(info.layouts) ~= "table" or not plainNumber(info.activeLayout) then
        return nil
    end
    local presets, index = presetCount(), info.activeLayout
    local st = { index = index, presets = presets, preset = index >= 1 and index <= presets, values = {}, raw = {} }
    local layout
    if st.preset then layout = presetLayout(index) else layout = info.layouts[index - presets] end
    local sys = findSystem(layout)
    local name = type(layout) == "table" and layout.layoutName
    if not (ns.IsPlain(name) and type(name) == "string") then
        local g = st.preset and rawget(_G, index == 1 and "LAYOUT_STYLE_MODERN" or "LAYOUT_STYLE_CLASSIC")
        name = type(g) == "string" and g or (st.preset and (index == 1 and "Modern" or "Classic") or "?")
    end
    st.name = name
    st.assumed = st.preset and sys == nil   -- preset tables not readable: the values from the source
    st.found = sys ~= nil or st.assumed
    for _, d in ipairs(BL.SETTINGS) do
        local raw
        if sys then
            local entry = findSetting(sys, settingID(d))
            raw = entry and entry.value
        elseif st.assumed then
            raw = PRESET_RAW[d.key]
        end
        if plainNumber(raw) then
            st.raw[d.key] = raw
            st.values[d.key] = BL.ToShown(d, raw)
        end
    end
    return st, info, layout, sys
end

local state, pending, timer
local loaded, editing = false, false
BL.saves, BL.events = 0, 0

function BL.Refresh()
    loaded = true
    state = read()
    -- A value still waiting for its write stays on the page.
    if state and pending then for key, v in pairs(pending) do state.values[key] = v end end
    if BL.Changed then BL.Changed() end
    return state
end
function BL.State()
    -- The first look reads without telling the page (the page asks while it is being drawn).
    if not loaded then
        loaded = true
        state = read()
    end
    return state
end
function BL.Value(key)
    local st = BL.State()
    return st and st.values[key]
end
function BL.WriteOn() return ns.Config:Get("meter").blizzWrite == true end
function BL.Editing() return editing end

-- Why the rows are locked: "off" (switch), "none" (nothing to read), "editmode" (Blizzard holds
-- its own unsaved state there), "combat", "preset" (Modern, Classic), "missing" (no meter entry).
function BL.Locked()
    if not BL.WriteOn() then return "off" end
    local st = BL.State()
    if not st then return "none" end
    if editing then return "editmode" end
    if InCombatLockdown and InCombatLockdown() then return "combat" end
    if st.preset then return "preset" end
    if not st.found then return "missing" end
    local a = api()
    if not (a and type(a.SaveLayouts) == "function") then return "none" end
    return nil
end

local REASON = {
    off = "Gesperrt. Im Edit Mode ändern oder unter „Allgemein“ das Ändern einschalten.",
    none = "Blizzards Layouts sind nicht lesbar.",
    editmode = "Der Edit Mode ist offen: dort ändern.",
    combat = "Im Kampf gesperrt.",
    preset = "Vorlage von Blizzard, nicht änderbar. Lege unter „Allgemein“ ein eigenes Layout an.",
    missing = "Dieses Layout hat keinen Eintrag für das Damage Meter.",
}
function BL.ReasonText(reason) return reason and L(REASON[reason]) or L("Änderungen gehen in Blizzards Layout.") end
function BL.StatusText()
    local st = BL.State()
    if not st then return L(REASON.none) end
    return L("Blizzards Layout „%s“."):format(st.name) .. " " .. BL.ReasonText(BL.Locked())
end

-- Blizzard has not answered a save with its event: choosing the active layout again is the C
-- call that makes it read the layouts (SelectLayout relies on the same event).
local awaiting
local function nudge()
    if not awaiting then return end
    local index = awaiting
    awaiting = nil
    local a = api()
    if editing or (InCombatLockdown and InCombatLockdown()) then return end
    if not (a and type(a.SetActiveLayout) == "function") then return end
    BL.nudges = (BL.nudges or 0) + 1
    pcall(a.SetActiveLayout, index)
end

-- Writes what is pending: one SaveLayouts for all values changed since the last write. A lock
-- that came up meanwhile (combat, Edit Mode, another layout that is a preset) drops the values;
-- nothing is kept for later.
function BL.Flush()
    if timer then timer:Cancel() end
    timer = nil
    local list = pending
    pending = nil
    if not list then return false end
    local saved = false
    if not BL.Locked() then
        local st, info, _, sys = read()
        local a = api()
        if st and sys and not st.preset then
            local changed = false
            for key, shown in pairs(list) do
                local d = BY_KEY[key]
                local entry, raw = findSetting(sys, settingID(d)), BL.ToRaw(d, shown)
                if entry and raw ~= nil and plainNumber(entry.value) and entry.value ~= raw then
                    entry.value = raw
                    changed = true
                end
            end
            if changed then
                -- Set before the call: the client may send its event while SaveLayouts runs.
                awaiting = st.index
                if pcall(a.SaveLayouts, info) then
                    saved = true
                    BL.saves = BL.saves + 1
                    if awaiting then C_Timer.After(NUDGE, nudge) end
                else
                    awaiting = nil
                end
            end
        end
    end
    BL.Refresh()
    return saved
end

-- A changed row: the shown value. Returns false when locked (nothing is kept).
function BL.Set(key, shown)
    local d = BY_KEY[key]
    if not d or BL.Locked() then return false end
    pending = pending or {}
    pending[key] = shown
    if state then state.values[key] = shown end
    -- At most one write per WAIT: the first change starts the timer, later ones ride along.
    if not timer then timer = C_Timer.NewTimer(WAIT, function() timer = nil BL.Flush() end) end
    return true
end

-- A layout of the player's own from the active preset, as Blizzard's "new layout" does it
-- (EditModeManager.lua, MakeNewLayout): a copy of the preset with a name and the type Account,
-- put behind the last account layout, SaveLayouts, then C_EditMode.OnLayoutAdded(index, activate).
-- Returns true or false and why.
function BL.CreateOwn()
    local reason = BL.Locked()
    if reason ~= "preset" then return false, reason or "own" end
    local a = api()
    if not (a and type(a.SaveLayouts) == "function" and type(a.OnLayoutAdded) == "function") then return false, "none" end
    local st, info = read()
    local copy = st and st.preset and presetLayout(st.index)
    if not copy then return false, "none" end
    local types = enum("EditModeLayoutType")
    local account = types and plainNumber(types.Account) and types.Account or ACCOUNT
    local consts = type(Constants) == "table" and Constants.EditModeConsts
    local max = type(consts) == "table" and plainNumber(consts.EditModeMaxLayoutsPerType) and consts.EditModeMaxLayoutsPerType
        or MAX_PER_TYPE
    local count, pos, taken = 0, 1, {}
    for i, layout in ipairs(info.layouts) do
        if type(layout) == "table" then
            if ns.IsPlain(layout.layoutName) then taken[layout.layoutName] = true end
            if plainNumber(layout.layoutType) and layout.layoutType == account then count, pos = count + 1, i + 1 end
        end
    end
    if count >= max then return false, "full" end
    local name, n = "BoroUI", 1
    while taken[name] do n = n + 1 name = "BoroUI " .. n end
    if type(a.IsValidLayoutName) == "function" then
        local ok, valid = pcall(a.IsValidLayoutName, name)
        if ok and valid == false then return false, "name" end
    end
    copy.layoutType, copy.layoutName = account, name
    table.insert(info.layouts, pos, copy)
    if not pcall(a.SaveLayouts, info) then return false, "none" end
    BL.saves = BL.saves + 1
    pcall(a.OnLayoutAdded, st.presets + pos, true, false)
    BL.Refresh()
    return true, name
end

-- /boro meterlayout: what BoroUI reads (for reports).
function BL.Report()
    local p = ns.Debug.Print
    local st = BL.Refresh()
    if not st then p(L(REASON.none)) return end
    local reason = BL.Locked()
    p(L("Meter-Layout: „%s“ (Index %d, %s), schreibbar: %s"):format(st.name, st.index,
        st.preset and L("Vorlage von Blizzard") or L("eigenes Layout"), reason and L("nein") or L("ja")))
    p("  " .. BL.ReasonText(reason))
    p(L("  Gespeichert in dieser Sitzung: %d, Meldungen von Blizzard: %d, nachgefragt: %d"):format(BL.saves, BL.events,
        BL.nudges or 0))
    for _, d in ipairs(BL.SETTINGS) do
        local v = st.values[d.key]
        if d.kind == "check" then v = v == nil and "?" or (v and L("an") or L("aus"))
        elseif d.kind == "choice" then
            for _, c in ipairs(BL.Choices(d)) do if c[1] == v then v = c[2] end end
        end
        p(("  %s: %s (%s)"):format(BL.Label(d), tostring(v), tostring(st.raw[d.key])))
    end
end

-- Blizzard's event: its manager has applied the layout. The page reads again now and a moment
-- later (GetLayouts may still answer with the layout left, see Core/MoverLayouts.lua).
ns.Events:Register("EDIT_MODE_LAYOUTS_UPDATED", BL, function()
    BL.events = BL.events + 1
    awaiting = nil
    BL.Refresh()
    C_Timer.After(0.2, BL.Refresh)
end)
ns.Events:Register("PLAYER_REGEN_DISABLED", BL, function() if BL.Changed then BL.Changed() end end)
ns.Events:Register("PLAYER_REGEN_ENABLED", BL, function() if BL.Changed then BL.Changed() end end)
-- Edit Mode open or closed: Blizzard's own announcement (EventRegistry), not a look at its frame.
local listening = false
ns.Events:Register("PLAYER_LOGIN", BL, function()
    local reg = rawget(_G, "EventRegistry")
    if listening or type(reg) ~= "table" or type(reg.RegisterCallback) ~= "function" then return end
    listening = true
    reg:RegisterCallback("EditMode.Enter", function()
        editing = true
        if BL.Changed then BL.Changed() end
    end, BL)
    reg:RegisterCallback("EditMode.Exit", function()
        editing = false
        BL.Refresh()
    end, BL)
end)
