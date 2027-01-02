local ns = BoroUI_NS
local L = ns.L

-- The stage of the unit frames as the content of the pages "Spieler, Ziel, Fokus" (UnitPage.lua) and
-- "Gruppe und Raid" (GroupPage.lua): left the picture, right the list of its parts over one card. The
-- card shows the page's own rows while the whole frame is picked, else only the fields of the picked
-- part. Both pages share one stage.
local OF = ns.OwnFramesModule
local D, K, G = OF.Designer, ns.DesignKit, OF.Designer.Get
local Theme = ns.Theme
local C = Theme.color
local GAP, BAR_H = 12, 66

local page, win, card, picker, add, bar  -- page: the one that shows the stage now
local last = "frame"                     -- the part shown last

-- Parts ---------------------------------------------------------------------------------------
-- What is picked: a part's key, "powerbar", "cast" or "frame" for the whole frame.
local function part()
    return D.Cast.picked and "cast" or D.Power.picked and "powerbar" or D.Picked() or "frame"
end
D.Part = part

function D.Unpick()
    D.Cast.picked, D.Power.picked = false, false
    D.Pick(nil)
end
function D.PickPart(key)
    if not (win and win:IsVisible()) then return end
    if key == "cast" then D.Cast.Pick()
    elseif key == "powerbar" then D.Power.Pick()
    elseif key == "frame" then D.Unpick()
    else D.Pick(key) end
end

