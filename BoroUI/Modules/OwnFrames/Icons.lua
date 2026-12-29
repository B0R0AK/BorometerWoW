local _, ns = ...

-- Symbols on the unit frames: role, leader, raid target, ready check, combat, resting, PvP,
-- assistant, in another group.
-- A secret value hides the symbol. Event driven, no poll.
local OF = ns.OwnFramesModule
local plain = ns.IsPlain

local ICONS = {
    { key = "role", label = "Rolle", size = 12, x = 2, y = -2,
        default = function(k) return OF.IsGroupKey(k) end },
    { key = "leader", label = "Gruppenleiter", size = 12, x = 14, y = 7,
        default = function(k) return k == "player" or OF.IsGroupKey(k) end },
    { key = "raidtarget", label = "Markierung", size = 16, center = true, y = 9,
        default = function() return true end },
    { key = "ready", label = "Bereitschaft", size = 18, middle = true,
        default = function(k) return k == "player" or OF.IsGroupKey(k) end },
    { key = "combat", label = "Im Kampf", size = 14, right = true, y = -2,
        default = function() return false end },
    { key = "resting", label = "Ausruhen", size = 14, right = true, y = -2,
        default = function() return false end },
    { key = "pvp", label = "PvP", size = 16, right = true, y = 9,
        default = function() return false end },
    { key = "assist", label = "Assistent", size = 12, x = 26, y = 7,
        default = function() return false end },
    { key = "otherparty", label = "In anderer Gruppe", size = 16, middle = true,
        default = function() return false end },
}
OF.ICONS = ICONS

local ROLE_ATLAS = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", DAMAGER = "roleicon-tiny-dps" }

-- BoroUI's own signs (tools/gen-ui-icons.py): white with a dark edge, tinted with a colour of the theme.
local C = ns.Theme.color
local SIGN = "Interface\\AddOns\\BoroUI\\Media\\unit-%s.tga"
local function sign(name, tint) return { file = SIGN:format(name), tint = tint or C.text } end
local ROLE_SIGN = { TANK = sign("tank", C.info), HEALER = sign("healer", C.pos), DAMAGER = sign("damager", C.neg) }
local READY_SIGN = { ready = sign("ready", C.pos), notready = sign("notready", C.neg), waiting = sign("waiting") }

-- The first style is the default: BoroUI's signs. Styles per symbol: an atlas, a file with coords, or a letter. Unknown atlas: first style.
local ROLE_LFG = { TANK = "UI-LFG-RoleIcon-Tank", HEALER = "UI-LFG-RoleIcon-Healer", DAMAGER = "UI-LFG-RoleIcon-DPS" }
local ROLE_LETTER = { TANK = "T", HEALER = "H", DAMAGER = "D" }
local STATE_FILE = "Interface\\CharacterFrame\\UI-StateIcon"
OF.ICON_STYLES = {
    role = { { "boro", "BoroUI" }, { "tiny", "Rund" }, { "lfg", "Groß" }, { "letter", "Buchstabe" } },
    leader = { { "boro", "BoroUI" }, { "hud", "Krone" }, { "classic", "Klassisch" }, { "letter", "Buchstabe" } },
    combat = { { "boro", "BoroUI" }, { "hud", "Schwerter" }, { "classic", "Klassisch" }, { "ember", "Glutpunkt" } },
    resting = { { "boro", "BoroUI" }, { "hud", "Modern" }, { "classic", "Klassisch" }, { "letter", "Buchstabe" } },
    ready = { { "boro", "BoroUI" }, { "mark", "Mit Schatten" }, { "raid", "Klein" }, { "letter", "Zeichen" } },
    assist = { { "boro", "BoroUI" }, { "classic", "Klassisch" } },
    pvp = { { "hud", "Wappen" }, { "circle", "Rund" } },
}
local function styleOf(f, key)
    local o = OF.FrameConfig(f.key)
    local e = type(o.elements) == "table" and o.elements[key]
    return type(e) == "table" and e.style or OF.ICON_STYLES[key] and OF.ICON_STYLES[key][1][1]
end
OF.IconStyle = styleOf

-- Draws one look on texture t / letter fs.
local atlasKnown = {}
local function knownAtlas(name)
    local k = atlasKnown[name]
    if k == nil then
        k = not (C_Texture and C_Texture.GetAtlasInfo) or C_Texture.GetAtlasInfo(name) ~= nil
        atlasKnown[name] = k
    end
    return k
end

