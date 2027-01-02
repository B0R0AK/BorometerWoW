local ns = BoroUI_NS
local L = ns.L

-- The picture in the head of the page "Aktionsleisten": the start of the picked bar with buttons of
-- BoroUI's own, styled by the same code as Blizzard's buttons (ActionButton.lua, ActionText.lua,
-- ActionState.lua). Plain buttons, not protected: harmless in combat.
local PV = {}
ns.ActionBarsPreview = PV
local Theme = ns.Theme

local SIZE = 45      -- the client's size of a button; the bar's size is a scale, as in the game
local COLS, ROWS = 12, 3
local PLATE = 5      -- how far the ground reaches around the buttons (Visibility.lua)
local ICON = "Interface\\Icons\\"
-- What the first buttons show; the others are filled and at rest.
local SAMPLES = {
    { icon = "Spell_Nature_HealingTouch", key = { "c-1", "C1" }, count = "3", name = "Makro" },
    { icon = "Ability_Warrior_OffensiveStance", key = { "s-2", "S2" }, checked = true },
    { key = { "3", "3" } },
    { icon = "Spell_Frost_FrostBolt02", key = { "4", "4" }, far = true },
    { icon = "Spell_Fire_Fireball02", key = { "5", "5" }, proc = true },
    { icon = "Ability_Warrior_Charge", key = { "s-6", "S6" }, wait = "8" },
}
local REST = { icon = "Spell_Nature_HealingTouch", key = { "", "" } }
-- "mixed": every state once, as the samples say. In the others the filled buttons share one state.
local SCENES = { { "mixed", "Gemischt" }, { "rest", "Ruhe" }, { "wait", "Abklingzeit" }, { "proc", "Proc" }, { "far", "Außer Reichweite" } }

local function sample(v, i)
    local spec = SAMPLES[i] or REST
    local b = CreateFrame("CheckButton", nil, v.stage)
    b:SetSize(SIZE, SIZE)
    b:EnableMouse(false)
    b.icon = b:CreateTexture(nil, "BACKGROUND")
    b.icon:SetAllPoints(b)
    if spec.icon then b.icon:SetTexture(ICON .. spec.icon) else b.icon:Hide() end
    -- With a font object from the start: SetText without a font is an error.
    for _, key in ipairs({ "HotKey", "Count", "Name", "Wait" }) do
        b[key] = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    end
    b.Count:SetText(spec.count or "")
    b.Name:SetText(spec.name and L(spec.name) or "")
    -- The cooldown numbers belong to the cooldown in the game; here a plain text takes their look.
    local cd = CreateFrame("Frame", nil, b)
    cd:SetAllPoints(b)
    function cd:GetCountdownFontString() return b.Wait end
    -- The swipe stands still: its dark half.
    b.swipe = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.swipe:SetVertexColor(0, 0, 0, 0.6)
    b.swipe:SetPoint("TOPRIGHT", b.icon, "TOPRIGHT")
    b.swipe:SetPoint("BOTTOMLEFT", b.icon, "BOTTOM")
    b.cooldown = cd
    b.spec, b.nr = spec, i
    return b
end

-- bar: the settings of the picked bar, nil under "Für alle".
local function dress(b, bar, scene)
    local o, spec = ns.Config:Get("actionbars"), b.spec
    local far, proc, wait = spec.far == true, spec.proc == true, spec.wait
    if scene ~= "mixed" then
        far = scene == "far" and spec.icon ~= nil
        proc = scene == "proc" and b.nr % 4 == 1
        wait = scene == "wait" and spec.icon and tostring(b.nr * 7 % 12 + 2) or nil
    end
    b:SetChecked(spec.checked == true and scene == "mixed")
    b.Wait:SetText(wait or "")
    b.swipe:SetShown(wait ~= nil)
    b.swipe:SetTexture(ns.ActionButtonSkin.Fill(b))
    b.swipe:SetTexCoord(0.5, 1, 0, 1)
    local ST = ns.ActionStateSkin
    ns.ActionButtonSkin.Style(b)
    ns.ActionTextSkin.Apply(b)
    b.HotKey:SetText(spec.key[o.shortKeys ~= false and 2 or 1])
    -- A bar can switch a text off for its own buttons.
    if bar and bar.hotkey == false then b.HotKey:SetAlpha(0) end
    if bar and bar.counts == false then b.Count:SetAlpha(0) end
    if bar and bar.macro == false then b.Name:SetAlpha(0) end
    local s = ST.Prepare(b)
    s.out, s.lit = false, false  -- at rest for ActionState.lua: the target in the game changes nothing here
    s.range:SetShown(far and o.rangeTint ~= false)
    local lit = proc and o.procGlow == "ember"
    s.proc:SetShown(lit)
    s.glow:SetShown(lit)
    b.icon:SetDesaturated(wait ~= nil and o.cdDesaturate == true)
