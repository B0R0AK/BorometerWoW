local ns = BoroUI_NS
local L = ns.L

-- Settings page "Übersicht": a tile for every part of BoroUI with a small picture (TilePictures.lua),
-- its state and its switch (list and switches: ModulesPage.lua), then the changed settings (ChangedList.lua) and what waits. In the head
-- the profile, the preview and Blizzard's Edit Mode; BoroUI's own is in the window's top bar.
local P = {}
ns.OverviewPage = P
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius

local GAP, TILE_H, TILE_W, HEAD_H, NOTICE_H = 8, 42, 190, 24, 34  -- TILE_H: the texts; the picture stands above
local PICTURE_H = ns.TilePictures.H + 14

-- The name of a value in a list of choices { { value, "Name" }, ... }.
local function nameOf(choices, value)
    for _, c in ipairs(choices) do if c[1] == value then return L(c[2]) end end
end
local function loaded(addon)
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(addon)
end

-- What a tile says about a part that is on, by module, skin or page;
-- a part without an entry, or with nothing to tell, says "an".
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
    MicroMenu = function() return nameOf(ns.MicroPage.STYLES, ns.Config:Get("micromenu").style) end,
    CooldownManager = function() return L(ns.Config:Get("cooldowns").shape == "round" and "Rund" or "Eckig") end,
    DamageMeterSkin = function() return L(loaded("Details") and "Details, mit Skin" or "Blizzards, mit Skin") end,
    Minimap = function() return nameOf(ns.MinimapOptions.SHAPES, ns.Config:Get("minimap").shape) end,
    -- Blizzard's own setting: one window for all bags.
    Bags = function() return GetCVar("combinedBags") == "1" and L("kombiniert") end,
    CharacterFrame = function() return ns.Config:Get("character").stage and L("Design „Bühne“") end,
    Tooltips = function()
        local o = ns.Config:Get("tooltips")
        return o.design == "poster" and L("Plakat") or o.band and L("Kopfzeile")
    end,
    UIScale = function()
        local scale = ns.UIScale:Target()
        return scale and ("%.2f"):format(scale) or L("Blizzards Regler")
    end,
}

