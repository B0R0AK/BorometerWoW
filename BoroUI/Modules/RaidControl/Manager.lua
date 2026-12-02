local _, ns = ...

-- The look of Blizzard's group manager (CompactRaidFrameManager, Forever 1.60.1:
-- Blizzard_CompactRaidFrames/Mainline, loaded for Camelot through [Family]); redesign 02.12.2026.
-- It is the card under BoroUI's group button (RaidControl.lua). Its content stays Blizzard's: the
-- flow container lays the rows out again on every group change (CompactRaidFrameManager_
-- UpdateOptionsFlowContainer), so nothing is moved, sized, shown or hidden here.
-- In Forever the marker buttons are plain buttons that call SetRaidTarget and PlaceRaidMarker
-- from their own OnClick; a value BoroUI wrote where that code reads would taint the click. So,
-- like the action bars: no field in the manager's tables, no hooksecurefunc, no HookScript, no
-- SetScript, none of Blizzard's Lua functions called. Only textures on Blizzard's frames and widget
-- calls on their regions. (Before: the generic window scan with its script hooks and a
-- hooksecurefunc on CompactRaidFrameManager_UpdateOptionsFlowContainer.)
-- What Blizzard changes later (atlases on hover, press and choice, the tab's font object, pooled
-- dividers) is followed by painting again: while the card is open, one frame after mouse presses
-- and after the group and target events (Skins/Panels.lua: PS.Watcher). Alpha, desaturation and
-- vertex colour survive Blizzard's SetAtlas.
--   card      BoroUI's plate with a head band; Blizzard's painted background off
--   head      title in Anton, the count in gold (a number), the info button in ash
--   tools     edit mode, settings, hidden mode, everyone assist, ready check, role poll, countdown,
--             difficulty: quiet tiles, the symbols in soft ink; "everyone is assistant" on = gold
--   markers   "Unit / Ground" as a segment switch (chosen bright, the other quiet); every marker
--             in a dark box without Blizzard's gold frame, the marker symbols keep their colours;
--             the ring turns gold where Blizzard shows a marker as set; remove and reset in ash
--   filters   role and group buttons of a raid in grey instead of gold
--   leave     quiet buttons (leaving is no main action)
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local RM = {}
ns.RaidManagerSkin = RM

local HEAD = 40   -- Blizzard's flow starts 48 px below the top; title and count stand above it
local TOOLS = { "editMode", "settings", "hiddenModeToggle", "everyoneIsAssistButton", "readyCheckButton",
    "rolePollButton", "countdownButton", "difficulty" }
-- Atlases with which Blizzard shows a marker as set (CRFManagerRaidIconButtonMixin:UpdateRaidIcon).
local SET = { ["GM-button-marker-selected"] = true, ["GM-button-marker-applied"] = true,
    ["GM-button-marker-appliedSelected"] = true }

local parts = setmetatable({}, { __mode = "k" })  -- Blizzard frame -> BoroUI's regions on it
local watcher

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end
local function manager()
    local m = rawget(_G, "CompactRaidFrameManager")
    return usable(m) and m or nil
end
local function tex(b, getter)
    local t = type(b[getter]) == "function" and b[getter](b)
    return usable(t) and type(t.SetAlpha) == "function" and t or nil
end

-- The pointer on one of Blizzard's buttons: its own highlight texture as a wash (the client shows it).
local function hover(b, inset)
    if type(b.SetHighlightTexture) ~= "function" then return end
    b:SetHighlightTexture(Theme.bar)
    local h = tex(b, "GetHighlightTexture")
    if not h then return end
    local w = C.pickWash
    h:SetVertexColor(w[1], w[2], w[3], 1)
    h:SetAlpha(w[4] or 0.18)
    h:SetBlendMode("BLEND")
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", b, "TOPLEFT", inset, -inset)
    h:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -inset, inset)
end

local function card(m)
    local p = parts[m]
    if not p then
        p = {}
        p.plate = Theme:Plate(m, { radius = R.popover, grad = Theme.grad.surfTip, ring = C.hairStrong, lit = true })
        p.band = m:CreateTexture(nil, "BACKGROUND", nil, -3)
        p.band:SetTexture(Theme.bar)
        p.band:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 0.45)
        p.band:SetPoint("TOPLEFT", m, "TOPLEFT", 1, -1)
        p.band:SetPoint("TOPRIGHT", m, "TOPRIGHT", -1, -1)
        p.band:SetHeight(HEAD)
        p.line = Theme:Hairline(m, p.band, "bottom", C.hairStrong)
        parts[m] = p
    end
    Skin.Hide(m.Background)  -- Blizzard sets the atlas again on every group change
    return p
end

local function head(d)
    Skin.Font(d.label, "headline", C.text)
    Skin.Font(d.memberCountLabel, "value", C.gold)
    -- For leaders Blizzard shows a mode dropdown on top of the title: the title gives way.
    local dd = d.ModeControlDropdown
    if isWidget(d.label) then d.label:SetAlpha(usable(dd) and dd:IsShown() and 0 or 1) end
    local info = rawget(_G, "CompactRaidFrameManagerDisplayFrameOptionsButton")
    if usable(info) and not parts[info] then
        parts[info] = true
        for _, r in ipairs({ info:GetRegions() }) do
            if usable(r) and type(r.SetDesaturated) == "function" then Skin.Tint(r, C.dim, true) end
        end
        for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do
            local t = tex(info, get)
            if t then Skin.Tint(t, C.dim, true) end
        end
    end
end