local function draw(t, fs, look, color)
    t:SetTexCoord(0, 1, 0, 1)
    t:SetVertexColor(1, 1, 1, 1)
    fs:Hide()
    if look.letter then
        t:Hide()
        fs:SetText(look.letter)
        local c = look.color or color or ns.Theme.color.lite
        fs:SetTextColor(c[1], c[2], c[3])
        fs:Show()
        return "letter"
    end
    if look.atlas then
        -- Known to this client?
        if not knownAtlas(look.atlas) then return false end
        t:SetAtlas(look.atlas)
    else
        t:SetTexture(look.file)
        if look.coords then t:SetTexCoord(unpack(look.coords)) end
    end
    if look.tint then t:SetVertexColor(look.tint[1], look.tint[2], look.tint[3], 1) end
    return true
end

-- Creates the symbol textures of a frame.
function OF.BuildIcons(f, parent)
    f.icons, f.iconLetters = {}, {}
    for _, ic in ipairs(ICONS) do
        local t = parent:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetSize(ic.size, ic.size)
        t:Hide()
        f.icons[ic.key] = t
        -- Letter style: Anton on the symbol's place.
        local fs = parent:CreateFontString(nil, "OVERLAY")
        fs:SetFont(ns.Theme.display, ic.size, "OUTLINE")
        fs:SetPoint("CENTER", t, "CENTER", 0, 0)
        fs:Hide()
        f.iconLetters[ic.key] = fs
    end
end

-- Default place of a symbol in a frame of w x h.
function OF.IconDefault(ic, w, h, key)
    local g = key and OF.Geometry(key)
    if g and (g.party or g.stack) then
        local els = OF.FrameConfig(key).elements
        local e = type(els) == "table" and els[ic.key]
        return OF.Slant.SignPlace(g, ic.key, type(e) == "table" and e.size or ic.size)
    end
    if g and g.slant and not g.cell then
        -- "Plakat": above the bar, at the end where neither number nor level stand.
        local row = { role = 50, leader = 20, assist = 34 }
        local in_ = (row[ic.key] or 2) + (g.power > 0 and 4 or 0)
        local x = g.mirror and in_ or g.w - in_ - ic.size
        if ic.center or ic.middle then x = math.floor(g.barX + (g.barW - ic.size) / 2) end
        if ic.middle then return x, -math.floor((h - ic.size) / 2) end
        return x, ic.key == "raidtarget" and 17 or g.head > 0 and 1 or ic.size
    end
    local cut = g and g.cell and g.lean or 0  -- two corners of a raid tile are cut
    local x = (ic.x or 0) + cut
    if ic.center then x = math.floor((w - ic.size) / 2) end
    if ic.middle then x = math.floor((w - ic.size) / 2) end
    if ic.right then x = w - ic.size - 2 - cut end
    local y = ic.y or 0
    if ic.middle then y = -math.floor((h - ic.size) / 2) end
    return x, y
end

-- Place and size from the designer entry or the default (out of combat).
function OF.LayoutIcons(f, o)
    if not f.icons then return end
    local w, h = f:GetWidth() or o.width, f:GetHeight() or o.health
    local els = type(o.elements) == "table" and o.elements or {}
    for _, ic in ipairs(ICONS) do
        local t = f.icons[ic.key]
        local e = els[ic.key]
        local x, y = OF.IconDefault(ic, w, h, f.key)
        if type(e) == "table" and e.x then x, y = e.x, e.y end
        local size = type(e) == "table" and e.size or ic.size
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
        t:SetSize(size, size)
        local fs = f.iconLetters and f.iconLetters[ic.key]
        if fs then fs:SetFont(ns.Theme.display, math.max(8, size), "OUTLINE") end
    end
end

-- Is the symbol switched on for this frame?
local function wanted(f, ic)
    local o = OF.FrameConfig(f.key)
    local e = type(o.elements) == "table" and o.elements[ic.key]
    if type(e) == "table" and e.show ~= nil then return e.show end
    if ic.key == "role" and OF.Slant.RoleWord(f.key) then return false end  -- the word says it
    return ic.default(f.key)
end
OF.IconWanted = wanted

