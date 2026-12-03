local _, ns = ...

-- Player, target and target-of-target frames (Blizzard_UnitFrame, Forever 1.60.1: Mainline layout
-- with Camelot overrides). The frames are secure unit buttons: only their look changes, never
-- position, size, visibility of the frame or its scripts; switches apply out of combat.
--   classColor  health in class colour. Blizzard paints the bar green in UnitFrameHealthBar_Update
--               (SetStatusBarColor); a post-hook recolours it. Unit identity can be secret in 12.x,
--               so a secret or non-player unit keeps Blizzard's colour (Borometer frame: reaction).
--   portrait / name / level   shown or not. Name and level are hidden with Hide plus hooks:
--               alpha alone did not hold (tested 30.11.2026: SetTextColor brings the text back).
--   style       Borometer frame: Blizzard's frame art, portrait ring and name background off; flat
--               bars on a dark plate that also holds the name row; the level as a small badge with
--               the number in gold (Glut-Regel: gold on numbers); a fine ring around the portrait.
local M = ns:NewModule("UnitFrames")
ns.UnitFrames = M
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("unitframes", {
    style = true,
    player = { classColor = true, portrait = true, name = true, level = true, text = true },
    target = { classColor = true, portrait = true, name = true, level = true, text = true },
    tot = { classColor = true, portrait = true, name = true },
    -- Added 30.11.2026 (wish: more settings):
    text = "blizzard",     -- health/power text: blizzard (Blizzard's setting) | numeric | percent | both | none
    textFont = "body", textSize = 10, textEdge = "outline",   -- a key of Look.OUTLINE_LIST, or "all"
    nameFont = "body", nameSize = 12.5,
    nameColor = "text",    -- text | class | accent
    barTexture = "flat",   -- flat | gradient | a LibSharedMedia status bar (Borometer frame)
    npcColor = "reaction", -- reaction | accent | blizzard
    powerColor = "borometer", -- borometer | blizzard
    plateAlpha = 1,
    borderColor = "hair",  -- hair | accent | class
    badge = true,          -- level as a badge (Borometer frame)
})

-- Blizzard's status text setting (CVar statusTextDisplay, account wide, also party frames).
local TEXT_CVAR = { numeric = "NUMERIC", percent = "PERCENT", both = "BOTH", none = "NONE" }

local function cfg() return ns.Config:Get("unitframes") end
local function style() return cfg().style end

-- Resolves the parts of one frame; every lookup guarded.
local function resolveParts(key)
    if key == "player" then
        local f = PlayerFrame
        if not Skin.IsWidget(f) then return end
        local box = f.PlayerFrameContainer or {}
        local main = f.PlayerFrameContent and f.PlayerFrameContent.PlayerFrameContentMain or {}
        local bars = main.HealthBarsContainer or {}
        return { unit = "player", frame = f, portrait = box.PlayerPortrait, art = box.FrameTexture,
            flash = box.FrameFlash, status = main.StatusTexture, main = main, healthBox = bars,
            health = bars.HealthBar, mana = Skin.IsWidget(main.ManaBarArea) and main.ManaBarArea.ManaBar or nil,
            name = PlayerName, level = PlayerLevelText, levelBg = main.LevelBackgroundCircle,
            hit = main.HitIndicator,
            texts = { bars.HealthBarText, bars.LeftText, bars.RightText,
                Skin.IsWidget(main.ManaBarArea) and Skin.IsWidget(main.ManaBarArea.ManaBar)
                    and main.ManaBarArea.ManaBar.ManaBarText or nil,
                Skin.IsWidget(main.ManaBarArea) and Skin.IsWidget(main.ManaBarArea.ManaBar)
                    and main.ManaBarArea.ManaBar.LeftText or nil,
                Skin.IsWidget(main.ManaBarArea) and Skin.IsWidget(main.ManaBarArea.ManaBar)
                    and main.ManaBarArea.ManaBar.RightText or nil },
            context = f.PlayerFrameContent and f.PlayerFrameContent.PlayerFrameContentContextual or {} }
    elseif key == "target" then
        local f = TargetFrame
        if not Skin.IsWidget(f) then return end
        local box = f.TargetFrameContainer or {}
        local main = f.TargetFrameContent and f.TargetFrameContent.TargetFrameContentMain or {}
        local bars = main.HealthBarsContainer or {}
        return { unit = "target", frame = f, portrait = box.Portrait, art = box.FrameTexture,
            flash = box.Flash, main = main, healthBox = bars, health = bars.HealthBar, mana = main.ManaBar,
            name = main.Name, level = main.LevelText, levelBg = main.LevelBackgroundCircle,
            nameBg = main.ReputationColor,
            texts = { bars.HealthBarText, bars.LeftText, bars.RightText,
                Skin.IsWidget(main.ManaBar) and main.ManaBar.ManaBarText or nil,
                Skin.IsWidget(main.ManaBar) and main.ManaBar.LeftText or nil,
                Skin.IsWidget(main.ManaBar) and main.ManaBar.RightText or nil } }
    elseif key == "tot" then
        local f = TargetFrame and TargetFrame.totFrame
        if not Skin.IsWidget(f) then return end
        return { unit = "targettarget", frame = f, portrait = f.Portrait, art = f.FrameTexture, main = f,
            healthBox = f.HealthBar, health = f.HealthBar, mana = f.ManaBar, name = f.Name }
    end
end

local KEYS = { "player", "target", "tot" }

-- Parts are resolved once and kept (performance review 01.12.2026: paint ran on every colour
-- hook and target change and built six tables each time); Apply and entering the world resolve
-- them again.
local partsCache = {}
local function parts(key)
    local p = partsCache[key]
    if p == nil then
        p = resolveParts(key) or false
        partsCache[key] = p
    end
    return p or nil
end
local function forgetParts() wipe(partsCache) end

-- Colour tables per class and power token, made once (no table per paint).
local classCache, powerCache = {}, {}
local function classTable(class)
    local t = classCache[class]
    if t == nil then
        local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        t = c and { c.r, c.g, c.b } or false
        classCache[class] = t
    end
    return t or nil
end

local function classColor(unit)
    if unit ~= "player" then
        local isPlayer = UnitIsPlayer(unit)
        if ns.IsSecret(isPlayer) or not isPlayer then return nil end
    end
    local _, class = UnitClass(unit)
    if not class or ns.IsSecret(class) then return nil end
    return classTable(class)
end

-- Borometer frame without class colour: the reaction in the theme's quiet tones.
local function reactionColor(unit)
    local r = UnitReaction and UnitReaction(unit, "player")
    if r == nil or ns.IsSecret(r) then return nil end
    if r <= 3 then return C.neg elseif r == 4 then return C.amber end
    return C.pos
end

-- Mana and other power: the common ones in quieter tones than Blizzard's pure blue and red
-- (tested 30.11.2026: pure blue next to the flat bars looked harsh), the rest in Blizzard's power
-- colours (PowerBarColor); unknown or secret: rest grey.
local POWER = {
    MANA = { 0.27, 0.50, 0.92 }, RAGE = { 0.80, 0.27, 0.22 }, ENERGY = { 0.90, 0.78, 0.35 },
    FOCUS = { 0.85, 0.52, 0.25 }, RUNIC_POWER = { 0.30, 0.72, 0.88 },
}
local function powerColor(unit)
    local _, token = UnitPowerType(unit)
    if token == nil or ns.IsSecret(token) then return Theme.seriesRest end
    if POWER[token] and cfg().powerColor ~= "blizzard" then return POWER[token] end
    local t = powerCache[token]
    if t == nil then
        local c = PowerBarColor and PowerBarColor[token]
        t = (type(c) == "table" and c.r) and { c.r, c.g, c.b } or false
        powerCache[token] = t
    end
    return t or Theme.seriesRest
end

-- Flat bar texture for the Borometer frame. Blizzard re-sets the texture (power type change,
-- classification), so SetStatusBarTexture is hooked; `busy` stops the hook from answering itself.
local busy = false
local function flatten(bar)
    if busy or not Skin.IsWidget(bar) then return end
    busy = true
    bar:SetStatusBarTexture(ns.Look and ns.Look:BarPath(cfg().barTexture) or Theme.bar)
    busy = false
end

-- Colours one bar after Blizzard's own SetStatusBarColor (r, g, b are Blizzard's, may be nil).
local gradLo, gradHi  -- reused colour objects for the gradient texture
local function paint(key, which, r, g, b)
    local p = parts(key)
    if not p then return end
    local bar = p[which]
    if not Skin.IsWidget(bar) then return end
    local tex = bar:GetStatusBarTexture()
    if not Skin.IsWidget(tex) then return end
    local grey = r ~= nil and not ns.IsSecret(r) and not ns.IsSecret(g) and not ns.IsSecret(b)
        and r == g and g == b and r < 0.9  -- tapped, offline
    local c
    local o = cfg()
    if which == "health" then
        c = o[key].classColor and classColor(p.unit)
        if not c and style() then
            if grey then c = C.catNormal
            elseif o.npcColor == "accent" then c = C.amber
            elseif o.npcColor == "blizzard" then
                if r ~= nil and not ns.IsSecret(r) then c = { r, g, b } else c = { 0, 0.8, 0.2 } end
            else c = reactionColor(p.unit) end
        end
    elseif style() then
        c = grey and C.catNormal or powerColor(p.unit)
    end
    if c then
        tex:SetDesaturated(not style())
        if style() and o.barTexture == "gradient" then
            tex:SetVertexColor(1, 1, 1, 1)
            gradLo = gradLo or CreateColor(0, 0, 0, 1)
            gradHi = gradHi or CreateColor(0, 0, 0, 1)
            gradLo:SetRGBA(c[1] * 0.7, c[2] * 0.7, c[3] * 0.7, 1)
            gradHi:SetRGBA(math.min(1, c[1] * 1.15), math.min(1, c[2] * 1.15), math.min(1, c[3] * 1.15), 1)
            tex:SetGradient("VERTICAL", gradLo, gradHi)
        else
            tex:SetVertexColor(c[1], c[2], c[3], 1)
        end
    else
        tex:SetDesaturated(false)
    end
