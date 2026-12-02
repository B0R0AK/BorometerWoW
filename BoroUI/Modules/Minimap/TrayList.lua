local _, ns = ...

-- What the addon tray holds and in which order (Paket 3, 02.12.2026; wishes: sort the buttons,
-- leave single ones out, take Blizzard's addon compartment in). Tray.lua places the buttons; this
-- file names them, sorts them, reads the compartment and remembers how a foreign button was
-- before the tray took it (so it can go back).
-- Keys: "ldb:<name>" for a LibDBIcon button (its name in lib.objects), "btn:<global name>" for any
-- other named button on the map, "comp:<text>" for an entry of Blizzard's addon compartment.
-- Settings: trayOrder (keys in the player's order; empty = alphabetical), trayExclude (key ->
-- "map": stays where its addon puts it | "hide": not shown at all), trayCompartment (on/off).
-- Blizzard's compartment (AddonCompartmentFrame.registeredAddons, Blizzard_Minimap
-- AddonCompartment.lua in Retail and Forever) is only read: each entry has text, icon, func and
-- maybe funcOnEnter/funcOnLeave. A click calls func the way Blizzard's menu does
-- (func(data, { context, buttonName }, menu), Blizzard_Menu/Menu.lua SecureCallResponder).
-- Nothing is written into Blizzard's table or into other addons' buttons (keys live in a weak
-- table here).
local TL = {}
ns.MinimapTrayList = TL
local Theme = ns.Theme

local function cfg() return ns.Config:Get("minimap") end

TL.keyOf = setmetatable({}, { __mode = "k" })  -- button -> key
TL.labels = {}                                    -- key -> label (for the settings page)

-- Text without colour codes, textures, atlases and links.
function TL.Clean(s)
    if type(s) ~= "string" then return "" end
    s = s:gsub("|c%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|r", "")
    s = s:gsub("|T.-|t", "")
    s = s:gsub("|A.-|a", "")
    s = s:gsub("|H.-|h(.-)|h", "%1")
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
-- A name to compare: lower case letters and digits only ("Details!" = "details").
function TL.Norm(s)
    return (TL.Clean(s):lower():gsub("[^%w]", ""))
end

local function ldb()
    return LibStub and LibStub("LibDBIcon-1.0", true) or nil
end

-- The key of a button (and its label, remembered for the page).
function TL.KeyFor(b)
    local k = TL.keyOf[b]
    if k then return k end
    local lib = ldb()
    if lib and type(lib.objects) == "table" then
        for name, o in pairs(lib.objects) do
            if o == b and type(name) == "string" then
                k = "ldb:" .. name
                TL.labels[k] = name
            end
        end
    end
    if not k then
        local ok, name = pcall(b.GetName, b)
        if ok and type(name) == "string" then
            k = "btn:" .. name
            local label = name:gsub("^LibDBIcon10_", "")
            if name == "BorometerMinimapButton" then label = "BoroUI" end
            TL.labels[k] = label
        else
            return nil
        end
    end
    TL.keyOf[b] = k
    return k
end

function TL.Label(key)
    return TL.labels[key] or (type(key) == "string" and key:gsub("^%a+:", "") or "?")
end

-- "tray" | "map" | "hide". An entry of the compartment has no place on the map: "map" there means
-- "only in Blizzard's compartment", which is what "hide" does too.
function TL.Mode(key)
    local ex = cfg().trayExclude
    local m = type(ex) == "table" and key and ex[key] or nil
    if m == "map" or m == "hide" then return m end
    return "tray"
end
function TL.SetMode(key, mode)
    local o = cfg()
    if type(o.trayExclude) ~= "table" then o.trayExclude = {} end
    o.trayExclude[key] = (mode == "map" or mode == "hide") and mode or nil
end

-- Sorting: keys in trayOrder first, in that order; the rest alphabetical by label.
local pos = {}
local function positions()
    wipe(pos)
    local order = cfg().trayOrder
    if type(order) == "table" then
        for i, k in ipairs(order) do
            if type(k) == "string" and not pos[k] then pos[k] = i end
        end
    end
end
local function less(a, b)
    local pa, pb = pos[a], pos[b]
    if pa and pb then return pa < pb end
    if pa or pb then return pa ~= nil end
    local la, lb = TL.Label(a):lower(), TL.Label(b):lower()
    if la ~= lb then return la < lb end
    return a < b
