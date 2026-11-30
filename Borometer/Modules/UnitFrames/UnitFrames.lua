local _, ns = ...

-- Player, target and target-of-target frames (Blizzard_UnitFrame, Forever 1.60.1: Mainline layout
-- with Camelot overrides). The frames are secure unit buttons: only their look changes, never
-- position, size, visibility of the frame or its scripts; switches apply out of combat.
--   classColor  health in class colour. Blizzard paints the bar green in UnitFrameHealthBar_Update
--               (SetStatusBarColor); a post-hook recolours it. Unit identity can be secret in 12.x,
--               so a secret or non-player unit keeps Blizzard's colour.
--   portrait / name / level   shown or not (alpha; the frame keeps its layout).
--   style       Borometer frame: Blizzard's frame art (with the portrait ring) off, a plate under
--               the bars, a fine ring around the portrait, Borometer type.
local M = ns:NewModule("UnitFrames")
ns.UnitFrames = M
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("unitframes", {
    style = true,
    player = { classColor = true, portrait = true, name = true, level = true },
    target = { classColor = true, portrait = true, name = true, level = true },
    tot = { classColor = true, portrait = true, name = true },
})

local function cfg() return ns.Config:Get("unitframes") end

-- Resolves the parts of one frame; every lookup guarded.
local function parts(key)
    if key == "player" then
        local f = PlayerFrame
        if not Skin.IsWidget(f) then return end
        local box = f.PlayerFrameContainer or {}
        local main = f.PlayerFrameContent and f.PlayerFrameContent.PlayerFrameContentMain or {}
        local bars = main.HealthBarsContainer or {}
        return { unit = "player", frame = f, portrait = box.PlayerPortrait, art = box.FrameTexture,
            flash = box.FrameFlash, status = main.StatusTexture, main = main, healthBox = bars,
            health = bars.HealthBar, mana = Skin.IsWidget(main.ManaBarArea) and main.ManaBarArea.ManaBar or nil,
            name = PlayerName, level = PlayerLevelText, levelBg = main.LevelBackgroundCircle }
    elseif key == "target" then
        local f = TargetFrame
        if not Skin.IsWidget(f) then return end
        local box = f.TargetFrameContainer or {}
        local main = f.TargetFrameContent and f.TargetFrameContent.TargetFrameContentMain or {}
        local bars = main.HealthBarsContainer or {}
        return { unit = "target", frame = f, portrait = box.Portrait, art = box.FrameTexture,
            flash = box.Flash, main = main, healthBox = bars, health = bars.HealthBar, mana = main.ManaBar,
            name = main.Name, level = main.LevelText, levelBg = main.LevelBackgroundCircle }
    elseif key == "tot" then
        local f = TargetFrame and TargetFrame.totFrame
        if not Skin.IsWidget(f) then return end
        return { unit = "targettarget", frame = f, portrait = f.Portrait, art = f.FrameTexture, main = f,
            healthBox = f.HealthBar, health = f.HealthBar, mana = f.ManaBar, name = f.Name }
    end
end

local KEYS = { "player", "target", "tot" }

local function classColor(unit)
    if unit ~= "player" then
        local isPlayer = UnitIsPlayer(unit)
        if ns.IsSecret(isPlayer) or not isPlayer then return nil end
    end
    local _, class = UnitClass(unit)
    if not class or ns.IsSecret(class) then return nil end
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and { c.r, c.g, c.b }
end

-- After Blizzard's own SetStatusBarColor: the bar texture is an atlas (green by default), so it is
-- desaturated and tinted. Without a class colour the texture goes back to Blizzard's state.
local function paintHealth(key)
    local p = parts(key)
    if not p or not Skin.IsWidget(p.health) then return end
    local tex = p.health:GetStatusBarTexture()
    if not Skin.IsWidget(tex) then return end
    local c = cfg()[key].classColor and classColor(p.unit)
    if c then
        tex:SetDesaturated(true)
        tex:SetVertexColor(c[1], c[2], c[3])
    else
        tex:SetDesaturated(false)
    end
end

local hooked = {}
local decorated = {}

local function hookHealth(key, p)
    if hooked[key] or not Skin.IsWidget(p.health) then return end
    hooked[key] = true
    hooksecurefunc(p.health, "SetStatusBarColor", function() paintHealth(key) end)
end

-- Borometer frame: plate under the bars, ring around the portrait. Built once per frame.
local function decorate(key, p)
    if decorated[key] then return decorated[key] end
    local d = {}
    if Skin.IsWidget(p.main) and Skin.IsWidget(p.healthBox) then
        local bottom = Skin.IsWidget(p.mana) and p.mana or p.healthBox
        local plate = Theme:Plate(p.main, { anchor = p.healthBox, fill = C.pitch, alpha = 0.85, ring = C.hairStrong })
        plate.fill:ClearAllPoints()
        plate.fill:SetPoint("TOPLEFT", p.healthBox, "TOPLEFT", -2, 2)
        plate.fill:SetPoint("BOTTOMRIGHT", bottom, "BOTTOMRIGHT", 2, -2)
        d.plate = plate
    end
    if Skin.IsWidget(p.portrait) and Skin.IsWidget(p.frame) then
        local ring = p.frame:CreateTexture(nil, "OVERLAY")
        ring:SetTexture(Theme.ring)
        ring:SetPoint("TOPLEFT", p.portrait, "TOPLEFT", -6, 6)
        ring:SetPoint("BOTTOMRIGHT", p.portrait, "BOTTOMRIGHT", 6, -6)
        local r = C.ridge
        ring:SetVertexColor(r[1], r[2], r[3], 1)
        d.ring = ring
    end
    decorated[key] = d
    return d
end

local function alpha(region, shown)
    if Skin.IsWidget(region) then region:SetAlpha(shown and 1 or 0) end
end

local function applyFrame(key)
    local p = parts(key)
    if not p then return end
    local o, all = cfg()[key], cfg()
    hookHealth(key, p)
    local d = decorate(key, p)
    local style = all.style

    alpha(p.art, not style)
    alpha(p.flash, not style)
    alpha(p.status, not style)
    if d.plate then d.plate:SetShown(style) end
    alpha(p.portrait, o.portrait)
    if d.ring then d.ring:SetShown(style and o.portrait) end
    alpha(p.name, o.name)
    if o.level ~= nil then
        alpha(p.level, o.level)
        alpha(p.levelBg, o.level and not style)
    end
    if style then
        if Skin.IsWidget(p.name) then Skin.Font(p.name, "labelBold", C.text) end
        if Skin.IsWidget(p.level) then Skin.Font(p.level, "value", C.inkHi) end
    end
    paintHealth(key)
end

function M:Apply()
    ns.Combat:Defer(function()
        for _, key in ipairs(KEYS) do applyFrame(key) end
    end)
end

-- Colours change with the unit: new target, target's target, entering the world.
local function onUnitChange()
    for _, key in ipairs(KEYS) do paintHealth(key) end
end

local started = false
function M:OnEnable()
    if started then return end
    started = true
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, function() M:Apply() end)
    ns.Events:Register("PLAYER_TARGET_CHANGED", self, onUnitChange)
    ns.Events:Register("UNIT_TARGET", self, onUnitChange)
    self:Apply()
end

function M:OnDisable()
    ns.Debug.Print("UnitFrames: Ausschalten wirkt nach /reload.")
end