end

local hooked, decorated = {}, {}

local function hookBars(key, p)
    if hooked[key] then return end
    hooked[key] = true
    for _, which in ipairs({ "health", "mana" }) do
        local bar = p[which]
        if Skin.IsWidget(bar) then
            hooksecurefunc(bar, "SetStatusBarColor", function(_, r, g, b) paint(key, which, r, g, b) end)
            hooksecurefunc(bar, "SetStatusBarTexture", function(self)
                if busy or not style() then return end
                flatten(self)
                paint(key, which)
            end)
            local tex = bar:GetStatusBarTexture()
            if Skin.IsWidget(tex) and type(tex.SetAtlas) == "function" then
                hooksecurefunc(tex, "SetAtlas", function()
                    if style() then flatten(bar) paint(key, which) end
                end)
            end
        end
    end
end

-- Name and level: hidden with Hide; Blizzard's Show/SetShown/SetAlpha/SetTextColor are answered
-- by hiding again while the switch is off.
local concealed = {}
-- keep = true: on the way back nothing is shown, Blizzard shows the region when it wants it.
local function conceal(region, hidden, keep)
    if not Skin.IsWidget(region) then return end
    if concealed[region] == nil then
        local function again(self)
            if concealed[self] and self:IsShown() then self:Hide() end
        end
        for _, method in ipairs({ "Show", "SetShown", "SetAlpha", "SetTextColor" }) do
            if type(region[method]) == "function" then hooksecurefunc(region, method, again) end
        end
    end
    local was = concealed[region]
    concealed[region] = hidden and true or false
    if hidden then
        region:Hide()
    elseif was and not keep then
        region:Show()
    end
