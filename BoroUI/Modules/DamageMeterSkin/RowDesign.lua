local _, ns = ...

-- The row layout for Blizzard's damage meter: after Blizzard's layout BoroUI places icon, bar, name
-- and value. Only places and sizes; texts and values stay Blizzard's (secret in combat). The
-- designer for it: RowDesigner.lua.
local DMS = ns.DamageMeterSkin

local function cfg() return ns.Config:Get("meter") end
local function layoutOf(entry)
    return (DMS.IsSpellRow and DMS.IsSpellRow(entry)) and cfg().spellRow or cfg().row
end
DMS.LayoutOf = layoutOf
local function plainStr(v) return type(v) == "string" and not ns.IsSecret(v) end

-- Icon sets ----------------------------------------------------------------------------------------
DMS.ICON_SETS = { { "spec", "Spezialisierung (Blizzard)" }, { "class", "Klasse" }, { "circle", "Klasse rund" },
    { "classic", "Klasse klassisch" }, { "color", "Klasse farbig" } }
local atlasOk = {}
local function hasAtlas(a)
    if atlasOk[a] == nil then
        atlasOk[a] = not (C_Texture and C_Texture.GetAtlasInfo) or C_Texture.GetAtlasInfo(a) ~= nil
    end
    return atlasOk[a]
end

-- Puts the class icon of `set` on a texture; false when the set has none.
function DMS.SetClassIcon(tex, set, class)
    if set == "class" or (set == "color" and not hasAtlas("groupfinder-icon-class-color-" .. class:lower())) then
        tex:SetAtlas("classicon-" .. class)
        return true
    elseif set == "color" then
        tex:SetAtlas("groupfinder-icon-class-color-" .. class:lower())
        return true
    elseif set == "circle" or set == "classic" then
        local c = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
        if not c then return false end
        tex:SetTexture(set == "circle" and "Interface\\TargetingFrame\\UI-Classes-Circles"
            or "Interface\\WorldStateFrame\\Icons-Classes")
        local i = set == "classic" and 0.015 or 0
        tex:SetTexCoord(c[1] + i, c[2] - i, c[3] + i, c[4] - i)
        return true
    end
    return false
end

-- `state` remembers what lay under our icon; Blizzard re-sets it only when its pick changes.
local state = setmetatable({}, { __mode = "k" })
local named = setmetatable({}, { __mode = "k" })

local function restoreIcon(entry, tex)
    local a, t = entry.iconAtlasElement, entry.iconTexture
    if plainStr(a) then
        tex:SetAtlas(a)
    elseif t ~= nil then
        tex:SetTexture(t)
    end
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

-- The player's own spec icon.
local function playerSpecIcon()
    -- Forever: the talent tree with the most points; a tie gives nil and the class icon stays.
    if ns.Spec.Known() then return ns.Spec.Icon() end
    if type(GetSpecialization) ~= "function" or type(GetSpecializationInfo) ~= "function" then return nil end
    local ok, i = pcall(GetSpecialization)
    if not ok or type(i) ~= "number" or i < 1 then return nil end
    local ok2, _, _, _, icon = pcall(GetSpecializationInfo, i)
    if ok2 and (type(icon) == "number" or type(icon) == "string") then return icon end
    return nil
end
DMS.PlayerSpecIcon = playerSpecIcon

function DMS.ApplyIdentity(entry, force)
    local r = cfg().row
    local tex = ns.Skin.IsWidget(entry.Icon) and ns.Skin.IsWidget(entry.Icon.Icon) and entry.Icon.Icon or nil
    if tex then
        local set, class = r.iconSet or "spec", entry.classFilename
        -- Own row without a known spec: the player's own spec fills in.
        local own = set == "spec" and plainStr(entry.iconAtlasElement)
            and not ns.IsSecret(entry.isLocalPlayer) and entry.isLocalPlayer == true
            and playerSpecIcon()
        if own then
            local s = state[entry]
            -- s[1] kind, s[4] what it shows.
            if force or not s or s[1] ~= "own" or s[4] ~= own or s[2] ~= entry.iconAtlasElement then
                tex:SetTexture(own)
                tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                s = s or {}
                s[1], s[2], s[3], s[4] = "own", entry.iconAtlasElement, entry.iconTexture, own
                state[entry] = s
            end
        elseif set ~= "spec" and plainStr(class) and class ~= "" then
            local a, t = entry.iconAtlasElement, entry.iconTexture
            local s = state[entry]
            local secret = ns.IsSecret(a) or ns.IsSecret(t)
            if force or secret or not s or s[1] ~= set or s[4] ~= class or s[2] ~= a or s[3] ~= t then
                if DMS.SetClassIcon(tex, set, class) then
                    s = s or {}
                    s[1], s[2], s[3], s[4] = set, (not secret) and a or nil, (not secret) and t or nil, class
                    state[entry] = s
                end
            end
        elseif state[entry] then
            state[entry] = nil
            restoreIcon(entry, tex)
        end
    end
    -- First name only, on plain names (out of combat).
    local fs = entry.StatusBar and entry.StatusBar.Name
    if not fs then return end
    local first, noRank = r.nameMode == "first", cfg().rank == false
    if first or noRank then
        -- Blizzard's own text builders; pcall, because their checks may compare secret fields
        -- ("secret values": numbers and names the game hides from addons in combat).
        local build = noRank and entry.GetFormattedSourceNameText or entry.GetNameText
        if type(build) ~= "function" then return end
        local ok, text = pcall(build, entry)
        if not ok then return end
        local src = entry.sourceName
        if first and plainStr(src) and plainStr(text) then
            local short = src:match("^[^%s%-]+")
            local i, j = text:find(src, 1, true)
            if short and i then text = text:sub(1, i - 1) .. short .. text:sub(j + 1) end
        elseif not noRank then
            return
        end
        -- A secret text may be shown, just not read or changed.
        if not (plainStr(text) or ns.IsSecret(text)) then return end
        fs:SetText(text)
        named[entry] = true
    elseif force and named[entry] then
        named[entry] = nil
        -- Taint: never call entry:UpdateName() from addon code (it writes entry.nameText);
        -- GetNameText only reads.
        if type(entry.GetNameText) == "function" then
            local ok, text = pcall(entry.GetNameText, entry)
            if ok then fs:SetText(text) end
        end
    end
