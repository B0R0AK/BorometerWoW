local ns = BoroUI_NS

-- The picture in the head of the page "Mikromenü und Taschen": the menu's buttons on plain frames, drawn by the
-- functions of the real ones (MicroMenu.lua), and the bag bar above them.
local V = {}
ns.MicroPreview = V
local Theme, Skin = ns.Theme, ns.Skin
local C = Theme.color

local W, H, PAD = 32, 40, -5  -- Blizzard's size and distance of the buttons
local BAG, BAG_GAP, BAGS, GAP = 45, 2, 5, 14
local OPEN = 3  -- the button whose window is open
local ICON = "Interface\\Icons\\"
-- For a client where BoroUI's menu is off: nothing to read the order from.
local NAMES = { "CharacterMicroButton", "SpellbookMicroButton", "TalentMicroButton", "QuestLogMicroButton", "GuildMicroButton",
    "LFDMicroButton", "CollectionsMicroButton", "EJMicroButton", "StoreMicroButton", "MainMenuMicroButton" }

-- The buttons of the real menu that show, in its order.
local function names()
    local out = {}
    for _, o in ipairs(ns.MicroMenu.Buttons()) do
        if o.source:IsShown() then out[#out + 1] = o.source:GetName() end
    end
    return #out > 0 and out or NAMES
end

-- Stands in for Blizzard's button: the drawing asks it for its state.
local function source(name, i)
    local real = rawget(_G, name)
    return {
        GetButtonState = function() return i == OPEN and "PUSHED" or "NORMAL" end,
        IsEnabled = function() return true end,
        GetNormalTexture = function() return Skin.IsWidget(real) and real:GetNormalTexture() or nil end,
    }
end

local function button(v, name)
    local b = CreateFrame("Frame", nil, v.menu)
    b:SetSize(W, H)
    ns.MicroMenu.Draw(b, name, name == "CharacterMicroButton")
    -- An invented face, not the player's.
    if b.face then b.face:SetTexture(ICON .. "Achievement_Character_Dwarf_Male") end
    return b
end

-- The size BoroUI gives a part it places.
local function scaleOf(key)
    local o = ns.Config:Get("holders")[key]
    return ns.BlizzardPage.HolderOn(key) and o and o.scale or 1
end

local function draw(v)
    local o = ns.Config:Get("micromenu")
    local blizzard = rawget(_G, "MicroMenu")
    local tall = o.orient == "vertical" or o.orient == "blizzard" and Skin.IsWidget(blizzard) and blizzard.isHorizontal == false
    local list = names()
    for i = 1, math.max(#list, #v.buttons) do
        local name = list[i]
        local b = v.buttons[i]
        if name and not b then
            b = button(v, name)
            v.buttons[i] = b
        end
        b:SetShown(name ~= nil)
        if name then
            b.source = source(name, i)
            b.icon:SetTexture(ns.MicroMenu.Sign(name))
            b:SetPoint("TOPLEFT", tall and 0 or (i - 1) * (W + PAD), tall and -(i - 1) * (H + PAD) or 0)
            ns.MicroMenu.Paint(b)
        end
    end
    local n = #list - 1
    local w, h = tall and W or n * (W + PAD) + W, tall and n * (H + PAD) + H or H
    v.strip:SetShown(o.style ~= "icons")
    v.menu:SetSize(w, h)
    v.menu:SetAlpha(o.fade and 0.4 or 1)
    v.bags:SetAlpha(ns.Config:Get("hide").bagBar and ns.HeadPreview.PALE or 1)
    local k, bag = scaleOf("micromenu"), scaleOf("bagbar")
    v.menu:SetScale(k)
    v.bags:SetScale(bag)
    w, h = w * k, h * k
    local bagW, bagH = v.bags:GetWidth() * bag, BAG * bag
    local Over, parts = ns.HeadPreview.Over, v.parts
    Over(parts.menu, v.menu)
    Over(parts.portrait, v.buttons[1])
    Over(parts.look, v.buttons[2], v.buttons[math.min(4, #list)])
    Over(parts.bags, v.bags)
    local reason = not ns.ModulesPage.FeatureOn("MicroMenu") and "BoroUIs eigenes Mikromenü ist aus. Der Schalter steht oben neben dem Titel." or nil
    local note = o.fade and "Im Spiel erscheint das Menü erst, wenn die Maus darüber ist." or nil
    if tall then return w + GAP + bagW, math.max(h, bagH), nil, reason, note end
    return math.max(w, bagW), h + GAP + bagH, nil, reason, note
end

function V.Build(head, page)
    local v = ns.HeadPreview.New(head, page, draw)
    v.buttons = {}
    v.menu, v.bags = CreateFrame("Frame", nil, v.stage), CreateFrame("Frame", nil, v.stage)
    v.menu:SetPoint("BOTTOMRIGHT")
    v.strip = Skin.Strip(v.menu)
    v.bags:SetPoint("TOPLEFT")
    v.bags:SetSize(BAGS * (BAG + BAG_GAP) - BAG_GAP, BAG)
    Skin.Strip(v.bags)
    for i = 1, BAGS do
        local b = CreateFrame("Frame", nil, v.bags)
        b:SetSize(BAG, BAG)
        b:SetPoint("LEFT", (i - 1) * (BAG + BAG_GAP), 0)
        Theme:Plate(b, { fill = C.pitch, ring = i == BAGS and C.ctlEdge or C.hairStrong, inset = -1, keepRing = true })
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetAllPoints()
        t:SetTexture(ICON .. (i == BAGS and "INV_Misc_Bag_08" or "INV_Misc_Bag_10"))
        ns.TexCoord(t, 0.08, 0.92, 0.08, 0.92)
        if i < BAGS then t:SetVertexColor(0.7, 0.7, 0.7) end  -- quieter than the backpack (BagBar.lua)
    end
    v.Part("menu", "Größe und Platz", "Mikromenü")
    v.Part("portrait", "Aussehen", "Charakterknopf", { "Porträt am Charakterknopf" })
    v.Part("look", "Aussehen", "Knöpfe", { "Stil", "Blizzards Symbole statt BoroUIs Zeichen" })
    v.Part("bags", "Taschenleiste")
    return v
end
