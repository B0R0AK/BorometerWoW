local _, ns = ...

-- Every other Blizzard window, through the generic Skin.Window. Owner addons and templates are
-- taken from the Forever client (1.60.1); a window that does not exist on this client is skipped.
-- Each entry is one skin switch (BorometerDB skins.enabled[name]).
local Skin = ns.Skin

local UIPANELS = "Blizzard_UIPanels_Game"

-- { frame name, owner addon, options for Skin.Window }
local WINDOWS = {
    { "FriendsFrame", "Blizzard_FriendsFrame" },
    { "PVEFrame", "Blizzard_GroupFinder" },
    { "LFGParentFrame", "Blizzard_GroupFinder_VanillaStyle" },
    { "MerchantFrame", UIPANELS },
    { "MailFrame", "Blizzard_MailFrame" },
    { "OpenMailFrame", "Blizzard_MailFrame" },
    { "GossipFrame", UIPANELS },
    { "QuestFrame", UIPANELS },
    { "QuestLogPopupDetailFrame", UIPANELS },
    { "TradeFrame", UIPANELS },
    { "BankFrame", UIPANELS, { hide = { "Background" } } },
    { "DressUpFrame", UIPANELS },
    { "ItemTextFrame", UIPANELS },
    { "TabardFrame", UIPANELS },
    { "GuildRegistrarFrame", UIPANELS },
    { "PetitionFrame", UIPANELS },
    { "TaxiFrame", UIPANELS },
    { "LootFrame", UIPANELS },
    { "AddonList", "Blizzard_AddOnList" },
    { "ChatConfigFrame", "Blizzard_ChatFrame" },
    { "HelpFrame", "Blizzard_HelpFrame" },
    { "GameMenuFrame", "Blizzard_GameMenu", { noTitle = true } },
    { "SettingsPanel", "Blizzard_Settings_Shared" },
    { "CommunitiesFrame", "Blizzard_Communities" },
    { "CollectionsJournal", "Blizzard_Collections" },
    { "EncounterJournal", "Blizzard_EncounterJournal" },
    { "AchievementFrame", "Blizzard_AchievementUI" },
    { "ProfessionsBookFrame", "Blizzard_ProfessionsBook" },
    { "ProfessionsFrame", "Blizzard_Professions" },
    { "MacroFrame", "Blizzard_MacroUI" },
    { "AuctionHouseFrame", "Blizzard_AuctionHouseUI" },
    { "ClassTrainerFrame", "Blizzard_TrainerUI" },
    { "TimeManagerFrame", "Blizzard_TimeManager" },
    { "CalendarFrame", "Blizzard_Calendar" },
    { "InspectFrame", "Blizzard_InspectUI" },
    { "GuildBankFrame", "Blizzard_GuildBankUI" },
    { "ItemSocketingFrame", "Blizzard_ItemSocketingUI" },
    { "RaidParentFrame", "Blizzard_RaidFrame" },
}

for _, entry in ipairs(WINDOWS) do
    local name, addon, opts = entry[1], entry[2], entry[3]
    Skin:Register(name, addon, function()
        local frame = _G[name]
        if Skin.IsWidget(frame) then Skin.Window(frame, opts) end
    end)
end

-- World map: the border frame (PortraitFrameTemplateMinimizable) lies over the map at HIGH strata,
-- so it only gets edge and title strip, no fill.
Skin:Register("WorldMap", "Blizzard_WorldMap", function()
    local border = WorldMapFrame and WorldMapFrame.BorderFrame
    if Skin.IsWidget(border) then Skin.Window(border, { fillAlpha = 0, scan = false }) end
end)

-- Dialogs: StaticPopup1..4 share StaticPopupBaseTemplate (BG, Top, Bottom art).
Skin:Register("StaticPopups", "Blizzard_StaticPopup_Game", function()
    for i = 1, 4 do
        local popup = _G["StaticPopup" .. i]
        if Skin.IsWidget(popup) then
            Skin.Window(popup, { noTitle = true, hide = { "BG", "Top", "Bottom" } })
        end
    end
end)
