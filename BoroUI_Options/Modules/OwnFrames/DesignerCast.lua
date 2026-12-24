local ns = BoroUI_NS
local L = ns.L

-- The cast bar as an element of the unit frame designer: a row in the list, a box in the preview
-- that is dragged above or below the frame, and its own fields. The look of the bar (symbol,
-- name, time) stays in the cast bar designer.
local OF = ns.OwnFramesModule
local D, CL = OF.Designer, ns.CastLayout
local Theme = ns.Theme
local C = Theme.color
local E = { picked = false }
D.Cast = E

local function key() return CL.Norm(D.Current()) end
-- Frames like party and raid have no cast bar.
local function has()
    return ns.Config:IsModuleEnabled("CastBar") and type(CL.Config()[key()]) == "boolean"
end
E.Has = has

local row, panel, parts

-- After a change: the real bars, the class resources under them, then the preview.
local function apply()
    if ns.CastBarModule then ns.CastBarModule:Apply() end
    if OF.ClassPower then OF.ClassPower.Apply() end
    D.redraw()
end

-- Shows the row, the fields and the gold edge for the state now.
function E.Sync()
    local win, _, _, preview = D._state()
    if not (win and row) then return end
    if D.Picked() or not has() then E.picked = false end
    local on = has() and CL.Config()[key()] == true
    row:SetShown(has())
    row.dotOn:SetShown(on)
    row.sel:SetShown(E.picked)
    Theme:SetRole(row.fs, E.picked and "labelBold" or "label", E.picked and C.lite or (on and C.text or C.dimmer))
    -- The place is a quiet field; while the sample casts, or where the cast runs over the health
    -- bar ("Lichtkante"), only the edge of the picked bar is left.
    local quiet = D.Stage.state ~= "cast" and not (on and CL.Place(key()).side == "veil")
    preview.cast.plate:SetRing(E.picked and C.gold or C.hairStrong, (E.picked or quiet) and 1 or 0)
    preview.cast.plate:SetFill(C.comb, quiet and 0.5 or 0)
    preview.cast.text:SetShown(quiet)
    D._inspector:SetShown(not E.picked)
    panel:SetShown(E.picked)
    if not E.picked then return end
    local free = CL.PlaceChoice(key()) == "free"
    for _, part in ipairs(parts.attached) do part:SetShown(on and not free) end
    for _, part in ipairs(parts.free) do part:SetShown(on and free) end
    for _, part in ipairs(parts.shown) do part:SetShown(on) end
    for _, part in ipairs(parts.all) do if part.Refresh then part:Refresh() end end
    local replaced = key() == "player" and ns.CastBarModule.Replaced()
    parts.note:SetText(L(replaced and "Gerade ersetzt ein anderes Addon Blizzards Zauberleiste. BoroUIs Leiste für den Spieler ist deshalb aus."
        or (free and "Eigenständig: die Leiste steht frei auf dem Bildschirm und wird im Bearbeitungsmodus an ihren Platz gezogen."
        or "In der Vorschau ziehen setzt die Leiste über oder unter das Fenster. „Eigenständig“ löst sie vom Fenster.")))
    parts.flow.Layout()
end

function E.Pick()
    if not has() then return end
    if D.Power then D.Power.picked = false end
    D.Pick(nil)
    E.picked = true
    E.Sync()
end

-- The dragged box was dropped: nearer to the top of the frame is "above", else "below".
function E.Drop(top, height, frameHeight)
    local p = CL.Place(key())
    local above = top - height / 2 > -frameHeight / 2
    p.mode, p.side = "attached", above and "above" or "below"
    p.gap = CL.Clamp(math.floor((above and (top - height) or (-frameHeight - top)) + 0.5), -20, 60, 3)
    apply()
end

