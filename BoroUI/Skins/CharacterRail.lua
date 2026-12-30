local _, ns = ...

-- The mode tabs of Forever's character window: pills in the title band beside the name, a row of words under
-- the window (always in the window style "Plakat"), or Blizzard's picture buttons at the side. They stay Blizzard's buttons: a click runs Blizzard's code.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain  -- false for a "secret value" (data the game hides from addons in combat)
local CS = ns.CharacterSkin
local free = CS.Free

local PILL_H, ROW_H = 20, 26
local CLOSE = 38      -- room of the close button right of the pills
local TITLE_X, TITLE_GAP = 14, 16  -- left edge of the title, gap to the first pill
local NUMBER = 190    -- room of the item level in the head of the style "Plakat"
local NAME_MIN = 40   -- with less room than this for the name the tabs go under the window

local rails = setmetatable({}, { __mode = "k" })  -- holder -> "head" | "top" | "bottom" while its tabs are words
local levels = setmetatable({}, { __mode = "k" })  -- holder -> its own frame level
local LIFT = 200  -- frame levels above the window: over every page that fills it

local function plain(v, fallback) return IsPlain(v) and type(v) == "number" and v or fallback end

-- Inside the window the tabs must lie above its pages, or those take the clicks.
local function lift(holder, win, up)
    if type(holder.GetFrameLevel) ~= "function" then return end
    levels[holder] = levels[holder] or holder:GetFrameLevel()
    local base = up and type(win.GetFrameLevel) == "function" and win:GetFrameLevel()
    if type(base) ~= "number" then return holder:SetFrameLevel(levels[holder]) end
    -- The title strip lies far above the window (Blizzard gives it its own level) and takes the
    -- mouse for dragging: the pills go above it too.
    local head = isWidget(win.TitleContainer) and type(win.TitleContainer.GetFrameLevel) == "function"
        and win.TitleContainer:GetFrameLevel()
    holder:SetFrameLevel(math.max(base + LIFT, plain(head, 0) + 10))
end

-- BoroUI's own title beside the pills: the character's name on every page. Blizzard's title becomes the name
-- of the page ("Player vs. Player"), too long for the room; it only turns invisible.
local own  -- { frame, text }
local function ownTitle(holder, win, room, bare)
    local theirs = isWidget(win.TitleContainer) and win.TitleContainer.TitleText or win.TitleText
    -- bare: the pills fill the whole head, no title at all.
    if isWidget(theirs) then theirs:SetAlpha((room or bare) and 0 or 1) end
    if own then own.frame:SetShown(room ~= nil) end
    if not room then return end
    if not own then
        own = { frame = CreateFrame("Frame", nil, win) }
        own.frame:SetSize(1, 1)
        own.frame:SetPoint("LEFT", win, "TOPLEFT", TITLE_X, -13)  -- the middle of the title band
        own.text = Theme:Display(own.frame, "section", C.text)
        own.text:SetPoint("LEFT", own.frame, "LEFT", 0, 0)
        own.text:SetJustifyH("LEFT")
        CS.OwnTitle = own  -- tests
    end
    if type(holder.GetFrameLevel) == "function" then own.frame:SetFrameLevel(holder:GetFrameLevel()) end
    local entry = CS.Card(win) and CS.Card(win).entry
    if entry then entry.title = own.text end  -- the title size of the page "Fenster" goes to this one
    Skin.TitleFont(own.text, entry)
    -- With rank or title if that fits, else the bare name, cut off at the first pill.
    own.text:SetWidth(0)
    own.text:SetText(UnitPVPName("player"))
    if plain(own.text:GetStringWidth(), room + 1) > room then
        own.text:SetText((UnitName("player")))
        own.text:SetWidth(room)
    end
end