-- A tool of the manager: a quiet tile, its symbol in soft ink (Blizzard swaps the atlas for hover
-- and press; the tint stays), a wash under the pointer.
local function tool(b)
    if not usable(b) then return end
    if not parts[b] then
        parts[b] = { plate = Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, inset = -3 }) }
        hover(b, -3)
    end
    local n = tex(b, "GetNormalTexture")
    if n then Skin.Tint(n, C.inkSoft, true) end
    local on = tex(b, "GetCheckedTexture")
    if on then Skin.Tint(on, C.gold, true) end
end

local function dividers(m)
    for _, key in ipairs({ "dividerVerticalPool", "dividerHorizontalPool" }) do
        local pool = m[key]
        if type(pool) == "table" and type(pool.EnumerateActive) == "function" then
            for t in pool:EnumerateActive() do
                if usable(t) then Skin.Tint(t, C.hairStrong, true) end
            end
        end
    end
end

-- "Unit / Ground": Blizzard keeps the choice in raidMarkers.activeTab (read only) and sets the
-- tab's atlas and font object when it changes.
local function segment(tab, chosen)
    if not usable(tab) then return end
    local p = parts[tab]
    if not p then
        p = {}
        p.off = Theme:Plate(tab, { radius = R.nest, grad = Theme.grad.lift1, ring = C.hair, inset = 1 })
        p.on = Theme:Plate(tab, { radius = R.nest, grad = Theme.grad.surfOn, ring = C.ctlEdge, inset = 1, keepRing = true })
        parts[tab] = p
    end
    Skin.Hide(tex(tab, "GetNormalTexture"))
    p.on:SetShown(chosen)
    p.off:SetShown(not chosen)
    p.chosen = chosen
    -- Face and size of Blizzard's font object (it measures the tab's width with it), BoroUI's ink.
    if type(tab.SetNormalFontObject) == "function" and ns.PanelSkin then
        tab:SetNormalFontObject(ns.PanelSkin.FontCopy(chosen and "GameFontHighlightSmall" or "GameFontDisableSmall",
            chosen and "lite" or "dim"))
    end
end

local function marker(b, quiet)
    if not usable(b) then return end
    local p = parts[b]
    if not p then
        p = { plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = 2, keepRing = true }) }
        parts[b] = p
        hover(b, 3)
    end
    local bg = b.backgroundTexture
    if usable(bg) then
        bg:SetAlpha(0)  -- the gold frame; Blizzard only swaps its atlas
        local atlas = type(bg.GetAtlas) == "function" and bg:GetAtlas()
        local set = ns.IsPlain(atlas) and SET[atlas] == true
        if p.set ~= set then
            p.set = set
            p.plate:SetRing(set and C.gold or C.hairStrong)
        end
    end
    -- Remove and reset are tools, not markers: ash. Blizzard desaturates them itself when they are off.
    if quiet and usable(b.markerTexture) then
        local c = C.dim
        b.markerTexture:SetVertexColor(c[1], c[2], c[3], 1)
    end
end

local function markers(box)
    if not usable(box) then return end
    Skin.Hide(box.BG)
    if not parts[box] and usable(box.BG) then
        parts[box] = { well = Theme:Plate(box, { anchor = box.BG, radius = R.nest, fill = C.well, ring = C.hair }) }
    end
    local active = box.activeTab
    for _, tab in ipairs(type(box.Tabs) == "table" and box.Tabs or {}) do segment(tab, tab == active) end
    for i = 1, 8 do marker(box["raidMarker" .. i]) end
    marker(box.raidMarkerRemove, true)
    marker(box.raidMarkerReset, true)
end

-- Role and group filters of a raid: Blizzard's gold buttons in grey; which one is chosen still
-- shows through Blizzard's own atlas (selected is brighter).
local function filters(box)
    if not usable(box) then return end
    local list = { box.filterRoleTank, box.filterRoleHealer, box.filterRoleDamager }
    for _, b in ipairs(type(box.filterGroupButtons) == "table" and box.filterGroupButtons or {}) do list[#list + 1] = b end
    for _, b in ipairs(list) do
        if usable(b) then
            for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
                local t = tex(b, get)
                if t then Skin.Tint(t, C.inkSoft, true) end
            end
        end
    end
end

function RM.Paint()
    local m = manager()
    if not m then return end
    local Parts, CS = ns.EditModeSkin.Parts, ns.CharacterSkin
    card(m)
    dividers(m)
    local d = m.displayFrame
    if usable(d) then
        head(d)
        for _, key in ipairs(TOOLS) do tool(d[key]) end
        markers(d.raidMarkers)
        filters(d.filterOptions)
        Parts.Dropdown(d.ModeControlDropdown)
        Parts.Dropdown(d.RestrictPingsDropdown)
        Skin.Font(d.RestrictPingsLabel, "label", C.inkSoft)
    end
    CS.Button(rawget(_G, "CompactRaidFrameManagerLeavePartyButton"))
    CS.Button(rawget(_G, "CompactRaidFrameManagerLeaveInstanceGroupButton"))
    Parts.PaintInks()
end
function RM.Parts(f) return parts[f] end  -- tests

-- Skins the manager and follows it while it is open. Called once the manager exists.
function RM.Attach()
    local m = manager()
    if not m or watcher then return end
    watcher = ns.PanelSkin.Watcher("RaidManager", RM.Paint, { "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED",
        "RAID_TARGET_UPDATE", "PLAYER_TARGET_CHANGED", "PLAYER_ROLES_ASSIGNED", "PLAYER_DIFFICULTY_CHANGED" })
    ns.Debug.Guard("RaidManager", RM.Paint)
    -- The display frame shows while the manager is open (Expand shows it, Collapse hides it).
    watcher.Attach(usable(m.displayFrame) and m.displayFrame or m)
end
function RM.Watcher() return watcher end
-- The group button opened or closed the manager.
function RM.Refresh()
    if watcher then watcher.Later() end
end
