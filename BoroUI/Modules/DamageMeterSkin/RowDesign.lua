local _, ns = ...
local L = ns.L

-- Row designer for Blizzard's damage meter (wish 01.12.2026: "den Blizzard Damage Meter als
-- Designersystem zusammenbauen"). Blizzard lays a row out in UpdateStyle (icon left, bar beside
-- it, name left, value right; DamageMeterEntry.lua); BoroUI's post-hook (Entries.lua, restyle)
-- then places the same parts by the row settings:
--   icon   shown or not, left or right, size (0 = row height)
--   bar    full row height, or a strip at the bottom or top, with a gap to the icon
--   name   anchor point of the row and offset (dragged in the designer)
--   value  the same
-- Only places and sizes: the texts and values stay Blizzard's (secret in combat), and row height,
-- window size and row count stay in Edit Mode. The breakdown's spell rows have a layout of their
-- own (`spellRow`). Main rows can also take another icon set (class icons instead of the spec
-- icon; `classFilename` is never secret) and show the first name only (out of combat: the name is
-- secret in combat and then stays as Blizzard wrote it).
local DMS = ns.DamageMeterSkin
local Theme = ns.Theme
local C = Theme.color

local function cfg() return ns.Config:Get("meter") end
local view = "row"  -- the layout the designer edits: row | spellRow
local function row() return cfg()[view] end
local function layoutOf(entry)
    return (DMS.IsSpellRow and DMS.IsSpellRow(entry)) and cfg().spellRow or cfg().row
end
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

-- Puts the class icon of `set` on a texture; false when the set has none for this class.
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

-- Blizzard re-sets a row's icon only when its own pick changes (UpdateIcon keeps iconTexture /
-- iconAtlasElement); ours stays on top until then. `state` remembers what lay under ours.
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

-- The player's own spec icon, where the client has specs and one is chosen.
local function playerSpecIcon()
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
        -- "spec" on the own row: Blizzard falls back to the class icon when the meter knows no
        -- spec (specIconID 0; seen 01.12.2026 in Forever); the player's own spec fills in.
        local own = set == "spec" and plainStr(entry.iconAtlasElement)
            and not ns.IsSecret(entry.isLocalPlayer) and entry.isLocalPlayer == true
            and playerSpecIcon()
        if own then
            local s = state[entry]
            if force or not s or s[1] ~= "own" .. own or s[2] ~= entry.iconAtlasElement then
                tex:SetTexture(own)
                tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                s = s or {}
                s[1], s[2], s[3] = "own" .. own, entry.iconAtlasElement, entry.iconTexture
                state[entry] = s
            end
        elseif set ~= "spec" and plainStr(class) and class ~= "" then
            local a, t = entry.iconAtlasElement, entry.iconTexture
            local s = state[entry]
            local secret = ns.IsSecret(a) or ns.IsSecret(t)
            if force or secret or not s or s[1] ~= set .. class or s[2] ~= a or s[3] ~= t then
                if DMS.SetClassIcon(tex, set, class) then
                    s = s or {}
                    s[1], s[2], s[3] = set .. class, (not secret) and a or nil, (not secret) and t or nil
                    state[entry] = s
                end
            end
        elseif state[entry] then
            state[entry] = nil
            restoreIcon(entry, tex)
        end
    end
    -- First name: "Name-Realm" or "First Last" -> the first part, inside Blizzard's own text
    -- (place number and markers stay). Only on plain names (out of combat).
    local fs = entry.StatusBar and entry.StatusBar.Name
    if not fs then return end
    if r.nameMode == "first" then
        local src = entry.sourceName
        if not plainStr(src) then return end
        local short = src:match("^[^%s%-]+")
        if not short or short == src then return end
        -- Blizzard's own text, built again (never read back from the font string); pcall: its
        -- checks compare fields that are secret in combat.
        if type(entry.GetNameText) ~= "function" then return end
        local ok, text = pcall(entry.GetNameText, entry)
        if not (ok and plainStr(text)) then return end
        local i, j = text:find(src, 1, true)
        if i then
            fs:SetText(text:sub(1, i - 1) .. short .. text:sub(j + 1))
            named[entry] = true
        end
    elseif force and named[entry] then
        named[entry] = nil
        if type(entry.UpdateName) == "function" then pcall(entry.UpdateName, entry) end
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

