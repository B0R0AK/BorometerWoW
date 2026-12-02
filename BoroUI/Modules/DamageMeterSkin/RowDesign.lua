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

-- A text with `fromBar` measures its x offset from the bar's edges instead of the row's: beside an
-- icon it keeps clear of it whatever the row height (the icon's automatic size follows it).
function DMS.BarInsetX(r, e, h)
    if not (e and e.fromBar) then return 0 end
    if r.icon.show == false then return 0 end
    local s = (r.icon.size or 0) > 0 and r.icon.size or h
    local inset = s + (r.bar.gap or 2)
    local left, right = 0, 0
    if r.icon.side == "right" then right = inset else left = inset end
    local p = e.point or "LEFT"
    if p:find("LEFT$") then return left end
    if p:find("RIGHT$") then return -right end
    return (left - right) / 2
end

function DMS.ApplyRowDesign(entry)
    local r = layoutOf(entry)
    if not (r and r.on) then
        -- Switched off: hand the row back to Blizzard's own layout once.
        if designed[entry] then
            designed[entry] = nil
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
    -- Name and value can be hidden (the designer's dots); the text stays Blizzard's.
    if bar.Value then bar.Value:SetAlpha(v and v.show == false and 0 or 1) end
    if bar.Name then bar.Name:SetAlpha(n and n.show == false and 0 or 1) end
    if bar.Value and v then
        bar.Value:ClearAllPoints()
        local iconShown = iconFrame and iconFrame:IsShown()
        bar.Value:SetPoint(v.point, entry, v.point, (v.x or 0) + (iconShown and DMS.BarInsetX(r, v, h) or 0), v.y or 0)
        bar.Value:SetJustifyH(justifyOf(v.point))
    end
    local fs = bar.Name
    if fs and n then
        fs:ClearAllPoints()
        fs:SetWidth(0)
        fs:SetWordWrap(false)
        fs:SetJustifyH(justifyOf(n.point))
        local iconShown = iconFrame and iconFrame:IsShown()
        fs:SetPoint(n.point, entry, n.point, (n.x or 0) + (iconShown and DMS.BarInsetX(r, n, h) or 0), n.y or 0)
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
-- Redesigned 01.12.2026 like the unit frame designer (wish: "Blizzarddmg meter Designer
-- aktualisieren wie der Designer vom Einheitenfenster"): the element list on the left (a dot shows
-- or hides), a wide work area with grid and snapping, a tag over the picked element, a position bar
-- (X, Y, align), undo and redo (also Ctrl+Z / Ctrl+Y), the element's settings below.
local D = {}
DMS.RowDesigner = D
local win, canvas, sample, boxes, inspector, refresh, sampleIcon
local picked
local SAMPLE_W, SAMPLE_H, SCALE = 260, 24, 2
local W, PAD, LIST_W = 900, 20, 190
local X0 = PAD + LIST_W + 12
local CANVAS_W, CANVAS_H = W - X0 - PAD, 150
local GRID, SNAP = 2, 3   -- row px between grid lines; px within which a text snaps to its anchor
local gridOn, snapOn = true, true
local listRows, gridLines, tag, posBar, posX, posY, undoBtn, redoBtn = {}, {}, nil, nil, nil, nil, nil, nil
local ELEMENTS = { { key = "icon", label = "Symbol" }, { key = "bar", label = "Balken" },
    { key = "name", label = "Name" }, { key = "value", label = "Wert" } }
local LABELS = { icon = "Symbol", bar = "Balken", name = "Name", value = "Wert" }

-- The sample in the real row's size (2x), within the canvas.
local function realDims()
    local real = DMS.RealRow[view] or {}
    local h = math.max(10, math.min(40, real.h or 24))
    local w = math.max(150, math.min(320, real.w or 260))
    return w, h, real.scale or 1
end
local SAMPLE_SPELL = 589  -- Shadow Word: Pain

-- History: copies of the edited layout (and its two text sizes), per view.
local copy = ns.Copy
local function sizeKey(key)
    if view == "spellRow" then return key == "name" and "bdNameSize" or "bdValueSize" end
    return key == "name" and "nameSize" or "valueSize"
end
local function snapshot()
    return { row = copy(row()), name = cfg()[sizeKey("name")], value = cfg()[sizeKey("value")] }
end
local function restore(s)
    cfg()[view] = copy(s.row)
    cfg()[sizeKey("name")], cfg()[sizeKey("value")] = s.name, s.value
end
local history = { undo = {}, redo = {}, last = nil, view = nil }
local function resetHistory()
    history.undo, history.redo = {}, {}
    history.view = view
    history.last = snapshot()
end

local drawSample  -- below

-- Every change goes through here: into the history, onto the meter, into the sample.
local function apply(fromHistory)
    if not fromHistory then
        if history.view ~= view or not history.last then resetHistory() end
        history.undo[#history.undo + 1] = history.last
        if #history.undo > 40 then table.remove(history.undo, 1) end
        history.redo = {}
        history.last = snapshot()
    end
    if DMS.ApplyRows then DMS.ApplyRows() end
    if drawSample and win and win:IsShown() then drawSample() end
end

local function touch()
    row().on = true
end

-- Font sizes: the meter's, or the breakdown's own where set.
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

local sampleMask
local function paintSampleIcon()
    sampleIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local round = view == "row" and cfg().iconStyle == "round"
    if round and not sampleMask and sampleIcon:GetParent().CreateMaskTexture then
        sampleMask = sampleIcon:GetParent():CreateMaskTexture()
        sampleMask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        sampleMask:SetAllPoints(sampleIcon)
    end
    if sampleMask and round ~= sampleIcon.boroRound then
        sampleIcon.boroRound = round
        if round then sampleIcon:AddMaskTexture(sampleMask) else sampleIcon:RemoveMaskTexture(sampleMask) end
    end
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

local function shownOf(key)
    local r = row()
    if key == "icon" then return r.icon.show ~= false end
    if key == "name" or key == "value" then return r[key].show ~= false end
    return true
end

-- Where a text of the sample sits (scaled), from its point and offset.
local function placeText(b, e)
    b:ClearAllPoints()
    local dx = DMS.BarInsetX(row(), e, SAMPLE_H)
    b:SetPoint(e.point, sample, e.point, ((e.x or 0) + dx) * SCALE, (e.y or 0) * SCALE)
end

-- Grid lines over the work area, aligned to the sample's top left corner.
local function drawGrid()
    for _, t in ipairs(gridLines) do t:Hide() end
    if not gridOn or not sample then return end
    local step = GRID
    while step * SCALE < 8 do step = step * 2 end
    local px = step * SCALE
    local cl, ct = sample:GetLeft(), sample:GetTop()
    local kl, kt = canvas:GetLeft(), canvas:GetTop()
    if not (cl and kl) then return end
    local ox, oy = (cl - kl) % px, (kt - ct) % px
    local n = 0
    local function line(vertical, at)
        n = n + 1
        local t = gridLines[n]
        if not t then
            t = canvas:CreateTexture(nil, "BORDER")
            t:SetTexture(Theme.bar)
            gridLines[n] = t
        end
        local c = C.hair
        t:SetVertexColor(c[1], c[2], c[3], 0.45)
        t:ClearAllPoints()
        if vertical then
            t:SetPoint("TOPLEFT", canvas, "TOPLEFT", at, 0)
            t:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", at, 0)
            Theme:PixelLine(t, false)  -- one screen pixel at any scale
        else
            t:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0, -at)
            t:SetPoint("TOPRIGHT", canvas, "TOPRIGHT", 0, -at)
            Theme:PixelLine(t, true)
        end
        t:Show()
    end
    local x = ox
    while x < CANVAS_W and n < 200 do line(true, x) x = x + px end
    local y = oy
    while y < CANVAS_H and n < 300 do line(false, y) y = y + px end
end

local function refreshList()
    for i, r in ipairs(listRows) do
        local el = ELEMENTS[i]
        r:SetShown(el ~= nil)
        if el then
            r.el = el
            local on = shownOf(el.key)
            r.fs:SetText(L(el.label))
            local sel = picked == el.key
            Theme:SetRole(r.fs, sel and "labelBold" or "label", sel and C.lite or (on and C.text or C.dimmer))
            r.sel:SetShown(sel)
            r.dotOn:SetShown(on)
            r.dot:SetShown(el.key ~= "bar")  -- the bar is always there
        end
    end
end

local function afterDraw()
    drawGrid()
    if tag then
        local b = picked and boxes[picked]
        if b and b:IsShown() then
            local text = L(LABELS[picked])
            if picked == "name" or picked == "value" then
                local e = row()[picked]
                text = ("%s  ·  %d, %d"):format(text, e.x or 0, e.y or 0)
            end
            tag.fs:SetText(text)
            tag:SetSize((tag.fs:GetStringWidth() or 60) + 14, 18)
            tag:ClearAllPoints()
            tag:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 0, 3)
            tag:Show()
        else
            tag:Hide()
        end
    end
    refreshList()
    if posBar then
        local has = picked == "name" or picked == "value"
        for _, part in ipairs(posBar.parts) do part:SetShown(has) end
        posBar.hint:SetShown(not has)
        posBar.hint:SetText(L(picked and "Symbol und Balken liegen am Rand der Zeile; ihre Größe steht unten."
            or "Ein Element in der Liste oder der Vorschau wählen; Name und Wert dann hier genau setzen und ausrichten."))
        if has then posX:Refresh() posY:Refresh() end
    end
    if undoBtn then
        undoBtn:SetAlpha(#history.undo > 0 and 1 or 0.4)
        redoBtn:SetAlpha(#history.redo > 0 and 1 or 0.4)
    end
end

drawSample = function()
    local r = row()
    SAMPLE_W, SAMPLE_H = realDims()
    local H, Wd = SAMPLE_H * SCALE, SAMPLE_W * SCALE
    sample:SetSize(Wd, H)
    local iconOn = r.icon.show ~= false
    local s = ((r.icon.size or 0) > 0 and r.icon.size or SAMPLE_H) * SCALE
    local ib = boxes.icon
    ib:SetSize(s, s)
    ib:ClearAllPoints()
    local side = r.icon.side == "right" and "RIGHT" or "LEFT"
    ib:SetPoint(side, sample, side, 0, 0)
    ib:SetAlpha(iconOn and 1 or 0.3)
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
    for _, k in ipairs({ "name", "value" }) do
        local e = r[k]
        local file = e.font and ns.Look:FontPath(e.font) or (k == "name" and Theme.bodyBold or Theme.display)
        Theme:ApplyOutline(boxes[k].text, file, sizeOf(k) * ts * SCALE, e.outline, "", 0)
    end
    for _, k in ipairs({ "name", "value" }) do
        local b = boxes[k]
        b:SetSize((b.text:GetStringWidth() or 60) + 8, (b.text:GetStringHeight() or 20) + 4)
        b:SetAlpha(shownOf(k) and 1 or 0.3)
    end
    for k, b in pairs(boxes) do
        if b.plate then b.plate:SetRing(picked == k and C.gold or (b.over and C.ctlEdgeHi or C.ctlEdge)) end
    end
    afterDraw()
end

local function pick(key)
    picked = key
    drawSample()
    if refresh then refresh() end
end

-- A text offset after snapping: within SNAP of its anchor it sits on it; with the grid on, on the
-- grid.
local function snap(v)
    if not snapOn then return v end
    if math.abs(v) <= SNAP then return 0 end
    if gridOn then return math.floor(v / GRID + 0.5) * GRID end
    return v
end
D.Snap = snap

-- Dropped text: the nearest anchor of the row (thirds) and the offset from it, unscaled.
local function dropText(key, b)
    local sl, sr, st, sb = sample:GetLeft(), sample:GetRight(), sample:GetTop(), sample:GetBottom()
    local bl, br, bt, bbm = b:GetLeft(), b:GetRight(), b:GetTop(), b:GetBottom()
    if not (sl and bl) then return end
    local cx, cy = (bl + br) / 2, (bt + bbm) / 2
    local Wd, H = sr - sl, st - sb
    local horiz = (cx < sl + Wd / 3) and "LEFT" or ((cx > sr - Wd / 3) and "RIGHT" or "")
    local vert = (cy > st - H / 3) and "TOP" or ((cy < sb + H / 3) and "BOTTOM" or "")
    local point = (vert .. horiz)
    if point == "" then point = "CENTER" end
    local ax = horiz == "LEFT" and sl or (horiz == "RIGHT" and sr or (sl + sr) / 2)
    local bx = horiz == "LEFT" and bl or (horiz == "RIGHT" and br or cx)
    local ay = vert == "TOP" and st or (vert == "BOTTOM" and sb or (st + sb) / 2)
    local by = vert == "TOP" and bt or (vert == "BOTTOM" and bbm or cy)
    local e = row()[key]
    e.point = point
    e.x = snap(math.floor((bx - ax) / SCALE + 0.5) - DMS.BarInsetX(row(), e, SAMPLE_H))
    e.y = snap(math.floor((by - ay) / SCALE + 0.5))
end

-- Split an anchor point into its vertical and horizontal part ("TOPLEFT" -> "TOP", "LEFT").
local function parts(point)
    local v = point:match("^TOP") or point:match("^BOTTOM") or ""
    local h = point:match("LEFT$") or point:match("RIGHT$") or ""
    return v, h
end

-- Align the picked text in the row: left, centre, right; top, middle, bottom. The anchor point
-- moves there; the offset becomes a small inset from the edge (4 px at the sides, 0 elsewhere).
function D.Align(where)
    if not (picked == "name" or picked == "value") then return end
    local e = row()[picked]
    local v, h = parts(e.point or "LEFT")
    if where == "left" then h, e.x = "LEFT", 4
    elseif where == "hcenter" then h, e.x = "", 0
    elseif where == "right" then h, e.x = "RIGHT", -4
    elseif where == "top" then v, e.y = "TOP", 0
    elseif where == "vcenter" then v, e.y = "", 0
    elseif where == "bottom" then v, e.y = "BOTTOM", 0 end
    local p = v .. h
    e.point = p == "" and "CENTER" or p
    touch()
    apply()
    if refresh then refresh() end
end

function D.Undo()
    if history.view ~= view then resetHistory() return end
    local prev = table.remove(history.undo)
    if prev == nil then return end
    history.redo[#history.redo + 1] = snapshot()
    restore(prev)
    history.last = copy(prev)
    apply(true)
    if refresh then refresh() end
end

function D.Redo()
    if history.view ~= view then return end
    local nxt = table.remove(history.redo)
    if nxt == nil then return end
    history.undo[#history.undo + 1] = snapshot()
    restore(nxt)
    history.last = copy(nxt)
    apply(true)
    if refresh then refresh() end
end

-- Template "Streifen" (wish 01.12.2026, after a picture of a meter with round icons): round icon
-- with a metal ring, name and value on one line over a slim bar, the window without a card, only
-- its head as a band. Row height stays Edit Mode's ("Balkenhöhe" about 30 suits it).
function D.Preset(which)
    if which ~= "strip" then return end
    local o = cfg()
    view = "row"
    o.row = o.row or {}
    local r = o.row
    r.on = true
    r.icon = { show = true, side = "left", size = 0 }
    r.bar = { mode = "bottom", h = 10, gap = 6 }
    r.name = { point = "TOPLEFT", x = 1, y = -1, fromBar = true }
    r.value = { point = "TOPRIGHT", x = -1, y = -1, fromBar = true }
    o.iconStyle, o.chrome, o.edge, o.sheen = "round", "bare", false, true
    o.laneColor, o.laneAlpha, o.textEdge, o.barRound = "pitch", 0.85, "shadow", true
    apply()
    if DMS.ApplyAll then DMS.ApplyAll() end
    if refresh then refresh() end
end

local function toggleShown(key)
    local r = row()
    if key == "icon" then r.icon.show = not (r.icon.show ~= false)
    elseif key == "name" or key == "value" then r[key].show = not (r[key].show ~= false)
    else return end
    touch()
    apply()
    if refresh then refresh() end
end
D.ToggleShown = toggleShown

local function box(key, parent)
    local b = CreateFrame("Button", nil, parent)
    b:RegisterForClicks("LeftButtonUp")
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.35, ring = C.ctlEdge, keepRing = true })
    b:SetScript("OnClick", function() pick(key) end)
    b:SetScript("OnEnter", function() b.over = true if picked ~= key then b.plate:SetRing(C.ctlEdgeHi) end end)
    b:SetScript("OnLeave", function() b.over = false if picked ~= key then b.plate:SetRing(C.ctlEdge) end end)
    return b
end

local function buildList(UI)
    local list = CreateFrame("Frame", nil, win)
    list:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -96)
    list:SetSize(LIST_W, 470)
    Theme:Plate(list, { radius = Theme.radius.nest, fill = C.wellDeep, ring = C.hair, keepRing = true })
    local head = UI.FieldHead(list, "Elemente")
    head:SetPoint("TOPLEFT", 10, -8)
    for i = 1, #ELEMENTS do
        local r = CreateFrame("Button", nil, list)
        r:SetHeight(22)
        r:SetPoint("TOPLEFT", 6, -34 - (i - 1) * 24)
        r:SetPoint("RIGHT", list, "RIGHT", -6, 0)
        r.sel = Theme:Plate(r, { radius = Theme.radius.control, fill = C.pickWash, ring = C.gold })
        -- The dot: shown (filled gold) or hidden (an empty ring); a click on it switches.
        local dot = CreateFrame("Button", nil, r)
        dot:SetSize(14, 14)
        dot:SetPoint("LEFT", 4, 0)
        Theme:Plate(dot, { radius = 7, fill = C.wellDeep, ring = C.hairStrong, keepRing = true })
        r.dotOn = dot:CreateTexture(nil, "OVERLAY")
        r.dotOn:SetTexture(Theme.bar)
        r.dotOn:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        r.dotOn:SetSize(6, 6)
        r.dotOn:SetPoint("CENTER")
        r.dot = dot
        dot:SetScript("OnClick", function() if r.el then toggleShown(r.el.key) end end)
        dot:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L("Zeigen oder ausblenden"))
            GameTooltip:Show()
        end)
        dot:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r.fs = Theme:Text(r, nil, C.text, "label")
        r.fs:SetPoint("LEFT", dot, "RIGHT", 8, 0)
        r.fs:SetPoint("RIGHT", r, "RIGHT", -4, 0)
        r.fs:SetJustifyH("LEFT")
        r:SetScript("OnClick", function(self) if self.el then pick(self.el.key) end end)
        r:SetScript("OnEnter", function(self)
            local b = self.el and boxes[self.el.key]
            if b and picked ~= self.el.key then b.plate:SetRing(C.ctlEdgeHi) end
        end)
        r:SetScript("OnLeave", function(self)
            local b = self.el and boxes[self.el.key]
            if b and picked ~= self.el.key then b.plate:SetRing(C.ctlEdge) end
        end)
        listRows[i] = r
    end
    local grid = UI.Check(list, LIST_W - 20, "Raster", function() return gridOn end, function(v) gridOn = v end,
        function() drawGrid() end)
    grid:SetPoint("BOTTOMLEFT", 10, 34)
    local snapC = UI.Check(list, LIST_W - 20, "Einrasten", function() return snapOn end, function(v) snapOn = v end)
    snapC:SetPoint("BOTTOMLEFT", 10, 10)
    grid:Refresh()
    snapC:Refresh()
