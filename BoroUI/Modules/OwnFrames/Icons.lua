local _, ns = ...

-- Symbols on the unit frames, designer step 2 (docs/vorhaben/2026-12-01-einheitenfenster-designer.md):
-- role, group leader, raid target, ready check, combat and resting. Each is an element of the
-- designer (place, size, on/off); without an entry it sits at its default place and shows by the
-- frame kind (role in the party, leader on player and party ...). The game states come from
-- plain APIs; a value that is secret (none of these are known to be) hides the symbol.
-- Updates on the game's events, no poll.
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
}
OF.ICONS = ICONS

local ROLE_ATLAS = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", DAMAGER = "roleicon-tiny-dps" }

-- Styles per symbol (wish 01.12.2026: more variants). Each style draws a texture (atlas, or file
-- with tex coords) or a letter in Borometer type. An atlas the client does not know falls back to
-- the first style.
local ROLE_LFG = { TANK = "UI-LFG-RoleIcon-Tank", HEALER = "UI-LFG-RoleIcon-Healer", DAMAGER = "UI-LFG-RoleIcon-DPS" }
local ROLE_LETTER = { TANK = "T", HEALER = "H", DAMAGER = "D" }
local STATE_FILE = "Interface\\CharacterFrame\\UI-StateIcon"
OF.ICON_STYLES = {
    role = { { "tiny", "Rund" }, { "lfg", "Groß" }, { "letter", "Buchstabe" } },
    leader = { { "hud", "Krone" }, { "classic", "Klassisch" }, { "letter", "Buchstabe" } },
    combat = { { "hud", "Schwerter" }, { "classic", "Klassisch" }, { "ember", "Glutpunkt" } },
    resting = { { "hud", "Modern" }, { "classic", "Klassisch" }, { "letter", "Buchstabe" } },
    ready = { { "mark", "Mit Schatten" }, { "raid", "Klein" }, { "letter", "Zeichen" } },
}
local function styleOf(f, key)
    local o = OF.FrameConfig(f.key)
    local e = type(o.elements) == "table" and o.elements[key]
    return type(e) == "table" and e.style or OF.ICON_STYLES[key] and OF.ICON_STYLES[key][1][1]
end
OF.IconStyle = styleOf

-- Draws one look on texture t / letter fs: { atlas = } | { file =, coords = } | { letter = }.
-- Whether the client knows an atlas, asked once per name.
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
        -- Known to this client? (C_Texture.GetAtlasInfo; without it, trust the name.)
        if not knownAtlas(look.atlas) then return false end
        t:SetAtlas(look.atlas)
    else
        t:SetTexture(look.file)
        if look.coords then t:SetTexCoord(unpack(look.coords)) end
    end
    if look.tint then t:SetVertexColor(look.tint[1], look.tint[2], look.tint[3], 1) end
    return true
end

