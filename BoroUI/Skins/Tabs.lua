local _, ns = ...

-- The tabs of every window, drawn in one place: pills for the tabs along a window's edge,
-- the icon rail for the tabs at its side. Skins/Panels.lua and the character skin call the same drawers.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius
local isWidget = Skin.IsWidget

-- The pill: a round plate in the tab's own place. `anchor`: the region it covers instead of the tab.
-- "Plakat": a dark square without a ring, unseen on a window and a piece of it below one, and a gold stroke.
function Skin.Pill(owner, anchor, inset)
    if Theme:Poster() then
        local plate = Theme:Plate(owner, { fill = C.pitch, ring = false, inset = inset or 2, anchor = anchor })
        plate.mark = Theme:SlantLine(owner, 3, C.gold, "OVERLAY")
        plate.mark:SetPoint("BOTTOMLEFT", plate.fill, "BOTTOMLEFT", 6, 1)
        plate.mark:SetPoint("BOTTOMRIGHT", plate.fill, "BOTTOMRIGHT", -6, 1)
        return plate
    end
    return Theme:Plate(owner, { radius = R.popover, fill = C.comb, alpha = 0.9, ring = C.hair, inset = inset or 2,
        anchor = anchor })
end

-- Gold marks the chosen pill: its ring and its word ("Plakat": the stroke, the word is bright). Returns the
-- word's font role and ink name.
function Skin.PillPaint(plate, chosen)
    if plate.mark then
        plate.mark:SetShown(chosen and true or false)
        return "word", chosen and "inkHi" or "dim"
    end
    plate:SetRing(chosen and C.gold or C.hair)
    if chosen then return "labelBold", "gold" end
    return "label", "dim"
end

local TAB_ART = { "Left", "Right", "Middle", "LeftActive", "RightActive", "MiddleActive",
    "LeftHighlight", "RightHighlight", "MiddleHighlight", "LeftDisabled", "RightDisabled", "MiddleDisabled" }

local tabPlates = setmetatable({}, { __mode = "k" })

local function paintTab(tab, selected)
    local plate = tabPlates[tab]
    if not plate then return end
    local role, ink = Skin.PillPaint(plate, selected and true or false)
    local fs = isWidget(tab.Text) and tab.Text or tab:GetFontString()
    if isWidget(fs) then
        Theme:SetRole(fs, role, C[ink])
        -- BoroUI's type runs wider than Blizzard's: a cut tab grows to its text.
        if type(fs.IsTruncated) == "function" and fs:IsTruncated() and type(fs.GetUnboundedStringWidth) == "function" then
            local need = fs:GetUnboundedStringWidth() + 4
            if (fs:GetWidth() or 0) < need then fs:SetWidth(need) end
            local pad = 24
            if (tab:GetWidth() or 0) < need + pad then tab:SetWidth(need + pad) end
        end
    end
end

-- One tab of a TabSystem or a classic panel tab; selection follows Blizzard's own calls (hooked once below).
function Skin.Tab(tab)
    if not Skin.Once(tab) then return end
    for _, key in ipairs(TAB_ART) do Skin.Hide(tab[key]) end
    tabPlates[tab] = Skin.Pill(tab)
    if type(tab.SetTabSelected) == "function" then
        hooksecurefunc(tab, "SetTabSelected", paintTab)
        paintTab(tab, tab.isSelected)
    else
        paintTab(tab, not tab:IsEnabled())
    end
end
function Skin.TabPlate(tab) return tabPlates[tab] end  -- tests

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

-- TabSystemTemplate: tabs come from a pool, AddTab is the only way in.
function Skin.TabSystem(system)
    if not Skin.Once(system) then return end
    for _, tab in ipairs(type(system.tabs) == "table" and system.tabs or {}) do Skin.Tab(tab) end
    hooksecurefunc(system, "AddTab", function(self)
        for _, tab in ipairs(self.tabs) do Skin.Tab(tab) end
    end)
end

-- A tab of the icon rail at a window's side: the pill's plate, a gold tint and a gold mark for the chosen one.
-- opts (optional): anchor (the region the plate covers), inset, right = true (mark at the right edge).
-- Sets no hook; the caller tells the state with Skin.RailPaint.
function Skin.RailTab(tab, opts)
    opts = opts or {}
    local anchor, inset = opts.anchor or tab, opts.inset or 0
    local t = { base = Skin.Pill(tab, opts.anchor, inset),
        on = Theme:Plate(tab, { radius = R.popover, fill = C.tint, ring = false, base = 1, inset = inset, anchor = opts.anchor }) }
    if t.base.mark then t.base.mark:Hide() end  -- the rail has its own mark at the side
    t.mark = tab:CreateTexture(nil, "OVERLAY")
    t.mark:SetTexture(Theme.bar)
    t.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    t.mark:SetSize(3, 16)
    -- The mark stands on the plate's edge, one pixel out.
    if opts.right then
        t.mark:SetPoint("RIGHT", anchor, "RIGHT", 1 - inset, 0)
    else
        t.mark:SetPoint("LEFT", anchor, "LEFT", inset - 1, 0)
    end
    return t
end

function Skin.RailPaint(t, chosen)
    chosen = chosen and true or false
    t.on:SetShown(chosen and not Theme:Poster())
    t.mark:SetShown(chosen)
    t.chosen = chosen
end

-- Side tabs of the generic window skin; a post-hook (own code after Blizzard's) follows SetChecked.
local railTabs = setmetatable({}, { __mode = "k" })
function Skin.SideTab(tab)
    if not Skin.Once(tab) then return end
    Skin.Hide(tab.Background)
    Skin.Hide(tab.SelectedTexture)
    local t = Skin.RailTab(tab)
    railTabs[tab] = t
    if type(tab.SetChecked) == "function" then
        hooksecurefunc(tab, "SetChecked", function(_, checked) Skin.RailPaint(t, checked) end)
    end
    Skin.RailPaint(t, isWidget(tab.SelectedTexture) and tab.SelectedTexture:IsShown())
    if isWidget(tab.Icon) then ns.TexCoord(tab.Icon, 0.08, 0.92, 0.08, 0.92) end
end
function Skin.SideTabState(tab) return railTabs[tab] end  -- tests
