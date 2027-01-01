local _, ns = ...

-- Class resources and totems under BoroUI's player frame: Blizzard's container
-- (PlayerBottomManagedFrameContainer) is moved once, out of combat, into a holder.
-- No Blizzard function replaced, no power values read. A post-hook on its SetPoint keeps it
-- in place; Blizzard's PetFrame goes to a hidden parent so the container holds nothing protected.
local OF = ns.OwnFramesModule
local M = {}
OF.ClassPower = M

local function cfg() return ns.Config:Get("ownframes") end
local holder, container, hidden
local busy = false

-- Free place: an own anchor in the move mode, registered on first use.
local MOVER_ID = "Unit_classpower"
local anchor
local function anchorFor(w)
    if not anchor then
        anchor = CreateFrame("Frame", "BorometerClassPowerAnchor", UIParent)
        anchor:SetSize(w, 24)
        ns.Mover:Register(anchor, MOVER_ID, { "CENTER", "CENTER", 0, -150 }, "Klassenressourcen")
    end
    return anchor
end
M.MOVER_ID = MOVER_ID

local function petOut()
    local pet = PetFrame
    if not ns.Skin.IsWidget(pet) or not container then return end
    if pet:GetParent() == container or pet:GetParent() == container.BottomManagedLayoutContainer then
        ns.Combat:Defer(function() pet:SetParent(hidden) end)
    end
end

-- Combo points. In WoW Forever Blizzard shows them on its target frame, which is hidden while
-- BoroUI's frames are on, so BoroUI draws its own row. The count can be a secret value (a number
-- addons may show but not read in combat): each pip is a small bar that takes the count as it
-- is; pip 3 is full from 3 points on. Nothing is compared or counted here.
local PIPS, PIP_H, PIP_GAP = 5, 6, 3
local combo  -- the row under the frame
local ring   -- the segments at the target's portrait ring (design "Rund")
local watch  -- one frame for the events of both
-- Does the player have combo points now, and does the class have them at all.
local function comboWanted()
    local _, class = UnitClass("player")
    if class ~= "DRUID" then return class == "ROGUE", class == "ROGUE" end
    -- A druid has combo points only in cat form, where the main bar is energy.
    local pt = UnitPowerType("player")
    return ns.IsPlain(pt) and pt == (Enum.PowerType.Energy or 3), true
end
M.HasCombo = comboWanted  -- also for the nameplates (Nameplates/Combo.lua)
local function comboUpdate()
    local o = cfg()
    local show = o.classPower ~= false and comboWanted() and UnitExists("target") and true or false
    -- At the ring when the design has one, else in the row.
    local style = o.comboAt or "segments"
    local atRing = ring ~= nil and ring.active and style ~= "row" and style ~= "target"
    if combo then combo:SetShown(show and not atRing) end
    if ring then
        ring:SetShown(show and atRing)
        ring.arc:SetShown(style == "segments")
        ring.round:SetShown(style == "dots")
    end
    if not show then return end
    local points = GetComboPoints("player", "target")
    for i = 1, PIPS do
        if combo then combo.pips[i]:SetValue(points) end
        if ring then
            ring.segs[i]:SetValue(points)
            ring.dots[i]:SetValue(points)
        end
    end
end
-- Only where Blizzard keeps the points on the target frame (Forever); Retail has its own bar.
local function comboHere() return rawget(_G, "ComboFrame") ~= nil and type(GetComboPoints) == "function" end
local function comboWatch()
    if watch then return end
    watch = CreateFrame("Frame")
    watch:SetScript("OnEvent", comboUpdate)
    watch:RegisterEvent("PLAYER_TARGET_CHANGED")
    watch:RegisterEvent("PLAYER_ENTERING_WORLD")
    -- Points moved to a new target keep their count, so no power event fires.
    pcall(watch.RegisterEvent, watch, "COMBO_TARGET_CHANGED")
    watch:RegisterUnitEvent("UNIT_POWER_FREQUENT", "player")
    watch:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
end