local designed = setmetatable({}, { __mode = "k" })

function DMS.ApplyRowDesign(entry)
    local r = layoutOf(entry)
    if not (r and r.on) then
        -- Switched off: hand the row back to Blizzard's own layout once.
        if designed[entry] then
            designed[entry] = nil
            if ns.Skin.IsWidget(entry.Icon) then entry.Icon:SetAlpha(1) end
            if type(entry.UpdateStyle) == "function" then entry:UpdateStyle() end
        end
        return
    end
    designed[entry] = true
    local bar = entry.StatusBar
    if not bar then return end
    local h = entry:GetHeight() or 20
    if h < 4 then h = 20 end  -- not laid out yet; SetBarHeight brings the real one
    -- The real row for the designer's sample (tested 01.12.2026: the breakdown's rows are lower
    -- than the sample, Blizzard's text scale comes on top, and the row clips what sticks out).
    local kind = (DMS.IsSpellRow and DMS.IsSpellRow(entry)) and "spellRow" or "row"
    local real = DMS.RealRow[kind]
    local w = entry:GetWidth()
    local okScale, ts = false, nil
    if bar.Name and type(bar.Name.GetTextScale) == "function" then okScale, ts = pcall(bar.Name.GetTextScale, bar.Name) end
    real.h = h
    if type(w) == "number" and w > 40 then real.w = w end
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
        iconFrame:SetPoint(side, entry, side, 0, 0)
    end
    -- Bar.
    local gap = r.bar.gap or 2
    bar:ClearAllPoints()
    if iconOn and r.icon.side ~= "right" then
        bar:SetPoint("LEFT", iconFrame, "RIGHT", gap, 0)
    else
        bar:SetPoint("LEFT", entry, "LEFT", 0, 0)
    end
    if iconOn and r.icon.side == "right" then
        bar:SetPoint("RIGHT", iconFrame, "LEFT", -gap, 0)
    else
        bar:SetPoint("RIGHT", entry, "RIGHT", -1, 0)
    end
    local mode = r.bar.mode or "full"
    if mode == "bottom" then
        bar:SetPoint("BOTTOM", entry, "BOTTOM", 0, 1)
        bar:SetHeight(math.max(1, r.bar.h or 4))
    elseif mode == "top" then
        bar:SetPoint("TOP", entry, "TOP", 0, -1)
        bar:SetHeight(math.max(1, r.bar.h or 4))
    else
        bar:SetPoint("TOP", entry, "TOP", 0, -1)
        bar:SetPoint("BOTTOM", entry, "BOTTOM", 0, 1)
    end
    -- Texts. The value at its point; the name between its point and the far side: the value's
    -- edge when both share a line on opposite sides (as in Blizzard's layout), else the row's
    -- edge. Never a fixed width (tested 01.12.2026: the row was not laid out yet, its width came
    -- back near 0 and the name shrank to "1. ...").
    local n, v = r.name, r.value
    if bar.Value and v then
        bar.Value:ClearAllPoints()
        bar.Value:SetPoint(v.point, entry, v.point, v.x or 0, v.y or 0)
        bar.Value:SetJustifyH(justifyOf(v.point))
    end
    local fs = bar.Name
    if fs and n then
        fs:ClearAllPoints()
        fs:SetWidth(0)
        fs:SetWordWrap(false)
        fs:SetJustifyH(justifyOf(n.point))
        fs:SetPoint(n.point, entry, n.point, n.x or 0, n.y or 0)
        local nh, vert = justifyOf(n.point), vertOf(n.point)
        local sameLine = v and bar.Value and vertOf(v.point) == vert
        local dy = (n.y or 0) - ((sameLine and v.y) or 0)
        if nh == "LEFT" then
            if sameLine and justifyOf(v.point) == "RIGHT" then
                fs:SetPoint(vert .. "RIGHT", bar.Value, vert .. "LEFT", -4, dy)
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

-- Designer -----------------------------------------------------------------------------------------
local D = {}
DMS.RowDesigner = D
local win, canvas, sample, boxes, inspector, refresh, sampleIcon
local picked
local SAMPLE_W, SAMPLE_H, SCALE = 260, 24, 2
-- The sample in the real row's size (2x), within the canvas.
local function realDims()
    local real = DMS.RealRow[view] or {}
    local h = math.max(10, math.min(40, real.h or 24))
    local w = math.max(150, math.min(290, real.w or 260))
    return w, h, real.scale or 1
end
local SAMPLE_SPELL = 589  -- Shadow Word: Pain

local function apply()
    if DMS.ApplyRows then DMS.ApplyRows() end
end

local function touch()
    row().on = true
end

-- Font sizes: the meter's, or the breakdown's own where set.
local function sizeKey(key)
    if view == "spellRow" then return key == "name" and "bdNameSize" or "bdValueSize" end
    return key == "name" and "nameSize" or "valueSize"
end
local function sizeOf(key)
    return cfg()[sizeKey(key)] or cfg()[key == "name" and "nameSize" or "valueSize"] or 12
end

local function sampleName()
    if view == "spellRow" then
        local n = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(SAMPLE_SPELL)
        return plainStr(n) and n or L("Zauber")
    end
    return cfg().row.nameMode == "first" and "1. Boro" or "1. Boro-Nathrezim"
end

local function paintSampleIcon()
    sampleIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if view == "spellRow" then
        local t = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(SAMPLE_SPELL)
        sampleIcon:SetTexture(t or "Interface\\Icons\\Spell_Shadow_ShadowWordPain")
        return
    end
    -- The player's own class and spec, as the own row would show them.
    local set = cfg().row.iconSet or "spec"
    local _, class = UnitClass("player")
    class = plainStr(class) and class or "PRIEST"
    if set == "spec" then
        local icon = playerSpecIcon()
        if icon then
            sampleIcon:SetTexture(icon)
            sampleIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        else
            sampleIcon:SetAtlas("classicon-" .. class)
        end
    elseif not DMS.SetClassIcon(sampleIcon, set, class) then
        sampleIcon:SetAtlas("classicon-" .. class)
    end
end

-- Where a text of the sample sits (scaled), from its point and offset.
local function placeText(b, e)
    b:ClearAllPoints()
    b:SetPoint(e.point, sample, e.point, (e.x or 0) * SCALE, (e.y or 0) * SCALE)
end

local function drawSample()
    local r = row()
    SAMPLE_W, SAMPLE_H = realDims()
    local H, W = SAMPLE_H * SCALE, SAMPLE_W * SCALE
    sample:SetSize(W, H)
    local iconOn = r.icon.show ~= false
    local s = ((r.icon.size or 0) > 0 and r.icon.size or SAMPLE_H) * SCALE
    local ib = boxes.icon
    ib:SetSize(s, s)
    ib:ClearAllPoints()
    local side = r.icon.side == "right" and "RIGHT" or "LEFT"
    ib:SetPoint(side, sample, side, 0, 0)
    ib:SetAlpha(iconOn and 1 or 0.35)
    paintSampleIcon()
    -- Bar.
    local bb = boxes.bar
    bb:ClearAllPoints()
    local gap = (r.bar.gap or 2) * SCALE
    if iconOn and side == "LEFT" then bb:SetPoint("LEFT", ib, "RIGHT", gap, 0) else bb:SetPoint("LEFT", sample, "LEFT", 0, 0) end
    if iconOn and side == "RIGHT" then bb:SetPoint("RIGHT", ib, "LEFT", -gap, 0) else bb:SetPoint("RIGHT", sample, "RIGHT", 0, 0) end
    local mode = r.bar.mode or "full"
    if mode == "bottom" then
        bb:SetPoint("BOTTOM", sample, "BOTTOM", 0, SCALE)
        bb:SetHeight(math.max(1, r.bar.h or 4) * SCALE)
    elseif mode == "top" then
        bb:SetPoint("TOP", sample, "TOP", 0, -SCALE)
        bb:SetHeight(math.max(1, r.bar.h or 4) * SCALE)
    else
        bb:SetPoint("TOP", sample, "TOP", 0, -SCALE)
        bb:SetPoint("BOTTOM", sample, "BOTTOM", 0, SCALE)
    end
    placeText(boxes.name, r.name)
    placeText(boxes.value, r.value)
    boxes.name.text:SetText(sampleName())
    -- Blizzard's text scale (Edit Mode text size) lies on top of the font size.
    local _, _, ts = realDims()
    boxes.name.text:SetFont(Theme.bodyBold, sizeOf("name") * ts * SCALE, "")
    boxes.value.text:SetFont(Theme.display, sizeOf("value") * ts * SCALE, "")
    for _, k in ipairs({ "name", "value" }) do
        local b = boxes[k]
        b:SetSize((b.text:GetStringWidth() or 60) + 8, (b.text:GetStringHeight() or 20) + 4)
    end
    for k, b in pairs(boxes) do
        if b.plate then b.plate:SetRing(picked == k and C.gold or C.ctlEdge) end
    end
end

-- Dropped text: the nearest anchor of the row (thirds) and the offset from it, unscaled.
local function dropText(key, b)
    local sl, sr, st, sb = sample:GetLeft(), sample:GetRight(), sample:GetTop(), sample:GetBottom()
    local bl, br, bt, bbm = b:GetLeft(), b:GetRight(), b:GetTop(), b:GetBottom()
    if not (sl and bl) then return end
    local cx, cy = (bl + br) / 2, (bt + bbm) / 2
    local W, H = sr - sl, st - sb
    local horiz = (cx < sl + W / 3) and "LEFT" or ((cx > sr - W / 3) and "RIGHT" or "")
    local vert = (cy > st - H / 3) and "TOP" or ((cy < sb + H / 3) and "BOTTOM" or "")
    local point = (vert .. horiz)
    if point == "" then point = "CENTER" end
    local ax = horiz == "LEFT" and sl or (horiz == "RIGHT" and sr or (sl + sr) / 2)
    local bx = horiz == "LEFT" and bl or (horiz == "RIGHT" and br or cx)
    local ay = vert == "TOP" and st or (vert == "BOTTOM" and sb or (st + sb) / 2)
    local by = vert == "TOP" and bt or (vert == "BOTTOM" and bbm or cy)
    local e = row()[key]
    e.point = point
    e.x = math.floor((bx - ax) / SCALE + 0.5)
    e.y = math.floor((by - ay) / SCALE + 0.5)
end

local function box(key, parent)
    local b = CreateFrame("Button", nil, parent)
    b:RegisterForClicks("LeftButtonUp")
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.35, ring = C.ctlEdge, keepRing = true })
    b:SetScript("OnClick", function() picked = key drawSample() refresh() end)
    return b
