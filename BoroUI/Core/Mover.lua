local _, ns = ...
local L = ns.L

-- Saved positions and an unlock mode with drag overlays. Positions are stored per profile.
-- Overhaul 30.11.2026 (wish: frames moved oddly, snapping, right click opens the element's page):
--   * The element follows the overlay while it is dragged (anchored to it), not only on release.
--   * Positions are saved as the element's CENTER relative to UIParent's centre, in the element's
--     own units (offsets of SetPoint are scaled with the frame; scaled frames jumped before).
--     Entries saved before have no version mark and are applied as before.
--   * Snapping on release: screen edges, the screen's centre lines and the edges and centres of
--     the other elements, within SNAP pixels. Shift while releasing: no snapping.
--   * Right click on an overlay opens the element's settings page.
--   * Overlays: a dark glass with a hairline, the name in a small head; gold under the pointer.
-- Like Blizzard's Edit Mode (02.12.2026): a left click without dragging selects an element (gold
-- ring) and opens its quick settings beside it; a click into the void, on one of Blizzard's Edit
-- Mode systems or Escape drops the selection. Places per Edit Mode layout: Core/MoverLayouts.lua;
-- snapping and its guide lines: Core/MoverSnap.lua.
local Mover = {}
ns.Mover = Mover

local registered = {}
local overlays
local unlocked = false
local selected          -- overlay picked last (click or drag): the arrow keys move it
local keys              -- keyboard catcher while the move mode is open
local SNAP = 10
local MIN_W, MIN_H = 60, 22

ns.Config:Register("moverOptions", { snap = true, grid = false, gridSize = 16 })

-- Settings page of an element, by its id.
local PAGES = {
    { "^Unit_", "ownframes" }, { "^PlayerAuras_", "auras" }, { "^ActionBar", "actionbars" },
    { "^Minimap$", "minimap" }, { "^XPBar$", "xpbar" }, { "^QuestTracker$", "questtracker" },
    { "^CastBar_", "ownframes" }, { "^RaidControl$", "blizzard" }, { "^Holder_meter$", "meter" }, { "^Holder_micromenu$", "actionbars" }, { "^Holder_chat$", "chat" }, { "^Holder_", "holders" },
}
local function pageOf(id)
    for _, p in ipairs(PAGES) do if id:find(p[1]) then return p[2] end end
end
Mover.PageOf = pageOf

local function relScale(frame)
    local fs, us = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not fs or not us or us == 0 then return 1 end
    return fs / us
end

local function apply(entry)
    local pos = ns.Config:Get("movers")[entry.id]
    local frame = entry.frame
    frame:ClearAllPoints()
    if pos then
        frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        frame:SetPoint(unpack(entry.default))
    end
end

-- New scale for a registered element that keeps its centre on screen (wish 01.12.2026, scale of
-- the unit frames): SetPoint offsets are in the element's own units, so the saved offsets shrink
-- or grow by old/new. An element without a saved place gets its current centre saved first.
-- Out of combat (callers run it through ns.Combat:Defer).
function Mover:SetScaleKeepingCenter(frame, id, scale)
    local old = frame:GetScale() or 1
    if math.abs(old - scale) < 0.001 then return end
    local entry = registered[id]
    local movers = ns.Config:Get("movers")
    local pos = movers[id]
    if entry and not pos then
        local cx, cy = frame:GetCenter()
        local ux, uy = UIParent:GetCenter()
        if cx and ux then
            local s = relScale(frame)
            pos = { "CENTER", "CENTER", (cx * s - ux) / s, (cy * s - uy) / s, 2 }
            movers[id] = pos
        end
    end
    frame:SetScale(scale)
    if pos and pos[1] == "CENTER" and pos[2] == "CENTER" then
        pos[3], pos[4] = pos[3] * old / scale, pos[4] * old / scale
    end
    if entry then apply(entry) end
end

