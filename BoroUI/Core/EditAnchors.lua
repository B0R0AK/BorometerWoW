local _, ns = ...
local L = ns.L

-- Edit Mode layouts must not name a BoroUI frame as the anchor of a Blizzard system:
-- reading that global taints the system's update. Such names are taken out (C_EditMode only).
local EA = { repairs = 0, fixed = 0 }
ns.EditAnchors = EA

local MAX_REPAIRS = 3  -- per session; a save that does not stick must not loop

local function plainString(v) return ns.IsPlain(v) and type(v) == "string" end
local function plainNumber(v) return ns.IsPlain(v) and type(v) == "number" end

-- Every named frame of BoroUI starts with "Boro".
function EA.IsOwn(name)
    return plainString(name) and name:find("^Boro") ~= nil
end

-- Where `relPoint` of the named frame stands, in UIParent's units from its bottom left corner.
local function spot(name, relPoint)
    local f, ui = rawget(_G, name), rawget(_G, "UIParent")
    if type(f) ~= "table" or type(ui) ~= "table" then return nil end
    if type(f.GetRect) ~= "function" or type(f.GetEffectiveScale) ~= "function" then return nil end
    local ok, l, b, w, h = pcall(f.GetRect, f)
    if not (ok and plainNumber(l) and plainNumber(b) and plainNumber(w) and plainNumber(h)) then return nil end
    local fs, us = f:GetEffectiveScale(), ui:GetEffectiveScale()
    if not (plainNumber(fs) and plainNumber(us)) or us <= 0 then return nil end
    local k = fs / us
    local p = plainString(relPoint) and relPoint or "CENTER"
    local x, y = l * k, b * k
    if p:find("RIGHT", 1, true) then x = x + w * k elseif not p:find("LEFT", 1, true) then x = x + w * k / 2 end
    if p:find("TOP", 1, true) then y = y + h * k elseif not p:find("BOTTOM", 1, true) then y = y + h * k / 2 end
    return x, y
end

-- One anchor: true when it named a BoroUI frame and was freed, "drop" when its place is unknown.
local function free(a)
    if type(a) ~= "table" or not EA.IsOwn(a.relativeTo) then return false end
    local x, y = spot(a.relativeTo, a.relativePoint)
    a.relativeTo = "UIParent"
    if not x then return "drop" end
    a.relativePoint = "BOTTOMLEFT"
    a.offsetX = x + (plainNumber(a.offsetX) and a.offsetX or 0)
    a.offsetY = y + (plainNumber(a.offsetY) and a.offsetY or 0)
    return true
end

-- Counts the anchors in `info` that name a BoroUI frame; `repair` frees them in place.
-- Only on our own table from GetLayouts, never on the one Blizzard's event carries.
function EA.Scan(info, repair)
    local n = 0
    if type(info) ~= "table" or type(info.layouts) ~= "table" then return 0 end
    for _, layout in ipairs(info.layouts) do
        if type(layout) == "table" and type(layout.systems) == "table" then
            for _, sys in ipairs(layout.systems) do
                if type(sys) == "table" then
                    for _, key in ipairs({ "anchorInfo", "anchorInfo2" }) do
                        local a = sys[key]
                        if type(a) == "table" and EA.IsOwn(a.relativeTo) then
                            n = n + 1
                            if repair and free(a) == "drop" then
                                if key == "anchorInfo2" then
                                    sys.anchorInfo2 = nil
                                else
                                    -- Place unknown: the middle of the screen, one point only.
                                    a.point, a.relativePoint, a.offsetX, a.offsetY = "CENTER", "CENTER", 0, 0
                                    sys.anchorInfo2 = nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return n
end

local editing = false

-- Reads Blizzard's layouts afresh and saves them without BoroUI's names.
function EA.Repair()
    if editing or (InCombatLockdown and InCombatLockdown()) then return 0 end
    if EA.repairs >= MAX_REPAIRS then return 0 end
    local a = rawget(_G, "C_EditMode")
    if not (type(a) == "table" and type(a.GetLayouts) == "function" and type(a.SaveLayouts) == "function") then return 0 end
    local ok, info = pcall(a.GetLayouts)
    if not ok or type(info) ~= "table" or type(info.layouts) ~= "table" or not plainNumber(info.activeLayout) then
        return 0
    end
    if EA.Scan(info) == 0 then return 0 end
    local n = EA.Scan(info, true)
    EA.repairs = EA.repairs + 1
    if not pcall(a.SaveLayouts, info) then return 0 end
    EA.fixed = EA.fixed + n
    ns.Debug.Print(L("Edit Mode: %d Anker an BoroUI-Rahmen aus Blizzards Layouts gelöst (Taint-Schutz)."):format(n))
    return n
end

-- /boro anchors: what Blizzard's saved layouts name as anchors besides UIParent (for bug reports).
function EA.Report()
    local p = ns.Debug.Print
    local a = rawget(_G, "C_EditMode")
    local ok, info
    if type(a) == "table" and type(a.GetLayouts) == "function" then ok, info = pcall(a.GetLayouts) end
    if not ok or type(info) ~= "table" or type(info.layouts) ~= "table" then
        p(L("Blizzards Layouts sind nicht lesbar."))
        return
    end
    p(L("Edit-Mode-Anker an BoroUI-Rahmen: %d, in dieser Sitzung gelöst: %d"):format(EA.Scan(info), EA.fixed))
    for _, layout in ipairs(info.layouts) do
        if type(layout) == "table" and type(layout.systems) == "table" then
            for _, sys in ipairs(layout.systems) do
                for _, key in ipairs({ "anchorInfo", "anchorInfo2" }) do
                    local an = type(sys) == "table" and sys[key]
                    if type(an) == "table" and plainString(an.relativeTo) and an.relativeTo ~= "UIParent" then
                        p(("  %s: System %s/%s -> %s%s"):format(tostring(layout.layoutName), tostring(sys.system),
                            tostring(sys.systemIndex), an.relativeTo, EA.IsOwn(an.relativeTo) and " (BoroUI)" or ""))
                    end
                end
            end
        end
    end
end

-- `given`: the table of Blizzard's event, read only.
local function check(given)
    if type(given) == "table" and type(given.layouts) == "table" and EA.Scan(given) == 0 then return end
    if InCombatLockdown and InCombatLockdown() then
        if not EA.waiting then
            EA.waiting = true
            ns.Combat:Defer(function() EA.waiting = false EA.Repair() end)
        end
        return
    end
    EA.Repair()
end

ns.Events:Register("EDIT_MODE_LAYOUTS_UPDATED", EA, function(_, _, info)
    -- Not inside Blizzard's event: the save answers with the same event.
    if type(info) == "table" and type(info.layouts) == "table" and EA.Scan(info) == 0 then return end
    C_Timer.After(0, function() check(nil) end)
end)
local listening = false
ns.Events:Register("PLAYER_LOGIN", EA, function()
    check(nil)
    local reg = rawget(_G, "EventRegistry")
    if listening or type(reg) ~= "table" or type(reg.RegisterCallback) ~= "function" then return end
    listening = true
    reg:RegisterCallback("EditMode.Enter", function() editing = true end, EA)
    reg:RegisterCallback("EditMode.Exit", function()
        editing = false
        check(nil)
    end, EA)
end)
