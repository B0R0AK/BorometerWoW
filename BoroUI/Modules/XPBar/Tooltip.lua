local _, ns = ...
local L = ns.L

-- Tooltip and right-click menu of the experience bar. XP mode: the numbers in full, rested XP,
-- quest XP (ready and, if any, the whole log), the level after turning the quests in, XP of this
-- session, XP per hour and the time to the next level at that pace. The session lives in
-- Data.lua (never saved); the menu and the options page reset it.
local M = ns.XPBar
local D, XT = ns.XPData, ns.XPText
local C = ns.Theme.color
local NBSP = "\194\160"

local function row(label, value)
    local a, b = C.inkSoft, C.text
    GameTooltip:AddDoubleLine(label, value, a[1], a[2], a[3], b[1], b[2], b[3])
end
local function share(v, max) return ("%.1f" .. NBSP .. "%%"):format(max > 0 and v / max * 100 or 0) end

local function xpLines()
    local cur, max, rest = D.Num(UnitXP("player")), D.Num(UnitXPMax("player")), GetXPExhaustion()
    if not (cur and max) or ns.IsSecret(rest) then return false end
    local level = D.Num(UnitLevel("player")) or 0
    local fmt, now, q = BreakUpLargeNumbers, GetTime(), D.quest
    GameTooltip:SetText(L("Stufe %d"):format(level))
    row(L("Erfahrung"), ("%s / %s  (%s)"):format(fmt(cur), fmt(max), share(cur, max)))
    row(L("Bis zur nächsten Stufe"), fmt(math.max(0, max - cur)))
    rest = D.Num(rest) or 0
    if rest > 0 then row(L("Erholt"), ("%s  (%s)"):format(fmt(rest), share(rest, max))) end
    if q.doneN > 0 then
        row(L("Quests fertig (%d)"):format(q.doneN), ("%s  (%s)"):format(fmt(q.done), share(q.done, max)))
        local after = D.After(cur, max, level, q.done)
        local l = C.lite
        GameTooltip:AddDoubleLine(L("Nach Abgabe"), XT.After(after, fmt), C.inkSoft[1], C.inkSoft[2], C.inkSoft[3],
            l[1], l[2], l[3])
    end
    if q.allN > q.doneN then
        row(L("Alle Quests im Log (%d)"):format(q.allN), ("%s  (%s)"):format(fmt(q.all), share(q.all, max)))
    end
    local s = D.session
    if s.start then
        row(L("Diese Sitzung"), fmt(s.gained))
        local rate = D.PerHour(now)
        if rate then
            row(L("Pro Stunde"), fmt(math.floor(rate)))
            row(L("Bis zur Stufe (bei diesem Tempo)"), D.Duration(D.Eta(cur, max, now)) or "–")
        end
    end
    return true
end

function M.Tooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    if M.mode == "xp" then
        if not xpLines() then GameTooltip:Hide() return end
    elseif M.mode == "rep" then
        local d = C_Reputation and C_Reputation.GetWatchedFactionData and C_Reputation.GetWatchedFactionData()
        if not d then GameTooltip:Hide() return end
        GameTooltip:SetText(d.name or "")
        GameTooltip:AddLine(_G["FACTION_STANDING_LABEL" .. tostring(d.reaction)] or "", 1, 1, 1)
    elseif M.mode == "honor" then
        GameTooltip:SetText(L("Ehre, Stufe %d"):format(D.Num(UnitHonorLevel and UnitHonorLevel("player")) or 0))
    end
    local h = C.dimmer
    GameTooltip:AddLine(L("Rechtsklick: Sitzung zurücksetzen, Einstellungen"), h[1], h[2], h[3])
    GameTooltip:Show()
end

function M.ResetSession()
    D.ResetSession(GetTime())
    if M.Update then M.Update() end
end

function M.Menu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    GameTooltip:Hide()
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(L("Erfahrungsbalken"))
        root:CreateButton(L("Sitzung zurücksetzen"), M.ResetSession)
        root:CreateButton(L("Einstellungen öffnen"), function()
            if ns.Settings and ns.Settings.Open then ns.Settings:Open("xpbar") end
        end)
    end)
end
