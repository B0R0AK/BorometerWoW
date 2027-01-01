local _, ns = ...

-- Combo points on the nameplate (the small frame over a unit) of the player's target: one row of pips, shared
-- by all plates because there is only one target. In a fight the count is a "secret value" (addons may show it
-- but not read it): each pip is a small bar that takes the count as it is; pip 3 is full from 3 points on.
local M = ns.Nameplates
local Theme = ns.Theme
local C = Theme.color
local ClassPower, Slant = ns.OwnFramesModule.ClassPower, ns.OwnFramesModule.Slant
local plain = ns.IsPlain
local POINTS = Enum.PowerType and Enum.PowerType.ComboPoints or 4
local LEAN = 4       -- px a pip of the slanted designs leans
local most = 5       -- pips in the row
local live, owner    -- the row in the game, and the plate it hangs on

-- A dark edge, the empty pip, and over both the gold that fills it as a whole.
local function newPip(row, i)
    local pip = CreateFrame("StatusBar", nil, row)
    pip:SetMinMaxValues(i - 1, i)
    pip:SetStatusBarTexture(Theme.bar)
    pip:SetStatusBarColor(C.amber[1], C.amber[2], C.amber[3], 1)
    pip.back, pip.rest = M.Block(pip, "BACKGROUND", -1), M.Block(pip, "BACKGROUND", 0)
    M.Tint(pip.back, C.pitch, 0.9)
    M.Around(pip.back, pip, 1)
    M.Tint(pip.rest, C.ridge)
    pip.rest:SetAllPoints(pip)
    row.pips[i] = pip
    return pip
end

function M.ComboNew(f)
    local row = CreateFrame("Frame", nil, f)
    row.pips, row.kit = {}, Slant.Kit(row)
    return row
end

-- Under the bar. A running cast takes that room: the row steps below it. A place the player chose stays.
function M.ComboPlace(row, f)
    local parts = M.Design().parts
    local p, cast, at = parts.combo, parts.cast, f.at.cast
    local y = -(M.GAP + 2)
    if f.cast:IsShown() and not p.point and (p.x or 0) == 0 and (p.y or 0) == 0 then
        y = at.y - cast.height - M.GAP - (at.mode ~= "inside" and cast.size + 6 or 0)
        if parts.threatValue.show or parts.threatPercent.show then
            y = y - math.max(parts.threatValue.size, parts.threatPercent.size) - M.GAP
        end
    end
    local left = f.at.comboLeft  -- nil: in the middle
    M.Place(f, row, p, left and "TOPLEFT" or "TOP", left and "BOTTOMLEFT" or "BOTTOM", left or 0, y)
end

-- Sizes the row for n points in the form of the plate's design.
function M.ComboLay(row, f, n)
    local p, kit, plan = M.Design().parts.combo, row.kit, {}
    local w, h = p.width, p.size
    row:SetFrameLevel(f.over:GetFrameLevel() + 1)
    row:SetSize(n * w + (n - 1) * p.gap, h)
    kit.slope = math.min(LEAN, w / 3) / (Slant.LEAN * h)
    for i = 1, math.max(n, #row.pips) do
        local pip = row.pips[i] or newPip(row, i)
        pip:SetShown(i <= n)
        pip:SetSize(w, h)
        pip:ClearAllPoints()
        pip:SetPoint("LEFT", row, "LEFT", (i - 1) * (w + p.gap), 0)
        if f.slant then
            local ends = { Slant.Ends(kit, "pip" .. i, pip, h, false) }
            plan[pip.rest], plan[pip:GetStatusBarTexture()] = ends, ends
            plan[pip.back] = { Slant.Ends(kit, "back" .. i, pip.back, h + 2, false) }
        end
    end
    Slant.Cut(kit, plan)  -- an empty plan: straight boxes
    M.ComboPlace(row, f)
end

function M.ComboFill(row, points)
    for _, pip in ipairs(row.pips) do pip:SetValue(points) end
end

-- The highest count, when the game tells it; else the last known one.
local function askMost()
    local max = UnitPowerMax("player", POINTS)
    if plain(max) and type(max) == "number" and max > 0 then most = math.min(max, 10) end
end
local function update()
    local has = ClassPower.HasCombo()  -- a druid only in cat form
    live:SetShown(has)
    if has then M.ComboFill(live, GetComboPoints("player", "target")) end
end
local function handle(event)
    if not owner then return end
    if event == "UNIT_MAXPOWER" then
        askMost()
        M.ComboLay(live, owner, most)
    end
    update()
end
local function onEvent(_, event) ns.Debug.Guard("Nameplates", handle, event) end

-- Hangs the row on the plate of the target, or takes it off this plate. target: a plain yes or no.
function M.Combo(f, target)
    local foe = UnitCanAttack("player", f.unit)
    local _, class = ClassPower.HasCombo()
    if not (target and class and M.Design().parts.combo.show and not f.nameOnly and GetComboPoints)
        or plain(foe) and foe == false then return M.ComboDrop(f) end
    if owner ~= f then
        if not live then
            live = M.ComboNew(f)
            live:SetScript("OnEvent", onEvent)
        end
        owner = f
        live:SetParent(f)
        for _, e in ipairs({ "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }) do live:RegisterUnitEvent(e, "player") end
        -- Points moved to a new target keep their count, so no power event comes.
        pcall(live.RegisterEvent, live, "COMBO_TARGET_CHANGED")
        askMost()
        M.ComboLay(live, f, most)
    end
    update()
end

function M.ComboDrop(f)
    if owner ~= f then return end
    owner = nil
    live:UnregisterAllEvents()
    live:Hide()
end

-- The cast bar of this plate came or went.
function M.ComboDodge(f)
    if owner == f then M.ComboPlace(live, f) end
end

function M.ComboRow() return live, owner end  -- tests

ns.Perf:Scripts("Nameplates", "OnEvent", function(visit) if live then visit(live) end end)