-- The look of a symbol by style; value = the deciding game state.
local function buildLook(key, style, value)
    if style == "boro" then
        if key == "role" then return ROLE_SIGN[value]
        elseif key == "ready" then return READY_SIGN[value] or READY_SIGN.waiting end
        return sign(key, key == "combat" and C.neg)
    elseif key == "role" then
        if style == "lfg" then return { atlas = ROLE_LFG[value] }
        elseif style == "letter" then return { letter = ROLE_LETTER[value] } end
        return { atlas = ROLE_ATLAS[value] }
    elseif key == "leader" then
        if style == "classic" then return { file = "Interface\\GroupFrame\\UI-Group-LeaderIcon" }
        elseif style == "letter" then return { letter = "L" } end
        return { atlas = "UI-HUD-UnitFrame-Player-Group-LeaderIcon" }
    elseif key == "combat" then
        if style == "classic" then return { file = STATE_FILE, coords = { 0.5, 1, 0, 0.49 } }
        elseif style == "ember" then
            return { file = ns.Theme.ring, tint = C.neg }
        end
        return { atlas = "UI-HUD-UnitFrame-Player-CombatIcon" }
    elseif key == "ready" then
        -- Ready check marks are atlases.
        local marks = { ready = "UI-LFG-ReadyMark", notready = "UI-LFG-DeclineMark", waiting = "UI-LFG-PendingMark" }
        if style == "letter" then
            local letters = { ready = { "✓", C.pos }, notready = { "✗", C.neg }, waiting = { "?", C.dim } }
            local l = letters[value] or letters.waiting
            return { letter = l[1], color = l[2] }
        end
        local a = marks[value] or marks.waiting
        return { atlas = style == "raid" and (a .. "-Raid") or a }
    elseif key == "resting" then
        if style == "classic" then return { file = STATE_FILE, coords = { 0, 0.5, 0, 0.421875 } }
        elseif style == "letter" then return { letter = "Zz" } end
        return { atlas = "UI-HUD-UnitFrame-Player-Rest-Flipbook", coords = { 0, 0.1666, 0, 0.1666 } }
    elseif key == "pvp" then
        -- value: "ffa", "Horde" or "Alliance".
        if value == "ffa" then return { atlas = "UI-HUD-UnitFrame-Player-PVP-FFAIcon" } end
        local side = value or "Horde"
        if style == "circle" then return { atlas = "UI-HUD-UnitFrame-SmallCircle-" .. side } end
        return { atlas = "UI-HUD-UnitFrame-Player-PVP-" .. side .. "Icon" }
    elseif key == "assist" then
        return { file = "Interface\\GroupFrame\\UI-Group-AssistantIcon" }
    elseif key == "otherparty" then
        return { atlas = "groupfinder-eye-single" }
    end
end
-- Looks are built once per symbol, style and value; read only.
local looks = {}
local NONE = {}
local function lookOf(key, style, value)
    local byKey = looks[key]
    if not byKey then
        byKey = {}
        looks[key] = byKey
    end
    local s, v = style or NONE, value or NONE
    local byStyle = byKey[s]
    if not byStyle then
        byStyle = {}
        byKey[s] = byStyle
    end
    local look = byStyle[v]
    if look == nil then
        look = buildLook(key, style, value) or false
        byStyle[v] = look
    end
    return look or nil
end
OF.IconLook = lookOf

local function show(f, key, value)
    local t, fs = f.icons[key], f.iconLetters[key]
    local look = lookOf(key, styleOf(f, key), value)
    if not look then return false end
    local res = draw(t, fs, look)
    if res == false then
        -- Unknown atlas in this client: the first style.
        res = draw(t, fs, lookOf(key, OF.ICON_STYLES[key][1][1], value))
    end
    if look.coords and look.atlas then t:SetTexCoord(unpack(look.coords)) end
    return res
end

local function setRole(t, u, f)
    local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned(u)
    if plain(role) and ROLE_ATLAS[role] then return show(f, "role", role) end
end

local function setLeader(t, u, f)
    local lead = UnitIsGroupLeader and UnitIsGroupLeader(u)
    if plain(lead) and lead then return show(f, "leader") end
end

local function setRaidTarget(t, u)
    local i = GetRaidTargetIndex and GetRaidTargetIndex(u)
    if type(i) == "nil" then return end
    t:SetTexCoord(0, 1, 0, 1)
    t:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    if plain(i) and SetRaidTargetIconTexture then
        SetRaidTargetIconTexture(t, i)
        return true
    end
    -- The marker's number is a secret value (hidden from addons): the texture picks its cell itself.
    return t.SetSpriteSheetCell and pcall(t.SetSpriteSheetCell, t, i, 4, 4) or false
end

local function setReady(t, u, f)
    local status = GetReadyCheckStatus and GetReadyCheckStatus(u)
    if plain(status) and status then return show(f, "ready", status) end
end

local function setCombat(t, u, f)
    local c = UnitAffectingCombat and UnitAffectingCombat(u)
    if plain(c) and c then return show(f, "combat") end
end

