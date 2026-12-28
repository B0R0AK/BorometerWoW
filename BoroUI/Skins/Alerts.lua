local _, ns = ...

-- Blizzard's alerts (achievement, criteria, loot won, money, new recipe) on BoroUI's plate.
-- Each alert is dressed after Blizzard's own set-up, through a post-hook on the system's set-up function.
-- Art goes by alpha or vertex alpha (the entry animation drives the alpha of glow and shine); nothing is
-- moved or resized, no field written, no script replaced.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local AL = {}
ns.AlertSkin = AL

local plates = setmetatable({}, { __mode = "k" })  -- alert -> plate

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end

-- Invisible whatever alpha the animation sets.
local function mute(tex)
    if isWidget(tex) and type(tex.SetVertexColor) == "function" then tex:SetVertexColor(0, 0, 0, 0) end
end

-- BoroUI's face at the size the text has; the colour stays Blizzard's unless one is given.
local function face(fs, file, color)
    if not isWidget(fs) or type(fs.SetFont) ~= "function" or type(fs.GetFont) ~= "function" then return end
    local _, size = fs:GetFont()
    if not ns.IsPlain(size) or type(size) ~= "number" or size <= 0 then size = Theme.fs.sm end
    fs:SetFont(file, size, Theme:Flags(""))
    if color then fs:SetTextColor(color[1], color[2], color[3], 1) end
end

-- The plate behind an alert; the old art had clear margins, so the plate is smaller than the frame.
local function card(f, left, top, right, bottom)
    local p = plates[f]
    if p then return p end
    local box = CreateFrame("Frame", nil, f)
    box:SetPoint("TOPLEFT", f, "TOPLEFT", left, -top)
    box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -right, bottom)
    -- Flat: a dark card with a fine ring, no shadow and no light edge.
    p = Theme:Plate(f, { anchor = box, radius = R.popover, grad = Theme.grad.lift1, alpha = 1, ring = C.hair,
        keepRing = true })
    plates[f] = p
    return p
end

-- A square icon with a fine edge instead of Blizzard's round frame.
local icons = setmetatable({}, { __mode = "k" })
local function icon(owner, tex)
    if not isWidget(tex) or type(tex.SetTexCoord) ~= "function" then return end
    -- A mask cuts a texture into a shape (here: round). The game refuses new tex coords on such an icon,
    -- so it stays as Blizzard made it.
    local masks = tex.GetNumMaskTextures and tex:GetNumMaskTextures()
    if type(masks) == "number" and masks > 0 then return end
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if icons[tex] then return end
    icons[tex] = Theme:Plate(owner, { anchor = tex, inset = -1, fill = C.comb, ring = C.hairStrong, keepRing = true,
        base = 3 })
end

local scratch = {}
-- Hides the nameless textures of a frame, except the listed ones.
local function strip(f, keep)
    local n = Skin.Collect(scratch, f:GetRegions())
    for i = 1, n do
        local r = scratch[i]
        if isWidget(r) and type(r.IsObjectType) == "function" and r:IsObjectType("Texture") and not keep[r]
            and not plates[f] then
            r:SetAlpha(0)
        end
    end
end

local DRESS = {}

function DRESS.achievement(f)
    if not plates[f] then
        Skin.Hide(f.Background)
        Skin.Hide(f.GuildBanner)
        Skin.Hide(f.GuildBorder)
        card(f, 4, 12, 4, 8)
    end
    mute(f.glow)
    mute(f.shine)
    face(f.Unlocked, Theme.body, C.dim)
    face(f.Name, Theme.bodyBold, C.text)
    face(f.GuildName, Theme.body, C.inkSoft)
    local ic = f.Icon
    if usable(ic) then
        Skin.Hide(ic.Overlay)
        mute(ic.Bling)
        icon(ic, ic.Texture)
    end
    -- Points are a number: gold, on Blizzard's shield.
    if usable(f.Shield) then face(f.Shield.Points, Theme.display, C.gold) end
end

function DRESS.criteria(f)
    if not plates[f] then
        Skin.Hide(f.Background)
        card(f, 22, 14, 6, 14)
    end
    mute(f.glow)
    mute(f.shine)
    face(f.Unlocked, Theme.body, C.dim)
    face(f.Name, Theme.bodyBold, C.text)
    local ic = f.Icon
    if usable(ic) then
        Skin.Hide(ic.Overlay)
        mute(ic.Bling)
        icon(ic, ic.Texture)
    end
end

function DRESS.loot(f)
    if not plates[f] then card(f, 12, 14, 12, 14) end
    -- Blizzard shows one of these per kind of loot; all of them go.
    Skin.Hide(f.Background)
    Skin.Hide(f.PvPBackground)
    Skin.Hide(f.RatedPvPBackground)
    Skin.Hide(f.BGAtlas)
    mute(f.glow)
    mute(f.shine)
    face(f.Label, Theme.body, C.dim)
    face(f.ItemName, Theme.bodyBold)  -- the colour is the item's quality
    face(f.RollValue, Theme.display, C.gold)
end

function DRESS.money(f)
    if not plates[f] then
        Skin.Hide(f.Background)
        Skin.Hide(f.IconBorder)
        card(f, 6, 8, 6, 8)
    end
    icon(f, f.Icon)
    face(f.Label, Theme.body, C.dim)
    face(f.Amount, Theme.display, C.gold)  -- a number: gold
end

local keep = {}
function DRESS.recipe(f)
    if not plates[f] then
        wipe(keep)
        if isWidget(f.Icon) then keep[f.Icon] = true end
        strip(f, keep)
        card(f, 8, 8, 8, 8)
    end
    mute(f.glow)
    mute(f.shine)
    icon(f, f.Icon)
    face(f.Title, Theme.body, C.dim)
    face(f.Name, Theme.bodyBold, C.text)
end

function AL.Dress(kind, f)
    if usable(f) and DRESS[kind] then DRESS[kind](f) end
end
function AL.Plate(f) return plates[f] end  -- tests

local SYSTEMS = {
    AchievementAlertSystem = "achievement", CriteriaAlertSystem = "criteria", LootAlertSystem = "loot",
    MoneyWonAlertSystem = "money", HonorAwardedAlertSystem = "money", NewRecipeLearnedAlertSystem = "recipe",
}
local hooked = {}

function AL.Hook()
    for name, kind in pairs(SYSTEMS) do
        local sys = rawget(_G, name)
        if type(sys) == "table" and type(sys.setUpFunction) == "function" and not hooked[sys] then
            hooked[sys] = true
            hooksecurefunc(sys, "setUpFunction", function(f)
                ns.Debug.Guard("Skin:Alerts", AL.Dress, kind, f)
            end)
        end
    end
end

Skin:Register("Alerts", nil, AL.Hook)