-- default = { point, relPoint, x, y } relative to UIParent; label = name shown on the overlay.
function Mover:Register(frame, id, default, label)
    local entry = { frame = frame, id = id, label = label or id,
        default = { default[1], UIParent, default[2], default[3], default[4] } }
    registered[id] = entry
    ns.Combat:Defer(apply, entry)
end

-- A new name for a registered element (raid tiers: their limits can change, 02.12.2026). The
-- overlay shows it the next time it is made; an existing overlay's text follows at once.
function Mover:SetLabel(id, label)
    local entry = registered[id]
    if not entry then return end
    entry.label = label
    local o = overlays and overlays[id]
    if o and o.tagLabel then o.tagLabel:SetText(L(label)) end
end

-- Rectangle of an overlay in UIParent units.
local function rect(o)
    local l, b, w, h = o:GetLeft(), o:GetBottom(), o:GetWidth(), o:GetHeight()
    if not l then return nil end
    return { l = l, b = b, r = l + w, t = b + h, w = w, h = h }
end

-- Blizzard's Edit Mode (wish 01.12.2026: BoroUI's elements as companions in it): while it is open,
-- its own grid and its "Snap to Elements" decide for BoroUI's elements too. Only read, never set
-- (reading Blizzard's values does not taint them).
local function editMode()
    local e = rawget(_G, "EditModeManagerFrame")
    if not (e and type(e.IsEditModeActive) == "function" and e:IsEditModeActive()) then return nil end
    return e
end
local function gridStep()
    local e = editMode()
    if e then
        local g = e.Grid
        if g and g.IsShown and g:IsShown() and type(g.gridSpacing) == "number" and g.gridSpacing > 0 then
            return g.gridSpacing
        end
        return nil
    end
    local opt = ns.Config:Get("moverOptions")
    return opt.grid and (opt.gridSize or 16) or nil
end
local function snapOn()
    local e = editMode()
    if e and type(e.IsSnapEnabled) == "function" then return e:IsSnapEnabled() and true or false end
    return ns.Config:Get("moverOptions").snap
end
Mover.GridStep, Mover.SnapOn = gridStep, snapOn

-- Best shift (dx, dy) within SNAP towards screen edges, centre lines and other overlays.
local function snapShift(o)
    local me = rect(o)
    if not me then return 0, 0 end
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local xs, ys = { 0, sw, sw / 2 }, { 0, sh, sh / 2 }
    for _, other in pairs(overlays or {}) do
        if other ~= o and other:IsShown() then
            local r = rect(other)
            if r then
                xs[#xs + 1], xs[#xs + 2], xs[#xs + 3] = r.l, r.r, (r.l + r.r) / 2
                ys[#ys + 1], ys[#ys + 2], ys[#ys + 3] = r.b, r.t, (r.b + r.t) / 2
            end
        end
    end
    -- With the grid on (BoroUI's, or Blizzard's in Edit Mode), its lines are snap targets too.
    local step = gridStep()
    if step then
        local cx, cy = sw / 2, sh / 2
        for _, e in ipairs({ me.l, me.r, (me.l + me.r) / 2 }) do xs[#xs + 1] = cx + math.floor((e - cx) / step + 0.5) * step end
        for _, e in ipairs({ me.b, me.t, (me.b + me.t) / 2 }) do ys[#ys + 1] = cy + math.floor((e - cy) / step + 0.5) * step end
    end
    local function best(edges, targets)
        local bestD
        for _, e in ipairs(edges) do
            for _, t in ipairs(targets) do
                local d = t - e
                if math.abs(d) <= SNAP and (not bestD or math.abs(d) < math.abs(bestD)) then bestD = d end
            end
        end
        return bestD or 0
    end
    return best({ me.l, me.r, (me.l + me.r) / 2 }, xs), best({ me.b, me.t, (me.b + me.t) / 2 }, ys)
end
Mover.SnapShift = snapShift

local function save(entry, o)
    local cx, cy = o:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if not cx or not ux then return end
    local s = relScale(entry.frame)
    ns.Config:Get("movers")[entry.id] = { "CENTER", "CENTER", (cx - ux) / s, (cy - uy) / s, 2 }
end

local function place(o, entry)
    -- The overlay covers the element, at least a small grab area.
    local f = entry.frame
    o:ClearAllPoints()
    local cx, cy = f:GetCenter()
    local s = relScale(f)
    if cx then
        local w, h = (f:GetWidth() or 0) * s, (f:GetHeight() or 0) * s
        o:SetSize(math.max(MIN_W, w), math.max(MIN_H, h))
        o:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx * s, cy * s)
    else
        o:SetSize(MIN_W, MIN_H)
        o:SetPoint("CENTER")
    end
end

-- One physical pixel in UIParent units (pixel-perfect nudging).
local function pixel()
    local _, h = GetPhysicalScreenSize and GetPhysicalScreenSize()
    local s = UIParent:GetEffectiveScale()
    if not h or h == 0 or not s or s == 0 then return 1 end
    return 768 / h / s
end
Mover.Pixel = pixel

-- After every change of the selection or of a place: the designer line (Hub.lua) and the quick
-- settings, which stay beside their element.
local function changed()
    if Mover.onChange then Mover.onChange() end
    if ns.QuickSettings then ns.QuickSettings.Follow() end
end

-- Selects an element (nil: none). Open quick settings never show another element than the
-- selected one: they move over, and close with the selection.
function Mover.Select(o)
    local old = selected
    selected = o
    if old and old ~= o and old.hot then old.hot(false) end
    if o and o.hot then o.hot(true) end
    local Q = ns.QuickSettings
    if Q and Q.IsOpen() then
        if not o then Q.Close() elseif Q.Current() ~= o then Q.Open(o) end
    end
    changed()
end
function Mover.SelectedOverlay() return selected end

-- A click that lands on nothing of the interface (the world), or on one of Blizzard's Edit Mode
-- systems, drops the selection, as Blizzard's own selection does. Windows, menus and BoroUI's
-- bars keep it. Blizzard's frames are only read (the fields system and Selection of a system
-- frame); forbidden frames (nameplates) count as the world.
function Mover.IsVoid(focus)
    if focus == nil or focus == rawget(_G, "WorldFrame") or focus == UIParent then return true end
    local f = focus
    for _ = 1, 3 do
        if type(f) ~= "table" then return false end
        if type(f.IsForbidden) == "function" and f:IsForbidden() then return true end
        if rawget(f, "system") ~= nil and rawget(f, "Selection") ~= nil then return true end
        f = type(f.GetParent) == "function" and f:GetParent() or nil
    end
    return false
end
local function onGlobalMouseDown()
    if not selected then return end
    local focus
    if GetMouseFoci then
        local foci = GetMouseFoci()
        focus = type(foci) == "table" and foci[1] or nil
    elseif GetMouseFocus then
        focus = GetMouseFocus()
    else
        return
    end
    if Mover.IsVoid(focus) then Mover.Select(nil) end
end

-- The selected element for the designer line: label, centre offset from the screen centre in
-- UIParent units (rounded to tenths), size.
function Mover.Selected()
    local o = selected
    if not o or not o:IsShown() then return nil end
    local cx, cy = o:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if not cx or not ux then return nil end
    local function r(v) return math.floor(v * 10 + 0.5) / 10 end
    return L(o.entry.label), r(cx - ux), r(cy - uy), r(o:GetWidth() or 0), r(o:GetHeight() or 0)
end

-- Typed position (designer): centre of the selected element at x, y from the screen centre.
function Mover.MoveSelectedTo(x, y)
    local o = selected
    if not o or type(x) ~= "number" or type(y) ~= "number" then return false end
    o:ClearAllPoints()
    o:SetPoint("CENTER", UIParent, "CENTER", x, y)
    save(o.entry, o)
    ns.Combat:Defer(apply, o.entry)
    changed()
    return true
end

-- Grid (designer): lines every gridSize UIParent units from the screen centre, the centre lines
-- in gold. Built on demand, only while the move mode is open.
local grid
function Mover.UpdateGrid()
    local opt = ns.Config:Get("moverOptions")
    local show = unlocked and opt.grid and not editMode()  -- Blizzard draws its own in Edit Mode
    if not show then if grid then grid:Hide() end return end
    local step = math.max(4, opt.gridSize or 16)
    if not grid then
        grid = CreateFrame("Frame", nil, UIParent)
        grid:SetAllPoints(UIParent)
        grid:SetFrameStrata("BACKGROUND")
        grid.lines = {}
    end
    for _, t in ipairs(grid.lines) do t:Hide() end
    local C = ns.Theme.color
    local n = 0
    local function line(vertical, offset, center)
        n = n + 1
        local t = grid.lines[n]
        if not t then
            t = grid:CreateTexture(nil, "BACKGROUND")
            t:SetTexture(ns.Theme.bar)
            grid.lines[n] = t
        end
        local c = center and C.gold or C.hairStrong
        t:SetVertexColor(c[1], c[2], c[3], center and 0.6 or 0.35)
        t:ClearAllPoints()
        if vertical then
            t:SetWidth(1)
            t:SetPoint("TOP", grid, "TOP", offset, 0)
            t:SetPoint("BOTTOM", grid, "BOTTOM", offset, 0)
        else
            t:SetHeight(1)
            t:SetPoint("LEFT", grid, "LEFT", 0, offset)
            t:SetPoint("RIGHT", grid, "RIGHT", 0, offset)
        end
        t:Show()
    end
    local w, h = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
    for i = 0, math.floor(w / 2 / step) do
        line(true, i * step, i == 0)
        if i > 0 then line(true, -i * step) end
    end
    for i = 0, math.floor(h / 2 / step) do
        line(false, i * step, i == 0)
        if i > 0 then line(false, -i * step) end
    end
    grid:Show()
end

-- Arrow keys move the selected element by one pixel, Shift by ten (wish 30.11.2026).
function Mover.Nudge(dx, dy)
    local o = selected
    if not o or not o:IsShown() then return false end
    local entry = o.entry
    local cx, cy = o:GetCenter()
    if not cx then return false end
    local p = pixel()
    o:ClearAllPoints()
    o:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx + dx * p, cy + dy * p)
    save(entry, o)
    ns.Combat:Defer(apply, entry)
    changed()
    return true
end

local ARROWS = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
local function keyCatcher()
    if keys then return keys end
    keys = CreateFrame("Frame", nil, UIParent)
    keys:SetScript("OnKeyDown", function(self, key)
        local a = ARROWS[key]
        local used = false
        if a then
            local n = IsShiftKeyDown() and 10 or 1
            used = Mover.Nudge(a[1] * n, a[2] * n)
        elseif key == "ESCAPE" and selected then
            -- Escape drops the selection first (and closes its quick settings); the next one
            -- reaches the game and closes the move mode as before.
            Mover.Select(nil)
            used = true
        end
        -- Other keys (and arrows or Escape without a selection) go on to the game.
        if not InCombatLockdown() then self:SetPropagateKeyboardInput(not used) end
    end)
    return keys
end

local function createOverlay(entry)
    local T, C = ns.Theme, ns.Theme.color
    local o = CreateFrame("Frame", nil, UIParent)
    o:SetFrameStrata("DIALOG")
    o:SetMovable(true)
    o:EnableMouse(true)
    o:RegisterForDrag("LeftButton")
    o:SetClampedToScreen(true)
    o.entry = entry
    local plate = T:Plate(o, { radius = T.radius.control, fill = C.pitch, alpha = 0.55, ring = C.ctlEdge })
    local tag = CreateFrame("Frame", nil, o)
    tag:SetPoint("BOTTOMLEFT", o, "TOPLEFT", 0, 2)
    local tagPlate = T:Plate(tag, { radius = T.radius.control, fill = C.pitch, alpha = 0.9, ring = C.hair })
    local label = tag:CreateFontString(nil, "OVERLAY")
    T:SetRole(label, "labelBold", C.text)
    label:SetPoint("LEFT", 6, 0)
    label:SetText(L(entry.label))
    o.tagLabel = label
    tag:SetSize(math.max(40, (label:GetStringWidth() or 40) + 12), 18)
    -- Hover: the bright control edge; the selected element (arrow keys) in gold (Glut rule).
    local function hot(on)
        local sel = selected == o
        local ring = sel and C.gold or (on and C.ctlEdgeHi or C.ctlEdge)
        plate:SetRing(ring)
        tagPlate:SetRing(sel and C.gold or (on and C.ctlEdgeHi or C.hair))
        local ink = sel and C.lite or (on and C.inkHi or C.text)
        label:SetTextColor(ink[1], ink[2], ink[3])
    end
    o:SetScript("OnEnter", function(self)
        hot(true)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L(entry.label))
        GameTooltip:AddLine(L("Ziehen: verschieben (Umschalt: ohne Einrasten)"), 1, 1, 1)
        GameTooltip:AddLine(L("Klick: auswählen, Einstellungen daneben"), 1, 1, 1)
        GameTooltip:AddLine(L("Pfeiltasten: 1 Pixel (Umschalt: 10), Esc: Auswahl aufheben"), 1, 1, 1)
        GameTooltip:Show()
    end)
    o:SetScript("OnLeave", function() hot(false) GameTooltip:Hide() end)
    o.hot = hot
    -- A press that becomes a drag is no click: OnMouseUp follows a drag too.
    o:SetScript("OnMouseDown", function(self) self.dragged = false end)
    o:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self.dragged = true
        Mover.Select(self)
        self:StartMoving()
        -- The element follows the overlay while dragging.
        if not (InCombatLockdown() and entry.frame:IsProtected()) then
            entry.frame:ClearAllPoints()
            entry.frame:SetPoint("CENTER", self, "CENTER", 0, 0)
        end
    end)
    o:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if snapOn() and not IsShiftKeyDown() then
            local dx, dy = snapShift(self)
            if dx ~= 0 or dy ~= 0 then
                local cx, cy = self:GetCenter()
                self:ClearAllPoints()
                self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx + dx, cy + dy)
            end
        end
        save(entry, self)
        ns.Combat:Defer(apply, entry)
        changed()
    end)
    o:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" and self.dragged then
            self.dragged = false
            return
        end
        if button ~= "LeftButton" and button ~= "RightButton" then return end
        -- Left click (and the right click as before): the element is selected and a small window
        -- with its values opens beside it (QuickSettings.lua), like Blizzard's dialog beside a
        -- selected system; the whole settings page is one click further ("Alle Einstellungen").
        Mover.Select(self)
        if ns.QuickSettings then
            ns.QuickSettings.Open(self)
        elseif button == "RightButton" then
            local key = pageOf(entry.id)
            if key and ns.Settings then
                if ns.Hub then ns.Hub.returnToSettings = false end
                Mover:SetUnlocked(false)
                ns.Settings:Open(key)
            end
        end
    end)
    return o
