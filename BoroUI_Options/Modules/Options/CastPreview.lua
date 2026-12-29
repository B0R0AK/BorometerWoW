local ns = BoroUI_NS
local L = ns.L

-- The picture in the head of the page "Zauberleisten": the picked bar, drawn by the functions of the
-- real one (CastLayout.lua, CastBar.lua) with an invented spell. "Für alle": one bar per colour.
local V = {}
ns.CastPreview = V
local GAP, WIDE = 14, 190
local SCENES = { { "cast", "Zauber" }, { "channel", "Kanalisieren" }, { "failed", "Unterbrochen" }, { "locked", "Nicht unterbrechbar" } }

local function bar(v)
    local c = CreateFrame("Frame", nil, v.stage)
    ns.CastLayout.BuildParts(c)
    return c
end

-- One bar in a state of CL.STATES; h: the height of the health bar for the place "Im Fenster".
local function paint(c, key, state, name, w, veil)
    local CL = ns.CastLayout
    local lay = CL.Layout(key)
    if veil then
        c:SetHeight(veil)
        CL.ApplyVeil(c, lay, w, veil, nil, nil, CL.Mirror(key))
    else CL.Apply(c, lay, w, key == "player", CL.Mirror(key)) end
    c:SetWidth(w)
    c.icon:SetTexture("Interface\\Icons\\Spell_Frost_FrostBolt02")
    c.name:SetText(L(name))
    c.time:SetText("1.4")
    c.bar:SetMinMaxValues(0, 1)
    c.bar:SetValue(state == "done" and 1 or 0.6)
    local col = CL.Color(state)
    c.bar:GetStatusBarTexture():SetVertexColor(col[1], col[2], col[3], veil and CL.VEIL_ALPHA or 1)
    c.spark:SetShown(c.spark.on)
    c.shield:SetAlpha(state == "locked" and c.shield.on and 1 or 0)
    local ticks = state == "channel" and key == "player" and CL.Config().ticks ~= false
    ns.CastBarModule.DrawTicks(c, ticks and 3 or 0)
    c.flash:Hide()
    c:Show()
end

-- key(): the picked bar, also under "Für alle".
function V.Build(head, page, key)
    local CL = ns.CastLayout
    local function draw(v, scene)
        for _, c in ipairs(v.bars) do c:Hide() end
        for _, b in pairs(v.parts) do b:Hide() end
        local function put(i, x, y)
            local c = v.bars[i]
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", v.stage, "TOPLEFT", x, -y)
            return c
        end
        if page.area == "general" then
            -- Two columns, one bar per state.
            local h = CL.Height(CL.Layout("player"))
            for i, st in ipairs(CL.STATES) do
                local c = put(i, (i - 1) % 2 * (WIDE + GAP), math.floor((i - 1) / 2) * (h + GAP))
                paint(c, "player", st[1], st[2], WIDE)
                ns.HeadPreview.Over(v.parts[st[1]], c)
            end
            return WIDE * 2 + GAP, h * 3 + GAP * 2
        end
        local k = key()
        local place, w = CL.PlaceChoice(k), CL.Width(k)
        local veil
        local h = CL.Height(CL.Layout(k))
        if place == "veil" then
            local g = ns.OwnFramesModule.Geometry(k)
            w, veil, h = g.barW, g.health, g.health
        end
        local c = put(1, 0, 0)
        paint(c, k, scene, "Zaubername", w, veil)
        if scene == "failed" then
            c.spark:Hide()
            ns.CastBarModule.PaintEnd(c, scene, L("Unterbrochen"))
        end
        ns.HeadPreview.Over(v.parts.bar, c)
        -- The player's ticks show on a channelled spell only: beside a plain cast as a second bar.
        if k == "player" and scene == "channel" then ns.HeadPreview.Over(v.parts.ticks, c)
        elseif k == "player" and scene == "cast" then
            local t = put(2, 0, h + GAP)
            paint(t, k, "channel", "Kanalisiert", w, veil)
            ns.HeadPreview.Over(v.parts.ticks, t)
            h = h * 2 + GAP
        end
        local reason = not ns.ModulesPage.FeatureOn("CastBar") and "BoroUIs Zauberleisten sind aus. Der Schalter steht oben neben dem Titel."
            or not CL.Config()[k] and "Diese Zauberleiste ist ausgeschaltet." or nil
        -- A bar at its window has the window's scale.
        local OF = ns.OwnFramesModule
        return w, h, place ~= "free" and OF.ScaleOf(OF.FrameConfig(k)) or nil, reason
    end
    local v = ns.HeadPreview.New(head, page, draw, nil, SCENES)
    function v.offers() return page.area ~= "general" end  -- "Für alle" shows every state at once
    v.bars = {}
    for i = 1, #CL.STATES do v.bars[i] = bar(v) end
    v.Part("bar", "Größe und Platz", "Zauberleiste", { "Breite", "Höhe", "Platz", "Zauberleiste zeigen" })
    v.Part("ticks", "Ticks", "Ticks bei kanalisierten Zaubern")
    for _, st in ipairs(CL.STATES) do v.Part(st[1], "Farben", st[2], { st[2] }) end
    return v
end