end

local function justifyOf(point)
    if point:find("LEFT") then return "LEFT" elseif point:find("RIGHT") then return "RIGHT" end
    return "CENTER"
end

local function vertOf(point)
    if point:find("TOP") then return "TOP" elseif point:find("BOTTOM") then return "BOTTOM" end
    return ""
end

DMS.RealRow = { row = {}, spellRow = {} }  -- last seen height, width and text scale per kind
DMS.Staged = setmetatable({}, { __mode = "k" })  -- sample rows of the designer: not remembered there

local designed = setmetatable({}, { __mode = "k" })

-- `fromBar`: the x offset counts from the bar's edges instead of the row's.
-- iconShown = false: Blizzard shows no symbol on this row.
function DMS.BarInsetX(r, e, h, iconShown)
    if not (e and e.fromBar) then return 0 end
    local left, right = 0, 0
    if r.icon.show ~= false and iconShown ~= false then
        local s = (r.icon.size or 0) > 0 and r.icon.size or h
        local inset = s + DMS.IconOut(r, s) + (r.bar.gap or 2)
        if r.icon.side == "right" then right = inset else left = inset end
    end
    if cfg().barCut then left = left + DMS.RowLean(r, h) end
    local p = e.point or "LEFT"
    if p:find("LEFT$") then return left end
    if p:find("RIGHT$") then return -right end
    return (left - right) / 2
end

