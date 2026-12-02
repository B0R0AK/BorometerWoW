local _, ns = ...

-- Talent window of WoW Forever: the PlayerSpellsFrame shell (also hosts specialization and
-- spellbook) and the talent tab in its Camelot form (Blizzard_PlayerSpells/Camelot/ClassTalents:
-- several trees with a head each, points from one pool, the dual spec switch as a TabSystem).
-- Restyled: the window (card, title band, close), the head and foot of the talent tab (search,
-- loadout dropdown, Reset, Undo, Apply as the one hot button), the heads of the trees, the bottom
-- tabs and the dual spec switch. Not restyled: talent nodes, arrows, gates and the points display
-- (they carry state: spent, locked, glow; the points display is a layout frame).
-- Applying talents and switching the spec run through Blizzard's own buttons; the talent tab
-- gets, like the character window, no hook, no script and no field (see Skins/Panels.lua), and
-- no anchor of it is changed: its layout hangs on Background, BackgroundBorder and
-- ClassBackground, which only turn invisible or quiet.
--   * Blizzard sets the spec art again on every spec change (UpdateSpecBackground: SetAtlas);
--     alpha survives that, so ClassBackground is dimmed once. The two overlay copies of it are
--     animation layers (additive, alpha 0 at rest) and stay Blizzard's (before 02.12.2026 they
--     were lit to 0.3 too).
--   * The dual spec tabs carry inline art at the end of their text (a check mark on the active
--     spec, a lock on a locked one; ClassTalentsFrameTabMixin:GetTabText) and are sized for
--     Blizzard's font. They keep its face and size, only the ink is BoroUI's (before 02.12.2026
--     they were treated like ordinary tabs: another face, the text grown or cut).
-- Kept with its hooks, unchanged: Retail's specialization tab (a pool of Activate buttons); WoW
-- Forever only has an empty stub there, which is not touched. The spellbook: Skins/SpellBook.lua.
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
-- Blizzard sets the text of these tabs 4 px under the middle (ClassTalentsFrameTabMixin:
-- GetTextYOffset): the plate goes down with it, and the spec that is not chosen gets a quiet box.
TL.DUAL_SPEC_SHAPE = { top = 8, bottom = 0, side = 1, rest = true }

local done = setmetatable({}, { __mode = "k" })
local TALENT_ART = { "Background", "BackgroundBorder", "DividerHorizontalLeft",
    "DividerHorizontalRight", "DividerVerticalLeft", "DividerVerticalRight" }

-- The head of one tree (ClassTalentTreeHeaderTemplate, from a pool): name in Anton, the points
-- spent in gold (a number), ring, box and divider in smoke.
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
        if CS.IsTexture(t.ClassBackground) then t.ClassBackground:SetAlpha(0.3) end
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
    if isWidget(t.TabSystem) then PS.Tabs(t.TabSystem.tabs, TL.DUAL_SPEC_FONT, TL.DUAL_SPEC_SHAPE) end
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
        CS.Glyph(size.MaximizeButton)
        CS.Glyph(size.MinimizeButton)
    end
    if isWidget(frame.TabSystem) then PS.Tabs(frame.TabSystem.tabs) end
    talents(frame.TalentsFrame)
    Parts.PaintInks()
end

local EVENTS = { "TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_LIST_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED",
    "PLAYER_TALENT_UPDATE", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "SELECTED_LOADOUT_CHANGED" }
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
    -- Retail's specialization tab as before: the generic walk for its controls (with its hooks),
    -- then its own parts. WoW Forever has a stub there (Camelot/ClassSpecializations: an empty
    -- layout frame, never shown): nothing is hooked. The talent tab is left out of the walk; the
    -- spellbook is Skins/SpellBook.lua.
    local spec = frame.SpecFrame
    if isWidget(spec) and isWidget(spec.SpecContentFramePool) then
        Skin.Scan(spec)
        styleSpec(spec)
    end
end)