end

-- key(): the number of the picked bar, also under "Für alle".
function PV.Build(head, page, key)
    local function draw(v, scene)
        local own = page.area ~= "general"
        -- "Für alle": the first bar stands for its size.
        local o = ns.ActionBarsModule.BarConfig(own and key() or 1)
        local count = own and math.max(1, math.min(12, o.count or 12)) or #SAMPLES
        local cols = own and math.max(1, math.min(count, o.columns or 12, COLS)) or count
        local rows = math.min(ROWS, math.ceil(count / cols))
        local size, gap, k = o.size, o.spacing, o.size / SIZE
        local left, up = o.grow == "left_down" or o.grow == "left_up", o.grow == "right_up" or o.grow == "left_up"
        local pt = (up and "BOTTOM" or "TOP") .. (left and "RIGHT" or "LEFT")
        count = math.min(count, cols * rows)
        for i = 1, math.max(count, #v.buttons) do
            local b = v.buttons[i]
            if not b then
                b = sample(v, i)
                v.buttons[i] = b
            end
            b:SetShown(i <= count)
            if i <= count then
                local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
                b:SetScale(k)
                b:ClearAllPoints()
                b:SetPoint(pt, v.stage, pt, col * (size + gap) / k * (left and -1 or 1), row * (size + gap) / k * (up and 1 or -1))
                b:SetAlpha(own and o.alpha or 1)
                dress(b, own and o or nil, scene)
            end
        end
        v.ground:SetShown(own and o.plate == true)
        for name, i in pairs({ filled = 1, empty = 3, far = 4, proc = 5, wait = 6 }) do
            ns.HeadPreview.Over(v.parts[name], i <= count and v.buttons[i] or nil)
        end
        for name, text in pairs({ hotkey = "HotKey", count = "Count", name = "Name" }) do
            local fs = v.buttons[1][text]
            ns.HeadPreview.Over(v.parts[name], fs:GetAlpha() > 0 and fs or nil)
        end
        local number = v.buttons[6] and v.buttons[6]:IsShown() and v.buttons[6].Wait
        ns.HeadPreview.Over(v.parts.number, number and (number:GetText() or "") ~= "" and number:GetAlpha() > 0 and number or nil)
        return cols * (size + gap) - gap, rows * (size + gap) - gap, nil,
            own and not o.enabled and "Diese Leiste steht an Blizzards Platz." or nil,
            scene == "proc" and ns.Config:Get("actionbars").procGlow ~= "ember" and "Bei Procs leuchtet Blizzards eigener Effekt; er fehlt in diesem Bild." or nil
    end
    local v = ns.HeadPreview.New(head, page, draw, nil, SCENES)
    v.buttons = {}
    v.ground = Theme:Plate(v.stage, { radius = Theme.radius.popover, grad = Theme.grad.bar, ring = Theme.color.hairStrong,
        lit = true, inset = -PLATE })
    v.Part("bar", "Größe und Platz", "Leiste"):SetAllPoints(v.stage)
    v.Part("filled", "Knöpfe", nil, { "Rand" })
    v.Part("empty", "Knöpfe", "Leere Plätze", { "Leere Plätze" })
    v.Part("far", "Reichweite und Procs", "Außer Reichweite", { "Rot, wenn das Ziel außer Reichweite ist" })
    v.Part("proc", "Reichweite und Procs", "Glühen bei Procs", { "Glühen bei Procs", "Goldener Rand, wenn eine Fähigkeit nutzbar wird" })
    v.Part("wait", "Abklingzeit")
    v.Part("number", "Texte", "Abklingzeit-Zahlen", { "Abklingzeit-Zahlen" })
    v.Part("hotkey", "Texte", "Tastenbelegung", { "Tastenbelegung" })
    v.Part("count", "Texte", "Anzahl", { "Anzahl", "Anzahl und Ladungen" })
    v.Part("name", "Texte", "Makroname", { "Makroname", "Makronamen" })
    return v
end
