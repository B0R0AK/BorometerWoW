local _, ns = ...

-- Borometer frames for Blizzard frames (wish 30.11.2026: player, target, damage meter, buffs …
-- "in BoroUI"): a Blizzard frame is reparented into a holder of Borometer, which carries the
-- position (ns.Mover: "Rahmen verschieben", Edit Mode) and the scale. Blizzard keeps running the
-- frame. Many of these are Edit Mode systems: Edit Mode replaces their SetPoint/ClearAllPoints/
-- SetScale with its own versions; Borometer calls the original widget methods (SetPointBase,
-- ClearAllPointsBase), never the overrides, so no Edit Mode code runs from addon code. When Blizzard
-- places the frame again (Edit Mode, managed frame containers) a post-hook puts it back. Protected
-- frames (unit frames) are only touched out of combat (ns.Combat:Defer). Their Edit Mode box is
-- hidden (alpha, no mouse), the holder appears in Edit Mode instead.
-- Settings: holders[key] = { enabled, scale }; switching enabled needs a /reload.
local H = {}
ns.Holder = H

ns.Config:Register("holders", {})

local entries, order = {}, {}

function H:Config(key, default)
    local all = ns.Config:Get("holders")
    all[key] = all[key] or {}
    local c = all[key]
    if c.enabled == nil then c.enabled = default ~= false end
    if c.scale == nil then c.scale = 1 end
    return c
end

-- A frame can be protected without being listed as such (the micro menu, the bag bar, action bar
-- parts): in combat its points may not be changed ("tried to call the protected function
-- 'clear()'", login in combat, tested 02.12.2026). The frame itself is asked.
local function locked(e)
    if not InCombatLockdown() then return false end
    if e.protected then return true end
    local f = e.frame
    if f and type(f.IsProtected) == "function" then
        local ok, prot = pcall(f.IsProtected, f)
        return not ok or prot and true or false
    end
    return false
end

local function place(e)
    local f, h = e.frame, e.holder
    if not f or not h or e.placing then return end
    if locked(e) then
        if not e.waiting then
            e.waiting = true
            ns.Combat:Defer(function() e.waiting = false place(e) end)
        end
        return
    end
    e.placing = true
    local clear = f.ClearAllPointsBase or f.ClearAllPoints
    local set = f.SetPointBase or f.SetPoint
    clear(f)
    set(f, e.point or "TOPLEFT", h, e.point or "TOPLEFT", 0, 0)
    e.placing = false
end

local function quietSelection(e)
    local sel = e.frame.Selection
    if not ns.Skin.IsWidget(sel) then return end
    local function quiet(self)
        self:SetAlpha(0)
        if self.EnableMouse and not InCombatLockdown() then self:EnableMouse(false) end
    end
    for _, method in ipairs({ "Show", "ShowHighlighted", "ShowSelected" }) do
        if type(sel[method]) == "function" then hooksecurefunc(sel, method, quiet) end
    end
    quiet(sel)
end

function H:Apply(key)
    for _, k in ipairs(order) do
        local e = entries[k]
        if (not key or key == k) and e.holder then
            local s = math.max(0.4, math.min(2.5, H:Config(k).scale or 1))
            if locked(e) then
                ns.Combat:Defer(function() H:Apply(k) end)
            else
                e.holder:SetScale(s)
                place(e)
            end
        end
    end
    if ns.Theme.RefreshPixelLines then ns.Theme:RefreshPixelLines() end
end

-- spec: key, frame (name), label, pos (Mover default), point (anchor of frame and holder),
-- size {w, h} of the holder (the drag handle), protected (unit frames), default (enabled).
function H:Hold(spec)
    local e = entries[spec.key]
    if e and e.holder then return e.holder end
    e = e or { key = spec.key, label = spec.label, protected = spec.protected, point = spec.point }
    if not entries[spec.key] then
        entries[spec.key] = e
        order[#order + 1] = spec.key
    end
    if not H:Config(spec.key, spec.default).enabled then return end
    if spec.skipIf and spec.skipIf() then return end
    local f = _G[spec.frame]
    if not ns.Skin.IsWidget(f) then return end
    if spec.protected and InCombatLockdown() then
        ns.Combat:Defer(function() H:Hold(spec) end)
        return
    end
    e.frame = f
    local h = e.early or CreateFrame("Frame", "BorometerHolder_" .. spec.key, UIParent)
    h:SetSize(spec.size and spec.size[1] or 200, spec.size and spec.size[2] or 60)
    h:SetFrameStrata(f:GetFrameStrata() or "LOW")
    e.holder = h
    -- fitSize: the holder (the drag handle in the move mode) has the frame's size (the chat,
    -- whose size Blizzard's resize grip changes).
    if spec.fitSize then
        local function fit()
            local w, ht = f:GetWidth(), f:GetHeight()
            if w and ht and w > 0 and ht > 0 then h:SetSize(w, ht) end
        end
        fit()
        e.fit = fit
        -- noHook frames get no script of BoroUI either (see below); they are measured again with
        -- the re-placing instead.
        if not spec.noHook then f:HookScript("OnSizeChanged", fit) end
    end
    -- posFromFrame: the first default is where the frame stands now, so taking it over moves nothing.
    local pos = spec.pos
    if spec.posFromFrame then
        local l, b = f:GetLeft(), f:GetBottom()
        local fs, us = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if l and b and fs and us and us > 0 then
            local k = fs / us
            pos = { "BOTTOMLEFT", "BOTTOMLEFT", math.floor(l * k + 0.5), math.floor(b * k + 0.5) }
        end
    end
    ns.Mover:Register(h, "Holder_" .. spec.key, pos, spec.label)
    -- noParent: the frame stays where it is in Blizzard's tree (the chat: its dock and the other
    -- windows hang on ChatFrame1); only its place follows the holder.
    if not spec.noParent then f:SetParent(h) end
    -- Blizzard lets the chat be dragged by its tab (StartMoving): afterwards it goes back on the
    -- holder; the place is changed in BoroUI's move mode (/boro unlock).
    if spec.noParent and type(f.StopMovingOrSizing) == "function" then
        hooksecurefunc(f, "StopMovingOrSizing", function() place(e) end)
    end
    if spec.noHook then
        -- No hook on the frame's SetPoint: hooksecurefunc writes a new SetPoint into the frame's
        -- own table, and Blizzard's Edit Mode code calling it then ran tainted. On the damage meter
        -- that broke Blizzard's rows ("attempt to compare field 'specIconID' (a secret number
        -- value, while execution tainted by 'BoroUI')", tested 01.12.2026). The frame goes back
        -- on the holder after Edit Mode has applied a layout or closed, and at login.
        -- (02.12.2026: the error stayed without the hook; the cause found in Blizzard's source is
        -- the holder's name in the saved layout, see Core/EditAnchors.lua. The hook stays off.)
        local function again()
            ns.Combat:Defer(function()
                if e.fit then e.fit() end
                place(e)
            end)
        end
        ns.Events:Register("EDIT_MODE_LAYOUTS_UPDATED", e, again)
        ns.Events:Register("PLAYER_ENTERING_WORLD", e, again)
        if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
            EventRegistry:RegisterCallback("EditMode.Exit", again, e)
        end
    else
        hooksecurefunc(f, "SetPoint", function() place(e) end)
    end
    -- keepBox: Blizzard's Edit Mode box stays, its settings are needed (the damage meter: bar height,
    -- spacing and more live there, tested 01.12.2026); the place stays BoroUI's.
    if not spec.keepBox then quietSelection(e) end
    H:Apply(spec.key)
    return h