end

function Mover:SetUnlocked(state)
    if state and InCombatLockdown() then
        ns.Debug.Print("Im Kampf nicht möglich.")
        return
    end
    unlocked = state
    overlays = overlays or {}
    local k = keyCatcher()
    k:EnableKeyboard(state and true or false)
    if state then
        k:Show()
        ns.Events:Register("GLOBAL_MOUSE_DOWN", keys, onGlobalMouseDown)
    else
        k:Hide()
        ns.Events:Unregister("GLOBAL_MOUSE_DOWN", keys)
        local old = selected
        selected = nil
        if old and old.hot then old.hot(false) end
        if ns.QuickSettings then ns.QuickSettings.Close() end
    end
    Mover.UpdateGrid()
    changed()
    for id, entry in pairs(registered) do
        local o = overlays[id]
        if state and entry.inactive then
            if o then o:Hide() end
        elseif state then
            o = o or createOverlay(entry)
            overlays[id] = o
            place(o, entry)
            o:Show()
        elseif o then
            o:Hide()
        end
    end
end

-- An element that is not in use right now (a cast bar hanging on its frame again) gets no
-- overlay in the move mode; its saved place stays for when it is used again (02.12.2026).
function Mover:SetActive(id, on)
    local entry = registered[id]
    if not entry then return end
    entry.inactive = not on or nil
    local o = overlays and overlays[id]
    if o and not on then o:Hide() end
    -- Switched on while the move mode is open: it may not have an overlay yet (02.12.2026, the
    -- shared raid place).
    if on and unlocked then
        o = o or createOverlay(entry)
        overlays[id] = o
        place(o, entry)
        o:Show()
    end
