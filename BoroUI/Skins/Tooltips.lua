local _, ns = ...

-- Tooltips in BoroUI's look (redesign 02.12.2026, wish: "die Tooltips redesignen"; DESIGN.md,
-- Tooltips: surf-tip gradient, 9 px corners, a floating ring, the gold light edge).
--
-- Tooltips are the touchiest place of the 12.x UI next to the world map: they show secret values
-- in combat, GameTooltip takes part in secure paths, and some tooltips are forbidden to addons.
-- The limits of this file (and Skins/TooltipPlace.lua):
--   * a tooltip is asked IsForbidden() before anything else; a forbidden one is never touched, and
--     NamePlateTooltip, AuraButtonTooltip and PrivateAurasTooltip are left out by identity;
--   * no field in Blizzard's tables, no Mixin, no HookScript, no SetScript, no hook on a method of
--     a single tooltip (the old hook on NineSlice.SetBorderColor is gone: this client never calls
--     it on a tooltip, and it wrote the hook into Blizzard's NineSlice table);
--   * no line text is read, nothing is compared that can be secret;
--   * what BoroUI keeps per tooltip lives in weak tables of this file.
-- The look holds with one global post-hook (SharedTooltip_SetBackdropStyle: Blizzard runs it on
-- load, on every hide and for every data tooltip with a style) for tooltips made later and to put
-- the ring back to neutral; fonts go through Blizzard's three tooltip font objects, never per
-- line; colours of the ring come from Blizzard's TooltipDataProcessor (post call, made for addons).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

local T = {}
ns.TooltipSkin = T

-- edge: off | quiet (quality of an item, class or reaction of a unit on the ring)
-- bar: track (a fine trace inside the plate) | below (under the tooltip, where Blizzard has it) | off
-- anchor: blizzard | mouse | fixed (Skins/TooltipPlace.lua); outline: a key of Look.OUTLINE_LIST or "all"
ns.Config:Register("tooltips", { edge = "quiet", alpha = 0.97, scale = 1, font = true, size = 12, outline = "all",
    bar = "track", anchor = "blizzard", mouseGap = 12, combatHide = false, combatHideObjects = false })
local function cfg() return ns.Config:Get("tooltips") end
T.Config = cfg

local plates = setmetatable({}, { __mode = "k" })    -- tooltip -> plate
local tracks = setmetatable({}, { __mode = "k" })    -- health bar -> its dark track
local headers = setmetatable({}, { __mode = "k" })   -- compare header -> plate
local scaled = setmetatable({}, { __mode = "k" })    -- tooltips whose scale BoroUI has set
T._plates, T._tracks = plates, tracks  -- tests

-- Never touched, whatever they answer. Compared by identity only.
local SKIP = { "NamePlateTooltip", "AuraButtonTooltip", "PrivateAurasTooltip" }
local function skipped(obj)
    for i = 1, #SKIP do
        if rawget(_G, SKIP[i]) == obj then return true end
    end
    return false
end

-- A table BoroUI may work with: IsForbidden() is the only question a forbidden object answers.
local function isForbidden(obj) return obj:IsForbidden() end
local function usable(obj)
    if type(obj) ~= "table" or skipped(obj) then return false end
    local ok, forbidden = pcall(isForbidden, obj)
    return ok and not forbidden
end
T.Usable = usable

local ringColor = { 0, 0, 0, 1 }
-- The ring of a tooltip: a colour (plain numbers) or nil for the quiet neutral ring.
local function edge(tooltip, r, g, b)
    local p = plates[tooltip]
    if not p then return end
    if r and cfg().edge ~= "off" then
        ringColor[1], ringColor[2], ringColor[3] = r, g, b
        p:SetRing(ringColor, 0.85)
    else
        p:SetRing(C.hairStrong)
    end
end

-- The unit's health bar (GameTooltipTemplate.StatusBar): look and place only. Blizzard feeds it a
-- secret percentage and colours it itself (HealthBar_OnValueChanged); nothing is read from it.
local BLIZZARD_FILL = "Interface\\TargetingFrame\\UI-TargetingFrame-BarFill"
local function styleBar(tooltip)
    local bar = tooltip.StatusBar
    if not usable(bar) or type(bar.SetStatusBarTexture) ~= "function" then return end
    local mode = cfg().bar
    if mode == "off" then
        bar:SetAlpha(0)
        return
    end
    local track = tracks[bar]
    if not track then
        track = bar:CreateTexture(nil, "BACKGROUND")
        track:SetTexture(Theme.bar)
        track:SetAllPoints(bar)
        local c = C.wellDeep
        track:SetVertexColor(c[1], c[2], c[3], 0.6)
        tracks[bar] = track
    end
    bar:SetAlpha(1)
    bar:SetStatusBarTexture(Theme.bar)
    bar:ClearAllPoints()
    if mode == "below" then
        bar:SetPoint("TOPLEFT", tooltip, "BOTTOMLEFT", 4, -3)
        bar:SetPoint("TOPRIGHT", tooltip, "BOTTOMRIGHT", -4, -3)
        bar:SetHeight(4)
    else
        bar:SetPoint("BOTTOMLEFT", tooltip, "BOTTOMLEFT", 9, 4)
        bar:SetPoint("BOTTOMRIGHT", tooltip, "BOTTOMRIGHT", -9, 4)
        bar:SetHeight(3)
    end
end
T.BLIZZARD_FILL = BLIZZARD_FILL

-- The label over a comparison tooltip ("Currently Equipped"): Blizzard's atlas goes, a small
-- pitch plate stays. The text is Blizzard's (GameTooltipText, so BoroUI's font).
local function styleHeader(tooltip)
    local h = tooltip.CompareHeader
    if not usable(h) or headers[h] then return end
    Skin.StripTextures(h)
    headers[h] = Theme:Plate(h, { radius = Theme.radius.control, fill = C.pitch, ring = C.hairStrong, keepRing = true,
        alpha = 0.94 })
