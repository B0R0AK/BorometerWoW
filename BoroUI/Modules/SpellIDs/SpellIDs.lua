local _, ns = ...
local L = ns.L

-- Spell and aura IDs (wish 01.12.2026: "Erkennung von Spell-ID und Aura-ID bei Buffs und
-- Debuffs"), for the filters of the timer bars, the colouring and the aura elements:
--   tooltips      a line "Aura-ID" / "Zauber-ID" / "Gegenstand-ID" under every aura, spell and
--                 item tooltip, through Blizzard's TooltipDataProcessor (post call per tooltip
--                 type; also BoroUI's and Blizzard's aura buttons, they use the same tooltips).
--                 A secret ID (auras of other units in combat) is left out.
--   /boro auras [unit]   lists the unit's buffs and debuffs with name, ID, duration and caster
--                 (player by default; out of combat, when the data is plain).
local M = {}
ns.SpellIDs = M
ns.Config:Register("spellids", { tooltips = true })

local plain = function(v) return v ~= nil and not ns.IsSecret(v) end
local function cfg() return ns.Config:Get("spellids") end

local LABELS = { UnitAura = "Aura-ID", Spell = "Zauber-ID", Item = "Gegenstand-ID", Macro = "Zauber-ID" }

-- One ID line per tooltip show (the data processor and the method hooks below can both fire);
-- cleared with the tooltip.
local shownID = setmetatable({}, { __mode = "k" })
local cleared = setmetatable({}, { __mode = "k" })
local function addID(tooltip, id, kind)
    if not (ns.Config.ready and cfg().tooltips) then return end
    if not tooltip or type(tooltip.AddLine) ~= "function" then return end
    if not plain(id) or type(id) ~= "number" then return end
    if not cleared[tooltip] and type(tooltip.HookScript) == "function" then
        cleared[tooltip] = true
        pcall(tooltip.HookScript, tooltip, "OnTooltipCleared", function(t) shownID[t] = nil end)
    end
    if shownID[tooltip] == id then return end
    shownID[tooltip] = id
    local c = ns.Theme.color.dim
    local text = ("%s: %d"):format(L(LABELS[kind]), id)
    local ok, err = pcall(function()
        tooltip:AddLine(text, c[1], c[2], c[3])
        if tooltip.Show and tooltip:IsShown() then tooltip:Show() end  -- resize to the new line
    end)
    local name = type(tooltip.GetName) == "function" and tooltip:GetName() or "?"
    M.last = { tip = name, kind = kind, id = id, line = ok, err = not ok and tostring(err) or nil }
    if not ok then M.ShowTag(tooltip, text) end
end

local tag
-- Fallback when a tooltip refuses new lines (the aura buttons' tooltip carries forbidden
-- aspects): a small tag of BoroUI's own just under the tooltip, hidden with it.
function M.ShowTag(tooltip, text)
    if not tag then
        tag = CreateFrame("Frame", nil, UIParent)
        tag:SetFrameStrata("TOOLTIP")
        tag:SetSize(120, 20)
        tag.plate = ns.Theme:Plate(tag, { radius = ns.Theme.radius.control, fill = ns.Theme.color.pitch, alpha = 0.92,
            ring = ns.Theme.color.hairStrong })
        tag.text = ns.Theme:Text(tag, nil, ns.Theme.color.dim, "hint")
        tag.text:SetPoint("LEFT", 8, 0)
        tag:Hide()
    end
    tag.text:SetText(text)
    tag:SetWidth((tag.text:GetStringWidth() or 100) + 16)
    tag:ClearAllPoints()
    local anchored = pcall(tag.SetPoint, tag, "TOPLEFT", tooltip, "BOTTOMLEFT", 0, -4)
    if not anchored then
        -- Its rectangle may be readable even when anchoring to it is not.
        local okR, l, b = pcall(function() return tooltip:GetLeft(), tooltip:GetBottom() end)
        if okR and plain(l) and plain(b) then
            local s = (tooltip.GetEffectiveScale and tooltip:GetEffectiveScale() or 1) / UIParent:GetEffectiveScale()
            tag:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * s, b * s - 2)
        else
            local x, y = GetCursorPosition()
            local sc = UIParent:GetEffectiveScale()
            tag:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / sc + 16, y / sc - 24)
        end
    end
    M.last.tag = anchored and "angehängt" or "frei"
    tag:Show()
    if not tag.watched then tag.watched = {} end
    if not tag.watched[tooltip] then
        -- Hide with the tooltip (or the button).
        tag.watched[tooltip] = true
        pcall(tooltip.HookScript, tooltip, "OnHide", function() tag:Hide() end)
    end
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

