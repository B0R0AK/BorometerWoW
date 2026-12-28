local ns = BoroUI_NS
local L = ns.L

-- The picture of the unit frame in the head of the page "Spieler, Ziel, Fokus": drawn by the same
-- functions as the designer's stage (DesignerStage.lua), with sample values. Clear buttons over
-- its parts lead to the sections. Plain frames only, nothing protected: harmless in combat.
local V = {}
ns.UnitPreview = V
local Theme = ns.Theme
local C = Theme.color
local HP = ns.HeadPreview
V.H = HP.H
local TOP, BOTTOM, SIDE, GAP = HP.TOP, HP.BOTTOM, HP.SIDE, 44  -- GAP: room between two frames
-- Names of the states of the stage; "sample" is the frame at rest.
local SCENES = { { "sample", "Ruhe" }, { "fight", "Kampf" }, { "low", "Wenig Leben" }, { "dead", "Tot" }, { "offline", "Offline" } }

-- The parts that can be clicked: key, section, name, rows. Later ones lie on top.
local PARTS = { { "health", "Leben" }, { "power", "Kraft" }, { "portrait", "Porträt" }, { "cast", "Zauberleiste" },
    { "auras", "Auren" }, { "debuffs", "Auren" }, { "buffs", "Auren" }, { "private", "Auren" },
    { "name", "Texte", "Name", { "Name", "Namensfarbe" } },
    { "text", "Texte", "Lebenstext", { "Lebenstext", "Zustand statt Leben" } }, { "level", "Texte", "Stufe", { "Stufe" } } }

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
        HP.Link(v, page, b, p[2], p[3], p[4])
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
    -- "Für alle": the player and the target side by side.
    local function keys() return page.area == "general" and { "player", "target" } or { key() } end
    local v = HP.Frame(head, page, V.H, SCENES, function(v)
        local list, scene = keys(), HP.Scene(v)
        local unit = (UIParent:GetEffectiveScale() or 1) / (v:GetEffectiveScale() or 1)
        local w, h, reason = (#list - 1) * GAP, 0, nil
        for i, fig in ipairs(v.figures) do
            local k = list[i]
            fig.key = k
            fig.holder:SetShown(k ~= nil)
            if k then
                fig.name = L(ns.OwnFramesPage.NAMES[k])
                fig.state = (scene ~= "offline" or Stage.CanBeOffline(k)) and scene or "sample"
                Stage.Borrow(k, fig, measure, fig, k)
                -- As large as in the game, whatever the scale of the settings window.
                fig.full = OF.ScaleOf(OF.FrameConfig(k)) * unit
                w = w + (fig.right - fig.left) * fig.full
                h = math.max(h, (fig.top - fig.bottom) * fig.full)
                local off = offReason(k)
                fig.holder:SetAlpha(off and HP.PALE or 1)
                reason = reason or off
            end
        end
        local roomW, roomH = v.wide - SIDE * 2, V.H - TOP - BOTTOM
        local fit = math.min(1, roomW / w, roomH / h)
        local x = (v.wide - w * fit) / 2
        for i, k in ipairs(list) do
            local fig = v.figures[i]
            local s = fig.full * fit
            local y = TOP + (roomH - (fig.top - fig.bottom) * s) / 2
            fig.holder:ClearAllPoints()
            fig.holder:SetPoint("TOPLEFT", x - fig.left * s, -y - fig.top * s)
            Stage.Borrow(k, fig, paint, fig, s)
            x = x + (fig.right - fig.left) * s + GAP * fit
        end
        return fit, reason
    end)
    function v.offers(scene)
        if scene ~= "offline" then return true end
        for _, k in ipairs(keys()) do if Stage.CanBeOffline(k) then return true end end
        return false
    end
    v.figures = { figure(v, page), figure(v, page) }
    v.parts = v.figures[1].parts
    v.designer = ns.UI.Button(v, "Designer …", 100, function() ns.OwnFramesPage.OpenDesigner(key()) end)
    v.designer:SetPoint("RIGHT", v.before, "LEFT", -6, 0)
    -- Also what the designer, undo or a profile change.
    hooksecurefunc(OF, "ApplyChanged", v.Queue)
    return v
end
