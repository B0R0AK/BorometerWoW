local ns = BoroUI_NS
local L = ns.L

-- The drawing of a unit frame in the head of the page "Spieler, Ziel, Fokus". Each part leads to
-- its section. Rough on purpose: design, sizes and what is switched on; the game itself has the
-- true preview ("Im Spiel zeigen").
local V = {}
ns.UnitPreview = V
local Theme = ns.Theme
local C = Theme.color
V.H = 126

-- key(): the window drawn; page: the sheet's frame.
function V.Build(head, page, key)
    local OF = ns.OwnFramesModule
    local v = CreateFrame("Frame", nil, head)
    Theme:Plate(v, { radius = Theme.radius.popover, fill = C.wellDeep, ring = C.hair })
    v.parts = {}
    local function part(name, section, color, alpha)
        local b = CreateFrame("Button", nil, v)
        b.plate = Theme:Plate(b, { radius = Theme.radius.control, round = name == "portrait" or nil, fill = color,
            alpha = alpha, ring = C.hairStrong, keepRing = true })
        b.section, b.name = section, name
        b:SetScript("OnClick", function() page.ShowSection(section) end)
        b:SetScript("OnEnter", function(self)
            self.hover = true
            v:Paint()
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L(section))
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self)
            self.hover = false
            v:Paint()
            GameTooltip:Hide()
        end)
        v.parts[name] = b
        return b
    end
    local cast = part("cast", "Zauberleiste", C.info, 0.6)
    local health = part("health", "Leben", C.pos, 0.55)
    local power = part("power", "Kraft", C.power, 0.8)
    local portrait = part("portrait", "Porträt", C.raise, 1)
    local auras = part("auras", "Auren", C.pitch, 0.4)
    local texts = part("texts", "Texte", C.pitch, 0.45)
    texts:SetFrameLevel(health:GetFrameLevel() + 2)
    texts.fs = Theme:Text(texts, Theme.fs.micro, C.text, "labelBold")
    texts.fs:SetPoint("CENTER")
    for i = 1, 4 do
        local t = auras:CreateTexture(nil, "ARTWORK")
        t:SetTexture(Theme.bar)
        t:SetVertexColor(C.dimmer[1], C.dimmer[2], C.dimmer[3], 0.5)
        t:SetSize(12, 12)
        t:SetPoint("LEFT", 3 + (i - 1) * 15, 0)
    end
    local cap = Theme:Text(v, nil, C.dimmer, "hint")
    cap:SetPoint("TOPLEFT", 12, -8)
    cap:SetText(L("Ein Klick auf einen Teil führt zu seinen Einstellungen"))
    v.designer = ns.UI.Button(v, "Designer …", 100, function() ns.OwnFramesPage.OpenDesigner(key()) end)
    v.designer:SetPoint("BOTTOMRIGHT", -10, 10)

    local drawn
    local function place(b, x, y, w, h)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", x, y)
        b:SetSize(w, h)
    end
    local function draw(k)
        local o, design = OF.FrameConfig(k), OF.DesignName()
        local CL = ns.CastLayout
        local castOn = CL and CL.Config()[k] and true or false
        local w = math.max(110, math.min(250, (o.width or 200) * 0.9))
        local hh = math.max(14, math.min(32, (o.health or 24) * 0.8))
        local ph = (o.power or 0) > 0 and math.max(5, math.min(14, o.power * 0.8)) or 0
        local id = table.concat({ k, design, tostring(castOn), w, hh, ph }, "|")
        if id == drawn then return end
        drawn = id
        -- The portrait stands left, at enemies right.
        local face = design ~= "flat" and hh + ph + 8 or 0
        local right = k == "target" or k == "focus" or k == "tot" or k == "boss"
        local x = 40 + (right and 0 or face)
        local y = -52
        portrait:SetShown(face > 0)
        place(portrait, right and x + w or 40, y + 4, math.max(face, 1), math.max(face, 1))
        place(health, x, y, w, hh)
        place(texts, x + 6, y - (hh - 13) / 2, w - 12, 13)
        texts.fs:SetText(L(ns.OwnFramesPage.NAMES[k]) .. "   100 %")
        power:SetShown(ph > 0)
        place(power, x, y - hh - 1, w, math.max(ph, 1))
        cast:SetShown(k ~= "tot")
        cast:SetAlpha(castOn and 1 or 0.35)
        place(cast, x, -30, w, 11)
        auras:SetShown(right and k ~= "tot")
        place(auras, x, y - hh - ph - 6, 63, 16)
    end
    -- The part whose section is on top has a gold edge.
    function v:Paint()
        draw(key())
        local here = page.here and page.here.key
        for _, b in pairs(v.parts) do
            local on = b.section == here
            b.plate:SetRing(on and C.gold or b.hover and C.ctlEdgeHi or C.hairStrong)
        end
    end
    function v:Fit(w)
        self:SetSize(w, V.H)
        self:Paint()
        return V.H
    end
    return v
end
