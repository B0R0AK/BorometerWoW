local _, ns = ...

-- Game menu (Esc): title inside the plate, Blizzard's sections as grouped lists of flat rows.
-- Taint: no field on Blizzard's frames, no script replaced; own frames only anchor to the buttons.
local Skin, Theme = ns.Skin, ns.Theme
local C, R = Theme.color, Theme.radius

local GM = {}
ns.GameMenuSkin = GM

local INSET = 12  -- row divider, from both sides

-- A row: art gone, hover as the gold wash of the button's own highlight texture.
local function row(button)
    if not Skin.Once(button) then return end
    Skin.Hide(button.Left)
    Skin.Hide(button.Middle)
    Skin.Hide(button.Right)
    Skin.Hide(button.Center)
    Skin.Hide(button:GetNormalTexture())
    Skin.Hide(button:GetPushedTexture())
    Skin.Hide(button:GetDisabledTexture())
    local busy = false
    local function wash(self)
        if busy then return end
        busy = true
        self:SetHighlightTexture(Theme.bar)
        local h = self:GetHighlightTexture()
        if Skin.IsWidget(h) then
            local w = C.pickWash
            h:SetVertexColor(w[1], w[2], w[3], 1)
            h:SetAlpha(w[4] or 0.18)
            h:SetBlendMode("BLEND")
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", 1, -1)
            h:SetPoint("BOTTOMRIGHT", -1, 1)
        end
        busy = false
    end
    -- Blizzard sets the highlight again: ours follows.
    for _, method in ipairs({ "SetHighlightAtlas", "SetHighlightTexture" }) do
        if type(button[method]) == "function" then hooksecurefunc(button, method, wash) end
    end
    wash(button)
    local role = Theme:WordRole()
    Skin.ButtonFonts(button, role, "text", "lite", "dim")
    Skin.Font(button:GetFontString(), role, C.text)
end

-- Groups: one well per section, hairlines between its rows. Frames and lines are kept and reused.
local groups, lines = {}, {}
local holder

local function group(menu, i)
    local g = groups[i]
    if not g then
        -- The well is drawn by the menu itself (layer above its plate, below the buttons); g only gives the place.
        g = CreateFrame("Frame", nil, holder)
        g.plate = Theme:Plate(menu, { anchor = g, layer = "BORDER", radius = R.control, fill = C.well, ring = C.hair,
            keepRing = true })
        groups[i] = g
    end
    return g
end

local function line(i)
    local t = lines[i]
    if not t then
        t = holder.menu:CreateTexture(nil, "ARTWORK")
        t:SetTexture(Theme.bar)
        local h = C.hair
        t:SetVertexColor(h[1], h[2], h[3], h[4] or 1)
        t:SetHeight(1)
        lines[i] = t
    end
    return t
end

-- A new section begins where Blizzard gave the button room above (AddSection).
local function arrange(menu)
    local buttons = type(menu.buttons) == "table" and menu.buttons or nil
    if not buttons or not holder then return end
    local nGroups, nLines, first, last = 0, 0, nil, nil
    local function close()
        if not first then return end
        nGroups = nGroups + 1
        local g = group(menu, nGroups)
        g:ClearAllPoints()
        g:SetPoint("TOPLEFT", first, "TOPLEFT", 0, 0)
        g:SetPoint("BOTTOMRIGHT", last, "BOTTOMRIGHT", 0, 0)
        g.plate:SetShown(true)
    end
    for i, b in ipairs(buttons) do
        row(b)
        local pad = b.topPadding
        local opens = i == 1 or (type(pad) == "number" and pad > 0)
        if opens then
            close()
            first = b
        else
            nLines = nLines + 1
            local t = line(nLines)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", b, "TOPLEFT", INSET, 0)
            t:SetPoint("TOPRIGHT", b, "TOPRIGHT", -INSET, 0)
            t:Show()
        end
        last = b
    end
    close()
    for i = nGroups + 1, #groups do groups[i].plate:SetShown(false) end
    for i = nLines + 1, #lines do lines[i]:Hide() end
    GM.groups, GM.lines = nGroups, nLines  -- tests
end

Skin:Register("GameMenuFrame", "Blizzard_GameMenu", function()
    local menu = GameMenuFrame
    if not Skin.IsWidget(menu) then return end
    Skin.Window(menu, { noTitle = true, scan = false })

    -- Blizzard's header straddles the top edge: hidden, the title is drawn inside the plate.
    local header = menu.Header
    local text
    if Skin.IsWidget(header) then
        header:SetAlpha(0)
        local fs = header.Text
        text = Skin.IsWidget(fs) and type(fs.GetText) == "function" and fs:GetText() or nil
    end
    holder = CreateFrame("Frame", nil, menu)
    holder:SetAllPoints(menu)
    holder.menu = menu
    local title = menu:CreateFontString(nil, "OVERLAY")
    Skin.Font(title, "section", C.text)
    title:SetPoint("TOP", menu, "TOP", 0, -18)
    title:SetText(type(text) == "string" and text ~= "" and text or MAINMENU_BUTTON or "")
    GM.title = title

    if type(menu.InitButtons) == "function" then hooksecurefunc(menu, "InitButtons", arrange) end
    if type(menu.Layout) == "function" then hooksecurefunc(menu, "Layout", arrange) end
    arrange(menu)
end)
