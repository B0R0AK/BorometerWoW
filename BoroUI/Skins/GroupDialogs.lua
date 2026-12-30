local _, ns = ...

-- The small group dialogs: ready check, role poll, and the group finder's role check and "dungeon ready".
-- Art is hidden by alpha, plates are BoroUI's own; no field is written and no script replaced.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local GD = {}
ns.GroupDialogSkin = GD

local plates = setmetatable({}, { __mode = "k" })  -- dialog -> plate

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end
local function g(name) return rawget(_G, name) end

-- The dialog's own border goes, an opaque plate takes its place.
local function card(f, hide)
    if not usable(f) or plates[f] then return plates[f] end
    Skin.Hide(f.Border)
    Skin.Hide(f.NineSlice)
    Skin.Hide(f.Bg)
    for _, key in ipairs(hide or {}) do Skin.Hide(f[key]) end
    plates[f] = Theme:Plate(f, { radius = R.popover, grad = Theme.grad.surfTip, alpha = 1, ring = C.hairStrong,
        lit = true, keepRing = true, window = true })
    return plates[f]
end

local function button(b, hot)
    if usable(b) then Skin.Button(b, hot) end
end

-- The first font string of a frame (the nameless headline of Blizzard's dialogs).
local scratch = {}
local function headline(f)
    if not usable(f) or type(f.GetRegions) ~= "function" then return end
    local n = Skin.Collect(scratch, f:GetRegions())
    for i = 1, n do
        local r = scratch[i]
        if isWidget(r) and type(r.IsObjectType) == "function" and r:IsObjectType("FontString") then return r end
    end
end

function GD.ReadyCheck()
    local f = g("ReadyCheckListenerFrame")
    if not usable(f) or plates[f] then return end
    -- The portrait of the asker sits on the old frame's corner; the text names them.
    card(f, { "PortraitContainer" })
    local title = usable(f.TitleContainer) and f.TitleContainer.TitleText
    Skin.Font(title, "headline", C.text)
    Skin.Font(f.Text, "body", C.inkSoft)
    button(f.YesButton, true)
    button(f.NoButton, false)
end

function GD.RolePoll()
    local f = g("RolePollPopup")
    if not usable(f) or plates[f] then return end
    card(f)
    Skin.Font(headline(f), "headline", C.text)
    Skin.CloseButton(f.CloseButton)
    button(f.acceptButton, true)
end

function GD.RoleCheck()
    local f = g("LFDRoleCheckPopup")
    if not usable(f) or plates[f] then return end
    card(f)
    Skin.Font(f.Text, "headline", C.text)
    button(g("LFDRoleCheckPopupAcceptButton"), true)
    button(g("LFDRoleCheckPopupDeclineButton"), false)
    Skin.Font(g("LFDRoleCheckPopupDescriptionText"), "label", C.inkSoft)
end

function GD.DungeonReady()
    local f = g("LFGDungeonReadyDialog")
    if usable(f) and not plates[f] then
        -- The picture of the dungeon stays; it lies over the plate.
        card(f)
        Skin.Tint(f.bottomArt, C.hairStrong, true)
        Skin.Font(f.label, "headline", C.text)
        Skin.Font(g("LFGDungeonReadyDialogYourRoleDescription"), "hint", C.dim)
        Skin.Font(g("LFGDungeonReadyDialogRoleLabel"), "headline", C.gold)
        local info = f.instanceInfo
        if usable(info) then
            Skin.Font(info.name, "section", C.text)
            Skin.Font(info.statusText, "label", C.inkSoft)
            Skin.Tint(info.underline, C.hairStrong, true)
        end
        Skin.Font(g("LFGDungeonReadyDialogRewardsFrameLabel"), "hint", C.dim)
        Skin.CloseButton(g("LFGDungeonReadyDialogCloseButton"))
        button(f.enterButton, true)
        button(f.leaveButton, false)
    end
    local s = g("LFGDungeonReadyStatus")
    if usable(s) and not plates[s] then
        card(s)
        Skin.Font(g("LFGDungeonReadyStatusLabel"), "headline", C.text)
        Skin.CloseButton(g("LFGDungeonReadyStatusCloseButton"))
    end
end

function GD.Plate(f) return plates[f] end  -- tests

Skin:Register("GroupDialogs", nil, function()
    GD.ReadyCheck()
    GD.RolePoll()
end)

Skin:Register("FinderDialogs", "Blizzard_GroupFinder", function()
    GD.RoleCheck()
    GD.DungeonReady()
end)
