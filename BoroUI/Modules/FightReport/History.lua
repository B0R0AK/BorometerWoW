local _, ns = ...
local L = ns.L

-- The history: the last fights against one enemy as columns, all kept ones as a list. A click on a line
-- shows the card of that fight beside the window.
local M = ns.FightReport
local Theme = ns.Theme
local C = Theme.color

local H = {}
M.History = H

local W, PAD, COLUMNS, LINES, LINE = 420, 14, 8, 8, 24
local HEAD, BASE, HIGH = 46, 172, 78            -- BASE: the foot of the columns, from the top; HIGH: the best one
local TABLE = BASE + 34                         -- the heads over the list
local X = { len = 150, ps = 218, rank = 276 }   -- right edges in the list
local win, key, offset = nil, nil, 0

local function when(at)
    local day, now = date("%Y%m%d", at), time()
    local clock = date("%H:%M", at)
    if day == date("%Y%m%d", now) then return L("heute %s"):format(clock) end
    if day == date("%Y%m%d", now - 86400) then return L("gestern %s"):format(clock) end
    return date(L("%d.%m. %H:%M"), at)
end

local function choices()
    local out = {}
    for _, e in ipairs(M.Store.Foes()) do
        out[#out + 1] = { e.key, e.foe.heal and e.foe.name .. " · " .. L("Heilung") or e.foe.name }
    end
    return out
end

local function column(i)
    local x = PAD + (i - 0.5) * (W - 2 * PAD) / COLUMNS
    local c = { bar = win:CreateTexture(nil, "ARTWORK") }
    c.bar:SetTexture(Theme.bar)
    c.bar:SetWidth(30)
    c.bar:SetPoint("BOTTOM", win, "TOPLEFT", x, -BASE)
    c.value = M.Number(win, Theme.fs.base)
    c.value:SetPoint("BOTTOM", c.bar, "TOP", 0, 1)
    c.best = M.Caps(win)
    c.best:SetPoint("CENTER", win, "TOPLEFT", x, -BASE - 9)
    c.best:SetText(L("Best"))
    return c
end

local function line(i)
    local b = CreateFrame("Button", nil, win)
    b:SetSize(W - 2 * PAD + 12, LINE)
    b:SetPoint("TOPLEFT", PAD - 6, -(TABLE + 10 + (i - 1) * LINE))
    b.wash = Theme:Plate(b, { fill = C.pickWash, ring = false })
    b:SetHighlightTexture(Theme.bar)
    local hover = b:GetHighlightTexture()
    if hover then hover:SetVertexColor(unpack(C.tint)) end
    b.at = Theme:Text(b, nil, C.text, "label")
    b.at:SetPoint("LEFT", 6, 0)
    b.ps = M.Number(b, Theme.fs.md)
    b.len, b.rank = Theme:Text(b, nil, C.inkSoft, "label"), Theme:Text(b, nil, C.inkSoft, "label")
    for k, x in pairs(X) do b[k]:SetPoint("RIGHT", b, "LEFT", x - PAD + 6, 0) end
    b.change = Theme:Text(b, nil, C.dim, "label")
    b.change:SetPoint("RIGHT", -6, 0)
    b:SetScript("OnClick", function(self)
        win.pick = self.fight
        M.Card.Show(M.Store.Report(key, self.index))
        H.Refresh()
    end)
    return b
end

local function build()
    win = ns.UI.Dialog("Kampfverlauf", nil, W, TABLE + 10 + LINES * LINE + 30, true)
    _G.BoroUIFightHistory = win  -- named, so Escape closes it (UISpecialFrames)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BoroUIFightHistory") end
    win.foe = ns.UI.Dropdown(win.head, 170, choices, function() return key end, function(k) H.Open(k) end)
    win.foe:SetPoint("RIGHT", win.close, "LEFT", -4, 0)
    win.none = Theme:Text(win, nil, C.dim, "label")
    win.none:SetPoint("CENTER")
    win.none:SetText(L("Noch kein Kampf gespeichert."))

    win.caption = M.Caps(win, Theme.fs.xs)
    win.caption:SetPoint("LEFT", win, "TOPLEFT", PAD, -(HEAD + 14))
    M.Line(win, BASE + 20)
    win.heads = {}
    for k, word in pairs({ at = "Wann", len = "Dauer", ps = "DPS", rank = "Platz", change = "Zum vorigen" }) do
        local fs = M.Caps(win)
        fs:SetText(L(word))
        if k == "at" then fs:SetPoint("LEFT", win, "TOPLEFT", PAD, -TABLE)
        elseif k == "change" then fs:SetPoint("RIGHT", win, "TOPRIGHT", -PAD, -TABLE)
        else fs:SetPoint("RIGHT", win, "TOPLEFT", X[k], -TABLE) end
        win.heads[k] = fs
    end
    win.columns, win.lines = {}, {}
    for i = 1, COLUMNS do win.columns[i] = column(i) end
    for i = 1, LINES do win.lines[i] = line(i) end
    win.hint = Theme:Text(win, nil, C.dimmer, "hint")
    win.hint:SetPoint("BOTTOMLEFT", PAD, 10)
    win.hint:SetText(L("Klick auf eine Zeile zeigt deren Karte"))
    win:EnableMouseWheel(true)
    win:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta
        H.Refresh()
    end)
