local ns = BoroUI_NS
local L = ns.L

-- The sample on the stage of the page "Damage Meter" (RowDesigner.lua): a small meter window with invented
-- names and numbers; the picture of window 2 and 3 is of the same make (MeterPreview.lua). Its frames
-- have the parts and names of Blizzard's, so the real skin (DamageMeterSkin.lua, Entries.lua,
-- RowDesign.lua) dresses them. Nothing is read from the damage meter.
local DMS, Theme = ns.DamageMeterSkin, ns.Theme
local C = Theme.color
local S = { state = "full" }
DMS.RowStage = S
S.STATES = { { "full", "Voll" }, { "close", "Knapp beieinander" }, { "one", "Eine Zeile" },
    { "long", "Lange Namen" }, { "big", "Große Zahlen" } }
local ROWS, OWN, SECONDS = 5, 2, 151   -- rows; place of the own row; length of the sample fight
local HEAD, LEFT, RIGHT = 32, 5, 1     -- Blizzard's head height and the rows' distance to the window
local BD = 18                          -- the same for the breakdown's card
local AMOUNTS = {
    full = { 1240000, 1080000, 870000, 640000, 410000 },
    close = { 1240000, 1232000, 1225000, 1217000, 1209000 },
    big = { 1284600000, 1102400000, 968300000, 742900000, 518700000 },
}
local NAMES = { "Grimmbart-Nebelforst", "Boro-Nathrezim", "Lunaria-Nebelforst", "Tannenhall-Eisenwacht", "Sturmfeder-Eisenwacht" }
local LONG = { "Grimmbartschildwall-Nebelforstwacht", "Boro-Nathrezim", "Lunariamondklinge-Nebelforstwacht",
    "Tannenhallwurzelruf-Eisenwachtfeste", "Sturmfederschwinge-Eisenwachtfeste" }
local CLASSES = { "MAGE", "WARRIOR", "ROGUE", "PRIEST", "HUNTER" }
local SPELLS = { 589, 8092, 15407, 585, 14914 }   -- Priest spells that every client knows
local windows = {}

local function plainStr(v) return type(v) == "string" and not ns.IsSecret(v) end
local function layoutValue(key) return ns.MeterLayout and ns.MeterLayout.Value(key) end

-- Height, width and text scale of the real rows, as last seen; before that Blizzard's settings.
local function dims(view)
    local real = DMS.RealRow[view] or {}
    local w = layoutValue("width")
    return math.max(10, math.min(40, real.h or layoutValue("barHeight") or 24)),
        math.max(150, math.min(320, real.w or w and w - LEFT - RIGHT or 260)),
        real.scale or (layoutValue("textSize") or 100) / 100
end
S.Dims = dims

