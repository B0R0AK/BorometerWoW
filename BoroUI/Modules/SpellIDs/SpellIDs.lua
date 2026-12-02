local _, ns = ...
local L = ns.L

-- Spell and aura IDs (wish 01.12.2026: "Erkennung von Spell-ID und Aura-ID bei Buffs und
-- Debuffs"), for the filters of the timer bars, the colouring and the aura elements:
--   tooltips      a line "Aura-ID" / "Zauber-ID" / "Gegenstand-ID" / "NPC-ID" under every aura,
--                 spell, item and NPC tooltip, through Blizzard's TooltipDataProcessor (post call
--                 per tooltip type). A secret ID (auras of other units in combat, the GUID of a
--                 unit in an instance) is left out. Aura buttons of the aura containers have a
--                 forbidden tooltip of their own; they get a mouse layer (see below).
--   /boro auras [unit]   lists the unit's buffs and debuffs with name, ID, duration and caster
--                 (player by default; out of combat, when the data is plain).
local M = {}
ns.SpellIDs = M
ns.Config:Register("spellids", { tooltips = true })

local plain = ns.IsPlain
local function cfg() return ns.Config:Get("spellids") end

local LABELS = { UnitAura = "Aura-ID", Spell = "Zauber-ID", Item = "Gegenstand-ID", Macro = "Zauber-ID", Unit = "NPC-ID" }

-- A tooltip BoroUI may add a line to: not forbidden, and never the aura buttons', the nameplates'
-- or the private auras' tooltip (Skins/Tooltips.lua keeps that list).
local function usable(tooltip)
    local ask = ns.TooltipSkin and ns.TooltipSkin.Usable
    if ask then return ask(tooltip) end
    return type(tooltip) == "table" and not tooltip:IsForbidden()
end

local function addID(tooltip, id, kind)
    if not (ns.Config.ready and cfg().tooltips) then return end
    if not plain(id) or type(id) ~= "number" then return end
    if not usable(tooltip) or type(tooltip.AddLine) ~= "function" then return end
    local c = ns.Theme.color.dim
    -- Blizzard shows the tooltip after the post calls (TooltipDataHandler.lua, InternalProcessInfo),
    -- which sizes it to the new line.
    tooltip:AddLine(("%s: %d"):format(L(LABELS[kind]), id), c[1], c[2], c[3])
    M.last = { kind = kind, id = id }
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