local function setResting(t, u, f)
    if u ~= "player" or not IsResting then return end
    local r = IsResting()
    if plain(r) and r then return show(f, "resting") end
end

-- Free for all first, then the faction while flagged.
local function setPvp(t, u, f)
    local ffa = UnitIsPVPFreeForAll and UnitIsPVPFreeForAll(u)
    if plain(ffa) and ffa then return show(f, "pvp", "ffa") end
    local pvp = UnitIsPVP and UnitIsPVP(u)
    if not (plain(pvp) and pvp) then return end
    local side = UnitFactionGroup and UnitFactionGroup(u)
    if plain(side) and (side == "Horde" or side == "Alliance") then return show(f, "pvp", side) end
end

local function setAssist(t, u, f)
    local a = UnitIsGroupAssistant and UnitIsGroupAssistant(u)
    if plain(a) and a then return show(f, "assist") end
end

local function setOtherParty(t, u, f)
    local o = UnitInOtherParty and UnitInOtherParty(u)
    if plain(o) and o then return show(f, "otherparty") end
end

local SETTERS = { role = setRole, leader = setLeader, raidtarget = setRaidTarget, ready = setReady,
    combat = setCombat, resting = setResting, pvp = setPvp, assist = setAssist, otherparty = setOtherParty }

-- Shows the symbols that are wanted and apply.
function OF.UpdateIcons(f)
    if not f.icons then return end
    local u = f.unit
    -- The designer's stage shows samples only.
    local exists = not f.stage and UnitExists(u)
    local preview = f.stage or OF.IsPreview and OF.IsPreview()
    for _, ic in ipairs(ICONS) do
        local t, fs = f.icons[ic.key], f.iconLetters[ic.key]
        local res = false
        if exists and wanted(f, ic) then
            local ok, r = pcall(SETTERS[ic.key], t, u, f)
            res = ok and r or false
        end
        -- Designer preview: samples.
        if not res and preview and wanted(f, ic) then
            local sample = { role = "HEALER", pvp = "Horde" }
            if ic.key == "raidtarget" then res = setRaidTarget(t, "player") or (function()
                    t:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
                    if SetRaidTargetIconTexture then SetRaidTargetIconTexture(t, 8) end
                    return true
                end)()
            elseif ic.key == "ready" then
                res = show(f, "ready", "ready")
            else
                res = show(f, ic.key, sample[ic.key])
            end
        end
        t:SetShown(res == true)
        fs:SetShown(res == "letter")
    end
end

-- Events: one pass over the frames, gathered into the next frame.
local pending = false
local function pass()
    pending = false
    -- Only frames on screen; others update in full when they show.
    for _, f in pairs(OF.Frames()) do
        if f:IsVisible() then
            OF.UpdateIcons(f)
            if f.slant and f.slantAt.stack and f.slantAt.party then f.level:SetText(OF.Slant.LevelLine(f.unit, f.slantAt)) end
        end
    end
end
local function queue()
    if pending then return end
    pending = true
    C_Timer.After(0, pass)
end

local owner = {}
for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "PARTY_LEADER_CHANGED", "RAID_TARGET_UPDATE",
    "READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "PLAYER_UPDATE_RESTING", "PLAYER_ENTERING_WORLD" }) do
    ns.Events:Register(e, owner, queue)
end
-- The marks stay a few seconds after the check. Own owner, or the handlers replace each other.
ns.Events:Register("READY_CHECK_FINISHED", {}, function() C_Timer.After(6, queue) end)

-- Element register.
OF.Elements:Register({ name = "icons", order = 90, buildOrder = 10, layoutOrder = 90, build = OF.BuildIcons,
    layout = OF.LayoutIcons, update = OF.UpdateIcons, events = { UNIT_FLAGS = true, UNIT_PHASE = true } })

-- PvP and other group: their unit events only on frames that show one of the two.
local unitIcons = {}
for _, ic in ipairs(ICONS) do
    if ic.key == "pvp" or ic.key == "otherparty" then unitIcons[#unitIcons + 1] = ic end
end
local function wantsUnitIcons(f)
    return wanted(f, unitIcons[1]) or wanted(f, unitIcons[2])
end
OF.Elements:Register({ name = "unitIcons", order = 91, wanted = wantsUnitIcons,
    events = { UNIT_FACTION = OF.UpdateIcons, UNIT_OTHER_PARTY_CHANGED = OF.UpdateIcons } })

-- /boro perf site.
ns.Perf.Tag(owner, "Unitframes")
ns.Perf:Site("Unitframes", "Symbole-Durchlauf", function() return pass end, function(fn) pass = fn end)