end
function TL.Less(a, b) return less(a, b) end
local function lessButtons(x, y) return less(TL.keyOf[x] or "", TL.keyOf[y] or "") end
function TL.SortButtons(list)
    positions()
    table.sort(list, lessButtons)
    return list
end

-- Every key the tray has seen this session, sorted (the settings page; a new table is fine there).
function TL.Keys()
    local out = {}
    for k in pairs(TL.labels) do out[#out + 1] = k end
    positions()
    table.sort(out, less)
    return out
end

-- One step up (-1) or down (1). The first move writes the whole current order, so the list keeps
-- what the player sees; buttons seen later join at the end.
function TL.Move(key, dir)
    local keys = TL.Keys()
    local i
    for n, k in ipairs(keys) do if k == key then i = n end end
    local j = i and i + dir
    if not j or j < 1 or j > #keys then return false end
    keys[i], keys[j] = keys[j], keys[i]
    cfg().trayOrder = keys
    return true
end
-- Back to alphabetical.
function TL.ResetOrder() cfg().trayOrder = {} end

-- Blizzard's addon compartment ---------------------------------------------------------------
-- Names and icons of the LibDBIcon buttons (and BoroUI's own), to leave out compartment entries
-- that only double them: many addons register both.
local doubleName, doubleIcon = {}, {}
local function collectDoubles()
    wipe(doubleName)
    wipe(doubleIcon)
    local lib = ldb()
    if lib and type(lib.objects) == "table" then
        for name, b in pairs(lib.objects) do
            if type(name) == "string" then doubleName[TL.Norm(name)] = true end
            local o = type(b) == "table" and rawget(b, "dataObject")
            if type(o) == "table" then
                if type(o.label) == "string" then doubleName[TL.Norm(o.label)] = true end
                if type(o.text) == "string" then doubleName[TL.Norm(o.text)] = true end
                if o.icon ~= nil and (type(o.icon) == "string" or type(o.icon) == "number") then doubleIcon[o.icon] = true end
            end
        end
    end
    if rawget(_G, "BorometerMinimapButton") then
        doubleName.boroui = true
        doubleName.borometer = true
    end
end

-- The compartment's entries that are not doubled, in Blizzard's table order (read only).
local entries = {}
function TL.Compartment()
    wipe(entries)
    if cfg().trayCompartment == false then return entries end
    local f = rawget(_G, "AddonCompartmentFrame")
    local list = type(f) == "table" and rawget(f, "registeredAddons")
    if type(list) ~= "table" then return entries end
    collectDoubles()
    for _, e in ipairs(list) do
        if type(e) == "table" and type(e.text) == "string" and type(e.func) == "function" then
            local n = TL.Norm(e.text)
            local icon = e.icon
            if n ~= "" and not doubleName[n] and not (icon ~= nil and doubleIcon[icon]) then
                entries[#entries + 1] = e
            end
        end
    end
    return entries
end

-- One button of our own per compartment entry (by key, kept for the session). It looks like a
-- LibDBIcon button (`icon`), so the tray styles it the same way.
local made = {}
local entryOf = setmetatable({}, { __mode = "k" })

local function callSafe(fn, ...)
    local handler = rawget(_G, "geterrorhandler")
    if type(handler) == "function" then
        xpcall(fn, handler(), ...)
    else
        pcall(fn, ...)
    end
end

-- Blizzard's menu calls func(data, menuInputData, menu): no data, the mouse button, no menu.
local function click(self, button)
    local e = entryOf[self]
    if not e or type(e.func) ~= "function" then return end
    local ctx = rawget(_G, "MenuInputContext")
    local input = { context = type(ctx) == "table" and ctx.MouseButton or 2, buttonName = button }
    callSafe(e.func, nil, input, nil)
end
TL.Click = click

local function enter(self)
    local e = entryOf[self]
    if not e then return end
    if type(e.funcOnEnter) == "function" then
        callSafe(e.funcOnEnter, self)
    elseif GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(TL.Clean(e.text))
        GameTooltip:Show()
    end
end
local function leave(self)
    local e = entryOf[self]
    if e and type(e.funcOnLeave) == "function" then
        callSafe(e.funcOnLeave, self)
    elseif GameTooltip then
        GameTooltip:Hide()
    end
end

local function setIcon(tex, icon)
    local atlas = type(icon) == "string" and C_Texture and type(C_Texture.GetAtlasInfo) == "function"
        and C_Texture.GetAtlasInfo(icon)
    if atlas then
        tex:SetAtlas(icon)
    elseif icon ~= nil then
        tex:SetTexture(icon)
    else
        -- No icon: the first letter on the plate, quiet ink.
        tex:SetTexture(nil)
    end
end

function TL.EntryButton(e, parent)
    local key = "comp:" .. TL.Norm(e.text)
    local b = made[key]
    if not b then
        b = CreateFrame("Button", nil, parent)
        b:RegisterForClicks("AnyUp")
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.letter = Theme:Text(b, nil, Theme.color.inkSoft, "labelBold")
        b.letter:SetPoint("CENTER")
        b:SetScript("OnClick", click)
        b:SetScript("OnEnter", enter)
        b:SetScript("OnLeave", leave)
        made[key] = b
        TL.keyOf[b] = key
    end
    TL.labels[key] = TL.Clean(e.text)
    entryOf[b] = e
    setIcon(b.icon, e.icon)
    b.letter:SetText(e.icon == nil and TL.Clean(e.text):sub(1, 1):upper() or "")
    return b, key
end
function TL.IsEntry(b) return entryOf[b] ~= nil end

-- What the tray changes on a foreign button, and putting it back ----------------------------
local orig = setmetatable({}, { __mode = "k" })  -- how a button was before the tray took it

-- Strata and level of a foreign button. Newer LibDBIcon locks both (SetFixedFrameStrata/Level),
-- which makes the setters silently do nothing: unlock, set, lock again.
function TL.SetLayer(b, strata, level)
    local fixedStrata = b.IsFrameStrataFixed and b:IsFrameStrataFixed()
    local fixedLevel = b.IsFrameLevelFixed and b:IsFrameLevelFixed()
    if b.SetFixedFrameStrata then b:SetFixedFrameStrata(false) end
    if b.SetFixedFrameLevel then b:SetFixedFrameLevel(false) end
    b:SetFrameStrata(strata)
    b:SetFrameLevel(level)
    if fixedStrata then b:SetFixedFrameStrata(true) end
    if fixedLevel then b:SetFixedFrameLevel(true) end
end

-- What the tray changes, remembered once (points as their own list: no table per call later).
function TL.Remember(b)
    if orig[b] then return end
    local o = { parent = b:GetParent(), strata = b:GetFrameStrata(), level = b:GetFrameLevel(),
        w = b:GetWidth(), h = b:GetHeight(), points = {} }
    for i = 1, (b.GetNumPoints and b:GetNumPoints() or 0) do
        o.points[i] = { b:GetPoint(i) }
    end
    for _, key in ipairs({ "border", "background" }) do
        local t = rawget(b, key)
        if type(t) == "table" and t.GetAlpha then o[key] = t:GetAlpha() end
    end
    local icon = rawget(b, "icon")
    if type(icon) == "table" and icon.GetTexCoord then
        o.coords = { icon:GetTexCoord() }
        o.iconPoints = {}
        for i = 1, (icon.GetNumPoints and icon:GetNumPoints() or 0) do o.iconPoints[i] = { icon:GetPoint(i) } end
    end
    orig[b] = o
end

-- Back to its addon: parent, layer, size, place and art as before the tray; false for a button
-- that was never remembered (one of our compartment buttons). LibDBIcon places its button on the
-- map's edge again (its own position).
function TL.Restore(b)
    local o = orig[b]
    if not o then return false end
    b:SetParent(o.parent)
    TL.SetLayer(b, o.strata, o.level)
    if o.w and o.h then b:SetSize(o.w, o.h) end
    b:ClearAllPoints()
    for _, p in ipairs(o.points) do b:SetPoint(unpack(p)) end
    for _, key in ipairs({ "border", "background" }) do
        local t = rawget(b, key)
        if o[key] and type(t) == "table" then t:SetAlpha(o[key]) end
    end
    local icon = rawget(b, "icon")
    if o.iconPoints and type(icon) == "table" then
        icon:ClearAllPoints()
        for _, p in ipairs(o.iconPoints) do icon:SetPoint(unpack(p)) end
        if o.coords and #o.coords >= 4 then icon:SetTexCoord(unpack(o.coords)) end
    end
    local key = TL.keyOf[b]
    local lib = ldb()
    if lib and type(lib.Refresh) == "function" and type(key) == "string" and key:find("^ldb:") then
        pcall(lib.Refresh, lib, key:sub(5))
    end
    return true
end
