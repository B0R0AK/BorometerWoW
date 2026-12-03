local _, ns = ...

-- Zone name: off (Blizzard's text) | line (zone, sub zone as a second line) | tip (sub zone
-- in the tooltip). A post-hook writes our name after Blizzard's SetText; only plain texts.
local Z = {}
ns.MinimapZone = Z
local Skin = ns.Skin
local Theme = ns.Theme

local function cfg() return ns.Config:Get("minimap") end
local function mod() return ns:GetModule("Minimap") end
local function str(name)
    local fn = rawget(_G, name)
    if type(fn) ~= "function" then return nil end
    local v = fn()
    if ns.IsPlain(v) and type(v) == "string" and v ~= "" then return v end
    return nil
end

-- The band's name and the sub zone, or nil.
function Z.Texts()
    if (cfg().zoneSub or "off") == "off" then return nil end
    local main, sub
    local F = ns.MinimapFields
    local inst = F and F.ReadInstance and F.ReadInstance()
    if inst and inst.name then
        main, sub = inst.name, str("GetMinimapZoneText")
    else
        main, sub = str("GetZoneText"), str("GetSubZoneText")
    end
    if not main then return nil end
    if sub == main then sub = nil end
    return main, sub
end

local busy, replaced = false, false
local function write(t, text)
    local now = t:GetText()
    if ns.IsPlain(now) and now == text then return end
    busy = true
    t:SetText(text)
    busy = false
end

function Z.Apply()
    local M = mod()
    local t = MinimapZoneText
    if not Skin.IsWidget(t) or not M.started then return end
    local main, sub = Z.Texts()
    if main then
        replaced = true
        write(t, main)
    elseif replaced then
        -- Off: Blizzard's text.
        replaced = false
        local own = (cfg().zoneSub or "off") == "off" and str("GetMinimapZoneText")
        if own then write(t, own) end
    end
    local want = cfg().zoneSub == "line" and main and sub or nil
    if want and not Z.line and M.head then
        Z.line = M.head:CreateFontString(nil, "OVERLAY")
        Z.line:SetWordWrap(false)
    end
    if Z.line then
        local C = Theme.color
        ns.MinimapLook.TextEdge(Z.line, Theme.body, Theme.fs.micro, false)
        Z.line:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
        Z.line:SetText(want or "")
        Z.line:SetShown(want ~= nil)
        local on = want ~= nil
        if on ~= Z.lineOn then
            Z.lineOn = on
            M.LayoutHead()
        end
    end
end

-- How far the second line shifts the name up.
function Z.Offset() return Z.lineOn and 6 or 0 end
function Z.Layout(align)
    if not Z.line or not Skin.IsWidget(MinimapZoneText) then return end
    Z.line:ClearAllPoints()
    if align == "CENTER" then
        Z.line:SetPoint("TOP", MinimapZoneText, "BOTTOM", 0, 2)
    else
        Z.line:SetPoint("TOPLEFT", MinimapZoneText, "BOTTOMLEFT", 0, 2)
        Z.line:SetPoint("TOPRIGHT", MinimapZoneText, "BOTTOMRIGHT", 0, 2)
    end
    Z.line:SetJustifyH(align)
end

-- After each SetText of Blizzard's: our name, fit and state edge.
local hooked = false
function Z.Hook()
    local M = mod()
    if hooked or not Skin.IsWidget(MinimapZoneText) then return end
    hooked = true
    hooksecurefunc(MinimapZoneText, "SetText", function()
        if busy then return end
        ns.Debug.Guard("Minimap:Zone", Z.Apply)
        ns.Debug.Guard("Minimap", M.FitZone)
        ns.Debug.Guard("Minimap", M.PaintAccent)
    end)
    -- The instance's name may come a moment later.
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
        ns.Events:Register(e, Z, function() C_Timer.After(0, function() ns.Debug.Guard("Minimap:Zone", Z.Apply) end) end)
    end
end