end

local function drawColumns(fights, best)
    local first, high = math.max(0, #fights - COLUMNS), 1
    for i = first + 1, #fights do high = math.max(high, fights[i].ps) end
    for i, c in ipairs(win.columns) do
        local f = fights[first + i]
        c.bar:SetShown(f ~= nil)
        c.value:SetShown(f ~= nil)
        c.best:SetShown(f ~= nil and f == best)
        if f then
            c.bar:SetHeight(math.max(2, HIGH * f.ps / high))
            -- The newest fight in gold, the others in a quiet bronze.
            local newest = first + i == #fights
            local ink = newest and C.gold or C.deep
            c.bar:SetVertexColor(ink[1], ink[2], ink[3], newest and 1 or 0.6)
            c.value:SetText(M.Short(f.ps))
        end
    end
end

local function drawLines(fights)
    offset = math.max(0, math.min(offset, #fights - LINES))
    for i, b in ipairs(win.lines) do
        local index = #fights - offset - i + 1  -- newest first
        local f = fights[index]
        b:SetShown(f ~= nil)
        if f then
            b.index, b.fight = index, f
            b.wash:SetShown(f == win.pick)
            b.at:SetText(when(f.at))
            b.len:SetText(M.Clock(f.len))
            b.ps:SetText(M.Short(f.ps))
            b.rank:SetText(f.rank and ("%d / %d"):format(f.rank, f.players) or "–")
            b.change:SetText(index > 1 and M.Change(f.ps, fights[index - 1].ps) or "")
        end
    end
end

function H.Refresh()
    if not H.Frame() then return end
    local foe = key and M.Store.Get(key)
    if not foe then
        -- Never opened, or this enemy was dropped: the one fought last.
        local first = M.Store.Foes()[1]
        key, foe = first and first.key, first and first.foe
    end
    local fights = foe and foe.fights or {}
    win.none:SetShown(not foe)
    win.caption:SetText(foe and L("%s · letzte %d Kämpfe"):format(foe.heal and L("Heilung pro Sekunde") or L("Schaden pro Sekunde"), COLUMNS) or "")
    for _, fs in pairs(win.heads) do fs:SetShown(foe ~= nil) end
    win.heads.ps:SetText(foe and foe.heal and "HPS" or "DPS")
    win.hint:SetShown(foe ~= nil)
    win.foe:SetShown(foe ~= nil)
    if foe then win.foe:Refresh() end
    drawColumns(fights, foe and M.Store.Best(foe))
    drawLines(fights)
end

-- foe: the key of an enemy in the store; nil: the one fought last.
function H.Open(foe)
    if not win then build() end
    local list = M.Store.Foes()
    local want = foe and M.Store.Get(foe) and foe or list[1] and list[1].key
    if want ~= key or not win:IsShown() then
        key, offset = want, 0
        local fights = key and M.Store.Get(key).fights
        win.pick = fights and fights[#fights]
    end
    win:Show()
    H.Refresh()
    M.Card.Place()
end

function H.Hide()
    if not H.Frame() then return false end
    win:Hide()
    return true
end

-- The window while it is open, else nil.
function H.Frame() return win and win:IsShown() and win or nil end
