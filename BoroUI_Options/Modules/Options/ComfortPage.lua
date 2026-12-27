local ns = BoroUI_NS

-- Settings page "Komfort": helpers at merchants, loot, trainers and gossip (NpcSection.lua), and the
-- rest mode (HudPage.lua). No module gate: these helpers have no module.
local P = {}
ns.ComfortPage = P

function P.Build()
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    ns.NpcOptions.Build(s, f)
    ns.HudPage.Rest(s, f)
    ns.FlatHead.Attach(s, f, { title = "Komfort" })
    return s.finish()
end
