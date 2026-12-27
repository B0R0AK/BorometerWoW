local _, ns = ...
local L = ns.L

-- Saved positions and BoroUI's own edit mode: drag handles ("overlays") over every element.
local Mover = {}
ns.Mover = Mover

local registered = {}
local overlays
local unlocked = false
local paused = false    -- in combat: handles and keys are away, the visit goes on afterwards
local resumeQuick       -- the quick settings were open when the pause began
local selected          -- overlay picked last (click or drag): the arrow keys move it
local keys              -- keyboard catcher while the move mode is open
local hovered           -- overlay under the mouse
local tucked = {}       -- ids whose handle is put away until the move mode closes (key H)
local MIN_W, MIN_H = 60, 22
-- Mover.picking: the handles only choose whose settings open (Hub:Pick); nothing moves.

-- hidden: groups of handles switched off (Core/MoverGroups.lua), per profile.
-- keysOpen: the key help is open (Core/MoverKeys.lua).
-- bar (set once moved): place of the edit bar, { x, y } from the top middle of the screen.
ns.Config:Register("moverOptions", { snap = true, grid = false, gridSize = 16, hidden = {}, keysOpen = false, shownOnly = false })

-- Settings page of an element, by its id.
local PAGES = {
    { "^Unit_party", "groupframes" }, { "^Unit_raid", "groupframes" }, { "^Unit_", "ownframes" }, { "^PlayerAuras_", "auras" }, { "^ActionBar", "actionbars" }, { "^VehicleLeave$", "actionbars" },
    { "^Minimap$", "minimap" }, { "^XPBar$", "xpbar" }, { "^InfoBar$", "hud" }, { "^QuestTracker$", "questtracker" },
    { "^CastBar_", "castbars" }, { "^RaidControl$", "groupframes" }, { "^Holder_meter$", "meter" }, { "^Holder_micromenu$", "micromenu" }, { "^Holder_chat$", "chat" }, { "^Tooltip$", "tooltips" },
    { "^Holder_bagbar$", "micromenu" }, { "^Holder_buffs$", "auras" }, { "^Holder_debuffs$", "auras" }, { "^Holder_timers$", "move" }, { "^Holder_petbar$", "actionbars" },
    { "^Holder_possessbar$", "actionbars" }, { "^Holder_loot$", "move" }, { "^Holder_rolls$", "move" }, { "^Holder_durability$", "move" }, { "^Holder_queue$", "move" },
    { "^Holder_control$", "move" }, { "^Holder_", "unitframes" },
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
Mover.RelScale = relScale

-- Where a point lies in a rectangle: 0 left or top, 0.5 middle, 1 right or bottom.
local function fractions(point)
    return point:find("LEFT") and 0 or (point:find("RIGHT") and 1 or 0.5),
        point:find("TOP") and 0 or (point:find("BOTTOM") and 1 or 0.5)
end
Mover.Fractions = fractions

-- From the element's centre to the centre of its area (Mover:SetArea), in the element's units.
local function areaShift(entry)
    if not (entry and entry.areaW) then return 0, 0 end
    local f = entry.frame
    return (entry.areaW - (f:GetWidth() or 0)) / 2, ((f:GetHeight() or 0) - entry.areaH) / 2
end

local function apply(entry)
    local pos = ns.Config:Get("movers")[entry.id]
    local frame = entry.frame
    frame:ClearAllPoints()
    if pos and entry.areaW then
        -- The place is the area's; the element hangs in the area's top left corner.
        local fx, fy = fractions(pos[1])
        frame:SetPoint("TOPLEFT", UIParent, pos[2], pos[3] - fx * entry.areaW, pos[4] + fy * entry.areaH)
    elseif pos then
        frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        -- entry.fit: the default place on a narrow screen (Core/MoverFit.lua).
        frame:SetPoint(unpack(entry.fit or entry.default))
    end
end
-- An element without a saved place goes to its default place again.
function Mover.ApplyDefault(entry)
    if not ns.Config:Get("movers")[entry.id] then ns.Combat:Defer(apply, entry) end
end

-- New scale for an element that keeps its centre on screen. Out of combat (ns.Combat:Defer).
function Mover:SetScaleKeepingCenter(frame, id, scale)
    local old = frame:GetScale() or 1
    if math.abs(old - scale) < 0.001 then return end
    local entry = registered[id]
    local ax, ay = areaShift(entry)
    local movers = ns.Config:Get("movers")
    local pos = movers[id]
    -- A place anchored elsewhere (TOP, LEFT ...) would slide: it becomes a centre place first.
    if entry and not (pos and pos[1] == "CENTER" and pos[2] == "CENTER") then
        local cx, cy = frame:GetCenter()
        local ux, uy = UIParent:GetCenter()
        if cx and ux then
            local s = relScale(frame)
            pos = { "CENTER", "CENTER", (cx * s - ux) / s + ax, (cy * s - uy) / s + ay, 2 }
            movers[id] = pos
        end
    end
    frame:SetScale(scale)
    local function rescale(p)
        if type(p) == "table" and p[1] == "CENTER" and p[2] == "CENTER" then
            p[3], p[4] = (p[3] - ax) * old / scale + ax, (p[4] - ay) * old / scale + ay
        end
    end
    rescale(pos)
    -- The place "Verwerfen" goes back to keeps its spot on screen at the new size too.
    if Mover.Snapshot then rescale((Mover.Snapshot() or {})[id]) end
    if entry then apply(entry) end
end

-- The saved place of `id` is that of an area w x h (in the element's units). The element sits in
-- the area's top left corner and may be smaller. Out of combat for protected elements.
function Mover:SetArea(id, w, h)
    local entry = registered[id]
    if not entry or (entry.areaW == w and entry.areaH == h) then return end
    entry.areaW, entry.areaH = w, h
    ns.Combat:Defer(apply, entry)
end

-- SetActive for an element that is not registered yet is kept until it registers.
Mover.pendingInactive = {}

-- default = { point, relPoint, x, y } relative to UIParent; label = name shown on the overlay.
function Mover:Register(frame, id, default, label)
    local entry = { frame = frame, id = id, label = label or id,
        default = { default[1], UIParent, default[2], default[3], default[4] } }
    entry.inactive = Mover.pendingInactive[id]
    Mover.pendingInactive[id] = nil
    registered[id] = entry
    ns.Combat:Defer(apply, entry)
    if Mover.Refit then Mover.Refit() end
end

-- fn runs every frame while the element is dragged in the move mode, and only then.
function Mover:OnDrag(id, fn)
    if registered[id] then registered[id].onDrag = fn end
end

-- A new name for a registered element.
function Mover:SetLabel(id, label)
    local entry = registered[id]
    if not entry then return end
    entry.label = label
    local o = overlays and overlays[id]
    if o then
        ns.MoverLook.SetName(o, L(label))
        Mover.PlaceTag(o)
    end
end

-- Grid and snapping of the edit mode. Snapping (Mover.SnapShift), its guide lines and the
-- grid (Mover.UpdateGrid): Core/MoverSnap.lua.
local function gridStep()
    local opt = ns.Config:Get("moverOptions")
    return opt.grid and (opt.gridSize or 16) or nil
end
local function snapOn() return ns.Config:Get("moverOptions").snap end
Mover.GridStep, Mover.SnapOn = gridStep, snapOn

local function save(entry, o)
    local cx, cy = o:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if not cx or not ux then return end
    local s = relScale(entry.frame)
    if entry.top then
        -- Saved by its top edge (Mover:KeepTop): the element sits on the overlay's centre.
        ns.Config:Get("movers")[entry.id] = { "TOP", "CENTER", (cx - ux) / s,
            (cy - uy) / s + (entry.frame:GetHeight() or 0) / 2, 2 }
        return
    end
    local ax, ay = areaShift(entry)
    ns.Config:Get("movers")[entry.id] = { "CENTER", "CENTER", (cx - ux) / s + ax, (cy - uy) / s + ay, 2 }
end

-- KeepTop/PinTop: an element whose height changes is saved by its top edge.
-- Out of combat for protected elements (ns.Combat:Defer).
function Mover:KeepTop(id)
    local entry = registered[id]
    if entry then entry.top = true end
end
function Mover:PinTop(id)
    local entry = registered[id]
    local pos = ns.Config:Get("movers")[id]
    if not (entry and entry.top and pos and pos[1] == "CENTER" and pos[2] == "CENTER") then return false end
    local h = entry.frame:GetHeight()
    if type(h) ~= "number" or type(pos[4]) ~= "number" then return false end
    ns.Config:Get("movers")[id] = { "TOP", "CENTER", pos[3], pos[4] + h / 2, pos[5] }
    ns.Combat:Defer(apply, entry)
    return true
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
    Mover.PlaceTag(o)
end

-- One physical pixel in UIParent units (pixel-perfect nudging).
local function pixel()
    if not GetPhysicalScreenSize then return 1 end
    local _, h = GetPhysicalScreenSize()
    local s = UIParent:GetEffectiveScale()
    if not h or h == 0 or not s or s == 0 then return 1 end
    return 768 / h / s
end
Mover.Pixel = pixel

-- Others that follow the move mode: fn() runs after every change of the mode, the handles,
-- the selection or a place.
local watchers = {}
function Mover.Watch(fn) watchers[#watchers + 1] = fn end
local function notify()
    for _, fn in ipairs(watchers) do ns.Debug.Guard("Mover", fn) end
end

-- After every change of the selection or of a place.
local function changed()
    notify()
    if Mover.onChange then Mover.onChange() end
    if ns.QuickSettings then ns.QuickSettings.Follow() end
end

-- Selects an element (nil: none); open quick settings follow the selection.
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

-- A click on the world or on one of Blizzard's Edit Mode systems drops the selection.
-- Blizzard's frames are only read; forbidden frames count as the world.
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
    if not selected or paused then return end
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

-- The selected element for the designer line.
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

-- Arrow keys move the selected element by one pixel, Shift by ten.
function Mover.Nudge(dx, dy)
    local o = selected
    if not o or not o:IsShown() then return false end
    local entry = o.entry
    local cx, cy = o:GetCenter()
    if not cx then return false end
    local p = pixel()
    o:ClearAllPoints()
    o:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx + dx * p, cy + dy * p)
    Mover.PlaceTag(o)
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
        elseif key == "H" and IsShiftKeyDown() and next(tucked) then
            -- Shift+H brings every handle back.
            wipe(tucked)
            Mover.RefreshHandles()
            used = true
        elseif key == "H" and hovered and not Mover.picking then
            -- H puts the handle under the mouse away, so the one behind it can be reached.
            tucked[hovered.entry.id] = true
            hovered = nil
            GameTooltip:Hide()
            Mover.RefreshHandles()
            used = true
        elseif key == "ESCAPE" and Mover.picking then
            ns.Hub:EndPick()
            used = true
        elseif key == "ESCAPE" then
            -- Escape drops the selection first; the next one leaves the edit mode (and asks
            -- when places were changed).
            if selected then Mover.Select(nil) else ns.MoverSession.Leave() end
            used = true
        end
        -- Other keys (and arrows without a selection) go on to the game.
        if not InCombatLockdown() then self:SetPropagateKeyboardInput(not used) end
    end)
    return keys
end

local function createOverlay(entry)
    local o = CreateFrame("Frame", nil, UIParent)
    o:SetFrameStrata("DIALOG")
    o:SetMovable(true)
    o:EnableMouse(true)
    o:RegisterForDrag("LeftButton")
    o:SetClampedToScreen(true)
    o.entry = entry
    -- A glass card with a name (Core/MoverLook.lua): the element stays in view.
    local hot = ns.MoverLook.Dress(o, L(entry.label))
    o:SetScript("OnEnter", function(self)
        hovered = self
        hot(true)
        ns.MoverLook.Arrange()
        -- The keys stand once at the edge of the screen; the tooltip only names the element.
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(Mover.picking and ns.Hub.PickTitle(entry) or L(entry.label))
        GameTooltip:Show()
    end)
    o:SetScript("OnLeave", function(self)
        if hovered == self then hovered = nil end
        hot(false)
        ns.MoverLook.Arrange()
        GameTooltip:Hide()
    end)
    -- The wheel walks through the handles under the mouse, like clicking the same spot again.
    -- A frame that takes the wheel keeps it: over a handle the camera does not zoom.
    o:EnableMouseWheel(true)
    o:SetScript("OnMouseWheel", function(self, delta)
        if Mover.picking then return end
        local pick = ns.MoverLook.Wheel(self, delta)
        if pick then Mover.Select(pick) end
    end)
    o.hot = hot
    -- A press that becomes a drag is no click: OnMouseUp follows a drag too.
    o:SetScript("OnMouseDown", function(self) self.dragged = false end)
    o:SetScript("OnDragStart", function(self)
        if Mover.picking then return end
        GameTooltip:Hide()
        self.dragged = true
        self.dragging = true
        ns.MoverLook.Forget()
        Mover.Select(self)
        self:StartMoving()
        ns.MoverSnap.Begin(self)  -- snap targets once, guide lines while it is dragged
        -- The element follows the overlay while dragging.
        if not (InCombatLockdown() and entry.frame:IsProtected()) then
            entry.frame:ClearAllPoints()
            entry.frame:SetPoint("CENTER", self, "CENTER", 0, 0)
        end
    end)
    o:SetScript("OnDragStop", function(self)
        if not self.dragging then return end  -- already ended when the mover was locked
        self.dragging = nil
        self:StopMovingOrSizing()
        if snapOn() and not IsShiftKeyDown() then
            local dx, dy = Mover.SnapShift(self)
            if dx ~= 0 or dy ~= 0 then
                local cx, cy = self:GetCenter()
                self:ClearAllPoints()
                self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx + dx, cy + dy)
            end
        end
        ns.MoverSnap.End()
        Mover.PlaceTag(self)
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
        if Mover.picking then
            ns.Hub:EndPick(entry.id)
            return
        end
        -- A click selects the element and opens its quick settings beside it. Where handles
        -- overlap, the next click on the same spot takes the one behind.
        local pick = ns.MoverLook.Pick(self)
        Mover.Select(pick)
        if ns.QuickSettings then
            ns.QuickSettings.Open(pick)
        elseif button == "RightButton" then
            local key = pageOf(pick.entry.id)
            if key and ns.Settings then
                if ns.Hub then ns.Hub.returnToSettings = false end
                Mover:SetUnlocked(false)
                ns.Settings:Open(key)
            end
        end
    end)
    return o