end

-- Borometer frame: plate under name row and bars, level badge, ring around the portrait.
local function decorate(key, p)
    if decorated[key] then return decorated[key] end
    local d = {}
    if Skin.IsWidget(p.main) and Skin.IsWidget(p.healthBox) then
        local bottom = Skin.IsWidget(p.mana) and p.mana or p.healthBox
        local plate = Theme:Plate(p.main, { anchor = p.healthBox, radius = Theme.radius.control,
            grad = Theme.grad.bar, ring = C.hairStrong })
        -- Top edge set in applyFrame: it holds the name row only while the name shows.
        function d.fitPlate(withName)
            local top = (key ~= "tot" and withName) and 18 or 4
            plate.fill:ClearAllPoints()
            plate.fill:SetPoint("TOPLEFT", p.healthBox, "TOPLEFT", -4, top)
            plate.fill:SetPoint("BOTTOMRIGHT", bottom, "BOTTOMRIGHT", 4, -4)
        end
        d.plate = plate
    end
    if Skin.IsWidget(p.level) and Skin.IsWidget(p.main) then
        local badge = CreateFrame("Frame", nil, p.main)
        badge:SetPoint("TOPLEFT", p.level, "TOPLEFT", -5, 3)
        badge:SetPoint("BOTTOMRIGHT", p.level, "BOTTOMRIGHT", 5, -3)
        badge:SetFrameLevel(math.max(0, (p.main:GetFrameLevel() or 1) - 1))
        Theme:Plate(badge, { radius = Theme.radius.control, grad = Theme.grad.lift2, ring = C.ctlEdge })
        d.badge = badge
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
    local o, on = cfg()[key], style()
    hookBars(key, p)
    local d = decorate(key, p)

    alpha(p.art, not on)
    -- Combat flash and status glow run through Blizzard's flash (alpha animated), the name
    -- background is re-shown with the faction: alpha did not hold (tested 30.11.2026, red ring
    -- around the hidden portrait in combat), so they are concealed like name and level.
    conceal(p.flash, on, true)
    conceal(p.status, on, true)
    conceal(p.nameBg, on, true)
    if d.plate then
        d.plate:SetShown(on)
        if d.fitPlate then d.fitPlate(o.name) end
        local opts = cfg()
        d.plate:SetFill(Theme.grad.bar, opts.plateAlpha or 1)
        local ring = C.hairStrong
        if opts.borderColor == "accent" then ring = C.gold
        elseif opts.borderColor == "class" then ring = classColor("player") or C.hairStrong end
        d.plate:SetRing(ring)
    end
    alpha(p.portrait, o.portrait)
    -- Without the portrait its overlays go too: damage numbers (HitIndicator), combat swords and
    -- the corner ornament sit where the portrait was.
    alpha(p.hit, o.portrait)
    if p.context then
        alpha(p.context.AttackIcon, o.portrait)
        alpha(p.context.PlayerPortraitCornerIcon, o.portrait and not on)
    end
    if d.ring then d.ring:SetShown(on and o.portrait) end
    -- Fonts first: SetTextColor would undo an alpha set before it.
    local all = cfg()
    local function faceOf(k, fallback) return ns.Look and ns.Look:FontPath(k) or fallback end
    if on then
        if Skin.IsWidget(p.name) and type(p.name.SetFont) == "function" then
            local ink = C.text
            if all.nameColor == "accent" then ink = C.lite
            elseif all.nameColor == "class" then ink = classColor(p.unit) or C.text end
            Skin.Font(p.name, "labelBold", ink)
            p.name:SetFont(faceOf(all.nameFont, Theme.bodyBold), all.nameSize, Theme:Flags(""))
        end
        if Skin.IsWidget(p.level) then Skin.Font(p.level, "headline", C.lite) end
        -- Health and power texts: Blizzard fills them (secret values in combat); only setters here.
        -- The outline is a key of Look.OUTLINE_LIST ("outline", "shadow" and "none" from before are
        -- keys of it too); "all" ("Wie alle") takes the look's outline.
        for _, fs in pairs(p.texts or {}) do
            if Skin.IsWidget(fs) and type(fs.SetFont) == "function" then
                Theme:ApplyOutline(fs, faceOf(all.textFont, Theme.bodyBold), all.textSize,
                    all.textEdge ~= "all" and all.textEdge or nil, "", 1)
            end
        end
    end
    if o.text ~= nil then
        for _, fs in pairs(p.texts or {}) do conceal(fs, not o.text, true) end
    end
    conceal(p.name, not o.name)
    if o.level ~= nil then
        conceal(p.level, not o.level)
        alpha(p.levelBg, o.level and not on)
        if d.badge then d.badge:SetShown(on and o.level and cfg().badge ~= false) end
    end
    for _, which in ipairs({ "health", "mana" }) do
        if on then flatten(p[which]) end
        paint(key, which)
    end
