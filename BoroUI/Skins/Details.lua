local _, ns = ...
local L = ns.L

-- BoroUI's two skins for Details!, through Details' public skin interface only.
-- No hook; combat data are never read. Only the total row is written into a window's own table,
-- because Details leaves it out of skins.
local Theme = ns.Theme
local C = Theme.color

local D = {}
ns.DetailsSkin = D
D.NAME = "BoroUI"
-- Raised with every change of the skin data: windows with the skin take it once (D.Migrate).
D.VERSION = 8
-- The skin's version as Details shows it; windows keep their look until the player clicks.
D.LOOK = 8
local MEDIA = "Interface\\AddOns\\BoroUI\\Media\\"
D.FILE = MEDIA .. "details-skin.tga"
-- The second skin (DetailsPoster.lua). The same picture without its ending: the game finds it, and a
-- window's picture still tells which of the two skins it carries.
D.POSTER_NAME = "BoroUI Plakat"
D.POSTER_FILE = MEDIA .. "details-skin"
local HEAD_FILE = MEDIA .. "details-head.tga"
-- Names in LibSharedMedia: Details looks fonts and textures up there by name.
local FONT_TEXT, FONT_HEAD, BAR, HEAD, GROUND = "BoroUI Text", "BoroUI Anton", "BoroUI Flach", "BoroUI Kopf", "BoroUI Fläche"
D.FONT_CAPS = "BoroUI Caps"
-- A skin every Details has: Details copies skin settings only on a switch, so step there and back.
local STEP = "Minimalistic"

-- bgAlpha: the ground's opacity the player set (nil: the template's); posterAlpha: the same for "Plakat"
-- (nil: clear). design: the skin BoroUI's buttons apply. slant: DetailsSlant.lua.
ns.Config:Register("detailsskin", { version = 0, design = "plain", slant = false })
local function cfg() return ns.Config:Get("detailsskin") end
function D.Design() return cfg().design == "poster" and "poster" or "plain" end
local function nameOf(design) return design == "poster" and D.POSTER_NAME or D.NAME end

local function rgba(c, a) return { c[1], c[2], c[3], a or c[4] or 1 } end

local function register()
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not lsm then return false end
    lsm:Register("font", FONT_TEXT, Theme.bodyBold)
    lsm:Register("font", FONT_HEAD, Theme.display)
    lsm:Register("font", D.FONT_CAPS, Theme.caps)
    lsm:Register("statusbar", BAR, Theme.bar)
    lsm:Register("statusbar", HEAD, HEAD_FILE)
    lsm:Register("background", GROUND, Theme.bar)
    return true
end

-- Keys of a template window that are no look (place, links, state, behaviour).
local NOT_LOOK = {
    posicao = true, libwindow = true, skin = true, skin_custom = true, hide_on_context = true, automation = true,
    auto_current = true, source_type = true, hide_out_of_combat = true, tooltip = true, line_no_tooltip = true,
    show_interrupt_casts = true, micro_displays_locked = true, menu_icons = true, auto_hide = true, scale = true,
    following = true, bars_grow_direction = true, bars_sort_direction = true, menu_alpha = true,
    strata = true, grab_on_top = true, ignore_mass_showhide = true, window_scale = true,
}
local function isLook(k)
    return type(k) == "string" and not NOT_LOOK[k] and not k:find("^__") and not k:find("^switch_")
        and not k:find("^clickthrough_") and not k:find("^hide_in_combat")
end
D.IsLook = isLook

-- The look of the template's first window; a fresh copy on every call.
function D.Template()
    local data = ns.DetailsProfileData
    local w = type(data) == "table" and type(data.instances) == "table" and data.instances[1]
    local out = {}
    if type(w) ~= "table" then return out end
    for k, v in pairs(w) do
        if isLook(k) then out[k] = type(v) == "table" and ns.Copy(v) or v end
    end
    -- The template holds bronze; another colour theme recolours it (DetailsProfile.lua).
    local P = ns.DetailsProfile
    if P and P.Recolor then P.Recolor(out, P.Theme()) end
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
function D.Ground(design)
    if (design or D.Design()) == "poster" then return cfg().posterAlpha or 0 end
    local own = cfg().bgAlpha
    if type(own) == "number" then return own end
    local t = D.Template()
    return type(t.bg_alpha) == "number" and t.bg_alpha or 0
end

