local _, ns = ...

-- Shared helpers for Blizzard window skins. Skins call these, they never style by hand.
-- Rule: no keys are written into Blizzard frames (taint). We hide art by alpha (Blizzard keeps
-- calling Show/Hide and SetAtlas on it, alpha survives that) and add our own regions.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local skinned = setmetatable({}, { __mode = "k" })

-- Widgets are tables; a guard against keys that do not exist on this client's version of a frame.
local function isWidget(obj) return type(obj) == "table" end
Skin.IsWidget = isWidget

-- Returns true the first time it sees `obj`, so every helper runs once per object.
function Skin.Once(obj)
    if not isWidget(obj) or skinned[obj] then return false end
    skinned[obj] = true
    return true
end

-- Hides all texture regions of a frame.
function Skin.StripTextures(frame)
    for i = 1, frame:GetNumRegions() do
        local region = select(i, frame:GetRegions())
        if region and region:IsObjectType("Texture") then region:SetAlpha(0) end
    end
end

function Skin.Hide(region)
    if isWidget(region) then region:SetAlpha(0) end
end

function Skin.Font(fs, size, color)
    if not isWidget(fs) then return end
    fs:SetFont(Theme.font, size or Theme.fontSize.normal, "OUTLINE")
    fs:SetShadowOffset(0, 0)
    local c = color or C.text
    fs:SetTextColor(c[1], c[2], c[3])
end

function Skin.Tint(texture, color, desaturate)
    if not isWidget(texture) then return end
    if desaturate then texture:SetDesaturated(true) end
    texture:SetVertexColor(color[1], color[2], color[3])
end

-- Edge as four 1px lines around `anchor`, outset by -inset. Returned as a list so SetEdge can
-- recolor it. Lines instead of a full rect under the fill: a translucent fill stays its own color.
local function edgeLines(owner, anchor, inset, layer, sublevel, color)
    local c = color or C.ridge
    local lines = {}
    local function line(p1, p2, horizontal)
        local t = owner:CreateTexture(nil, layer, nil, sublevel)
        t:SetColorTexture(c[1], c[2], c[3], 1)
        t:SetPoint(p1, anchor, p1, (p1:find("LEFT") and inset or -inset), (p1:find("TOP") and -inset or inset))
        t:SetPoint(p2, anchor, p2, (p2:find("LEFT") and inset or -inset), (p2:find("TOP") and -inset or inset))
        if horizontal then t:SetHeight(1) else t:SetWidth(1) end
        lines[#lines + 1] = t
    end
    line("TOPLEFT", "TOPRIGHT", true)
    line("BOTTOMLEFT", "BOTTOMRIGHT", true)
    line("TOPLEFT", "BOTTOMLEFT", false)
    line("TOPRIGHT", "BOTTOMRIGHT", false)
    return lines
end

-- Flat panel on `owner`, placed around `anchor` (default: owner). Textures instead of a backdrop
-- frame: they sit under the owner's children and need no Mixin on Blizzard frames.
-- Returns edge, fill so callers can recolor (hover, selection).
function Skin.Box(owner, anchor, fill, alpha, inset, sublevel)
    anchor, inset, sublevel = anchor or owner, inset or 0, sublevel or -8
    local f = fill or C.comb
    local bg = owner:CreateTexture(nil, "BACKGROUND", nil, sublevel)
    bg:SetColorTexture(f[1], f[2], f[3], alpha or 0.95)
    bg:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset + 1, -inset - 1)
    bg:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset - 1, inset + 1)
    local edge = edgeLines(owner, anchor, inset, "BACKGROUND", sublevel + 1)
    return edge, bg
end

-- Edge only: for frames that lie over content (no fill may cover it).
function Skin.Outline(owner, color)
    return edgeLines(owner, owner, 0, "BORDER", -8, color)
end

function Skin.SetEdge(edge, color)
    for _, t in ipairs(edge) do t:SetColorTexture(color[1], color[2], color[3], 1) end
end

-- Gold edge on hover, ridge otherwise.
function Skin.HoverEdge(frame, edge)
    frame:HookScript("OnEnter", function() Skin.SetEdge(edge, C.gold) end)
    frame:HookScript("OnLeave", function() Skin.SetEdge(edge, C.ridge) end)
end

-- UIPanelCloseButton: red atlas becomes a gold glyph. Atlases are re-set on state changes,
-- vertex color and desaturation survive that.
function Skin.CloseButton(button)
    if not Skin.Once(button) then return end
    Skin.Tint(button:GetNormalTexture(), C.gold, true)
    Skin.Tint(button:GetPushedTexture(), C.amber, true)
    Skin.Tint(button:GetDisabledTexture(), C.dim, true)
    Skin.Hide(button:GetHighlightTexture())
end

-- UIPanelButtonTemplate family (Left/Middle/Right art).
function Skin.Button(button)
    if not Skin.Once(button) then return end
    Skin.Hide(button.Left)
    Skin.Hide(button.Middle)
    Skin.Hide(button.Right)
    Skin.Hide(button:GetNormalTexture())
    Skin.Hide(button:GetPushedTexture())
    Skin.Hide(button:GetDisabledTexture())
    Skin.Hide(button:GetHighlightTexture())
    local edge = Skin.Box(button, button, C.raise, 1)
    Skin.HoverEdge(button, edge)
    local fs = button:GetFontString()
    if isWidget(fs) then Skin.Font(fs, Theme.fontSize.normal, C.lite) end
end

