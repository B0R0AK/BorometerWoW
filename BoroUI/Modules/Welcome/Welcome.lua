local _, ns = ...
local L = ns.L

-- Base profiles for healer, damage and tank, and a welcome screen on a character's first start
-- (wish 01.12.2026). A base profile is a shared profile ("Heiler", "Schaden", "Tank") made once
-- from BoroUI's defaults plus a few role settings; every character that picks the role uses the
-- same profile (changes there apply to all of them). Settings not named here stay defaults, so a
-- preset is small and follows new defaults. The welcome shows once per character; it can be
-- opened again with /boro welcome or from the profile page.
local W = {}
ns.Welcome = W
local Theme = ns.Theme
local C = Theme.color

-- Role settings, merged into an empty profile (sections as in Config:Register).
W.PRESETS = {
    healer = {
        name = "Heiler",
        title = "Heiler",
        text = "Gruppe als Kacheln mit großer Lebensanzeige, eingehende Heilung und Schilde, Debuffs zum Entfernen deutlich markiert, deine HoTs auf den Gruppenfenstern.",
        role = "HEALER",
        points = { "Gruppe als große Kacheln", "Eingehende Heilung und Schilde", "Entfernbare Debuffs gefärbt",
            "Deine HoTs auf der Gruppe" },
        data = {
            ownframes = { partyStyle = "tiles", partyDir = "horizontal", partyPerRow = 5, partyAlways = true,
                healPrediction = true, threat = true, text = "percent",
                frames = { party = { width = 120, health = 44, power = 4, showName = true, showHealth = true } } },
            dispelglow = { enabled = true, mode = "mine", area = "health", raid = true },
            groupdebuffs = { enabled = true, size = 18, max = 3, mode = "mine" },
            groupbuffs = { enabled = true, size = 16, max = 5, onlyMine = true },
        },
    },
    dps = {
        name = "Schaden",
        title = "Schaden",
        text = "Großes Zielfenster mit deinen Debuffs und seiner Zauberleiste, schlanke Gruppenliste, Fokus für Unterbrechungen.",
        role = "DAMAGER",
        points = { "Großes Zielfenster", "Deine Debuffs am Ziel", "Zauberleisten für Ziel und Fokus",
            "Schlanke Gruppenliste" },
        data = {
            ownframes = { partyStyle = "list", threat = true,
                auras = { target = true, focus = true, size = 24, perRow = 8, max = 16, onlyMine = true },
                cast = { player = true, target = true, focus = true, height = 16 },
                frames = { target = { width = 260, health = 30 }, focus = { width = 200 } } },
            dispelglow = { enabled = true, mode = "mine", area = "health" },
            groupbuffs = { enabled = false },
        },
    },
    tank = {
        name = "Tank",
        title = "Tank",
        text = "Bedrohung an allen Fenstern, großes Spieler- und Zielfenster, alle Debuffs am Ziel sichtbar, Bossfenster für mehrere Gegner.",
        role = "TANK",
        points = { "Bedrohung an allen Fenstern", "Große Spieler- und Zielfenster", "Alle Debuffs am Ziel",
            "Bossfenster für mehrere Gegner" },
        data = {
            ownframes = { partyStyle = "list", threat = true, boss = true, healPrediction = true,
                auras = { target = true, focus = true, size = 22, perRow = 8, max = 20, onlyMine = false },
                frames = { player = { width = 250, health = 30 }, target = { width = 250, health = 30 } } },
            dispelglow = { enabled = true, mode = "mine", area = "health" },
            groupbuffs = { enabled = false },
        },
    },
}
W.ORDER = { "healer", "dps", "tank" }

local function copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = copy(v) end
    return out
end

