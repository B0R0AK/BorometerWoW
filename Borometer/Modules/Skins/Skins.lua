local _, ns = ...

-- Options panel for the skins: one switch per skin, grouped, plus the master switch (this module).
-- Skins hide Blizzard art and install hooks that cannot be undone, so every change is marked
-- "nach /reload" until the UI is reloaded. Open with /bm skins.
local M = ns:NewModule("Skins")
ns.SkinsPanel = M
local Theme = ns.Theme
local C = Theme.color
local Labels = ns.SkinLabels

local COLUMNS, COL_WIDTH, ROW, PAD = 3, 210, 18, 12
local panel, rows, master, hint

local function tex(parent, layer, color, alpha)
    local t = parent:CreateTexture(nil, layer)
    t:SetColorTexture(color[1], color[2], color[3], alpha or 1)
    return t
end

-- Small flat button in Ember style (no Blizzard template, nothing to strip).
local function button(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width, 20)
    Theme:Backdrop(b)
    local fs = Theme:Text(b, Theme.fontSize.normal, C.lite)
    fs:SetPoint("CENTER")
    fs:SetText(text)
    b:SetScript("OnEnter", function(self) local g = C.gold; self:SetBackdropBorderColor(g[1], g[2], g[3], 1) end)
    b:SetScript("OnLeave", function(self) local r = C.ridge; self:SetBackdropBorderColor(r[1], r[2], r[3], 1) end)
    b:SetScript("OnClick", onClick)
    return b
end

-- One switch: square box (amber when on), label, and a dim "nach /reload" when the saved
-- state differs from what is running.
local function toggle(parent, getState, setState, label)
    local t = CreateFrame("Button", nil, parent)
    t:SetSize(COL_WIDTH - 8, ROW)
    local box = tex(t, "ARTWORK", C.ridge)
    box:SetSize(12, 12)
    box:SetPoint("LEFT", 0, 0)
    local fill = tex(t, "OVERLAY", C.amber)
    fill:SetPoint("TOPLEFT", box, "TOPLEFT", 2, -2)
    fill:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -2, 2)
    local fs = Theme:Text(t, Theme.fontSize.normal, C.text)
    fs:SetPoint("LEFT", box, "RIGHT", 6, 0)
    fs:SetText(label)
    local note = Theme:Text(t, Theme.fontSize.small, C.dim)
    note:SetPoint("LEFT", fs, "RIGHT", 6, 0)
    function t:Refresh(pending)
        local on = getState()
        fill:SetShown(on)
        local c = on and C.text or C.dim
        fs:SetTextColor(c[1], c[2], c[3])
        note:SetText(pending and "nach /reload" or "")
    end
    t:SetScript("OnClick", function(self)
        setState(not getState())
        M:Refresh()
    end)
    t:SetScript("OnEnter", function() local g = C.gold; box:SetColorTexture(g[1], g[2], g[3], 1) end)
    t:SetScript("OnLeave", function() local r = C.ridge; box:SetColorTexture(r[1], r[2], r[3], 1) end)
    return t
end

