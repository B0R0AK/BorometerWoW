local _, ns = ...

-- Blizzard's settings panel in detail (wish 30.11.2026, screenshots): the window goes through
-- Skin.Window (Skins/Windows.lua); this adds what the generic skin does not reach, read from
-- Forever's Blizzard_Settings_Shared:
--   category list   the gold "Options_List_Active" bar and the hover atlas become the gold tint
--                   and the pick wash; the chosen category in accent ink, top categories in text
--                   ink (Blizzard: gold); the section heads lose their painted strip.
--   tabs            "Game" / "AddOns" (MinimalTabTemplate) as Borometer buttons.
--   inner frame     the brown "Options_InnerFrame" border off.
--   option rows     dropdowns and the arrow steppers beside them quiet (Skins/Lists.lua calls
--                   Skin.SettingsRowControls for every row it fills).
-- Blizzard sets the atlases again on every state change; post-hooks on the mixins (the frames are
-- created later and copy the hooked functions) put the look back.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local function wash(tex, color)
    tex:SetTexture(Theme.bar)
    tex:SetVertexColor(color[1], color[2], color[3], 1)
    tex:SetAlpha(color[4] or 0.18)
end

local function categoryState(self, selected)
    local t = self.Texture
    if isWidget(t) and t:IsShown() then
        wash(t, selected and C.tint or C.pickWash)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
        t:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, 0)
    end
    local label = self.Label
    if isWidget(label) then
        local c = selected and C.lite or C.text
        label:SetTextColor(c[1], c[2], c[3])
    end
end

local function categoryHeader(self)
    if isWidget(self.Background) then self.Background:SetAlpha(0) end
    if isWidget(self.Label) then Skin.Font(self.Label, "headline", C.text) end
end

-- Steppers and dropdowns inside a settings row (called per fill by Skins/Lists.lua).
local rowKids = {}
function Skin.SettingsRowControls(frame, depth)
    depth = depth or 0
    if depth > 5 or not isWidget(frame) then return end
    -- The children once into a reused list per depth (select(i, GetChildren()) in the loop asked
    -- for the whole list once per child; performance review 03.12.2026).
    local kids = rowKids[depth]
    if not kids then
        kids = {}
        rowKids[depth] = kids
    end
    local count = Skin.Collect(kids, frame:GetChildren())
    for i = 1, count do
        local child = kids[i]
        if isWidget(child) then
            -- DropdownButton is an intrinsic and reports itself as a Button (tested 01.12.2026).
            if child:IsObjectType("DropdownButton") or type(child.SetupMenu) == "function" then
                Skin.Dropdown(child)
            end
            -- Check boxes and plain buttons ("Reset tutorials") of a row (tested 01.12.2026: they
            -- kept Blizzard's look).
            if child:IsObjectType("CheckButton") and Skin.CheckButton then
                Skin.CheckButton(child)
            elseif child:IsObjectType("Button") and type(child.SetupMenu) ~= "function"
                and (isWidget(child.Left) or isWidget(child.Middle)) and isWidget(child.Right) then
                Skin.Button(child)
            end
            -- Stepper arrows beside a dropdown: quiet glyphs, bright under the pointer.
            if isWidget(child.IncrementButton) or isWidget(child.DecrementButton) then
                Skin.Steppers(child.DecrementButton, child.IncrementButton)
            end
            Skin.SettingsRowControls(child, depth + 1)
        end
    end
end

Skin:Register("SettingsDetails", "Blizzard_Settings_Shared", function()
    -- The settings' own tooltip (blue backdrop): a Borometer card like GameTooltip.
    if isWidget(SettingsTooltip) and Skin.StyleTooltip then Skin.StyleTooltip(SettingsTooltip) end
    local panel = SettingsPanel
    if not isWidget(panel) then return end
    for _, r in ipairs({ panel:GetRegions() }) do
        if isWidget(r) and r:IsObjectType("Texture") and type(r.GetAtlas) == "function" and r:GetAtlas() == "Options_InnerFrame" then
            r:SetAlpha(0)
        end
    end
    for _, key in ipairs({ "GameTab", "AddOnsTab" }) do
        if isWidget(panel[key]) then Skin.Button(panel[key]) end
    end
    if type(SettingsCategoryListButtonMixin) == "table" and type(SettingsCategoryListButtonMixin.UpdateStateInternal) == "function" then
        hooksecurefunc(SettingsCategoryListButtonMixin, "UpdateStateInternal", function(self, selected)
            ns.Debug.Guard("Skin:SettingsDetails", categoryState, self, selected)
        end)
    end
    if type(SettingsCategoryListHeaderMixin) == "table" and type(SettingsCategoryListHeaderMixin.Init) == "function" then
        hooksecurefunc(SettingsCategoryListHeaderMixin, "Init", function(self)
            ns.Debug.Guard("Skin:SettingsDetails", categoryHeader, self)
        end)
    end
end)