end

function Mover:Toggle()
    self:SetUnlocked(not unlocked)
end

function Mover:ResetAll()
    wipe(ns.Config:Get("movers"))
    for _, entry in pairs(registered) do ns.Combat:Defer(apply, entry) end
    if unlocked then
        C_Timer.After(0, function()
            for id, entry in pairs(registered) do
                if overlays[id] then place(overlays[id], entry) end
            end
        end)
    end
end

ns.Events:Register("PLAYER_REGEN_DISABLED", Mover, function()
    if unlocked then Mover:SetUnlocked(false) end
end)

-- One element back to its default place.
function Mover:ResetOne(id)
    local entry = registered[id]
    if not entry then return end
    ns.Config:Get("movers")[id] = nil
    ns.Combat:Defer(apply, entry)
    if unlocked and overlays and overlays[id] then
        C_Timer.After(0, function()
            place(overlays[id], entry)
            changed()
        end)
    end
    changed()
end

-- Blizzard's button "Revert All Changes" also puts BoroUI's elements back where they stood when
-- Edit Mode opened (or was last saved). Leaving Edit Mode keeps them. BoroUI saves every move at once; the
-- snapshot is the "saved" state of this Edit Mode visit.
local snapshot
local copy = ns.Copy
function Mover:TakeSnapshot() snapshot = copy(ns.Config:Get("movers")) end

