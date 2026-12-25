local ns = BoroUI_NS
local L = ns.L

-- Settings page "Übersicht": a tile for every part of BoroUI with its state and switch (list and
-- switches: ModulesPage.lua). Above them the profile and the edit mode, below what waits.
local P = {}
ns.OverviewPage = P
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius

local COLS, GAP, TILE_H, HEAD_H, NOTICE_H = 3, 8, 52, 26, 36

-- The name of a value in a list of choices { { value, "Name" }, ... }.
local function nameOf(choices, value)
    for _, c in ipairs(choices) do if c[1] == value then return L(c[2]) end end
end
local function loaded(addon)
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(addon)
end

-- What a tile says about a part that is on, by module, skin or page; a part without an entry says nothing.
P.WORDS = {
    OwnFrames = function()
        local name = nameOf(ns.OwnFramesModule.DESIGNS, ns.OwnFramesModule.DesignName())
        return name and L("Design %s"):format(name)
    end,
    groupframes = function()
        local n = #ns.OwnFramesModule.Raid.Tiers()
        return n > 1 and L("%d Raidstufen"):format(n)
    end,
    PlayerAuras = function() return L("eigene Fenster") end,
    ActionBars = function()
        local n = 0
        for i, bar in ipairs(ns.ActionBarsModule.BARS) do
            if not bar.stance and not bar.pet and ns.ActionBarsModule.BarShown(i) then n = n + 1 end
        end
        return n > 1 and L("%d Leisten"):format(n)
    end,
    MicroMenu = function() return nameOf(ns.ActionBarsPage.MICRO, ns.Config:Get("micromenu").style) end,
    CooldownManager = function() return L(ns.Config:Get("cooldowns").shape == "round" and "Rund" or "Eckig") end,
    DamageMeterSkin = function() return L(loaded("Details") and "Details, mit Skin" or "Blizzards, mit Skin") end,
    Minimap = function() return nameOf(ns.MinimapOptions.SHAPES, ns.Config:Get("minimap").shape) end,
    -- Blizzard's own setting: one window for all bags.
    Bags = function() return GetCVar("combinedBags") == "1" and L("kombiniert") end,
    CharacterFrame = function() return ns.Config:Get("character").stage and L("Design „Bühne“") end,
    Tooltips = function() return ns.Config:Get("tooltips").band and L("Kopfzeile") end,
    UIScale = function()
        local scale = ns.UIScale:Target()
        return scale and ("%.2f"):format(scale) or L("Blizzards Regler")
    end,
}

