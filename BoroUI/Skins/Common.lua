local _, ns = ...

-- Shared helpers for Blizzard window skins; skins call these, they never style by hand.
-- No keys are written into Blizzard frames (taint): art is hidden by alpha, own regions are added.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius

local skinned = setmetatable({}, { __mode = "k" })

-- Widgets are tables; a guard against keys missing on this client.
local function isWidget(obj) return type(obj) == "table" end
Skin.IsWidget = isWidget

-- True the first time it sees `obj`, so every helper runs once per object.
function Skin.Once(obj)
    if not isWidget(obj) or skinned[obj] then return false end
    skinned[obj] = true
    return true
end

-- The values of one call (GetRegions, GetChildren) in a reused table; returns how many.
local function collect(t, n, a, b, c, d, e, f, g, h, ...)
    t[n + 1], t[n + 2], t[n + 3], t[n + 4], t[n + 5], t[n + 6], t[n + 7], t[n + 8] = a, b, c, d, e, f, g, h
    local rest = select("#", ...)
    if rest > 0 then return collect(t, n + 8, ...) end
    return n + 8
end
function Skin.Collect(t, ...)
    local count = select("#", ...)
    local filled = count > 0 and collect(t, 0, ...) or 0
    for i = filled + 1, t.n or 0 do t[i] = nil end  -- what a longer list left behind
    t.n = count
    return count
end

-- Hides all texture regions of a frame.
local stripScratch = {}
function Skin.StripTextures(frame)
    local n = Skin.Collect(stripScratch, frame:GetRegions())
    for i = 1, n do
        local region = stripScratch[i]
        if region and region:IsObjectType("Texture") then region:SetAlpha(0) end
    end
end

function Skin.Hide(region)
    if isWidget(region) then region:SetAlpha(0) end
end

-- `role` from Theme.roles; the old (size, color) form maps to running text.
function Skin.Font(fs, role, color)
    -- Only font strings: in 12.x some such fields are frames.
    if not isWidget(fs) or type(fs.SetFont) ~= "function" or type(fs.SetTextColor) ~= "function" then return end
    if type(role) == "number" then
        Theme:SetRole(fs, "label", color, role)
    else
        Theme:SetRole(fs, role or "label", color)
    end
end

function Skin.Tint(texture, color, desaturate)
    if not isWidget(texture) then return end
    if desaturate then texture:SetDesaturated(true) end
    texture:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
end

-- Field (DESIGN.md "Feld"): comb, square, hairline edge.
function Skin.Field(owner, anchor, inset)
    return Theme:Plate(owner, { anchor = anchor, inset = inset, fill = C.pitch, alpha = 0.42, ring = false, section = true })
end

-- The quiet hover of every control: a light veil the game shows by itself under the pointer. Never gold.
function Skin.Veil(tex, inset)
    if not isWidget(tex) then return end
    tex:SetTexture(Theme.bar)
    ns.TexCoord(tex, 0, 1, 0, 1)
    tex:SetBlendMode("ADD")
    tex:SetVertexColor(C.text[1], C.text[2], C.text[3], 1)
    tex:SetAlpha(0.14)
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", inset, -inset)
    tex:SetPoint("BOTTOMRIGHT", -inset, inset)
end

