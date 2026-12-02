local _, ns = ...
local L = ns.L

-- A small sample of BoroUI's look for the page "Aussehen" (redesign 02.12.2026): a card with a title,
-- a line of text, a number, the hot button and a toggle, drawn with the values chosen on the page
-- (faces, size, outline, accent, opacity, corners, rings). The look itself is applied once at login
-- (Media/Look.lua changes Theme's tokens in place), so the real interface follows after /reload;
-- the sample shows it now. Plates cannot change their corners later, so each corner style is a
-- variant of its own, built once; Refresh shows the chosen one and recolours it.
local LP = {}
ns.LookPreview = LP
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius

local BTN_W, CHIP_W = 104, 52
LP.CORNERS = { "round", "soft", "square" }

-- A variant: the same pieces, plated as if the look had these corners (Theme:Plate reads
-- Theme.look while it builds).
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

-- A plate's fill without the global opacity of the look in use (the sample sets its own).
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
    -- Texts lie above every variant (the variants share their places).
    local top = CreateFrame("Frame", nil, pv)
    top:SetAllPoints(pv)
    top:SetFrameLevel(pv:GetFrameLevel() + 5)
    local base = pv.variants.round
    pv.title = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pv.title:SetPoint("TOPLEFT", 16, -14)
    pv.title:SetText("BOROUI")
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

    -- Refresh from the look's settings (o: the section "look", or a table like it in tests).
    function pv:Refresh(o)
        o = o or ns.Config:Get("look")
        local Look = ns.Look
        local rp = Look.AccentRamp(o.accent)
        local corners = self.variants[o.corners] and o.corners or "round"
        local alpha = math.max(0.4, math.min(1, tonumber(o.alpha) or 1))
        local rings = o.rings ~= false
        self.shown = corners
        for k, v in pairs(self.variants) do
            v:SetShown(k == corners)
            for _, p in ipairs(v.plates) do p.fill:SetAlpha(alpha) end
            for _, t in ipairs(v.card.ring or {}) do t:SetShown(rings) end
            fill(v.hot, { rp[1], rp[5] })
            if v.card.lit then v.card.lit:SetVertexColor(rp[2][1], rp[2][2], rp[2][3], 0.26) end
        end
        self.accent = rp
        -- Type: the chosen faces at the chosen size; the outline of the entry, or each role's own
        -- (BoroUI's design: numbers with a contour, text with the thin shadow).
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
        -- Dark ink on gold: no contour, no shadow (as Theme:SetRole).
        Look:SetFlags(self.button, bold, fs.sm * scale, "")
        Theme:ApplyShadow(self.button, 0)
        self.button:SetTextColor(C.inkOnGold[1], C.inkOnGold[2], C.inkOnGold[3], 1)
    end
    return pv
end
