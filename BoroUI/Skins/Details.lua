local _, ns = ...
local L = ns.L

-- BoroUI's skin for Details! Damage Meter, redesigned 02.12.2026 ("Details skin redesignen"). Only
-- through Details' public skin interface (read from its source: functions/skins.lua InstallSkin,
-- frames/window_main.lua ChangeSkin, classes/include_instance.lua instance_defaults,
-- functions/rowtexts.lua row_info.texts; nothing copied, its code is "All rights reserved"):
--   Details:InstallSkin(name, skin)  puts "BoroUI" into Details' own skin choice
--   skin.file                        the art Details cuts its frame pieces from: BoroUI's own
--                                    texture (Media/details-skin.tga), clear but for four handles,
--                                    so no frame art of Details or Blizzard is left
--   skin.instance_cprops             the window settings the skin sets when a window takes it
--   instance:ChangeSkin(name)        a window takes a skin (only on the player's click)
-- No hook, no field written into Details' tables, no frame or region of BoroUI on Details' frames.
-- Rows (all from settings): flat bars, the class colour under a comb overlay (the fill reads as
-- the colour mixed into comb, as in BoroUI's meter, DMS.Mix), comb lane, spec icon under a rounded
-- mask; name in the text face, numbers in Anton and white ink (Glut rule: no gold in a list of
-- numbers). Window: comb ground, title bar in pitch with a light top edge, the title in Anton,
-- menu icons in ash (Details lays the same icon over them on hover: brighter), a cool hairline
-- around, no status bar, no side bars. Combat data are never read: the skin is only looks.
local Theme = ns.Theme
local C = Theme.color

local D = {}
ns.DetailsSkin = D
D.NAME = "BoroUI"
-- Raised with every change of the skin data: windows that already carry the skin take the new
-- version once (D.Migrate). 4 = the redesign without hooks.
D.VERSION = 4
local MEDIA = "Interface\\AddOns\\BoroUI\\Media\\"
D.FILE = MEDIA .. "details-skin.tga"
local HEAD_FILE = MEDIA .. "details-head.tga"
local HEAD_LEVEL = 40 / 255  -- grey of the head texture's body (tools/gen-details.py)
-- Names in LibSharedMedia: Details looks fonts and textures up there by name.
local FONT_TEXT, FONT_HEAD, BAR, HEAD, GROUND = "BoroUI Text", "BoroUI Anton", "BoroUI Flach", "BoroUI Kopf", "BoroUI Fläche"
-- Share of the class colour in the fill: the comb overlay has 1 - FILL. Below the meter skin's
-- 0.62, because a skin has no brightness cap for light colours (priest white stays readable).
D.FILL = 0.58
-- A skin every Details has (installed unconditionally, its own default): a window that already
-- carries "BoroUI" steps onto it and back, because Details copies a skin's settings only when the
-- window switches to it.
local STEP = "Minimalistic"

ns.Config:Register("detailsskin", { version = 0, ground = 0.92 })
local function cfg() return ns.Config:Get("detailsskin") end

local function rgba(c, a) return { c[1], c[2], c[3], a or c[4] or 1 } end

local function register()
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not lsm then return false end
    lsm:Register("font", FONT_TEXT, Theme.bodyBold)
    lsm:Register("font", FONT_HEAD, Theme.display)
    lsm:Register("statusbar", BAR, Theme.bar)
    lsm:Register("statusbar", HEAD, HEAD_FILE)
    lsm:Register("background", GROUND, Theme.bar)
    return true
end

-- One text of a row (row_info.texts[i]); Details fills the rest (anchors) from its defaults.
local function text(face, size, ink)
    return { font = { face = face, size = size, outline = "" }, color = { byClass = false, fixed = rgba(ink) },
        shadow = { color = { 0, 0, 0, 0.9 }, offset = { 1, -1 } } }
end

function D.SkinTable()
    local p = C.pitch
    -- The head texture is grey: this tint makes its body pitch and its edge a warm light.
    local head = { math.min(1, p[1] / HEAD_LEVEL), math.min(1, p[2] / HEAD_LEVEL), math.min(1, p[3] / HEAD_LEVEL), 0.97 }
    return {
        file = D.FILE,
        author = "BoroUI",
        version = tostring(D.VERSION),
        site = "",
        desc = L("BoroUI: dunkles Metall, flache Balken in Klassenfarbe, Anton im Kopf."),
        no_cache = true,
        can_change_alpha_head = true,
        -- Places Details reads from every skin (icons and corners of its frame pieces).
        icon_anchor_main = { -4, -5 },
        icon_anchor_plugins = { -7, -13 },
        icon_plugins_size = { 19, 18 },
        icon_point_anchor = { -35, 0 },
        left_corner_anchor = { -107, 0 },
        right_corner_anchor = { 96, 0 },
        icon_point_anchor_bottom = { -37, 12 },
        left_corner_anchor_bottom = { -107, 0 },
        right_corner_anchor_bottom = { 96, 0 },
        icon_on_top = true,
        icon_ignore_alpha = true,
        icon_titletext_position = { 2, 4 },
        micro_frames = { color = rgba(C.dim), font = FONT_TEXT, size = 11, textymod = 1 },
        instance_cprops = {
            color = { 1, 1, 1, 1 },
            -- Ground: comb2, the warm content surface of BoroUI's cards; flat (a white texture).
            bg_r = C.comb2[1], bg_g = C.comb2[2], bg_b = C.comb2[3], bg_alpha = cfg().ground or 0.92,
            backdrop_texture = GROUND,
            show_sidebars = false,
            show_statusbar = false,
            hide_icon = true,
            -- Toolbar: icons on the right, grey and in ash; the title alone on the left.
            desaturated_menu = true,
            menu_icons_alpha = 0.85,
            menu_icons_size = 0.9,
            menu_anchor = { 16, 1, side = 2 },
            menu_anchor_down = { 16, -2 },
            color_buttons = rgba(C.dimmer),
            titlebar_shown = true,
            titlebar_height = 22,
            titlebar_texture = HEAD,
            titlebar_texture_color = head,
            attribute_text = {
                enabled = true, side = 1, anchor = { 5, 3 }, shadow = false,
                text_face = FONT_HEAD, text_size = 13, text_color = rgba(C.text),
                show_timer = true, show_timer_always = false,
            },
            -- A cool hairline around the window; none around the rows (one line is enough).
            fullborder_shown = true,
            fullborder_color = rgba(C.hair),
            fullborder_size = 1,
            rowareaborder_shown = false,
            rounded_corner_enabled = false,
            wallpaper = { enabled = false },
            row_info = {
                height = 20,
                font_face = FONT_TEXT,
                font_size = 12,
                fixed_text_color = rgba(C.text),
                texts = {
                    text(Theme.bodyBold, 12.5, C.text),
                    text(Theme.display, 13, C.inkHi),
                    text(Theme.display, 13, C.inkHi),
                    text(Theme.display, 13, C.inkHi),
                },
                texture = BAR,
                texture_custom = "",
                texture_class_colors = true,
                alpha = 1,
                -- The lane: comb, opaque, under the whole row.
                texture_background = BAR,
                texture_background_class_color = false,
                fixed_texture_background_color = rgba(C.comb, 1),
                -- The overlay lies over the bar: comb at 1 - FILL turns the class colour into
                -- class * FILL + comb * (1 - FILL); over the empty lane it changes nothing.
                overlay_texture = BAR,
                overlay_color = rgba(C.comb, 1 - D.FILL),
                space = { left = 3, right = -3, between = 2 },
                start_after_icon = true,
                use_spec_icons = true,
                no_icon = false,
                icon_grayscale = false,
                icon_mask = MEDIA .. "maskrounded.tga",
                -- Details replaces this table whole (third level): every key it reads stays in it.
                backdrop = { enabled = false, size = 12, color = { 1, 1, 1, 1 }, use_class_colors = false },
            },
        },
    }
end

-- Puts the skin into Details' skin list (Details loaded; also again after a setting changed).
function D.Install()
    if not (Details and type(Details.InstallSkin) == "function") then return false end
    register()
    local ok, res = pcall(Details.InstallSkin, Details, D.NAME, D.SkinTable())
    return ok and res and true or false
end

-- Details' windows, through its public list (it fails until Details has started: no list yet).
local function windows()
    local list = {}
    if not (Details and type(Details.ListInstances) == "function") then return list end
    pcall(function()
        for _, w in Details:ListInstances() do
            if type(w) == "table" then list[#list + 1] = w end
        end
    end)
    return list
end

-- A window carries this skin when its skin art is ours (instance:GetSkinTexture, public).
local function ours(w)
    if type(w.GetSkinTexture) ~= "function" then return false end
    local ok, file = pcall(w.GetSkinTexture, w)
    return ok and file == D.FILE
end
D.Ours = ours

-- The window takes the skin with its current settings; a window that has it already steps onto
-- Details' default and back (Details copies a skin's settings only on a switch).
local function take(w)
    if type(w.ChangeSkin) ~= "function" then return false end
    if ours(w) then w:ChangeSkin(STEP) end
    w:ChangeSkin(D.NAME)
    return true
end

local function started(w)
    local fn = w.IsStarted or w.IsEnabled
    if type(fn) ~= "function" then return true end
    local ok, on = pcall(fn, w)
    return ok and on and true or false
end

-- Every Details window takes the skin. Only from a click; in combat it waits for the end.
function D.ApplyToAll()
    if not (Details and type(Details.ListInstances) == "function") then return false end
    if InCombatLockdown() then ns.Debug.Print(L("Details: der Skin wird nach dem Kampf angewendet.")) end
    ns.Combat:Defer(function()
        D.Install()
        local n = 0
        for _, w in ipairs(windows()) do
            if started(w) and pcall(take, w) then n = n + 1 end
        end
        cfg().version = D.VERSION
        ns.Debug.Print(L("Details: BoroUI-Skin auf %d Fenster angewendet."):format(n))
    end)
    return true
end

-- The ground's opacity (BoroUI's setting): the skin data carry it for the next switch, windows
-- with the skin take it now through Details' own setter.
function D.SetGround(alpha)
    cfg().ground = alpha
    if not D.Install() then return end
    ns.Combat:Defer(function()
        for _, w in ipairs(windows()) do
            if ours(w) and type(w.SetBackgroundAlpha) == "function" then pcall(w.SetBackgroundAlpha, w, alpha) end
        end
    end)
end

-- Update: windows that already carry the skin (the player chose it before, in Details or in
-- BoroUI) take the new version once. Windows with other skins stay as they are. Waits until
-- Details has its windows; out of combat.
function D.Migrate()
    if (cfg().version or 0) >= D.VERSION then return end
    local list = windows()
    if #list == 0 then return end
    ns.Combat:Defer(function()
        if (cfg().version or 0) >= D.VERSION then return end
        local n = 0
        for _, w in ipairs(list) do
            if ours(w) and pcall(take, w) then n = n + 1 end
        end
        cfg().version = D.VERSION
        if n > 0 then ns.Debug.Print(L("Details: BoroUI-Skin in neuer Fassung auf %d Fenster übernommen."):format(n)) end
    end)
end

-- Two linked windows (wish 01.12.2026, base profiles): window 1 and a second one below it, both
-- with this skin, grouped by Details' own snap (instance:MakeInstanceGroup; sides are {left,
-- bottom, right, top}). Window 2 is created (Details:CreateInstance(true) = next free id) or
-- switched on. show1/show2: { attribute, sub attribute } (Details: 1/1 damage done, 1/3 damage
-- taken, 2/1 healing done).
function D.CreateLinked(show1, show2)
    show1, show2 = show1 or { 1, 1 }, show2 or { 2, 1 }
    if not (Details and type(Details.GetInstance) == "function" and type(Details.ListInstances) == "function") then
        return false
    end
    ns.Combat:Defer(function()
        D.Install()
        local w1 = Details:GetInstance(1)
        if type(w1) ~= "table" then return end
        if type(w1.IsEnabled) == "function" and not w1:IsEnabled() and w1.EnableInstance then w1:EnableInstance() end
        local w2 = Details:GetInstance(2)
        if not w2 and type(Details.CreateInstance) == "function" then w2 = Details:CreateInstance(true) end
        if type(w2) ~= "table" then
            ns.Debug.Print(L("Details: zweites Fenster ließ sich nicht anlegen."))
            return
        end
        if type(w2.IsEnabled) == "function" and not w2:IsEnabled() and w2.EnableInstance then w2:EnableInstance() end
        pcall(take, w1)
        pcall(take, w2)
        -- What each shows, current segment (0).
        if type(w1.SetDisplay) == "function" then pcall(w1.SetDisplay, w1, 0, show1[1], show1[2]) end
        if type(w2.SetDisplay) == "function" then pcall(w2.SetDisplay, w2, 0, show2[1], show2[2]) end
        -- Window 1 stays where it is; window 2 goes below it (window 1 on window 2's top side).
        local linked = false
        if type(w2.MakeInstanceGroup) == "function" then
            local id = type(w1.GetId) == "function" and w1:GetId() or 1
            local ok, res = pcall(w2.MakeInstanceGroup, w2, { false, false, false, id })
            linked = ok and res ~= false
        end
        cfg().version = D.VERSION
        ns.Debug.Print(linked and L("Details: zwei gekoppelte Fenster (Schaden, darunter Heilung).")
            or L("Details: zwei Fenster mit BoroUI-Skin; koppeln ließen sie sich nicht, bitte in Details aneinanderziehen."))
    end)
    return true
end

-- On Details' ADDON_LOADED (Core/Skin.lua): the skin goes into Details' list at once, so windows
-- that carry it find it when Details builds them. The one-time update follows when Details has
-- its windows (after entering the world, and once more two seconds later).
ns.Skin:Register("Details", "Details", function()
    D.Install()
    local function later() ns.Debug.Guard("Skin:Details", D.Migrate) end
    later()
    ns.Events:Register("PLAYER_ENTERING_WORLD", D, function()
        later()
        if C_Timer and C_Timer.After then C_Timer.After(2, later) end
    end)
end)
