local _, ns = ...

-- Fight report: after every fight the player's own numbers are taken from Blizzard's damage meter and
-- kept. A card shows one fight, the history all fights against the same enemy.
-- In combat the meter's numbers are secret values (the game shows them, addons may not read them), so
-- nothing is read before the fight is over.
local M = ns:NewModule("FightReport")
ns.FightReport = M
M.live = true  -- on and off at once, no reload needed (ModulesPage.lua)

ns.Config:Register("fightreport", {
    card = false,      -- open the card by itself after a fight
    minTime = 20,      -- seconds; shorter fights are not kept
    showTime = 12,     -- seconds until a card that opened by itself fades
    where = "always",  -- when it may open by itself: always | group | solo
})
function M.cfg() return ns.Config:Get("fightreport") end

-- Texts ------------------------------------------------------------------------------------------
local NB = "\194\160"  -- a space that never breaks the line

-- 940 · 4.1K · 551K · 1.4M
function M.Short(n)
    if n < 999.5 then return ("%d"):format(math.floor(n + 0.5)) end
    if n < 9950 then return ("%.1fK"):format(n / 1e3) end
    if n < 999500 then return ("%dK"):format(math.floor(n / 1e3 + 0.5)) end
    return ("%.1fM"):format(n / 1e6)
end

-- "+8 %" or "−3 %"; nil when there is nothing to compare with.
function M.Change(now, before)
    if not before or before <= 0 then return nil end
    local p = math.floor((now / before - 1) * 100 + 0.5)
    local sign = p > 0 and "+" or p < 0 and "\226\136\146" or ""
    return ("%s%d%s%%"):format(sign, math.abs(p), NB)
end

function M.Clock(seconds)
    local s = math.floor(seconds + 0.5)
    return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end

-- When the fight is over -----------------------------------------------------------------------------
local FIRST, AGAIN, TRIES = 0.5, 1, 8
local boss  -- the boss fight: { id, name, on = still running }
local wait  -- the fight that is over and not read yet: { tries, last }

local function mayOpen()
    local where = M.cfg().where
    return M.cfg().card and (where == "always" or (where == "group") == (IsInGroup() and true or false))
end

-- A new report: into the store, the info fields and the open windows.
local function keep(report)
    local f, last = report.fight, M.Last()
    if f.len < M.cfg().minTime then return end
    -- The meter still shows the fight before (it records nothing right now).
    last = last and last.fight
    if last and last.done == f.done and last.heal == f.heal and last.len == f.len then return end
    M.Store.Add(report)
    M.last = report
    M.Changed()
    if mayOpen() then M.Card.Show(report, true) end
end

local function try(w)
    if wait ~= w or InCombatLockdown() then return end
    w.tries, w.last = w.tries + 1, GetTime()
    local report = M.Reader.Read(boss)
    if report == nil and w.tries < TRIES then return false end  -- still secret
    wait, boss = nil, nil
    if report then keep(report) end
    return true
end
local function byTimer(w)
    if try(w) == false then ns.Scheduler:After(AGAIN, byTimer, w) end
end

local function over()
    -- A dead player leaves combat while the boss fight goes on: wait for its end.
    if InCombatLockdown() or (boss and boss.on) then return end
    wait = { tries = 0, last = GetTime() }
    ns.Scheduler:After(FIRST, byTimer, wait)
end

-- The meter says it has new numbers: they come in bursts, one look is enough.
local function updated()
    if wait and GetTime() - wait.last >= 0.3 then try(wait) end
end

local function begins()
    wait = nil
    if boss and not boss.on then boss = nil end
    M.Card.Hide()
end

local EVENTS = {
    PLAYER_REGEN_DISABLED = begins,
    PLAYER_REGEN_ENABLED = over,
    DAMAGE_METER_CURRENT_SESSION_UPDATED = updated,
    DAMAGE_METER_COMBAT_SESSION_UPDATED = updated,
    ENCOUNTER_START = function(_, _, id, name)
        wait = nil
        if ns.IsPlain(id) then boss = { id = id, name = ns.IsPlain(name) and name or nil, on = true } end
    end,
    ENCOUNTER_END = function()
        if not boss then return end
        boss.on = false
        over()
    end,
    -- Left through a loading screen: the end of a boss fight may never arrive.
    PLAYER_ENTERING_WORLD = function() boss = nil end,
}

-- The module ---------------------------------------------------------------------------------------
local ID, F = "FightReport", ns.MinimapFields

-- The newest fight, also from an earlier session; nil without one.
function M.Last()
    if not M.last then M.last = M.Store.Newest() end
    return M.last
end

-- Fights came or went: the info fields and an open history follow.
function M.Changed()
    F.Mark("fight")
    if ns.Config:Get("infobar").enabled then ns.InfoBar.Refresh() end
    M.History.Refresh()
end

function M.Clear()
    M.Store.Clear()
    M.last = nil
    M.Card.Hide()
    M.Changed()
end

function M:OnEnable()
    if not M.holder then
        -- Only the place: the card is built when it is first shown. Narrow, so the usually empty place
        -- pushes no other element away on a small screen (Core/MoverFit.lua).
        M.holder = CreateFrame("Frame", "BorometerFightReport", UIParent)
        M.holder:SetSize(46, M.Card.HEAD)
        M.holder:Hide()
        ns.Mover:Register(M.holder, ID, { "TOP", "TOP", 0, -120 }, "Kampfbericht")
    end
    ns.Mover:SetActive(ID, true)
    if type(C_DamageMeter) ~= "table" then return end
    for event, fn in pairs(EVENTS) do ns.Events:Register(event, M, fn) end
end

function M:OnDisable()
    ns.Events:UnregisterAll(M)
    wait, boss = nil, nil
    ns.Mover:SetActive(ID, false)
    M.Card.Hide()
    M.History.Hide()
    M.Changed()
end

-- /boro fight and /boro history, the buttons of the settings and the info field.
local function ready()
    if M:IsEnabled() then return true end
    ns.Debug.Print("Der Kampfbericht ist ausgeschaltet.")
end
function M.ToggleCard()
    if not ready() or M.Card.Hide() then return end
    local report = M.Last()
    if report then M.Card.Show(report) else ns.Debug.Print("Noch kein Kampf gespeichert.") end
end
function M.ToggleHistory()
    if ready() and not M.History.Hide() then M.History.Open() end
end

-- A field for info bar and minimap: the last fight's number.
F.Register({
    key = "fight", label = "Letzter Kampf",
    parts = function()
        local r = M:IsEnabled() and M.Last()
        if r then return M.Short(r.fight.ps), r.heal and "HPS" or "DPS" end
    end,
    tip = function(_, add)
        local r = M:IsEnabled() and M.Last()
        if r then add(r.name, M.Clock(r.fight.len)) end
    end,
    hint = "Klick: Kampfbericht · Rechtsklick: Verlauf",
    click = function(_, mouse)
        if mouse == "RightButton" then M.ToggleHistory() else M.ToggleCard() end
    end,
})