-- The close sign: Blizzard's red pictures go (alpha survives their changes), a quiet "×" takes their place.
-- The bright "×" lies in the layer the game shows only under the pointer, so no script is needed.
local CLOSE_SIZE = 22
local CLOSE_ART = { "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }
local closeGlyphs = setmetatable({}, { __mode = "k" })
function Skin.CloseGlyph(button)
    if not Skin.Once(button) then return false end
    for _, get in ipairs(CLOSE_ART) do
        if type(button[get]) == "function" then Skin.Hide(button[get](button)) end
    end
    local glyph = Theme:Text(button, CLOSE_SIZE, C.dim, "label")
    local lit = button:CreateFontString(nil, "HIGHLIGHT")
    Theme:SetRole(lit, "label", C.inkHi, CLOSE_SIZE)
    for _, fs in ipairs({ glyph, lit }) do
        fs:SetPoint("CENTER", 0, 1)
        fs:SetText("×")
    end
    closeGlyphs[button] = { glyph = glyph, lit = lit }
    return true
end
function Skin.CloseGlyphOf(button) return closeGlyphs[button] end  -- tests

-- Close button of a window: the quiet sign, larger and away from the corner.
function Skin.CloseButton(button)
    if not isWidget(button) then return end
    -- A close button with a word on it is a normal button.
    local text = type(button.GetText) == "function" and button:GetText()
    local w = button:GetWidth() or 0
    if (type(text) == "string" and text ~= "") or w > 40 then
        Skin.Button(button)
        return
    end
    if not Skin.CloseGlyph(button) then return end
    local function inset()
        local point, rel, relPoint, x, y = button:GetPoint(1)
        if point ~= "TOPRIGHT" or type(x) ~= "number" or type(y) ~= "number" then return end
        button:SetSize(26, 26)
        button:ClearAllPoints()
        button:SetPoint(point, rel, relPoint, math.min(x, 0) - 6, math.min(y, 0) - 4)
    end
    -- Protected buttons are only moved out of combat.
    if not (InCombatLockdown() and type(button.IsProtected) == "function" and button:IsProtected()) then
        pcall(inset)
    end
end

-- BoroUI's own signs (tools/gen-ui-icons.py) on Blizzard's buttons. A sign is set as the button's own
-- pictures, so the game itself swaps normal, pressed and disabled: no script, nothing to read.
local SIGN_PATH = "Interface\\AddOns\\BoroUI\\Media\\sign-"
local SIGN_INKS = { GetNormalTexture = "inkSoft", GetPushedTexture = "lite", GetDisabledTexture = "dimmer" }
local SIGN_SET = { GetNormalTexture = "SetNormalTexture", GetPushedTexture = "SetPushedTexture",
    GetDisabledTexture = "SetDisabledTexture" }
-- Two arrows are the mirrored pictures of the others: file and the piece of it to show.
local MIRRORED = { right = { "left", 1, 0, 0, 1 }, up = { "down", 0, 1, 1, 0 } }
local signPlates = setmetatable({}, { __mode = "k" })

function Skin.SignFile(sign) return SIGN_PATH .. sign .. ".tga" end

local function signPicture(button, tex, sign, size, right, color)
    if not isWidget(tex) then return end
    local m = MIRRORED[sign]
    if m then ns.TexCoord(tex, m[2], m[3], m[4], m[5]) else ns.TexCoord(tex, 0, 1, 0, 1) end
    tex:SetVertexColor(color[1], color[2], color[3], 1)
    tex:SetAlpha(1)
    tex:ClearAllPoints()
    tex:SetPoint("CENTER", button, right and "RIGHT" or "CENTER", right or 0, 0)
    tex:SetSize(size, size)
end

-- The sign in all states, `size` large, in the middle or with `right` measured from the right edge.
function Skin.SignStates(button, sign, size, right)
    if not isWidget(button) or type(button.SetNormalTexture) ~= "function" then return false end
    local file = Skin.SignFile(MIRRORED[sign] and MIRRORED[sign][1] or sign)
    for get, ink in pairs(SIGN_INKS) do
        button[SIGN_SET[get]](button, file)
        signPicture(button, button[get](button), sign, size, right, C[ink])
    end
    return true
end

-- A bare arrow: "left", "right", "up", "down"; brighter under the pointer. The caller hides Blizzard's.
function Skin.Arrow(button, sign, size, right)
    if not Skin.SignStates(button, sign, size, right) then return false end
    button:SetHighlightTexture(Skin.SignFile(MIRRORED[sign] and MIRRORED[sign][1] or sign))
    local lit = button:GetHighlightTexture()
    signPicture(button, lit, sign, size, right, C.inkHi)
    if isWidget(lit) then lit:SetBlendMode("BLEND") end
    return true
end

-- The two arrow buttons of a scroll bar. Blizzard swaps the picture in its field Texture: it stays, invisible.
function Skin.ScrollArrows(bar)
    for key, sign in pairs({ Back = bar.isHorizontal and "left" or "up", Forward = bar.isHorizontal and "right" or "down" }) do
        local b = bar[key]
        if isWidget(b) and isWidget(b.Texture) and Skin.Arrow(b, sign, 12) then
            Skin.Hide(b.Texture)
            Skin.Hide(b.Overlay)
        end
    end
end

-- The plate behind the sign. No "hook" (own code after Blizzard's) is set on the button: some of
-- these sit in windows that cast spells, where addon code must stay out.
local function signPlate(button, box)
    local frame = CreateFrame("Frame", nil, button)
    frame:SetSize(box, box)
    frame:SetPoint("CENTER", button, "CENTER", 0, 0)
    frame:SetFrameLevel(math.max(0, (button:GetFrameLevel() or 1) - 1))
    signPlates[button] = Theme:Plate(frame, { radius = R.control, grad = Theme.grad.lift2, control = true,
        ring = not Theme:Poster() and C.ctlEdge, keepRing = true })
end

-- A light veil the game shows by itself while the mouse is on the button.
local function signHover(tex, button, box)
    tex:SetTexture(Theme.bar)
    ns.TexCoord(tex, 0, 1, 0, 1)
    tex:SetBlendMode("ADD")
    tex:SetVertexColor(C.text[1], C.text[2], C.text[3], 0.12)
    tex:SetAlpha(1)
    tex:ClearAllPoints()
    tex:SetPoint("CENTER", button, "CENTER", 0, 0)
    tex:SetSize(box - 2, box - 2)
end

-- A small button with one sign on BoroUI's plate.
function Skin.SignButton(button, sign, box)
    if not isWidget(button) or type(button.SetNormalTexture) ~= "function" or not Skin.Once(button) then return end
    box = box or 22
    Skin.SignStates(button, sign, box - 6)
    local glow = button:GetHighlightTexture()
    if isWidget(glow) then signHover(glow, button, box) end
    signPlate(button, box)
end

-- A dropdown that is only an arrow (Blizzard swaps its picture on every press): hide it, draw ours.
function Skin.SignDropdown(button, box)
    if not isWidget(button) or not Skin.Once(button) then return end
    box = box or 22
    for _, region in ipairs({ button:GetRegions() }) do
        if isWidget(region) then region:SetAlpha(0) end
    end
    signPlate(button, box)
    signHover(button:CreateTexture(nil, "HIGHLIGHT"), button, box)
    local tex = button:CreateTexture(nil, "OVERLAY")
    tex:SetTexture(Skin.SignFile("down"))
    tex:SetSize(box - 6, box - 6)
    tex:SetPoint("CENTER", button, "CENTER", 0, 0)
    tex:SetVertexColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3], 1)
