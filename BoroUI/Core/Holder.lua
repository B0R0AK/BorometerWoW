local _, ns = ...

-- Borometer holders for Blizzard frames: the holder carries place and scale. Only the widget's
-- base methods are called. Protected frames are only touched out of combat (ns.Combat:Defer).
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

-- A frame can be protected without being listed as such: in combat its points may not be changed.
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
    if e.free and e.free() then return end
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

-- Blizzard's Edit Mode boxes of the frames held without hooks: invisible, no mouse. Out of combat.
function H:QuietBoxes()
    ns.Combat:Defer(function()
        for _, k in ipairs(order) do
            local e = entries[k]
            local sel = e.plainQuiet and e.frame and e.frame.Selection
            if ns.Skin.IsWidget(sel) then
                sel:SetAlpha(0)
                if sel.EnableMouse then sel:EnableMouse(false) end
            end
        end
    end)
end

function H:Apply(key)
    for _, k in ipairs(order) do
        local e = entries[k]
        if (not key or key == k) and e.holder then
            -- A frame that is not the holder's child is not scaled by it: the scale would only shift it.
            local s = H:Scales(k) and math.max(0.4, math.min(2.5, H:Config(k).scale or 1)) or 1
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

-- spec: key, frame, label, pos, point, size {w, h} of the holder, protected, default.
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
    e.frame, e.free = f, spec.free
    local h = e.early or CreateFrame("Frame", "BorometerHolder_" .. spec.key, UIParent)
    h:SetSize(spec.size and spec.size[1] or 200, spec.size and spec.size[2] or 60)
    h:SetFrameStrata(f:GetFrameStrata() or "LOW")
    e.holder = h
    -- fitSize: the holder has the frame's size, or the size of BoroUI's own part that stands in for it.
    if spec.fitSize then
        local function fit()
            local m = spec.fitFrame and spec.fitFrame() or f
            local w, ht = m:GetWidth(), m:GetHeight()
            if w and ht and w > 0 and ht > 0 then h:SetSize(w, ht) end
        end
        fit()
        e.fit = fit
        -- noHook frames get no script of BoroUI; they are measured with the re-placing.
        if not spec.noHook then f:HookScript("OnSizeChanged", fit) end
    end
    -- posFromFrame: the first default is where the frame stands now.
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
    -- noParent: the frame stays where it is in Blizzard's tree; only its place follows the holder.
    if not spec.noParent then f:SetParent(h) end
    -- Blizzard lets the chat be dragged by its tab.
    if spec.ownDrag and type(f.StopMovingOrSizing) == "function" then
        hooksecurefunc(f, "StopMovingOrSizing", function() place(e) end)
    end
    if spec.noHook then
        -- No hook on the frame's SetPoint: it would taint Blizzard's Edit Mode code.
        local function again()
            ns.Combat:Defer(function()
                if e.fit then e.fit() end
                place(e)
            end)
        end
        ns.Events:Register("EDIT_MODE_LAYOUTS_UPDATED", e, again)
        ns.Events:Register("PLAYER_ENTERING_WORLD", e, again)
        -- Events after which Blizzard puts the frame back: placed again one frame later.
        for _, event in ipairs(spec.events or {}) do
            ns.Events:Register(event, e, function() ns.Scheduler:After(0, again) end)
        end
        if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
            EventRegistry:RegisterCallback("EditMode.Exit", again, e)
        end
    else
        hooksecurefunc(f, "SetPoint", function() place(e) end)
    end
    -- keepBox: Blizzard's Edit Mode box stays, its settings are needed; the place stays BoroUI's.
    -- A frame without hooks gets none on its box either: it is made invisible when Edit Mode opens.
    if spec.keepBox then
    elseif spec.noHook then
        e.plainQuiet = true
        H:QuietBoxes()
    else
        quietSelection(e)
    end
    H:Apply(spec.key)
    return h
end

-- Known holders for the settings page, before their frames exist.
function H:Register(spec)
    if entries[spec.key] then return end
    entries[spec.key] = { key = spec.key, label = spec.label, protected = spec.protected, point = spec.point,
        spec = spec }
    order[#order + 1] = spec.key
    -- The named holder exists from the start: Edit Mode may have saved a place relative to it.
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

-- The holder's scale reaches only a frame that is its child.
function H:Scales(key)
    local e = entries[key]
    return not (e and e.spec and e.spec.noParent)
end

function H:IsHeld(key) return entries[key] and entries[key].holder ~= nil end
