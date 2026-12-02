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
-- Since 02.12.2026 the window settings are not written here but taken from the profile template
-- (D.Template: the look of the owner's own Details window, Skins/DetailsProfileData.lua), so the
-- skin, "two linked windows" and the profile "BoroUI" give the same picture: rows 30 px high
-- without symbols, flat bars in the class colour under a comb overlay (42 %), comb lane, name in
-- the text face, numbers in Anton and white ink (Glut rule: no gold in a list of numbers), a clear
-- ground, the title bar in pitch with the title in Anton, no border, no status bar, no side bars.
-- Every colour of the template is a token of Media/Theme.lua (tested). Combat data are never read.
local Theme = ns.Theme
local C = Theme.color

local D = {}
ns.DetailsSkin = D
D.NAME = "BoroUI"
-- Raised with every change of the skin data: windows that already carry the skin take the new
-- version once (D.Migrate). 4 = the redesign without hooks.
D.VERSION = 4
-- The skin's own version as Details shows it. 5 = the template's look (02.12.2026). The update level
-- above stays 4 on purpose: windows that carry the skin keep their look until the player clicks
-- (options page "Details"); BoroUI does not change a Details window by itself.
D.LOOK = 5
local MEDIA = "Interface\\AddOns\\BoroUI\\Media\\"
D.FILE = MEDIA .. "details-skin.tga"
local HEAD_FILE = MEDIA .. "details-head.tga"
-- Names in LibSharedMedia: Details looks fonts and textures up there by name.
local FONT_TEXT, FONT_HEAD, BAR, HEAD, GROUND = "BoroUI Text", "BoroUI Anton", "BoroUI Flach", "BoroUI Kopf", "BoroUI Fläche"
-- A skin every Details has (installed unconditionally, its own default): a window that already
-- carries "BoroUI" steps onto it and back, because Details copies a skin's settings only when the
-- window switches to it.
local STEP = "Minimalistic"

-- bgAlpha: the ground's opacity when the player set one (nil: the template's, clear). The older key
-- `ground` (default 0.92, the skin before the template) is no longer read.
ns.Config:Register("detailsskin", { version = 0 })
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

-- Keys of a template window that are no look: its place and links, its runtime state, and what it
-- does (when it hides, switches, takes clicks, which tooltip). The keys Details itself never takes
-- from a skin (classes/include_instance.lua, instance_skin_ignored_values) stand here too, so the
-- skin carries only what it can set.
local NOT_LOOK = {
    posicao = true, libwindow = true, skin = true, skin_custom = true, hide_on_context = true, automation = true,
    auto_current = true, source_type = true, hide_out_of_combat = true, tooltip = true, line_no_tooltip = true,
    show_interrupt_casts = true, micro_displays_locked = true, menu_icons = true, auto_hide = true, scale = true,
    following = true, bars_grow_direction = true, bars_sort_direction = true, auto_hide_menu = true, menu_alpha = true,
    total_bar = true, strata = true, grab_on_top = true, ignore_mass_showhide = true, window_scale = true,
}
local function isLook(k)
    return type(k) == "string" and not NOT_LOOK[k] and not k:find("^__") and not k:find("^switch_")
        and not k:find("^clickthrough_") and not k:find("^hide_in_combat")
end
D.IsLook = isLook

-- BoroUI's standard for Details (wish 02.12.2026: the profile "BoroUI" is "der BoroUI Standard Skin
-- für Details"): the look of the template's first window (Skins/DetailsProfileData.lua, generated
-- from tools/details-profile.json). One source: the skin, "two linked windows" and the profile all
-- read it from there. A fresh copy on every call (Details copies skin data into its windows).
function D.Template()
    local data = ns.DetailsProfileData
    local w = type(data) == "table" and type(data.instances) == "table" and data.instances[1]
    local out = {}
    if type(w) ~= "table" then return out end
    for k, v in pairs(w) do
        if isLook(k) then out[k] = type(v) == "table" and ns.Copy(v) or v end
    end
    return out
end

-- The size of the template's window `i` ({ w, h }, whole pixels) or nil.
function D.TemplateSize(i)
    local data = ns.DetailsProfileData
    local w = type(data) == "table" and type(data.instances) == "table" and data.instances[i]
    local n = type(w) == "table" and type(w.posicao) == "table" and w.posicao.normal
    if type(n) ~= "table" or type(n.w) ~= "number" or type(n.h) ~= "number" then return nil end
    return { math.floor(n.w + 0.5), math.floor(n.h + 0.5) }
end

-- The ground's opacity: BoroUI's own setting where the player moved it, else the template's.
function D.Ground()
    local own = cfg().bgAlpha
    if type(own) == "number" then return own end
    local t = D.Template()
    return type(t.bg_alpha) == "number" and t.bg_alpha or 0
end

function D.SkinTable()
    local cprops = D.Template()
    cprops.bg_alpha = D.Ground()
    return {
        file = D.FILE,
        author = "BoroUI",
        version = tostring(D.LOOK),
        site = "",
        desc = L("BoroUI-Standard: flache Balken in Klassenfarbe, Zeilenhöhe 30, ohne Symbole, durchsichtig, Anton im Kopf."),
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
        -- The window settings a window takes with the skin: the template's look, whole.
        instance_cprops = cprops,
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
    cfg().bgAlpha = alpha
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
        -- The template's sizes (Details' public instance:SetSize, which saves them itself); the
        -- place stays: window 1 where it is, window 2 below it.
        for i, w in ipairs({ w1, w2 }) do
            local size = D.TemplateSize(i)
            if size and type(w.SetSize) == "function" then pcall(w.SetSize, w, size[1], size[2]) end
        end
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