function DMS.ApplyRowDesign(entry)
    local r = layoutOf(entry)
    if not (r and r.on) then
        -- Switched off: hand the row back to Blizzard's layout once.
        if designed[entry] then
            designed[entry] = nil
            DMS.CutRow(entry, nil)
            DMS.SmallText(entry, r or {})
            DMS.SlantIcon(DMS._deco[entry], nil)
            if ns.Skin.IsWidget(entry.Icon) then entry.Icon:SetAlpha(1) end
            local sb = entry.StatusBar
            if sb and sb.Name then sb.Name:SetAlpha(1) end
            if sb and sb.Value then sb.Value:SetAlpha(1) end
            if type(entry.UpdateStyle) == "function" then entry:UpdateStyle() end
        end
        return
    end
    designed[entry] = true
    local bar = entry.StatusBar
    if not bar then return end
    local h = entry:GetHeight()
    if not ns.IsPlain(h) or type(h) ~= "number" or h < 4 then h = 20 end  -- not laid out yet; SetBarHeight brings the real one
    -- Remember the real row size for the designer's sample.
    local kind = (DMS.IsSpellRow and DMS.IsSpellRow(entry)) and "spellRow" or "row"
    local real = DMS.Staged[entry] and {} or DMS.RealRow[kind]
    local w = entry:GetWidth()
    local okScale, ts = false, nil
    if bar.Name and type(bar.Name.GetTextScale) == "function" then okScale, ts = pcall(bar.Name.GetTextScale, bar.Name) end
    real.h = h
    if ns.IsPlain(w) and type(w) == "number" and w > 40 then real.w = w end
    if okScale and type(ts) == "number" and not ns.IsSecret(ts) and ts > 0 then real.scale = ts end
    -- Icon.
    local iconFrame = ns.Skin.IsWidget(entry.Icon) and entry.Icon or nil
    local iconOn = iconFrame and iconFrame:IsShown() and r.icon.show ~= false
    if iconFrame then
        iconFrame:SetAlpha(iconOn and 1 or 0)
        local s = (r.icon.size or 0) > 0 and r.icon.size or h
        iconFrame:SetSize(s, s)
        local side = r.icon.side == "right" and "RIGHT" or "LEFT"
        iconFrame:ClearAllPoints()
        local out = DMS.IconOut(r, s)
        iconFrame:SetPoint(side, entry, side, side == "RIGHT" and -out or out, 0)
        DMS.SlantIcon(DMS._deco[entry], r.icon.slant and iconOn and s or nil)
    end
    -- Texts of a cut row are never taller than the row.
    local cut, d = DMS.IsCut(entry), DMS._deco[entry]
    local fit = cut and DMS.FitSize(DMS.TextRoom(r, h), okScale and ns.IsPlain(ts) and ts and ts > 0 and ts or 1) or nil
    local resized = d.fit ~= fit
    d.fit = fit
    -- Bar.
    local gap = r.bar.gap or 2
    local room = r.value and r.value.beside and DMS.ValueRoom(entry, r, real.w, okScale and ts) or 0
    bar:ClearAllPoints()
    if iconOn and r.icon.side ~= "right" then
        bar:SetPoint("LEFT", iconFrame, "RIGHT", gap, 0)
    else
        bar:SetPoint("LEFT", entry, "LEFT", 0, 0)
    end
    if iconOn and r.icon.side == "right" then
        bar:SetPoint("RIGHT", iconFrame, "LEFT", -gap - room, 0)
    else
        bar:SetPoint("RIGHT", entry, "RIGHT", -1 - room, 0)
    end
    local mode = r.bar.mode or "full"
    if mode == "bottom" then
        bar:SetPoint("BOTTOM", entry, "BOTTOM", 0, 1)
        bar:SetHeight(DMS.BarHeight(r, h))
    elseif mode == "top" then
        bar:SetPoint("TOP", entry, "TOP", 0, -1)
        bar:SetHeight(math.max(1, r.bar.h or 4))
    else
        bar:SetPoint("TOP", entry, "TOP", 0, -1)
        bar:SetPoint("BOTTOM", entry, "BOTTOM", 0, 1)
    end
    DMS.CutRow(entry, cut and DMS.BarHeight(r, h) or nil)
    if resized then DMS.PaintRow(entry) end
    -- Texts: the name runs from its point to the value's edge or the row's edge; never a fixed width.
    local n, v = r.name, r.value
    -- Fine line: both texts stand right above the line, however thin it is in this row.
    if r.line and mode == "bottom" then
        local y = DMS.BarHeight(r, h) + 1
        n, v = n and setmetatable({ y = y }, { __index = n }), v and setmetatable({ y = y }, { __index = v })
    end
    -- Name and value can be hidden.
    if bar.Value then bar.Value:SetAlpha(v and v.show == false and 0 or 1) end
    if bar.Name then bar.Name:SetAlpha(n and n.show == false and 0 or 1) end
    local iconShown = iconFrame ~= nil and iconFrame:IsShown()
    if bar.Value and v then
        bar.Value:ClearAllPoints()
        bar.Value:SetPoint(v.point, entry, v.point, (v.x or 0) + DMS.BarInsetX(r, v, h, iconShown), v.y or 0)
        bar.Value:SetJustifyH(justifyOf(v.point))
    end
    local small = DMS.SmallText(entry, r, okScale and ns.IsPlain(ts) and ts or nil)
    local fs = bar.Name
    if fs and n then
        fs:ClearAllPoints()
        fs:SetWidth(0)
        fs:SetWordWrap(false)
        fs:SetJustifyH(justifyOf(n.point))
        fs:SetPoint(n.point, entry, n.point, (n.x or 0) + DMS.BarInsetX(r, n, h, iconShown), n.y or 0)
        local nh, vert = justifyOf(n.point), vertOf(n.point)
        local sameLine = v and bar.Value and vertOf(v.point) == vert
        local dy = (n.y or 0) - ((sameLine and v.y) or 0)
        if nh == "LEFT" then
            -- Also beside the bar the name runs on to the real number, which the game measures.
            if sameLine and justifyOf(v.point) == "RIGHT" then
                -- A small number stands 2 higher than the large one.
                fs:SetPoint(vert .. "RIGHT", small or bar.Value, vert .. "LEFT", -4, small and dy - 2 or dy)
            else
                fs:SetPoint(vert .. "RIGHT", entry, vert .. "RIGHT", -4, n.y or 0)
            end
        elseif nh == "RIGHT" then
            if sameLine and justifyOf(v.point) == "LEFT" then
                fs:SetPoint(vert .. "LEFT", bar.Value, vert .. "RIGHT", 4, dy)
            else
                fs:SetPoint(vert .. "LEFT", entry, vert .. "LEFT", 4, n.y or 0)
            end
        end
    end
end