end

local function buildPosBar(UI)
    posBar = CreateFrame("Frame", nil, win)
    posBar:SetPoint("TOPLEFT", win, "TOPLEFT", X0, -96 - CANVAS_H - 8)
    posBar:SetSize(CANVAS_W, 36)
    Theme:Plate(posBar, { radius = Theme.radius.nest, fill = C.wellDeep, ring = C.hair, keepRing = true })
    posBar.parts = {}
    local function part(p) posBar.parts[#posBar.parts + 1] = p return p end
    posBar.hint = Theme:Text(posBar, nil, C.dim, "hint")
    posBar.hint:SetPoint("LEFT", 12, 0)
    posBar.hint:SetPoint("RIGHT", -12, 0)
    posBar.hint:SetJustifyH("LEFT")
    local function setPos(axis)
        return function(v)
            if not (picked == "name" or picked == "value") then return end
            row()[picked][axis] = v
            touch()
            apply()
        end
    end
    local function getPos(axis)
        return function() return (picked == "name" or picked == "value") and (row()[picked][axis] or 0) or 0 end
    end
    local xl = part(Theme:Text(posBar, nil, C.dim, "label"))
    xl:SetPoint("LEFT", 12, 0)
    xl:SetText("X")
    posX = part(UI.Stepper(posBar, getPos("x"), setPos("x"), -200, 200, 1, function(v) return ("%d"):format(v) end,
        nil, { edit = true }))
    posX:SetPoint("LEFT", xl, "RIGHT", 6, 0)
    local yl = part(Theme:Text(posBar, nil, C.dim, "label"))
    yl:SetPoint("LEFT", posX, "RIGHT", 12, 0)
    yl:SetText("Y")
    posY = part(UI.Stepper(posBar, getPos("y"), setPos("y"), -40, 40, 1, function(v) return ("%d"):format(v) end,
        nil, { edit = true }))
    posY:SetPoint("LEFT", yl, "RIGHT", 6, 0)
    local prev = posY
    for _, a in ipairs({ { "left", "Links" }, { "hcenter", "Mitte" }, { "right", "Rechts" }, { "top", "Oben" },
        { "vcenter", "Mitte" }, { "bottom", "Unten" } }) do
        local b = part(UI.Button(posBar, a[2], 52, function() D.Align(a[1]) end))
        b:SetPoint("LEFT", prev, "RIGHT", prev == posY and 14 or 4, 0)
        b.searchText = nil
        prev = b
    end
end

local function build()
    local UI = ns.UI
    win = UI.Dialog("Zeilen-Designer", "Damage Meter: Symbol, Balken, Name und Wert einer Zeile anordnen", W, 600, true)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetToplevel(true)
    UI.ArrowKeys(win, function(dx, dy) return D.Nudge(dx, dy) end)
    -- Ctrl+Z / Ctrl+Y undo and redo.
    local arrows = win:GetScript("OnKeyDown")
    win:SetScript("OnKeyDown", function(self, key)
        if not InCombatLockdown() then
            local ctrl = IsControlKeyDown and IsControlKeyDown()
            if ctrl and (key == "Z" or key == "Y") then
                if key == "Z" then D.Undo() else D.Redo() end
                self:SetPropagateKeyboardInput(false)
                return
            end
        end
        if arrows then arrows(self, key) end
    end)
    -- Which rows: the meter's or the breakdown's.
    local which = UI.Choice(win, { { "row", "Meter" }, { "spellRow", "Aufschlüsselung" } }, function() return view end,
        function(v) view = v end, function()
            picked = nil
            resetHistory()
            drawSample()
            refresh()
        end)
    which:SetPoint("TOPLEFT", PAD, -58)
    -- Undo and redo, top right.
    redoBtn = UI.Button(win, "Wiederholen", 104, function() D.Redo() end)
    redoBtn:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD, -58)
    undoBtn = UI.Button(win, "Rückgängig", 104, function() D.Undo() end)
    undoBtn:SetPoint("RIGHT", redoBtn, "LEFT", -6, 0)
    local strip = UI.Button(win, "Vorlage „Streifen“", 150, function() D.Preset("strip") end)
    strip:SetPoint("RIGHT", undoBtn, "LEFT", -12, 0)

    buildList(UI)
    canvas = CreateFrame("Frame", nil, win)
    canvas:SetPoint("TOPLEFT", X0, -96)
    canvas:SetSize(CANVAS_W, CANVAS_H)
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
    local mixed = DMS.Mix and DMS.Mix({ 0.75, 0.55, 0.95 }) or { 0.6, 0.45, 0.7 }
    fill:SetVertexColor(mixed[1], mixed[2], mixed[3], 1)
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
        b:SetScript("OnMouseDown", function(self) self:StartMoving() picked = k if refresh then refresh() end end)
        b:SetScript("OnMouseUp", function(self)
            self:StopMovingOrSizing()
            dropText(k, self)
            touch()
            apply()
            refresh()
        end)
        boxes[k] = b
    end
    -- Tag over the picked element.
    tag = CreateFrame("Frame", nil, canvas)
    tag:SetFrameLevel(canvas:GetFrameLevel() + 30)
    Theme:Plate(tag, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.92, ring = C.gold })
    tag.fs = Theme:Text(tag, nil, C.lite, "hint")
    tag.fs:SetPoint("CENTER")
    tag:Hide()
    buildPosBar(UI)

    -- The picked element's settings under the position bar.
    inspector = CreateFrame("Frame", nil, win)
    inspector:SetPoint("TOPLEFT", X0, -96 - CANVAS_H - 56)
    inspector:SetSize(CANVAS_W, 260)
    local on = UI.Check(inspector, 440, "Eigenes Zeilenlayout (aus: Blizzards Anordnung)", function() return row().on end,
        function(v) row().on = v end, function() apply() refresh() end)
    on:SetPoint("TOPLEFT", 0, 0)
    local title = UI.FieldHead(inspector, "Element")
    title:SetPoint("TOPLEFT", 0, -34)
    local hint = Theme:Text(inspector, nil, C.dim, "label")
    hint:SetPoint("TOPLEFT", 0, -62)
    hint:SetWidth(CANVAS_W)
    hint:SetJustifyH("LEFT")
    hint:SetText(L("Name und Wert ziehen (Pfeiltasten: 1 px, mit Umschalt 10 px); Symbol oder Balken anklicken."))
    local function rowSet(path, field)
        return function(v)
            row()[path][field] = v
            touch()
            apply()
        end
    end
    local function rowGet(path, field) return function() return row()[path][field] end end
    local px = function(v) return v == 0 and L("Auto") or ("%d\194\160px"):format(v) end
    -- Icon.
    local iconSide = UI.Choice(inspector, { { "left", "Links" }, { "right", "Rechts" } }, rowGet("icon", "side"), rowSet("icon", "side"))
    iconSide:SetPoint("TOPLEFT", 0, -60)
    local iconSize = UI.Stepper(inspector, rowGet("icon", "size"), rowSet("icon", "size"), 0, 48, 1, px, nil, { edit = true })
    iconSize:SetPoint("TOPLEFT", 190, -60)
    -- Icon set (meter rows only; the breakdown shows spell icons).
    local setLabel = Theme:Text(inspector, nil, C.dim, "label")
    setLabel:SetPoint("TOPLEFT", 0, -103)
    setLabel:SetText(L("Symbolsatz"))
    local iconSet = UI.Dropdown(inspector, 200, DMS.ICON_SETS, function() return cfg().row.iconSet or "spec" end,
        function(v) cfg().row.iconSet = v end, function() apply() end)
    iconSet:SetPoint("TOPLEFT", 120, -96)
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
    end, 8, 24, 0.5, function(v) return ("%s\194\160pt"):format(v) end)
    textSize:SetPoint("TOPLEFT", 0, -62)
    -- Font and outline of the text (wish 02.12.2026); "Wie alle" follows the meter's settings
    -- (Schrift, Rand der Schrift) and stores nothing.
    local fontPick = UI.Dropdown(inspector, 200, function() return ns.Look:TextFontChoices(true) end, function()
        local e = (picked == "name" or picked == "value") and row()[picked]
        return e and e.font or "all"
    end, function(v)
        if picked == "name" or picked == "value" then row()[picked].font = v ~= "all" and v or nil end
    end, function() apply() end, function(k) return k ~= "all" and ns.Look:FontPath(k) or nil end)
    fontPick:SetPoint("TOPLEFT", 60, -96)
    local fontLabel = Theme:Text(inspector, nil, C.dim, "label")
    fontLabel:SetPoint("TOPLEFT", 0, -100)
    fontLabel:SetText(L("Schrift"))
    local outlinePick = UI.Dropdown(inspector, 200, function() return ns.Look:OutlineChoices(true) end, function()
        local e = (picked == "name" or picked == "value") and row()[picked]
        return e and e.outline or "all"
    end, function(v)
        if picked == "name" or picked == "value" then row()[picked].outline = v ~= "all" and v or nil end
    end, function() apply() end)
    outlinePick:SetPoint("TOPLEFT", 345, -96)
    local outlineLabel = Theme:Text(inspector, nil, C.dim, "label")
    outlineLabel:SetPoint("TOPLEFT", 285, -100)
    outlineLabel:SetText(L("Kontur"))
    D._textStyle = { font = fontPick, outline = outlinePick }  -- tests
    -- First name only (meter rows).
    local first = UI.Check(inspector, 440, "Nur Vorname (ohne Server und Nachnamen; im Kampf voller Name)",
        function() return cfg().row.nameMode == "first" end,
        function(v) cfg().row.nameMode = v and "first" or "full" end, function() apply() end)
    first:SetPoint("TOPLEFT", 0, -124)
    local reset = UI.Button(inspector, "Zeile zurücksetzen", 170, function()
        local d = ns.Config:Defaults("meter")[view]
        local r = row()
        for k, v in pairs(d) do r[k] = copy(v) end
        apply()
        refresh()
    end)
    reset:SetPoint("TOPLEFT", 0, -150)
    local note = Theme:Text(inspector, nil, C.dimmer, "hint")
    note:SetPoint("TOPLEFT", 0, -184)
    note:SetWidth(CANVAS_W)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)
    note:SetText(L("Die Probe hat die Höhe der echten Zeile; was über die Zeile hinausragt, schneidet Blizzard ab. Zeilenhöhe, Fenstergröße und Anzahl der Zeilen bleiben in Blizzards Edit Mode. Texte und Werte schreibt Blizzard."))

    local groups = { icon = { iconSide, iconSize, setLabel, iconSet }, bar = { barMode, barH, barGap },
        name = { textSize, fontLabel, fontPick, outlineLabel, outlinePick, first },
        value = { textSize, fontLabel, fontPick, outlineLabel, outlinePick } }
    local mainOnly = { [setLabel] = true, [iconSet] = true, [first] = true }
    refresh = function()
        which:Refresh()
        on:Refresh()
        for _, list in pairs(groups) do for _, c in ipairs(list) do c:Hide() end end
        hint:SetShown(picked == nil)
        title:SetText(L(picked and LABELS[picked] or "Element"))
        for _, c in ipairs(groups[picked] or {}) do
            if not (mainOnly[c] and view ~= "row") then
                c:Show()
                if c.Refresh then c:Refresh() end
            end
        end
        barH:SetShown(picked == "bar" and row().bar.mode ~= "full")
        afterDraw()
    end
    win:HookScript("OnShow", function()
        resetHistory()
        drawSample()
        refresh()
    end)
end

-- Arrow keys: a picked name or value 1 px (Shift: 10 px).
function D.Nudge(dx, dy)
    if not (picked == "name" or picked == "value") or not win or not win:IsShown() then return false end
    local e = row()[picked]
    e.x, e.y = (e.x or 0) + dx, (e.y or 0) + dy
    touch()
    apply()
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
        resetHistory()
        drawSample()
        refresh()
    end, sampleIcon
end