local function watch(button, nameFs)
    if not button or button.boroWatched then return end
    button.boroWatched = true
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
    -- the aura). Out of combat it shows the aura's tooltip in GameTooltip (with the ID line, see
    -- hookTooltip above); in combat it lets the mouse through, Blizzard's own tooltip shows.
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
        M.last = { tip = "Aura-Ebene", kind = filter == "HELPFUL" and "Buff" or "Debuff", id = a.spellId, line = true }
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        if plain(a.auraInstanceID) and GameTooltip.SetUnitAuraByAuraInstanceID then
            GameTooltip:SetUnitAuraByAuraInstanceID(unit, a.auraInstanceID, filter)
        else
            GameTooltip:SetText(name)
        end
        addID(GameTooltip, a.spellId, "UnitAura")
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
ns.Events:Register("PLAYER_REGEN_DISABLED", M.layers, function() setLayers(false) end)
ns.Events:Register("PLAYER_REGEN_ENABLED", M.layers, function() setLayers(true) end)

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
function M.WatchAuraButton(button, nameFs)
    if not button or button.boroWatched then return end
    M.queued = (M.queued or 0) + 1
    queue[#queue + 1] = { button, nameFs }
    if #queue == 1 then C_Timer.After(0, drain) end
end

-- /boro ids: what happened at the last tooltip (diagnosis in the game).
function M.ReportLast()
    local P = ns.Debug.Print
    P(("Haken: GameTooltip %s, AuraButtonTooltip %s, Datenprozessor %s"):format(
        GameTooltip and GameTooltip.boroIDs and "ja" or "nein", AuraButtonTooltip and AuraButtonTooltip.boroIDs and "ja" or
        (AuraButtonTooltip and "nein" or "fehlt"), M.installed and "ja" or "nein"))
    P(("Zuletzt aufgerufen: %s; Aura-Knöpfe übergeben %d, beobachtet %d%s"):format(tostring(M.seen or "nichts"),
        M.queued or 0, M.watched or 0, M.watchErr and (", Fehler: " .. M.watchErr) or ""))
    local l = M.last
    if not l then P("Noch kein Tooltip mit ID gesehen. Maus über einen Buff halten, dann /boro ids.") return end
    P(("Letzter Tooltip: %s, %s %s, Zeile %s%s%s"):format(tostring(l.tip), tostring(l.kind), tostring(l.id),
        l.line and "ja" or "nein", l.err and (" (" .. l.err .. ")") or "", l.tag and (", Marke " .. l.tag) or ""))
end

local function addLine(tooltip, data, kind)
    if type(data) ~= "table" then return end
    addID(tooltip, data.id, kind)
end

-- Tooltips that do not run through the data processor (the Classic family of the 12.x client,
-- which Forever uses: GameTooltip's native aura methods and the aura buttons' own
-- AuraButtonTooltip, tested 01.12.2026: no ID under BoroUI's buff bar). The aura is looked up
-- by its instance ID or index; a secret one is left out.
local function auraByInstance(unit, instance)
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
    if not get or not plain(unit) or not plain(instance) then return nil end
    local ok, a = pcall(get, unit, instance)
    return ok and type(a) == "table" and a or nil
end
local function auraByIndex(unit, index, filter)
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get or not plain(unit) or not plain(index) then return nil end
    local ok, a = pcall(get, unit, index, filter)
    return ok and type(a) == "table" and a or nil
end

local function hookTooltip(tip)
    if type(tip) ~= "table" or tip.boroIDs then return end
    tip.boroIDs = true
    local function on(method, fn)
        if type(tip[method]) == "function" then
            pcall(hooksecurefunc, tip, method, function(...) M.seen = method ns.Debug.Guard("SpellIDs", fn, ...) end)
        end
    end
    local function byInstance(self, unit, instance)
        local a = auraByInstance(unit, instance)
        if a then addID(self, a.spellId, "UnitAura") end
    end
    on("SetUnitAuraByAuraInstanceID", byInstance)
    on("SetUnitBuffByAuraInstanceID", byInstance)
    on("SetUnitDebuffByAuraInstanceID", byInstance)
    on("SetUnitAura", function(self, unit, index, filter)
        local a = auraByIndex(unit, index, filter)
        if a then addID(self, a.spellId, "UnitAura") end
    end)
    on("SetUnitBuff", function(self, unit, index, filter)
        local a = auraByIndex(unit, index, filter or "HELPFUL")
        if a then addID(self, a.spellId, "UnitAura") end
    end)
    on("SetUnitDebuff", function(self, unit, index, filter)
        local a = auraByIndex(unit, index, filter or "HARMFUL")
        if a then addID(self, a.spellId, "UnitAura") end
    end)
    on("SetSpellByID", function(self, id) addID(self, id, "Spell") end)
end
M.HookTooltip = hookTooltip  -- tests

function M.Install()
    hookTooltip(GameTooltip)
    hookTooltip(AuraButtonTooltip)
    local P, T = TooltipDataProcessor, Enum and Enum.TooltipDataType
    if M.installed or not (P and P.AddTooltipPostCall and T) then return end
    M.installed = true
    for kind in pairs(LABELS) do
        if T[kind] then
            P.AddTooltipPostCall(T[kind], function(tooltip, data) addLine(tooltip, data, kind) end)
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
-- AuraButtonTooltip comes with Blizzard_AuraContainer, which may load later.
ns.Events:Register("ADDON_LOADED", hookTooltip, function(_, _, name)
    if name == "Blizzard_AuraContainer" then hookTooltip(AuraButtonTooltip) end
end)
