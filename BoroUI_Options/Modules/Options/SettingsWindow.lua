local ns = BoroUI_NS

-- Size, place and view of the settings window: drag it larger, dock it as a small strip, show the
-- everyday settings ("Einfach") or all of them ("Alles"). All kept in the section "settingsopen",
-- which only remembers how the window looks; the undo leaves it out.
local W = {}
ns.SettingsWindow = W

W.WIDTH, W.HEIGHT = 1080, 700                          -- first opening
W.MIN_W, W.MIN_H, W.MAX_W, W.MAX_H = 1000, 640, 1600, 1100
W.SMALL_W, W.SMALL_H = 344, 560
W.SMALL_GATE_W = 742                                    -- the strip while the gate's card stands in for a page

W.need = 0                                              -- width the open page needs (a stage, Settings.Fit)

local frame
local only = false
local function state() return ns.Config:Get("settingsopen") end

function W.All() return state().all == true end
function W.IsSmall() return state().small == true end

function W.SetAll(on)
    state().all = on and true or false
    only = false
    ns.Settings.Fit()
end

-- "Geändert": only rows that differ from the default. Kept until the window closes, never in the profile.
function W.Only() return only end
function W.SetOnly(on)
    only = on and true or false
    ns.Settings.Fit()
end
-- What the switch in the top bar shows: false, true or "changed".
function W.View() return only and "changed" or W.All() end
function W.SetView(v) if v == "changed" then W.SetOnly(true) else W.SetAll(v) end end

-- The screen in the window's own units (it has a scale of its own).
local function screen()
    local scale = frame and frame:GetScale() or 1
    if type(scale) ~= "number" or scale <= 0 then scale = 1 end
    return (UIParent:GetWidth() or 1920) / scale, (UIParent:GetHeight() or 1080) / scale
end

-- Width and height right now. gated: the gate's card (Settings.lua) shows, not a page.
function W.Size(gated)
    local o, sw, sh = state(), screen()
    local w, h
    if W.IsSmall() then w, h = gated and W.SMALL_GATE_W or W.SMALL_W, W.SMALL_H
    else
        w = math.max(W.MIN_W, W.need, math.min(W.MAX_W, o.w or W.WIDTH))
        h = math.max(W.MIN_H, math.min(W.MAX_H, o.h or W.HEIGHT))
    end
    return math.floor(math.min(w, sw)), math.floor(math.min(h, sh))
end

-- Sets size and place. The strip keeps its right edge, so it stays docked when it gets wider.
function W.Place(gated)
    if not frame then return end
    local o, w, h = state(), W.Size(gated)
    local sw, sh = screen()
    frame:SetSize(w, h)
    frame:ClearAllPoints()
    if W.IsSmall() then
        local right = math.max(w, math.min(sw, o.smallX or sw - 8))
        local top = math.max(h, math.min(sh, o.smallY or (sh + h) / 2))
        frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right, top)
    elseif o.x and o.y then
        -- Its head stays in reach; what the page adds to its width stays on the screen.
        local added = w - math.min(w, math.max(W.MIN_W, o.w or W.WIDTH))
        local x = math.max(120 - w, math.min(sw - 120, o.x))
        if added > 0 then x = math.min(x, math.max(x - added, sw - w)) end
        local y = math.max(80, math.min(sh, o.y))
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    else
        frame:SetPoint("CENTER")
    end
    W.w, W.h = w, h
end

-- After dragging: remembers the place.
local function keepPlace()
    local o = state()
    if W.IsSmall() then
        o.smallX, o.smallY = frame:GetRight() or o.smallX, frame:GetTop() or o.smallY
    else
        o.x, o.y = frame:GetLeft() or o.x, frame:GetTop() or o.y
    end
end

function W.SetSmall(on)
    state().small = on and true or false
    only = false  -- the strip has no switch for it
    ns.Settings.Fit()
end

-- The corner that is dragged. The engine sizes the window; the page follows ten times a second.
local waiting
local function follow()
    if waiting then return end
    waiting = true
    C_Timer.After(0.1, function()
        waiting = false
        if W.sizing then
            W.w, W.h = frame:GetWidth(), frame:GetHeight()
            ns.Settings.Fit(true)
        end
    end)
end

function W.Setup(f)
    frame = f
    f:SetMovable(true)
    f:SetResizable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        keepPlace()
        W.Place(ns.Settings.Gated())
    end)
    f:HookScript("OnSizeChanged", function() if W.sizing then follow() end end)
    local C = ns.Theme.color
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(f:GetFrameLevel() + 8)
    -- Two slanted strokes.
    local lines = {}
    for i = 1, 2 do
        local t = grip:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ns.Theme.bar)
        t:SetSize(i * 7, 1.5)
        t:SetPoint("CENTER", grip, "BOTTOMRIGHT", -2 - i * 2.5, 2 + i * 2.5)
        t:SetRotation(math.rad(45))
        lines[i] = t
    end
    local function paint(c) for _, t in ipairs(lines) do t:SetVertexColor(c[1], c[2], c[3], 1) end end
    paint(C.dimmer)
    grip:SetScript("OnEnter", function() paint(C.inkHi) end)
    grip:SetScript("OnLeave", function() paint(C.dimmer) end)
    grip:SetScript("OnMouseDown", function(_, mouse)
        if mouse ~= "LeftButton" then return end
        local sw, sh = screen()
        f:SetResizeBounds(math.min(math.max(W.MIN_W, W.need), sw), math.min(W.MIN_H, sh), math.min(W.MAX_W, sw), math.min(W.MAX_H, sh))
        W.sizing = true
        f:StartSizing("BOTTOMRIGHT")
    end)
    local function stop()
        if not W.sizing then return end
        W.sizing = false
        f:StopMovingOrSizing()
        local o = state()
        local w = math.floor((f:GetWidth() or W.w) + 0.5)
        -- A page with a stage holds the window wide: only a width above that is the player's own choice.
        if w > W.need or (o.w or 0) > w then o.w = w end
        o.h = math.floor((f:GetHeight() or W.h) + 0.5)
        keepPlace()
        ns.Settings.Fit()
    end
    grip:SetScript("OnMouseUp", stop)
    f:HookScript("OnHide", function()
        stop()  -- closed with Esc while dragging
        only = false
    end)
    W.grip = grip  -- tests
end