end

-- A drag cut short (combat begins): ended and saved now, while the frames may still be moved.
local function endDrags()
    for _, o in pairs(overlays) do
        if o.dragging then o:GetScript("OnDragStop")(o) end
    end
    ns.MoverSnap.End()  -- no guide line and no OnUpdate stays
end

function Mover:SetUnlocked(state)
    if state and InCombatLockdown() then
        ns.Debug.Print("Im Kampf nicht möglich.")
        return
    end
    unlocked = state
    paused, resumeQuick = false, nil
    if not state then Mover.picking = nil end
    overlays = overlays or {}
    local k = keyCatcher()
    k:EnableKeyboard(state and true or false)
    if state then
        k:Show()
        ns.Events:Register("GLOBAL_MOUSE_DOWN", keys, onGlobalMouseDown)
        ns.MoverSnap.Collect()  -- Blizzard's frames to snap to, once per visit
        -- Modules show their previews on entering; "only shown" looks again once they are up.
        if ns.Config:Get("moverOptions").shownOnly then
            C_Timer.After(0, function() if unlocked then Mover.RefreshHandles() end end)
        end
    else
        endDrags()
        k:Hide()
        ns.Events:Unregister("GLOBAL_MOUSE_DOWN", keys)
        wipe(tucked)
        hovered = nil
        local old = selected
        selected = nil
        if old and old.hot then old.hot(false) end
        if ns.QuickSettings then ns.QuickSettings.Close() end
    end
    Mover.UpdateGrid()
    changed()
    Mover.RefreshHandles(true)
