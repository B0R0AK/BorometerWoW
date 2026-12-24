local _, ns = ...

-- Tooltips in BoroUI's look.
-- Limits: IsForbidden() first; no field, Mixin, script or per-tooltip hook in Blizzard's tables.
-- No line text is read, nothing secret is compared; per-tooltip state lives in weak tables.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

local T = {}
ns.TooltipSkin = T

-- edge: off | quiet; bar: track | below | off; anchor: blizzard | mouse | fixed; outline: key or "all"
-- band: the first line on a lighter strip, the item's or unit's colour as a line under it
-- lineGap: pixels between two lines while the band is on (Blizzard: 2)
ns.Config:Register("tooltips", { edge = "quiet", alpha = 0.97, scale = 1, font = true, size = 12, outline = "all",
    bar = "track", anchor = "blizzard", mouseGap = 12, combatHide = false, combatHideObjects = false, band = true, lineGap = 4 })
local function cfg() return ns.Config:Get("tooltips") end
T.Config = cfg

local plates = setmetatable({}, { __mode = "k" })    -- tooltip -> plate
local tracks = setmetatable({}, { __mode = "k" })    -- health bar -> its dark track
local headers = setmetatable({}, { __mode = "k" })   -- compare header -> plate
local scaled = setmetatable({}, { __mode = "k" })    -- tooltips whose scale BoroUI has set
local bands = setmetatable({}, { __mode = "k" })     -- tooltip -> its head band
T._plates, T._tracks, T._bands = plates, tracks, bands  -- tests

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

-- The unit's health bar: look and place only. Its value is secret; nothing is read from it.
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
    local p = plates[tooltip]
    if mode == "below" then
        bar:SetPoint("TOPLEFT", tooltip, "BOTTOMLEFT", 4, -3)
        bar:SetPoint("TOPRIGHT", tooltip, "BOTTOMRIGHT", -4, -3)
        bar:SetHeight(4)
    elseif cfg().band and p then
        -- With the head band the bar closes the plate: on its bottom edge, between the round corners.
        local inset = math.max(1, p.radius or 0)
        bar:SetPoint("BOTTOMLEFT", tooltip, "BOTTOMLEFT", inset, 1)
        bar:SetPoint("BOTTOMRIGHT", tooltip, "BOTTOMRIGHT", -inset, 1)
        bar:SetHeight(4)
    else
        bar:SetPoint("BOTTOMLEFT", tooltip, "BOTTOMLEFT", 9, 4)
        bar:SetPoint("BOTTOMRIGHT", tooltip, "BOTTOMRIGHT", -9, 4)
        bar:SetHeight(3)
    end
end
T.BLIZZARD_FILL = BLIZZARD_FILL

-- The head band: a lighter strip behind the first line and a thin line in its foot. BoroUI's own
-- textures, made once per tooltip. They hang on the tooltip only: hung on Blizzard's first line,
-- a recipe's tooltip flickered in the game (the name of the made item wrapped on every other refresh).
-- Blizzard puts the first line 10 px under the tooltip's top. The band ends with the first line;
-- the room under it is the tooltip's line spacing (`spacing` below).
local TEXT_TOP = 10
local probe  -- BoroUI's own hidden text: tells how high a line of the head font is
local function bandHeight(tooltip)
    local key = tooltip.textLeft1Font  -- Blizzard's name of the font of this tooltip's first line
    local font = rawget(_G, plain(key) and type(key) == "string" and key or "GameTooltipHeaderText")
    local o = cfg()
    local line = o.font and math.max(9, (tonumber(o.size) or 12) + 2) or 14
    if type(font) == "table" then
        probe = probe or CreateFrame("Frame"):CreateFontString()
        probe:SetFontObject(font)
        local h = probe:GetLineHeight()
        if plain(h) and type(h) == "number" and h > 0 then line = h end
    end
    return TEXT_TOP - 1 + math.floor(line + 0.5)  -- the strip starts 1 px under the tooltip's top