-- Tabs as words in a row. Blizzard lays the tabs out again now and then, so every paint places them.
-- Returns false when the pills do not fit into the title band (window folded to its left half).
-- tight: the folded window. The pills take the whole head: less padding, "PvP" for the long word, no title.
local function words(holder, win, mode, tight)
    local pill = mode == "head"
    local role = Theme:WordRole()
    local height, pad = pill and PILL_H or ROW_H, tight and 6 or pill and 16 or 20
    local total, shown = 0, {}
    for _, tab in ipairs(holder.Tabs) do
        local t = CS.TabState(tab)
        if t and free(tab) then
            if not t.label then
                t.label = Theme:Text(tab, nil, C.dim, role)
                t.label:SetPoint("CENTER", tab, "CENTER", 0, 0)
                t.width, t.height = tab:GetSize()
            end
            local text = tab.tooltipText
            if tight and IsPlain(text) and text == rawget(_G, "PLAYER_V_PLAYER") then text = rawget(_G, "PVP") or "PvP" end
            t.label:SetText(IsPlain(text) and type(text) == "string" and text or "")
            t.wide = plain(t.label:GetStringWidth(), 60) + pad
            if tab:IsShown() then
                shown[#shown + 1] = tab
                total = total + t.wide + (pill and 3 or 2)
            end
        end
    end
    -- Measured with the window, never with Blizzard's title: that one changes from page to page.
    local width = plain(win:GetWidth(), 631)
    local room = pill and width - CLOSE - total - TITLE_X - TITLE_GAP or nil
    local poster = Theme:Poster()
    if poster and not pill then
        if total > width and not tight then return words(holder, win, mode, true) end
        room = ns.CharacterSlots.Rebuilt() and math.max(NAME_MIN, width - TITLE_X - NUMBER) or nil
    elseif tight then
        if room + TITLE_GAP + 8 < 0 then return false end  -- they may start 6 from the left edge
        room = nil
    elseif room and room < NAME_MIN then
        return false
    end
    rails[holder] = mode
    lift(holder, win, pill)
    if win == rawget(_G, "CharacterFrame") then ownTitle(holder, win, room, tight and pill) end
    holder:ClearAllPoints()
    if pill then
        holder:SetPoint("TOPLEFT", win, "TOPRIGHT", -(total + CLOSE), -3)
    elseif mode == "top" then
        holder:SetPoint("TOPLEFT", win, "TOPLEFT", 6, ROW_H + 1)
    else
        holder:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 6, poster and 0 or -3)
    end
    local prev
    for _, tab in ipairs(shown) do
        local t = CS.TabState(tab)
        t.label:Show()
        -- Gold marks the choice: the pill's ring and word, or the line under the word.
        local _, pillInk = Skin.PillPaint(t.base, (pill or poster) and t.chosen)
        local ink = (pill or poster) and C[pillInk] or (t.chosen and C.text or C.dim)
        t.label:SetTextColor(ink[1], ink[2], ink[3], 1)
        Skin.Hide(tab.Icon)
        tab:SetSize(t.wide, height)
        t.mark:ClearAllPoints()
        t.mark:SetSize(16, 2)
        t.mark:SetPoint("BOTTOM", tab, "BOTTOM", 0, 3)
        if pill or poster then t.mark:Hide() end
        tab:ClearAllPoints()
        if prev then tab:SetPoint("LEFT", prev, "RIGHT", pill and 3 or 2, 0) else tab:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0) end
        prev = tab
    end
    return true
end

-- Back to Blizzard's places at the side.
local function side(holder, win)
    rails[holder] = nil
    lift(holder, win, false)
    if win == rawget(_G, "CharacterFrame") then ownTitle(holder, win, nil) end
    holder:ClearAllPoints()
    holder:SetPoint("TOPLEFT", win, "TOPRIGHT", 0, -30)
    local prev
    for _, tab in ipairs(holder.Tabs) do
        local t = CS.TabState(tab)
        if t and t.label and free(tab) then
            t.label:Hide()
            Skin.PillPaint(t.base, false)
            if isWidget(tab.Icon) then tab.Icon:SetAlpha(1) end
            if type(t.width) == "number" and type(t.height) == "number" then tab:SetSize(t.width, t.height) end
            t.mark:ClearAllPoints()
            t.mark:SetSize(3, 16)
            t.mark:SetPoint("LEFT", tab, "LEFT", 1, 0)  -- where Skin.RailTab puts it
            if tab:IsShown() then
                tab:ClearAllPoints()
                if prev then tab:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -2) else tab:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0) end
                prev = tab
            end
        end
    end
end

function CS.Rail(holder, win)
    if not isWidget(holder) or type(holder.Tabs) ~= "table" then return end
    for _, tab in ipairs(holder.Tabs) do CS.SideTab(tab) end
    if not (isWidget(win) and free(holder)) then return end
    -- The rebuilt character window carries its tabs as pills in the head, as long as they fit there.
    local pills = ns.CharacterSlots.Rebuilt() and win == rawget(_G, "CharacterFrame")
    if pills and Theme:Poster() then return words(holder, win, "bottom") end
    if pills and (words(holder, win, "head") or words(holder, win, "head", true)) then return end
    if pills then
        -- Even the tight pills do not fit (a long language): the tabs stand right above the window.
        words(holder, win, "top")
    elseif ns.CharacterSlots.Config().tabs == "bottom" then
        words(holder, win, "bottom")
    elseif rails[holder] then
        side(holder, win)
    end
end
function CS.RailMode(holder) return rails[holder] end  -- tests
