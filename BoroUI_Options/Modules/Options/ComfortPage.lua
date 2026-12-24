local ns = BoroUI_NS

-- Settings page "Komfort": helpers at merchants, trainers, loot and gossip (NpcSection.lua).
-- No module gate: these helpers have no module.
local P = {}
ns.ComfortPage = P

function P.Build()
    local s, f = ns.PageHead.Sheet({ page = "comfort" })
    ns.NpcOptions.Build(s, f)
    return ns.PageHead.Finish(s, f, nil)
end