end
function Skin.SignPlate(button) return signPlates[button] end  -- tests

-- Maximize and minimize: quiet like close, with their own mark (open square, bar).
function Skin.SizeButton(button, kind)
    if not Skin.Once(button) then return end
    for _, tex in ipairs({ button:GetNormalTexture(), button:GetPushedTexture(), button:GetDisabledTexture(),
        button:GetHighlightTexture() }) do
        if isWidget(tex) then tex:SetAlpha(0) end
    end
    local parts = {}
    local function line(w, h, point, x, y)
        local t = button:CreateTexture(nil, "OVERLAY")
        t:SetTexture(Theme.bar)
        t:SetSize(w, h)
        t:SetPoint(point, button, "CENTER", x, y)
        parts[#parts + 1] = t
    end
    if kind == "max" then
        line(10, 1, "CENTER", 0, 4)    -- top
        line(10, 1, "CENTER", 0, -4)   -- bottom
        line(1, 9, "CENTER", -5, 0)    -- left
        line(1, 9, "CENTER", 5, 0)     -- right
        line(10, 1, "CENTER", 0, 3)    -- second top line: the head of a window
    else
        line(10, 2, "CENTER", 0, -3)
    end
    local function ink(c)
        for _, t in ipairs(parts) do t:SetVertexColor(c[1], c[2], c[3], 1) end
    end
    ink(C.dim)
    button:HookScript("OnEnter", function() ink(C.inkHi) end)
    button:HookScript("OnLeave", function() ink(C.dim) end)
end

-- The plate every push button stands on; `hot` = the gold one. In "Plakat" only the hot one is filled.
local BUTTON_ART = { "Left", "Middle", "Right", "Center" }
function Skin.ButtonPlate(button, hot)
    for _, key in ipairs(BUTTON_ART) do Skin.Hide(button[key]) end
    if hot then return Theme:Plate(button, { radius = R.control, grad = Theme.grad.hot, ring = false, lit = true }) end
    return Theme:Plate(button, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true, control = true })