-- The profile name of a role (translated: the profile is the player's, in their language).
function W.ProfileName(role)
    local p = W.PRESETS[role]
    return p and L(p.name) or nil
end

-- This character uses the role's base profile; made from the preset when it does not exist yet.
-- Takes effect after a reload (the profile is read at login).
function W.UseRole(role)
    local p = W.PRESETS[role]
    if not p then return false end
    local name = W.ProfileName(role)
    local db = BorometerDB
    if not db.profiles[name] then db.profiles[name] = copy(p.data) end
    return ns.Config:UseProfile(name)
end

-- The role of the character's current specialisation, if the client knows one.
function W.SuggestedRole()
    local role
    if type(GetSpecialization) == "function" and type(GetSpecializationRole) == "function" then
        local ok, i = pcall(GetSpecialization)
        if ok and type(i) == "number" and i > 0 then
            local ok2, r = pcall(GetSpecializationRole, i)
            if ok2 then role = r end
        end
    end
    if not role and type(UnitGroupRolesAssigned) == "function" then
        local ok, r = pcall(UnitGroupRolesAssigned, "player")
        if ok then role = r end
    end
    return ({ HEALER = "healer", DAMAGER = "dps", TANK = "tank" })[role or ""]
end

local function seen()
    BorometerDB.welcomed = BorometerDB.welcomed or {}
    return BorometerDB.welcomed
end

-- The role symbol: Blizzard's role atlas where the client has it, else the old role sheet.
local ROLE_ATLAS = { HEALER = "UI-LFG-RoleIcon-Healer", TANK = "UI-LFG-RoleIcon-Tank", DAMAGER = "UI-LFG-RoleIcon-DPS" }
local function roleIcon(tex, role)
    local atlas = ROLE_ATLAS[role]
    local ok = atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
    if ok then
        tex:SetAtlas(atlas)
    else
        tex:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-ROLES")
        if type(GetTexCoordsForRole) == "function" then tex:SetTexCoord(GetTexCoordsForRole(role)) end
    end
end

local win
local CARD_W, CARD_H = 236, 300
local function build()
    local UI = ns.UI
    win = UI.Dialog("Willkommen bei BoroUI", nil, 800, 500, true)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetToplevel(true)
    -- Head line in Anton, a short line under it.
    local big = Theme:Display(win, "section", C.text)
    big:SetPoint("TOP", 0, -64)
    big:SetText(L("Welche Rolle spielst du?"))
    local intro = Theme:Text(win, nil, C.dim, "label")
    intro:SetPoint("TOP", big, "BOTTOM", 0, -8)
    intro:SetWidth(640)
    intro:SetJustifyH("CENTER")
    intro:SetWordWrap(true)
    intro:SetText(L("BoroUI richtet Einheitenfenster, Gruppe und Auren passend zu deiner Rolle ein. Alles lässt sich danach unter /boro ändern. Ein Basisprofil teilen alle Charaktere mit derselben Rolle."))
    win.cards = {}
    local suggested = W.SuggestedRole()
    local gap = 22
    local x0 = (800 - (3 * CARD_W + 2 * gap)) / 2
    for i, role in ipairs(W.ORDER) do
        local p = W.PRESETS[role]
        local card = CreateFrame("Button", nil, win)
        card:SetSize(CARD_W, CARD_H)
        card:SetPoint("TOPLEFT", x0 + (i - 1) * (CARD_W + gap), -128)
        local hot = role == suggested
        card.plate = Theme:Plate(card, { radius = Theme.radius.popover, grad = Theme.grad.lift2,
            ring = hot and C.gold or C.ctlEdge, lit = true, keepRing = true })
        -- The role symbol in a round well with a ring.
        local well = CreateFrame("Frame", nil, card)
        well:SetSize(76, 76)
        well:SetPoint("TOP", 0, -22)
        well.plate = Theme:Plate(well, { radius = 38, fill = C.wellDeep, ring = hot and C.gold or C.hairStrong,
            keepRing = true })
        local icon = well:CreateTexture(nil, "ARTWORK")
        icon:SetSize(56, 56)
        icon:SetPoint("CENTER")
        roleIcon(icon, p.role)
        local title = Theme:Display(card, "section", C.text)
        title:SetPoint("TOP", well, "BOTTOM", 0, -12)
        title:SetText(L(p.title))
        if hot then
            local pill = CreateFrame("Frame", nil, card)
            pill:SetPoint("TOP", card, "TOP", 0, 10)
            Theme:Plate(pill, { radius = 9, fill = C.gold, ring = false })
            local fs = Theme:Text(pill, nil, C.inkOnGold, "hint")
            fs:SetPoint("CENTER")
            fs:SetText(L("Deine Spezialisierung"))
            pill:SetSize((fs:GetStringWidth() or 100) + 20, 18)
        end
        -- What the profile does, as short points.
        local y = -152
        for _, pt in ipairs(p.points or {}) do
            local dot = card:CreateTexture(nil, "ARTWORK")
            dot:SetTexture(Theme.bar)
            dot:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 1)
            dot:SetSize(5, 5)
            dot:SetPoint("TOPLEFT", 22, y - 6)
            local fs = Theme:Text(card, nil, C.inkSoft, "label")
            fs:SetPoint("TOPLEFT", 34, y)
            fs:SetWidth(CARD_W - 50)
            fs:SetJustifyH("LEFT")
            fs:SetWordWrap(true)
            fs:SetText(L(pt))
            y = y - math.max(18, (fs:GetStringHeight() or 14) + 6)
        end
        local pick = UI.Button(card, L("Als %s starten"):format(L(p.title)), CARD_W - 32, function() W.Choose(role) end)
        pick:SetPoint("BOTTOM", 0, 16)
        card:SetScript("OnClick", function() W.Choose(role) end)
        card:SetScript("OnEnter", function(self)
            self.plate:SetFill(Theme.grad.lift3)
            self.plate:SetRing(C.gold)
            well.plate:SetRing(C.gold)
        end)
        card:SetScript("OnLeave", function(self)
            self.plate:SetFill(Theme.grad.lift2)
            self.plate:SetRing(hot and C.gold or C.ctlEdge)
            well.plate:SetRing(hot and C.gold or C.hairStrong)
        end)
        win.cards[role] = card
    end
    local keep = UI.Button(win, "Aktuelles Profil behalten", 220, function()
        seen()[ns.charKey] = true
        win:Hide()
    end)
    keep:SetPoint("BOTTOMLEFT", 24, 20)
    local later = UI.Button(win, "Später fragen", 150, function() win:Hide() end)
    later:SetPoint("LEFT", keep, "RIGHT", 10, 0)
    local note = Theme:Text(win, nil, C.dimmer, "hint")
    note:SetPoint("BOTTOMRIGHT", -24, 26)
    note:SetText(L("Die Wahl wirkt nach einem Neuladen der Oberfläche."))
end

function W.Choose(role)
    if InCombatLockdown() then
        ns.Debug.Print(L("Im Kampf geht das nicht; nach dem Kampf noch einmal."))
        return
    end
    if not W.UseRole(role) then return end
    seen()[ns.charKey] = true
    if win then win:Hide() end
    ReloadUI()
end

function W.Open()
    if not win then build() end
    win:ClearAllPoints()
    win:SetPoint("CENTER")
    win:Show()
    win:Raise()
end

-- First start of BoroUI on this character: the welcome, a moment after the world is in.
local owner = {}
ns.Events:Register("PLAYER_ENTERING_WORLD", owner, function()
    ns.Events:Unregister("PLAYER_ENTERING_WORLD", owner)
    if not BorometerDB or seen()[ns.charKey] then return end
    if C_Timer and C_Timer.After then
        C_Timer.After(3, function()
            if not InCombatLockdown() then ns.Debug.Guard("Welcome", W.Open) end
        end)
    end
end)
