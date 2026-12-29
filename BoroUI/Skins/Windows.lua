local _, ns = ...

-- Every other Blizzard window, through the generic Skin.Window; one skin switch per entry.
local Skin = ns.Skin

local UIPANELS = "Blizzard_UIPanels_Game"

-- { frame name, owner addon, options for Skin.Window }
local WINDOWS = {
    -- Forever shows friends in FriendsFrame; its rows are dressed in Skins/Friends.lua.
    { "FriendsFrame", "Blizzard_FriendsFrame" },
    -- Retail's newer friends window (Blizzard_SocialUI does not load on Forever).
    { "SocialUIFrame", "Blizzard_SocialUI", { hide = { "TopFade", "BottomFade" } } },
    { "PVEFrame", "Blizzard_GroupFinder" },
    -- Forever's group finder (LFGParentFrame) has its own skin without hooks: Skins/GroupFinder.lua.
    -- Merchant, mail, gossip and the quest dialog have their own skins.
    -- Quest log popup, trade and bank have their own skins.
    { "DressUpFrame", UIPANELS },
    { "ItemTextFrame", UIPANELS },
    { "TabardFrame", UIPANELS },
    { "GuildRegistrarFrame", UIPANELS },
    { "PetitionFrame", UIPANELS },
    { "TaxiFrame", UIPANELS, { keep = { "InsetBg" } } },  -- InsetBg is the flight map itself
    -- Not here: LootFrame. BoroUI shows its own loot window instead (Modules/Loot).
    { "AddonList", "Blizzard_AddOnList" },
    { "ChatConfigFrame", "Blizzard_ChatFrame" },
    { "ChannelFrame", "Blizzard_Channels" },  -- "Chat Channels", from the chat's channel button
    { "HelpFrame", "Blizzard_HelpFrame" },
    { "SettingsPanel", "Blizzard_Settings_Shared" },
    { "CommunitiesFrame", "Blizzard_Communities" },
    { "CollectionsJournal", "Blizzard_Collections" },
    { "EncounterJournal", "Blizzard_EncounterJournal" },
    { "AchievementFrame", "Blizzard_AchievementUI" },
    -- Retail's standalone book; Forever has none (the overview is a page of ProfessionsFrame).
    { "ProfessionsBookFrame", "Blizzard_ProfessionsBook" },
    -- ProfessionsFrame has its own skin without hooks: Skins/Professions.lua.
    { "MacroFrame", "Blizzard_MacroUI" },
    -- Auction house and trainer have their own skins.
    { "TimeManagerFrame", "Blizzard_TimeManager" },
    { "CalendarFrame", "Blizzard_Calendar" },
    -- Inspect and guild bank have their own skins.
    { "ItemSocketingFrame", "Blizzard_ItemSocketingUI" },
    { "RaidParentFrame", "Blizzard_RaidFrame" },
}

for _, entry in ipairs(WINDOWS) do
    local name, addon, opts = entry[1], entry[2], entry[3]
    Skin:Register(name, addon, function()
        local frame = _G[name]
        if not Skin.IsWidget(frame) then return end
        Skin.Window(frame, opts)
        -- The guild charter: Blizzard's heads are made for parchment (dark shadow), its picture hangs over the corner.
        if name == "PetitionFrame" then
            for _, key in ipairs({ "CharterTitle", "MasterTitle", "MemberTitle" }) do
                local fs = _G["PetitionFrame" .. key]
                Skin.Font(fs, "headline")
                if Skin.IsWidget(fs) and fs.SetShadowOffset then fs:SetShadowOffset(0, 0) end
            end
            Skin.Hide(_G.PetitionFramePortrait)
        end
        -- The book window: with the dark quest text their backgrounds go, on every show.
        if name == "ItemTextFrame" and Skin.HideQuestBackgrounds then
            Skin.HideQuestBackgrounds(frame)
            frame:HookScript("OnShow", function(self) Skin.HideQuestBackgrounds(self) end)
        end
    end)
end

-- The world map has its own skin without hooks: Skins/WorldMap.lua.

-- The game menu has its own skin: Skins/GameMenu.lua.

-- The dialogs StaticPopup1..4 have their own skin without hooks: Skins/Popups.lua.
