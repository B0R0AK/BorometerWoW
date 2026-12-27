local _, ns = ...
local L = ns.L

-- Recommended aura filters per role: one click sets the filters of the group, the raid tiers,
-- target, focus, bosses and the player. Only blocks that exist, and only their filters.
local OF = ns.OwnFramesModule

OF.AURA_ROLES = { { "healer", "Heiler" }, { "tank", "Tank" }, { "damage", "Schaden" } }
local ENEMY = { debuffs = { all = { "own" } }, buffs = { all = { "stealable" } } }
-- The one table of the sets: windows, then per kind the filters of each role ("all" = every role).
OF.AURA_ROLE_SETS = {
    { label = "Gruppe", frames = { "party" },
        debuffs = { healer = { "mine", "boss", "cc" }, tank = { "boss", "cc" }, damage = { "boss", "mine" } },
        buffs = { healer = { "hots", "defensive", "external" }, tank = { "defensive", "external" },
            damage = { "defensive" } } },
    { label = "Raidstufen", raid = true,
        debuffs = { healer = { "mine", "boss" }, tank = { "boss" }, damage = { "boss", "mine" } },
        buffs = { healer = { "hots", "defensive" }, tank = { "defensive" }, damage = { "defensive" } } },
    { label = "Ziel und Fokus", frames = { "target", "focus" }, debuffs = ENEMY.debuffs, buffs = ENEMY.buffs },
    { label = "Boss", frames = { "boss" }, debuffs = ENEMY.debuffs, buffs = ENEMY.buffs },
    { label = "Spieler", frames = { "player" }, debuffs = { all = { "all" } } },
}

-- The filters of one role as a set, without those this client does not know.
local function roleSet(row, kind, role)
    local set = {}
    for _, name in ipairs(row[kind][role] or row[kind].all) do
        if OF.AuraFilterKnown(kind, name) then set[name] = true end
    end
    if not next(set) then set.all = true end
    return set
end

-- Every stored block a role sets: fn(entry, kind, row). Reads the tables directly: FrameConfig
-- would create a missing one.
local function eachBlock(fn)
    local stored = ns.Config:Get("ownframes").frames
    for _, row in ipairs(OF.AURA_ROLE_SETS) do
        local keys = row.frames
        if row.raid then
            keys = {}
            for i, t in ipairs(OF.Raid.Tiers()) do keys[i] = t.id end
        end
        for _, key in ipairs(keys) do
            local els = type(stored[key]) == "table" and stored[key].elements
            for _, el in ipairs(OF.AURA_ELEMENTS) do
                local e = type(els) == "table" and els[el.key]
                if row[el.key] and type(e) == "table" then fn(e, el.key, row) end
            end
        end
    end
end

function OF.SetAuraRole(role)
    -- Empty hide: like the suggestions of a single block, nothing stays hidden.
    eachBlock(function(e, kind, row) OF.SetAuraFilters(kind, e, roleSet(row, kind, role), {}) end)
end

local function fits(e, kind, want)
    if next(OF.AuraHiddenSet(e)) then return false end
    local have = OF.AuraFilterSet(kind, e)
    for name in pairs(want) do if not have[name] then return false end end
    for name in pairs(have) do if not want[name] then return false end end
    return true
end
-- The role whose set every block has right now; nil when none does or several do.
function OF.AuraRole()
    local found
    for _, r in ipairs(OF.AURA_ROLES) do
        local ok = true
        eachBlock(function(e, kind, row) ok = ok and fits(e, kind, roleSet(row, kind, r[1])) end)
        if ok and found then return nil end
        if ok then found = r[1] end
    end
    return found
end

-- What a role sets, one line per window and kind.
function OF.AuraRoleLines(role)
    local lines = {}
    for _, row in ipairs(OF.AURA_ROLE_SETS) do
        for _, el in ipairs(OF.AURA_ELEMENTS) do
            if row[el.key] then
                local set, names = roleSet(row, el.key, role), {}
                for _, c in ipairs(OF.AURA_FILTERS[el.key]) do
                    if set[c[1]] then names[#names + 1] = L(c[2]) end
                end
                lines[#lines + 1] = ("%s, %s: %s"):format(L(row.label), L(el.label), table.concat(names, " + "))
            end
        end
    end
    return lines
end

-- The row on the page "Gruppe und Raid".
function OF.BuildAuraRoles(s, f)
    local choice = ns.UI.Choice(f, OF.AURA_ROLES, OF.AuraRole, OF.SetAuraRole, function()
        OF:ApplyChanged()
        s.refresh()
        OF.AuraChanged(f)
    end)
    for i, b in ipairs(choice.items) do
        b:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L(OF.AURA_ROLES[i][2]))
            for _, line in ipairs(OF.AuraRoleLines(self.value)) do ns.Theme:TipLine(GameTooltip, line, true) end
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    choice.FitTo = false  -- always three buttons: each has its own tooltip
    OF.auraRoleRow = s.row("Aurenfilter nach Rolle", choice)
    s.note("Setzt die Filter an Gruppe, Raid, Ziel, Fokus, Boss und Spieler; Größe und Platz bleiben")
    s.note("Eine Rolle ist markiert, solange alle Filter ihr entsprechen. Es ändern sich nur Aurenblöcke, die es schon gibt; an Ziel, Fokus und Spieler legst du sie im Designer an. „Ausblenden“ wird dabei zurückgesetzt.")
end
-- The way to it from other pages.
function OF.AuraRolesLink(s)
    s.action("Aurenfilter nach Rolle …", 210, "Heiler, Tank oder Schaden: Seite „Gruppe und Raid“", function()
        -- A row of the settings window: the options are loaded while it shows.
        ns.Settings:Open("groupframes", "allauras")
        ns.Settings:GoTo({ key = "groupframes", area = "allauras", obj = OF.auraRoleRow })
    end)
end
