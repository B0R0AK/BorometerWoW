local _, ns = ...

-- Waypoint UI (third-party): marker, pinpoint sign, navigator icon and option widgets.
-- No hooks, fields or scripts on its frames; its settings are never read or written.
-- A scheduler task repaints five times a second while one of its frames is visible.
-- Distances can be secret: no text is read, compared or measured.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local WP = {}
ns.WaypointUISkin = WP

local cards = setmetatable({}, { __mode = "k" })   -- sign frame -> plate
local badges = setmetatable({}, { __mode = "k" })  -- context icon -> { plate =, ink = }
local tinted = setmetatable({}, { __mode = "k" })  -- texture -> true
local MAX_DEPTH, MAX_FRAMES = 18, 600
local BADGE_INSET = 3             -- the plate inside the box of Waypoint UI's ground
local BEAM, BEAM_FX = 0.6, 0.35   -- the beam and the light running up in it
local TICK = 0.2

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end
local function isTexture(r)
    return usable(r) and type(r.IsObjectType) == "function" and r:IsObjectType("Texture")
end
local function isText(r)
    return usable(r) and type(r.SetFont) == "function" and type(r.GetFont) == "function"
end

-- The font string of a UI-kit text element.
local function textOf(el)
    if not usable(el) then return end
    if isText(el.__Text) then return el.__Text end
    if isText(el.FontStringObject) then return el.FontStringObject end
    if type(el.GetRegions) == "function" then
        local r = el:GetRegions()
        if isText(r) then return r end
    end
end

-- The texture of a UI-kit texture frame.
local function textureOf(tf)
    if not usable(tf) then return end
    if isTexture(tf.__Texture) then return tf.__Texture end
    if isTexture(tf.TextureObject) then return tf.TextureObject end
    if type(tf.GetRegions) == "function" then
        local r = tf:GetRegions()
        if isTexture(r) then return r end
    end
end
-- The texture frame of a UI-kit frame with art, and its texture.
local function artFrame(el)
    local tf = usable(el) and el.Background
    if usable(tf) then return tf end
end
local function artOf(el) return textureOf(artFrame(el)) end

local function sameFile(a, b)
    if a == b then return true end
    if not (ns.IsPlain(a) and type(a) == "string") then return false end
    return (a:lower():gsub("/", "\\")) == (b:lower():gsub("/", "\\"))
end

-- BoroUI's face in Waypoint UI's size and flags. `world`: contour and dark shadow.
-- A text that already has the face is left alone.
local function face(fs, file, world)
    if not isText(fs) then return end
    local cur, size, flags = fs:GetFont()
    if sameFile(cur, file) then return end
    if not (ns.IsPlain(size) and type(size) == "number" and size > 0) then return end
    flags = (ns.IsPlain(flags) and type(flags) == "string") and flags or ""
    if world then
        Theme:ApplyOutline(fs, file, size, nil, flags, 1)
    else
        fs:SetFont(file, size, flags)
    end
end

local function footerOf()
    local way = rawget(_G, "WUIWaypointFrame")
    if usable(way) and usable(way.Footer) then return way.Footer end
end

function WP.Fonts()
    local foot = footerOf()
    if foot then
        face(textOf(foot.InfoText), Theme.body, true)
        face(textOf(foot.DistanceText), Theme.display, true)
        face(textOf(foot.ArrivalTimeText), Theme.body, true)
    end
    local pin = rawget(_G, "WUIPinpointFrame")
    if usable(pin) and usable(pin.Foreground) then
        face(textOf(pin.Foreground.Content), Theme.body)
    end
end

-- BoroUI's own symbols for Waypoint UI's own ones, by the file name of its texture. Game
-- atlases (flight master, dig site, ...) stay as they are.
local MEDIA = "Interface\\AddOns\\BoroUI\\Media\\"
local GLYPH = { navigation = "wp-nav", tomtomarrow = "wp-nav", mappin = "wp-pin", redirect = "wp-turn",
    vignetteelite = "wp-star" }
local GLYPH_SIZE = 0.82  -- of the ground's box; the symbol stands free, without a plate
local function glyphFor(path)
    if not (ns.IsPlain(path) and type(path) == "string") then return end
    local low = path:lower():gsub("/", "\\")
    local name = low:match("\\art\\icons\\([%a%-]+)$") or low:match("\\art\\icons\\([%a%-]+)%.%a+$")
    if not name then return end
    if GLYPH[name] then return GLYPH[name], C.inkHi end
    if name:find("^available%a*quest$") then return "wp-offer", C.inkHi end
    if name:find("^incomplete%a*quest$") then return "wp-quest", C.dim end
    if name:find("^complete%a*quest$") then return "wp-quest", C.inkHi end
