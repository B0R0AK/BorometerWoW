local _, ns = ...
local L = ns.L

-- A BoroUI skin for Details! Damage Meter (wish 01.12.2026). Details has a public skin interface:
-- Details:InstallSkin(name, table) adds a skin to its own skin list, and a window takes it with
-- instance:ChangeSkin(name). A skin is data: the window's frame art (`file`, one of Details' own
-- skin textures) and the window settings it overwrites (`instance_cprops`; the keys are those of
-- Details.instance_defaults, classes/include_instance.lua). Read from Details' public source,
-- nothing copied (its code is "All rights reserved"). Details no longer calls a skin's callback,
-- so the look comes from these settings, plus one thing settings cannot do: the class colour of a
-- row mixed into comb (a post-hook on the row's fill colour, only in windows with this skin).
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
D.VERSION = 2  -- raised with every change of the skin data: windows with the skin take it anew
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
            -- Ground: comb2, the warm content surface of BoroUI's cards (pure comb read as black).
            bg_r = C.comb2[1], bg_g = C.comb2[2], bg_b = C.comb2[3], bg_alpha = 0.94,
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
                height = 20,
                font_face = FONT_TEXT,
                font_size = 11.5,
                fixed_text_color = rgba(C.text),
                textL_outline = false, textR_outline = false,
                textL_outline_small = true, textR_outline_small = true,
                textL_outline_small_color = { 0, 0, 0, 0.8 }, textR_outline_small_color = { 0, 0, 0, 0.8 },
                texture = BAR,
                texture_class_colors = true,
                alpha = 1,
                -- The lane under the fill: comb, as in BoroUI's own meter skin.
                texture_background = BAR,
                texture_background_class_color = false,
                fixed_texture_background_color = rgba(comb, 0.9),
                -- (The mix itself is done per row below; Details' overlay stays off.)
                overlay_texture = BAR,
                overlay_color = { 0, 0, 0, 0 },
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

-- Rows of windows with this skin: Details colours a row's fill (row.textura) by class on every
-- refresh. The colour is mixed into comb and held below a brightness, as in BoroUI's own meter
-- (DMS.Mix, lightCap; tested 01.12.2026: the priest's white bar left the white text unread).
-- A post-hook on the fill's SetVertexColor, once per row, for windows that carry this skin.
local hookedRows = setmetatable({}, { __mode = "k" })
local busy = false
local function ours(instance) return type(instance) == "table" and instance.skin == D.NAME end

local function mix(tex, r, g, b, a)
    if busy or type(r) ~= "number" then return end
    local inst = hookedRows[tex]
    if not ours(inst) then return end
    local share, base = 0.62, C.comb
    local m1, m2, m3 = r * share + base[1] * (1 - share), g * share + base[2] * (1 - share), b * share + base[3] * (1 - share)
    local lum = 0.299 * m1 + 0.587 * m2 + 0.114 * m3
    if lum > 0.55 then
        local k = 0.55 / lum
        m1, m2, m3 = m1 * k, m2 * k, m3 * k
    end
    busy = true
    tex:SetVertexColor(m1, m2, m3, a or 1)
    busy = false
end

local function hookRows(instance)
    if not ours(instance) or type(instance.barras) ~= "table" then return end
    for _, row in ipairs(instance.barras) do
        local tex = type(row) == "table" and row.textura
        if tex and type(tex.SetVertexColor) == "function" and not hookedRows[tex] then
            hookedRows[tex] = instance
            hooksecurefunc(tex, "SetVertexColor", mix)
            local ok, r, g, b, a = pcall(tex.GetVertexColor, tex)
            if ok then mix(tex, r, g, b, a) end
        elseif tex and hookedRows[tex] then
            hookedRows[tex] = instance
        end
    end
end
D.HookRows = hookRows

-- Takes the skin (anew: Details only copies a skin's settings when the window switches to it,
-- so the window is taken off it first; tested 01.12.2026: a second click changed nothing).
local function take(instance)
    instance.skin = ""
    instance:ChangeSkin(D.NAME)
    hookRows(instance)
end

-- Every open Details window takes the skin (out of combat; Details resets the window's look).
function D.ApplyToAll()
    if not (Details and type(Details.ListInstances) == "function") then return 0 end
    if not (Details.skins and Details.skins[D.NAME]) then D.Install() end
    ns.Combat:Defer(function()
        local n = 0
        for _, instance in Details:ListInstances() do
            if type(instance) == "table" and type(instance.ChangeSkin) == "function"
                and (type(instance.IsEnabled) ~= "function" or instance:IsEnabled()) then
                if pcall(take, instance) then n = n + 1 end
            end
        end
        ns.Config:Get("detailsskin").version = D.VERSION
        ns.Debug.Print(L("Details: BoroUI-Skin auf %d Fenster angewendet."):format(n))
    end)
end

-- Two linked windows (wish 01.12.2026): window 1 damage, window 2 healing below it, both with
-- this skin, grouped by Details' own window snap (instance:MakeInstanceGroup; sides are
-- {left, bottom, right, top}, each the id of the window on that side). Window 2 is created when
-- it does not exist (Details:CreateInstance with `true` = the next free id) or switched on.
function D.CreateLinked()
    if not (Details and type(Details.GetInstance) == "function") then return false end
    if not (Details.skins and Details.skins[D.NAME]) then D.Install() end
    ns.Combat:Defer(function()
        local w1 = Details:GetInstance(1)
        if not w1 then return end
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
        -- What each shows: damage done above, healing done below (current segment).
        if type(w1.SetDisplay) == "function" then pcall(w1.SetDisplay, w1, w1.segmento or 0, 1, 1) end
        if type(w2.SetDisplay) == "function" then pcall(w2.SetDisplay, w2, w2.segmento or 0, 2, 1) end
        -- Window 1 stays where it is; window 2 goes below it (window 1 on window 2's top side).
        local linked = false
        if type(w2.MakeInstanceGroup) == "function" then
            local ok, res = pcall(w2.MakeInstanceGroup, w2, { false, false, false, w1.meu_id or 1 })
            linked = ok and res ~= false
        end
        ns.Config:Get("detailsskin").version = D.VERSION
        ns.Debug.Print(linked and L("Details: zwei gekoppelte Fenster (Schaden, darunter Heilung).")
            or L("Details: zwei Fenster mit BoroUI-Skin; koppeln ließen sie sich nicht, bitte in Details aneinanderziehen."))
    end)
    return true
end

-- Windows that already carry the skin: a newer skin version is taken anew, otherwise the window
-- is refreshed (fonts registered after Details built its windows come in then).
local function refreshOwn()
    if not (Details and type(Details.ListInstances) == "function") then return end
    local newer = (ns.Config:Get("detailsskin").version or 0) < D.VERSION
    local any = false
    for _, instance in Details:ListInstances() do
        if ours(instance) and type(instance.ChangeSkin) == "function" then
            any = true
            if newer then pcall(take, instance) else
                pcall(instance.ChangeSkin, instance, D.NAME)
                hookRows(instance)
            end
        end
    end
    if any then ns.Config:Get("detailsskin").version = D.VERSION end
end
D.RefreshOwn = refreshOwn

ns.Config:Register("detailsskin", { version = 0 })

ns.Skin:Register("Details", "Details", function()
    D.Install()
    -- New rows appear with more lines; Details re-applies the row settings there.
    if type(Details.InstanceRefreshRows) == "function" then
        hooksecurefunc(Details, "InstanceRefreshRows", function(self, instance)
            hookRows(instance or self)
        end)
    end
    local function later() ns.Debug.Guard("Skin:Details", refreshOwn) end
    later()
    ns.Events:Register("PLAYER_ENTERING_WORLD", D, function()
        later()
        if C_Timer and C_Timer.After then C_Timer.After(2, later) end
    end)
end)
