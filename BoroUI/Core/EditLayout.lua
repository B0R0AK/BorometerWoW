local _, ns = ...
local L = ns.L

-- Blizzard's own settings of one Edit Mode system (the rows of its dialog in Edit Mode) for a page
-- of BoroUI: read always, written only behind a switch. One building block for the damage meter
-- (Modules/DamageMeterSkin/BlizzLayout.lua) and the three swing timer bars (Skins/SwingLayout.lua).
--
-- HARD LIMIT (taint: "attempt to compare field 'specIconID' (a secret number value, while
-- execution tainted by 'BoroUI')"): nothing here touches the system's frame or
-- EditModeManagerFrame: no call, no field, no hook. The one way to write is the C API:
--   C_EditMode.GetLayouts()  a fresh table { layouts = saved layouts only, activeLayout }
--   change the value in the active layout's entry of the system (and systemIndex)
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
--   * A system entry is { system, systemIndex (nil for systems that exist once), settings = {
--     { setting, value } }, anchorInfo }. The meter is one system without systemIndex; the swing
--     timer is one system with three indices (Enum.EditModeSwingTimerSystemIndices).
--   * Stored values are raw values; the dialog shows converted ones (EditModeSettingDisplayInfo:
--     ConvertValueDiffFromMin = raw + min, ConvertValueDefault = raw * step + min, both clamped).
--     The conversion is rebuilt here, not called.
-- Only the game shows: whether SaveLayouts alone makes the client fire EDIT_MODE_LAYOUTS_UPDATED
-- (docs/RECHERCHE.md). Without it Blizzard's manager keeps its old copy until /reload.
local EL = {}
ns.EditLayout = EL

local ACCOUNT, MAX_PER_TYPE = 1, 5  -- fallbacks for the enum values
local WAIT, NUDGE = 0.3, 0.5        -- bundle writes; wait for Blizzard's event

local REASON = {
    off = "Gesperrt. Im Edit Mode ändern oder unter „Allgemein“ das Ändern einschalten.",
    none = "Blizzards Layouts sind nicht lesbar.",
    editmode = "Der Edit Mode ist offen: dort ändern.",
    combat = "Im Kampf gesperrt.",
    preset = "Vorlage von Blizzard, nicht änderbar. Lege unter „Allgemein“ ein eigenes Layout an.",
    missing = "Dieses Layout hat keinen Eintrag für das Damage Meter.",
}

local function enum(name) return type(Enum) == "table" and type(Enum[name]) == "table" and Enum[name] or nil end
local function plainNumber(v) return ns.IsPlain(v) and type(v) == "number" end
local function api() local a = rawget(_G, "C_EditMode") return type(a) == "table" and a or nil end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function fighting() return InCombatLockdown and InCombatLockdown() end

-- Blizzard's preset layouts: a copy from a plain Lua table of Blizzard's (CopyTable, nothing is
-- written there). Not a frame and not the manager.
local function presetLayout(index)
    local m = rawget(_G, "EditModePresetLayoutManager")
    if type(m) ~= "table" or type(m.GetCopyOfPresetLayouts) ~= "function" then return nil end
    local ok, list = pcall(m.GetCopyOfPresetLayouts, m)
    return ok and type(list) == "table" and type(list[index]) == "table" and list[index] or nil
end

local function findSetting(sys, id)
    for _, entry in ipairs(sys.settings) do
        if type(entry) == "table" and plainNumber(entry.setting) and entry.setting == id then return entry end
    end
end