-- What waits for the player: { text, sub, button, onClick }.
function P.Notices()
    local St, out = ns.Settings, {}
    if St.Waits() then
        out[#out + 1] = { L("Änderungen warten auf /reload"), L("Aussehen, Sprache oder Module"), "Neu laden", ReloadUI }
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
local function newTile(parent, m, onChange)
    local MP, St = ns.ModulesPage, ns.Settings
    local name, page = m[1], St.PageEntry(m[4])
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(TILE_W, TILE_H)
    b.isTile = true  -- the search lights only the tile
    local plate = Theme:Plate(b, { radius = R.nest, fill = C.wellDeep, ring = C.ctlEdge, keepRing = true, quiet = true })
    b.name = Theme:Text(b, nil, C.text, "labelBold")
    b.name:SetPoint("BOTTOMLEFT", 10, 21)
    b.name:SetPoint("BOTTOMRIGHT", -42, 21)
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
    b.name:SetText(L(m[2]))
    b.word = Theme:Text(b, nil, C.dim, "hint")
    b.word:SetPoint("BOTTOMLEFT", 10, 6)
    b.word:SetPoint("BOTTOMRIGHT", -42, 6)
    b.word:SetJustifyH("LEFT")
    b.word:SetWordWrap(false)
    b.picture = ns.TilePictures.New(b, name or m[4], m[4])
    b.picture:SetPoint("TOP", 0, -10)
    if name then
        b.switch = ns.UI.Check(b, 26, "", function() return MP.FeatureOn(name) end,
            function(v) MP.SetFeature(name, v) end, onChange)
        b.switch:SetPoint("RIGHT", b, "BOTTOMRIGHT", -10, TILE_H / 2)
        b.switch.undoLabel = L(m[2])
    end
    -- A part that is off has a faint edge; under the mouse a tile is lighter.
    local function ring()
        plate:SetRing(b.over and C.ctlEdgeHi or C.ctlEdge, not b.on and not b.over and 0.4 or nil)
        plate:SetFill(b.over and C.hair or C.wellDeep)
    end
    function b:Refresh()
        -- A part without a switch goes with the module of its page.
        local on
        if name then on = MP.FeatureOn(name) else on = St.GateReason(page) ~= "off" end
        local addon = St.TakenBy(page)
        local word = P.WORDS[name or m[4]]
        local text = not on and L("aus") or addon and L("%s übernimmt"):format(St.AddonTitle(addon)) or word and word() or L("an")
        if name and MP.Waits(name) then text = L(on and "an" or "aus") .. " · " .. L("nach /reload") end
        self.word:SetText(text)
        self.on = on
        ring()
        Theme:SetRole(self.name, "labelBold", on and C.text or C.dimmer)
        Theme:SetRole(self.word, "hint", on and C.dim or C.dimmer)
        self.picture:SetAlpha(on and 1 or ns.HeadPreview.PALE)
        if self.switch then self.switch:Refresh() end
    end
    b:SetScript("OnClick", function() St:Open(m[4], m[5]) end)
    b:SetScript("OnEnter", function(self)
        self.over = true
        ring()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L(m[2]))
        Theme:TipLine(GameTooltip, L(m[3]), true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        self.over = false
        ring()
        GameTooltip:Hide()
    end)
    return b
end

-- One notice: a sentence, a quiet second one, a button.
local function newNotice(parent, i)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(NOTICE_H)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * (NOTICE_H + 6))
    row:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    Theme:Plate(row, { radius = R.nest, fill = C.wellDeep, ring = C.ctlEdge, keepRing = true, quiet = true })
    row.text = Theme:Text(row, nil, C.text, "labelBold")
    row.text:SetPoint("LEFT", 12, 0)
    row.sub = Theme:Text(row, nil, C.dimmer, "hint")
    row.sub:SetPoint("LEFT", row.text, "RIGHT", 10, 0)
    row.button = ns.UI.Button(row, "", 96, function() row.onClick() end)
    row.button:SetPoint("RIGHT", -6, 0)
    row.sub:SetPoint("RIGHT", row.button, "LEFT", -8, 0)
    row.sub:SetJustifyH("LEFT")
    row.sub:SetWordWrap(false)
    return row
end

