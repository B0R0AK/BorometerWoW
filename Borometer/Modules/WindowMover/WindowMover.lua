local _, ns = ...

-- Makes Blizzard windows draggable and (optionally) remembers where they were left.
-- HUD elements (bars, unit frames, minimap) belong to Blizzard's Edit Mode; our own frames
-- to /bm unlock. This module only handles panel windows.
-- No keys are written into Blizzard frames: scripts are added with HookScript, positions are
-- re-applied after Blizzard's panel layout has placed the window.
local M = ns:NewModule("WindowMover")

ns.Config:Register("windows", { remember = true, modifier = "none", pos = {} })

-- Frames that exist in the Forever client (UIPanelWindows, 1.60.1). Windows from
-- load-on-demand addons are picked up on ADDON_LOADED; names that do not exist are skipped.
local NAMES = {
    "CharacterFrame", "PlayerSpellsFrame", "FriendsFrame", "PVEFrame", "MerchantFrame",
    "MailFrame", "GossipFrame", "QuestFrame", "QuestLogPopupDetailFrame", "TradeFrame",
    "BankFrame", "DressUpFrame", "ItemTextFrame", "TabardFrame", "GuildRegistrarFrame",
    "PetitionFrame", "TaxiFrame", "LootFrame", "AddonList", "ChatConfigFrame", "HelpFrame",
    "CommunitiesFrame", "CollectionsJournal", "EncounterJournal", "AchievementFrame",
    "ProfessionsBookFrame", "ProfessionsFrame", "MacroFrame", "AuctionHouseFrame",
    "ClassTrainerFrame", "TimeManagerFrame", "CalendarFrame", "InspectFrame", "GuildBankFrame",
    "ItemSocketingFrame", "PVPUIFrame", "RaidParentFrame",
    -- Added 30.11.2026 (wish: move the world map). Dragged by its border and title, the map itself
    -- keeps its own drag (panning); a maximized map is not moved.
    "WorldMapFrame",
}

local hooked = {}
local MODIFIERS = { shift = IsShiftKeyDown, ctrl = IsControlKeyDown, alt = IsAltKeyDown }

local function cfg() return ns.Config:Get("windows") end

local function canTouch(frame)
    return not (InCombatLockdown() and frame:IsProtected())
end

local function restore(frame, name)
    local pos = cfg().remember and cfg().pos[name]
    if not pos or not canTouch(frame) then return end
    frame:ClearAllPoints()
    frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
end

local function onMouseDown(frame, button)
    if button ~= "LeftButton" or not canTouch(frame) then return end
    if type(frame.IsMaximized) == "function" and frame:IsMaximized() then return end
    local check = MODIFIERS[cfg().modifier]
    if check and not check() then return end
    frame:StartMoving()
    hooked[frame].moving = true
end

local function onMouseUp(frame)
    local entry = hooked[frame]
    if not entry.moving then return end
    entry.moving = false
    frame:StopMovingOrSizing()
    -- Our own store, not Blizzard's layout-cache: the panel manager would fight it.
    frame:SetUserPlaced(false)
    local point, _, relPoint, x, y = frame:GetPoint()
    cfg().pos[entry.name] = { point, relPoint, x, y }
end

local function hook(name)
    local frame = _G[name]
    if not frame or hooked[frame] or type(frame.HookScript) ~= "function" then return end
    -- A window addon can load in combat (spellbook by key, tested 30.11.2026:
    -- ADDON_ACTION_BLOCKED on PlayerSpellsFrame:SetClampedToScreen). Protected windows are made
    -- movable after combat.
    if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then
        ns.Combat:Defer(hook, name)
        return
    end
    hooked[frame] = { name = name, moving = false }
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:HookScript("OnMouseDown", onMouseDown)
    frame:HookScript("OnMouseUp", onMouseUp)
    frame:HookScript("OnHide", onMouseUp)
    frame:HookScript("OnShow", function(self) restore(self, name) end)
    -- Windows whose head lies on a child frame that takes the mouse (the world map's BorderFrame
    -- sits above the map): a press there moves the window too.
    for _, key in ipairs({ "BorderFrame", "TitleContainer" }) do
        local child = frame[key]
        if ns.Skin.IsWidget(child) and type(child.HookScript) == "function" then
            child:HookScript("OnMouseDown", function(_, button) onMouseDown(frame, button) end)
            child:HookScript("OnMouseUp", function() onMouseUp(frame) end)
        end
    end
end

local function hookAll()
    for _, name in ipairs(NAMES) do hook(name) end
end

-- Blizzard re-anchors every open panel whenever one opens or closes.
local function restoreOpen()
    for frame, entry in pairs(hooked) do
        if frame:IsShown() then restore(frame, entry.name) end
    end
end

function M:Reset()
    wipe(cfg().pos)
    if UpdateUIPanelPositions and not InCombatLockdown() then UpdateUIPanelPositions() end
end

local started = false

function M:OnDisable()
    ns.Debug.Print("WindowMover: Deaktivieren wirkt nach /reload.")
end

function M:OnEnable()
    if started then return end
    started = true
    hookAll()
    -- The layout itself runs in FramePositionDelegate, which is local and forbidden. These globals
    -- drive it through attributes, synchronously, so a post-hook runs after the panels are placed.
    for _, fn in ipairs({ "ShowUIPanel", "HideUIPanel", "UpdateUIPanelPositions" }) do
        if type(_G[fn]) == "function" then hooksecurefunc(fn, restoreOpen) end
    end
    ns.Events:Register("ADDON_LOADED", self, hookAll)
end
