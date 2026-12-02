local _, ns = ...

-- Statistics (Forever's character window tab "Statistik", Blizzard_Statistics/Camelot): the list
-- is painted with the other list tabs of the character window (Skins/CharacterLists.lua: heads
-- in ash, rows with a shimmer, values bright on the right, the list over the whole width). This
-- entry is the tab's own switch on the page "Fenster"; it runs when Blizzard_Statistics loads.
ns.Skin:Register("Statistics", "Blizzard_Statistics", function()
    local CS = ns.CharacterSkin
    CS.statistics = true
    if CS.IsOn() then ns.Debug.Guard("Skin:Statistics", CS.Paint) end
end)