end

local function style(tooltip, _, embedded)
    if not usable(tooltip) then return end
    local nine = tooltip.NineSlice
    if not usable(nine) then return end
    local p = plates[tooltip]
    if not p then
        -- An embedded tooltip (reward inside another tooltip) has no frame of its own; Blizzard
        -- hides its NineSlice. Nothing to do there.
        if embedded or tooltip.IsEmbedded == true then return end
        -- Once is enough: Blizzard's style function re-applies the layout and shows the NineSlice
        -- again, but never sets its alpha (SharedTooltipTemplates.lua, NineSlice.lua).
        nine:SetAlpha(0)
        p = Theme:Plate(tooltip, { radius = Theme.radius.popover, grad = Theme.grad.surfTip, ring = C.hairStrong,
            lit = true, keepRing = true, alpha = cfg().alpha })
        plates[tooltip] = p
        styleBar(tooltip)
        styleHeader(tooltip)
        return
    end
    edge(tooltip)
    -- Blizzard styles anew on every hide: what follows an open tooltip ends here
    -- (Modules/Tooltips/Health.lua sets the callback).
    if T.OnReset then T.OnReset(tooltip) end
end

-- Every entry point runs guarded and silent: a tooltip that turns out locked after all must not
-- raise an error on every show (reported 02.12.2026 from Media/Plate.lua). The last failure is
-- kept for /boro diagnosis.
local function safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then T.lastError = tostring(err) end
    return ok
end
function T.Style(tooltip, blizzardStyle, embedded) return safe(style, tooltip, blizzardStyle, embedded) end
Skin.StyleTooltip = T.Style  -- other tooltips with a NineSlice (SettingsTooltip, Skins/Settings.lua)

-- Fonts: Blizzard's three tooltip font objects carry every line of every tooltip (the lines
-- inherit them, SharedTooltipTemplates.xml). Head a little larger and semibold, never Anton
-- (item and unit names run long; Anton is for numbers and heads on plates).
local FONTS = { { "GameTooltipHeaderText", "bodyBold", 2 }, { "GameTooltipText", "body", 0 },
    { "GameTooltipTextSmall", "body", -2 } }
local function fonts()
    local o = cfg()
    if not o.font then return end
    local key = o.outline ~= "all" and o.outline or nil
    for _, e in ipairs(FONTS) do
        local f = rawget(_G, e[1])
        if type(f) == "table" and type(f.SetFont) == "function" then
            Theme:ApplyOutline(f, Theme[e[2]] or Theme.body, math.max(9, (tonumber(o.size) or 12) + e[3]), key, "", 1)
        end
    end
end
function T.Fonts() return safe(fonts) end

-- Tooltips styled at once (the others follow on their first hide through the global hook), and
-- the ones that take BoroUI's scale: only the free-standing ones on UIParent.
local NAMED = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1",
    "ItemRefShoppingTooltip2", "EmbeddedItemTooltip", "GameNoHeaderTooltip", "GameSmallHeaderTooltip",
    "BuffFrameTooltip", "LootHistoryExtraTooltip",
    -- Tooltip-like frames of TooltipBackdropTemplate (a NineSlice, no shared tooltip template, so
    -- Blizzard's style function never reaches them): friends list, party buffs, group browser.
    "FriendsTooltip", "PartyMemberBuffTooltip", "LFGBrowseSearchEntryTooltip" }