local function build()
    local UI, K = ns.UI, ns.DesignKit
    local win, _, _, preview = D._state()
    local list, inspector = D._list, D._inspector
    local px = Theme.Px

    row = K.ListRow(list, { height = 20, hover = true, onDot = function()
        CL.Config()[key()] = not CL.Config()[key()]
        apply()
    end })
    row:SetPoint("BOTTOMLEFT", 6, 62)
    row:SetPoint("RIGHT", list, "RIGHT", -6, 0)
    row.fs:SetText(L("Zauberleiste"))
    row:SetScript("OnClick", E.Pick)
    row:SetScript("OnEnter", function(self) self.hover:SetShown(not E.picked) end)
    row:SetScript("OnLeave", function(self) self.hover:SetShown(false) end)

    -- The box in the preview: a click picks it, dragging moves it above or below the frame.
    local box = preview.cast
    box:EnableMouse(true)
    box:SetMovable(true)
    box:SetScript("OnMouseDown", function(self)
        -- Picked first: picking redraws the preview and would set the box back.
        E.Pick()
        self.downY = self:GetTop()
        self:StartMoving()
    end)
    box:SetScript("OnMouseUp", function(self)
        self:StopMovingOrSizing()
        local top, base, was = self:GetTop(), preview:GetTop(), self.downY
        self.downY = nil
        if top and base and was and math.abs(top - was) >= 0.5 then
            local s = D.Scale()
            E.Drop((top - base) / s, self:GetHeight() / s, preview:GetHeight() / s)
        else
            D.redraw()
        end
    end)

    panel = CreateFrame("Frame", nil, win)
    panel:SetPoint("TOPLEFT", inspector, "TOPLEFT", 0, 0)
    panel:SetSize(inspector:GetWidth(), inspector:GetHeight())
    local flow = K.Flow(panel, 16, -14)
    local wide = inspector:GetWidth() - 32
    flow.Row(36, { UI.FieldHead(panel, "Zauberleiste") })
    local show = UI.Check(panel, 260, "Zauberleiste zeigen", function() return CL.Config()[key()] end,
        function(v) CL.Config()[key()] = v end, apply)
    flow.Row(36, { show })
    local place = UI.Choice(panel, CL.PLACE_CHOICES, function() return CL.PlaceChoice(key()) end,
        function(v) CL.SetPlaceChoice(key(), v) end, apply)
    place:FitTo(wide - 60)
    local placeLabel = flow.Field("Platz", place, 60)
    local gap = UI.Stepper(panel, function() return CL.Place(key()).gap end, function(v) CL.Place(key()).gap = v end,
        -20, 60, 1, px, apply, { edit = true })
    local gapLabel = flow.Field("Abstand zum Fenster", gap, 160)
    local width = UI.Stepper(panel, function() return CL.Place(key()).width end, function(v) CL.Place(key()).width = v end,
        40, 800, 1, px, apply, { edit = true })
    local widthLabel = flow.Field("Breite", width, 160)
    local height = UI.Stepper(panel, function() return CL.Layout(key()).height end,
        function(v) CL.Layout(key()).height = v end, 4, 60, 1, px, apply, { edit = true })
    local heightLabel = flow.Field("Höhe", height, 160)
    local look = UI.Button(panel, "Zauberleiste gestalten", wide, function()
        if ns.CastDesigner then ns.CastDesigner.Open(key()) end
    end)
    flow.Row(32, { look })
    local move = UI.Button(panel, "Im Bearbeitungsmodus platzieren", wide, function()
        local id = "CastBar_" .. key()
        win:Hide()
        ns.BlizzardPage.MoveOne(id)
    end)
    flow.Row(36, { move })
    local note = flow.Text(C.dim, "hint", wide)
    parts = { note = note, flow = flow, attached = { gapLabel, gap }, free = { widthLabel, width, move },
        shown = { placeLabel, place, heightLabel, height, look }, all = { show, place, gap, width, height } }
    E.row, E.panel, E.box, E.parts = row, panel, box, parts  -- tests
    E.show, E.place, E.gap, E.width, E.height, E.move = show, place, gap, width, height, move
end

-- The designer redraws: follow.
local afterDraw = D.afterDraw
D.afterDraw = function()
    afterDraw()
    E.Sync()
end
-- Built with the designer's window, on its first opening.
local open = D.Open
function D.Open(k)
    open(k)
    if not row and D._state() then build() end
    E.Sync()
end
