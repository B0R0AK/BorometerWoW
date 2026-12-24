local _, ns = ...

-- The rows of the friends list: flat instead of coloured stripes, names in class colour, offline names dim.
-- The window around them is dressed by the generic window skin (Skins/Windows.lua, "FriendsFrame").
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local FL = {}
ns.FriendsSkin = FL

-- "Mage" (in the player's language) -> "MAGE", the key of the class colours.
local tokens
local function classColor(className)
    -- A secret value (hidden from addons in combat) must not be used as a table key.
    if not ns.IsPlain(className) or type(className) ~= "string" then return nil end
    if not tokens then
        tokens = {}
        for token, name in pairs(rawget(_G, "LOCALIZED_CLASS_NAMES_MALE") or {}) do tokens[name] = token end
        for token, name in pairs(rawget(_G, "LOCALIZED_CLASS_NAMES_FEMALE") or {}) do tokens[name] = token end
    end
    local colors = rawget(_G, "RAID_CLASS_COLORS")
    return colors and tokens[className] and colors[tokens[className]]
end

-- The state as the name of its sign; nil when one of the answers is a secret value.
local function stateOf(online, away, gameAway, busy, gameBusy)
    if ns.IsSecret(online) or ns.IsSecret(away) or ns.IsSecret(gameAway) or ns.IsSecret(busy) or ns.IsSecret(gameBusy) then
        return nil
    end
    return not online and "offline" or (away or gameAway) and "away" or (busy or gameBusy) and "busy" or "online"
end

-- Is this friend online, which class do they play, and which sign fits? Asked from the game, like Blizzard's row does.
local function friend(button)
    if button.buttonType == rawget(_G, "FRIENDS_BUTTON_TYPE_WOW") then
        local info = C_FriendList.GetFriendInfoByIndex(button.id)
        if info then return info.connected, info.className, stateOf(info.connected, info.afk, nil, info.dnd) end
    elseif button.buttonType == rawget(_G, "FRIENDS_BUTTON_TYPE_BNET") then
        local account = C_BattleNet.GetFriendAccountInfo(button.id)
        local game = account and account.gameAccountInfo
        if game then
            return game.isOnline, game.className,
                stateOf(game.isOnline, account.isAFK, game.isGameAFK, account.isDND, game.isGameBusy)
        end
    end
end

-- BoroUI's face at the size the text has now.
local function face(fs, file)
    if not isWidget(fs) or type(fs.GetFont) ~= "function" then return end
    local _, size = fs:GetFont()
    if type(size) ~= "number" or size <= 0 then size = Theme.fs.sm end
    fs:SetFont(file, size, Theme:Flags(""))
end
FL.Face = face

local done = setmetatable({}, { __mode = "k" })  -- rows dressed once (weak keys: no leak)

-- The status sign: BoroUI's picture over Blizzard's, which stays in the row, invisible.
local STATUS_INK = { online = C.pos, away = C.amber, busy = C.neg, offline = C.dimmer }
local signs = setmetatable({}, { __mode = "k" })  -- row -> BoroUI's texture
local function status(button, state)
    if not isWidget(button.status) then return end
    button.status:SetAlpha(state and 0 or 1)
    local sign = signs[button]
    if not sign then
        sign = button:CreateTexture(nil, "ARTWORK")
        sign:SetSize(14, 14)
        sign:SetPoint("CENTER", button.status, "CENTER", 0, 0)
        signs[button] = sign
    end
    sign:SetShown(state ~= nil)
    if not state then return end
    sign:SetTexture(Skin.SignFile(state))
    Skin.Tint(sign, STATUS_INK[state])
end
function FL.SignOf(button) return signs[button] end  -- tests

-- Runs after Blizzard filled a row; Blizzard sets colours on every fill, so ours are set again each time.
function FL.Row(button)
    if not isWidget(button) or not isWidget(button.name) then return end
    if not done[button] then
        done[button] = true
        Skin.Hide(button.background)  -- the blue, tan or grey stripe
        face(button.name, Theme.bodyBold)
        face(button.info, Theme.body)
        -- The invite button: its faction art in quiet grey.
        local pass = button.travelPassButton
        if isWidget(pass) then
            Skin.Tint(pass.NormalTexture, C.dim, true)
            Skin.Tint(pass.PushedTexture, C.text, true)
            Skin.Tint(pass.DisabledTexture, C.dimmer, true)
        end
    end
    local online, className, state = friend(button)
    status(button, state)
    local ink = C.dim
    if ns.IsPlain(online) and online then
        local cc = classColor(className)
        ink = cc and { cc.r, cc.g, cc.b } or C.text
    end
    button.name:SetTextColor(ink[1], ink[2], ink[3], 1)
    if isWidget(button.info) then button.info:SetTextColor(C.dim[1], C.dim[2], C.dim[3], 1) end
end

-- The bar with the BattleTag: Blizzard's blue plate becomes a dark field.
local function tagBar()
    local bar = rawget(_G, "FriendsFrameBattlenetFrame")
    if not isWidget(bar) or done[bar] then return end
    done[bar] = true
    Skin.StripTextures(bar)
    Skin.Field(bar)
    Skin.Font(bar.Tag, "labelBold", C.text)
end

Skin:Register("FriendsList", "Blizzard_FriendsFrame", function()
    if type(rawget(_G, "FriendsFrame_UpdateFriendButton")) ~= "function" then return end
    -- A hook: our function runs after Blizzard's, without replacing it.
    hooksecurefunc("FriendsFrame_UpdateFriendButton", function(button)
        ns.Debug.Guard("Skin:FriendsList", FL.Row, button)
    end)
    Skin.Hide(rawget(_G, "FriendsFrameIcon"))  -- the Battle.net portrait in the corner
    tagBar()
end)