-- Every element to its saved place again, after the whole set of places was exchanged (revert,
-- another Edit Mode layout: Core/MoverLayouts.lua). Protected frames wait for the end of combat.
-- retake: the exchanged set is the new "saved" state of a running Edit Mode visit.
function Mover:Reapply(retake)
    if retake and snapshot then self:TakeSnapshot() end
    for id, entry in pairs(registered) do
        ns.Combat:Defer(apply, entry)
        if unlocked and overlays and overlays[id] then
            C_Timer.After(0, function() place(overlays[id], entry) end)
        end
    end
    changed()
end

function Mover:RevertToSnapshot()
    if not snapshot then return end
    local movers = ns.Config:Get("movers")
    wipe(movers)
    for k, v in pairs(copy(snapshot)) do movers[k] = v end
    self:Reapply()
end
local edit = {}
ns.Events:Register("PLAYER_LOGIN", edit, function()
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Enter", function() Mover:TakeSnapshot() end, edit)
    end
    local e = rawget(_G, "EditModeManagerFrame")
    -- Only the button "Revert All Changes" itself reverts BoroUI's places. Not the method
    -- RevertAllChanges: Blizzard calls it on every exit of Edit Mode (OnEditModeExit), also after
    -- saving, and a move of a BoroUI element is no unsaved change for Blizzard - so every place
    -- sprang back when Edit Mode closed (reported 02.12.2026).
    local btn = e and e.RevertAllChangesButton
    if type(btn) == "table" and type(btn.HookScript) == "function" then
        btn:HookScript("OnClick", function() Mover:RevertToSnapshot() end)
    end
    -- Blizzard's Save keeps the state: the next revert goes back to here.
    if e and type(e.SaveLayouts) == "function" then
        hooksecurefunc(e, "SaveLayouts", function() Mover:TakeSnapshot() end)
    end
end)

function Mover._overlay(id) return overlays and overlays[id] end  -- tests
function Mover._keys() return keys end                              -- tests

function Mover:IsUnlocked()
    return unlocked
end
