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
-- Texts are UI-kit elements: a frame with the font string in `__Text` (its only region).
-- Its public API (WaypointUIAPI) only sets and clears waypoints and opens the options; nothing
-- about looks. Colours, font, font flags, scales and opacities are its own settings
-- (WaypointDB_Global). BoroUI never writes them, so there is no "take over BoroUI's colours" button.
-- What BoroUI does, without hooks, fields or scripts on Waypoint UI's frames:
--   * the pinpoint sign becomes a BoroUI card: its plate texture at alpha 0 (Waypoint UI only
--     colours it, through its vertex colour; it never sets its alpha), BoroUI's plate under the
--     text on the same frame, so it shows and hides with Waypoint UI's own;
--   * texts in BoroUI's faces in Waypoint UI's own size and flags: the distance in Anton with
--     BoroUI's outline (Theme:ApplyOutline), name, arrival time and the sign's text in Boro Sans;
--     again after login (Waypoint UI sets its fonts then), after a UI scale change (its texts take
--     their font object back then) and after its options close (font settings);
--   * its option widgets (containers, rows under the pointer, side tabs) are desaturated and
--     tinted in BoroUI's warm tones. Waypoint UI swaps their atlas on hover and press; a vertex
--     colour and the desaturation stay through that, so nothing has to be watched.
-- Left as it is, and why:
--   * the colours of icon, beam, arrow, chevrons and texts: Waypoint UI sets them again on every
--     change of the destination (Waypoint.UpdateColor) and they say what kind of quest it is
--     (complete, incomplete, repeatable, important). Gold on the distance would need the same
--     race. Its own option "Custom Colour" is the way to warm them;
--   * the navigator arrow (rotated and placed every frame), the beam and all animations;
--   * fonts and art of other controls in the options (colour swatches show the chosen colour,
--     menus colour their rows by state).
-- Distances can be secret in instances in 12.x: no text is read, compared or measured here; only
-- font files, sizes and flags are read, and only when they are plain.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local WP = {}
ns.WaypointUISkin = WP

local cards = setmetatable({}, { __mode = "k" })   -- sign frame -> plate
local tinted = setmetatable({}, { __mode = "k" })  -- texture -> true
local MAX_DEPTH, MAX_FRAMES = 18, 600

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
    if type(el.GetRegions) == "function" then
        local r = el:GetRegions()
        if isText(r) then return r end
    end
end

-- The texture of a UI-kit frame with a background: frame.Background (a texture frame) holds it
-- in `__Texture`.
local function artOf(el)
    local tf = usable(el) and el.Background
    local t = usable(tf) and tf.__Texture
    if isTexture(t) then return t end
end

-- BoroUI's face in Waypoint UI's size and flags; Anton with BoroUI's outline.
local function face(fs, file, anton)
    if not isText(fs) then return end
    local _, size, flags = fs:GetFont()
    if not (ns.IsPlain(size) and type(size) == "number" and size > 0) then return end
    flags = (ns.IsPlain(flags) and type(flags) == "string") and flags or ""
    if anton then
        Theme:ApplyOutline(fs, file, size, nil, flags)
    else
        fs:SetFont(file, size, flags)
    end
end

function WP.Fonts()
    local way = rawget(_G, "WUIWaypointFrame")
    local foot = usable(way) and usable(way.Footer) and way.Footer or nil
    if foot then
        face(textOf(foot.InfoText), Theme.body)
        face(textOf(foot.DistanceText), Theme.display, true)
        face(textOf(foot.ArrivalTimeText), Theme.body)
    end
    local pin = rawget(_G, "WUIPinpointFrame")
    if usable(pin) and usable(pin.Foreground) then
        face(textOf(pin.Foreground.Content), Theme.body)
    end
end

-- The pinpoint sign: Waypoint UI's plate invisible, BoroUI's card on the frame that carries it.
function WP.Card()
    local pin = rawget(_G, "WUIPinpointFrame")
    local fg = usable(pin) and pin.Foreground
    if not usable(fg) then return end
    local holder = fg.Background
    if not usable(holder) or type(holder.CreateTexture) ~= "function" then return end
    local art = artOf(holder)
    if art then art:SetAlpha(0) elseif usable(fg.BackgroundTexture) then fg.BackgroundTexture:SetAlpha(0) end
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
end
function WP.IsOn() return WP.on == true end

-- One pass a frame later, however many events come (Waypoint UI's own handlers run first).
local pending = false
local function pass()
    pending = false
    ns.Debug.Guard("Skin:WaypointUI", WP.Paint)
end
local function later()
    if pending then return end
    pending = true
    C_Timer.After(0, pass)
end

local owner = ns.Perf.Tag({}, "Skins")
Skin:Register("WaypointUI", "WaypointUI", function()
    if not usable(rawget(_G, "WUIWaypointFrame")) and not usable(rawget(_G, "WUIPinpointFrame")) then return end
    WP.on = true
    WP.Paint()
    for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "UI_SCALE_CHANGED" }) do
        ns.Events:Register(e, owner, later)
    end
    Skin.Await("WUISettingFrame", adopt)
end)