T.NAMED = NAMED  -- tests
local SCALED = { GameTooltip = true, ItemRefTooltip = true, ShoppingTooltip1 = true, ShoppingTooltip2 = true,
    ItemRefShoppingTooltip1 = true, ItemRefShoppingTooltip2 = true }

local function scale(tooltip, value)
    -- Left alone until the setting leaves 1; afterwards it follows the setting.
    if value == 1 and not scaled[tooltip] then return end
    scaled[tooltip] = true
    tooltip:SetScale(value)
end

-- Settings to the tooltips BoroUI has styled: opacity, ring, health bar, scale, fonts. Live.
local function apply()
    local o = cfg()
    for tooltip, p in pairs(plates) do
        if usable(tooltip) then
            p:SetFill(Theme.grad.surfTip, o.alpha)
            styleBar(tooltip)
        end
    end
    local value = math.max(0.6, math.min(1.6, tonumber(o.scale) or 1))
    for name in pairs(SCALED) do
        local tooltip = rawget(_G, name)
        if plates[tooltip] and usable(tooltip) then scale(tooltip, value) end
    end
    fonts()
    if T.ApplyPlace then T.ApplyPlace() end
end
function T.Apply()
    if not Skin:IsApplied("Tooltips") then return end
    return safe(apply)
end

-- Colour of the ring from Blizzard's tooltip data, where it is plain: the item's quality (from
-- uncommon up) or the unit's class (players) or selection colour (everything else). A secret or
-- missing value means the neutral ring.
local function itemColor(data)
    local get = C_Item and C_Item.GetItemQualityByID
    local info = plain(data.hyperlink) and data.hyperlink or data.id
    if not get or not plain(info) then return end
    local quality = get(info)
    if not plain(quality) or type(quality) ~= "number" or quality < 2 then return end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if c then return c.r, c.g, c.b end
end

local function unitColor(data)
    local guid = data.guid
    if not plain(guid) or type(UnitTokenFromGUID) ~= "function" then return end
    local unit = UnitTokenFromGUID(guid)
    if not plain(unit) then return end
    local isPlayer = UnitIsPlayer(unit)
    if not plain(isPlayer) then return end
    if isPlayer then
        local class = UnitClassBase and UnitClassBase(unit)
        local c = plain(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then return c.r, c.g, c.b end
        return
    end
    if type(UnitSelectionColor) ~= "function" then return end
    local r, g, b = UnitSelectionColor(unit)
    if plain(r) and plain(g) and plain(b) then return r, g, b end
end

local function onData(tooltip, data)
    if not usable(tooltip) or not plates[tooltip] or type(data) ~= "table" then return end
    local kind, types = data.type, Enum and Enum.TooltipDataType
    local r, g, b
    if types and plain(kind) and cfg().edge ~= "off" then
        if kind == types.Item then
            r, g, b = itemColor(data)
        elseif kind == types.Unit then
            r, g, b = unitColor(data)
        end
    end
    edge(tooltip, r, g, b)
end
function T.OnData(tooltip, data)
    -- A failure (a locked data table) falls back to the neutral ring.
    if not safe(onData, tooltip, data) then safe(edge, tooltip) end
end

Skin:Register("Tooltips", nil, function()
    -- The one hook of the look: a post-hook on Blizzard's global style function. It runs for every
    -- tooltip of the shared template (also ones made later by Blizzard or addons) and on every
    -- hide, which is where the ring goes back to neutral.
    if type(SharedTooltip_SetBackdropStyle) == "function" then
        hooksecurefunc("SharedTooltip_SetBackdropStyle", T.Style)
    end
    for _, name in ipairs(NAMED) do T.Style(rawget(_G, name)) end
    -- ItemRefTooltip (clicked links): the close button as the quiet "×", without a hook.
    local ref = rawget(_G, "ItemRefTooltip")
    local parts = ns.EditModeSkin and ns.EditModeSkin.Parts
    if parts and usable(ref) and usable(ref.CloseButton) then
        safe(parts.Close, ref.CloseButton)
        -- Once, into the plate's corner (Blizzard has it 2 px outside its own frame).
        ref.CloseButton:ClearAllPoints()
        ref.CloseButton:SetPoint("TOPRIGHT", ref, "TOPRIGHT", -1, -1)
    end
    local P, types = rawget(_G, "TooltipDataProcessor"), Enum and Enum.TooltipDataType
    if P and P.AddTooltipPostCall and P.AllTypes and types then
        P.AddTooltipPostCall(P.AllTypes, T.OnData)
    end
    if T.InstallPlace then T.InstallPlace() end
    safe(apply)
end)