-- The profile of this character (another one is used after a reload), the colour theme, the preview
-- (the unit frames with sample values) and Blizzard's Edit Mode.
local function headBar(s, f, head)
    local UI, Cfg, OF = ns.UI, ns.Config, ns.OwnFramesModule
    local bar = CreateFrame("Frame", nil, head)
    local cap = Theme:Text(bar, nil, C.dim, "label")
    cap:SetPoint("LEFT", 0, 0)
    cap:SetText(L("Profil"))
    f.profile = UI.Dropdown(bar, 150, function()
        local out = {}
        for _, n in ipairs(Cfg:ProfileList()) do out[#out + 1] = { n, n } end
        return out
    end, function() return Cfg:ProfileName() end, function(n)
        if n ~= Cfg:ProfileName() and Cfg:UseProfile(n) then
            UI.AskReload("Das Profil ist gewechselt. Damit es wirkt, muss die Oberfläche neu geladen werden.")
        end
    end)
    f.profile:SetPoint("LEFT", 48, 0)
    local all = UI.Button(bar, "…", 28, function() ns.Settings:Open("profiles") end)
    all:SetPoint("LEFT", f.profile, "RIGHT", 4, 0)
    f.blizzard = UI.EditModeButton(bar, 130, function() ns.FlatHead.CloseSettings() end)
    f.blizzard.label:SetText(L("Blizzards Edit Mode"))
    f.blizzard:SetPoint("RIGHT", 0, 0)
    f.preview = UI.Button(bar, "Vorschau", 92, function()
        OF.SetPreview(not OF.IsPreview())
        f.Refresh()
    end)
    f.preview:SetPoint("RIGHT", f.blizzard, "LEFT", -6, 0)
    f.theme = Theme:Text(bar, nil, C.dimmer, "hint")
    f.theme:SetPoint("LEFT", all, "RIGHT", 12, 0)
    f.theme:SetPoint("RIGHT", f.preview, "LEFT", -8, 0)
    f.theme:SetJustifyH("LEFT")
    f.theme:SetWordWrap(false)
    s.search("Profil", f.profile)
    s.search("Vorschau", f.preview)
    s.search("Blizzards Edit Mode", f.blizzard)
    function bar:Refresh()
        f.profile:Refresh()
        f.theme:SetText(L("Farbthema %s"):format(nameOf(ns.Look.SURFACES, ns.Look.inUse and ns.Look.inUse.surface or "bronze") or ""))
        f.preview.label:SetText(L("Vorschau") .. (OF.IsPreview() and " · " .. L("An") or ""))
    end
    function bar:Fit(w)
        self:SetSize(w, 28)
        return 28
    end
    s.watch(bar)
    return bar
end

-- The tiles in the groups and the order of the sidebar, as many side by side as fit. Where only one
-- fits (the small strip), the tiles have no picture.
local PER_FRAME = 8  -- pictures drawn in one frame of the game, so opening the page stays quick
local function tileGrid(s, f)
    local St, MP = ns.Settings, ns.ModulesPage
    local grid = CreateFrame("Frame", nil, f)
    grid.minWidth = 0
    local groups, tiles, height = {}, {}, 0
    local task, nextTile, pictures
    -- Draws all pictures anew, spread over the next few frames. Many calls in one frame draw once.
    local function redraw()
        nextTile = 1
        if task or not pictures then return end
        task = ns.Scheduler:Every(0, function()
            local from = nextTile
            nextTile = from + PER_FRAME  -- counted on first: a drawing that fails is not tried again and again
            if nextTile > #tiles or not pictures then
                ns.Scheduler:Cancel(task)
                task = nil
            end
            for i = from, math.min(from + PER_FRAME - 1, #tiles) do tiles[i].picture:Draw() end
        end, grid)
    end
    local function onChange()
        St.RefreshNav()
        f.Refresh()
    end
    for _, g in ipairs(St.GROUPS) do
        local group = {}
        for _, p in ipairs(g.pages) do
            for _, m in ipairs(MP.MODULES) do
                if m[4] == p[1] and not (p.hide and p.hide()) and (not m[1] or MP.Known(m[1])) then
                    local b = newTile(grid, m, onChange)
                    s.search(m[2], b, m[3])
                    tiles[#tiles + 1], tiles[m[1] or m[4]] = b, b
                    group[#group + 1] = b
                end
            end
        end
        if #group > 0 then
            group.head = Theme:Text(grid, Theme.fs.micro, C.dimmer, "labelBold")
            group.head:SetText(Theme.Upper(L(g.name)))
            groups[#groups + 1] = group
        end
    end
    function grid:FitWidth(w)
        local cols = math.max(1, math.floor((w + GAP) / (TILE_W + GAP)))
        local tw, y = math.floor((w - (cols - 1) * GAP) / cols), 0
        local had = pictures
        pictures = cols > 1
        local th = TILE_H + (pictures and PICTURE_H or 0)
        for _, group in ipairs(groups) do
            group.head:SetPoint("TOPLEFT", 0, -y - 4)
            y = y + HEAD_H
            for i, b in ipairs(group) do
                b:SetSize(tw, th)
                b.picture:SetShown(pictures)
                b:SetPoint("TOPLEFT", ((i - 1) % cols) * (tw + GAP), -y - math.floor((i - 1) / cols) * (th + GAP))
            end
            y = y + math.ceil(#group / cols) * (th + GAP) + 4
        end
        self:SetWidth(w)
        height = y
        if pictures and not had then redraw() end
    end
    function grid:DynHeight() return height end
    function grid:Refresh()
        for _, b in ipairs(tiles) do b:Refresh() end
        redraw()
    end
    grid:FitWidth(s.inner)
    grid:SetHeight(height)
    f.tiles = tiles
    return grid
end

-- "3 Seiten geändert · 2 Hinweise" under the tiles; each part leads to its section below.
local CHANGED, NOTICES = "Geändert gegenüber der Vorgabe", "Hinweise"
local function summary(f)
    local line = CreateFrame("Frame", nil, f)
    line:SetSize(300, 22)
    line.minWidth = 0
    local changed = ns.FlatSheet.Link(line, function() f.ShowSection(CHANGED) end)
    local dot = Theme:Text(line, nil, C.dimmer, "hint")
    local notices = ns.FlatSheet.Link(line, function() f.ShowSection(NOTICES) end)
    changed:SetPoint("LEFT", 0, 0)
    dot:SetPoint("LEFT", changed, "RIGHT", 6, 0)
    dot:SetText("·")
    notices:SetPoint("LEFT", dot, "RIGHT", 6, 0)
    changed:Show()
    notices:Show()
    line.changed, line.notices = changed, notices  -- tests
    function line:Count()
        local n, m = 0, #P.Notices()
        for _, count in pairs(ns.ChangedList.counts) do if count > 0 then n = n + 1 end end
        changed:SetText(n == 1 and L("1 Seite geändert") or L("%d Seiten geändert"):format(n))
        notices:SetText(m == 1 and L("1 Hinweis") or L("%d Hinweise"):format(m))
    end
    return line
end

local function noticeList(s, f)
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(s.inner, 24)
    box.minWidth = 470
    local rows, n = {}, 0
    local none = Theme:Text(box, nil, C.dimmer, "hint")
    none:SetPoint("TOPLEFT", 0, -2)
    none:SetText(L("Nichts wartet auf dich."))
    function box:FitWidth(w) self:SetWidth(w) end
    function box:DynHeight() return math.max(24, n * (NOTICE_H + 6)) end
    function box:Refresh()
        local list, was = P.Notices(), n
        n = #list
        for i, e in ipairs(list) do
            local row = rows[i] or newNotice(box, i)
            rows[i] = row
            row.text:SetText(e[1])
            row.sub:SetText(e[2])
            row.button.label:SetText(L(e[3]) .. (e[3] == "Öffnen" and " ›" or ""))
            row.button:SetHot(e[4] == ReloadUI)  -- the page's one hot button
            row.onClick = e[4]
            row:Show()
        end
        for i = n + 1, #rows do rows[i]:Hide() end
        none:SetShown(n == 0)
        if n ~= was and f.laidOut then f.Relayout() end
    end
    f.notices = rows
    return box
end

function P.Build()
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    s.section("Elemente", "Klick öffnet die Seite")
    s.custom(tileGrid(s, f))
    f.summary = s.custom(summary(f))
    s.section(CHANGED, "Deine eigenen Werte, einzeln zurück")
    f.changed = s.custom(ns.ChangedList.Build(s, f))
    f.changed.flatCell.keep = true  -- stays under "Geändert"
    s.section(NOTICES, "Was auf ein Neuladen wartet, und was ein anderes Addon übernommen hat")
    s.custom(noticeList(s, f))
    s.watch({ Refresh = function() f.summary:Count() end })  -- after the list of changes has counted
    ns.FlatHead.Attach(s, f, { title = "Übersicht", reset = false, jump = false, preview = function(head) return headBar(s, f, head) end })
    f:HookScript("OnShow", function()
        -- A page built in the background changes only the counts, not the tiles.
        ns.ChangedList.Watch(function() return f:IsVisible() end, function()
            f.changed:Refresh()
            f.summary:Count()
        end)
    end)
    return s.finish()
end
