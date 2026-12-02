local _, ns = ...
local L = ns.L

-- Spell and aura IDs (wish 01.12.2026: "Erkennung von Spell-ID und Aura-ID bei Buffs und
-- Debuffs"), for the filters of the timer bars, the colouring and the aura elements:
--   tooltips      a line "Aura-ID" / "Zauber-ID" / "Gegenstand-ID" under every aura, spell and
--                 item tooltip, through Blizzard's TooltipDataProcessor (post call per tooltip
--                 type). A secret ID (auras of other units in combat) is left out.
--   aura buttons  their tooltip is forbidden; a layer of BoroUI's own shows the aura in
--                 GameTooltip instead (see below).
--   /boro auras [unit]   lists the unit's buffs and debuffs with name, ID, duration and caster
--                 (player by default; out of combat, when the data is plain).
--
-- The limits of Skins/Tooltips.lua hold here too (02.12.2026): a tooltip is asked IsForbidden()
-- first (TooltipSkin.Usable), no field in Blizzard's tables, no HookScript, no hook on a method of
-- a single tooltip; and nothing is registered or built while the switch "IDs in Tooltips zeigen"
-- is off. The former hooks on seven methods of GameTooltip and AuraButtonTooltip are gone:
--   * SetUnitAura, SetUnitBuff, SetUnitDebuff, the three ...ByAuraInstanceID and SetSpellByID
--     are accessors of TooltipDataHandlerMixin in Forever (1.60.1) and Retail alike
--     (TooltipDataHandler.lua, AddTooltipDataAccessorDelegate): each runs ProcessInfo and so the
--     post calls. GameTooltip has the mixin through GameTooltipTemplate in both clients; a hook
--     on top only doubled the line (hence the old "once per show" state and OnTooltipCleared).
--   * AuraButtonTooltip is forbidden and hidden from the global environment (ScopedModifier in
--     Blizzard_AuraButtonTooltip.xml, both families): addon code never sees it, the hooks never
--     landed. That, not a native path, is why no ID showed under the buff bar on 01.12.2026.
--   * Blizzard hands GameTooltip.SetSpellByID around as a function value
--     (ActionBarEditFrame.lua); a hooked method would hand out BoroUI's wrapper.
local M = {}
ns.SpellIDs = M
ns.Config:Register("spellids", { tooltips = true })

local plain = ns.IsPlain
local function cfg() return ns.Config:Get("spellids") end
local function enabled() return ns.Config.ready and cfg().tooltips and true or false end
local function usable(tooltip)
    local T = ns.TooltipSkin
    return T and T.Usable(tooltip) or false
end

local LABELS = { UnitAura = "Aura-ID", Spell = "Zauber-ID", Item = "Gegenstand-ID", Macro = "Zauber-ID" }

-- One line under the tooltip's lines. Blizzard shows (and so sizes) the tooltip after its post
-- calls; the aura layer below shows it itself.
M.lines = 0
local function addID(tooltip, id, kind, source)
    if not enabled() or not usable(tooltip) then return end
    if not plain(id) or type(id) ~= "number" then return end
    local c = ns.Theme.color.dim
    local ok, err = pcall(tooltip.AddLine, tooltip, ("%s: %d"):format(L(LABELS[kind]), id), c[1], c[2], c[3])
    if ok then M.lines = M.lines + 1 end
    M.last = { tip = source or (tooltip == GameTooltip and "GameTooltip" or "Tooltip"), kind = kind, id = id, line = ok,
        err = not ok and tostring(err) or nil }
end

-- Aura buttons of Blizzard's aura containers (BoroUI's buff bars, group auras, aura elements):
-- their tooltip (AuraButtonTooltip) is forbidden and hidden from addons (tested 01.12.2026), so
-- the ID comes from the button instead. Blizzard writes the aura's name into a spell name string
-- of the button (SetSpellName; an invisible one where the look has none); on hover, out of
-- combat, the name finds the aura on the container's unit and its ID shows as the tag beside the
-- tooltip. A secret name (in combat) shows nothing.
local function unitOf(button)
    local ok, u = pcall(function()
        local c = button:GetParent()
        return c and c.GetUnit and c:GetUnit()
    end)
    return ok and plain(u) and u or "player"