end
WP.GlyphFor = glyphFor  -- tests

-- The client reports an addon's texture as a number of this session, not as a path. BoroUI
-- loads Waypoint UI's files once on a texture of its own and remembers their numbers.
local ROOT = "Interface\\AddOns\\WaypointUI\\Art\\Icons\\"
local KINDS = { "", "Calling", "Campaign", "Important", "Legendary", "Meta", "Recurring", "Repeatable", "Weekly" }
local ids
local function known()
    if ids then return ids end
    ids = {}
    local names = { "Navigation", "TomTomArrow", "MapPin", "Redirect", "VignetteElite" }
    for _, state in ipairs({ "Available", "Incomplete", "Complete" }) do
        for _, kind in ipairs(KINDS) do names[#names + 1] = state .. kind .. "Quest" end
    end
    local holder = CreateFrame("Frame")
    holder:Hide()
    local probe = holder:CreateTexture()
    for _, name in ipairs(names) do
        probe:SetTexture(ROOT .. name)
        local id = probe:GetTexture()
        if ns.IsPlain(id) and id ~= nil then
            local file, col = glyphFor(ROOT .. name)
            ids[id] = { file, col }
        end
    end
    probe:SetTexture(nil)
    return ids
end
local function glyphOf(v)
    if not ns.IsPlain(v) or v == nil then return end
    local file, col = glyphFor(v)
    if file then return file, col end
    local e = known()[v]
    if e then return e[1], e[2] end
end
function WP.Known() return known() end  -- tests, /boro wpicon

-- Shows BoroUI's symbol in place of Waypoint UI's, or gives its symbol back.
local function glyph(icon, box, b)
    local tf = icon.ImageTexture
    local art = textureOf(tf)
    if not art or type(art.GetTexture) ~= "function" or type(tf.SetAlpha) ~= "function" then return end
    local file, col = glyphOf(art:GetTexture())
    if not file then
        if b.glyphFile then
            b.glyphFile = nil
            b.glyph:Hide()
            b.halo:Hide()
            b.shade:Hide()
            tf:SetAlpha(1)
        end
        return
    end
    if not b.glyph then
        -- Two dark copies behind it keep the symbol readable on any ground.
        b.halo = icon:CreateTexture(nil, "ARTWORK", nil, 1)
        b.halo:SetPoint("CENTER", box, "CENTER", 0, 0)
        b.halo:SetVertexColor(0, 0, 0, 0.5)
        b.shade = icon:CreateTexture(nil, "ARTWORK", nil, 2)
        b.shade:SetPoint("CENTER", box, "CENTER", 1, -2)
        b.shade:SetVertexColor(0, 0, 0, 0.85)
        b.glyph = icon:CreateTexture(nil, "OVERLAY")
        b.glyph:SetPoint("CENTER", box, "CENTER", 0, 0)
    end
    local w = type(box.GetWidth) == "function" and box:GetWidth()
    w = (ns.IsPlain(w) and type(w) == "number" and w > 0) and math.floor(w * GLYPH_SIZE + 0.5) or 16
    if b.glyphSize ~= w then
        b.glyphSize = w
        b.glyph:SetSize(w, w)
        b.shade:SetSize(w, w)
        b.halo:SetSize(w + 5, w + 5)
    end
    if b.glyphFile ~= file then
        b.glyphFile = file
        for _, t in ipairs({ b.glyph, b.shade, b.halo }) do
            t:SetTexture(MEDIA .. file .. ".tga")
            t:Show()
        end
        b.glyphDim = col == C.dim
        b.glyphInk = nil
    end
    -- Waypoint UI's symbol hides through its texture frame; its texture is never written.
    tf:SetAlpha(0)
end

-- The icon of marker, sign and navigator: the ground frame and the symbol.
local function badge(icon)
    if not usable(icon) or type(icon.CreateTexture) ~= "function" then return end
    local box = icon.BackgroundFrame
    if not usable(box) then return end
    local tf = usable(icon.BackgroundTexture) and icon.BackgroundTexture or artFrame(box)
    local art = textureOf(tf)
    if not art or type(tf.SetAlpha) ~= "function" then return end
    local b = badges[icon]
    if not b then
        -- keepRing: this ring says something (the kind of quest), whatever the look's setting.
        b = { ink = { C.hairStrong[1], C.hairStrong[2], C.hairStrong[3] } }
        b.plate = Theme:Plate(icon, { anchor = box, inset = BADGE_INSET, radius = R.popover, fill = C.comb,
            alpha = 0.94, ring = C.hairStrong, keepRing = true })
        badges[icon] = b
    end
    tf:SetAlpha(0)
    glyph(icon, box, b)
    if type(art.GetVertexColor) == "function" then
        local r, g, bl = art:GetVertexColor()
        if ns.IsPlain(r) and ns.IsPlain(g) and ns.IsPlain(bl) and type(r) == "number" then
            -- The ring is written only when the colour of the kind changed.
            local ink = b.ink
            if not b.ringed or ink[1] ~= r or ink[2] ~= g or ink[3] ~= bl then
                ink[1], ink[2], ink[3] = r, g, bl
                b.plate:SetRing(ink, 1)
                b.ringed = true
                b.bare, b.glyphInk = nil, nil
            end
        end
    end
    -- Own symbol: no plate, the symbol itself in the colour of the kind. A game symbol keeps the plate.
    local bare = b.glyphFile ~= nil
    if b.bare ~= bare then
        b.bare = bare
        b.plate:SetShown(not bare)
    end
    if bare and not b.glyphInk then
        b.glyphInk = true
        local c = b.ringed and b.ink or C.inkHi
        b.glyph:SetVertexColor(c[1], c[2], c[3], b.glyphDim and 0.7 or 1)
    end
    return b
end
function WP.Badge(icon) return badges[icon] end  -- tests

-- /boro wpicon: what the three icons' symbol textures report (to find out why a symbol stays).
function WP.Report()
    local way, pin, nav = rawget(_G, "WUIWaypointFrame"), rawget(_G, "WUIPinpointFrame"), rawget(_G, "WUINavigatorFrame")
    local list = { { "marker", usable(way) and way.ContextIcon }, { "sign", usable(pin) and usable(pin.Background) and pin.Background.ContextIcon },
        { "navigator", usable(nav) and nav.ContextIcon } }
    local function show(v) return ns.IsPlain(v) and tostring(v) or "secret" end
    local function call(o, m) if type(o[m]) == "function" then return show(o[m](o)) end return "-" end
    local n = 0
    for id, e in pairs(known()) do
        n = n + 1
        if e[1] == "wp-nav" or e[1] == "wp-pin" then ns.Debug.Print(("wpicon known: %s = %s"):format(tostring(id), e[1])) end
    end
    ns.Debug.Print(("wpicon known files: %d"):format(n))
    for _, e in ipairs(list) do
        local icon = e[2]
        local art = usable(icon) and textureOf(icon.ImageTexture)
        if not art then
            ns.Debug.Print(("wpicon %s: no symbol texture (skin on: %s)"):format(e[1], tostring(WP.on == true)))
        else
            local b = badges[icon]
            ns.Debug.Print(("wpicon %s: path=%s texture=%s id=%s atlas=%s own=%s badge=%s"):format(e[1],
                call(art, "GetTextureFilePath"), call(art, "GetTexture"), call(art, "GetTextureFileID"), call(art, "GetAtlas"),
                tostring(b and b.glyphFile), tostring(b ~= nil)))
        end
    end
end

local function calm(tf, alpha)
    if usable(tf) and type(tf.SetAlpha) == "function" then tf:SetAlpha(alpha) end
end
local function ink(el, c)
    local fs = textOf(el)
    if fs and type(fs.SetTextColor) == "function" then fs:SetTextColor(c[1], c[2], c[3], 1) end
end

-- The marker in the world, and the same icon on sign and navigator.
function WP.Marker()
    local way = rawget(_G, "WUIWaypointFrame")
    if usable(way) then
        badge(way.ContextIcon)
        local beam = way.Beam
        if usable(beam) then
            calm(usable(beam.BackgroundTexture) and beam.BackgroundTexture or artFrame(beam.Background), BEAM)
            calm(usable(beam.FXTexture) and beam.FXTexture or artFrame(beam.FX), BEAM_FX)
        end
        local foot = way.Footer
        if usable(foot) then
            ink(foot.InfoText, C.text)
            ink(foot.DistanceText, C.gold)
            ink(foot.ArrivalTimeText, C.inkSoft)
        end
    end
    local pin = rawget(_G, "WUIPinpointFrame")
    if usable(pin) and usable(pin.Background) then badge(pin.Background.ContextIcon) end
    local nav = rawget(_G, "WUINavigatorFrame")
    if usable(nav) then badge(nav.ContextIcon) end
end

-- The pinpoint sign: Waypoint UI's plate invisible, BoroUI's card on the frame that carries it.
function WP.Card()
    local pin = rawget(_G, "WUIPinpointFrame")
    local fg = usable(pin) and pin.Foreground
    if not usable(fg) then return end
    local holder = fg.Background
    if not usable(holder) or type(holder.CreateTexture) ~= "function" then return end
    -- Waypoint UI sets the plate's vertex alpha, never the texture frame's alpha.
    local art, tf = artOf(holder), artFrame(holder) or fg.BackgroundTexture
    if art then art:SetAlpha(0) end
    if usable(tf) and type(tf.SetAlpha) == "function" then tf:SetAlpha(0) end
    if not cards[holder] then
        cards[holder] = Theme:Plate(holder, { radius = R.popover, fill = C.comb, alpha = 0.92,
            ring = C.hairStrong, lit = true })
    end
    return cards[holder]
end

-- Option widgets by structure: row (HitRect, Action), container (Content), side tab (Text).
local function tint(t, c)
    if not t or tinted[t] then return end
    tinted[t] = true
    if type(t.SetDesaturated) == "function" then t:SetDesaturated(true) end
    t:SetVertexColor(c[1], c[2], c[3])
end
local function widget(f)
    if not usable(f.Background) then return end
    if usable(f.HitRect) and usable(f.Action) then
        tint(artOf(f.Background), C.dim)
    elseif usable(f.Content) and type(f.SetSubcontainer) == "function" then
        tint(artOf(f.Background), C.dim)
    elseif usable(f.Text) and not usable(f.Content) and type(f.SetSelected) == "function" then
        tint(artOf(f.Background), C.gold)
    end
end
local function walk(f, depth, budget)
    if budget.n <= 0 or depth > MAX_DEPTH or not usable(f) then return end
    budget.n = budget.n - 1
    widget(f)
    if type(f.GetChildren) ~= "function" then return end
    for _, child in ipairs({ f:GetChildren() }) do walk(child, depth + 1, budget) end
end
function WP.Options(win)
    win = win or rawget(_G, "WUISettingFrame")
    if not usable(win) then return end
    walk(win, 0, { n = MAX_FRAMES })
end

local watcher
local function adopt(win)
    if watcher or not usable(win) then return end
    watcher = ns.PanelSkin.Watcher("WaypointUI", function() WP.Options(win) end)
    local close = watcher.Close
    -- Closing the options may have changed Waypoint UI's font: BoroUI's faces again.
    function watcher.Close()
        close()
        C_Timer.After(0, WP.Fonts)
    end
    watcher.Attach(win)
end
function WP.Watcher() return watcher end  -- tests

function WP.Paint()
    WP.Card()
    WP.Fonts()
    WP.Marker()
end
function WP.IsOn() return WP.on == true end

local owner = ns.Perf.Tag({}, "Skins")
local FRAMES = { "WUIWaypointFrame", "WUIPinpointFrame", "WUINavigatorFrame" }

-- One pass a frame later, however many events come (Waypoint UI's own handlers run first).
local pending = false
local function paint() ns.Debug.Guard("Skin:WaypointUI", WP.Paint) end
local function pass()
    pending = false
    paint()
end
local function later()
    if pending then return end
    pending = true
    C_Timer.After(0, pass)
end

-- Keeping up while one of the three frames is on screen (see the head of this file).
local task
local function anyVisible()
    for i = 1, #FRAMES do
        local f = rawget(_G, FRAMES[i])
        if usable(f) and type(f.IsVisible) == "function" and f:IsVisible() then return true end
    end
    return false
end
local function stop()
    if task then ns.Scheduler:Cancel(task) end
    task = nil
end
local function tick()
    if not anyVisible() then return stop() end
    paint()
end
local function shown()
    paint()
    if not task then task = ns.Scheduler:Every(TICK, tick, owner) end
end
local function hidden()
    if not anyVisible() then stop() end
end
function WP.Following() return task ~= nil end  -- tests

Skin:Register("WaypointUI", "WaypointUI", function()
    if not usable(rawget(_G, "WUIWaypointFrame")) and not usable(rawget(_G, "WUIPinpointFrame")) then return end
    WP.on = true
    WP.Paint()
    for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "UI_SCALE_CHANGED" }) do
        ns.Events:Register(e, owner, later)
    end
    for i = 1, #FRAMES do
        local f = rawget(_G, FRAMES[i])
        if usable(f) then ns.CharacterSkin.Probe(f, shown, hidden) end
    end
    if anyVisible() then shown() end
    Skin.Await("WUISettingFrame", adopt)
end)
