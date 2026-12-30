local _, ns = ...

-- Copying from the chat: BoroUI's own window with the last lines as markable text.
-- Secret lines (chat lockdown): every line is tested with issecretvalue BEFORE anything else; a secret never reaches
-- a string function, a list or the edit box. Protected lines are caught up by lineID once the client allows it.
-- Nothing of the chat is touched: no hook, no AddMessage, no filter, no field.
local Theme = ns.Theme
local C = Theme.color
local L = ns.L

local P = {}
ns.ChatCopy = P

P.MIN, P.MAX, P.DEFAULT = 50, 1000, 200
local W, H, HEAD, PAD = 640, 440, 30, 14

local function cfg() return ns.Config:Get("chatskin") end
local function isWidget(o) return ns.Skin.IsWidget(o) end

-- How many lines the window shows, within 50 - 1000.
function P.Count(n)
    n = tonumber(n) or tonumber(cfg().copyLines) or P.DEFAULT
    return math.max(P.MIN, math.min(P.MAX, math.floor(n)))
end

-- Plain text from a chat line's markup. Only ever called with a plain string.
function P.Clean(text)
    text = text:gsub("||", "\1")                      -- an escaped bar stays a bar
    text = text:gsub("|T.-|t", ""):gsub("|A.-|a", "")  -- textures and atlases
    text = text:gsub("|K.-|k", L("[Battle.net-Name]")) -- Battle.net names are shown by the client only
    text = text:gsub("|H.-|h(.-)|h", "%1")             -- hyperlinks: what the chat shows
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", "")
    text = text:gsub("|n", " ")
    return (text:gsub("\1", "|"))
end

-- The lineID of a stored chat message, or nil. Blizzard's payload table is only read.
local function lineID(args)
    if ns.IsSecret(args) or type(args) ~= "table" then return nil end
    if issecrettable and issecrettable(args) then return nil end
    if canaccesstable and not canaccesstable(args) then return nil end
    local ok, id = pcall(rawget, args, 11)
    if ok and ns.IsPlain(id) and type(id) == "number" then return id end
end

-- Raw sender and text of a protected line, once the client hands them out.
local function catchUp(id)
    local api = rawget(_G, "C_ChatInfo")
    if not (id and type(api) == "table" and type(api.GetChatLineText) == "function") then return nil end
    local ok, text = pcall(api.GetChatLineText, id)
    if not (ok and ns.IsPlain(text)) or type(text) ~= "string" or text == "" then return nil end
    local out = P.Clean(text)
    if type(api.GetChatLineSenderName) == "function" then
        local ok2, name = pcall(api.GetChatLineSenderName, id)
        if ok2 and ns.IsPlain(name) and type(name) == "string" and name ~= "" then out = name .. ": " .. out end
    end
    return L("[ohne Kanal]") .. " " .. out
end

-- The last `n` lines of `cf`, oldest first, and the number of placeholders. A secret never gets into the list.
function P.Lines(cf, n)
    local out, hidden = {}, 0
    if not (isWidget(cf) and type(cf.GetNumMessages) == "function" and type(cf.GetMessageInfo) == "function") then
        return out, hidden
    end
    local ok, total = pcall(cf.GetNumMessages, cf)
    if not (ok and ns.IsPlain(total)) or type(total) ~= "number" then return out, hidden end
    for i = math.max(1, total - P.Count(n) + 1), total do
        local got, text, _, _, _, _, _, _, _, args = pcall(cf.GetMessageInfo, cf, i)
        local line
        if not got then
            line = nil
        elseif ns.IsSecret(text) then
            line = catchUp(lineID(args))
        elseif type(text) == "string" then
            line = P.Clean(text)
        end
        if not line then
            line = L("[geschützte Zeile]")
            hidden = hidden + 1
        end
        out[#out + 1] = line
    end
    return out, hidden
end

-- The chat window in front: the dock's selected tab, else the main window.
function P.Active()
    for _, k in ipairs({ "SELECTED_CHAT_FRAME", "DEFAULT_CHAT_FRAME", "ChatFrame1" }) do
        local cf = rawget(_G, k)
        if isWidget(cf) and type(cf.GetNumMessages) == "function" then return cf end
    end
end

-- Window -----------------------------------------------------------------------------------------
local win
local function build()
    local UI = ns.UI
    -- Named, so Escape closes it (UISpecialFrames needs a global name).
    win = CreateFrame("Frame", "BoroUIChatCopy", UIParent)
    win:SetSize(W, H)
    win:SetPoint("CENTER")
    win:SetFrameStrata("FULLSCREEN_DIALOG")  -- above BoroUI's settings window (FULLSCREEN)
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:Hide()
    Theme:Plate(win, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, keepRing = true,
        lit = true, window = true })
    local band = CreateFrame("Frame", nil, win)
    band:SetPoint("TOPLEFT", 1, -1)
    band:SetPoint("TOPRIGHT", -1, -1)
    band:SetHeight(HEAD)
    band:EnableMouse(true)
    band:RegisterForDrag("LeftButton")
    band:SetScript("OnDragStart", function() win:StartMoving() end)
    band:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
    win.title = Theme:Display(band, "headline", C.text)
    win.title:SetPoint("LEFT", PAD, 0)
    win.title:SetText(L("Chat kopieren"))
    if not Theme:OwnHead(win, win, HEAD + 1, win.title, PAD) then
        Theme:Plate(win, { anchor = band, fill = C.pitch, alpha = 0.45, ring = false, base = 3 })
        Theme:Hairline(win, band, "bottom", C.hair)
    end
    win.close = UI.Glyph(band, "×", function() win:Hide() end)
    win.close:SetPoint("RIGHT", -4, 0)

    win.hint = Theme:Text(win, nil, C.dim, "hint")
    win.hint:SetPoint("TOPLEFT", PAD, -(HEAD + 10))
    win.hint:SetPoint("RIGHT", win, "RIGHT", -PAD, 0)
    win.hint:SetJustifyH("LEFT")
    win.hint:SetText(L("Strg+A markiert alles, Strg+C kopiert. Esc schließt."))

    win.area = UI.TextArea(win, W - 2 * PAD, H - HEAD - 34 - 46)
    win.area:SetPoint("TOPLEFT", PAD, -(HEAD + 34))
    win.area.box:SetScript("OnEscapePressed", function() win:Hide() end)

    win.refresh = UI.Button(win, "Aktualisieren", 130, function() P.Fill() end)
    win.refresh:SetPoint("BOTTOMLEFT", PAD, 12)
    win.all = UI.Button(win, "Alles markieren", 130, function()
        win.area.box:SetFocus()
        win.area.box:HighlightText()
    end)
    win.all:SetPoint("LEFT", win.refresh, "RIGHT", 8, 0)
    win.status = Theme:Text(win, nil, C.dim, "hint")
    win.status:SetPoint("LEFT", win.all, "RIGHT", 12, 0)
    win.status:SetPoint("RIGHT", win, "RIGHT", -PAD, 0)
    win.status:SetJustifyH("LEFT")
    win.status:SetWordWrap(true)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BoroUIChatCopy") end
