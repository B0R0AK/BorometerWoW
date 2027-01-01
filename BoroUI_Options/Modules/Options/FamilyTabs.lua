local ns = BoroUI_NS
local L = ns.L

-- Pages that belong together share one line of the sidebar: in PAGES (Settings.lua) a child names its
-- parent with `under`. While one of them is open, its head shows a tab for each.
local T = {}
ns.FamilyTabs = T
local Settings, Theme = ns.Settings, ns.Theme
local C = Theme.color
local H, GAP = 24, 18
local bar          -- the row of tabs
local pages = {}   -- the open family, its parent first; empty for a page on its own
T.tabs = {}        -- page key -> its tab
T.last = {}        -- parent's key -> the page of its family that was open last

local function tab(p)
    local b = CreateFrame("Button", nil, bar)
    b.fs = Theme:Text(b, nil, C.inkSoft, "labelBold")
    b.fs:SetPoint("LEFT", 0, 0)
    b.fs:SetText(L(p.tab or p[2]))
    -- Measured bold, so the row stands still when the open one turns bold.
    b:SetSize(math.max(20, math.ceil(b.fs:GetStringWidth() or 0)), H)
    b.mark = b:CreateTexture(nil, "ARTWORK")
    b.mark:SetTexture(Theme.bar)
    b.mark:SetHeight(2)
    b.mark:SetPoint("BOTTOMLEFT")
    b.mark:SetPoint("BOTTOMRIGHT")
    b.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    -- Changed settings: the same dot as in the sidebar.
    b.dot = Settings.Dot(b)
    b.dot:SetPoint("LEFT", b, "RIGHT", 4, 0)
    b.changed = 0
    function b:Paint()
        local ink = self.active and C.lite or self.hover and C.inkHi or self.muted and C.dimmer or C.inkSoft
        Theme:SetRole(self.fs, self.active and "labelBold" or "label", ink)
        self.mark:SetShown(self.active)
        self.dot:SetShown(self.changed > 0 and not self.off)
    end
    b:SetScript("OnEnter", function(self)
        self.hover = true
        self:Paint()
        Settings.StateTip(self, p, self.fs:GetText())
    end)
    b:SetScript("OnLeave", function(self)
        self.hover = false
        self:Paint()
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", function() Settings:Open(p[1]) end)
    T.tabs[p[1]] = b
    return b
end

-- Shows the tabs of p's family; Settings.lua paints them together with the sidebar.
function T.Show(p)
    if not bar then
        bar = CreateFrame("Frame", nil, Settings.surface)
        bar:SetFrameLevel(Settings.surface:GetFrameLevel() + 5)
        T.bar = bar  -- tests
    end
    for _, q in ipairs(pages) do T.tabs[q[1]]:Hide() end
    pages = {}
    local top = p.under or p[1]
    for _, q in ipairs(Settings.PAGES) do
        -- Not a page this client does not have.
        if (q[1] == top or q.under == top) and not (q.hide and q.hide()) then
            pages[#pages + 1] = q
            if q == p then T.last[top] = p[1] end
        end
    end
    if #pages == 1 then pages = {} end
    for _, q in ipairs(pages) do
        local b = T.tabs[q[1]] or tab(q)
        b.active = q == p
        b:Show()
    end
    bar:SetShown(#pages > 0)
end

-- Places the tabs in the width w, x and y from the corner of the surface; a narrow window takes more
-- lines. Returns the height they need.
function T.Fit(w, x, y)
    if #pages == 0 then return 0 end
    local at, line = 0, 0
    for _, p in ipairs(pages) do
        local b = T.tabs[p[1]]
        local bw = b:GetWidth()
        if at > 0 and at + bw > w then at, line = 0, line + 1 end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", at, -line * (H + 2))
        at = at + bw + GAP
    end
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", Settings.surface, "TOPLEFT", x, -y)
    bar:SetSize(w, (line + 1) * (H + 2))
    return bar:GetHeight() + 8
end
