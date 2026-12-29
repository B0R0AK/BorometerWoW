local _, ns = ...

-- Tooltips in BoroUI's look: a plate, a head line, the unit's health as a line under it.
-- Limits: IsForbidden() first; no field, Mixin, script or per-tooltip hook in Blizzard's tables.
-- No line text is read, nothing secret is compared; per-tooltip state lives in weak tables.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

local T = {}
ns.TooltipSkin = T

-- edge: off | quiet; bar: track | below | off; anchor: blizzard | mouse | fixed; outline: key or "all"
-- band: the head line. The first line carries a gold number at its right and a fine line under it
--       in the item's or unit's colour.
-- lineGap: pixels between two lines while the head line is on (Blizzard: 2)
-- design: plain | poster (the name on a slanted flag above a card without a ring, TooltipPoster.lua)
ns.Config:Register("tooltips", { edge = "quiet", alpha = 0.97, scale = 1, font = true, size = 11, outline = "all",
    bar = "track", anchor = "blizzard", mouseGap = 12, combatHide = false, combatHideObjects = false, band = true, lineGap = 2,
    design = "plain" })
local function cfg() return ns.Config:Get("tooltips") end
T.Config = cfg
function T.Poster() return cfg().design == "poster" end
-- Is there a head: the head line, or the flag of the design "Plakat".
function T.HasHead() return cfg().band or T.Poster() end

local plates = setmetatable({}, { __mode = "k" })    -- tooltip -> plate
local tracks = setmetatable({}, { __mode = "k" })    -- health bar -> its dark track
local headers = setmetatable({}, { __mode = "k" })   -- compare header -> plate
local scaled = setmetatable({}, { __mode = "k" })    -- tooltips whose scale BoroUI has set
T._plates, T._tracks = plates, tracks  -- the head's file and tests
function T.Styled(tooltip) return plates[tooltip] ~= nil end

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

T.Edge = edge

-- The unit's health bar: look and place only. Its value is secret (hidden from addons in combat);
-- nothing is read from it.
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
        track:SetVertexColor(c[1], c[2], c[3], 1)
        tracks[bar] = track
    end
    bar:SetAlpha(1)
    bar:SetStatusBarTexture(Theme.bar)
    bar:ClearAllPoints()
    local thick = 4
    if mode == "below" then
        bar:SetPoint("TOPLEFT", tooltip, "BOTTOMLEFT", 4, -3)
        bar:SetPoint("TOPRIGHT", tooltip, "BOTTOMRIGHT", -4, -3)
    elseif T.Poster() and T.PosterStrip(tooltip) then
        -- Under the flag, in the room between the first and the second line.
        local strip = T.PosterStrip(tooltip)
        thick = math.min(6, T.Gap())
        bar:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", -1, 0)
        bar:SetPoint("TOPRIGHT", strip, "BOTTOMRIGHT", 1, 0)
    elseif cfg().band and T.Rule(tooltip) then
        -- The health is the line under the head: the bar lies on BoroUI's own line, 2 px high.
        local rule = T.Rule(tooltip)
        bar:SetPoint("TOPLEFT", rule, "TOPLEFT", 0, 0)
        bar:SetPoint("TOPRIGHT", rule, "TOPRIGHT", 0, 0)
        thick = 2
    else
        bar:SetPoint("BOTTOMLEFT", tooltip, "BOTTOMLEFT", 9, 4)
        bar:SetPoint("BOTTOMRIGHT", tooltip, "BOTTOMRIGHT", -9, 4)
        thick = 2
    end
    bar:SetHeight(thick)
    T.PosterBar(bar, track, thick)
end
T.BLIZZARD_FILL = BLIZZARD_FILL
T.StyleBar = styleBar

-- Pixels between two lines: the setting with a head, else Blizzard's 2. "Plakat" needs 4: the health
-- has its place there.
local function gap()
    if not T.HasHead() then return 2 end
    return math.max(T.Poster() and 4 or 2, math.min(8, tonumber(cfg().lineGap) or 2))
