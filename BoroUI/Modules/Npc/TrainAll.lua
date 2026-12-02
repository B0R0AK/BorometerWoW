local _, ns = ...
local L = ns.L

-- "Alles lernen" at a class trainer (wish 02.12.2026): one button with the sum of everything that
-- can be learned now, a question on the second click, then one service after the other.
--   * One at a time: BuyTrainerService, then wait for the trainer's answer (TRAINER_UPDATE), read
--     the list again and only then, INTERVAL seconds later, the next. A service that is still
--     offered after an update is waited for; it is never bought twice, and without an answer
--     within TIMEOUT seconds (the server refused) the run stops.
--   * It stops when the gold does not cover the next service, when the window closes, when no
--     answer comes and when Blizzard asks something (CONFIRM_PROFESSION).
--   * Professions are left to Blizzard: learning one goes through Blizzard's question (it takes a
--     profession slot), so profession services are neither counted nor learned here and the
--     button does not show at profession trainers.
--   * The window is narrow: between the player's money and "Train" there is room for about
--     twelve letters. The button with the sum stands in the free strip under the title (where
--     profession trainers show their rank bar), the sum again as a quiet line beside "Train".
local Theme = ns.Theme
local C = Theme.color
local N = ns.Npc

local A = {}
ns.TrainAll = A
A.INTERVAL = 0.2
A.TIMEOUT = 3

local function isWidget(o) return type(o) == "table" end
local function number(v) return ns.IsPlain(v) and type(v) == "number" end
local function call(name, ...)
    local fn = rawget(_G, name)
    if type(fn) == "function" then return fn(...) end
end

-- What can be learned now, professions left out: { index, key, cost } each, the sum, and how many
-- profession services were skipped.
function A.Scan()
    local list, total, skipped = {}, 0, 0
    local n = call("GetNumTrainerServices")
    for i = 1, number(n) and n or 0 do
        local name, kind, _, _, sub = call("GetTrainerServiceInfo", i)
        if kind == "available" and type(name) == "string" then
            local cost, profession = call("GetTrainerServiceCost", i)
            if profession then
                skipped = skipped + 1
            elseif number(cost) and cost >= 0 then
                list[#list + 1] = { index = i, key = name .. "|" .. tostring(sub or ""), cost = cost }
                total = total + cost
            end
        end
    end
    return list, total, skipped
end

local run  -- { count, sum, pending = { key, cost }, token }

local function report(reason)
    local r = run
    run = nil
    if not r then return end
    local text = L("Gelernt: %d für %s"):format(r.count, N.Money(r.sum))
    if reason then text = text .. " (" .. L(reason) .. ")" end
    if r.count > 0 or reason then N.Say(text) end
    A.Paint()
end

local step

-- The trainer answered (or the list is read for the first time).
local function settle()
    local r = run
    if not r then return end
    local list = A.Scan()
    local p = r.pending
    if p then
        -- Still offered: this update was not the answer (or the trainer refused). Keep waiting;
        -- without an answer the timeout ends the run. It is never bought a second time.
        for _, e in ipairs(list) do
            if e.key == p.key then return end
        end
        r.pending = nil
        r.count, r.sum = r.count + 1, r.sum + p.cost
    end
    if #list == 0 then return report() end
    r.token = r.token + 1
    local token = r.token
    C_Timer.After(A.INTERVAL, function() if run == r and r.token == token then step() end end)
end

step = function()
    local r = run
    if not r then return end
    if not A.open then return report("abgebrochen: Fenster geschlossen") end
    if call("StaticPopup_Visible", "CONFIRM_PROFESSION") then return report("abgebrochen: Blizzard fragt nach") end
    local list = A.Scan()
    local e = list[1]
    if not e then return report() end
    local money = call("GetMoney")
    if not number(money) or money < e.cost then return report("abgebrochen: zu wenig Gold") end
    r.pending = { key = e.key, cost = e.cost }
    r.token = r.token + 1
    local token = r.token
    BuyTrainerService(e.index)
    C_Timer.After(A.TIMEOUT, function()
        if run == r and r.token == token and r.pending then
            r.pending = nil
            report("abgebrochen: keine Antwort des Lehrers")
        end
    end)
end

function A.IsRunning() return run ~= nil end

function A.Start()
    if run or not A.open or type(rawget(_G, "BuyTrainerService")) ~= "function" then return false end
    if call("IsTradeskillTrainer") then return false end
    if #A.Scan() == 0 then return false end
    run = { count = 0, sum = 0, token = 0 }
    step()
    A.Paint()
    return true
end

function A.Stop() report("abgebrochen") end

-- The button and the quiet line ----------------------------------------------------------------
local button, line

local function build(win)
    local UI, K = ns.UI, ns.DesignKit
    local b
    b = UI.Button(win, "Alles lernen", 220, function()
        if run then return A.Stop() end
        if b.confirm.Click() then return end
        local list, total = A.Scan()
        if #list == 0 then return end
        b.confirm.Arm(L("Wirklich %d lernen? %s"):format(#list, N.Money(total)), function() A.Start() end)
    end)
    b:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -31)
    b.confirm = K.Confirm(b, "Alles lernen", 6)
    -- The label carries the sum: after the question it is written again.
    local disarm = b.confirm.Disarm
    function b.confirm.Disarm()
        disarm()
        A.Paint()
    end
    line = Theme:Text(win, nil, C.dim, "hint")
    line:SetJustifyH("RIGHT")
    return b
end

function A.Paint()
    local win = rawget(_G, "ClassTrainerFrame")
    if not isWidget(win) then return end
    local show = N.Cfg().trainAll and A.open and not call("IsTradeskillTrainer") and true or false
    local list, total = {}, 0
    if show then list, total = A.Scan() end
    if not run and #list == 0 then show = false end
    if not show then
        if button then
            button:Hide()
            line:Hide()
        end
        return
    end
    button = button or build(win)
    button:Show()
    if run then
        button.label:SetText(L("Lernt … (abbrechen)"))
    elseif not button.armed then
        button.label:SetText(L("Alles lernen (%s)"):format(N.Money(total)))
    end
    local train = win.TrainButton or rawget(_G, "ClassTrainerTrainButton")
    line:ClearAllPoints()
    if isWidget(train) then line:SetPoint("RIGHT", train, "LEFT", -8, 0) else line:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -92, 8) end
    local money = call("GetMoney")
    if number(money) and money < total then
        line:SetText(L("Gold reicht nicht"))
    else
        line:SetText(L("Alles: %s"):format(N.Money(total)))
    end
    line:Show()
end
function A.Button() return button, line end  -- tests

A.watch = ns.PanelSkin.Watcher("TrainAll", function() A.Paint() end, { "TRAINER_UPDATE", "PLAYER_MONEY" })

ns.Events:Register("TRAINER_SHOW", A, function()
    A.open = true
    A.watch.Open()
end)
ns.Events:Register("TRAINER_UPDATE", A, function()
    if run and run.pending then ns.Debug.Guard("Npc:TrainAll", settle) end
end)
ns.Events:Register("TRAINER_CLOSED", A, function()
    A.open = false
    A.watch.Close()
    if run then report("abgebrochen: Fenster geschlossen") end
    if button then
        if button.armed then button.confirm.Disarm() end
        button:Hide()
        line:Hide()
    end
end)
