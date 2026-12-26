local ns = BoroUI_NS
local L = ns.L

-- The picture of the unit frame in the head of the page "Spieler, Ziel, Fokus": drawn by the same
-- functions as the designer's stage (DesignerStage.lua), with sample values. Clear buttons over
-- its parts lead to the sections. Plain frames only, nothing protected: harmless in combat.
local V = {}
ns.UnitPreview = V
local Theme = ns.Theme
local C = Theme.color
V.H = 144
local TOP, BOTTOM, SIDE, GAP = 26, 10, 120, 44  -- free strips (sentence, button) and room between two frames
local PALE = 0.35

-- The parts that can be clicked: key, section, name. Later ones lie on top.
local PARTS = { { "health", "Leben" }, { "power", "Kraft" }, { "portrait", "Porträt" }, { "cast", "Zauberleiste" },
    { "auras", "Auren" }, { "debuffs", "Auren" }, { "buffs", "Auren" }, { "private", "Auren" },
    { "name", "Texte", "Name" }, { "text", "Texte", "Lebenstext" }, { "level", "Texte", "Stufe" } }

-- Why this frame does not show in the game, or nil.
local function offReason(key)
    if not ns.ModulesPage.FeatureOn("OwnFrames") then
        return "BoroUIs Einheitenfenster sind aus. Der Schalter steht oben neben dem Titel."
    end
    if (key == "pet" or key == "boss") and ns.Config:Get("ownframes")[key] == false then
        return "Dieses Fenster ist ausgeschaltet."
    end
end

-- One drawn frame with its buttons.
local function figure(v, page)
    local fig = { frames = {}, spots = {}, parts = {} }
    fig.holder = CreateFrame("Frame", nil, v)
    fig.holder:SetPoint("CENTER")
    fig.holder:SetSize(1, 1)  -- without a size nothing on it can be measured
    for i, p in ipairs(PARTS) do
        local b = CreateFrame("Button", nil, fig.holder)
        b:SetFrameLevel(fig.holder:GetFrameLevel() + 40 + i)  -- the frame's highest part lies 30 levels up
        b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0, ring = C.ctlEdge,
            keepRing = true, inset = -2 })
        ns.DesignKit.PaintGlass(b, false, false)
        b:SetScript("OnClick", function() page.ShowSection(p[2]) end)
        b:SetScript("OnEnter", function(self)
            self.over = true
            ns.DesignKit.PaintGlass(self, false, true)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L(p[3] or p[2]))
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self)
            self.over = false
            ns.DesignKit.PaintGlass(self, false, false)
            GameTooltip:Hide()
        end)
        fig.parts[p[1]] = b
    end
    return fig
end

-- Lays the frame out and finds the room it takes (fig.left ... fig.bottom, in its units).
local function measure(fig, key)
    local OF, CL, D = ns.OwnFramesModule, ns.CastLayout, ns.OwnFramesModule.Designer
    local g = OF.Geometry(key)
    fig.g, fig.castAt = g, nil
    D.Stage.Layout(fig.holder)
    local left, top, right, bottom, cx, cy, cw, ch = D.Bounds(g)
    local ax, ay, aw, size = D.Stage.BlizzardAuras(key, g)
    fig.aurasAt = ax and { ax, ay, aw, size } or nil
    if ax then right, bottom = math.max(right, ax + aw), math.min(bottom, ay - size) end
    if cx and CL.Place(key).side == "veil" then
        -- "Lichtkante" runs over the whole health bar: its button takes only the lower third.
        cx, cy, cw, ch = g.barX, g.barY - g.health * 2 / 3, g.barW, g.health / 3
    elseif not cx and key ~= "tot" and ns.Config:IsModuleEnabled("CastBar") and ns.CastBarModule.IsOn(key) then
        -- A bar with a place of its own: shown under the frame.
        cx, cy, cw, ch = 0, bottom - 8, CL.Width(key), CL.Clamp(CL.Layout(key).height, 4, 60, 14)
        fig.castAt = { cx, cy, cw, ch }
        right, bottom = math.max(right, cw), cy - ch
    end
    fig.cast = cx and { cx, cy, cw, ch } or nil
    fig.left, fig.top, fig.right, fig.bottom = left, top, right, bottom
end

