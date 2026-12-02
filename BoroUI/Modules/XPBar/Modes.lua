local _, ns = ...
local L = ns.L

-- The other modes of the experience bar: the watched reputation (also at max level), honour,
-- and the thin second bar. Values of reputations and honour are not secret; the guards keep it
-- safe anyway.
local M = ns.XPBar
local Theme = ns.Theme
local C = Theme.color
local W = M.w
local NBSP = "\194\160"

local function texts(title, centre, percent, all)
    W.line:SetText(table.concat(all, "  ·  "))
    W.left:SetText(title)
    W.mid:SetText(centre)
    W.right:SetText(percent)
end

-- At max level: the watched reputation (Blizzard's reputation bar is hidden with its manager).
function M.ShowReputation()
    local data = C_Reputation and C_Reputation.GetWatchedFactionData and C_Reputation.GetWatchedFactionData()
    if not data or not data.name then return false end
    local lo, hi, now = data.currentReactionThreshold, data.nextReactionThreshold, data.currentStanding
    if not (lo and hi and now) or ns.IsSecret(now) or ns.IsSecret(hi) or ns.IsSecret(lo) then return false end
    W.holder:Show()
    M.mode = "rep"
    local max, cur = math.max(1, hi - lo), math.max(0, now - lo)
    W.bar:SetMinMaxValues(0, max)
    W.bar:SetValue(math.min(cur, max))
    M.ClearExtras()
    local o = M.cfg()
    local fmt = M.Fmt()
    local standing = _G["FACTION_STANDING_LABEL" .. tostring(data.reaction)] or ""
    local numbers = ("%s / %s"):format(fmt(cur), fmt(max))
    local percent = ("%.1f" .. NBSP .. "%%"):format(cur / max * 100)
    texts(data.name, o.show.numbers and ("%s  ·  %s"):format(standing, numbers) or standing,
        o.show.percent and percent or "", { data.name, standing, numbers, percent })
    return true
end

-- Honour (PvP): level and progress.
function M.ShowHonor()
    if not UnitHonor then return false end
    local cur, max, lvl = UnitHonor("player"), UnitHonorMax("player"), UnitHonorLevel and UnitHonorLevel("player")
    if not cur or not max or ns.IsSecret(cur) or ns.IsSecret(max) or max <= 0 then return false end
    W.holder:Show()
    M.mode = "honor"
    W.bar:SetMinMaxValues(0, max)
    W.bar:SetValue(math.min(cur, max))
    M.ClearExtras()
    local o = M.cfg()
    local fmt = M.Fmt()
    local title = L("Ehre, Stufe %d"):format(ns.XPData.Num(lvl) or 0)
    local numbers = ("%s / %s"):format(fmt(cur), fmt(max))
    local percent = ("%.1f" .. NBSP .. "%%"):format(cur / max * 100)
    texts(title, o.show.numbers and numbers or "", o.show.percent and percent or "", { title, numbers, percent })
    return true
end

-- The thin second bar: watched reputation or honour under (vertical: beside) the main bar.
function M.UpdateSecond()
    local sb = M.second
    if not sb then return end
    local kind = M.cfg().secondBar
    local cur, max, col
    if kind == "rep" then
        local d = C_Reputation and C_Reputation.GetWatchedFactionData and C_Reputation.GetWatchedFactionData()
        if d and d.name and d.currentStanding and not ns.IsSecret(d.currentStanding) then
            local lo, hi = d.currentReactionThreshold or 0, d.nextReactionThreshold or 1
            max, cur = math.max(1, hi - lo), math.max(0, d.currentStanding - lo)
            local fc = FACTION_BAR_COLORS and FACTION_BAR_COLORS[d.reaction]
            col = fc and { fc.r, fc.g, fc.b } or C.pos
        end
    elseif kind == "honor" and UnitHonor then
        cur, max = UnitHonor("player"), UnitHonorMax("player")
        if ns.IsSecret(cur) or ns.IsSecret(max) or not max or max <= 0 then cur = nil end
        col = C.neg
    end
    if not cur then sb:Hide() return end
    sb:SetMinMaxValues(0, max)
    sb:SetValue(math.min(cur, max))
    sb:SetStatusBarColor(col[1], col[2], col[3], 1)
    sb:Show()
end