-- The data of one skin; design: "plain" (nil) or "poster".
function D.SkinTable(design)
    local poster = design == "poster"
    local cprops = D.Template()
    if poster then D.PosterLook(cprops) end
    cprops.bg_alpha = D.Ground(design or "plain")
    return {
        file = poster and D.POSTER_FILE or D.FILE,
        author = "BoroUI",
        version = tostring(poster and D.POSTER_LOOK or D.LOOK),
        site = "",
        desc = poster and L("BoroUI-Plakat: große goldene Zahlen, Namen in Großbuchstaben, kein Kasten, Zeilenhöhe 24.")
            or L("BoroUI-Tafel: Rangliste mit Klassensymbol, Füllstand in einer Farbe, Summenzeile, Zeilenhöhe 22."),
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

-- Puts both skins into Details' skin list (Details loaded; also again after a setting changed).
function D.Install()
    if not (Details and type(Details.InstallSkin) == "function") then return false end
    register()
    for _, design in ipairs({ "poster", "plain" }) do
        local ok, res = pcall(Details.InstallSkin, Details, nameOf(design), D.SkinTable(design))
        if not (ok and res) then return false end
    end
    return true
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
D.Windows = windows

-- Which of BoroUI's skins a window carries, told by its skin art (instance:GetSkinTexture, public):
-- "plain", "poster" or nil.
function D.DesignOf(w)
    if type(w.GetSkinTexture) ~= "function" then return nil end
    local ok, file = pcall(w.GetSkinTexture, w)
    if not ok then return nil end
    return file == D.FILE and "plain" or file == D.POSTER_FILE and "poster" or nil
end
local function ours(w) return D.DesignOf(w) ~= nil end
D.Ours = ours

-- Two settings Details never copies from a skin: head buttons only under the mouse, and the total
-- row. The total row has no setter; Details' own options write the same fields.
function D.Extras(w)
    local tw = ns.DetailsProfileData and ns.DetailsProfileData.instances[1]
    if type(tw) ~= "table" then return end
    local hide = tw.auto_hide_menu
    if type(hide) == "table" and type(w.SetAutoHideMenu) == "function" then pcall(w.SetAutoHideMenu, w, hide.left, hide.right) end
    local total, own = tw.total_bar, w.total_bar
    if type(total) ~= "table" or type(own) ~= "table" then return end
    own.enabled, own.only_in_group, own.color = total.enabled, total.only_in_group, ns.Copy(total.color)
    -- The total row's fill in the colour theme (the template holds bronze).
    own.color[1], own.color[2], own.color[3] = C.thumb[1], C.thumb[2], C.thumb[3]
    own.icon = total.icon
    if type(w.InstanceRefreshRows) == "function" then pcall(w.InstanceRefreshRows, w) end
    if type(w.InstanceReset) == "function" then pcall(w.InstanceReset, w) end
end

-- The window takes the skin of a design (nil: the chosen one); one that has it steps onto Details'
-- default and back.
local function take(w, design)
    if type(w.ChangeSkin) ~= "function" then return false end
    design = design or D.Design()
    if D.DesignOf(w) == design then w:ChangeSkin(STEP) end
    w:ChangeSkin(nameOf(design))
    D.Extras(w)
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
        ns.DetailsSlant.Apply()
        ns.Debug.Print(L("Details: BoroUI-Skin auf %d Fenster angewendet."):format(n))
    end)
    return true
end

-- Sets the ground's opacity of a design (nil: the chosen one) in its skin data and on its windows.
function D.SetGround(alpha, design)
    design = design or D.Design()
    cfg()[design == "poster" and "posterAlpha" or "bgAlpha"] = alpha
    if not D.Install() then return end
    ns.Combat:Defer(function()
        for _, w in ipairs(windows()) do
            if D.DesignOf(w) == design and type(w.SetBackgroundAlpha) == "function" then pcall(w.SetBackgroundAlpha, w, alpha) end
        end
    end)
end

-- Windows that already carry the skin take the new version once; out of combat.
function D.Migrate()
    if (cfg().version or 0) >= D.VERSION then return end
    local list = windows()
    if #list == 0 then return end
    ns.Combat:Defer(function()
        if (cfg().version or 0) >= D.VERSION then return end
        local n, missed = 0, false
        for _, w in ipairs(list) do
            local design = D.DesignOf(w)
            if design then
                -- A window Details has not built yet cannot take it: tried again at the next login.
                if started(w) and pcall(take, w, design) then n = n + 1 else missed = true end
            end
        end
        if not missed then cfg().version = D.VERSION end
        if n > 0 then ns.Debug.Print(L("Details: BoroUI-Skin in neuer Fassung auf %d Fenster übernommen."):format(n)) end
    end)
end

-- Two linked windows with this skin, window 2 below window 1.
-- show1/show2: { attribute, sub attribute }.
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
        -- The template's sizes; the place stays.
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
        ns.DetailsSlant.Apply()
        ns.Debug.Print(linked and L("Details: zwei gekoppelte Fenster (Schaden, darunter Heilung).")
            or L("Details: zwei Fenster mit BoroUI-Skin; koppeln ließen sie sich nicht, bitte in Details aneinanderziehen."))
    end)
    return true
end

-- Installs both skins when Details loads; the one-time update follows once it has its windows.
ns.Skin:Register("Details", "Details", function()
    D.Install()
    local function later()
        ns.Debug.Guard("Skin:Details", D.Migrate)
        ns.Debug.Guard("Skin:DetailsSlant", ns.DetailsSlant.Apply)
    end
    later()
    ns.Events:Register("PLAYER_ENTERING_WORLD", D, function()
        later()
        if C_Timer and C_Timer.After then C_Timer.After(2, later) end
    end)
end)
