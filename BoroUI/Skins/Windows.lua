local _, ns = ...

-- Every other Blizzard window, through the generic Skin.Window. Owner addons and templates are
-- taken from the Forever client (1.60.1); a window that does not exist on this client is skipped.
-- Each entry is one skin switch (BorometerDB skins.enabled[name]).
local Skin = ns.Skin

local UIPANELS = "Blizzard_UIPanels_Game"

-- { frame name, owner addon, options for Skin.Window }
local WINDOWS = {
    { "FriendsFrame", "Blizzard_FriendsFrame" },
    -- Forever shows friends in SocialUIFrame (Blizzard_SocialUI, tabs on the right side).
    { "SocialUIFrame", "Blizzard_SocialUI", { hide = { "TopFade", "BottomFade" } } },
    { "PVEFrame", "Blizzard_GroupFinder" },
    { "LFGParentFrame", "Blizzard_GroupFinder_VanillaStyle" },
    -- MerchantFrame has its own skin without hooks: Skins/Merchant.lua.
    { "MailFrame", "Blizzard_MailFrame" },
    { "OpenMailFrame", "Blizzard_MailFrame" },
    -- GossipFrame has its own skin without hooks: Skins/Gossip.lua.
    { "QuestFrame", UIPANELS },
    { "QuestLogPopupDetailFrame", UIPANELS },
    -- TradeFrame has its own skin without hooks: Skins/Trade.lua.
    { "BankFrame", UIPANELS, { hide = { "Background" } } },
    { "DressUpFrame", UIPANELS },
    { "ItemTextFrame", UIPANELS },
    { "TabardFrame", UIPANELS },
    { "GuildRegistrarFrame", UIPANELS },
    { "PetitionFrame", UIPANELS },
    { "TaxiFrame", UIPANELS, { keep = { "InsetBg" } } },  -- InsetBg is the flight map itself
    -- LootFrame has its own skin without hooks, window and rows: Skins/Loot.lua.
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
    -- AuctionHouseFrame has its own skin without hooks: Skins/AuctionHouse.lua.
    -- ClassTrainerFrame has its own skin without hooks: Skins/Trainer.lua.
    { "TimeManagerFrame", "Blizzard_TimeManager" },
    { "CalendarFrame", "Blizzard_Calendar" },
    -- InspectFrame has its own skin in the character window's look: Skins/Inspect.lua.
    { "GuildBankFrame", "Blizzard_GuildBankUI" },
    { "ItemSocketingFrame", "Blizzard_ItemSocketingUI" },
    { "RaidParentFrame", "Blizzard_RaidFrame" },
}

local QUEST_WINDOWS = { QuestFrame = true, QuestLogPopupDetailFrame = true, ItemTextFrame = true }

for _, entry in ipairs(WINDOWS) do
    local name, addon, opts = entry[1], entry[2], entry[3]
    Skin:Register(name, addon, function()
        local frame = _G[name]
        if not Skin.IsWidget(frame) then return end
        Skin.Window(frame, opts)
        -- Quest, gossip and book windows: with the dark quest text their background atlases go
        -- (Skins/Look.lua); Blizzard sets them on show, so they are looked for on every show.
        if QUEST_WINDOWS[name] and Skin.HideQuestBackgrounds then
            Skin.HideQuestBackgrounds(frame)
            frame:HookScript("OnShow", function(self) Skin.HideQuestBackgrounds(self) end)
        end
    end)
end

-- The world map has its own skin without hooks: Skins/WorldMap.lua.

-- Game menu (MainMenuFrameTemplate): DialogBorder and the metal header plate. Its buttons
-- (BigRedThreeSliceButtonTemplate: Left/Center/Right) come from a pool that InitButtons refills on
-- every OnShow, so they are styled from a post-hook; pooled buttons are styled once (Skin.Once).
Skin:Register("GameMenuFrame", "Blizzard_GameMenu", function()
    local menu = GameMenuFrame
    if not Skin.IsWidget(menu) then return end
    Skin.Window(menu, { noTitle = true, scan = false })
    local header = menu.Header
    if Skin.IsWidget(header) then
        Skin.Hide(header.LeftBG)
        Skin.Hide(header.RightBG)
        Skin.Hide(header.CenterBG)
        Skin.Font(header.Text, "section", ns.Theme.color.text)
    end
    local function styleButtons(self)
        for _, button in ipairs(type(self.buttons) == "table" and self.buttons or {}) do Skin.Button(button) end
    end
    if type(menu.InitButtons) == "function" then hooksecurefunc(menu, "InitButtons", styleButtons) end
    styleButtons(menu)
end)

-- Dialogs: StaticPopup1..4 share StaticPopupBaseTemplate (BG, Top, Bottom art).
Skin:Register("StaticPopups", "Blizzard_StaticPopup_Game", function()
    for i = 1, 4 do
        local popup = _G["StaticPopup" .. i]
        if Skin.IsWidget(popup) then
            Skin.Window(popup, { noTitle = true, hide = { "BG", "Top", "Bottom" } })
            -- Its buttons (StaticPopupButtonTemplate: red dialog-box textures, no Left/Middle/Right,
            -- so the walk did not know them; wish 30.11.2026) become Borometer buttons.
            local box = popup.ButtonContainer
            for _, b in ipairs(Skin.IsWidget(box) and type(box.Buttons) == "table" and box.Buttons or {}) do
                if Skin.IsWidget(b) then Skin.Button(b) end
            end
            if Skin.IsWidget(popup.ExtraButton) then Skin.Button(popup.ExtraButton) end
            for j = 1, 4 do
                local b = _G["StaticPopup" .. i .. "Button" .. j]
                if Skin.IsWidget(b) then Skin.Button(b) end
            end
        end
    end
end)