end

local function applyTextSetting()
    local mode = TEXT_CVAR[cfg().text]
    if not mode or not SetCVar then return end
    local want = mode == "NONE" and "0" or "1"
    local changed = GetCVar("statusTextDisplay") ~= mode
    if changed then SetCVar("statusTextDisplay", mode) end
    -- Blizzard's bars redraw their text only on a change of "statusText" (TextStatusBarMixin,
    -- CVAR_UPDATE); a new display mode alone was shown only after going through "Aus"
    -- (tested 30.11.2026). So the switch is flipped once.
    if changed and want == "1" and GetCVar("statusText") == "1" then SetCVar("statusText", "0") end
    if GetCVar("statusText") ~= want then SetCVar("statusText", want) end
end

function M:Apply()
    ns.Combat:Defer(function()
        forgetParts()
        applyTextSetting()
        for _, key in ipairs(KEYS) do applyFrame(key) end
    end)
end

-- Colours change with the unit: new target, target's target, entering the world.
local function repaint(key)
    paint(key, "health")
    paint(key, "mana")
    local p = parts(key)
    if p and style() and cfg().nameColor == "class" and Skin.IsWidget(p.name)
        and type(p.name.SetTextColor) == "function" then
        local c = classColor(p.unit) or C.text
        p.name:SetTextColor(c[1], c[2], c[3], 1)
    end
end

local function onUnitChange()
    for _, key in ipairs(KEYS) do repaint(key) end
end

local started = false
function M:OnEnable()
    if started then return end
    started = true
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, function() M:Apply() end)
    ns.Events:Register("PLAYER_TARGET_CHANGED", self, onUnitChange)
    -- UNIT_TARGET fires for every unit's target change (raid, nameplates): only the target's own
    -- change touches a frame here, the target of target (performance review 01.12.2026).
    -- Since 03.12.2026 on a frame of its own that asks the client for the target's event only, so
    -- the others never reach Lua.
    local watch = CreateFrame("Frame")
    if watch.RegisterUnitEvent then
        watch:RegisterUnitEvent("UNIT_TARGET", "target")
    else
        watch:RegisterEvent("UNIT_TARGET")
    end
    watch:SetScript("OnEvent", function(_, _, unit)
        if unit == "target" then ns.Debug.Guard("UnitFrames", repaint, "tot") end
    end)
    M._targetWatch = watch
    self:Apply()
end

function M:OnDisable()
    ns.Debug.Print("UnitFrames: Ausschalten wirkt nach /reload.")
end
