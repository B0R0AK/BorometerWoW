local _, ns = ...
local L = ns.L

-- Skins for windows of other addons (wish 30.11.2026: Dungeon Journal, Auctionator, Chattynator).
-- Their code is not at hand here, so the player picks the window: "/boro skin add" with the mouse
-- over it gives the top-level window under the pointer the generic window skin (Skin.Window) and
-- remembers its name; it is skinned again on every login as soon as it exists.
-- "/boro skin remove <name>" forgets it (Blizzard's look returns after /reload).
local Skin = ns.Skin

ns.Config:Register("customSkins", { names = {} })
local function cfg() return ns.Config:Get("customSkins") end

-- Skinned names: each once (review 30.11.2026: this ran on every ADDON_LOADED and queued a
-- deferred job each time in combat). Not while the skins are switched off as a whole.
local applied = {}
local function apply(name)
    if applied[name] or not ns.Config:IsModuleEnabled("Skins") then return applied[name] or false end
    local f = _G[name]
    if not Skin.IsWidget(f) then return false end
    applied[name] = true
    ns.Combat:Defer(ns.Debug.Guard, "Skin:" .. name, Skin.Window, f)
    return true
end

function Skin.ApplyCustom()
    for name in pairs(cfg().names) do apply(name) end
end

-- The top-level frame under the mouse (its parent is UIParent).
local function windowUnderMouse()
    local f = GetMouseFoci and GetMouseFoci()[1] or (GetMouseFocus and GetMouseFocus())
    while Skin.IsWidget(f) and f.GetParent and f:GetParent() and f:GetParent() ~= UIParent do
        f = f:GetParent()
    end
    if not Skin.IsWidget(f) or f == UIParent or f == WorldFrame then return nil end
    return f
end

function Skin.AddCustom()
    local f = windowUnderMouse()
    local name = f and f:GetName()
    if not name or name:find("^Borometer") then
        ns.Debug.Print(L("Kein benanntes Fenster unter der Maus. Maus über das Fenster halten und /boro skin add eingeben."))
        return
    end
    cfg().names[name] = true
    apply(name)
    ns.Debug.Print(L("Skin für %s gespeichert (entfernen: /boro skin remove %s)."):format(name, name))
end

function Skin.RemoveCustom(name)
    if name and cfg().names[name] then
        cfg().names[name] = nil
        ns.Debug.Print(L("%s vergessen, Blizzards bzw. das eigene Aussehen kommt nach /reload zurück."):format(name))
    else
        local list = {}
        for n in pairs(cfg().names) do list[#list + 1] = n end
        ns.Debug.Print(L("Eigene Fenster: %s"):format(#list > 0 and table.concat(list, ", ") or "-"))
    end
end

local owner = {}
ns.Events:Register("PLAYER_LOGIN", owner, Skin.ApplyCustom)
ns.Events:Register("ADDON_LOADED", owner, function() if ns.Config.ready then Skin.ApplyCustom() end end)
