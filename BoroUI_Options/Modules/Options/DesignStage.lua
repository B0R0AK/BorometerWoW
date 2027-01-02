local ns = BoroUI_NS
local L = ns.L

-- A stage in a settings page (nameplates, cast bars, rows of the meter): left the picture with parts to
-- click, right the list of the parts over one card. With no part picked the page's own rows stand there,
-- else only the fields of the picked part. The unit frames have a stage of their own (DesignerPage.lua).
local K, Theme = ns.DesignKit, ns.Theme
local C = Theme.color
local GAP, BAR_H, CARD_W, CARD_PAD = 12, 66, 340, 16
K.FIELD_W, K.INNER_W = 200, CARD_W - 2 * CARD_PAD

-- f: the page. D is the designer: Picked, Pick, Hover, Refresh (draws all), Align, Nudge, Remove, Step(dir, merge).
-- o: { whole (name of the whole thing in the list of parts), parts = { { key, label } }, states, stateW,
-- state(), setState(key), knows(state) (nil: all), shown(key), tools(key) -> settings for bar.Place,
-- movable(key), pos = { getX, setX, getY, setY, xMin, xMax, yMin, yMax, onChange }, posHint(key),
-- hint() -> line under the picture, true if it is a warning, gridDraw(), build(B) (once: the sample and the
-- fields), fields() (after every drawing), left() (the page closes: back to rest), on() (nil: always),
-- follow(), reveal(e) (before the part of a search hit is picked) }.
-- Returns what the settings window asks of a page with a stage (Settings.lua) and the parts to draw with.
function K.Stage(f, D, o)
    local UI, S = ns.UI, ns.Settings
    local B = { WIDTH = 1200, CARD = CARD_W, HEAD = 32, boxes = {}, gridOn = true, snapOn = true }
    local win, canvas, card, last, hoverKey
    local picks = 0  -- counts up with every pick: changes of two picks are never one step

    local function labelOf(key)
        for _, el in ipairs(o.parts) do if el.key == key then return el.label end end
    end
    local function choices()
        local out = { { "whole", o.whole } }
        for _, el in ipairs(o.parts) do
            out[#out + 1] = { el.key, o.shown(el.key) and el.label or L("%s (aus)"):format(L(el.label)) }
        end
        return out
    end
    local function tab(dir)
        if not D.Picked() then return false end  -- no part picked: Tab stays the game's
        local at = 0
        for i, el in ipairs(o.parts) do if el.key == D.Picked() then at = i end end
        D.Pick(o.parts[at == 0 and (dir > 0 and 1 or #o.parts) or (at - 1 + dir) % #o.parts + 1].key)
    end
    local function remove()
        if not D.Picked() then return false end
        D.Remove(D.Picked())
        return true
    end

    local function build()
        win = K.Host(S.surface)
        K.Keys(win, { nudge = function(dx, dy) return D.Nudge(dx, dy) end, delete = remove, tab = tab })
        canvas = CreateFrame("Frame", nil, win)
        canvas:SetPoint("TOPLEFT")
        canvas:SetClipsChildren(true)
        canvas:EnableMouse(true)
        canvas:SetScript("OnMouseUp", function(_, button) if button == "LeftButton" then D.Pick(nil) end end)
        Theme:Plate(canvas, { radius = Theme.radius.nest, fill = C.wellDeep, ring = false })
        canvas.hint = Theme:Text(canvas, nil, C.dimmer, "hint")
        canvas.hint:SetPoint("BOTTOMLEFT", 14, 10)
        canvas.hint:SetPoint("RIGHT", -14, 0)
        canvas.hint:SetJustifyH("LEFT")
        B.grid = K.Grid(canvas)
        local function draw() o.gridDraw() end
        local grid, snap = K.GridChecks(canvas, 104, function() return B.gridOn end, function(v) B.gridOn = v end,
            function() return B.snapOn end, function(v) B.snapOn = v end, draw)
        grid:SetPoint("BOTTOMLEFT", 12, 56)
        snap:SetPoint("BOTTOMLEFT", 12, 32)
        B.states = K.StateButtons(canvas, o.states, o.stateW, function(key) o.setState(key) end, 24)
        -- The middle of the room beside the state buttons, for the sample.
        B.mid = CreateFrame("Frame", nil, canvas)
        B.mid:SetSize(1, 1)
        B.mid:SetPoint("CENTER", (o.stateW + 24) / 2, 4)
        B.bar, B.grips = K.ToolBar(canvas, canvas, { step = function(dir) D.Step(dir) end,
            align = function(where) D.Align(where) end, hide = remove })
        o.pos.align = function(where) D.Align(where) end
        B.posBar = K.PosBar(win, 0, 0, 100, o.pos)
        B.picker = UI.Dropdown(win, CARD_W, choices, function() return D.Picked() or "whole" end,
            function(v) D.Pick(v ~= "whole" and v or nil) end)

        card = CreateFrame("Frame", nil, S.Body())
        card:SetPoint("TOPLEFT")
        card:SetSize(CARD_W, 1)
        card:Hide()
        Theme:Plate(card, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hairStrong, keepRing = true,
            section = true })
        B.flow = K.Flow(card, CARD_PAD, -14)
        B.win, B.canvas, B.card = win, canvas, card
        -- "Vorher zeigen" and what it redraws.
        function win:Paint() D.Refresh() end
        ns.HeadPreview.Before(win):SetPoint("TOPRIGHT", canvas, "TOPRIGHT", -8, -6)
        win:SetScript("OnHide", function()
            for _, b in pairs(B.boxes) do
                if b.dragging then b:StopMovingOrSizing() end
                b.dragging = false
            end
            o.left()
        end)
        -- Hidden and back with the whole interface (Alt+Z, a cutscene): the card of the part left is gone.
        win:SetScript("OnShow", function() D.Refresh() end)
        o.build(B)
    end

    -- One step of the settings window's undo. merge: steps with the same word are one, until another pick.
    function B.Edit(fn, merge)
        UI.Edit(card or f, fn, merge and ("%s:%s:%d"):format(f.key or "", merge, picks) or {})
    end
    function B.Picks() picks = picks + 1 end
    function B.IsOpen() return win ~= nil and win:IsVisible() end

    -- Glass box of a part on `over`; region and drop: see K.GlassBox.
    function B.Box(key, over, region, drop)
        local b = K.GlassBox(over, { pick = function() D.Pick(key) end, hover = function(on) D.Hover(key, on) end,
            wheel = function(dir) if D.Picked() == key then D.Step(dir > 0 and 1 or -1, "wheel:" .. key) end end,
            region = region, drop = drop })
        B.boxes[key] = b
        return b
    end
    function B.HoverKey() return hoverKey end
    function B.Hover(key, on)
        hoverKey = on and key or nil
        B.boxes[key].over = on
        B.Paint()
    end
    function B.Paint()
        local picked = D.Picked()
        for key, b in pairs(B.boxes) do K.PaintGlass(b, picked == key, b.dragging or picked ~= key and b.over) end
    end

    -- The page's rows or the part's card, as high as it needs.
    local function right(picked)
        B.picker:Refresh()
        card.undoSec = { title = picked and L(labelOf(picked)) or "" }  -- what the undo button calls a change made here
        win.undoSec = card.undoSec
        f:SetShown(picked == nil)
        card:SetShown(picked ~= nil)
        o.fields()
        card:SetHeight(math.max(1, 14 - B.flow.Layout()))
        ns.PartValues.Mark(f, B.flow, picked, D.View and D.View(), B.posBar)
        S:Relayout(f)
        if picked == last then return end
        last = picked
        if not picked then f:Refresh() end
        S.ScrollTo(0)
    end
    -- After every drawing of the sample. scale: how far it is enlarged.
    function B.Refresh(scale)
        local picked = D.Picked()
        for _, b in pairs(B.boxes) do b.glass:SetScale(1 / scale) end
        B.Paint()
        B.states.Refresh(o.state(), o.knows)
        local text, warn = o.hint()
        canvas.hint:SetText(L(text))
        Theme:SetRole(canvas.hint, "hint", warn and C.text or C.dimmer)
        ns.HeadPreview.PaintBefore(win)
        -- Position bar.
        local bar, move = B.posBar, picked ~= nil and o.movable(picked)
        for _, part in ipairs(bar.parts) do part:SetShown(move) end
        for _, b in ipairs(bar.align) do b:SetShown(move and o.tools(picked).aligned ~= nil) end
        bar.hint:SetShown(not move)
        bar.hint:SetText(L(o.posHint(picked)))
        if move then bar.posX:Refresh() bar.posY:Refresh() end
        right(picked)  -- after the position bar: the mark of a changed value looks at what is shown
        -- Tool bar; out of the way while its part is dragged.
        local box = picked and B.boxes[picked]
        if not box or box.dragging then return B.bar.Place(nil) end
        local s = o.tools(picked)
        -- Sample and stage have different scales: the box's place is counted over to the stage's units.
        local r, c = K.Rect(box), K.Rect(canvas)
        s.x, s.y, s.w, s.h = canvas:GetWidth() / 2, -canvas:GetHeight() / 2, 0, 0
        if r and c then
            s.x, s.y, s.w, s.h = r.l * scale - c.l, r.t * scale - c.t, (r.r - r.l) * scale, (r.t - r.b) * scale
        end
        s.top = 10
        B.bar.Place(box, s)
    end

    -- For the settings window ------------------------------------------------------------------
    function B.On() return o.on == nil or o.on() end
    -- The stage takes the room given, the card its right end; the rows scroll under the list of parts.
    function B.Show(x, y, w, h)
        if not win then build() end
        local left = w - CARD_W - GAP
        win:ClearAllPoints()
        win:SetPoint("TOPLEFT", S.surface, "TOPLEFT", x, -y)
        win:SetSize(w, h)
        canvas:SetSize(left, h - BAR_H - 8)
        B.roomW, B.roomH = left - o.stateW - 60, h - BAR_H - 8 - 100
        B.posBar:ClearAllPoints()
        B.posBar:SetPoint("BOTTOMLEFT")
        B.posBar:SetWidth(left)
        B.picker:ClearAllPoints()
        B.picker:SetPoint("TOPLEFT", left + GAP, 0)
        win:Show()
        D.Refresh()
    end
    function B.Hide()
        if not B.IsOpen() then return end
        last = nil
        win:Hide()
        card:Hide()
        f:Show()
    end
    -- Height of the card in place of the rows, nil while the rows show.
    function B.Height() return B.IsOpen() and D.Picked() and card:GetHeight() or nil end
    -- After changed values: the stage comes and goes with them (a design that has none).
    function B.Follow()
        if f.head:IsShown() and not ns.SettingsWindow.IsSmall() and (S.stage == B) ~= B.On() then S.Fit() end
        if o.follow then o.follow() end
    end
    -- A hit of the search that belongs to a part.
    function B.Reveal(e)
        if ns.SettingsWindow.IsSmall() then ns.SettingsWindow.SetSmall(false) end
        if o.reveal then o.reveal(e) end
        D.Pick(e.part)
    end
    return B
end

-- The row for the small window, which has no picture: back to the large one.
function K.PartsRow(s, hint)
    s.action("Teile einstellen …", 200, hint, function() ns.SettingsWindow.SetSmall(false) end)
    s.strip()
end
