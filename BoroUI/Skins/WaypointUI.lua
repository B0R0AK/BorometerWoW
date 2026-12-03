local _, ns = ...

-- Waypoint UI by AdaptiveX (third-party; wish 02.12.2026 "waypoint ui redesignen"). Read from the
-- public repository Adaptvx/Waypoint-UI, version 1.7.6 (structure only, nothing taken over). It
-- ships WaypointUI_Camelot.toc with Interface 16001, so it loads in WoW Forever.
-- What it draws (Code/Waypoint/Waypoint_UI.lua), all on its own frames, built when it loads:
--   WUIWaypointFrame    the marker in the world: context icon, beam, and a footer with three
--                       texts (Footer.InfoText name, Footer.DistanceText, Footer.ArrivalTimeText)
--   WUIPinpointFrame    the sign when close: Foreground.Background (a sliced plate, coloured by
--                       the quest kind), Foreground.Content (the objectives), chevrons, icon
--   WUINavigatorFrame   the arrow at the screen edge (Arrow, ContextIcon); it moves in OnUpdate
--   WUISettingFrame     its options, drawn by its own UI kit inside Blizzard's Settings panel
-- UI-kit elements (packages/ui-kit): a text is a frame with its font string in `__Text` (its only
-- region); a frame with art has a texture frame in `Background` (Waypoint UI keeps a second
-- reference beside it, e.g. ContextIcon.BackgroundTexture, Beam.BackgroundTexture) and that holds
-- the texture in `__Texture`. The names a frame stack shows (".Texture.TextureObject",
-- "FontStringObject") are the debug names of the same objects, not keys; both are tried, then
-- the first region.
-- Its public API (WaypointUIAPI) only sets and clears waypoints and opens the options; nothing
-- about looks. Colours, font, font flags, scales and opacities are its own settings
-- (WaypointDB_Global). BoroUI never reads or writes them.
-- What Waypoint UI sets again, and when (Code/Waypoint/Waypoint.lua):
--   * every change of the destination (Waypoint.UpdateColor, some frames after the game's event,
--     once the distance is known): vertex colour of the icon's ground, of the beam, of the sign's
--     plate (with alpha 1), text colour of all texts;
--   * its settings: alpha of Beam, Container, Footer, of the distance and time font strings; scale
--     of the footer; fonts; the ground's art (diamond or circle);
--   * every frame (its OnUpdate): the scale of WUIWaypointFrame by distance; animations move the
--     alpha of the frame and of AnimationFrame, the scale of ContextIcon and of Beam.Mask.
--   Never touched by it: the alpha of the texture frames. That is BoroUI's handle.
-- What BoroUI does, without hooks, fields or scripts on Waypoint UI's frames:
--   * the icon (marker, sign and navigator share one template): Waypoint UI's ground at alpha 0
--     through its texture frame, a small BoroUI plate under the symbol as regions of the icon's
--     own frame (so it scales, fades and plays the intro with it and takes no mouse). Its ring
--     takes the colour Waypoint UI gave the ground: the kind of quest stays readable, as ink;
--   * the beam calmer: its two texture frames at a lower alpha (multiplies with Waypoint UI's own
--     beam opacity; colour, size, mask and motion stay its own);
--   * the footer: name in Boro Sans in BoroUI's light ink, distance in Anton and gold (a number),
--     arrival time in soft ink, all with BoroUI's dark shadow, in Waypoint UI's size and flags;
--   * the pinpoint sign becomes a BoroUI card: its plate art at alpha 0 (texture and texture
--     frame), BoroUI's plate under the text on the same frame, so it shows and hides with it;
--   * its option widgets (containers, rows under the pointer, side tabs) are desaturated and
--     tinted in BoroUI's warm tones. Waypoint UI swaps their atlas on hover and press; a vertex
--     colour and the desaturation stay through that, so nothing has to be watched.
-- Keeping up: Waypoint UI recolours without a game event BoroUI could wait for. While one of its
-- three frames is visible (BoroUI's own child frame in each reports show and hide), one
-- ns.Scheduler task paints again five times a second; hidden, nothing runs. Fonts are set again
-- only when the face is not BoroUI's (after login, a UI scale change, its font settings).
-- Left as it is, and why:
--   * the symbol on the icon, the beam's colour and the chevrons: they say what kind of quest it
--     is; the navigator arrow (rotated and placed every frame) and all animations;
--   * sizes, scales and opacities of marker and footer: Waypoint UI's own settings and layout;
--   * no plaque under the footer: its frame is a fixed 100 x 38 box whatever is shown, and a
--     fitting one would need the text measured (the distance can be secret);
--   * fonts and art of other controls in the options (colour swatches show the chosen colour,
--     menus colour their rows by state).
-- Distances can be secret in instances in 12.x: no text is read, compared or measured here; only
-- font files, sizes, flags and vertex colours are read, and used only when they are plain.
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

-- BoroUI's face in Waypoint UI's size and flags. `world`: a text over the game world gets
-- BoroUI's contour setting and dark shadow. A text that already has the face is left alone
-- (this runs on a timer; Waypoint UI gives its texts their font object back as a whole).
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

-- The icon of marker, sign and navigator (one template): ContextIcon.BackgroundFrame carries the
-- ground (diamond or circle, tinted by the kind of quest), a second child the symbol.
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
    if type(art.GetVertexColor) == "function" then
        local r, g, bl = art:GetVertexColor()
        if ns.IsPlain(r) and ns.IsPlain(g) and ns.IsPlain(bl) and type(r) == "number" then
            -- The ring is BoroUI's own: written only when the colour of the kind changed (this runs
            -- on a timer while a waypoint is up).
            local ink = b.ink
            if not b.ringed or ink[1] ~= r or ink[2] ~= g or ink[3] ~= bl then
                ink[1], ink[2], ink[3] = r, g, bl
                b.plate:SetRing(ink, 1)
                b.ringed = true
            end
        end
    end
    return b
end
function WP.Badge(icon) return badges[icon] end  -- tests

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
    -- Waypoint UI colours the plate through SetVertexColor with an alpha of 1 on every change of
    -- the destination; the alpha of the texture frame is never set by it.
    local art, tf = artOf(holder), artFrame(holder) or fg.BackgroundTexture
    if art then art:SetAlpha(0) end
    if usable(tf) and type(tf.SetAlpha) == "function" then tf:SetAlpha(0) end
    if not cards[holder] then
        cards[holder] = Theme:Plate(holder, { radius = R.popover, fill = C.comb, alpha = 0.92,
            ring = C.hairStrong, lit = true })
    end
    return cards[holder]
end

-- Option widgets by structure (the UI kit names them all "undefined"), each with a Background:
-- a row has a HitRect and an Action; a container has a Content and its mixin's SetSubcontainer;
-- a side tab has a Text and its mixin's SetSelected, but no Content.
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
