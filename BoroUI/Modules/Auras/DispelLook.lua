local _, ns = ...

-- How BoroUI's debuff buttons show the dispel type.
local DL = {}
ns.DispelLook = DL
ns.Config:Register("dispellook", { style = "edges" })

DL.STYLES = { { "edges", "BoroUI-Rand" }, { "border", "Blizzard-Rand" }, { "bordericon", "Rand mit Symbol" },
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
    if rec.rim then rec.rim:Hide() end
    if rec.icon then rec.icon:Hide() end
    if not rec.on then return end
    local style, slant = ns.Config:Get("dispellook").style, rec.slant
    -- BoroUI's type colours (Theme.dispel); a debuff without a type gets no edge.
    local edge = { style = S.PreserveAsset, customDispelColorMap = ns.Theme:DispelColorMap(1) }
    if slant and style ~= "icon" then
        -- One slanted block behind the symbol, 2 px larger. Blizzard's own border is square: BoroUI's stands for it.
        rec.rim = rec.rim or b:CreateTexture(nil, "BACKGROUND", nil, -5)
        rec.rim:SetTexture(ns.ActionButtonSkin.Picture(b, "slant", slant))
        ns.SlantIcon.Cover(rec.rim, b, slant, 2)
        -- On the slanted symbol every debuff has a frame: red where it has no type.
        edge.customDispelColorMap = ns.Theme:DispelColorMap(1, ns.Theme.color.neg)
        pcall(b.AddDispelTypeTexture, b, rec.rim, edge)
        if style ~= "bordericon" then return end
        style = "icon"
    end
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
        end
        rec.icon:SetPoint("TOPRIGHT", b, "TOPRIGHT", 3 + (slant and ns.SlantIcon.Out(slant) or 0), 3)
        local w = slant or widthOf(b, rec, 20)
        rec.icon:SetSize(math.max(9, w * 0.45), math.max(9, w * 0.45))
        pcall(b.AddDispelTypeTexture, b, rec.icon, { style = S.Icon })
    else
        for _, t in ipairs(rec.edges) do pcall(b.AddDispelTypeTexture, b, t, edge) end
    end
end

-- A debuff button: its top layer, its 2 px edges, and whether it shows the type at all.
-- slant: the size of a slanted symbol, nil for a square one.
function DL.Apply(b, top, edges, on, slant)
    local rec = buttons[b]
    if not rec then
        rec = { top = top, edges = edges }
        buttons[b] = rec
    end
    rec.on, rec.slant = on and true or false, slant
    apply(b, rec)
end

-- After a change of the setting.
function DL.RefreshAll()
    ns.Combat:Defer(function()
        for b, rec in pairs(buttons) do ns.Debug.Guard("DispelLook", apply, b, rec) end
    end)
end
