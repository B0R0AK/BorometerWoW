local _, ns = ...

-- A profile per specialization: when the active specialization asks for another profile than the
-- one loaded, this character is pointed at it and a window offers to reload. A profile only takes
-- effect after a reload, so nothing changes in the middle of play.
local SP = {}
ns.SpecProfile = SP
local Config = ns.Config

local loaded  -- the profile (its table) this session runs on
local ask     -- the reload window, while one was shown

function SP.Follow()
    -- The table, not the name: a renamed profile is still the one that runs.
    local all = BorometerDB.profiles
    loaded = loaded or all[Config:ProfileName()]
    local want = Config:SpecWants()
    if not want or want == Config:ProfileName() then return end
    Config:UseProfile(want)
    if all[want] == loaded then
        -- Switched back before reloading: the right profile is already running.
        if ask then ask:Hide() end
    elseif ns.UI and ns.UI.AskReload then
        ask = ns.UI.AskReload(ns.L("Für diese Spezialisierung ist das Profil „%s“ eingestellt. Damit es wirkt, muss die Oberfläche neu geladen werden."):format(want))
    end
end

-- A frame of its own: an event one client does not know must not break the others.
local frame = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED" }) do
    pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, unit)
    -- The Retail event comes for every group member.
    if event == "PLAYER_SPECIALIZATION_CHANGED" and unit ~= "player" then return end
    ns.Spec.Forget()
    ns.Debug.Guard("SpecProfile", SP.Follow)
end)
SP._frame = frame  -- tests
