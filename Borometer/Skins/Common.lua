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

-- Flat panel from two textures on `owner`, placed around `anchor` (default: owner).
-- Textures instead of a backdrop frame: they sit under the owner's children and need no
-- Mixin on Blizzard frames. Returns edge, fill so callers can recolor (hover, selection).
function Skin.Box(owner, anchor, fill, alpha, inset, sublevel)
    anchor, inset, sublevel = anchor or owner, inset or 0, sublevel or -8
    local r = C.ridge
    local edge = owner:CreateTexture(nil, "BACKGROUND", nil, sublevel)
    edge:SetColorTexture(r[1], r[2], r[3], 1)
    edge:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset, -inset)
    edge:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset, inset)
    local f = fill or C.comb
    local bg = owner:CreateTexture(nil, "BACKGROUND", nil, sublevel + 1)
    bg:SetColorTexture(f[1], f[2], f[3], alpha or 0.95)
    bg:SetPoint("TOPLEFT", edge, "TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -1, 1)
    return edge, bg
end

function Skin.SetEdge(edge, color)
    edge:SetColorTexture(color[1], color[2], color[3], 1)
end

-- Gold edge on hover, ridge otherwise.
function Skin.HoverEdge(frame, edge)
    frame:HookScript("OnEnter", function() Skin.SetEdge(edge, C.gold) end)
    frame:HookScript("OnLeave", function() Skin.SetEdge(edge, C.ridge) end)
end

-- Window with PortraitFrameBaseTemplate (NineSlice, PortraitContainer, Bg, TitleContainer).
-- Adds the Ember panel, a title strip with an amber line, and restyles title and close button.
function Skin.Panel(frame, titleHeight)
    if not Skin.Once(frame) then return end
    if isWidget(frame.NineSlice) then frame.NineSlice:SetAlpha(0) end
    if isWidget(frame.PortraitContainer) then frame.PortraitContainer:SetAlpha(0) end
    Skin.Hide(frame.Bg)
    Skin.Hide(frame.TopTileStreaks)
    Skin.Box(frame, frame, C.comb, 0.96)

    local strip = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    local r = C.raise
    strip:SetColorTexture(r[1], r[2], r[3], 1)
    strip:SetPoint("TOPLEFT", 1, -1)
    strip:SetPoint("TOPRIGHT", -1, -1)
    strip:SetHeight(titleHeight or 22)
    local a = C.amber
    local line = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
    line:SetColorTexture(a[1], a[2], a[3], 1)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", strip, "BOTTOMLEFT")
    line:SetPoint("TOPRIGHT", strip, "BOTTOMRIGHT")

    local title = isWidget(frame.TitleContainer) and frame.TitleContainer.TitleText
    Skin.Font(title, Theme.fontSize.large, C.gold)
    Skin.CloseButton(frame.CloseButton)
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

-- One tab of a TabSystem (TabSystemButtonTemplate).
function Skin.Tab(tab)
    if not Skin.Once(tab) then return end
    for _, key in ipairs(TAB_ART) do Skin.Hide(tab[key]) end
    tabEdges[tab] = Skin.Box(tab, tab, C.raise, 1, 3)
    Skin.Font(tab.Text, Theme.fontSize.normal, C.dim)
    hooksecurefunc(tab, "SetTabSelected", paintTab)
    paintTab(tab, tab.isSelected)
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
