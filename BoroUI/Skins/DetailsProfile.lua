local _, ns = ...
local L = ns.L

-- The Details! profile "BoroUI" as a template, through Details' profile API only.
-- Nothing runs without a click or in combat; no SavedVariables of Details are written directly.
local P = {}
ns.DetailsProfile = P
P.NAME = "BoroUI"

local function api()
    local d = Details
    return type(d) == "table" and type(d.GetProfile) == "function" and type(d.CreateProfile) == "function"
        and type(d.SetProfileCProp) == "function" and type(d.ApplyProfile) == "function" and d or nil
end
P.Available = function() return api() ~= nil end

local function copy(v) return type(v) == "table" and ns.Copy(v) or v end

-- Does Details have the profile of this theme already?
function P.Exists(theme)
    local d = api()
    if not d then return false end
    local ok, prof = pcall(d.GetProfile, d, P.Name(theme), false)
    return ok and type(prof) == "table"
end

-- The colour theme in use (Media/Look.lua); "bronze" is the template as stored.
function P.Theme()
    local look = ns.Look
    local key = look.inUse and look.inUse.surface
    return look.Surface(key) and key or "bronze"
end

-- One profile per colour theme: "BoroUI", "BoroUI Samtgrün", "BoroUI Schwarz".
function P.Name(theme)
    theme = theme or P.Theme()
    for _, e in ipairs(ns.Look.SURFACES) do
        if e[1] == theme and e[3] then return P.NAME .. " " .. L(e[2]) end
    end
    return P.NAME
end

-- The template holds bronze; for another theme its three surface colours follow.
local function recolor(win, theme)
    local sf = ns.Look.Surface(theme)
    if not sf then return end
    local function set(t, c, k)
        if type(t) == "table" then t[1], t[2], t[3] = c[1] * k, c[2] * k, c[3] * k end
    end
    local row = type(win.row_info) == "table" and win.row_info or {}
    set(row.fixed_texture_background_color, sf.color.comb, 1)
    set(row.overlay_color, sf.color.comb, 1)
    set(row.fixed_texture_color, sf.color.ridge, 1)  -- the rows' fill
    set(win.titlebar_texture_color, sf.color.ridge, 1.25)
end
P.Recolor = recolor

-- The template's windows; the skin's values only fill keys the template leaves open.
function P.Windows(theme)
    local data = ns.DetailsProfileData
    local skin = ns.DetailsSkin and ns.DetailsSkin.SkinTable and ns.DetailsSkin.SkinTable()
    local cprops = skin and skin.instance_cprops or {}
    local out = {}
    for i, w in ipairs(data.instances) do
        -- The template wins over the skin's values.
        local win = copy(w)
        for k, v in pairs(cprops) do
            if type(v) == "table" then
                if type(win[k]) ~= "table" then win[k] = {} end
                for k2, v2 in pairs(v) do
                    if win[k][k2] == nil then win[k][k2] = copy(v2) end
                end
            elseif win[k] == nil then
                win[k] = v
            end
        end
        recolor(win, theme or P.Theme())
        win.skin = P.NAME
        out[i] = win
    end
    return out
end

-- Creates (or, with overwrite, refills) the profile and switches to it.
-- `theme`: a key of Look.SURFACES, nil = the one in use. Returns "ok", "exists", "combat" or "missing".
function P.Create(overwrite, theme)
    local d = api()
    if not d then
        ns.Debug.Print(L("Details ist nicht geladen."))
        return "missing"
    end
    if InCombatLockdown() then
        ns.Debug.Print(L("Details-Profil: im Kampf nicht möglich, bitte danach noch einmal."))
        return "combat"
    end
    theme = theme or P.Theme()
    local name = P.Name(theme)
    if P.Exists(theme) then
        if not overwrite then
            ns.Debug.Print(L("Details-Profil „%s“ gibt es schon; nichts geändert."):format(name))
            return "exists"
        end
        -- Back to Details' defaults first, so nothing of the old fill stays beside the template.
        if type(d.default_profile) == "table" then
            for k, v in pairs(d.default_profile) do d:SetProfileCProp(name, k, v) end
        end
    elseif not d:CreateProfile(name) then
        ns.Debug.Print(L("Details-Profil ließ sich nicht anlegen."))
        return "missing"
    end
    for k, v in pairs(ns.DetailsProfileData.profile) do d:SetProfileCProp(name, k, v) end
    d:SetProfileCProp(name, "instances", P.Windows(theme))
    -- The skin must be in Details' list before the windows are built, or Details falls back to its own.
    if ns.DetailsSkin then ns.DetailsSkin.Install() end
    -- Switching saves the active profile first, except "BoroUI" itself (it would overwrite the template).
    local current = type(d.GetCurrentProfileName) == "function" and d:GetCurrentProfileName() or nil
    d:ApplyProfile(name, current == name)
    if ns.DetailsSkin then ns.Config:Get("detailsskin").version = ns.DetailsSkin.VERSION end
    ns.Debug.Print(L("Details-Profil „%s“ angelegt; Details zeigt es jetzt. Dein vorheriges Profil bleibt in Details unter Optionen, Profile."):format(name))
    return "ok"
end
