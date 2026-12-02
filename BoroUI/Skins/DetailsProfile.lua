local _, ns = ...
local L = ns.L

-- The Details! profile "BoroUI" as a ready template (wish 02.12.2026: a player's own Details profile
-- "als Vorlage in BoroUI aufnehmen"). Data: Skins/DetailsProfileData.lua, generated from the cleaned
-- tools/details-profile.json (settings only: two windows with the BoroUI skin and their place, number
-- format, update speed, segments). Read from Details' public source (functions/profiles.lua; nothing
-- copied, "All rights reserved"):
--   Details:GetProfile(name, false)          the profile or false
--   Details:CreateProfile(name)              a new profile from Details' defaults (false if it exists)
--   Details:SetProfileCProp(name, key, v)    sets one key of a profile (tables are copied)
--   Details:GetCurrentProfileName()          the active profile
--   Details:ApplyProfile(name, noSave)       switches to it: saves the active profile first (unless
--                                            noSave), builds the windows from profile.instances and
--                                            puts them at their saved place (profile_save_pos)
-- Why not Details:ImportProfile with an export text: it always switches, writes the export's
-- account and character data (playerData, globaData) into Details, resets Mythic+ and segment
-- settings account-wide and renames silently on a clash ("BoroUI2"). The profile API touches only
-- the one profile. No SavedVariables of Details are written directly, nothing runs without a click
-- or in combat, an existing "BoroUI" is filled anew only after the player said so (the button asks).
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

-- The template's windows: the owner's own look as exported (row height 30, no symbols, clear
-- ground), which since 02.12.2026 is also the skin's look (Skins/Details.lua, D.Template). The skin's
-- values (instance_cprops) only fill keys the template does not carry, two levels deep like Details'
-- own merge (frames/window_main.lua ChangeSkin); a ground the player set on the options page does
-- not go into the profile: the profile is the standard.
function P.Windows()
    local data = ns.DetailsProfileData
    local skin = ns.DetailsSkin and ns.DetailsSkin.SkinTable and ns.DetailsSkin.SkinTable()
    local cprops = skin and skin.instance_cprops or {}
    local out = {}
    for i, w in ipairs(data.instances) do
        -- The skin's values only fill what the template leaves open: the template is the owner's
        -- own look (row height 30, no symbols, clear ground; his word 02.12.2026) and wins.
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
        win.skin = P.NAME
        out[i] = win
    end
    return out
end

-- Creates (or, with overwrite, fills anew) the profile "BoroUI" and switches Details to it. Only
-- from the button's second click. Returns "ok", "exists" (not overwritten), "combat" or "missing".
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
    -- Switching saves the active profile first, except when it is "BoroUI" itself: that save would
    -- write the old windows over the template just set.
    local current = type(d.GetCurrentProfileName) == "function" and d:GetCurrentProfileName() or nil
    d:ApplyProfile(name, current == name)
    if ns.DetailsSkin then ns.Config:Get("detailsskin").version = ns.DetailsSkin.VERSION end
    ns.Debug.Print(L("Details-Profil „BoroUI“ angelegt; Details zeigt es jetzt. Dein vorheriges Profil bleibt in Details unter Optionen, Profile."))
    return "ok"
end