local TAB_ART = { "Left", "Right", "Middle", "LeftActive", "RightActive", "MiddleActive",
    "LeftHighlight", "RightHighlight", "MiddleHighlight" }

local tabEdges = setmetatable({}, { __mode = "k" })

local function paintTab(tab, selected)
    local edge = tabEdges[tab]
    if not edge then return end
    Skin.SetEdge(edge, selected and C.gold or C.ridge)
    local fs = tab.Text
    if isWidget(fs) then
        local c = selected and C.gold or C.dim
        fs:SetTextColor(c[1], c[2], c[3])
    end
end

-- One tab of a TabSystem (TabSystemButtonTemplate) or of the classic PanelTabButtonTemplate.
-- Both share the Left/Middle/Right(+Active/Highlight) art. TabSystem tabs report selection
-- through SetTabSelected, panel tabs through PanelTemplates_SelectTab/DeselectTab (hooked once
-- globally below); a selected panel tab is a disabled one.
function Skin.Tab(tab)
    if not Skin.Once(tab) then return end
    for _, key in ipairs(TAB_ART) do Skin.Hide(tab[key]) end
    tabEdges[tab] = Skin.Box(tab, tab, C.raise, 1, 3)
    local fs = isWidget(tab.Text) and tab.Text or tab:GetFontString()
    Skin.Font(fs, Theme.fontSize.normal, C.dim)
    if type(tab.SetTabSelected) == "function" then
        hooksecurefunc(tab, "SetTabSelected", paintTab)
        paintTab(tab, tab.isSelected)
    else
        paintTab(tab, not tab:IsEnabled())
    end
end

local panelHooks = false
function Skin.HookPanelTabs()
    if panelHooks then return end
    panelHooks = true
    if type(PanelTemplates_SelectTab) == "function" then
        hooksecurefunc("PanelTemplates_SelectTab", function(tab) paintTab(tab, true) end)
    end
    if type(PanelTemplates_DeselectTab) == "function" then
        hooksecurefunc("PanelTemplates_DeselectTab", function(tab) paintTab(tab, false) end)
    end
end

-- LargeSideTabButtonTemplate (icon tabs on the side): own box, Blizzard's selected glow tinted.
function Skin.SideTab(tab)
    if not Skin.Once(tab) then return end
    Skin.Hide(tab.Background)
    Skin.Box(tab, tab, C.raise, 1, 2)
    Skin.Tint(tab.SelectedTexture, C.gold, true)
    if isWidget(tab.Icon) then tab.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
end

local SCROLL_ART = { "Begin", "Middle", "End" }

-- WowTrimScrollBar / MinimalScrollBar: flat track, amber thumb, gold arrows.
function Skin.ScrollBar(bar)
    if not Skin.Once(bar) then return end
    Skin.Hide(bar.Backplate)
    Skin.Hide(bar.Background)
    local track, thumb = bar.Track, isWidget(bar.Track) and bar.Track.Thumb
    if isWidget(track) then
        for _, k in ipairs(SCROLL_ART) do Skin.Hide(track[k]) end
        Skin.Box(track, track, C.pitch, 0.8)
    end
    if isWidget(thumb) then
        for _, k in ipairs(SCROLL_ART) do Skin.Hide(thumb[k]) end
        local edge = Skin.Box(thumb, thumb, C.deep, 1)
        Skin.SetEdge(edge, C.amber)
    end
    for _, key in ipairs({ "Back", "Forward" }) do
        local arrow = bar[key]
        if isWidget(arrow) then Skin.Tint(arrow.Texture, C.gold, true) end
    end
end

-- InsetFrameTemplate: NineSlice border off, background darker than the panel.
function Skin.Inset(inset)
    if not Skin.Once(inset) then return end
    if isWidget(inset.NineSlice) then inset.NineSlice:SetAlpha(0) end
    Skin.Hide(inset.Bg)
    Skin.Box(inset, inset, C.pitch, 0.6)
end

-- Edit boxes from InputBoxTemplate / SearchBoxTemplate (Left/Middle/Right art).
function Skin.EditBox(box)
    if not Skin.Once(box) then return end
    Skin.Hide(box.Left)
    Skin.Hide(box.Middle)
    Skin.Hide(box.Right)
    local edge = Skin.Box(box, box, C.pitch, 0.9, 0)
    box:HookScript("OnEditFocusGained", function() Skin.SetEdge(edge, C.amber) end)
    box:HookScript("OnEditFocusLost", function() Skin.SetEdge(edge, C.ridge) end)
end

-- TabSystemTemplate: tabs come from a pool, AddTab is the only way in.
function Skin.TabSystem(system)
    if not Skin.Once(system) then return end
    for _, tab in ipairs(type(system.tabs) == "table" and system.tabs or {}) do Skin.Tab(tab) end
    hooksecurefunc(system, "AddTab", function(self)
        for _, tab in ipairs(self.tabs) do Skin.Tab(tab) end
    end)
end

-- Item slot buttons: hide the slot art, square amber edge, cropped icon.
function Skin.ItemSlot(button)
    if not Skin.Once(button) then return end
    local name = button:GetName()
    if type(name) == "string" then Skin.Hide(_G[name .. "Frame"]) end
    if isWidget(button.BorderFrame) then button.BorderFrame:SetAlpha(0) end
    Skin.Hide(button:GetNormalTexture())
    local icon = isWidget(button.icon) and button.icon or button.Icon
    if isWidget(icon) then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    Skin.Box(button, button, C.pitch, 1, -1, -8)
end