end

local function build()
    local UI = ns.UI
    win = UI.Dialog("Zeilen-Designer", "Damage Meter: Symbol, Balken, Name und Wert einer Zeile anordnen", 640, 520, true)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetToplevel(true)
    -- Which rows: the meter's or the breakdown's.
    local which = UI.Choice(win, { { "row", "Meter" }, { "spellRow", "Aufschlüsselung" } }, function() return view end,
        function(v) view = v end, function()
            picked = nil
            drawSample()
            refresh()
        end)
    which:SetPoint("TOPLEFT", 20, -58)
    canvas = CreateFrame("Frame", nil, win)
    canvas:SetPoint("TOPLEFT", 20, -96)
    canvas:SetSize(600, 120)
    canvas:SetClipsChildren(true)
    Theme:Plate(canvas, { radius = Theme.radius.nest, fill = C.wellDeep, ring = C.hair, keepRing = true })
    sample = CreateFrame("Frame", nil, canvas)
    sample:SetPoint("CENTER")
    Theme:Plate(sample, { radius = 0, fill = C.comb, ring = false })
    boxes = {}
    -- Bar: a fill at 60 % in a class colour sample.
    boxes.bar = box("bar", sample)
    local fill = boxes.bar:CreateTexture(nil, "ARTWORK")
    fill:SetTexture(Theme.bar)
    fill:SetPoint("TOPLEFT")
    fill:SetPoint("BOTTOMLEFT")
    fill:SetPoint("RIGHT", boxes.bar, "CENTER", 0, 0)
    fill:SetVertexColor(0.75, 0.55, 0.95, 0.8)
    boxes.icon = box("icon", sample)
    sampleIcon = boxes.icon:CreateTexture(nil, "ARTWORK")
    sampleIcon:SetAllPoints()
    for _, k in ipairs({ "name", "value" }) do
        local b = box(k, sample)
        b:SetMovable(true)
        b:SetClampedToScreen(true)
        b:SetFrameLevel(boxes.bar:GetFrameLevel() + 3)
        b.text = b:CreateFontString(nil, "OVERLAY")
        b.text:SetPoint("CENTER")
        b.text:SetTextColor(C.text[1], C.text[2], C.text[3])
        b.text:SetFont(Theme.bodyBold, 24, "")
        b.text:SetText(k == "name" and L("Name") or "12.3K (1.2K)")
        b:SetScript("OnMouseDown", function(self) self:StartMoving() picked = k refresh() end)
        b:SetScript("OnMouseUp", function(self)
            self:StopMovingOrSizing()
            dropText(k, self)
            touch()
            apply()
            drawSample()
            refresh()
        end)
        boxes[k] = b
    end

    inspector = CreateFrame("Frame", nil, win)
    inspector:SetPoint("TOPLEFT", 20, -232)
    inspector:SetSize(600, 260)
    local on = UI.Check(inspector, 440, "Eigenes Zeilenlayout (aus: Blizzards Anordnung)", function() return row().on end,
        function(v) row().on = v end, function() apply() refresh() end)
    on:SetPoint("TOPLEFT", 0, 0)
    local title = UI.FieldHead(inspector, "Element")
    title:SetPoint("TOPLEFT", 0, -34)
    local hint = Theme:Text(inspector, nil, C.dim, "label")
    hint:SetPoint("TOPLEFT", 0, -62)
    hint:SetWidth(600)
    hint:SetJustifyH("LEFT")
    hint:SetText(L("Name und Wert ziehen (Pfeiltasten: 1 px, mit Umschalt 10 px); Symbol oder Balken anklicken."))
    local function rowSet(path, field)
        return function(v)
            row()[path][field] = v
            touch()
            apply()
            drawSample()
        end
    end
    local function rowGet(path, field) return function() return row()[path][field] end end
    local px = function(v) return v == 0 and L("Auto") or ("%d\194\160px"):format(v) end
    -- Icon.
    local iconShow = UI.Check(inspector, 140, "Zeigen", function() return row().icon.show ~= false end, rowSet("icon", "show"),
        function() refresh() end)
    iconShow:SetPoint("TOPLEFT", 0, -62)
    local iconSide = UI.Choice(inspector, { { "left", "Links" }, { "right", "Rechts" } }, rowGet("icon", "side"), rowSet("icon", "side"))
    iconSide:SetPoint("TOPLEFT", 150, -60)
    local iconSize = UI.Stepper(inspector, rowGet("icon", "size"), rowSet("icon", "size"), 0, 48, 1, px, nil, { edit = true })
    iconSize:SetPoint("TOPLEFT", 340, -60)
    -- Icon set (meter rows only; the breakdown shows spell icons).
    local setLabel = Theme:Text(inspector, nil, C.dim, "label")
    setLabel:SetPoint("TOPLEFT", 0, -103)
    setLabel:SetText(L("Symbolsatz"))
    local iconSet = UI.Dropdown(inspector, 200, DMS.ICON_SETS, function() return cfg().row.iconSet or "spec" end,
        function(v) cfg().row.iconSet = v end, function()
            apply()
            drawSample()
        end)
    iconSet:SetPoint("TOPLEFT", 150, -96)
    -- Bar.
    local barMode = UI.Choice(inspector, { { "full", "Volle Höhe" }, { "bottom", "Streifen unten" }, { "top", "Streifen oben" } },
        rowGet("bar", "mode"), rowSet("bar", "mode"), function() refresh() end)
    barMode:SetPoint("TOPLEFT", 0, -60)
    local barH = UI.Stepper(inspector, rowGet("bar", "h"), rowSet("bar", "h"), 1, 20, 1,
        function(v) return ("%d\194\160px"):format(v) end, nil, { edit = true })
    barH:SetPoint("TOPLEFT", 0, -96)
    local barGap = UI.Stepper(inspector, rowGet("bar", "gap"), rowSet("bar", "gap"), 0, 12, 1,
        function(v) return ("%d\194\160px %s"):format(v, L("Abstand")) end, nil, { edit = true })
    barGap:SetPoint("TOPLEFT", 150, -96)
    -- Texts: size (the meter's own font sizes, or the breakdown's).
    local textSize = UI.Stepper(inspector, function() return sizeOf(picked) end, function(v)
        cfg()[sizeKey(picked)] = v
        apply()
        drawSample()
    end, 8, 24, 0.5, function(v) return ("%s\194\160pt"):format(v) end)
    textSize:SetPoint("TOPLEFT", 0, -62)
    -- First name only (meter rows).
    local first = UI.Check(inspector, 440, "Nur Vorname (ohne Server und Nachnamen; im Kampf voller Name)",
        function() return cfg().row.nameMode == "first" end,
        function(v) cfg().row.nameMode = v and "first" or "full" end, function()
            apply()
            drawSample()
        end)
    first:SetPoint("TOPLEFT", 0, -96)
    local reset = UI.Button(inspector, "Zeile zurücksetzen", 170, function()
        local d = ns.Config:Defaults("meter")[view]
        local r = row()
        for k, v in pairs(d) do
            if type(v) == "table" then
                r[k] = {}
                for kk, vv in pairs(v) do r[k][kk] = vv end
            else
                r[k] = v
            end
        end
        apply()
        drawSample()
        refresh()
    end)
    reset:SetPoint("TOPLEFT", 0, -150)
    local note = Theme:Text(inspector, nil, C.dimmer, "hint")
    note:SetPoint("TOPLEFT", 0, -184)
    note:SetWidth(600)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)
    note:SetText(L("Die Probe hat die Höhe der echten Zeile; was über die Zeile hinausragt, schneidet Blizzard ab. Zeilenhöhe, Fenstergröße und Anzahl der Zeilen bleiben in Blizzards Edit Mode. Texte und Werte schreibt Blizzard."))

    local groups = { icon = { iconShow, iconSide, iconSize, setLabel, iconSet }, bar = { barMode, barH, barGap },
        name = { textSize, first }, value = { textSize } }
    local mainOnly = { [setLabel] = true, [iconSet] = true, [first] = true }
    refresh = function()
        which:Refresh()
        on:Refresh()
        for _, list in pairs(groups) do for _, c in ipairs(list) do c:Hide() end end
        hint:SetShown(picked == nil)
        local labels = { icon = "Symbol", bar = "Balken", name = "Name", value = "Wert" }
        title:SetText(L(picked and labels[picked] or "Element"))
        for _, c in ipairs(groups[picked] or {}) do
            if not (mainOnly[c] and view ~= "row") then
                c:Show()
                if c.Refresh then c:Refresh() end
            end
        end
        barH:SetShown(picked == "bar" and row().bar.mode ~= "full")
    end
    win:HookScript("OnShow", function() drawSample() refresh() end)
    ns.UI.ArrowKeys(win, D.Nudge)
end

-- Arrow keys: a picked name or value 1 px (Shift: 10 px).
function D.Nudge(dx, dy)
    if not (picked == "name" or picked == "value") or not win or not win:IsShown() then return false end
    local e = row()[picked]
    e.x, e.y = (e.x or 0) + dx, (e.y or 0) + dy
    touch()
    apply()
    drawSample()
    refresh()
    return true
end

function D.Open()
    if not win then build() end
    win:ClearAllPoints()
    win:SetPoint("CENTER")
    win:Show()
    win:Raise()
end

function D._state()  -- tests
    return win, boxes, function(k) picked = k end, dropText, function(v)
        view = v
        drawSample()
        refresh()
    end, sampleIcon
end