end

-- Reads the chat again and shows it, newest line in view.
function P.Fill()
    if not win then return end
    local lines, hidden = P.Lines(win.source, win.count)
    win.lines, win.hidden = lines, hidden
    -- Only plain strings are in `lines`, so join and SetText are safe in a lockdown.
    win.area:SetText(table.concat(lines, "\n"))
    local status = L("%d Zeilen"):format(#lines)
    if hidden > 0 then
        status = status .. " · " .. L("%d geschützt: nach dem Kampf oder der Sperre „Aktualisieren“ holt sie nach (ohne Kanal)"):format(hidden)
    end
    win.status:SetText(status)
    local scroll = win.area.box:GetParent()
    C_Timer.After(0, function()
        if not (win:IsShown() and isWidget(scroll) and type(scroll.GetVerticalScrollRange) == "function") then return end
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        local range = scroll:GetVerticalScrollRange()
        if type(range) == "number" then scroll:SetVerticalScroll(range) end
    end)
end

-- Opens the window with the lines of `cf` (default: the window in front).
function P.Open(cf, n)
    cf = cf or P.Active()
    if not cf then
        ns.Debug.Print("Kein Chatfenster gefunden.")
        return
    end
    if not win then build() end
    win.source, win.count = cf, n and P.Count(n) or nil
    win.title:SetText(L("Chat kopieren"))
    win.refresh:Show()
    win:Show()
    win:Raise()
    P.Fill()
    return win
end

-- Any other text in the same window (/boro status). Plain text only.
function P.ShowText(title, text)
    if not win then build() end
    win.source = nil
    win.title:SetText(title)
    win.refresh:Hide()
    win.status:SetText("")
    win.area:SetText(text)
    win:Show()
    win:Raise()
    return win
end

-- /boro copy [n]
function P.Command(n)
    return P.Open(nil, tonumber(n))
end

-- The copy button at a chat window: BoroUI's own frame, a part like the others.
local buttons = setmetatable({}, { __mode = "k" })
function P.Button(cf)
    if not isWidget(cf) then return end
    if buttons[cf] then return buttons[cf] end
    local b = CreateFrame("Button", nil, cf)
    buttons[cf] = b
    b:SetSize(18, 18)
    b:SetPoint("TOPRIGHT", cf, "TOPRIGHT", -2, -2)
    b:SetFrameLevel((cf:GetFrameLevel() or 1) + 8)
    local plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.82, ring = C.hair, keepRing = true })
    local function sheet(x, y, c, layer)
        local t = b:CreateTexture(nil, layer)
        t:SetTexture(Theme.bar)
        t:SetSize(7, 8)
        t:SetPoint("CENTER", x, y)
        t:SetVertexColor(c[1], c[2], c[3], 1)
        return t
    end
    b.back = sheet(1.5, 1.5, C.dimmer, "ARTWORK")
    b.front = sheet(-1.5, -1.5, C.dim, "OVERLAY")
    b:SetScript("OnEnter", function(self)
        plate:SetRing(C.hairStrong)
        self.front:SetVertexColor(C.text[1], C.text[2], C.text[3], 1)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L("Chat kopieren"))
        GameTooltip:AddLine(L("Öffnet die letzten Zeilen dieses Fensters als markierbaren Text."), C.dim[1], C.dim[2], C.dim[3], true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        plate:SetRing(C.hair)
        self.front:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 1)
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", function() ns.Debug.Guard("ChatCopy", P.Open, cf) end)
    return b
end

P._win = function() return win end  -- tests