end

T.Gap = gap

-- Room between the lines: Blizzard's own setting of a tooltip (2 px when unset). The engine lays
-- the lines out with it, so no line is moved by BoroUI. Set only when it differs from the wish.
-- Called through pcall: a tooltip that refuses keeps Blizzard's spacing.
local spaced = setmetatable({}, { __mode = "k" })  -- tooltips whose line spacing BoroUI has set
local function spacing(tooltip)
    if type(tooltip.SetCustomLineSpacing) ~= "function" then return end
    local want = T.HasHead() and gap() or nil
    if not want and not spaced[tooltip] then return end  -- never set by BoroUI: Blizzard's own
    if want then
        local now = tooltip:GetCustomLineSpacing()
        if plain(now) and now == want then return end
    end
    spaced[tooltip] = want and true or nil
    -- No value means Blizzard's default; should the client want a number, 2 is that default.
    if not pcall(tooltip.SetCustomLineSpacing, tooltip, want) and not want then tooltip:SetCustomLineSpacing(2) end
end

T.Spacing = spacing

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
        p = Theme:Plate(tooltip, { radius = Theme.radius.nest, grad = Theme.grad.surfTip, ring = C.hairStrong,
            lit = true, keepRing = true, alpha = cfg().alpha })
        plates[tooltip] = p
        pcall(spacing, tooltip)
        T.PosterApply(tooltip)
        styleBar(tooltip)
        styleHeader(tooltip)
        return
    end
    edge(tooltip)
    T.SetHead(tooltip, false)
    -- Blizzard styles anew on every hide: what follows an open tooltip ends here.
    if T.OnReset then T.OnReset(tooltip) end
end

-- Every entry point runs guarded and silent; the last failure is kept for diagnosis.
local function safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then T.lastError = tostring(err) end
    return ok
end
T.Safe = safe
function T.Style(tooltip, blizzardStyle, embedded) return safe(style, tooltip, blizzardStyle, embedded) end
Skin.StyleTooltip = T.Style  -- other tooltips with a NineSlice (SettingsTooltip, Skins/Settings.lua)

-- Fonts: Blizzard's three tooltip font objects carry every line. Never Anton here; only "Plakat" sets
-- the first line larger and in capitals: that font draws small letters as capitals.
local FONTS = { { "GameTooltipHeaderText", "bodyBold", 2 }, { "GameTooltipText", "body", 0 },
    { "GameTooltipTextSmall", "body", -2 } }
local function fonts()
    local o = cfg()
    if not o.font then return end
    local key = o.outline ~= "all" and o.outline or nil
    for i, e in ipairs(FONTS) do
        local f = rawget(_G, e[1])
        local face, more = Theme[e[2]] or Theme.body, e[3]
        if i == 1 and T.Poster() then face, more = Theme.caps, T.POSTER_MORE end
        if type(f) == "table" and type(f.SetFont) == "function" then
            Theme:ApplyOutline(f, face, math.max(9, (tonumber(o.size) or 12) + more), key, "", 1)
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
    fonts()  -- first: the head is as high as a line of its font
    for tooltip, p in pairs(plates) do
        if usable(tooltip) then
            p:SetFill(Theme.grad.surfTip, o.alpha)
            T.PosterApply(tooltip)
            styleBar(tooltip)
            pcall(spacing, tooltip)
        end
    end
    local value = math.max(0.6, math.min(1.6, tonumber(o.scale) or 1))
    for name in pairs(SCALED) do
        local tooltip = rawget(_G, name)
        if plates[tooltip] and usable(tooltip) then scale(tooltip, value) end
    end
    if T.ApplyPlace then T.ApplyPlace() end
end
function T.Apply()
    if not Skin:IsApplied("Tooltips") then return end
    return safe(apply)
end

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