-- What waits for the player: { text, sub, button, onClick }.
function P.Notices()
    local St, out = ns.Settings, {}
    local look = ns.LookPage
    if St.TogglePending() or (look and look.Pending()) or ns.ModulesPage.Pending() then
        out[#out + 1] = { L("Änderungen warten auf /reload"), L("Aussehen oder Module"), "Neu laden", ReloadUI }
    end
    for _, p in ipairs(St.PAGES) do
        local reason, addon = nil, nil
        if not p.header then reason, addon = St.GateReason(p) end
        if reason == "addon" then
            out[#out + 1] = { L("%s steht zurück"):format(L(p[2])), L("%s übernimmt"):format(St.AddonTitle(addon)),
                "Öffnen", function() St:Open(p[1]) end }
        end
    end
    local D = ns.DetailsProfile
    if D and loaded("Details") and not D.Exists() then
        out[#out + 1] = { L("Details hat kein Profil „%s“"):format(D.Name()), L("passend zum Farbthema"),
            "Öffnen", function() St:Open("meter") end }
    end
    return out
end

-- The tile of a part (an entry of ModulesPage.MODULES): a click opens its page, the switch turns it on and off.
local function newTile(parent, m, width, onChange)
    local MP, St = ns.ModulesPage, ns.Settings
    local name, page = m[1], St.PageEntry(m[4])
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, TILE_H)
    b.isTile = true  -- the search lights only the tile
    local plate = Theme:Plate(b, { radius = R.nest, fill = C.wellDeep, ring = C.ctlEdge, keepRing = true })
    b.name = Theme:Text(b, nil, C.text, "labelBold")
    b.name:SetPoint("TOPLEFT", 12, -10)
    b.name:SetPoint("TOPRIGHT", -46, -10)
    b.name:SetJustifyH("LEFT")
    b.name:SetText(L(m[2]))
    b.word = Theme:Text(b, nil, C.dim, "hint")
    b.word:SetPoint("BOTTOMLEFT", 12, 9)
    b.word:SetPoint("BOTTOMRIGHT", -26, 9)
    b.word:SetJustifyH("LEFT")
    local arrow = Theme:Text(b, nil, C.dim, "labelBold")
    arrow:SetPoint("BOTTOMRIGHT", -12, 8)
    arrow:SetText("›")
    if name then
        b.switch = ns.UI.Check(b, 26, "", function() return MP.FeatureOn(name) end,
            function(v) MP.SetFeature(name, v) end, onChange)
        b.switch:SetPoint("TOPRIGHT", -10, -5)
        b.switch.undoLabel = L(m[2])
    end
    function b:Refresh()
        -- A part without a switch goes with the module of its page.
        local on
        if name then on = MP.FeatureOn(name) else on = St.GateReason(page) ~= "off" end
        local addon = St.TakenBy(page)
        local word = P.WORDS[name or m[4]]
        local text = not on and L("aus") or addon and L("%s übernimmt"):format(St.AddonTitle(addon)) or word and word() or ""
        if name and MP.Waits(name) then text = L(on and "an" or "aus") .. " · " .. L("nach /reload") end
        self.word:SetText(text)
        self.on = on
        Theme:SetRole(self.name, "labelBold", on and C.text or C.dimmer)
        Theme:SetRole(self.word, "hint", on and C.dim or C.dimmer)
        if self.switch then self.switch:Refresh() end
    end
    b:SetScript("OnClick", function() St:Open(m[4], m[5]) end)
    b:SetScript("OnEnter", function(self)
        plate:SetRing(C.ctlEdgeHi)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L(m[2]))
        Theme:TipLine(GameTooltip, L(m[3]), true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        plate:SetRing(C.ctlEdge)
        GameTooltip:Hide()
    end)
    return b
end

-- One notice: a sentence, a quiet second one, a button.
local function newNotice(parent, width)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(width, NOTICE_H)
    Theme:Plate(row, { radius = R.nest, fill = C.wellDeep, ring = C.amber, keepRing = true })
    row.text = Theme:Text(row, nil, C.text, "labelBold")
    row.text:SetPoint("LEFT", 12, 0)
    row.sub = Theme:Text(row, nil, C.dimmer, "hint")
    row.sub:SetPoint("LEFT", row.text, "RIGHT", 10, 0)
    row.button = ns.UI.Button(row, "", 96, function() row.onClick() end)
    row.button:SetPoint("RIGHT", -6, 0)
    return row
end

-- The head of a group: its name in capitals and a hairline to the right edge.
local function groupHead(parent, name, y)
    local fs = Theme:Text(parent, Theme.fs.micro, C.dimmer, "labelBold")
    fs:SetPoint("TOPLEFT", 0, -y - 6)
    fs:SetText(Theme.Upper(L(name)))
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetTexture(Theme.bar)
    line:SetVertexColor(C.hair[1], C.hair[2], C.hair[3], C.hair[4] or 1)
    Theme:PixelLine(line, true)
    line:SetPoint("LEFT", fs, "RIGHT", 10, 0)
    line:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
end