-- Segments at the target's portrait ring: five arc pieces outside the ring, each a bar over the
-- whole square with its own picture (tools/gen-combo.py), full or empty as a whole.
-- d: outer diameter of the ring; mirror: the portrait is on the right, the arc goes to the right.
-- RADIUS: where the arc lies in its picture (part of the half). ELITE: room for the second ring
-- an elite or boss carries (Crest.lua).
-- The second look: five round dots on the same arc, each a small bar with a disc as its picture.
local DOT, DOT_BACK, DOT_OUT, DOT_FROM, DOT_STEP = 9, 13, 8, 15, -30  -- degrees, clockwise from east
local SEG_FILE = "Interface\\AddOns\\BoroUI\\Media\\uf-combo-%s%s.tga"
local SEG_RADIUS, SEG_OUT, SEG_ELITE = 0.80, 3.5, 1.13
function M.Ring(parent, portrait, d, on, mirror)
    if not comboHere() then return end
    if not ring then
        if not on then return end
        local C = ns.Theme.color
        ring = CreateFrame("Frame", "BorometerComboRing", parent)
        ring.arc = CreateFrame("Frame", nil, ring)
        ring.arc:SetAllPoints(ring)
        ring.back = ring.arc:CreateTexture(nil, "BACKGROUND")
        ring.back:SetAllPoints(ring)
        ring.back:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 0.9)
        ring.rest = ring.arc:CreateTexture(nil, "BORDER")
        ring.rest:SetAllPoints(ring)
        ring.rest:SetVertexColor(C.ridge[1], C.ridge[2], C.ridge[3], 1)
        ring.round = CreateFrame("Frame", nil, ring)
        ring.round:SetAllPoints(ring)
        ring.segs, ring.dots = {}, {}
        local disc = ns.Theme.shape.round.fill
        for i = 1, PIPS do
            local seg = CreateFrame("StatusBar", nil, ring.arc)
            seg:SetAllPoints(ring)
            seg:SetMinMaxValues(i - 1, i)
            ring.segs[i] = seg
            local dot = CreateFrame("StatusBar", nil, ring.round)
            dot:SetSize(DOT, DOT)
            dot:SetMinMaxValues(i - 1, i)
            dot:SetStatusBarTexture(disc)
            dot:SetStatusBarColor(C.gold[1], C.gold[2], C.gold[3])
            -- Under the gold: a dark disc as the edge and a bronze one as the empty dot.
            dot.back = ring.round:CreateTexture(nil, "BACKGROUND")
            dot.back:SetTexture(disc)
            dot.back:SetSize(DOT_BACK, DOT_BACK)
            dot.back:SetPoint("CENTER", dot, "CENTER", 0, 0)
            dot.back:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 0.95)
            dot.rest = ring.round:CreateTexture(nil, "BORDER")
            dot.rest:SetTexture(disc)
            dot.rest:SetAllPoints(dot)
            dot.rest:SetVertexColor(C.ridge[1], C.ridge[2], C.ridge[3], 1)
            ring.dots[i] = dot
        end
        comboWatch()
    end
    ring.active = on and true or false
    if on then
        local side = (d * SEG_ELITE / 2 + SEG_OUT) * 2 / SEG_RADIUS
        local set = mirror and "r-" or ""
        local Art = OF.RingArt
        ring:SetParent(parent)
        ring:SetFrameLevel(parent:GetFrameLevel() + 1)
        ring:ClearAllPoints()
        ring:SetPoint("CENTER", portrait, "CENTER", 0, 0)
        ring:SetSize(side, side)
        ring.back:SetTexture(Art.SizedFile(ring, SEG_FILE:format(set, "back"), side))
        ring.rest:SetTexture(Art.SizedFile(ring, SEG_FILE:format(set, "all"), side))
        local C = ns.Theme.color
        for i, seg in ipairs(ring.segs) do
            seg:SetStatusBarTexture(Art.SizedFile(ring, SEG_FILE:format(set, i), side))
            seg:SetStatusBarColor(C.gold[1], C.gold[2], C.gold[3])
            -- A smooth picture: not snapped to the pixel grid.
            local t = seg.GetStatusBarTexture and seg:GetStatusBarTexture()
            if t and t.SetSnapToPixelGrid then
                t:SetSnapToPixelGrid(false)
                t:SetTexelSnappingBias(0)
            end
        end
        -- The dots on a circle around the portrait, from a little below the side up past the top.
        local reach = d * SEG_ELITE / 2 + DOT_OUT
        for i, dot in ipairs(ring.dots) do
            local a = math.rad(DOT_FROM + (i - 1) * DOT_STEP)
            dot:ClearAllPoints()
            dot:SetPoint("CENTER", ring, "CENTER", math.cos(a) * reach * (mirror and 1 or -1), -math.sin(a) * reach)
        end
    end
    comboUpdate()
end

local function comboBuild()
    if combo or not comboHere() then return end
    local Theme, C = ns.Theme, ns.Theme.color
    combo = CreateFrame("Frame", "BorometerComboPoints", holder)
    combo.pips = {}
    for i = 1, PIPS do
        local pip = CreateFrame("StatusBar", nil, combo)
        Theme:Plate(pip, { fill = C.pitch, alpha = 0.8, ring = false, inset = -1 })
        pip:SetStatusBarTexture(Theme.bar)
        pip:SetStatusBarColor(C.amber[1], C.amber[2], C.amber[3])
        pip:SetMinMaxValues(i - 1, i)
        combo.pips[i] = pip
    end
    comboWatch()