end
T.BandHeight = bandHeight  -- tests
local SHAPE_SIZE = 32  -- pixels of the corner pictures (Media/round9.tga)
local function buildBand(tooltip, line)
    local band = { parts = {}, name = line }
    local function tex(file)
        local t = tooltip:CreateTexture(nil, "BACKGROUND", nil, -4)
        t:SetTexture(file or Theme.bar)
        t:Hide()
        band.parts[#band.parts + 1] = t
        return t
    end
    -- One pixel inside the plate, so its ring stays visible. `box` is the whole strip and is
    -- never shown: the other parts and the health number hang on it.
    local radius = plates[tooltip].radius or 0
    local r = math.max(0, radius - 1)
    local box = tooltip:CreateTexture(nil, "BACKGROUND", nil, -4)
    box:Hide()
    box:SetPoint("TOPLEFT", tooltip, "TOPLEFT", 1, -1)
    box:SetPoint("TOPRIGHT", tooltip, "TOPRIGHT", -1, -1)
    band.box = box
    local body = tex()
    body:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -r)
    body:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
    if r > 0 then
        -- The top row: two corner cuts of the plate's own shape and a strip between them.
        local file, k = Theme.shape[radius].fill, radius / SHAPE_SIZE
        local left, right, mid = tex(file), tex(file), tex()
        left:SetSize(r, r)
        left:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
        left:SetTexCoord(0, k, 0, k)
        right:SetSize(r, r)
        right:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
        right:SetTexCoord(k, 0, 0, k)
        mid:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
        mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", 0, 0)
    end
    local rule = tooltip:CreateTexture(nil, "BACKGROUND", nil, -4)
    rule:SetTexture(Theme.bar)
    rule:Hide()
    rule:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)  -- inside the band's foot
    rule:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
    band.rule = rule
    return band
end

local RULE_ALPHA, UNIT_ALPHA = 0.7, 0.85  -- the coloured line is quiet, not a bar
-- Shows or hides the band. r, g, b: the colour of the line (plain numbers), nil for the quiet line.
-- strong: a unit's line, 2 px; an item's quality and the quiet line are 1 px.
local function setBand(tooltip, shown, r, g, b, strong)
    local band = bands[tooltip]
    if not band then
        local line = tooltip.TextLeft1
        if not shown or not usable(line) then return end
        band = buildBand(tooltip, line)
        bands[tooltip] = band
    end
    if shown then band.box:SetHeight(bandHeight(tooltip)) end
    band.rule:SetHeight(r and strong and 2 or 1)
    band.shown, band.colored = shown, shown and r ~= nil
    local fill, alpha = C.ridge, cfg().alpha
    for i = 1, #band.parts do
        local t = band.parts[i]
        t:SetVertexColor(fill[1], fill[2], fill[3], alpha)
        t:SetShown(shown)
    end
    band.rule:SetShown(shown)
    if not shown then return end
    if r then
        band.rule:SetVertexColor(r, g, b, strong and UNIT_ALPHA or RULE_ALPHA)
        -- The colour shows once, as the line: the name itself turns light.
        local ink = C.text
        band.name:SetTextColor(ink[1], ink[2], ink[3])
    else
        local quiet = C.hairStrong
        band.rule:SetVertexColor(quiet[1], quiet[2], quiet[3], quiet[4])
    end
end
-- The strip of a tooltip while its band shows (the health number sits on it), else nil.
function T.Band(tooltip)
    local band = bands[tooltip]
    return band and band.shown and band.box or nil
end
-- true while the band's line carries the unit's or item's colour.
function T.Colored(tooltip)
    local band = bands[tooltip]
    return band ~= nil and band.colored == true
end

-- Room between the lines: Blizzard's own setting of a tooltip (2 px when unset). The engine lays
-- the lines out with it, so no line is moved by BoroUI. Set only when it differs from the wish.
-- Called through pcall: a tooltip that refuses keeps Blizzard's spacing.
local spaced = setmetatable({}, { __mode = "k" })  -- tooltips whose line spacing BoroUI has set
local function spacing(tooltip)
    if type(tooltip.SetCustomLineSpacing) ~= "function" then return end
    local o = cfg()
    local want = o.band and math.max(2, math.min(8, tonumber(o.lineGap) or 4)) or nil
    if not want and not spaced[tooltip] then return end  -- never set by BoroUI: Blizzard's own
    if want then
        local now = tooltip:GetCustomLineSpacing()
        if plain(now) and now == want then return end
    end
    spaced[tooltip] = want and true or nil
    -- No value means Blizzard's default; should the client want a number, 2 is that default.
    if not pcall(tooltip.SetCustomLineSpacing, tooltip, want) and not want then tooltip:SetCustomLineSpacing(2) end