-- Groups in the order of Labels.groups, skins sorted by label inside a group.
local function grouped()
    local byGroup = {}
    for _, skin in ipairs(ns.Skin:List()) do
        local label, group = Labels:Get(skin.name)
        byGroup[group] = byGroup[group] or {}
        table.insert(byGroup[group], { name = skin.name, label = label })
    end
    local out = {}
    for _, group in ipairs(Labels.groups) do
        local list = byGroup[group]
        if list then
            table.sort(list, function(a, b) return a.label < b.label end)
            out[#out + 1] = { title = group, skins = list }
        end
    end
    return out
end

local function build()
    panel = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
    Theme:Backdrop(panel, C.ridge)
    panel:SetPoint("CENTER")
    panel:Hide()

    local strip = tex(panel, "BACKGROUND", C.raise)
    strip:SetPoint("TOPLEFT", 1, -1)
    strip:SetPoint("TOPRIGHT", -1, -1)
    strip:SetHeight(26)
    local line = tex(panel, "BORDER", C.amber)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", strip, "BOTTOMLEFT")
    line:SetPoint("TOPRIGHT", strip, "BOTTOMRIGHT")
    local title = Theme:Text(panel, Theme.fontSize.large, C.gold)
    title:SetPoint("LEFT", strip, "LEFT", PAD, 0)
    title:SetText("Borometer  ·  Skins")
    local close = button(panel, "×", 20, function() panel:Hide() end)
    close:SetPoint("RIGHT", strip, "RIGHT", -4, 0)

    rows = {}
    local y = -26 - PAD
    master = toggle(panel, function() return ns.Config:IsModuleEnabled("Skins") end,
        function(v) ns.Config:Get("modules").Skins = v end, "Skins aktiv (alle)")
    master:SetPoint("TOPLEFT", PAD, y)

    local reload = button(panel, "Neu laden", 90, ReloadUI)
    reload:SetPoint("TOPRIGHT", -PAD, y + 1)
    local none = button(panel, "Alle aus", 80, function() M:SetAll(false) end)
    none:SetPoint("RIGHT", reload, "LEFT", -6, 0)
    local allOn = button(panel, "Alle an", 80, function() M:SetAll(true) end)
    allOn:SetPoint("RIGHT", none, "LEFT", -6, 0)

    -- Flow groups down COLUMNS columns of roughly equal height.
    local groups = grouped()
    local total = 0
    for _, g in ipairs(groups) do total = total + #g.skins + 2 end
    local perColumn = math.ceil(total / COLUMNS)
    local top = y - ROW - PAD
    local col, used, maxUsed = 0, 0, 0
    for _, g in ipairs(groups) do
        if used > 0 and used + #g.skins + 1 > perColumn and col < COLUMNS - 1 then
            col, used = col + 1, 0
        end
        local x = PAD + col * COL_WIDTH
        local head = Theme:Text(panel, Theme.fontSize.normal, C.gold)
        head:SetPoint("TOPLEFT", x, top - used * ROW)
        head:SetText(g.title)
        used = used + 1
        for _, s in ipairs(g.skins) do
            local name = s.name
            local row = toggle(panel, function() return ns.Skin:IsEnabled(name) end,
                function(v) ns.Skin:SetEnabled(name, v) end, s.label)
            row:SetPoint("TOPLEFT", x + 4, top - used * ROW)
            row.skin = name
            rows[#rows + 1] = row
            used = used + 1
        end
        used = used + 1
        maxUsed = math.max(maxUsed, used)
    end

    hint = Theme:Text(panel, Theme.fontSize.small, C.dim)
    hint:SetPoint("BOTTOMLEFT", PAD, PAD)
    hint:SetText("Skins lassen sich nicht im laufenden Spiel zurücknehmen: Änderungen wirken nach /reload.")
    panel:SetSize(PAD * 2 + COLUMNS * COL_WIDTH, -top + maxUsed * ROW + PAD + 16)
end

function M:Refresh()
    if not panel or not panel:IsShown() then return end
    local active = ns.Config:IsModuleEnabled("Skins")
    master:Refresh(active ~= self.startedActive)
    for _, row in ipairs(rows) do
        local on = ns.Skin:IsEnabled(row.skin)
        local running = ns.Skin:IsApplied(row.skin)
        -- Switched off but running, or switched on although its addon is loaded and it did not
        -- run. A skin whose owner addon has not loaded yet is neither: it follows the switch.
        local pending = (running and not on)
            or (on and not running and self.startedActive and self.loadedAtOpen[row.skin])
        row:Refresh(pending)
    end
end

function M:SetAll(state)
    for _, skin in ipairs(ns.Skin:List()) do ns.Skin:SetEnabled(skin.name, state) end
    self:Refresh()
end

function M:Toggle()
    if not panel then build() end
    if panel:IsShown() then panel:Hide() return end
    -- Which owner addons are loaded now: an enabled skin of a loaded addon that did not run
    -- was switched on after login and needs a reload.
    self.loadedAtOpen = {}
    for _, skin in ipairs(ns.Skin:List()) do
        self.loadedAtOpen[skin.name] = not skin.addon or C_AddOns.IsAddOnLoaded(skin.addon)
    end
    panel:Show()
    self:Refresh()
end

-- `/bm skin <name> on|off`
function M:Set(name, state)
    if not ns.Skin:SetEnabled(name, state) then
        ns.Debug.Print("Unbekannter Skin: " .. tostring(name) .. " (Liste: /bm skins list)")
        return
    end
    ns.Debug.Print(("Skin %s %s, wirkt nach /reload."):format(name, state and "an" or "aus"))
    self:Refresh()
end

function M:PrintList()
    for _, g in ipairs(grouped()) do
        local parts = {}
        for _, s in ipairs(g.skins) do
            local c = ns.Skin:IsEnabled(s.name) and "8cc169" or "e0644f"
            parts[#parts + 1] = ("|cff%s%s|r"):format(c, s.name)
        end
        ns.Debug.Print(g.title .. ": " .. table.concat(parts, ", "))
    end
end

function M:OnInitialize()
    -- Recorded once: the master switch's state for this session (skins ran or not).
    self.startedActive = ns.Config:IsModuleEnabled("Skins")
end

function M:OnDisable()
    ns.Debug.Print("Skins: Ausschalten wirkt nach /reload.")
end
