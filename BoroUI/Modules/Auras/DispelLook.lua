local _, ns = ...

-- How BoroUI's debuff buttons show the dispel type.
local DL = {}
ns.DispelLook = DL
ns.Config:Register("dispellook", { style = "edges" })

DL.STYLES = { { "edges", "BoroUI-Rand" }, { "border", "Blizzard-Rahmen" }, { "bordericon", "Rahmen mit Symbol" },
    { "icon", "Nur Symbol" } }

local buttons = setmetatable({}, { __mode = "k" })  -- button -> { top, edges, on }

-- The 2 px edges (made once per button, on its top layer).
function DL.Edges(top, b)
    local list = {}
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 },
        { "TOPLEFT", "BOTTOMLEFT", 2, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 2, nil } }) do
        local t = top:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ns.Theme.bar)
        -- Outside the icon (the 2 px line around it, not over its edge).
        local ox = e[1]:find("LEFT") and -2 or 2
        local oy = e[1]:find("TOP") and 2 or -2
        local ox2 = e[2]:find("LEFT") and -2 or 2
        local oy2 = e[2]:find("TOP") and 2 or -2
        t:SetPoint(e[1], b, e[1], ox, oy)
        t:SetPoint(e[2], b, e[2], ox2, oy2)
        if e[3] then t:SetWidth(e[3]) else t:SetHeight(e[4]) end
        t:Hide()
        list[#list + 1] = t
    end
    return list
end

-- Width of an aura button; secret in combat, then the last plain width is used.
local function widthOf(b, rec, default)
    local w = b:GetWidth()
    if ns.IsPlain(w) and w and w > 0 then rec.w = w end
    return rec.w or default
end

local function apply(b, rec)
    local S = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
    if not S or type(b.AddDispelTypeTexture) ~= "function" then return end
    if type(b.ClearDispelTypeTextures) == "function" then pcall(b.ClearDispelTypeTextures, b) end
    for _, t in ipairs(rec.edges) do t:Hide() end
    if rec.border then rec.border:Hide() end
    if rec.icon then rec.icon:Hide() end
    if not rec.on then return end
    local style = ns.Config:Get("dispellook").style
    if style == "border" or style == "bordericon" then
        if not rec.border then
            rec.border = rec.top:CreateTexture(nil, "OVERLAY", nil, 1)
        end
        -- Around the icon, not on it.
        local o = math.max(2, math.floor(widthOf(b, rec, 24) * 0.12 + 0.5))
        rec.border:ClearAllPoints()
        rec.border:SetPoint("TOPLEFT", b, "TOPLEFT", -o, o)
        rec.border:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", o, -o)
        pcall(b.AddDispelTypeTexture, b, rec.border, { style = style == "border" and S.Border or S.BorderWithIcon })
    elseif style == "icon" then
        if not rec.icon then
            rec.icon = rec.top:CreateTexture(nil, "OVERLAY", nil, 2)
            rec.icon:SetPoint("TOPRIGHT", b, "TOPRIGHT", 3, 3)
        end
        local w = widthOf(b, rec, 20)
        rec.icon:SetSize(math.max(9, w * 0.45), math.max(9, w * 0.45))
        pcall(b.AddDispelTypeTexture, b, rec.icon, { style = S.Icon })
    else
        local map = ns.Theme:DispelColorMap(1)
        for _, t in ipairs(rec.edges) do
            -- BoroUI's type colours (Theme.dispel); a debuff without a type gets no edge.
            pcall(b.AddDispelTypeTexture, b, t, { style = S.PreserveAsset, customDispelColorMap = map })
        end
    end
end

-- A debuff button: its top layer, its 2 px edges, and whether it shows the type at all.
function DL.Apply(b, top, edges, on)
    local rec = buttons[b]
    if not rec then
        rec = { top = top, edges = edges }
        buttons[b] = rec
    end
    rec.on = on and true or false
    apply(b, rec)
end

-- After a change of the setting.
function DL.RefreshAll()
    ns.Combat:Defer(function()
        for b, rec in pairs(buttons) do ns.Debug.Guard("DispelLook", apply, b, rec) end
    end)
end