-- Building ---------------------------------------------------------------------------------------------------
local function atlasTex(parent, atlas, w, h, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetAtlas(atlas)
    t:SetSize(w, h)
    t:SetPoint("CENTER")
    return t
end
local function button(parent, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b:EnableMouse(false)
    return b
end

-- Blizzard's own arrangement of a row; with a layout of our own the skin moves the parts afterwards.
local function blizzardStyle(e)
    local bar, h = e.StatusBar, e:GetHeight()
    e.Icon:SetSize(h, h)
    e.Icon:ClearAllPoints()
    e.Icon:SetPoint("LEFT")
    bar:ClearAllPoints()
    if e.Icon:IsShown() then bar:SetPoint("LEFT", e.Icon, "RIGHT", 0, 0) else bar:SetPoint("LEFT") end
    bar:SetPoint("TOP", e, "TOP", 0, -1)
    bar:SetPoint("BOTTOMRIGHT", e, "BOTTOMRIGHT", -4, 1)
    bar.Value:ClearAllPoints()
    bar.Value:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
    bar.Value:SetJustifyH("RIGHT")
    bar.Name:ClearAllPoints()
    bar.Name:SetPoint("LEFT", bar, "LEFT", 2, 0)
    bar.Name:SetPoint("RIGHT", bar.Value, "LEFT", -25, 0)
    bar.Name:SetJustifyH("LEFT")
end

local function newRow(parent)
    local e = CreateFrame("Frame", nil, parent)
    DMS.Staged[e] = true
    e.Icon = CreateFrame("Frame", nil, e)
    e.Icon.Icon = e.Icon:CreateTexture(nil, "ARTWORK")
    e.Icon.Icon:SetAllPoints()
    local bar = CreateFrame("StatusBar", nil, e)
    e.StatusBar = bar
    bar.Background = bar:CreateTexture(nil, "BACKGROUND")
    bar.BackgroundEdge = bar:CreateTexture(nil, "BACKGROUND")
    bar.Name = Theme:Text(bar, nil, C.text, "label")
    bar.Value = Theme:Text(bar, nil, C.text, "label")
    bar.Name:SetWordWrap(false)
    e.UpdateStyle = blizzardStyle
    function e:SetStatusBarColor(color) self.statusBarColor = color end
    function e:GetFormattedSourceNameText() return self.sourceName end
    function e:GetNameText() return ("%d. %s"):format(self.index, self.sourceName) end
    return e
end

local function newRows(win)
    win.rows = {}
    for i = 1, ROWS do win.rows[i] = newRow(win) end
    function win:EnumerateEntryFrames() return ipairs(self.rows) end
end

-- Some levels above the stage: the skin puts cards below the window.
local function newWindow(parent)
    local win = CreateFrame("Frame", nil, parent)
    win:SetFrameLevel(parent:GetFrameLevel() + 5)
    return win
end

-- A window with Blizzard's head: arrow and title, session letter, gear, minimize, time.
-- name: the skin reads the window's number from it; nil: the settings of all windows.
local function newMeter(parent, name)
    local win = newWindow(parent)
    if name then function win:GetName() return name end end
    win.Header = CreateFrame("Frame", nil, win)
    win.Header:SetPoint("TOPLEFT")
    win.Header:SetPoint("TOPRIGHT")
    win.Header:SetHeight(HEAD)
    win.SessionTimer = Theme:Text(win, nil, C.dim, "hint")
    win.SessionTimer:SetText("[2:31] ")
    local drop = button(win, 25, 25)
    win.DamageMeterTypeDropdown = drop
    drop.Arrow = atlasTex(drop, "common-dropdown-a-button", 18, 18)
    drop.TypeName = Theme:Text(drop, nil, C.text, "label")
    drop.TypeName:SetJustifyH("LEFT")
    drop.TypeName:SetWordWrap(false)
    drop.TypeName:SetText(L("Schaden"))
    local session = button(win, 18, 18)
    win.SessionDropdown = session
    session.Background = session:CreateTexture(nil, "BACKGROUND")
    session.Arrow = session:CreateTexture(nil, "ARTWORK")
    session.SessionName = Theme:Text(session, nil, C.text, "label")
    session.SessionName:SetText("C")
    win.SettingsDropdown = button(win, 27, 27)
    win.SettingsDropdown.Icon = atlasTex(win.SettingsDropdown, "common-dropdown-a-button-settings-shadowless", 27, 27)
    local minimize = button(win, 18, 19)
    win.MinimizeButton = minimize
    minimize:SetNormalAtlas("ui-questtrackerbutton-collapse-all")
    minimize:SetPushedAtlas("ui-questtrackerbutton-collapse-all-pressed")
    minimize:SetHighlightAtlas("ui-questtrackerbutton-red-highlight")
    local body = CreateFrame("Frame", nil, win)
    win.MinimizeContainer = body
    body:SetPoint("TOPLEFT", win.Header, "BOTTOMLEFT")
    body:SetPoint("BOTTOMRIGHT")
    body.Background = body:CreateTexture(nil, "BACKGROUND")
    body.Background:SetAllPoints()
    -- Parts the sample does without.
    body.NotActive, body.LocalPlayerEntry, body.SourceWindow = false, false, false
    newRows(win)
    win.InitEntry = function() end   -- the skin hooks it; here nobody calls it
    DMS.StageWindow(win)
    return win
end

-- The breakdown: a card with spell rows.
local function newBreakdown(parent)
    local win = newWindow(parent)
    win.Background = win:CreateTexture(nil, "BACKGROUND")
    win.Background:SetAllPoints()
    newRows(win)
    DMS.StageSource(win)
    return win
end

-- A window of its own beside the designer's; S.Paint fills it.
S.NewWindow = newMeter

function S.Build(canvas, mid)
    for view, make in pairs({ row = newMeter, spellRow = newBreakdown }) do
        local win = make(canvas)
        win:SetPoint("CENTER", mid, "CENTER", 0, 0)
        -- The designer's boxes lie on this frame, above the rows.
        win.over = CreateFrame("Frame", nil, win)
        win.over:SetAllPoints()
        win.over:SetFrameLevel(win:GetFrameLevel() + 40)
        windows[view] = win
    end
    S.windows = windows
    return windows
end

-- Drawing ------------------------------------------------------------------------------------------------------
-- The same button again: back to the full window.
function S.Set(state)
    S.state = state ~= S.state and state or "full"
    DMS.RowDesigner.Refresh()
end

local function short(n)
    if type(AbbreviateLargeNumbers) == "function" then
        local t = AbbreviateLargeNumbers(n)
        if plainStr(t) then return t end
    end
    return n >= 1e6 and ("%.1fM"):format(n / 1e6) or ("%.0fK"):format(n / 1e3)
end
-- The value in the client's own format; "Zahlen" in Edit Mode: minimal, compact, complete.
local function valueText(amount, share)
    local kind = layoutValue("numbers") or 1
    local name = kind == 0 and "MINIMAL" or kind == 2 and "COMPLETE" or "COMPACT"
    local text = rawget(_G, "DAMAGE_METER_ENTRY_FORMAT_" .. name)
    local ok, out = pcall(string.format, plainStr(text) and text or "", short(amount), short(amount / SECONDS),
        math.floor(share * 100 + 0.5))
    if ok and out ~= "" then return out end
    return kind == 0 and short(amount) or ("%s (%s)"):format(short(amount), short(amount / SECONDS))
end

local function spellOf(i)
    local n = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(SPELLS[i])
    local t = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(SPELLS[i])
    return plainStr(n) and n or L("Zauber"), t or "Interface\\Icons\\Spell_Shadow_ShadowWordPain"
end

-- Who stands in row i: name, class and symbol, as Blizzard would write them on the row.
local function identity(e, i, view, class)
    local tex = e.Icon.Icon
    if view == "spellRow" then
        local name, icon = spellOf(i)
        if S.state == "long" then name = name .. ": " .. spellOf(i % ROWS + 1) end
        e.sourceName = name
        tex:SetTexture(icon)
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        e.StatusBar.Name:SetText(name)
        return
    end
    local own = i == OWN or S.state == "one"
    -- The own class once; another row that has it takes the class of the own row's place.
    local cls = own and class or CLASSES[i] == class and CLASSES[OWN] or CLASSES[i]
    e.isLocalPlayer = own
    e.sourceName = own and NAMES[OWN] or (S.state == "long" and LONG or NAMES)[i]
    e.classFilename = cls
    e.iconAtlasElement = "classicon-" .. cls:lower()
    tex:SetAtlas(e.iconAtlasElement)
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    e.StatusBar.Name:SetText(e:GetNameText())
end

-- Fills a window in the view ("row" | "spellRow") with `count` rows (nil: all) and returns it and its
-- size. ghost: a switched-off part to show faintly; dragging: a part under the mouse is not cut off
-- at the row's edge.
function S.Paint(win, view, ghost, dragging, count)
    local bd = view == "spellRow"
    count = count or ROWS
    win:Show()
    local h, w, scale = dims(view)
    local gap = layoutValue("padding") or 4
    local x, y = bd and BD or LEFT, bd and -BD - (DMS.Config().bdHead and DMS.BD_HEAD or 0) or -HEAD - 2
    local W, H = w + x + (bd and BD or RIGHT), -y + count * h + (count - 1) * gap + (bd and BD or 6)
    win:SetSize(W, H)
    if not bd then win.MinimizeContainer.Background:SetAlpha((layoutValue("background") or 80) / 100) end
    local amounts = AMOUNTS[S.state] or AMOUNTS.full
    local total = 0
    for _, a in ipairs(amounts) do total = total + a end
    local _, class = UnitClass("player")
    class = plainStr(class) and class or "PRIEST"
    for i, e in ipairs(win.rows) do
        e:SetShown(i <= count and (i == 1 or S.state ~= "one"))
        e:SetSize(w, h)
        e:ClearAllPoints()
        e:SetPoint("TOPLEFT", win, "TOPLEFT", x, y - (i - 1) * (h + gap))
        e:SetClipsChildren(not dragging)
        e.index = i
        e.numberDisplayType = layoutValue("numbers") or 1
        e.value, e.valuePerSecond, e.sessionTotalValue = amounts[i], amounts[i] / SECONDS, total
        e.Icon:SetShown(bd or layoutValue("specIcon") ~= false)
        identity(e, i, view, class)
        local bar = e.StatusBar
        bar:SetMinMaxValues(0, amounts[1])
        bar:SetValue(amounts[i])
        bar.Value:SetText(valueText(amounts[i], S.state == "one" and 1 or amounts[i] / total))
        DMS.SplitValue(e)
        for _, fs in ipairs({ bar.Name, bar.Value }) do
            if fs.SetTextScale then fs:SetTextScale(scale) end
        end
        local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[bd and class or e.classFilename]
        e.isClassColorDesired = layoutValue("classColor") ~= false and type(color) == "table" and color.GetRGB ~= nil
        e:SetStatusBarColor(e.isClassColorDesired and color or false)   -- false: no class colour, amber
        e:UpdateStyle()
        if not bd then DMS.ApplyIdentity(e, true) end
        DMS.PaintRow(e)
        local part = ghost == "icon" and e.Icon or ghost == "name" and bar.Name or ghost == "value" and bar.Value
        if part then part:SetAlpha(0.4) end
    end
    if bd then
        win.sourceName, win.totalAmount = NAMES[OWN]:match("^[^-]+"), total
        win.damageMeterType = Enum.DamageMeterType and Enum.DamageMeterType.DamageDone
        DMS.FillHead(win)
    end
    return win, W, H
end
-- The designer's window of a view; the other one goes.
function S.Draw(view, ghost, dragging)
    windows[view == "spellRow" and "row" or "spellRow"]:Hide()
    return S.Paint(windows[view], view, ghost, dragging)
end

-- The first row carries the designer's boxes.
function S.Row(view) return windows[view].rows[1] end
function S.Part(view, key)
    local e = S.Row(view)
    return key == "icon" and e.Icon or key == "bar" and e.StatusBar or key == "name" and e.StatusBar.Name or e.StatusBar.Value
end