end
-- The target's frame when the row stands under it (the choice "Reihe am Ziel"), else nil.
local function comboTarget() return combo and cfg().comboAt == "target" and OF.GetFrame("target") or nil end
-- Room the row takes there; the auras under the target move down by it (CastBar.lua).
function M.TargetRoom()
    local _, class = comboWanted()
    return comboTarget() and class and cfg().classPower ~= false and PIP_H + 4 or 0
end
local function comboPlace(w, above)
    if not combo then return end
    local t, CB = comboTarget(), ns.CastBarModule
    combo:ClearAllPoints()
    if t then
        local g, cast = OF.Geometry("target"), CB and CB.BelowFrame("target")
        w = g.barW
        combo:SetParent(t)
        combo:SetPoint("TOP", cast or t, "BOTTOM", cast and 0 or g.barX + (g.barW - g.w) / 2, -4)
    else
        combo:SetParent(holder)
        combo:SetPoint(above and "BOTTOM" or "TOP", holder, above and "BOTTOM" or "TOP", 0, 0)
    end
    -- Blizzard can move its container in a fight and call this; the auras wait until after it.
    if CB and not InCombatLockdown() then CB.PlaceAuras("target") end
    combo:SetSize(w, PIP_H)
    local pw = (w - (PIPS - 1) * PIP_GAP) / PIPS
    for i, pip in ipairs(combo.pips) do
        pip:ClearAllPoints()
        pip:SetPoint("LEFT", combo, "LEFT", (i - 1) * (pw + PIP_GAP), 0)
        pip:SetSize(pw, PIP_H)
    end
    comboUpdate()
end
M.Combo = function() return combo, ring, watch end  -- tests

-- Puts holder and container in place.
local function place()
    if not (holder and container) then return end
    local f = OF.GetFrame("player")
    local o = cfg()
    holder:SetShown((o.classPower ~= false and f ~= nil) and true or false)
    if not f then return end
    local above = o.classPowerPos == "above"
    local free = o.classPowerPos == "free"
    local w = math.max(40, OF.Geometry and OF.Geometry("player").w or OF.FrameConfig("player").width or 200)
    holder:ClearAllPoints()
    if free then
        local a = anchorFor(w)
        a:SetSize(w, 24)
        a:Show()
        -- Switched off: no handle.
        ns.Mover:SetActive(MOVER_ID, o.classPower ~= false)
        if holder:GetParent() ~= a then holder:SetParent(a) end
        holder:SetPoint("TOP", a, "TOP", 0, 0)
    else
        if anchor then
            anchor:Hide()
            ns.Mover:SetActive(MOVER_ID, false)
        end
        if holder:GetParent() ~= f then holder:SetParent(f) end
        local CB = ns.CastBarModule
        local cast = CB and CB.BelowFrame and CB.BelowFrame("player")
        if above then
            holder:SetPoint("BOTTOM", f, "TOP", 0, 4)
        else
            holder:SetPoint("TOP", cast or f, "BOTTOM", 0, -4)
        end
    end
    holder:SetSize(w, 4)
    comboPlace(w, above)
    busy = true
    container:ClearAllPoints()
    if above then
        container:SetPoint("BOTTOM", holder, "BOTTOM", 0, 0)
    else
        container:SetPoint("TOP", holder, "TOP", 0, 0)
    end
    busy = false
end
M.Place = place

-- Once, out of combat (from disableBlizzard at login).
function M.Adopt(f, hiddenParent)
    local c = PlayerBottomManagedFrameContainer
    if container or not f or not ns.Skin.IsWidget(c) then return end
    container, hidden = c, hiddenParent
    holder = CreateFrame("Frame", "BorometerClassPower", f)
    holder:SetSize(200, 4)
    c:SetParent(holder)
    comboBuild()
    petOut()
    hooksecurefunc(c, "SetPoint", function()
        if busy then return end
        place()
    end)
    if type(c.UpdateFrame) == "function" then
        hooksecurefunc(c, "UpdateFrame", function(_, frame)
            if frame == PetFrame then petOut() end
        end)
    end
    place()
    -- The layout follows when shown.
    if c:IsShown() and type(c.Layout) == "function" then pcall(c.Layout, c) end
end

function M.Apply()
    ns.Combat:Defer(place)
    comboUpdate()
end

M._state = function() return holder, container, anchor end  -- tests
M.BuildCombo = function() comboBuild() place() end  -- tests