-- Buttons that have their layer (weak: the buttons are Blizzard's, nothing is written into them).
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
    -- the aura). Out of combat it shows the aura's tooltip in GameTooltip (SetUnitAuraByAuraInstanceID
    -- runs through the data processor, which adds the ID line); in combat it lets the mouse
    -- through, Blizzard's own tooltip shows. The layer is BoroUI's own frame: it never touches the
    -- forbidden AuraButtonTooltip, and of the button it only uses GetParent and GetFrameLevel.
    local okL, layer = pcall(CreateFrame, "Frame", nil, button)
    if not okL or not layer then M.watchErr = "Ebene: " .. tostring(layer) return end
    layer:SetAllPoints(button)
    layer:SetFrameLevel(button:GetFrameLevel() + 5)
    if layer.SetMouseClickEnabled then layer:SetMouseClickEnabled(false) end
    if layer.SetMouseMotionEnabled then layer:SetMouseMotionEnabled(not InCombatLockdown()) end
    layer:SetScript("OnEnter", function(self)
        if not (ns.Config.ready and cfg().tooltips) or InCombatLockdown() then return end
        local okT, name = pcall(fs.GetText, fs)
        if not okT or not plain(name) or type(name) ~= "string" or name == "" then return end
        local unit = unitOf(button)
        local a, filter = lookup(unit, name)
        if not a then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        if plain(a.auraInstanceID) and GameTooltip.SetUnitAuraByAuraInstanceID then
            GameTooltip:SetUnitAuraByAuraInstanceID(unit, a.auraInstanceID, filter)
        else
            -- No data tooltip, so no post call: the line is added here.
            GameTooltip:SetText(name)
            addID(GameTooltip, a.spellId, "UnitAura")
        end
        M.last = { kind = filter == "HELPFUL" and "Buff" or "Debuff", id = a.spellId, layer = true }
        GameTooltip:Show()
    end)
    layer:SetScript("OnLeave", function() GameTooltip:Hide() end)
    M.layers[#M.layers + 1] = layer
    M.watched = (M.watched or 0) + 1
end

-- The layers let the mouse through in combat (Blizzard's tooltip then) and take it after.
M.layers = {}
local function setLayers(on)
    for _, l in ipairs(M.layers) do
        if l.SetMouseMotionEnabled then pcall(l.SetMouseMotionEnabled, l, on) end
    end
end
-- Buttons are handed over while Blizzard builds them (initializeFrame); the work runs a moment
-- later, outside Blizzard's build, out of combat (the buttons deny tainted access while auras are
-- secret). In combat the queue waits for PLAYER_REGEN_ENABLED: no timer runs meanwhile.
local queue, timer = {}, false
local function drain()
    timer = false
    if InCombatLockdown() then return end
    local list = queue
    queue = {}
    for _, q in ipairs(list) do ns.Debug.Guard("SpellIDs", watch, q[1], q[2]) end
end
function M.WatchAuraButton(button, nameFs)
    if not button or watched[button] then return end
    M.queued = (M.queued or 0) + 1
    queue[#queue + 1] = { button, nameFs }
    if not timer and not InCombatLockdown() then
        timer = true
        C_Timer.After(0, drain)
    end
end
ns.Events:Register("PLAYER_REGEN_DISABLED", M.layers, function() setLayers(false) end)
ns.Events:Register("PLAYER_REGEN_ENABLED", M.layers, function()
    setLayers(true)
    if #queue > 0 then drain() end
end)

-- /boro ids: what happened at the last tooltip (diagnosis in the game).
function M.ReportLast()
    local P = ns.Debug.Print
    P(("Datenprozessor %s; Aura-Knöpfe übergeben %d, beobachtet %d%s"):format(M.installed and "ja" or "nein",
        M.queued or 0, M.watched or 0, M.watchErr and (", Fehler: " .. M.watchErr) or ""))
    -- Handlers of the tooltip contents fail silently; the last failure shows here.
    local err = M.lastError or (ns.Tips and ns.Tips.lastError)
    if err then P("Letzter stiller Fehler an einem Tooltip: " .. tostring(err)) end
    local l = M.last
    if not l then P("Noch kein Tooltip mit ID gesehen. Maus über einen Buff halten, dann /boro ids.") return end
    P(("Letzte ID: %s %s%s"):format(tostring(l.kind), tostring(l.id), l.layer and " (Aura-Ebene)" or ""))
end

-- The NPC's ID from a plain GUID ("Creature-0-<server>-<instance>-<zone>-<npc>-<spawn>"); players
-- and a secret GUID give nothing.
local NPC_KINDS = { Creature = true, Vehicle = true, Pet = true }
local function npcID(guid)
    if not plain(guid) or type(guid) ~= "string" then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
    return NPC_KINDS[kind] and tonumber(id) or nil
end
M._npcID = npcID  -- tests

-- Every tooltip with an ID runs through Blizzard's data processor in this client: the tooltip
-- accessors (SetUnitAura, SetUnitBuff, SetUnitDebuff, the three ...ByAuraInstanceID, SetSpellByID,
-- SetItemByID, SetAction, SetUnit ...) are generated in TooltipDataHandler.lua, which Forever
-- loads like Retail (Forever is the Mainline family; an earlier comment here called it Classic).
-- So no method of a tooltip is hooked, no script, and nothing is written into a tooltip's table
-- (until 02.12.2026 seven method hooks, HookScript and a field "boroIDs"). The post call runs in
-- securecallfunction; a failure stays silent.
local function addLine(tooltip, data, kind)
    if type(data) ~= "table" then return end
    local id = data.id
    if kind == "Unit" then id = npcID(data.guid) end
    addID(tooltip, id, kind)
end
local function onData(tooltip, data, kind)
    local ok, err = pcall(addLine, tooltip, data, kind)
    if not ok then M.lastError = tostring(err) end
end

function M.Install()
    local P, T = TooltipDataProcessor, Enum and Enum.TooltipDataType
    if M.installed or not (P and P.AddTooltipPostCall and T) then return end
    M.installed = true
    for kind in pairs(LABELS) do
        if T[kind] then
            P.AddTooltipPostCall(T[kind], function(tooltip, data) onData(tooltip, data, kind) end)
        end
    end
end
M._addLine = addLine  -- tests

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

ns.Events:Register("PLAYER_LOGIN", M, function() M.Install() end)
