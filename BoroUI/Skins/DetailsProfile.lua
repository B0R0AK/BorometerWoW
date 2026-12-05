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

-- Does Details have a profile of that name already?
function P.Exists()
    local d = api()
    if not d then return false end
    local ok, prof = pcall(d.GetProfile, d, P.NAME, false)
    return ok and type(prof) == "table"
end

-- The template holds bronze; with another colour theme in use its three surface colours follow.
local function recolor(win)
    local look = ns.Look
    if not (look.inUse and look.Surface(look.inUse.surface)) then return end
    local C = ns.Theme.color
    local function set(t, c, k)
        if type(t) == "table" then t[1], t[2], t[3] = c[1] * k, c[2] * k, c[3] * k end
    end
    local row = type(win.row_info) == "table" and win.row_info or {}
    set(row.fixed_texture_background_color, C.comb, 1)
    set(row.overlay_color, C.comb, 1)
    set(win.titlebar_texture_color, C.ridge, 1.25)
end

-- The template's windows; the skin's values only fill keys the template leaves open.
function P.Windows()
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
        recolor(win)
        win.skin = P.NAME
        out[i] = win
    end
    return out
end

-- Creates (or, with overwrite, refills) the profile and switches to it.
-- Returns "ok", "exists", "combat" or "missing".
function P.Create(overwrite)
    local d = api()
    if not d then
        ns.Debug.Print(L("Details ist nicht geladen."))
        return "missing"
    end
    if InCombatLockdown() then
        ns.Debug.Print(L("Details-Profil: im Kampf nicht möglich, bitte danach noch einmal."))
        return "combat"
    end
    local name = P.NAME
    if P.Exists() then
        if not overwrite then
            ns.Debug.Print(L("Details-Profil „BoroUI“ gibt es schon; nichts geändert."))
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
    d:SetProfileCProp(name, "instances", P.Windows())
    -- The skin must be in Details' list before the windows are built, or Details falls back to its own.
    if ns.DetailsSkin then ns.DetailsSkin.Install() end
    -- Switching saves the active profile first, except "BoroUI" itself (it would overwrite the template).
    local current = type(d.GetCurrentProfileName) == "function" and d:GetCurrentProfileName() or nil
    d:ApplyProfile(name, current == name)
    if ns.DetailsSkin then ns.Config:Get("detailsskin").version = ns.DetailsSkin.VERSION end
    ns.Debug.Print(L("Details-Profil „BoroUI“ angelegt; Details zeigt es jetzt. Dein vorheriges Profil bleibt in Details unter Optionen, Profile."))
    return "ok"
end