-- Paints it in its size and puts the buttons over the parts.
local function paint(fig, scale)
    local OF, D = ns.OwnFramesModule, ns.OwnFramesModule.Designer
    local g, G = fig.g, D.Get
    fig.scale = scale
    fig.holder:SetSize(g.w * scale, g.h * scale)
    D.Stage.Draw(g, scale)
    local function place(name, at)
        local b = fig.parts[name]
        b:SetShown(at ~= nil)
        if not at then return end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", at[1] * scale, at[2] * scale)
        b:SetSize(math.max(1, at[3] * scale), math.max(1, at[4] * scale))
    end
    place("health", { g.barX, g.barY, g.barW, g.health })
    place("power", g.power > 0 and { g.powerX, g.powerY, g.powerW, g.power } or nil)
    place("portrait", g.portrait > 0 and { g.portraitX, g.portraitY, g.portraitSize, g.portraitSize } or nil)
    place("cast", fig.cast)
    place("auras", fig.aurasAt)
    for _, key in ipairs({ "debuffs", "buffs", "private" }) do
        local at
        if G.present(key) and G.shown(key) then
            local x, y = G.place(key)
            local w, _, h = OF.AuraBlock(G.entry(key), key)
            at = { x, y, w, h }
        end
        place(key, at)
    end
    place("name", D.Stage.Spot("name"))
    place("text", D.Stage.Spot("health"))
    place("level", D.Stage.Spot("level"))
end

-- key(): the picked window; page: the sheet's frame.
function V.Build(head, page, key)
    local OF = ns.OwnFramesModule
    local Stage = OF.Designer.Stage
    local v = CreateFrame("Frame", nil, head)
    Theme:Plate(v, { radius = Theme.radius.popover, fill = C.wellDeep, ring = C.hair })
    v.figures = { figure(v, page), figure(v, page) }
    v.parts = v.figures[1].parts
    v.caption = Theme:Text(v, nil, C.dimmer, "hint")
    v.caption:SetPoint("TOPLEFT", 12, -8)
    v.small = Theme:Text(v, nil, C.dimmer, "hint")
    v.small:SetPoint("BOTTOMLEFT", 12, 12)
    v.designer = ns.UI.Button(v, "Designer …", 100, function() ns.OwnFramesPage.OpenDesigner(key()) end)
    v.designer:SetPoint("BOTTOMRIGHT", -10, 10)

    local drawn  -- the pick and the width drawn last
    local function pick() return page.area .. v:GetWidth() end
    local function drawNow()
        if not (v.wide and v:IsVisible()) then return end
        drawn = pick()
        -- "Für alle": the player and the target side by side.
        local keys = page.area == "general" and { "player", "target" } or { key() }
        local unit = (UIParent:GetEffectiveScale() or 1) / (v:GetEffectiveScale() or 1)
        local w, h, reason = (#keys - 1) * GAP, 0, nil
        for i, fig in ipairs(v.figures) do
            local k = keys[i]
            fig.key = k
            fig.holder:SetShown(k ~= nil)
            if k then
                fig.name = L(ns.OwnFramesPage.NAMES[k])
                Stage.Borrow(k, fig, measure, fig, k)
                -- As large as in the game, whatever the scale of the settings window.
                fig.full = OF.ScaleOf(OF.FrameConfig(k)) * unit
                w = w + (fig.right - fig.left) * fig.full
                h = math.max(h, (fig.top - fig.bottom) * fig.full)
                local off = offReason(k)
                fig.holder:SetAlpha(off and PALE or 1)
                reason = reason or off
            end
        end
        local roomW, roomH = v.wide - SIDE * 2, V.H - TOP - BOTTOM
        local fit = math.min(1, roomW / w, roomH / h)
        local x = (v.wide - w * fit) / 2
        for i, k in ipairs(keys) do
            local fig = v.figures[i]
            local s = fig.full * fit
            local y = TOP + (roomH - (fig.top - fig.bottom) * s) / 2
            fig.holder:ClearAllPoints()
            fig.holder:SetPoint("TOPLEFT", x - fig.left * s, -y - fig.top * s)
            Stage.Borrow(k, fig, paint, fig, s)
            x = x + (fig.right - fig.left) * s + GAP * fit
        end
        v.small:SetText(fit < 0.995 and L("Verkleinert: %d\194\160%%"):format(math.floor(fit * 100 + 0.5)) or "")
        v.caption:SetText(L(reason or "Ein Klick auf einen Teil führt zu seinen Einstellungen"))
        Theme:SetRole(v.caption, "hint", reason and C.text or C.dimmer)
    end
    local function draw() ns.Debug.Guard("UnitPreview", drawNow) end
    -- However many values change at once: one drawing, in the next frame.
    local queue = ns.DesignKit.Batch(draw).Queue

    -- Another window or width shows at once, a changed value with the next frame.
    function v:Paint()
        if not self.wide then return end
        if drawn == pick() then queue() else draw() end
    end
    function v:Fit(w)
        self.wide = w
        self:SetSize(w, V.H)
        self:Paint()
        return V.H
    end
    v:SetScript("OnShow", v.Paint)
    -- Also what the designer, undo or a profile change.
    hooksecurefunc(OF, "ApplyChanged", queue)
    return v
end