end

-- Known holders for the settings page, before their frames exist.
function H:Register(spec)
    if entries[spec.key] then return end
    entries[spec.key] = { key = spec.key, label = spec.label, protected = spec.protected, point = spec.point,
        spec = spec }
    order[#order + 1] = spec.key
    -- The holder frame exists from the start (named, empty, hidden placement): Edit Mode can have
    -- saved a frame's place relative to it (the damage meter keeps its Edit Mode box) and applies
    -- its layout before the frame's addon loads; without the name it warned "Couldn't find region
    -- named 'BorometerHolder_meter'" (tested 01.12.2026).
    -- That saved name is itself the taint found on 02.12.2026: Edit Mode's SetPoint override
    -- resolves it with _G[name], a global BoroUI wrote, and the rest of that system's update runs
    -- tainted. Core/EditAnchors.lua takes such names out of Blizzard's layouts (C_EditMode only);
    -- the frame stays for the one layout pass at login that comes before the repair.
    if not _G["BorometerHolder_" .. spec.key] then
        local h = CreateFrame("Frame", "BorometerHolder_" .. spec.key, UIParent)
        h:SetSize(spec.size and spec.size[1] or 200, spec.size and spec.size[2] or 60)
        -- Where the frame's default place is: a frame Edit Mode still anchors to it stays sensible.
        local p = spec.pos
        if p then h:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else h:SetPoint("CENTER") end
        entries[spec.key].early = h
    end
end

function H:Entries()
    local out = {}
    for _, k in ipairs(order) do out[#out + 1] = entries[k] end
    return out
end

function H:IsHeld(key) return entries[key] and entries[key].holder ~= nil end
