local _, ns = ...

-- Statistics tab (Forever): the switch only; the list is painted by Skins/CharacterLists.lua.
ns.Skin:Register("Statistics", "Blizzard_Statistics", function()
    local CS = ns.CharacterSkin
    CS.statistics = true
    if CS.IsOn() then ns.Debug.Guard("Skin:Statistics", CS.Paint) end
end)
