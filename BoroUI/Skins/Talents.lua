local _, ns = ...

-- Talent window of WoW Forever: the shell, head and foot of the talent tab, tree heads, tabs.
-- Nodes, arrows, gates and the points display carry state and are not restyled.
-- The talent tab gets no hook, script, field or anchor change; Retail's spec tab keeps its hooks.
-- Forever's three trees get cards and an overview on top of this skin (Skins/TalentBuild.lua).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local TL = {}
ns.TalentsSkin = TL
TL.DUAL_SPEC_FONT = "GameFontNormal"
-- The plate follows the text Blizzard sets 4 px low; the unchosen spec gets a quiet box.
TL.DUAL_SPEC_SHAPE = { top = 8, bottom = 0, side = 1, rest = true }
-- The rebuilt tab shows both specs as pills: the one on screen gets a gold ring and a gold word.
TL.DUAL_SPEC_PILL = { top = 8, bottom = 0, side = 1, rest = true, pill = true }
TL.CLASS_ALPHA = 0.3  -- the class picture behind the trees, quiet

local done = setmetatable({}, { __mode = "k" })
local TALENT_ART = { "Background", "BackgroundBorder", "DividerHorizontalLeft",
    "DividerHorizontalRight", "DividerVerticalLeft", "DividerVerticalRight" }

-- The head of one tree (pooled): name in Anton, the points spent in gold.
local function treeHead(h)
    if not isWidget(h) or done[h] then return end
    done[h] = true
    Skin.Font(h.Name, "section", C.text)
    Skin.Font(h.Text, "labelBold", C.gold)
    Skin.Tint(h.MainRing, C.dim, true)
    Skin.Tint(h.TextBackground, C.dim, true)
    if CS.IsTexture(h.Divider) then
        Skin.Tint(h.Divider, C.dim, true)
        h.Divider:SetAlpha(0.5)
    end
end

local function quietBox(b)
    if not CS.Free(b) or done[b] then return end
    done[b] = true
    Theme:Plate(b, { radius = Theme.radius.control, fill = C.well, ring = C.hair, inset = -2 })
end

local function talents(t)
    if not isWidget(t) then return end
    if not done[t] then
        done[t] = true
        for _, key in ipairs(TALENT_ART) do Skin.Hide(t[key]) end
        if CS.IsTexture(t.ClassBackground) then t.ClassBackground:SetAlpha(TL.CLASS_ALPHA) end
        Theme:Plate(t, { fill = C.pitch, ring = C.hair })
        local apply = t.ApplyButton
        if CS.Free(apply) then Parts.Button(apply, true) end  -- the one hot button of the talent bar
        local options = t.SearchOptionsDropdown
        if isWidget(options) then Skin.Tint(options.Arrow, C.dim, true) end
    end
    CS.Button(t.InspectCopyButton)
    quietBox(t.ResetButton)
    quietBox(t.UndoButton)
    Parts.EditBox(t.SearchBox)
    if isWidget(t.LoadSystem) then Parts.Dropdown(t.LoadSystem.Dropdown) end
    local spec = t.ActiveSpec
    if isWidget(spec) then
        Parts.Ink(spec.ActiveLabel, "labelBold", C.lite)
        CS.Button(spec.ActivateButton)
    end
    if isWidget(t.TabSystem) then
        PS.Tabs(t.TabSystem.tabs, TL.DUAL_SPEC_FONT, ns.TalentBuild.On(t) and TL.DUAL_SPEC_PILL or TL.DUAL_SPEC_SHAPE)
    end
    if type(t.treeHeaders) == "table" then
        for _, h in ipairs(t.treeHeaders) do treeHead(h) end
    end
end

function TL.Paint()
    local frame = rawget(_G, "PlayerSpellsFrame")
    if not isWidget(frame) then return end
    CS.Window(frame, "Talents")
    local size = frame.MaximizeMinimizeButton
    if isWidget(size) then
        Skin.SignButton(size.MaximizeButton, "max", 22)
        Skin.SignButton(size.MinimizeButton, "min", 22)
    end
    if isWidget(frame.TabSystem) then PS.Tabs(frame.TabSystem.tabs) end
    talents(frame.TalentsFrame)
    ns.TalentBuild.Paint(frame, frame.TalentsFrame)
    Parts.PaintInks()
end

-- The trait events tell that a point was set or taken back; all of them end in one paint a frame later.
local EVENTS = { "TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_LIST_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED",
    "PLAYER_TALENT_UPDATE", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "SELECTED_LOADOUT_CHANGED",
    "TRAIT_NODE_CHANGED", "TRAIT_TREE_CHANGED", "TRAIT_TREE_CURRENCY_INFO_UPDATED" }
TL.watch = PS.Watcher("Talents", function() TL.Paint() end, EVENTS)
function TL.IsOn() return TL.on == true end

-- Activate buttons of the specialization tab live in a pool that refills on every layout.
local function styleSpecButtons(spec)
    if not Skin.IsWidget(spec.SpecContentFramePool) then return end
    for content in spec.SpecContentFramePool:EnumerateActive() do
        Skin.Button(content.ActivateButton)
    end
end

local function styleSpec(spec)
    if not Skin.IsWidget(spec) then return end
    Skin.Hide(spec.Background)
    if type(spec.UpdateSpecContents) == "function" then
        hooksecurefunc(spec, "UpdateSpecContents", styleSpecButtons)
    end
    styleSpecButtons(spec)
end

ns.Skin:Register("Talents", "Blizzard_PlayerSpells", function()
    local frame = rawget(_G, "PlayerSpellsFrame")
    if not isWidget(frame) then return end
    TL.on = true
    TL.Paint()
    TL.watch.Attach(frame)
    -- The tab changes inside the open window: the talent tab reports its own show.
    CS.Probe(frame.TalentsFrame, TL.watch.Later)
    -- Retail's specialization tab: the generic walk, then its own parts. Forever has a stub there.
    local spec = frame.SpecFrame
    if isWidget(spec) and isWidget(spec.SpecContentFramePool) then
        Skin.Scan(spec)
        styleSpec(spec)
    end
end)