end

-- Button: a forged plate, quiet at rest; `hot` = the one hot button of a bar (gold).
function Skin.Button(button, hot)
    if not Skin.Once(button) then return end
    Skin.Hide(button:GetNormalTexture())
    Skin.Hide(button:GetPushedTexture())
    Skin.Hide(button:GetDisabledTexture())
    -- Hover through the button's own highlight texture (scripts get re-set by Blizzard); every highlight becomes our veil.
    local busy = false
    local function ownHighlight(self)
        if busy or hot then
            local h = self:GetHighlightTexture()
            if isWidget(h) then h:SetAlpha(0) end
            return
        end
        busy = true
        self:SetHighlightTexture(Theme.bar)
        Skin.Veil(self:GetHighlightTexture(), 1)
        busy = false
    end
    for _, method in ipairs({ "SetHighlightAtlas", "SetHighlightTexture" }) do
        if type(button[method]) == "function" then hooksecurefunc(button, method, ownHighlight) end
    end
    ownHighlight(button)
    local fs = button:GetFontString()
    local plate = Skin.ButtonPlate(button, hot)
    if hot then
        Skin.ButtonFonts(button, "labelBold", "inkOnGold", "inkOnGold", "inkOnGold")
        if isWidget(fs) then Skin.Font(fs, "labelBold", C.inkOnGold) end
        return
    end
    Skin.Hover(button, plate, fs)
    local role = Theme:WordRole()
    Skin.ButtonFonts(button, role, "text", "lite", "dim")
    if isWidget(fs) then Skin.Font(fs, role, C.text) end
end

-- The button's own font objects: the client switches between them, so the hover ink lives there.
function Skin.ButtonFonts(button, role, normal, highlight, disabled)
    if type(button.SetNormalFontObject) ~= "function" then return end
    button:SetNormalFontObject(Theme:FontObject(role, normal))
    button:SetHighlightFontObject(Theme:FontObject(role, highlight))
    button:SetDisabledFontObject(Theme:FontObject(role, disabled))
end

-- Hover of a button: lift and the stronger ring, where script hooks survive. Also ring-only hover (slots, toggles, cards).
function Skin.HoverRing(frame, plate, rest)
    frame:HookScript("OnEnter", function() plate:SetRing(C.ctlEdgeHi) end)
    frame:HookScript("OnLeave", function() plate:SetRing(rest or C.ctlEdge) end)
end

function Skin.Hover(button, plate, fs)
    button:HookScript("OnEnter", function(self)
        if self.IsEnabled and not self:IsEnabled() then return end
        plate:SetFill(Theme.grad.lift3)
        plate:SetRing(C.ctlEdgeHi)
    end)
    button:HookScript("OnLeave", function()
        plate:SetFill(Theme.grad.lift2)
        plate:SetRing(C.ctlEdge)
    end)