function P.Build()
    local Settings, UI, Cfg, MP = ns.Settings, ns.UI, ns.Config, ns.ModulesPage
    local width = Settings.PAGE_W
    local s, f = Settings.Sheet(width)
    local refresh = function() f:Refresh() end

    -- Head, left: the profile of this character (another one is used after a reload) and the colour theme.
    local profileHead = Theme:Text(f, Theme.fs.micro, C.dimmer, "labelBold")
    profileHead:SetPoint("TOPLEFT", 0, -10)
    profileHead:SetText(Theme.Upper(L("Profil")))
    local profile = UI.Dropdown(f, 140, function()
        local out = {}
        for _, n in ipairs(Cfg:ProfileList()) do out[#out + 1] = { n, n } end
        return out
    end, function() return Cfg:ProfileName() end, function(n)
        if n ~= Cfg:ProfileName() and Cfg:UseProfile(n) then
            UI.AskReload("Das Profil ist gewechselt. Damit es wirkt, muss die Oberfläche neu geladen werden.")
        end
    end, refresh)
    profile:SetPoint("TOPLEFT", 50, -4)
    local theme = Theme:Text(f, nil, C.dimmer, "hint")
    theme:SetPoint("TOPLEFT", 200, -10)

    -- Head, right: BoroUI's edit mode is the page's one hot button.
    local OF = ns.OwnFramesModule
    local blizzard = UI.EditModeButton(f, 136, function() ns.PageHead.CloseSettings() end)
    blizzard.label:SetText(L("Blizzards Edit Mode"))
    blizzard:SetPoint("TOPRIGHT", 0, -4)
    local preview = UI.Button(f, "Vorschau", 92, function()
        OF.SetPreview(not OF.IsPreview())
        refresh()
    end)
    preview:SetPoint("RIGHT", blizzard, "LEFT", -6, 0)
    local edit = UI.Button(f, "Bearbeiten", 84, function() ns.Hub:ToggleMovers() end)
    edit:SetHot(true)
    edit:SetPoint("RIGHT", preview, "LEFT", -6, 0)
    theme:SetPoint("TOPRIGHT", -334, -10)  -- ends before the buttons
    theme:SetJustifyH("LEFT")
    s.search("Bearbeiten", edit)
    s.search("Vorschau", preview)
    s.search("Blizzards Edit Mode", blizzard)

    -- The tiles, in the order of the sidebar.
    local tiles, notices = {}, {}
    local tileW = math.floor((width - (COLS - 1) * GAP) / COLS)
    local function onChange()
        Settings.RefreshNav()
        refresh()
    end
    local y = 40
    for _, g in ipairs(Settings.GROUPS) do
        local n = 0
        for _, p in ipairs(g.pages) do
            for _, m in ipairs(MP.MODULES) do
                if m[4] == p[1] and not (p.hide and p.hide()) and (not m[1] or MP.Known(m[1])) then
                    if n == 0 then
                        groupHead(f, g.name, y)
                        y = y + HEAD_H
                    end
                    local b = newTile(f, m, tileW, onChange)
                    b:SetPoint("TOPLEFT", (n % COLS) * (tileW + GAP), -y - math.floor(n / COLS) * (TILE_H + GAP))
                    s.search(m[2], b, m[3])
                    tiles[#tiles + 1] = b
                    tiles[m[1] or m[4]] = b
                    n = n + 1
                end
            end
        end
        if n > 0 then y = y + math.ceil(n / COLS) * (TILE_H + GAP) + 6 end
    end

    f.profile, f.theme, f.edit, f.preview, f.blizzard = profile, theme, edit, preview, blizzard  -- tests
    f.tiles, f.notices = tiles, notices  -- tests
    function f:Refresh()
        profile:Refresh()
        theme:SetText(L("Farbthema %s"):format(nameOf(ns.Look.SURFACES, ns.Look.inUse and ns.Look.inUse.surface or "bronze") or ""))
        preview.label:SetText(L("Vorschau") .. (OF.IsPreview() and " · " .. L("An") or ""))
        for _, b in ipairs(tiles) do b:Refresh() end
        local list = P.Notices()
        for i, n in ipairs(list) do
            local row = notices[i] or newNotice(f, width)
            notices[i] = row
            row:SetPoint("TOPLEFT", 0, -y - (i - 1) * (NOTICE_H + 6))
            row.text:SetText(n[1])
            row.sub:SetText(n[2])
            row.button.label:SetText(L(n[3]) .. (n[3] == "Öffnen" and " ›" or ""))
            row.onClick = n[4]
            row:Show()
        end
        for i = #list + 1, #notices do notices[i]:Hide() end
        self:SetHeight(y + #list * (NOTICE_H + 6))
        Settings:Relayout(self)
    end
    return f
end
