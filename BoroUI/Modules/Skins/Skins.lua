local _, ns = ...
local L = ns.L

-- The skins as a module: its switch is the master switch of every skin. Which skins run is the
-- page "Fenster und Skins" (Options/WindowsPage.lua, areas "Blizzards Fenster" and "Andere
-- Addons"; since the redesign of 02.12.2026 there is no panel of its own). Skins hide Blizzard
-- art and install hooks that cannot be undone, so a change works after /reload.
-- /boro skins opens the list, /boro skin <name> on|off switches one.
local M = ns:NewModule("Skins")
ns.SkinsPanel = M
local Labels = ns.SkinLabels

-- Open groups of the old panel (kept in saved profiles; the page uses "settingsopen").
ns.Config:Register("skinspanel", { open = {} })

-- Groups in the order of Labels.groups, skins sorted by label inside a group.
function M.Grouped()
    local byGroup = {}
    for _, skin in ipairs(ns.Skin:List()) do
        local label, group, sentence, page = Labels:Get(skin.name)
        byGroup[group] = byGroup[group] or {}
        table.insert(byGroup[group], { name = skin.name, label = label, sentence = sentence, page = page,
            addon = skin.addon })
    end
    local out = {}
    for _, group in ipairs(Labels.groups) do
        local list = byGroup[group]
        if list then
            table.sort(list, function(a, b) return L(a.label) < L(b.label) end)
            out[#out + 1] = { title = group, skins = list }
        end
    end
    return out
end

-- A skin whose switch differs from what runs: switched off but running, or switched on although
-- its addon is loaded and it did not run (switched on after login). A skin whose owner addon has
-- not loaded yet is neither: it follows the switch when the addon loads.
function M.Pending(name)
    local on, running = ns.Skin:IsEnabled(name), ns.Skin:IsApplied(name)
    if running and not on then return true end
    if on and not running and M.startedActive then
        for _, s in ipairs(ns.Skin:List()) do
            if s.name == name then return not s.addon or C_AddOns.IsAddOnLoaded(s.addon) end
        end
    end
    return false
end

-- Anything to reload for: the master switch or one skin.
function M.AnyPending()
    if ns.Config:IsModuleEnabled("Skins") ~= M.startedActive then return true end
    for _, s in ipairs(ns.Skin:List()) do if M.Pending(s.name) then return true end end
    return false
end

-- The page follows a change made elsewhere (slash command).
function M:Refresh()
    local page = ns.Settings and ns.Settings.Page and ns.Settings.Page("windows")
    if page and page.Refresh then page:Refresh() end
end

-- All skins, or those of a list of names.
function M:SetAll(state, names)
    if names then
        for _, n in ipairs(names) do ns.Skin:SetEnabled(n, state) end
    else
        for _, skin in ipairs(ns.Skin:List()) do ns.Skin:SetEnabled(skin.name, state) end
    end
    self:Refresh()
end

function M:Toggle()
    ns.Settings:Toggle("skins")
end

-- `/bm skin <name> on|off`
function M:Set(name, state)
    if not ns.Skin:SetEnabled(name, state) then
        ns.Debug.Print(L("Unbekannter Skin: %s (Liste: /boro skins list)"):format(tostring(name)))
        return
    end
    ns.Debug.Print(L("Skin %s %s, wirkt nach /reload."):format(name, state and L("an") or L("aus")))
    self:Refresh()
end

function M:PrintList()
    for _, g in ipairs(M.Grouped()) do
        local parts = {}
        for _, s in ipairs(g.skins) do
            -- On in accent, off dimmed: no green/red as a verdict (review 30.11.2026).
            local function hex(t) return ("%02x%02x%02x"):format(t[1] * 255, t[2] * 255, t[3] * 255) end
            local c = ns.Skin:IsEnabled(s.name) and hex(ns.Theme.color.lite) or hex(ns.Theme.color.dim)
            parts[#parts + 1] = ("|cff%s%s|r"):format(c, s.name)
        end
        ns.Debug.Print(L(g.title) .. ": " .. table.concat(parts, ", "))
    end
end

function M:OnInitialize()
    -- Recorded once: the master switch's state for this session (skins ran or not).
    self.startedActive = ns.Config:IsModuleEnabled("Skins")
end

function M:OnDisable()
    ns.Debug.Print("Skins: Ausschalten wirkt nach /reload.")
end
