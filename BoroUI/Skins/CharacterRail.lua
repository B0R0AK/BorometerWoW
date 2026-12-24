local _, ns = ...

-- The mode tabs of Forever's character window: pills in the title band, a row of words under the window,
-- or Blizzard's picture buttons at the side. They stay Blizzard's own buttons, so a click runs Blizzard's code.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain  -- false for a "secret value" (data the game hides from addons in combat)
local CS = ns.CharacterSkin
local free = CS.Free

local PILL_H, ROW_H = 20, 26
local CLOSE = 38      -- room of the close button right of the pills
local TITLE_PAD = 30  -- left edge of the title plus the gap to the first pill

local rails = setmetatable({}, { __mode = "k" })  -- holder -> "head" | "bottom" while its tabs are words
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


-- Tabs as words in a row. Blizzard lays the tabs out again now and then, so every paint places them.
-- Returns false when the pills do not fit beside the title.
local function words(holder, win, mode)
    local pill = mode == "head"
    local height, pad = pill and PILL_H or ROW_H, pill and 16 or 20
    local total, shown = 0, {}
    for _, tab in ipairs(holder.Tabs) do
        local t = CS.TabState(tab)
        if t and free(tab) then
            if not t.label then
                t.label = Theme:Text(tab, nil, C.dim, "label")
                t.label:SetPoint("CENTER", tab, "CENTER", 0, 0)
                t.width, t.height = tab:GetSize()
            end
            local text = tab.tooltipText
            t.label:SetText(IsPlain(text) and type(text) == "string" and text or "")
            t.wide = plain(t.label:GetStringWidth(), 60) + pad
            if tab:IsShown() then
                shown[#shown + 1] = tab
                total = total + t.wide + (pill and 3 or 2)
            end
        end
    end
    if pill then
        local title = isWidget(win.TitleContainer) and win.TitleContainer.TitleText or win.TitleText
        local name = isWidget(title) and plain(title:GetStringWidth(), 120) or 120
        if TITLE_PAD + name + total + CLOSE > plain(win:GetWidth(), 631) then return false end
    end
    rails[holder] = mode
    lift(holder, win, pill)
    holder:ClearAllPoints()
    if pill then
        holder:SetPoint("TOPLEFT", win, "TOPRIGHT", -(total + CLOSE), -3)
    else
        holder:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 6, -3)
    end
    local prev
    for _, tab in ipairs(shown) do
        local t = CS.TabState(tab)
        t.label:Show()
        -- Gold marks the choice: the pill's ring and word, or the line under the word.
        local _, pillInk = Skin.PillPaint(t.base, pill and t.chosen)
        local ink = pill and C[pillInk] or (t.chosen and C.text or C.dim)
        t.label:SetTextColor(ink[1], ink[2], ink[3], 1)
        Skin.Hide(tab.Icon)
        tab:SetSize(t.wide, height)
        t.mark:ClearAllPoints()
        t.mark:SetSize(16, 2)
        t.mark:SetPoint("BOTTOM", tab, "BOTTOM", 0, 3)
        if pill then t.mark:Hide() end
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
    if pills and words(holder, win, "head") then return end
    if pills or ns.CharacterSlots.Config().tabs == "bottom" then
        words(holder, win, "bottom")
    elseif rails[holder] then
        side(holder, win)
    end
end
function CS.RailMode(holder) return rails[holder] end  -- tests