end

-- Pause in combat: handles, keys and grid go away; the visit, the selection and the hidden
-- groups stay. Only plain frames are touched here, so this may run in combat.
function Mover.SetPaused(on)
    on = on and true or false
    if not unlocked or paused == on then return end
    paused = on
    local Q = ns.QuickSettings
    keys:EnableKeyboard(not on)
    keys:SetShown(not on)
    if on then
        endDrags()
        hovered = nil
        GameTooltip:Hide()
        resumeQuick = Q and Q.IsOpen() or nil
        if Q then Q.Close() end
    end
    Mover.UpdateGrid()
    Mover.RefreshHandles(true)
    if not on then
        if resumeQuick and selected and Q then Q.Open(selected) end
        resumeQuick = nil
        -- Places that waited for the end of combat are set by now: the handles follow them.
        C_Timer.After(0, function() if unlocked and not paused then Mover.RefreshHandles(true) end end)
    end
    changed()
end
function Mover:IsPaused() return paused end
function Mover.Hovered() return hovered end

-- Which elements get a handle; a hidden handle takes no mouse and is no snap target.
-- Mover.Off[id] = fn: the element has no handle while fn() is true (a bar switched off in Blizzard's options).
Mover.Off = {}
local function off(id) return Mover.Off[id] and Mover.Off[id]() end
local function wanted(entry)
    if entry.inactive or tucked[entry.id] or off(entry.id) then return false end
    -- "Only shown": an element that shows nothing right now (no pet, no boss) gets no handle.
    if ns.Config:Get("moverOptions").shownOnly and not entry.frame:IsVisible() then return false end
    if not Mover.picking and Mover.Hides and Mover.Hides(entry.id) then return false end
    if Mover.Unused and Mover.Unused(entry.id) then return false end
    -- Aside: a raid tier other than the one being edited (Modules/OwnFrames/RaidLayout.lua).
    if Mover.Aside and Mover.Aside(entry.id) then return false end
    return true
end
-- Every element in use, with or without a handle: fn(id, entry).
function Mover.Each(fn)
    for id, entry in pairs(registered) do
        if not entry.inactive and not off(id) and not (Mover.Unused and Mover.Unused(id)) then fn(id, entry) end
    end
end
local function refreshOne(id, entry, all)
    local o = overlays[id]
    if unlocked and not paused and wanted(entry) then
        local fresh = not o or not o:IsShown()
        o = o or createOverlay(entry)
        overlays[id] = o
        if all or fresh then place(o, entry) end
        o:Show()
        if fresh then o.hot(false) end
        Mover.PlaceTag(o)
    elseif o then
        if selected == o and not paused then Mover.Select(nil) end
        o:Hide()
    end
end
-- all: every shown handle is placed on its element again (entering the move mode).
function Mover.RefreshHandles(all)
    if not overlays then return end
    for id, entry in pairs(registered) do refreshOne(id, entry, all) end
    notify()
end

-- An element that is not in use right now gets no overlay in the move mode.
function Mover:SetActive(id, on)
    local entry = registered[id]
    if not entry then
        Mover.pendingInactive[id] = not on or nil
        return
    end
    local was = entry.inactive
    entry.inactive = not on or nil
    if overlays then refreshOne(id, entry, on) end
    if was ~= entry.inactive and Mover.Refit then Mover.Refit() end
end

-- /boro unlock: into the edit mode, or out of it (asks when places were changed).
function Mover:Toggle()
    if not unlocked then
        self:SetUnlocked(true)
    elseif Mover.picking then
        self:SetUnlocked(false)
    else
        ns.MoverSession.Leave()
    end
end

function Mover:ResetAll()
    ns.Config:Backup("vor: Plätze zurücksetzen")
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

-- Combat pauses the edit mode; choosing an element (Hub:Pick) just ends.
ns.Events:Register("PLAYER_REGEN_DISABLED", Mover, function()
    if not unlocked then return end
    if Mover.picking then Mover:SetUnlocked(false) else Mover.SetPaused(true) end
end)
ns.Events:Register("PLAYER_REGEN_ENABLED", Mover, function() Mover.SetPaused(false) end)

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

-- Every element to its saved place again. Protected frames wait for the end of combat.
function Mover:Reapply(retake)
    -- Another set of places took over (Core/MoverLayouts.lua): "Verwerfen" goes back to that one.
    if retake and Mover.Snapshot and Mover.Snapshot() then self:TakeSnapshot() end
    for id, entry in pairs(registered) do
        ns.Combat:Defer(apply, entry)
        if unlocked and overlays and overlays[id] then
            C_Timer.After(0, function() place(overlays[id], entry) end)
        end
    end
    changed()
end

-- An element changed its size while it stands (aura windows: icon size, icons per row).
-- corner: that corner stays on screen, in every stored set of places of the profile.
function Mover:Resized(id, dw, dh, corner)
    local entry = registered[id]
    if not entry then return end
    if corner and (dw ~= 0 or dh ~= 0) then
        local cx, cy = fractions(corner)
        -- Only a place saved by its centre moves; one saved by a corner is left alone.
        local function shift(places)
            local pos = type(places) == "table" and places[id]
            if type(pos) ~= "table" or pos[1] ~= "CENTER" or type(pos[3]) ~= "number" or type(pos[4]) ~= "number" then return end
            pos[3], pos[4] = pos[3] + (0.5 - cx) * dw, pos[4] + (cy - 0.5) * dh
        end
        shift(ns.Config:Get("movers"))
        if Mover.Snapshot then shift(Mover.Snapshot()) end
        if ns.MoverLayouts then ns.MoverLayouts.EachStored(shift) end
    end
    ns.Combat:Defer(function()
        apply(entry)
        if unlocked and overlays and overlays[id] then
            C_Timer.After(0, function() place(overlays[id], entry) end)
        end
        changed()
    end)
end

function Mover._overlay(id) return overlays and overlays[id] end  -- tests
function Mover.Overlays() return overlays end                      -- MoverSnap.lua: the other handles
function Mover._keys() return keys end                              -- tests

function Mover:IsUnlocked()
    return unlocked
end