-- spec:
--   system    { enum = name in Enum.EditModeSystem, id = its value there (fallback) }
--   index     nil, or { enum = name of the index enum, name = its field, id = fallback }
--   settingEnum, prefix (of the global strings with the labels)
--   settings  { key, enum, id, area, kind = "slider" | "choice" | "check", global, de,
--               min, max, step, conv = "diff" | "scale", unit; options = { { stored, suffix, German } } }
--   presetRaw raw values of Blizzard's presets, used only when the preset tables cannot be read
--   writeOn() the switch; reasons: texts that differ from the meter's; title: for the report
--   lazy      Blizzard's event only marks the values stale; they are read when the page asks
function EL.New(spec)
    local BL = { SETTINGS = spec.settings, saves = 0, events = 0 }
    local BY_KEY = {}
    for _, d in ipairs(BL.SETTINGS) do BY_KEY[d.key] = d end

    local function systemID()
        local e = enum("EditModeSystem")
        return e and plainNumber(e[spec.system.enum]) and e[spec.system.enum] or spec.system.id
    end
    local function systemIndex()
        local i = spec.index
        if not i then return nil end
        local e = enum(i.enum)
        return e and plainNumber(e[i.name]) and e[i.name] or i.id
    end
    local function settingID(d)
        local e = enum(spec.settingEnum)
        return e and plainNumber(e[d.enum]) and e[d.enum] or d.id
    end
    local function text(suffix, de)
        local g = rawget(_G, spec.prefix .. suffix)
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

    local function findSystem(layout)
        if type(layout) ~= "table" or type(layout.systems) ~= "table" then return nil end
        local id, index = systemID(), systemIndex()
        for _, sys in ipairs(layout.systems) do
            if type(sys) == "table" and plainNumber(sys.system) and sys.system == id and type(sys.settings) == "table"
                and (index == nil or (plainNumber(sys.systemIndex) and sys.systemIndex == index)) then
                return sys
            end
        end
    end

    -- Reads Blizzard's layouts afresh. Returns the state for the page and, for writing, the
    -- layout table, the active layout and the system's entry in it.
    local function read()
        local a = api()
        if not (a and type(a.GetLayouts) == "function") then return nil end
        local ok, info = pcall(a.GetLayouts)
        if not ok or type(info) ~= "table" or type(info.layouts) ~= "table" or not plainNumber(info.activeLayout) then
            return nil
        end
        local presets, index = ns.MoverLayouts.PresetCount(), info.activeLayout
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
                raw = spec.presetRaw[d.key]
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

    local function load()
        loaded = true
        state = read()
        -- A value still waiting for its write stays on the page.
        if state and pending then for key, v in pairs(pending) do state.values[key] = v end end
    end
    function BL.Refresh()
        load()
        if BL.Changed then BL.Changed() end
        return state
    end
    function BL.State()
        -- The first look reads without telling the page (the page asks while it is being drawn).
        if not loaded then load() end
        return state
    end
    function BL.Value(key)
        local st = BL.State()
        return st and st.values[key]
    end
    function BL.WriteOn() return spec.writeOn() == true end
    function BL.Editing() return editing end

    -- Why the rows are locked: "off" (switch), "none" (nothing to read), "editmode" (Blizzard
    -- holds its own unsaved state there), "combat", "preset" (Modern, Classic), "missing" (the
    -- layout has no entry of the system).
    function BL.Locked()
        if not BL.WriteOn() then return "off" end
        local st = BL.State()
        if not st then return "none" end
        if editing then return "editmode" end
        if fighting() then return "combat" end
        if st.preset then return "preset" end
        if not st.found then return "missing" end
        local a = api()
        if not (a and type(a.SaveLayouts) == "function") then return "none" end
        return nil
    end

    local function reasonText(reason) return L((spec.reasons and spec.reasons[reason]) or REASON[reason]) end
    function BL.ReasonText(reason) return reason and reasonText(reason) or L("Änderungen gehen in Blizzards Layout.") end
    function BL.StatusText()
        local st = BL.State()
        if not st then return reasonText("none") end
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
        if editing or fighting() then return end
        if not (a and type(a.SetActiveLayout) == "function") then return end
        BL.nudges = (BL.nudges or 0) + 1
        pcall(a.SetActiveLayout, index)
    end

    -- Writes what is pending: one SaveLayouts for all values changed since the last write. A lock
    -- that came up meanwhile (combat, Edit Mode, another layout that is a preset) drops the
    -- values; nothing is kept for later.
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
    -- put behind the last account layout, SaveLayouts, then C_EditMode.OnLayoutAdded(index,
    -- activate). Returns true or false and why.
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
        local max = type(consts) == "table" and plainNumber(consts.EditModeMaxLayoutsPerType)
            and consts.EditModeMaxLayoutsPerType or MAX_PER_TYPE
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

    -- What BoroUI reads (for reports, /boro meterlayout and /boro swinglayout).
    function BL.Report()
        local p = ns.Debug.Print
        local st = BL.Refresh()
        if not st then p(reasonText("none")) return end
        local reason = BL.Locked()
        p(L("%s: „%s“ (Index %d, %s), schreibbar: %s"):format(L(spec.title or "Meter-Layout"), st.name, st.index,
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

    local function changed() if BL.Changed then BL.Changed() end end
    -- Lazy: the next look of the page reads; nothing is read for a page nobody has open.
    local function again()
        if spec.lazy then
            loaded = false
            changed()
        else
            BL.Refresh()
        end
    end
    -- Blizzard's event: its manager has applied the layout. The page reads again now and a
    -- moment later (GetLayouts may still answer with the layout left, see Core/MoverLayouts.lua).
    ns.Events:Register("EDIT_MODE_LAYOUTS_UPDATED", BL, function()
        BL.events = BL.events + 1
        awaiting = nil
        again()
        C_Timer.After(0.2, again)
    end)
    ns.Events:Register("PLAYER_REGEN_DISABLED", BL, changed)
    ns.Events:Register("PLAYER_REGEN_ENABLED", BL, changed)
    -- Edit Mode open or closed: Blizzard's own announcement (EventRegistry), not a look at its frame.
    local listening = false
    ns.Events:Register("PLAYER_LOGIN", BL, function()
        local reg = rawget(_G, "EventRegistry")
        if listening or type(reg) ~= "table" or type(reg.RegisterCallback) ~= "function" then return end
        listening = true
        reg:RegisterCallback("EditMode.Enter", function()
            editing = true
            changed()
        end, BL)
        reg:RegisterCallback("EditMode.Exit", function()
            editing = false
            again()
        end, BL)
    end)
    return BL
end