end

local SCROLL_ART = { "Begin", "Middle", "End" }

-- Scroll bar: the track as a well, the thumb as a bronze mark.
-- `bare`: no script hook (own code after Blizzard's), for windows where addon code must stay out.
function Skin.ScrollBar(bar, bare)
    if not Skin.Once(bar) then return end
    Skin.Hide(bar.Backplate)
    Skin.Hide(bar.Background)
    local track, thumb = bar.Track, isWidget(bar.Track) and bar.Track.Thumb
    if isWidget(track) then
        for _, k in ipairs(SCROLL_ART) do Skin.Hide(track[k]) end
        Theme:Plate(track, { fill = C.well, ring = false })
    end
    if isWidget(thumb) then
        for _, k in ipairs(SCROLL_ART) do Skin.Hide(thumb[k]) end
        local plate = Theme:Plate(thumb, { fill = C.thumb, ring = false, inset = 1 })
        if not bare then
            thumb:HookScript("OnEnter", function() plate:SetFill(C.deep) end)
            thumb:HookScript("OnLeave", function() plate:SetFill(C.thumb) end)
        end
    end
    Skin.ScrollArrows(bar)
end

-- Inset as a field: border off, comb with a hairline. Plates are kept by inset so a skin can move the fill.
Skin.insetPlates = setmetatable({}, { __mode = "k" })

function Skin.Inset(inset)
    if not Skin.Once(inset) then return end
    if isWidget(inset.NineSlice) then inset.NineSlice:SetAlpha(0) end
    Skin.Hide(inset.Bg)
    Skin.insetPlates[inset] = Skin.Field(inset)
end

-- Edit boxes as a well with a hairline ("Plakat": only a line under them); with the focus it is gold.
-- `bare`: no script hook; the ring then follows the focus on every call (the skin's own paint).
-- `radius`: rounder corners than a control's.
local editPlates = setmetatable({}, { __mode = "k" })
local EDIT_ART = { "Left", "Middle", "Mid", "Right" }  -- Mid: chat input art (CommunitiesChatEditBoxTemplate)
function Skin.EditBox(box, bare, radius)
    if not isWidget(box) then return end
    local plate = editPlates[box]
    if not plate then
        if not Skin.Once(box) then return end
        for _, key in ipairs(EDIT_ART) do Skin.Hide(box[key]) end
        -- keepRing: the gold focus ring shows also with "rings off".
        plate = Theme:Plate(box, { radius = radius or R.control, fill = C.wellDeep, ring = C.hairStrong, inset = -2, keepRing = true,
            control = true })
        editPlates[box] = plate
        if not bare then
            box:HookScript("OnEditFocusGained", function() plate:SetRing(C.gold) end)
            box:HookScript("OnEditFocusLost", function() plate:SetRing(C.hairStrong) end)
        end
    end
    if bare and type(box.HasFocus) == "function" then
        plate:SetRing(box:HasFocus() and C.gold or C.hairStrong)
    end
end
function Skin.EditPlate(box) return editPlates[box] end  -- tests

-- Quality as a short stroke at the foot of a symbol instead of a coloured frame (setting skinLook.qualityStroke).
function Skin.QualityAsStroke()
    local look = ns.Config:Get("skinLook")
    return not look or look.qualityStroke ~= false
end

-- BoroUI's own stroke, for symbols whose quality colour a skin reads itself. No colour hides it.
local strokes = setmetatable({}, { __mode = "k" })
function Skin.QualityStroke(owner, color)
    local s = strokes[owner]
    if not color then
        if s then s:Hide() end
        return
    end
    if not s then
        s = owner:CreateTexture(nil, "OVERLAY")
        s:SetTexture(Theme.bar)
        s:SetHeight(3)
        s:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", 2, 1)
        s:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -2, 1)
        strokes[owner] = s
    end
    s:SetVertexColor(color[1], color[2], color[3], 1)
    s:Show()
end
function Skin.QualityStrokeOf(owner) return strokes[owner] end  -- tests

-- The common bar behind small buttons (micro menu, bag bar): one plate, 4 wider on every side.
function Skin.Strip(owner)
    return Theme:Plate(owner, { radius = R.popover, grad = Theme.grad.bar, ring = C.hairStrong, lit = true, inset = -4 })
end

-- Item slots: slot art off, a dark mark, cropped icon.
-- Style "Plakat": a font object of the capitals face for buttons that carry their own text.
local capsFonts = {}
function Skin.CapsFont(size, ink)
    local key = size .. ink
    local f = capsFonts[key]
    if not f then
        f = CreateFont("BoroUICaps_" .. size .. "_" .. ink)
        f:SetFont(Theme.caps, size, "")
        f:SetTextColor(C[ink][1], C[ink][2], C[ink][3], 1)
        f:SetShadowColor(0, 0, 0, 1)
        f:SetShadowOffset(1, -1)
        capsFonts[key] = f
    end
    return f
end

-- Plates are kept by button so skins can colour the ring later.
Skin.slotPlates = setmetatable({}, { __mode = "k" })

-- Blizzard's slot art goes, the symbol is cropped, the quality frame becomes a stroke. Regions only:
-- safe on protected buttons. `place`: the region the stroke stands in.
function Skin.SlotArt(button, place)
    local name = button:GetName()
    if type(name) == "string" then Skin.Hide(_G[name .. "Frame"]) end
    if isWidget(button.BorderFrame) then button.BorderFrame:SetAlpha(0) end
    if type(button.GetNormalTexture) == "function" then Skin.Hide(button:GetNormalTexture()) end
    local icon = isWidget(button.icon) and button.icon or button.Icon
    if isWidget(icon) then ns.TexCoord(icon, 0.08, 0.92, 0.08, 0.92) end
    -- Blizzard keeps colouring, showing and hiding its quality frame;
    -- only its place and the piece of the picture it shows (the frame's lower edge) are ours.
    local border = button.IconBorder
    if Skin.QualityAsStroke() and isWidget(border) and type(border.ClearAllPoints) == "function" then
        border:ClearAllPoints()
        border:SetPoint("BOTTOMLEFT", place, "BOTTOMLEFT", 2, 1)
        border:SetPoint("BOTTOMRIGHT", place, "BOTTOMRIGHT", -2, 1)
        border:SetHeight(3)
        ns.TexCoord(border, 0.3, 0.7, 0.95, 0.98)
    end
end

-- `square`: the symbol, when the button is wider than it (a reward with its name beside the symbol).
function Skin.ItemSlot(button, square)
    if not Skin.Once(button) then return end
    local place = square or button
    Skin.SlotArt(button, place)
    -- With `square` the button has a box of its own; the slot lies above it.
    local plate = Theme:Plate(button, { anchor = place, base = square and 4, fill = C.pitch, ring = C.hairStrong,
        inset = -1, keepRing = true })
    Skin.slotPlates[button] = plate
    return plate
end

-- Dropdown: text holder as a well, arrow in smoke, text in soft ink (alpha and vertex colour survive atlas changes).
-- `bare`: no hook on the text; the caller inks it on its own paint.
function Skin.Dropdown(dd, bare)
    if not Skin.Once(dd) then return end
    if isWidget(dd.Background) then dd.Background:SetAlpha(0) end
    Theme:Plate(dd, { radius = Theme.radius.control, fill = C.well, ring = C.hairStrong, keepRing = true, control = true })
    -- Blizzard's common dropdown knows its arrow by this method; other addons' arrows keep their picture.
    if isWidget(dd.Arrow) and type(dd.GetArrowAtlas) == "function" and Skin.Arrow(dd, "down", 12, -13) then
        Skin.Hide(dd.Arrow)
    else
        Skin.Tint(dd.Arrow, C.dim, true)
    end
    if not bare and isWidget(dd.Text) then
        Skin.Font(dd.Text, "label", C.inkSoft)
        -- WowStyle2 sets the text gold on every state; it is put back to soft ink.
        local busy = false
        hooksecurefunc(dd.Text, "SetTextColor", function(self, r, g, b)
            if busy then return end
            busy = true
            local enabled = type(dd.IsEnabled) ~= "function" or dd:IsEnabled()
            local c = enabled and C.inkSoft or C.dim
            self:SetTextColor(c[1], c[2], c[3])
            busy = false
        end)
    end
end

-- Check button: the box a well with a hairline, the check gold, the label in text ink.
function Skin.CheckButton(cb)
    if not Skin.Once(cb) then return end
    local normal, pushed = cb:GetNormalTexture(), cb:GetPushedTexture()
    if isWidget(normal) then normal:SetAlpha(0) end
    if isWidget(pushed) then pushed:SetAlpha(0) end
    local box = CreateFrame("Frame", nil, cb)
    box:SetPoint("TOPLEFT", 5, -5)
    box:SetPoint("BOTTOMRIGHT", -5, 5)
    box:SetFrameLevel(math.max(0, cb:GetFrameLevel() - 1))
    Theme:Plate(box, { radius = Theme.radius.control, fill = C.wellDeep, ring = C.hairStrong,
        keepRing = Theme:Poster() })  -- on the darker window of "Plakat" the box needs its edge
    local checked = cb:GetCheckedTexture()
    if isWidget(checked) then Skin.Tint(checked, C.gold, true) end
    local hl = cb:GetHighlightTexture()
    if isWidget(hl) then
        Skin.Tint(hl, C.lite, true)
        hl:SetAlpha(0.25)
    end
    local text = isWidget(cb.Text) and cb.Text or (type(cb:GetName()) == "string" and _G[cb:GetName() .. "Text"])
    if isWidget(text) then Skin.Font(text, "label", C.text) end
end

-- Addon windows built on first open: no poll; after clicks, key bindings and slash commands the global is looked up once it exists.
local awaiting = {}
local sendHooked = false
local function lookAll()
    for i = #awaiting, 1, -1 do
        local w = awaiting[i]
        local f = _G[w.name]
        if isWidget(f) then
            table.remove(awaiting, i)
            ns.Debug.Guard("Skin:" .. w.name, w.fn, f)
        end
    end
    if #awaiting == 0 then ns.Events:UnregisterAll(awaiting) end
end
-- One look per frame however many clicks and key changes arrive.
local lookPending = false
local function lookOnce() lookPending = false lookAll() end
local function later()
    if lookPending then return end
    lookPending = true
    C_Timer.After(0, lookOnce)
end

function Skin.Await(name, fn)
    if isWidget(_G[name]) then return ns.Debug.Guard("Skin:" .. name, fn, _G[name]) end
    if #awaiting == 0 then
        for _, e in ipairs({ "GLOBAL_MOUSE_UP", "MODIFIER_STATE_CHANGED" }) do ns.Events:Register(e, awaiting, later) end
    end
    awaiting[#awaiting + 1] = { name = name, fn = fn }
    -- Slash commands: the edit box hides after sending; HookScript on that leaves it untainted.
    if not sendHooked then
        sendHooked = true
        for i = 1, NUM_CHAT_WINDOWS or 10 do
            local box = _G["ChatFrame" .. i .. "EditBox"]
            if isWidget(box) and type(box.HookScript) == "function" then
                box:HookScript("OnHide", function() if #awaiting > 0 then later() end end)
            end
        end
        -- Windows some addons build at login.
        ns.Events:Register("PLAYER_ENTERING_WORLD", lookAll, function() C_Timer.After(1, lookAll) end)
    end
end