-- Creates the symbol textures of a frame (called from OwnFrames' build).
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

-- Default place of a symbol inside a frame of width w and height h (top left based).
function OF.IconDefault(ic, w, h)
    local x = ic.x or 0
    if ic.center then x = math.floor((w - ic.size) / 2) end
    if ic.middle then x = math.floor((w - ic.size) / 2) end
    if ic.right then x = w - ic.size - 2 end
    local y = ic.y or 0
    if ic.middle then y = -math.floor((h - ic.size) / 2) end
    return x, y
end

-- Place and size from the designer entry or the default (out of combat, from layout).
function OF.LayoutIcons(f, o)
    if not f.icons then return end
    local w, h = f:GetWidth() or o.width, f:GetHeight() or o.health
    local els = type(o.elements) == "table" and o.elements or {}
    for _, ic in ipairs(ICONS) do
        local t = f.icons[ic.key]
        local e = els[ic.key]
        local x, y = OF.IconDefault(ic, w, h)
        if type(e) == "table" and e.x then x, y = e.x, e.y end
        local size = type(e) == "table" and e.size or ic.size
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
        t:SetSize(size, size)
        local fs = f.iconLetters and f.iconLetters[ic.key]
        if fs then fs:SetFont(ns.Theme.display, math.max(8, size), "OUTLINE") end
    end
end

-- Is a symbol switched on for this frame (designer entry, else the default by frame kind)?
local function wanted(f, ic)
    local o = OF.FrameConfig(f.key)
    local e = type(o.elements) == "table" and o.elements[ic.key]
    if type(e) == "table" and e.show ~= nil then return e.show end
    return ic.default(f.key)
end
OF.IconWanted = wanted

-- The look of a symbol by its style; value = the game state that decides (role token ...).
local function buildLook(key, style, value)
    if key == "role" then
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
            local c = ns.Theme.color.neg
            return { file = ns.Theme.ring, tint = c }
        end
        return { atlas = "UI-HUD-UnitFrame-Player-CombatIcon" }
    elseif key == "ready" then
        -- 12.x: the ready check marks are atlases (Blizzard_FrameXML ReadyCheck.lua).
        local marks = { ready = "UI-LFG-ReadyMark", notready = "UI-LFG-DeclineMark", waiting = "UI-LFG-PendingMark" }
        if style == "letter" then
            local C = ns.Theme.color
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
    end
end
-- A look is built once per symbol, style and value and then reused (performance review
-- 03.12.2026: every flag change of every unit built up to three tables per symbol). The tables
-- are read only.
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
    if plain(i) and i and SetRaidTargetIconTexture then
        t:SetTexCoord(0, 1, 0, 1)
        t:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
        SetRaidTargetIconTexture(t, i)
        return true
    end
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

local SETTERS = { role = setRole, leader = setLeader, raidtarget = setRaidTarget, ready = setReady,
    combat = setCombat, resting = setResting }

-- Shows the symbols that are wanted and apply (called from updateAll and on the events below).
function OF.UpdateIcons(f)
    if not f.icons then return end
    local u = f.unit
    local exists = UnitExists(u)
    local preview = OF.IsPreview and OF.IsPreview()
    for _, ic in ipairs(ICONS) do
        local t, fs = f.icons[ic.key], f.iconLetters[ic.key]
        local res = false
        if exists and wanted(f, ic) then
            local ok, r = pcall(SETTERS[ic.key], t, u, f)
            res = ok and r or false
        end
        -- Designer preview: wanted symbols show as samples in their style.
        if not res and preview and wanted(f, ic) then
            local sample = { role = "HEALER" }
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

-- Events: one pass over the frames, gathered into the next frame (ready checks and roster
-- changes come in bursts).
local pending = false
local function pass()
    pending = false
    -- Only frames on screen (a raid tile under a hidden header is "shown" but not visible); a
    -- frame that shows later updates in full then.
    for _, f in pairs(OF.Frames()) do
        if f:IsVisible() then OF.UpdateIcons(f) end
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
-- The ready check marks stay a few seconds after it ends, like Blizzard's.
-- Own owner: a second handler under the same owner replaced the first (review 01.12.2026).
ns.Events:Register("READY_CHECK_FINISHED", {}, function() C_Timer.After(6, queue) end)

-- Element register (Elements.lua): symbols follow the unit's flags (combat) and phase; the group
-- events above have their own pass.
OF.Elements:Register({ name = "icons", order = 90, buildOrder = 10, layoutOrder = 90, build = OF.BuildIcons,
    layout = OF.LayoutIcons, update = OF.UpdateIcons, events = { UNIT_FLAGS = true, UNIT_PHASE = true } })

-- /boro perf (Core/Perf.lua): measured while the profiler runs, untouched otherwise.
ns.Perf.Tag(owner, "Unitframes")
ns.Perf:Site("Unitframes", "Symbole-Durchlauf", function() return pass end, function(fn) pass = fn end)
