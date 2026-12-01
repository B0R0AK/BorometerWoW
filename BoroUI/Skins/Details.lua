local _, ns = ...
local L = ns.L

-- A BoroUI skin for Details! Damage Meter (wish 01.12.2026). Details has a public skin interface:
-- Details:InstallSkin(name, table) adds a skin to its own skin list, and a window takes it with
-- instance:ChangeSkin(name). A skin is data: the window's frame art (`file`, one of Details' own
-- skin textures) and the window settings it overwrites (`instance_cprops`; the keys are those of
-- Details.instance_defaults, classes/include_instance.lua). Read from Details' public source,
-- nothing copied (its code is "All rights reserved"). Details no longer calls a skin's callback,
-- so BoroUI touches none of its frames: the look comes only from these settings.
--   window   comb ground, a pitch title bar with Anton, a hairline around (fullborder)
--   rows     flat bars in class colours under a comb layer (light colours stay readable), on a
--            comb lane, BoroUI's text face, no outline
--   chrome   no side bars, no status bar, dimmed menu icons
-- Fonts and the flat bar go into LibSharedMedia (Details fetches them by name from there).
-- The skin is chosen in Details' own options ("BoroUI") or for all windows at once in BoroUI's
-- Damage Meter page. Choosing it resets that window's look settings to the skin, as with every
-- Details skin.
local Theme = ns.Theme
local C = Theme.color

local D = {}
ns.DetailsSkin = D
D.NAME = "BoroUI"
local FONT_TEXT, FONT_HEAD, BAR = "BoroUI Text", "BoroUI Anton", "BoroUI Flach"
-- Details' own flat window art (the frame pieces of its "ElvUI Frame Style").
local FRAME_FILE = [[Interface\AddOns\Details\images\skins\elvui.blp]]

local function rgba(c, a) return { c[1], c[2], c[3], a or c[4] or 1 } end

local function register()
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not lsm then return false end
    lsm:Register("font", FONT_TEXT, Theme.bodyBold)
    lsm:Register("font", FONT_HEAD, Theme.display)
    lsm:Register("statusbar", BAR, Theme.bar)
    return true
end

local function skinTable()
    local comb, pitch = C.comb, C.pitch
    return {
        file = FRAME_FILE,
        author = "BoroUI",
        version = "1.0",
        site = "",
        desc = L("BoroUI: dunkles Metall, flache Balken in Klassenfarbe, Anton im Kopf."),
        no_cache = true,
        can_change_alpha_head = true,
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
        micro_frames = { color = rgba(C.dim), font = FONT_TEXT, size = 10, textymod = 1 },
        instance_cprops = {
            color = { 1, 1, 1, 1 },
            bg_r = comb[1], bg_g = comb[2], bg_b = comb[3], bg_alpha = 0.88,
            backdrop_texture = "Details Ground",
            show_sidebars = false,
            show_statusbar = false,
            hide_icon = true,
            desaturated_menu = true,
            menu_icons_alpha = 0.75,
            -- Menu icons on the right, the title alone on the left (tested 01.12.2026: on the
            -- left they lay over the title).
            menu_anchor = { 16, 1, side = 2 },
            menu_anchor_down = { 16, -2 },
            color_buttons = rgba(C.dim),
            -- Title bar: pitch with the window's name in Anton.
            titlebar_shown = true,
            titlebar_height = 20,
            titlebar_texture = BAR,
            titlebar_texture_color = rgba(pitch, 0.96),
            attribute_text = {
                enabled = true, side = 1, anchor = { 2, 3 }, shadow = false,
                text_face = FONT_HEAD, text_size = 13, text_color = rgba(C.text),
                show_timer = true, show_timer_always = true,
            },
            -- A hairline around the window, as on every BoroUI card.
            fullborder_shown = true,
            fullborder_color = rgba(C.hairStrong),
            fullborder_size = 1,
            rowareaborder_shown = false,
            wallpaper = { enabled = false },
            row_info = {
                height = 18,
                font_face = FONT_TEXT,
                font_size = 11,
                fixed_text_color = rgba(C.text),
                textL_outline = false, textR_outline = false,
                textL_outline_small = true, textR_outline_small = true,
                textL_outline_small_color = { 0, 0, 0, 0.8 }, textR_outline_small_color = { 0, 0, 0, 0.8 },
                texture = BAR,
                texture_class_colors = true,
                alpha = 0.85,
                -- The lane under the fill: comb, as in BoroUI's own meter skin.
                texture_background = BAR,
                texture_background_class_color = false,
                fixed_texture_background_color = rgba(comb, 0.9),
                -- The class colour mixed into comb, as in BoroUI's meter: a comb layer over the
                -- whole row (tested 01.12.2026: the priest's white bar left the white text unread).
                overlay_texture = BAR,
                overlay_color = rgba(comb, 0.45),
                space = { left = 1, right = -2, between = 1 },
                start_after_icon = true,
                use_spec_icons = true,
                no_icon = false,
                backdrop = { enabled = false },
            },
        },
    }
end

-- Installs the skin into Details (once Details is loaded).
function D.Install()
    if not (Details and type(Details.InstallSkin) == "function") then return false end
    register()
    return Details:InstallSkin(D.NAME, skinTable()) and true or false
end

-- Every open Details window takes the skin (out of combat; Details resets the window's look).
function D.ApplyToAll()
    if not (Details and type(Details.ListInstances) == "function") then return 0 end
    if not (Details.skins and Details.skins[D.NAME]) then D.Install() end
    local n = 0
    ns.Combat:Defer(function()
        for _, instance in Details:ListInstances() do
            if type(instance) == "table" and type(instance.ChangeSkin) == "function"
                and (type(instance.IsEnabled) ~= "function" or instance:IsEnabled()) then
                local ok = pcall(instance.ChangeSkin, instance, D.NAME)
                if ok then n = n + 1 end
            end
        end
        ns.Debug.Print(L("Details: BoroUI-Skin auf %d Fenster angewendet."):format(n))
    end)
    return n
end

ns.Skin:Register("Details", "Details", function()
    D.Install()
end)
