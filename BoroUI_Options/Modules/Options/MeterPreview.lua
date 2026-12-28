local ns = BoroUI_NS

-- The picture in the head of the page "Damage Meter": a window of the row designer's make
-- (RowStage.lua) with invented fighters, dressed by the real skin. One window per pick, because the
-- skin gives window 2 and 3 their own head and frame. Nothing is read from the damage meter.
local V = {}
ns.MeterPreview = V
local ROWS = { few = 3, many = 5 }
local SCENES = { { "few", "Wenige Zeilen" }, { "many", "Viele Zeilen" } }

function V.Build(head, page)
    local DMS = ns.DamageMeterSkin
    local S = DMS.RowStage
    local function draw(v, scene)
        for _, win in pairs(v.windows) do win:Hide() end
        local win = v.windows[page.area]
        if not win then
            win = S.NewWindow(v.stage, "BoroUIMeterSample" .. page.area)
            win:SetPoint("TOPLEFT")
            v.windows[page.area] = win
        end
        -- The designer's state ("Knapp beieinander") stays its own.
        local state = S.state
        S.state = "full"
        local ok, err, w, h = pcall(S.Paint, win, "row", nil, nil, ROWS[scene])
        S.state = state
        if not ok then error(err, 0) end
        local Over, parts, own = ns.HeadPreview.Over, v.parts, win.rows[2]
        Over(parts.window, win)
        Over(parts.head, win.Header)
        Over(parts.title, win.DamageMeterTypeDropdown.TypeName)
        Over(parts.gear, win.SettingsDropdown, win.MinimizeButton)
        Over(parts.time, win.SessionTimer)
        Over(parts.row, win.rows[1].StatusBar)
        Over(parts.own, own)
        Over(parts.icon, win.rows[1].Icon:IsShown() and win.rows[1].Icon or nil)
        Over(parts.name, win.rows[3].StatusBar.Name)
        Over(parts.value, win.rows[3].StatusBar.Value)
        return w, h, nil, not ns.Config:IsModuleEnabled("DamageMeterSkin")
            and "Der Skin des Damage Meters ist aus. Der Schalter steht oben neben dem Titel." or nil
    end
    local v = ns.HeadPreview.New(head, page, draw, nil, SCENES)
    v.windows = {}
    v.Part("window", "Fenster")
    v.Part("head", "Kopf", nil, { "Hintergrund" })
    v.Part("row", "Zeilen", nil, { "Farbe", "Textur", "Füllung", "Farbkante" })
    v.Part("own", "Zeilen", "Eigene Zeile", { "Eigene Zeile" })
    v.Part("icon", "Zeilen", "Symbole", { "Symbole" })
    v.Part("name", "Texte", "Name", { "Farbe der Namen", "Schriftgröße der Zeilen" })
    v.Part("value", "Texte", "Zahl", { "Farbe der Zahlen", "Schriftgröße der Zeilen" })
    v.Part("title", "Texte", "Titel", { "Schriftgröße des Titels" })
    v.Part("gear", "Kopf", "Knöpfe im Kopf", { "Knöpfe im Kopf" })
    v.Part("time", "Kopf", "Kampfzeit", { "Kampfzeit zeigen" })
    return v
end
