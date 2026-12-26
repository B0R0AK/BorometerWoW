local _, ns = ...

-- Makes Blizzard windows draggable and (optionally) remembers where they were left.
local M = ns:NewModule("WindowMover")

ns.Config:Register("windows", { remember = true, modifier = "none", pos = {} })

-- Frames that exist in the Forever client (UIPanelWindows).
local NAMES = {
    "CharacterFrame", "PlayerSpellsFrame", "FriendsFrame", "PVEFrame", "MerchantFrame",
    "MailFrame", "GossipFrame", "QuestFrame", "QuestLogPopupDetailFrame", "TradeFrame",
    "BankFrame", "DressUpFrame", "ItemTextFrame", "TabardFrame", "GuildRegistrarFrame",
    "PetitionFrame", "TaxiFrame", "AddonList", "ChatConfigFrame", "HelpFrame",
    "CommunitiesFrame", "CollectionsJournal", "EncounterJournal", "AchievementFrame",
    "ProfessionsBookFrame", "ProfessionsFrame", "MacroFrame", "AuctionHouseFrame",
    "ClassTrainerFrame", "TimeManagerFrame", "CalendarFrame", "InspectFrame", "GuildBankFrame",
    "ItemSocketingFrame", "PVPUIFrame", "RaidParentFrame",
    -- Not here: LootFrame. Edit Mode places it and switches moving off.
    -- The world map.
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
    -- A maximised window (world map) keeps Blizzard's place.
    if type(frame.IsMaximized) == "function" and frame:IsMaximized() then return end
    frame:ClearAllPoints()
    frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
end

local function onMouseDown(frame, button)
    if button ~= "LeftButton" or not canTouch(frame) then return end
    if type(frame.IsMaximized) == "function" and frame:IsMaximized() then return end
    local check = MODIFIERS[cfg().modifier]
    if check and not check() then return end
    -- The game can switch moving off again (Edit Mode windows); StartMoving would raise an error then.
    if not frame:IsMovable() then return end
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
    -- A window addon can load in combat. Protected windows are made movable after combat.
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
    -- Windows whose head lies on a child frame: a press on that title bar moves the window too.
    local heads = { frame.TitleContainer }
    if ns.Skin.IsWidget(frame.BorderFrame) then heads[#heads + 1] = frame.BorderFrame.TitleContainer end
    for _, child in ipairs(heads) do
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
    ns.Config:Backup("vor: Fensterplätze löschen")
    wipe(cfg().pos)
    if UpdateUIPanelPositions and not InCombatLockdown() then UpdateUIPanelPositions() end
end

local started = false

function M:OnDisable()
    ns.Debug.Print("WindowMover: Ausschalten wirkt nach /reload.")
end

function M:OnEnable()
    if started then return end
    started = true
    hookAll()
    -- The layout itself runs in FramePositionDelegate, which is local and forbidden.
    for _, fn in ipairs({ "ShowUIPanel", "HideUIPanel", "UpdateUIPanelPositions" }) do
        if type(_G[fn]) == "function" then hooksecurefunc(fn, restoreOpen) end
    end
    ns.Events:Register("ADDON_LOADED", self, hookAll)
end
