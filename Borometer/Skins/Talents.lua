local _, ns = ...

-- Talent window: the PlayerSpellsFrame shell (also hosts specialization and spellbook) and the
-- talent tab. Keys follow Blizzard_PlayerSpells/Camelot (Forever 1.60.1); every lookup is guarded.
-- Talent node buttons and the spec art stay Blizzard's: they carry state (spent, locked, glow)
-- that a flat restyle would hide.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local TALENT_ART = { "Background", "BackgroundBorder", "DividerHorizontalLeft",
    "DividerHorizontalRight", "DividerVerticalLeft", "DividerVerticalRight" }

local function styleTalents(talents)
    if not Skin.IsWidget(talents) then return end
    for _, key in ipairs(TALENT_ART) do Skin.Hide(talents[key]) end
    -- Spec art behind the tree, dimmed so nodes read clearly on warm black.
    for _, tex in ipairs(type(talents.specBackgrounds) == "table" and talents.specBackgrounds or {}) do tex:SetAlpha(0.3) end
    Theme:Plate(talents, { fill = C.pitch, ring = C.hair })
    Skin.Button(talents.ApplyButton, true)  -- the one hot button of the talent bar
    Skin.Button(talents.InspectCopyButton)
    if Skin.IsWidget(talents.TabSystem) then Skin.TabSystem(talents.TabSystem) end
    if Skin.IsWidget(talents.SearchBox) then Skin.EditBox(talents.SearchBox) end
end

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
    local frame = PlayerSpellsFrame
    if not frame then return end
    Skin.Panel(frame)
    if Skin.IsWidget(frame.TabSystem) then Skin.TabSystem(frame.TabSystem) end
    styleTalents(frame.TalentsFrame)
    styleSpec(frame.SpecFrame)
end)
