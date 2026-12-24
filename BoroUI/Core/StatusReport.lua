local ADDON, ns = ...

-- /boro status: a report to copy into a bug report. Read only, in English, and without any
-- character, realm, guild or account name.
local R = {}
ns.StatusReport = R

R.MAX_ADDONS, R.MAX_ERRORS = 60, 10

-- Settings worth a line: section -> keys (plain values only).
local SWITCHES = {
    { "look", { "accent", "surface", "corners", "display", "body", "scale" } },
    { "ownframes", { "style", "barTexture", "text", "colorMode", "threat", "threatEnemy", "healPrediction", "partyStyle",
        "party", "boss", "pet" } },
    { "minimap", { "takeover", "square", "shape" } },
    { "actionbars", { "takeover" } },
    { "general", { "language" } },
}

-- A value that may be secret (hidden from addons in combat) as text.
local function str(v)
    if ns.IsSecret(v) then return "?" end
    return tostring(v)
end

local function metadata(name, field)
    local get = C_AddOns and C_AddOns.GetAddOnMetadata
    if not get then return nil end
    local ok, v = pcall(get, name, field)
    return ok and ns.IsPlain(v) and v or nil
end

local function clientLine()
    local version, build, _, toc = "?", "?", nil, 0
    if GetBuildInfo then version, build, _, toc = GetBuildInfo() end
    -- Forever is the 12.x client with its own interface number below 100000.
    local game = type(toc) == "number" and toc < 100000 and "Forever" or "Retail"
    return ("Client: %s build %s, interface %s, %s, locale %s"):format(str(version), str(build), str(toc), game,
        str(GetLocale and GetLocale()))
end

local function screenLine()
    local w, h = 0, 0
    if GetPhysicalScreenSize then w, h = GetPhysicalScreenSize() end
    local o = ns.Config:Get("uiscale")
    local own = o.mode == "fixed" and ("fixed " .. str(o.value)) or o.mode == "auto" and ("auto x" .. str(o.factor)) or "off"
    return ("Screen: %sx%s, UIParent scale %.3f, Blizzard uiScale %s (useUiScale %s), BoroUI scale %s"):format(str(w), str(h),
        UIParent:GetScale() or 1, str(GetCVar("uiScale")), str(GetCVar("useUiScale")), own)
end

-- Class, level and specialization; never the name.
local function characterLine()
    local _, class = UnitClass("player")
    local spec = ns.Spec and ns.Spec.Get and ns.Spec.Get()
    local specName = type(spec) == "table" and spec.name
    local S = C_SpecializationInfo
    -- Retail has a chosen specialization instead of counted trees.
    if not specName and S and S.GetSpecialization and S.GetSpecializationInfo then
        local ok, _, name = pcall(S.GetSpecializationInfo, S.GetSpecialization() or 0)
        specName = ok and name
    end
    return ("Character: level %s %s, spec %s"):format(str(UnitLevel("player")), str(class), str(specName or "none"))
end

-- Profile names can hold character names: only "default" or "own", and how many there are.
local function profileLine()
    local kind = ns.Config:ProfileName() == "Default" and "default" or "own"
    return ("Profile: %s (%d stored)"):format(kind, #ns.Config:ProfileList())
end

local function moduleLines(out)
    local MP = ns.ModulesPage
    if not MP then return end
    local on, off = {}, {}
    for _, m in ipairs(MP.MODULES) do
        local name = m[1]
        if name and MP.Known(name) then
            local list = MP.FeatureOn(name) and on or off
            list[#list + 1] = name .. (MP.Waits(name) and "*" or "")
        end
    end
    out[#out + 1] = "Modules on: " .. (#on > 0 and table.concat(on, ", ") or "-")
    out[#out + 1] = "Modules off: " .. (#off > 0 and table.concat(off, ", ") or "-") .. "  (* waits for /reload)"
end

local function switchLines(out)
    for _, s in ipairs(SWITCHES) do
        local ok, o = pcall(ns.Config.Get, ns.Config, s[1])
        local parts = {}
        for _, key in ipairs(s[2]) do
            local v = ok and type(o) == "table" and o[key]
            if type(v) == "string" or type(v) == "number" or type(v) == "boolean" then parts[#parts + 1] = key .. "=" .. tostring(v) end
        end
        if #parts > 0 then out[#out + 1] = ("Settings %s: %s"):format(s[1], table.concat(parts, ", ")) end
    end
end

-- The other loaded addons, by name.
local function addonLines(out)
    local A = C_AddOns
    if not (A and A.GetNumAddOns and A.GetAddOnInfo and A.IsAddOnLoaded) then return end
    local list = {}
    for i = 1, A.GetNumAddOns() do
        local name = A.GetAddOnInfo(i)
        if ns.IsPlain(name) and name ~= ADDON and A.IsAddOnLoaded(i) then
            local version = metadata(name, "Version")
            list[#list + 1] = version and (name .. " " .. version) or name
        end
    end
    table.sort(list, function(a, b) return a:lower() < b:lower() end)
    out[#out + 1] = ("Other addons loaded: %d"):format(#list)
    for i = 1, math.min(#list, R.MAX_ADDONS) do out[#out + 1] = "  " .. list[i] end
    if #list > R.MAX_ADDONS then out[#out + 1] = ("  ... and %d more"):format(#list - R.MAX_ADDONS) end
end

-- The errors BoroUI caught this session (Debug.Guard), newest last, with their count.
local function errorLines(out)
    local errors = ns.Debug.errors
    out[#out + 1] = ("BoroUI errors this session: %d"):format(#errors)
    -- An error text may quote a name: the player's and the realm's are cut out.
    local hide = {}
    for _, name in ipairs({ UnitName("player"), GetRealmName and GetRealmName() }) do
        if ns.IsPlain(name) and #name >= 3 then hide[#hide + 1] = (name:gsub("%p", "%%%0")) end
    end
    for i = math.max(1, #errors - R.MAX_ERRORS + 1), #errors do
        local text = errors[i].text:gsub("%s+", " ")
        for _, pattern in ipairs(hide) do text = text:gsub(pattern, "<name>") end
        out[#out + 1] = ("  %dx %s"):format(errors[i].n, text)
    end
end

-- The report as a list of lines.
function R.Lines()
    local out = { "BoroUI status report (holds no character, realm, guild or account name)" }
    out[#out + 1] = ("BoroUI %s (build %s)"):format(metadata(ADDON, "Version") or "?", ns.build or "?")
    out[#out + 1] = clientLine()
    out[#out + 1] = screenLine()
    out[#out + 1] = characterLine()
    out[#out + 1] = profileLine()
    moduleLines(out)
    switchLines(out)
    addonLines(out)
    errorLines(out)
    return out
end

-- /boro status: the report in the copy window; without it, into the chat.
function R.Show()
    local lines = R.Lines()
    if ns.ChatCopy and ns.ChatCopy.ShowText then
        return ns.ChatCopy.ShowText("BoroUI Status", table.concat(lines, "\n"))
    end
    for _, line in ipairs(lines) do print(line) end
end
