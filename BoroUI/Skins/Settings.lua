local _, ns = ...

-- Blizzard's settings panel in detail: category list, tabs, inner frame, option rows.
-- Blizzard resets the atlases on state changes; post-hooks on the mixins put the look back.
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
    -- The children once into a reused list per depth.
    local kids = rowKids[depth]
    if not kids then
        kids = {}
        rowKids[depth] = kids
    end
    local count = Skin.Collect(kids, frame:GetChildren())
    for i = 1, count do
        local child = kids[i]
        if isWidget(child) then
            -- DropdownButton is an intrinsic and reports itself as a Button.
            if child:IsObjectType("DropdownButton") or type(child.SetupMenu) == "function" then
                Skin.Dropdown(child)
            end
            -- Check boxes and plain buttons of a row.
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
    -- The open tab ("Game" or "AddOns") carries a gold stroke; Blizzard's own mark went with its art.
    local marks = {}
    local function paintTabs()
        for tab, mark in pairs(marks) do
            local open = type(tab.IsSelected) == "function" and tab:IsSelected() and true or false
            mark:SetShown(open)
            -- Blizzard gives the text its own font and gold again on every hover and selection.
            if isWidget(tab.Text) then Skin.Font(tab.Text, open and "labelBold" or "label", open and C.lite or C.dim) end
        end
    end
    for _, key in ipairs({ "GameTab", "AddOnsTab" }) do
        local tab = panel[key]
        if isWidget(tab) then
            Skin.Button(tab)
            local mark = tab:CreateTexture(nil, "OVERLAY")
            mark:SetTexture(Theme.bar)
            mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
            mark:SetHeight(2)
            mark:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 8, 2)
            mark:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -8, 2)
            marks[tab] = mark
            -- A frame later: Blizzard switches the selection after the click.
            tab:HookScript("OnClick", function() C_Timer.After(0, paintTabs) end)
            tab:HookScript("OnEnter", paintTabs)
            tab:HookScript("OnLeave", paintTabs)
        end
    end
    panel:HookScript("OnShow", paintTabs)
    -- An addon that opens its own category switches the tab without a click.
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("Settings.CategoryChanged", function() paintTabs() end, marks)
    end
    paintTabs()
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
