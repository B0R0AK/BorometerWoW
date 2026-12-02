local _, ns = ...
local L = ns.L

-- A live sample for the page "Aktionsleisten" (redesign 02.12.2026): three buttons of BoroUI's own
-- (a filled one, an active one, an empty slot), styled by the same code as Blizzard's buttons
-- (Skins/ActionButton.lua, Skins/ActionText.lua). They are ordinary frames of BoroUI, built like
-- Blizzard's template (icon, HotKey, Count, Name), so every setting of the page shows at once,
-- also in combat and with the skin switched off. The pointer and a click show hover and pressed.
local PV = {}
ns.ActionBarsPreview = PV
local Theme = ns.Theme
local C = Theme.color

local SIZE, GAP = 44, 14
local SAMPLES = {
    { icon = "Interface\\Icons\\Spell_Nature_HealingTouch", key = { "c-1", "C1" }, count = "3", name = "Makro" },
    { icon = "Interface\\Icons\\Ability_Warrior_OffensiveStance", key = { "s-2", "S2" }, checked = true },
    { key = { "3", "3" } },
}

local function sample(parent, spec)
    local b = CreateFrame("CheckButton", nil, parent)
    b:SetSize(SIZE, SIZE)
    b.icon = b:CreateTexture(nil, "BACKGROUND")
    b.icon:SetAllPoints(b)
    if spec.icon then b.icon:SetTexture(spec.icon) else b.icon:Hide() end
    -- With a font object from the start: SetText on a font string without a font is an error in the
    -- client (the page stayed empty, tested 02.12.2026); Skins/ActionText.lua sets BoroUI's faces after.
    b.HotKey = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.Count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.Name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.Count:SetText(spec.count or "")
    b.Name:SetText(spec.name and L(spec.name) or "")
    b.spec = spec
    -- A sample does nothing: the check mark stays as it was built.
    b:SetScript("OnClick", function(self) self:SetChecked(spec.checked == true) end)
    b:SetChecked(spec.checked == true)
    return b
end

function PV.Build(parent, width)
    local pv = CreateFrame("Frame", nil, parent)
    pv:SetSize(width, SIZE + 30)
    Theme:Plate(pv, { radius = Theme.radius.nest, fill = C.well, ring = C.hair })
    pv.buttons = {}
    for i, spec in ipairs(SAMPLES) do
        local b = sample(pv, spec)
        b:SetPoint("LEFT", pv, "LEFT", 18 + (i - 1) * (SIZE + GAP), 0)
        pv.buttons[i] = b
    end
    local hint = Theme:Text(pv, nil, C.dimmer, "hint")
    hint:SetPoint("LEFT", pv.buttons[#SAMPLES], "RIGHT", 18, 0)
    hint:SetPoint("RIGHT", pv, "RIGHT", -14, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(L("Belegt, aktiv (goldener Rand) und leer. Zeiger und Klick zeigen Schimmer und Druck."))
    pv.hint = hint

    function pv:Refresh()
        local AS, AT = ns.ActionButtonSkin, ns.ActionTextSkin
        if not (AS and AT) then return end
        local short = ns.Config:Get("actionbars").shortKeys ~= false
        for _, b in ipairs(self.buttons) do
            AS.Style(b)
            AT.Apply(b)
            b.HotKey:SetText(b.spec.key[short and 2 or 1])
        end
    end
    pv:Refresh()
    return pv
end