end

-- The label over a comparison tooltip: Blizzard's atlas goes, a small pitch plate stays.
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
        -- An embedded tooltip has no frame of its own: nothing to do.
        if embedded or tooltip.IsEmbedded == true then return end
        -- Once is enough: Blizzard never sets the NineSlice's alpha.
        nine:SetAlpha(0)
        p = Theme:Plate(tooltip, { radius = Theme.radius.popover, grad = Theme.grad.surfTip, ring = C.hairStrong,
            lit = true, keepRing = true, alpha = cfg().alpha })
        plates[tooltip] = p
        pcall(spacing, tooltip)
        styleBar(tooltip)
        styleHeader(tooltip)
        return
    end
    edge(tooltip)
    setBand(tooltip, false)
    -- Blizzard styles anew on every hide: what follows an open tooltip ends here.
    if T.OnReset then T.OnReset(tooltip) end
end

-- Every entry point runs guarded and silent; the last failure is kept for diagnosis.
local function safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then T.lastError = tostring(err) end
    return ok
end
function T.Style(tooltip, blizzardStyle, embedded) return safe(style, tooltip, blizzardStyle, embedded) end
Skin.StyleTooltip = T.Style  -- other tooltips with a NineSlice (SettingsTooltip, Skins/Settings.lua)

-- Fonts: Blizzard's three tooltip font objects carry every line. Never Anton here.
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

-- Tooltips styled at once, and the ones that take BoroUI's scale.
local NAMED = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1",
    "ItemRefShoppingTooltip2", "EmbeddedItemTooltip", "GameNoHeaderTooltip", "GameSmallHeaderTooltip",
    "BuffFrameTooltip", "LootHistoryExtraTooltip",
    -- Tooltip-like frames Blizzard's style function never reaches.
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
            pcall(spacing, tooltip)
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

-- Ring colour from Blizzard's tooltip data where it is plain; secret or missing: neutral.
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
    local o = cfg()
    pcall(spacing, tooltip)  -- only sets again should the client have dropped the value
    if o.band then
        -- Data added under lines that are already there (a reward under a quest): not the head.
        local info = type(tooltip.GetProcessingTooltipInfo) == "function" and tooltip:GetProcessingTooltipInfo()
        local append = type(info) == "table" and info.append
        -- A comparison tooltip is filled the same way, but there the item is the head.
        if plain(append) and append and not usable(tooltip.CompareHeader) then return end
    end
    local kind, types = data.type, Enum and Enum.TooltipDataType
    local r, g, b
    if types and plain(kind) and o.edge ~= "off" then
        if kind == types.Item then
            r, g, b = itemColor(data)
        elseif kind == types.Unit then
            r, g, b = unitColor(data)
        end
    end
    if not o.band then
        setBand(tooltip, false)
        return edge(tooltip, r, g, b)
    end
    -- The band needs a head and a body: a tooltip of one line stays a plain plate.
    local lines = data.lines
    edge(tooltip)
    setBand(tooltip, type(lines) == "table" and lines[2] ~= nil, r, g, b, types ~= nil and plain(kind) and kind == types.Unit)
end
local function reset(tooltip)
    edge(tooltip)
    setBand(tooltip, false)
end
function T.OnData(tooltip, data)
    -- A failure (a locked data table) falls back to the neutral plate.
    if not safe(onData, tooltip, data) then safe(reset, tooltip) end
end
-- Blizzard empties a tooltip: the band goes, the next data bring it back.
local function clear(tooltip)
    if bands[tooltip] and usable(tooltip) then setBand(tooltip, false) end
end
function T.Clear(tooltip) return safe(clear, tooltip) end

Skin:Register("Tooltips", nil, function()
    -- The one hook of the look: a post-hook on Blizzard's global style function.
    if type(SharedTooltip_SetBackdropStyle) == "function" then
        hooksecurefunc("SharedTooltip_SetBackdropStyle", T.Style)
    end
    -- GameTooltip calls this global whenever its lines are cleared.
    if type(SharedTooltip_ClearInsertedFrames) == "function" then
        hooksecurefunc("SharedTooltip_ClearInsertedFrames", T.Clear)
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
