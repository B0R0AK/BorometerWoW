local ns = BoroUI_NS
local L = ns.L

-- Sample of BoroUI's look for the page "Aussehen". Plates cannot change corners later: one
-- variant per corner style, built once.
local LP = {}
ns.LookPreview = LP
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius

local BTN_W, CHIP_W = 104, 52
LP.CORNERS = { "round", "soft", "square" }

-- Bronze for the card and the active chip: Theme's own, copied before the look changes them.
local function copy(g) return { { g[1][1], g[1][2], g[1][3] }, { g[2][1], g[2][2], g[2][3] } } end
LP.BASE = { lift2 = copy(Theme.grad.lift2), surfOn = copy(Theme.grad.surfOn) }

-- A variant, plated as if the look had these corners.
local function variant(holder, corners)
    local saved = Theme.look
    Theme.look = { alpha = 1, corners = corners, rings = true }
    local v = CreateFrame("Frame", nil, holder)
    v:SetAllPoints(holder)
    v.plates = {}
    local function plate(owner, o)
        local p = Theme:Plate(owner, o)
        v.plates[#v.plates + 1] = p
        return p
    end
    v.card = plate(v, { radius = R.popover, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true, lit = true })
    v.btn = CreateFrame("Frame", nil, v)
    v.btn:SetSize(BTN_W, 24)
    v.btn:SetPoint("BOTTOMLEFT", 16, 14)
    v.hot = plate(v.btn, { radius = R.control, grad = Theme.grad.hot, ring = C.ctlEdge, keepRing = true })
    v.well = CreateFrame("Frame", nil, v)
    v.well:SetSize(CHIP_W * 2 + 6, 26)
    v.well:SetPoint("LEFT", v.btn, "RIGHT", 12, 0)
    plate(v.well, { radius = R.nest, fill = C.well, ring = C.hair, keepRing = true })
    v.chip = CreateFrame("Frame", nil, v.well)
    v.chip:SetSize(CHIP_W, 22)
    v.chip:SetPoint("LEFT", 2, 0)
    v.on = plate(v.chip, { radius = R.nest, grad = Theme.grad.surfOn, ring = C.ctlEdge, keepRing = true })
    v.key = corners
    Theme.look = saved
    return v
end

-- A plate's fill without the look's global opacity.
local function fill(p, grad)
    local saved = Theme.look
    Theme.look = nil
    p:SetFill(grad)
    Theme.look = saved
end

function LP.Build(parent, width, height)
    local pv = CreateFrame("Frame", nil, parent)
    pv:SetSize(width, height)
    pv.variants = {}
    for _, k in ipairs(LP.CORNERS) do pv.variants[k] = variant(pv, k) end
    -- Texts lie above every variant.
    local top = CreateFrame("Frame", nil, pv)
    top:SetAllPoints(pv)
    top:SetFrameLevel(pv:GetFrameLevel() + 5)
    local base = pv.variants.round
    pv.title = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pv.title:SetPoint("TOPLEFT", 16, -14)
    pv.title:SetText("BoroUI")
    -- The banner of the window style "Plakat", one per corner style.
    for k, v in pairs(pv.variants) do
        local saved = Theme.look
        Theme.look = { alpha = 1, corners = k, rings = true, poster = true }
        v.banner = CreateFrame("Frame", nil, v)
        v.banner:SetAllPoints(v)
        v.head = Theme:Band(v.banner, v, 40)
        v.head:Follow(pv.title)
        Theme.look = saved
    end
    pv.text = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pv.text:SetPoint("TOPLEFT", 16, -46)
    pv.text:SetPoint("RIGHT", pv, "RIGHT", -16, 0)
    pv.text:SetJustifyH("LEFT")
    pv.text:SetWordWrap(false)
    pv.text:SetText(L("Schaden, Heilung und Questziele"))
    pv.number = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pv.number:SetPoint("TOPRIGHT", -16, -10)
    pv.number:SetText("466.8k")
    pv.button = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pv.button:SetPoint("CENTER", base.btn, "CENTER", 0, 0)
    pv.button:SetText(L("Knopf"))
    pv.on = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pv.on:SetPoint("CENTER", base.chip, "CENTER", 0, 0)
    pv.on:SetText(L("An"))
    pv.off = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pv.off:SetPoint("LEFT", base.chip, "RIGHT", 2, 0)
    pv.off:SetWidth(CHIP_W)
    pv.off:SetText(L("Aus"))

    -- Refresh from the look's settings.
    function pv:Refresh(o)
        o = o or ns.Config:Get("look")
        local Look = ns.Look
        local rp = Look.AccentRamp(o.accent)
        local corners = self.variants[o.corners] and o.corners or "round"
        local alpha = math.max(0.4, math.min(1, tonumber(o.alpha) or 1))
        local poster = o.windows == "poster"
        local rings = o.rings ~= false and not poster
        self.title:SetText(poster and "BOROUI" or "BoroUI")
        self.title:ClearAllPoints()
        if poster then self.title:SetPoint("LEFT", self, "TOPLEFT", 16, -20)
        else self.title:SetPoint("TOPLEFT", 16, -14) end
        self.shown = corners
        for k, v in pairs(self.variants) do
            v:SetShown(k == corners)
            v.banner:SetShown(poster)
            v.head.edge:SetVertexColor(rp[2][1], rp[2][2], rp[2][3], 1)
            for _, p in ipairs(v.plates) do p.fill:SetAlpha(alpha) end
            for _, t in ipairs(v.card.ring or {}) do t:SetShown(rings) end
            fill(v.hot, { rp[1], rp[5] })
            if v.card.lit then v.card.lit:SetVertexColor(rp[2][1], rp[2][2], rp[2][3], 0.26) end
        end
        -- The colour of the surfaces, before the reload.
        local sf = Look.Surface(o.surface)
        for _, v in pairs(self.variants) do
            fill(v.card, sf and sf.grad.lift2 or LP.BASE.lift2)
            fill(v.on, sf and sf.grad.surfOn or LP.BASE.surfOn)
        end
        self.surface = sf and o.surface or "bronze"
        self.accent = rp
        -- Type: faces, size, outline.
        local scale = math.max(0.8, math.min(1.4, tonumber(o.scale) or 1))
        local fs = Look.BASE.fs
        local display = Look.FaceFile(o.display, "display")
        local body = Look.FaceFile(o.body, "body")
        local bold = (o.body == nil or o.body == "borometer") and Look.BASE.bodyBold or body
        local spec = Look.OutlineSpec(o.outline)
        local function face(f, file, size, role, ink)
            local flags, shadow = Look.BASE.roleFlags[role] or "", 1
            if spec then flags, shadow = spec.flags, spec.shadow end
            Look:SetFlags(f, file, size * scale, flags)
            Theme:ApplyShadow(f, shadow, 0.9)
            f:SetTextColor(ink[1], ink[2], ink[3], 1)
            f.flags = flags  -- tests
        end
        face(self.title, display, fs.lg, "section", C.text)
        face(self.text, body, fs.sm, "label", C.inkSoft)
        face(self.number, display, fs.x2, "number", rp[2])
        face(self.on, bold, fs.sm, "labelBold", rp[1])
        face(self.off, body, fs.sm, "label", C.dim)
        -- Dark ink on gold: no contour, no shadow.
        Look:SetFlags(self.button, bold, fs.sm * scale, "")
        Theme:ApplyShadow(self.button, 0)
        self.button:SetTextColor(C.inkOnGold[1], C.inkOnGold[2], C.inkOnGold[3], 1)
    end
    return pv
end
