local _, ns = ...

-- Look of the skinned windows (wish 30.11.2026: settings per skin) and the dark quest text.
-- Skin.Window files every card here under the running skin's name (Skin.current); the settings
-- page "Fenster" sets opacity, ring colour and title size for all windows or for one of them.
--   questDark  Blizzard's own accessibility setting "Quest text contrast" (CVar
--              QuestTextContrast = 4: dark background, light text in quest, gossip and book
--              windows; Blizzard colours the texts itself). Its dark background atlases
--              (QuestBG-*, QuestDetailsBackgrounds-*) are hidden so Borometer's card shows.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("skinLook", { alpha = 1, border = "hair", titleSize = 17, questDark = true, per = {},
    prevContrast = nil, questFont = true, contrast = "normal" })

local function cfg() return ns.Config:Get("skinLook") end
local windows = {}   -- name -> { frame, plate, title, clear }
local order = {}

function Skin.RegisterWindow(name, frame, plate, title, clear)
    if not name then return end
    local e = windows[name]
    if not e then
        e = { name = name }
        windows[name] = e
        order[#order + 1] = name
    end
    e.frame, e.plate, e.title, e.clear = frame, plate, title, clear
    Skin.ApplyWindowLook(e)
    return e
end

-- The value for one window: its own setting, else the one for all windows.
function Skin.LookValue(name, key)
    local per = name and cfg().per[name]
    if per and per[key] ~= nil then return per[key] end
    return cfg()[key]
end

local function ringColor(mode)
    if mode == "accent" then return C.gold end
    if mode == "class" then
        local _, class = UnitClass("player")
        local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then return { c.r, c.g, c.b, 1 } end
    end
    return C.hairStrong
end

function Skin.TitleFont(title, entry)
    if not Skin.IsWidget(title) then return end
    -- A window whose title carries running text (the world map: coordinates from Leatrix or
    -- others) keeps the text face (opts.titleRole in Skin.Window).
    if entry and entry.titleRole then
        Theme:SetRole(title, entry.titleRole, C.inkSoft)
        return
    end
    local size = entry and Skin.LookValue(entry.name, "titleSize") or 17
    Skin.Font(title, "section", C.text)
    if type(title.SetFont) == "function" then title:SetFont(Theme.display, size, Theme:Flags("")) end
end

-- Contrast (wish 30.11.2026: darker surfaces, clearer edges): "high" lays the window on pitch
-- instead of the lift gradient and draws the ring in the stronger control edge.
function Skin.ApplyWindowLook(e)
    if not e or not e.plate then return end
    local high = cfg().contrast == "high"
    if not e.clear then
        e.plate:SetFill(high and C.pitch or Theme.grad.lift1, Skin.LookValue(e.name, "alpha"))
    end
    local mode = Skin.LookValue(e.name, "border")
    e.plate:SetRing((high and mode == "hair") and C.ctlEdge or ringColor(mode))
    if e.title then Skin.TitleFont(e.title, e) end
end

function Skin.ApplyAllLooks()
    for _, name in ipairs(order) do Skin.ApplyWindowLook(windows[name]) end
end

-- Names of the skinned windows seen so far (for the settings page), in first-seen order.
function Skin.WindowNames()
    local out = {}
    for _, n in ipairs(order) do out[#out + 1] = n end
    return out
end

-- Dark quest text ----------------------------------------------------------------------------
local hiddenBg = setmetatable({}, { __mode = "k" })

local function isQuestBg(tex)
    if type(tex.GetAtlas) ~= "function" then return false end
    local atlas = tex:GetAtlas()
    return type(atlas) == "string" and (atlas:find("^QuestBG") or atlas:find("^QuestDetailsBackgrounds")) and true
end

-- Walks a window and hides the quest background atlases (alpha survives Blizzard's SetAtlas, so
-- a texture hidden once stays hidden). Runs on every show of the quest and gossip windows; a full
-- walk of one window only in the first half second of every 3 seconds, without closures or new tables (review 30.11.2026).
local lastWalk = setmetatable({}, { __mode = "k" })
local burst = setmetatable({}, { __mode = "k" })  -- window -> time of the first walk of a show
-- Regions and children are asked for once per frame, into reused tables (Skin.Collect): one for
-- the regions, one per depth for the children (the walk goes down while it reads them).
local regionScratch, childScratch = {}, {}
local function walk(frame, depth)
    if depth > 6 or not Skin.IsWidget(frame) then return end
    if type(frame.IsForbidden) == "function" and frame:IsForbidden() then return end
    local n = Skin.Collect(regionScratch, frame:GetRegions())
    for i = 1, n do
        local r = regionScratch[i]
        if Skin.IsWidget(r) and not hiddenBg[r] and r.IsObjectType and r:IsObjectType("Texture") and isQuestBg(r) then
            r:SetAlpha(0)
            hiddenBg[r] = true
        end
    end
    childScratch[depth] = childScratch[depth] or {}
    local kids = childScratch[depth]
    local count = Skin.Collect(kids, frame:GetChildren())
    for i = 1, count do walk(kids[i], depth + 1) end
end

function Skin.HideQuestBackgrounds(frame)
    if not Skin.IsWidget(frame) or not cfg().questDark then return end
    -- Blizzard sets the background atlas after the first paint of a show (the gossip window stayed
    -- grey until the next click, tested 02.12.2026): for half a second after the first walk every
    -- later frame walks again, then the window rests until 3 seconds have passed.
    local now = GetTime and GetTime() or 0
    local last, first = lastWalk[frame], burst[frame]
    if last == now then return end
    if first and now - first >= 0.5 and now - first < 3 then return end
    if not first or now - first >= 3 then burst[frame] = now end
    lastWalk[frame] = now
    walk(frame, 0)
end

-- The CVar: on sets 4 and remembers the player's own value; off gives it back.
function Skin.ApplyQuestDark()
    if not GetCVar or not SetCVar then return end
    local o = cfg()
    local now = GetCVar("QuestTextContrast")
    if o.questDark then
        if now ~= "4" then
            o.prevContrast = now
            SetCVar("QuestTextContrast", "4")
        end
    elseif now == "4" and o.prevContrast then
        SetCVar("QuestTextContrast", o.prevContrast)
        o.prevContrast = nil
        for tex in pairs(hiddenBg) do tex:SetAlpha(1) end
    end
end

-- Borometer's type in quest texts (Blizzard's font objects, so quest log, quest window, gossip and
-- the map's quest details all follow): titles in the display face, text in the body face. Font
-- objects keep the change until /reload; switching it off needs a reload.
local QUEST_TITLES = { "QuestTitleFont", "QuestTitleFontBlackShadow", "QuestFont_Huge", "QuestFont_Shadow_Huge" }
local QUEST_TEXTS = { "QuestFont", "QuestFontLeft", "QuestFontNormalSmall" }
function Skin.ApplyQuestFonts()
    if not cfg().questFont then return end
    for _, name in ipairs(QUEST_TITLES) do
        local f = _G[name]
        if type(f) == "table" and f.SetFont then
            local _, size = f:GetFont()
            f:SetFont(Theme.display, math.max(15, size or 18), Theme:Flags(""))
        end
    end
    for _, name in ipairs(QUEST_TEXTS) do
        local f = _G[name]
        if type(f) == "table" and f.SetFont then
            local _, size = f:GetFont()
            f:SetFont(Theme.body, math.max(12, (size or 13) + 0.5), "")
        end
    end
end

local owner = {}
ns.Events:Register("PLAYER_LOGIN", owner, function()
    -- Not while the skins are switched off as a whole (review 30.11.2026).
    if not ns.Config:IsModuleEnabled("Skins") then return end
    Skin.ApplyQuestDark()
    Skin.ApplyQuestFonts()
end)