local function choices()
    local out = { { "frame", "Ganzes Fenster" } }
    for _, c in ipairs(D.Choices()) do out[#out + 1] = c end
    local function bars(key, text, on) out[#out + 1] = { key, on and text or L("%s (aus)"):format(L(text)) } end
    if D.Power.Has() then bars("powerbar", "Kraftbalken", D.Power.IsOn()) end
    if D.Cast.Has() then bars("cast", "Zauberleiste", ns.CastBarModule.IsOn(D.Current())) end
    return out
end

-- A card of its own for a part, in the place of the usual fields.
function D.Panel()
    local p = CreateFrame("Frame", nil, card)
    p:SetPoint("TOPLEFT")
    p:SetSize(D.CARD_W, 1)
    p:Hide()
    return p
end

-- The fields were placed: the page's rows or the part's card show, as high as they need.
function D.onLaid()
    if not page then return end
    local now = part()
    page:SetShown(now == "frame")
    card:SetShown(now ~= "frame")
    picker:Refresh()
    -- What the undo button calls a change made here.
    win.undoSec = { areaLabel = D.FrameLabel(D.Current()), title = now ~= "frame" and picker.label:GetText() or "" }
    card.undoSec = win.undoSec
    card:SetHeight(math.max(1, D.fieldsH or 1))
    for _, flow in ipairs({ D._flow, D.Power.fields.flow, D.Auras.fields.flow }) do ns.PartValues.Mark(page, flow, now, nil, bar) end
    ns.ChangedList.Soon(page)
    ns.Settings:Relayout(page)
    if now == last then return end
    last = now
    if now == "frame" then page:Refresh() end
    ns.Settings.ScrollTo(0)
end

-- "Apply to all" beside a field of a part ---------------------------------------------------------
local PEERS = {
    texts = { label = "Einheitenfenster", keys = function() return ns.OwnFramesBlocks.SINGLES end,
        fits = function() return D.IsBaseText(D.Picked()) end },
    tiers = { label = "Raidstufen", keys = function()
        local keys = {}
        for i, t in ipairs(OF.Raid.Tiers()) do keys[i] = t.id end
        return keys
    end, fits = function() return true end },
    auras = { keys = OF.AuraBlockKeys, fits = function() return OF.AURA_PRESETS[D.Picked()] ~= nil end },
}
-- kind: which frames are siblings. choices: the values that can be handed on, nil: all of the control.
function D.Peer(control, kind, choices)
    local p, from = PEERS[kind], control.source or control
    local spec = { each = function(run)
        D.away = true
        for _, k in ipairs(OF.StoredFrames(p.keys())) do
            if k ~= D.Current() and (kind ~= "auras" or OF.AuraEntry(k, D.Picked())) then D.With(k, run) end
        end
        D.away = nil
    end }
    local b = ns.ApplyAll.Button(control, { get = from.get, set = from.set, choices = choices or from.choices }, spec, function()
        D.Apply()
        D.redraw()
    end)
    b:SetPoint("LEFT", control, "RIGHT", 1, 0)
    control.peer = b  -- tests
    local refresh = control.Refresh
    function control:Refresh(...)
        refresh(self, ...)
        spec.label = p.label or D.Picked() == "buffs" and "Buffs an Gruppe, Raid und Bossen" or "Debuffs an Gruppe, Raid und Bossen"
        local on = false
        for _, k in ipairs(p.keys()) do on = on or k == D.Current() end
        b:SetShown(on and p.fits())
        b:SetEnabled(not self.disabled and b.Known())
    end
end

-- The stage in the page -------------------------------------------------------------------------
local function build()
    local UI, surface = ns.UI, ns.Settings.surface
    card = CreateFrame("Frame", nil, ns.Settings.Body())
    card:SetPoint("TOPLEFT")
    card:SetSize(D.CARD_W, 1)
    card:Hide()
    Theme:Plate(card, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hairStrong, keepRing = true,
        section = true })
    D.Build(surface, card)
    win = D._state()
    D._card = card  -- tests
    picker = UI.Dropdown(win, D.CARD_W - 86, choices, part, D.PickPart)
    add = UI.Button(win, "+ Teil", 80, function(self) D.AddMenu(self) end)
    add:SetPoint("LEFT", picker, "RIGHT", 6, 0)
    local grid, snap = K.GridChecks(D._canvas, 104, function() return D.gridOn end, function(v) D.gridOn = v end,
        function() return D.snapOn end, function(v) D.snapOn = v end, function() D.afterDraw() end)
    grid:SetPoint("BOTTOMLEFT", 12, 56)
    snap:SetPoint("BOTTOMLEFT", 12, 32)
    bar = K.PosBar(win, 0, 0, 100, { getX = function() return (D.Spot()) end, setX = function(v) D.SetSpot("x", v) end,
        getY = function() return select(2, D.Spot()) end, setY = function(v) D.SetSpot("y", v) end,
        xMin = -300, xMax = 500, yMin = -300, yMax = 300,
        onChange = function() D.redraw() end, align = function(where) D.Align(where) end })
    D._picker, D._posBar, D._add = picker, bar, add  -- tests
    -- "Vorher zeigen" and what it redraws.
    function win:Paint() D.redraw() end
    ns.HeadPreview.Before(win):SetPoint("TOPRIGHT", D._canvas, "TOPRIGHT", -8, -6)
end

-- Why this frame does not show in the game, or nil.
local function offReason(key)
    if not ns.ModulesPage.FeatureOn("OwnFrames") then return ns.UnitPreview.OFF end
    local o = ns.Config:Get("ownframes")
    local off = (key == "pet" or key == "boss" or key == "party") and o[key] == false
        or OF.IsTierKey(key) and not OF.Raid.Config().enabled
    return off and "Dieses Fenster ist ausgeschaltet." or nil
end

local afterDraw = D.afterDraw
D.afterDraw = function()
    afterDraw()
    if not bar then return end
    local has, off = D.Picked() ~= nil, offReason(D.Current())
    for _, p in ipairs(bar.parts) do p:SetShown(has) end
    bar.hint:SetShown(not has)
    local size = OF.SizeResult(D.Current())
    bar.hint:SetText(L("Ein Teil im Bild oder in der Liste wählen; dann hier genau setzen und ausrichten.") .. (size and "\n" .. size or ""))
    if has then
        bar.posX:Refresh()
        bar.posY:Refresh()
    end
    D._canvas.hint:SetText(L(off or "Klick zeigt nur die Werte des Teils · Ziehen verschiebt · Mausrad ändert die Größe · Rechtsklick fügt hinzu"))
    Theme:SetRole(D._canvas.hint, "hint", off and C.text or C.dimmer)
end

-- The page's rows, undo or a profile changed something: one drawing in the next frame.
local queue = K.Batch(function()
    if not (win and win:IsVisible()) then return end
    D.redraw()
    ns.HeadPreview.PaintBefore(win)
end).Queue
hooksecurefunc(OF, "ApplyChanged", queue)
if ns.CastBarModule then hooksecurefunc(ns.CastBarModule, "Apply", queue) end

-- What the settings window asks of a page with a stage (Settings.lua). f: the page; frameKey(): the
-- frame its head picks.
function D.Bench(f, frameKey)
    local B = { WIDTH = 1200, CARD = D.CARD_W, HEAD = 32 }
    function B.On() return f.area ~= f.shared end
    -- The stage takes the room given, the card its right end; the rows scroll under the list of parts.
    function B.Show(x, y, w, h)
        if not win then build() end
        local left = w - B.CARD - GAP
        page = f
        win:ClearAllPoints()
        win:SetPoint("TOPLEFT", ns.Settings.surface, "TOPLEFT", x, -y)
        win:SetSize(w, h)
        D._canvas:SetSize(left, h - BAR_H - 8)
        bar:ClearAllPoints()
        bar:SetPoint("BOTTOMLEFT")
        bar:SetWidth(left)
        picker:ClearAllPoints()
        picker:SetPoint("TOPLEFT", left + GAP, 0)
        win:Show()
        if frameKey() ~= D.Current() then D.SelectFrame(frameKey()) else D.redraw() end
    end
    function B.Hide()
        if page ~= f then return end
        page = nil
        win:Hide()
        card:Hide()
        f:Show()
    end
    -- Height of the card in place of the rows, nil while the rows show.
    function B.Height() return page == f and part() ~= "frame" and card:GetHeight() or nil end
    -- The head picked another raid tier, or the one shown is gone.
    function B.Follow()
        if page == f and not f.quiet and frameKey() ~= D.Current() then D.SelectFrame(frameKey()) end
    end
    -- A hit of the search that belongs to a part: a frame that has it, and there the part.
    function B.Reveal(e)
        if ns.SettingsWindow.IsSmall() then ns.SettingsWindow.SetSmall(false) end
        local function fits(key) return key ~= f.shared and (not e.only or e.only[key]) end
        local key = fits(f.area) and f.area or fits(f.window) and f.window
        for _, a in ipairs(f.areas) do if not key and fits(a.key) then key = a.key end end
        f.SetArea(key)
        D.PickPart(e.part)
    end
    return B
end

-- Opens the page of a frame, nil: the frame shown last.
function D.Open(key)
    if not (OF.IsTierKey(key or "") or ns.OwnFramesPage.NAMES[key]) then key = D.Current() end
    if ns.SettingsWindow.IsSmall() then ns.SettingsWindow.SetSmall(false) end
    if OF.IsTierKey(key) then
        OF.Raid.Pick(key)
        ns.Settings:Open("groupframes", "raid")
    else
        ns.Settings:Open(key == "party" and "groupframes" or "ownframes", key)
    end
end