end

local function lookup(unit, name)
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    if not get then return nil end
    for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
        local ok, a = pcall(get, unit, name, filter)
        if ok and type(a) == "table" and plain(a.spellId) then return a, filter end
    end
end

-- Buttons handed over (button -> its name string or false) and the ones that carry a layer; weak,
-- nothing is written into Blizzard's buttons.
local known = setmetatable({}, { __mode = "k" })
local watched = setmetatable({}, { __mode = "k" })
local function watch(button, nameFs)
    if not button or watched[button] then return end
    watched[button] = true
    local fs = nameFs
    if not fs then
        local okC, made = pcall(button.CreateFontString, button, nil, "OVERLAY")
        if not okC then M.watchErr = "CreateFontString: " .. tostring(made) return end
        fs = made
        fs:SetFont(ns.Theme.body, 10, "")
        fs:SetPoint("CENTER")
        fs:SetAlpha(0)
        if type(button.SetSpellName) ~= "function" then M.watchErr = "SetSpellName fehlt" return end
        local okS, errS = pcall(button.SetSpellName, button, fs)
        if not okS then M.watchErr = "SetSpellName: " .. tostring(errS) return end
    end
    -- Blizzard forbids hooking these buttons (tested 01.12.2026: "cannot replace a forbidden
    -- script handler", plus a taint notice). Instead a transparent layer of BoroUI's own lies over
    -- the button: mouse motion only, clicks pass through to the button (right click still cancels
    -- the aura). Out of combat it shows the aura's tooltip in GameTooltip with the ID line; in
    -- combat, or with the switch off, it lets the mouse through and Blizzard's own tooltip shows.
    local okL, layer = pcall(CreateFrame, "Frame", nil, button)
    if not okL or not layer then M.watchErr = "Ebene: " .. tostring(layer) return end
    layer:SetAllPoints(button)
    layer:SetFrameLevel(button:GetFrameLevel() + 5)
    if layer.SetMouseClickEnabled then layer:SetMouseClickEnabled(false) end
    if layer.SetMouseMotionEnabled then layer:SetMouseMotionEnabled(enabled() and not InCombatLockdown()) end
    layer:SetScript("OnEnter", function(self)
        if not enabled() or InCombatLockdown() or not usable(GameTooltip) then return end
        local okT, name = pcall(fs.GetText, fs)
        if not okT or not plain(name) or type(name) ~= "string" or name == "" then return end
        local unit = unitOf(button)
        local a, filter = lookup(unit, name)
        if not a then return end
        M.last = { tip = "Aura-Ebene", kind = "UnitAura", id = a.spellId, line = false }
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        local before = M.lines
        if plain(a.auraInstanceID) and GameTooltip.SetUnitAuraByAuraInstanceID then
            GameTooltip:SetUnitAuraByAuraInstanceID(unit, a.auraInstanceID, filter)
        else
            GameTooltip:SetText(name)
        end
        -- The data processor has added the line already where the aura method runs through it.
        if M.lines == before then addID(GameTooltip, a.spellId, "UnitAura", "Aura-Ebene") end
        GameTooltip:Show()
    end)
    layer:SetScript("OnLeave", function() GameTooltip:Hide() end)
    M.layers[#M.layers + 1] = layer
    M.watched = (M.watched or 0) + 1
end

-- The layers let the mouse through in combat and with the switch off (Blizzard's tooltip then)
-- and take it otherwise.
M.layers = {}
local function setLayers(on)
    for _, l in ipairs(M.layers) do
        if l.SetMouseMotionEnabled then pcall(l.SetMouseMotionEnabled, l, on) end
    end
end
ns.Events:Register("PLAYER_REGEN_DISABLED", M.layers, function() setLayers(false) end)
ns.Events:Register("PLAYER_REGEN_ENABLED", M.layers, function() setLayers(enabled()) end)

-- Buttons are handed over while Blizzard builds them (initializeFrame); the work runs a moment
-- later, outside Blizzard's build, out of combat (the buttons deny tainted access while auras are
-- secret).
local queue = {}
local function drain()
    if InCombatLockdown() then C_Timer.After(1, drain) return end
    local list = queue
    queue = {}
    for _, q in ipairs(list) do ns.Debug.Guard("SpellIDs", watch, q[1], q[2]) end
end
local function queued(button)
    for _, q in ipairs(queue) do if q[1] == button then return true end end
    return false
end
local function enqueue(button, nameFs)
    M.queued = (M.queued or 0) + 1
    queue[#queue + 1] = { button, nameFs }
    if #queue == 1 then C_Timer.After(0, drain) end
end
-- With the switch off the button is only remembered: no layer, no name string on it.
function M.WatchAuraButton(button, nameFs)
    if not button or known[button] ~= nil then return end
    known[button] = nameFs or false
    if enabled() then enqueue(button, nameFs) end
end

-- /boro ids: what happened at the last tooltip (diagnosis in the game).
function M.ReportLast()
    local P = ns.Debug.Print
    P(("Schalter %s, Datenprozessor %s, Zeilen bisher %d"):format(enabled() and "an" or "aus",
        M.installed and "angemeldet" or "nicht angemeldet", M.lines))
    P(("Aura-Knöpfe übergeben %d, beobachtet %d%s"):format(M.queued or 0, M.watched or 0,
        M.watchErr and (", Fehler: " .. M.watchErr) or ""))
    local l = M.last
    if not l then P("Noch kein Tooltip mit ID gesehen. Maus über einen Buff halten, dann /boro ids.") return end
    P(("Letzter Tooltip: %s, %s %s, Zeile %s%s"):format(tostring(l.tip), tostring(l.kind), tostring(l.id),
        l.line and "ja" or "nein", l.err and (" (" .. l.err .. ")") or ""))
end

-- Post call of the data processor. The data table of an aura can be locked in combat: a failed
-- read means no line, silently (the callback runs for every such tooltip).
local function readID(data) return data.id end
local function addLine(tooltip, data, kind)
    if type(data) ~= "table" then return end
    local ok, id = pcall(readID, data)
    if ok then addID(tooltip, id, kind) end
end
M._addLine = addLine  -- tests

-- Everything that follows the switch, at login and from the options page. The post calls are
-- registered the first time the switch is on (they cannot be taken back, and with them Blizzard
-- routes every data tooltip through its callback delegate once more); afterwards the switch
-- silences them. The same goes for the layers over the aura buttons.
function M.Apply()
    local on = enabled()
    if on and not M.installed then
        local P, T = rawget(_G, "TooltipDataProcessor"), Enum and Enum.TooltipDataType
        if P and P.AddTooltipPostCall and T then
            M.installed = true
            for kind in pairs(LABELS) do
                if T[kind] then
                    P.AddTooltipPostCall(T[kind], function(tooltip, data) addLine(tooltip, data, kind) end)
                end
            end
        end
    end
    if on then
        for button, nameFs in pairs(known) do
            if not watched[button] and not queued(button) then enqueue(button, nameFs or nil) end
        end
    end
    setLayers(on and not InCombatLockdown())
end

-- /boro auras [unit]: what lies on the unit, with IDs (to copy into filters).
function M.Report(unit)
    local P = ns.Debug.Print
    unit = (unit and unit ~= "") and unit or "player"
    if InCombatLockdown() then P(L("Im Kampf sind Auren geheim; nach dem Kampf noch einmal.")) return end
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get then P(L("Dieser Client liefert keine Auren.")) return end
    local any = false
    for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
        for i = 1, 40 do
            local a = get(unit, i, filter)
            if not a then break end
            if plain(a.spellId) and plain(a.name) then
                any = true
                local dur = plain(a.duration) and a.duration > 0 and ("%d s"):format(a.duration) or L("ohne Dauer")
                local mine = plain(a.isFromPlayerOrPlayerPet) and a.isFromPlayerOrPlayerPet and L(", von dir") or ""
                P(("%s %s (%d), %s%s"):format(filter == "HELPFUL" and L("Buff") or L("Debuff"), a.name, a.spellId, dur, mine))
            end
        end
    end
    if not any then P(L("Keine lesbaren Auren auf %s."):format(unit)) end
end

ns.Events:Register("PLAYER_LOGIN", M, function() M.Apply() end)
